import { Hono } from "hono";
import { z } from "zod";
import { and, asc, eq, gt, inArray, isNull, lt, or, sql } from "drizzle-orm";
import type { BatchItem } from "drizzle-orm/batch";
import { createDb, type DrizzleDb } from "../db/client";
import { assets, devices, poems, templates, userPrefs, users } from "../db/schema";
import { BodyTooLargeError, readBodyWithLimit } from "../lib/body-limit";
import { canonicalPoemHashInput, canonicalPrefsHashInput, canonicalTemplateHashInput, sha256Hex } from "../lib/crypto";
import { TemplateJsonDepthError, extractAssetIdsFromTemplateTree, hasLargeInlineBase64 } from "../lib/template-json";
import { requireAuth } from "../middleware/auth";
import { syncUserRateLimit } from "../middleware/rate-limit";
import { notifyUserDevices } from "../services/notify";
import type { AppEnv } from "../types";

const MAX_ITEMS_PER_PUSH = 50;
const MAX_PUSH_BODY_BYTES = 10 * 1024 * 1024; // 10 MiB
const MAX_ROW_BYTES = 1.5 * 1024 * 1024; // 1.5 MB safety margin under D1's 2 MB row limit
const MAX_PREFS_BYTES = 4096;
const MAX_PULL_LIMIT = 100;
const DEFAULT_PULL_LIMIT = 50;
export const DEVICE_LAST_SEEN_STALE_MS = 60 * 60 * 1000; // 1 hour

const byteEncoder = new TextEncoder();
const byteDecoder = new TextDecoder();

const poemPushSchema = z
	.object({
		syncId: z.uuid(),
		baseVersion: z.number().int().min(0),
		title: z.string().max(1000),
		poem: z.string(),
		poemRichJson: z.string(),
		createdAt: z.number().int().nullable().default(null),
		lastEdit: z.number().int().nullable().default(null),
		deletedAt: z.number().int().nullable().default(null),
		isHardDeleted: z.boolean().default(false),
		updatedAt: z.number().int().optional(),
	})
	.refine((p) => !p.isHardDeleted || p.deletedAt !== null, {
		message: "isHardDeleted: true requires a non-null deletedAt timestamp",
		path: ["deletedAt"],
	});

const templatePushSchema = z.object({
	syncId: z.uuid(),
	baseVersion: z.number().int().min(0),
	name: z.string().min(1).max(200),
	dataJson: z.string(),
	isDefault: z.boolean().default(false),
	deletedAt: z.number().int().nullable().default(null),
	updatedAt: z.number().int().optional(),
});

const prefsPushSchema = z.object({
	baseVersion: z.number().int().min(0),
	name: z.string().max(200).nullable().default(null),
	profileAssetId: z
		.string()
		.regex(/^[a-f0-9]{64}$/)
		.nullable()
		.default(null),
	theme: z.string().min(1).max(100).default("System Default"),
	// Allow both signed 32-bit ints and unsigned ARGB32 ints (e.g. 0xff714ba5)
	accentColor: z.number().int().min(-0x80000000).max(0xffffffff).nullable().default(null),
	updatedAt: z.number().int().optional(),
});

const pushBodySchema = z.object({
	poems: z.array(poemPushSchema).optional().default([]),
	templates: z.array(templatePushSchema).optional().default([]),
	prefs: prefsPushSchema.optional(),
});

const pullQuerySchema = z.object({
	cursor: z
		.string()
		.regex(/^\d+$/)
		.transform(Number)
		.refine((n) => Number.isSafeInteger(n) && n >= 0, "cursor must be a non-negative integer")
		.optional()
		.default(0),
	limit: z
		.string()
		.regex(/^\d+$/)
		.transform(Number)
		.refine((n) => Number.isInteger(n) && n >= 1 && n <= MAX_PULL_LIMIT, `limit must be between 1 and ${MAX_PULL_LIMIT}`)
		.optional()
		.default(DEFAULT_PULL_LIMIT),
	reset: z.enum(["0", "1"]).optional().default("0"),
});

type PushBody = z.infer<typeof pushBodySchema>;
type EntityType = "poem" | "template" | "prefs";

interface AcceptedItem {
	entityType: EntityType;
	syncId: string;
	version: number;
	syncSeq: number;
}

interface ConflictItem {
	entityType: EntityType;
	syncId: string;
	serverRecord: Record<string, unknown> | null;
	status?: "conflict" | "purged";
}

interface ExistingEntityMeta {
	contentHash: string;
	version: number;
	syncSeq: number;
}

function findDuplicateSyncId(items: Array<{ syncId: string }>): string | null {
	const seen = new Set<string>();
	for (const item of items) {
		if (seen.has(item.syncId)) return item.syncId;
		seen.add(item.syncId);
	}
	return null;
}

function parseAssetIds(dataJson: string): Set<string> {
	const ids = new Set<string>();
	try {
		extractAssetIdsFromTemplateTree(JSON.parse(dataJson), ids);
	} catch {
		// Ignore malformed legacy JSON
	}
	return ids;
}

function userSeqSubquery(userId: string) {
	return sql<number>`(SELECT ${users.syncSeq} FROM ${users} WHERE ${users.id} = ${userId})`;
}

async function updateDeviceWatermark(db: DrizzleDb, userId: string, deviceId: string, now: number, seq: number) {
	await db
		.update(devices)
		.set({
			lastSeenAt: now,
			lastSyncedSeq: sql`MAX(${devices.lastSyncedSeq}, ${seq})`,
		})
		.where(
			and(
				eq(devices.id, deviceId),
				eq(devices.userId, userId),
				or(lt(devices.lastSyncedSeq, seq), lt(devices.lastSeenAt, now - DEVICE_LAST_SEEN_STALE_MS)),
			),
		);
}

function validatePushPayload(data: PushBody): { error: HttpError } | { referencedAssetIds: Set<string> } {
	const { poems: poemItems, templates: templateItems, prefs: prefsItem } = data;
	const totalItems = poemItems.length + templateItems.length + (prefsItem ? 1 : 0);
	if (totalItems > MAX_ITEMS_PER_PUSH) {
		return { error: { status: 400, body: { error: "BATCH_TOO_LARGE", message: `Push batch exceeds ${MAX_ITEMS_PER_PUSH} items` } } };
	}

	const dupPoemId = findDuplicateSyncId(poemItems);
	if (dupPoemId) {
		return { error: { status: 400, body: { error: "DUPLICATE_SYNC_ID", message: `Duplicate poem syncId in batch: ${dupPoemId}` } } };
	}

	const dupTemplateId = findDuplicateSyncId(templateItems);
	if (dupTemplateId) {
		return {
			error: { status: 400, body: { error: "DUPLICATE_SYNC_ID", message: `Duplicate template syncId in batch: ${dupTemplateId}` } },
		};
	}

	for (const p of poemItems) {
		if (byteEncoder.encode(p.title + p.poem + p.poemRichJson).byteLength > MAX_ROW_BYTES) {
			return { error: { status: 413, body: { error: "PAYLOAD_TOO_LARGE", message: `Poem ${p.syncId} exceeds 1.5 MB limit` } } };
		}
	}

	const referencedAssetIds = new Set<string>();
	for (const t of templateItems) {
		if (byteEncoder.encode(t.name + t.dataJson).byteLength > MAX_ROW_BYTES) {
			return { error: { status: 413, body: { error: "PAYLOAD_TOO_LARGE", message: `Template ${t.syncId} exceeds 1.5 MB limit` } } };
		}
		let parsedTree: unknown;
		try {
			parsedTree = JSON.parse(t.dataJson);
		} catch {
			return {
				error: { status: 400, body: { error: "INVALID_TEMPLATE_JSON", message: `Template ${t.syncId} dataJson is not valid JSON` } },
			};
		}
		try {
			if (hasLargeInlineBase64(parsedTree)) {
				return {
					error: {
						status: 400,
						body: {
							error: "INLINE_IMAGE_FORBIDDEN",
							message: `Template ${t.syncId} contains inline image_base64; upload to /api/v1/assets first`,
						},
					},
				};
			}
			if (t.deletedAt === null) {
				extractAssetIdsFromTemplateTree(parsedTree, referencedAssetIds);
			}
		} catch (err) {
			if (err instanceof TemplateJsonDepthError) {
				return { error: { status: 400, body: { error: "INVALID_TEMPLATE_JSON", message: err.message } } };
			}
			throw err;
		}
	}

	if (prefsItem) {
		const prefsSize = byteEncoder.encode((prefsItem.name ?? "") + prefsItem.theme + (prefsItem.profileAssetId ?? "")).byteLength;
		if (prefsSize > MAX_PREFS_BYTES) {
			return { error: { status: 413, body: { error: "PAYLOAD_TOO_LARGE", message: "Preferences payload exceeds limit" } } };
		}
		if (prefsItem.profileAssetId) {
			referencedAssetIds.add(prefsItem.profileAssetId);
		}
	}

	return { referencedAssetIds };
}

async function activateReferencedAssets(db: DrizzleDb, userId: string, now: number, assetIds: string[]): Promise<HttpError | null> {
	if (assetIds.length === 0) return null;

	const foundRows = await db
		.select({ assetId: assets.assetId, deletedAt: assets.deletedAt, referencedAt: assets.referencedAt })
		.from(assets)
		.where(and(eq(assets.userId, userId), inArray(assets.assetId, assetIds)))
		.all();

	const foundMap = new Map(foundRows.map((row) => [row.assetId, row]));
	for (const id of assetIds) {
		if (!foundMap.has(id)) {
			return {
				status: 400,
				body: { error: "INVALID_ASSET_REFERENCE", message: `Referenced asset ${id} does not exist for this user` },
			};
		}
	}

	const idsToActivate = assetIds.filter((id) => {
		const row = foundMap.get(id)!;
		return row.deletedAt !== null || row.referencedAt === null;
	});
	if (idsToActivate.length > 0) {
		await db
			.update(assets)
			.set({
				deletedAt: null,
				referencedAt: sql`COALESCE(${assets.referencedAt}, ${now})`,
			})
			.where(and(eq(assets.userId, userId), inArray(assets.assetId, idsToActivate)));
	}
	return null;
}

async function prefetchExistingEntities(db: DrizzleDb, userId: string, poemIds: string[], templateIds: string[], hasPrefs: boolean) {
	const queries: BatchItem<"sqlite">[] = [];
	const poemIdx =
		poemIds.length > 0
			? queries.push(
					db
						.select()
						.from(poems)
						.where(and(eq(poems.userId, userId), inArray(poems.syncId, poemIds))),
				) - 1
			: -1;
	const templateIdx =
		templateIds.length > 0
			? queries.push(
					db
						.select()
						.from(templates)
						.where(and(eq(templates.userId, userId), inArray(templates.syncId, templateIds))),
				) - 1
			: -1;
	const prefsIdx = hasPrefs ? queries.push(db.select().from(userPrefs).where(eq(userPrefs.userId, userId))) - 1 : -1;

	const results = queries.length > 0 ? await db.batch(queries as [BatchItem<"sqlite">, ...BatchItem<"sqlite">[]]) : [];

	return {
		existingPoems: poemIdx >= 0 ? (results[poemIdx] as (typeof poems.$inferSelect)[]) : [],
		existingTemplates: templateIdx >= 0 ? (results[templateIdx] as (typeof templates.$inferSelect)[]) : [],
		existingPrefs: prefsIdx >= 0 ? (results[prefsIdx] as (typeof userPrefs.$inferSelect)[])[0] : undefined,
	};
}

async function markRemovedAssets(db: DrizzleDb, userId: string, now: number, removedIds: Set<string>) {
	if (removedIds.size === 0) return;

	const updates = Array.from(removedIds).map((assetId) =>
		db
			.update(assets)
			.set({ deletedAt: now })
			.where(
				and(
					eq(assets.userId, userId),
					eq(assets.assetId, assetId),
					isNull(assets.deletedAt),
					sql`NOT EXISTS (SELECT 1 FROM ${userPrefs} WHERE ${userPrefs.userId} = ${userId} AND ${userPrefs.profileAssetId} = ${assetId})`,
					sql`NOT EXISTS (SELECT 1 FROM ${templates} WHERE ${templates.userId} = ${userId} AND ${templates.deletedAt} IS NULL AND instr(${templates.dataJson}, ${assetId}) > 0)`,
				),
			),
	);
	const [first, ...rest] = updates;
	await db.batch([first, ...rest]);
}

interface ApplyEntityPushArgs<TRow extends ExistingEntityMeta> {
	db: DrizzleDb;
	userId: string;
	now: number;
	entityType: EntityType;
	syncId: string;
	baseVersion: number;
	contentHash: string;
	existing: TRow | undefined;
	isDeleteOnPurged: boolean;
	buildInsertStmt: () => BatchItem<"sqlite">;
	buildUpdateStmt: () => BatchItem<"sqlite">;
	fetchWinner: () => Promise<TRow | undefined>;
	getKnownUserSeq: () => Promise<number>;
	accepted: AcceptedItem[];
	conflicts: ConflictItem[];
}

async function applyEntityPush<TRow extends ExistingEntityMeta>(
	args: ApplyEntityPushArgs<TRow>,
): Promise<{ seq: number; wasAccepted: boolean }> {
	const {
		db,
		userId,
		now,
		entityType,
		syncId,
		baseVersion,
		contentHash,
		existing,
		isDeleteOnPurged,
		buildInsertStmt,
		buildUpdateStmt,
		fetchWinner,
		getKnownUserSeq,
		accepted,
		conflicts,
	} = args;

	const recordConflict = (serverRecord: TRow | undefined, status: "conflict" | "purged" = "conflict") => {
		conflicts.push({ entityType, syncId, serverRecord: (serverRecord as unknown as Record<string, unknown>) ?? null, status });
		return { seq: 0, wasAccepted: false };
	};

	const commitMutation = async (mutationStmt: BatchItem<"sqlite">) => {
		const [, rows] = (await db.batch([
			db
				.update(users)
				.set({ syncSeq: sql`${users.syncSeq} + 1`, updatedAt: now })
				.where(eq(users.id, userId)),
			mutationStmt,
		])) as [unknown, Array<{ version: number; syncSeq: number }>];

		const saved = rows[0];
		if (!saved) {
			return recordConflict(await fetchWinner());
		}
		accepted.push({ entityType, syncId, version: saved.version, syncSeq: saved.syncSeq });
		return { seq: saved.syncSeq, wasAccepted: true };
	};

	if (existing && existing.contentHash === contentHash) {
		accepted.push({ entityType, syncId, version: existing.version, syncSeq: existing.syncSeq });
		return { seq: existing.syncSeq, wasAccepted: true };
	}

	if (baseVersion === 0) {
		return existing ? recordConflict(existing) : commitMutation(buildInsertStmt());
	}

	if (!existing) {
		if (!isDeleteOnPurged) return recordConflict(undefined, "purged");
		accepted.push({ entityType, syncId, version: baseVersion, syncSeq: await getKnownUserSeq() });
		return { seq: 0, wasAccepted: true };
	}

	if (existing.version !== baseVersion) {
		return recordConflict(existing);
	}

	return commitMutation(buildUpdateStmt());
}

interface HttpError {
	status: 400 | 413;
	body: { error: string; message: string; issues?: z.core.$ZodIssue[] };
}

interface PushContext {
	db: DrizzleDb;
	userId: string;
	deviceId: string;
	now: number;
	seqSubquery: ReturnType<typeof userSeqSubquery>;
	getKnownUserSeq: () => Promise<number>;
	accepted: AcceptedItem[];
	conflicts: ConflictItem[];
	potentiallyRemovedAssetIds: Set<string>;
}

async function parsePushRequest(request: Request): Promise<{ error: HttpError } | { data: PushBody; referencedAssetIds: Set<string> }> {
	let rawBytes: Uint8Array;
	try {
		rawBytes = await readBodyWithLimit(request, MAX_PUSH_BODY_BYTES);
	} catch (err) {
		if (err instanceof BodyTooLargeError) {
			return { error: { status: 413, body: { error: "PAYLOAD_TOO_LARGE", message: "Push payload exceeds 10 MiB limit" } } };
		}
		throw err;
	}

	let rawJson: unknown = null;
	try {
		rawJson = JSON.parse(byteDecoder.decode(rawBytes));
	} catch {
		rawJson = null;
	}

	const parsed = pushBodySchema.safeParse(rawJson);
	if (!parsed.success) {
		return {
			error: {
				status: 400,
				body: { error: "INVALID_REQUEST", message: "Invalid push payload", issues: parsed.error.issues },
			},
		};
	}

	const validation = validatePushPayload(parsed.data);
	if ("error" in validation) {
		return validation;
	}

	return { data: parsed.data, referencedAssetIds: validation.referencedAssetIds };
}

async function pushPoems(ctx: PushContext, items: PushBody["poems"], poemMap: Map<string, typeof poems.$inferSelect>): Promise<number> {
	const { db, userId, deviceId, now, seqSubquery, getKnownUserSeq, accepted, conflicts } = ctx;
	let maxSeq = 0;

	for (const item of items) {
		const contentHash = await sha256Hex(canonicalPoemHashInput(item));
		const fields = {
			title: item.title,
			poem: item.poem,
			poemRichJson: item.poemRichJson,
			createdAt: item.createdAt,
			lastEdit: item.lastEdit,
			deletedAt: item.deletedAt,
			isHardDeleted: item.isHardDeleted,
			contentHash,
			syncSeq: seqSubquery,
			updatedAt: now,
			updatedByDeviceId: deviceId,
		};
		const { seq } = await applyEntityPush({
			db,
			userId,
			now,
			entityType: "poem",
			syncId: item.syncId,
			baseVersion: item.baseVersion,
			contentHash,
			existing: poemMap.get(item.syncId),
			isDeleteOnPurged: item.isHardDeleted,
			buildInsertStmt: () =>
				db
					.insert(poems)
					.values({ userId, syncId: item.syncId, ...fields, version: 1 })
					.onConflictDoNothing({ target: [poems.userId, poems.syncId] })
					.returning({ version: poems.version, syncSeq: poems.syncSeq }),
			buildUpdateStmt: () =>
				db
					.update(poems)
					.set({ ...fields, version: sql`${poems.version} + 1` })
					.where(and(eq(poems.userId, userId), eq(poems.syncId, item.syncId), eq(poems.version, item.baseVersion)))
					.returning({ version: poems.version, syncSeq: poems.syncSeq }),
			fetchWinner: () =>
				db
					.select()
					.from(poems)
					.where(and(eq(poems.userId, userId), eq(poems.syncId, item.syncId)))
					.get(),
			getKnownUserSeq,
			accepted,
			conflicts,
		});
		maxSeq = Math.max(maxSeq, seq);
	}

	return maxSeq;
}

async function pushTemplates(
	ctx: PushContext,
	items: PushBody["templates"],
	templateMap: Map<string, typeof templates.$inferSelect>,
): Promise<number> {
	const { db, userId, deviceId, now, seqSubquery, getKnownUserSeq, accepted, conflicts, potentiallyRemovedAssetIds } = ctx;
	let maxSeq = 0;

	for (const item of items) {
		const existingTemplate = templateMap.get(item.syncId);
		const contentHash = await sha256Hex(canonicalTemplateHashInput(item));
		const fields = {
			name: item.name,
			dataJson: item.dataJson,
			isDefault: item.isDefault,
			deletedAt: item.deletedAt,
			contentHash,
			syncSeq: seqSubquery,
			updatedAt: now,
			updatedByDeviceId: deviceId,
		};
		const { seq, wasAccepted } = await applyEntityPush({
			db,
			userId,
			now,
			entityType: "template",
			syncId: item.syncId,
			baseVersion: item.baseVersion,
			contentHash,
			existing: existingTemplate,
			isDeleteOnPurged: item.deletedAt !== null,
			buildInsertStmt: () =>
				db
					.insert(templates)
					.values({ userId, syncId: item.syncId, ...fields, version: 1 })
					.onConflictDoNothing({ target: [templates.userId, templates.syncId] })
					.returning({ version: templates.version, syncSeq: templates.syncSeq }),
			buildUpdateStmt: () =>
				db
					.update(templates)
					.set({ ...fields, version: sql`${templates.version} + 1` })
					.where(and(eq(templates.userId, userId), eq(templates.syncId, item.syncId), eq(templates.version, item.baseVersion)))
					.returning({ version: templates.version, syncSeq: templates.syncSeq }),
			fetchWinner: () =>
				db
					.select()
					.from(templates)
					.where(and(eq(templates.userId, userId), eq(templates.syncId, item.syncId)))
					.get(),
			getKnownUserSeq,
			accepted,
			conflicts,
		});
		if (wasAccepted && existingTemplate?.deletedAt === null) {
			const newIds = item.deletedAt === null ? parseAssetIds(item.dataJson) : new Set<string>();
			for (const id of parseAssetIds(existingTemplate.dataJson)) {
				if (!newIds.has(id)) potentiallyRemovedAssetIds.add(id);
			}
		}
		maxSeq = Math.max(maxSeq, seq);
	}

	return maxSeq;
}

async function pushPrefs(
	ctx: PushContext,
	item: NonNullable<PushBody["prefs"]>,
	existingPrefs: typeof userPrefs.$inferSelect | undefined,
): Promise<number> {
	const { db, userId, deviceId, now, seqSubquery, getKnownUserSeq, accepted, conflicts, potentiallyRemovedAssetIds } = ctx;
	const contentHash = await sha256Hex(canonicalPrefsHashInput(item));
	const fields = {
		name: item.name,
		profileAssetId: item.profileAssetId,
		theme: item.theme,
		accentColor: item.accentColor,
		contentHash,
		syncSeq: seqSubquery,
		updatedAt: now,
		updatedByDeviceId: deviceId,
	};
	const { seq, wasAccepted } = await applyEntityPush({
		db,
		userId,
		now,
		entityType: "prefs",
		syncId: "prefs",
		baseVersion: item.baseVersion,
		contentHash,
		existing: existingPrefs,
		isDeleteOnPurged: false,
		buildInsertStmt: () =>
			db
				.insert(userPrefs)
				.values({ userId, ...fields, version: 1 })
				.onConflictDoNothing({ target: userPrefs.userId })
				.returning({ version: userPrefs.version, syncSeq: userPrefs.syncSeq }),
		buildUpdateStmt: () =>
			db
				.update(userPrefs)
				.set({ ...fields, version: sql`${userPrefs.version} + 1` })
				.where(and(eq(userPrefs.userId, userId), eq(userPrefs.version, item.baseVersion)))
				.returning({ version: userPrefs.version, syncSeq: userPrefs.syncSeq }),
		fetchWinner: () => db.select().from(userPrefs).where(eq(userPrefs.userId, userId)).get(),
		getKnownUserSeq,
		accepted,
		conflicts,
	});
	if (wasAccepted && existingPrefs?.profileAssetId && existingPrefs.profileAssetId !== item.profileAssetId) {
		potentiallyRemovedAssetIds.add(existingPrefs.profileAssetId);
	}
	return seq;
}

async function fetchPullSnapshot(db: DrizzleDb, userId: string, cursor: number, limit: number, isResetMode: boolean) {
	// Single atomic D1 read snapshot across users, poems, templates, and user_prefs
	const [[user], poemRows, templateRows, [prefsRow]] = await db.batch([
		db
			.select({
				id: users.id,
				syncSeq: users.syncSeq,
				tombstonesPurgedBeforeSeq: users.tombstonesPurgedBeforeSeq,
				cloudSyncEnabled: users.cloudSyncEnabled,
				driveBackupEnabled: users.driveBackupEnabled,
				backupDeviceId: users.backupDeviceId,
			})
			.from(users)
			.where(eq(users.id, userId)),
		db
			.select()
			.from(poems)
			.where(
				isResetMode
					? and(eq(poems.userId, userId), gt(poems.syncSeq, cursor), eq(poems.isHardDeleted, false))
					: and(eq(poems.userId, userId), gt(poems.syncSeq, cursor)),
			)
			.orderBy(asc(poems.syncSeq))
			.limit(limit + 1),
		db
			.select()
			.from(templates)
			.where(
				isResetMode
					? and(eq(templates.userId, userId), gt(templates.syncSeq, cursor), isNull(templates.deletedAt))
					: and(eq(templates.userId, userId), gt(templates.syncSeq, cursor)),
			)
			.orderBy(asc(templates.syncSeq))
			.limit(limit + 1),
		db
			.select()
			.from(userPrefs)
			.where(and(eq(userPrefs.userId, userId), gt(userPrefs.syncSeq, cursor))),
	]);

	return { user, poemRows, templateRows, prefsRow };
}

function computeNextCursor(
	cursor: number,
	serverSeq: number,
	poemRows: Array<{ syncSeq: number }>,
	templateRows: Array<{ syncSeq: number }>,
	prefsRow: { syncSeq: number } | undefined,
	limit: number,
): { nextCursor: number; hasMore: boolean } {
	const poemSaturated = poemRows.length > limit;
	const templateSaturated = templateRows.length > limit;
	const hasMore = poemSaturated || templateSaturated;

	if (hasMore) {
		const watermarks: number[] = [];
		if (poemSaturated) watermarks.push(poemRows[limit - 1].syncSeq);
		if (templateSaturated) watermarks.push(templateRows[limit - 1].syncSeq);
		return { nextCursor: Math.min(...watermarks), hasMore: true };
	}

	const nextCursor = Math.max(
		cursor,
		serverSeq,
		...poemRows.map((p) => p.syncSeq),
		...templateRows.map((t) => t.syncSeq),
		prefsRow?.syncSeq ?? 0,
	);
	return { nextCursor, hasMore: false };
}

export const syncRoutes = new Hono<AppEnv>();

syncRoutes.use("*", requireAuth, syncUserRateLimit);

syncRoutes.post("/push", async (c) => {
	const parsed = await parsePushRequest(c.req.raw);
	if ("error" in parsed) {
		return c.json(parsed.error.body, parsed.error.status);
	}

	const { poems: poemItems, templates: templateItems, prefs: prefsItem } = parsed.data;
	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const deviceId = c.get("deviceId");
	const now = Date.now();

	const assetError = await activateReferencedAssets(db, userId, now, Array.from(parsed.referencedAssetIds));
	if (assetError) {
		return c.json(assetError.body, assetError.status);
	}

	const { existingPoems, existingTemplates, existingPrefs } = await prefetchExistingEntities(
		db,
		userId,
		poemItems.map((p) => p.syncId),
		templateItems.map((t) => t.syncId),
		prefsItem !== undefined,
	);

	let cachedUserSeq: number | null = null;
	const ctx: PushContext = {
		db,
		userId,
		deviceId,
		now,
		seqSubquery: userSeqSubquery(userId),
		getKnownUserSeq: async () => {
			if (cachedUserSeq === null) {
				const row = await db.select({ syncSeq: users.syncSeq }).from(users).where(eq(users.id, userId)).get();
				cachedUserSeq = row?.syncSeq ?? 0;
			}
			return cachedUserSeq;
		},
		accepted: [],
		conflicts: [],
		potentiallyRemovedAssetIds: new Set<string>(),
	};

	const poemSeq = await pushPoems(ctx, poemItems, new Map(existingPoems.map((r) => [r.syncId, r])));
	const templateSeq = await pushTemplates(ctx, templateItems, new Map(existingTemplates.map((r) => [r.syncId, r])));
	const prefsSeq = prefsItem ? await pushPrefs(ctx, prefsItem, existingPrefs) : 0;
	const maxSeq = Math.max(poemSeq, templateSeq, prefsSeq);

	await markRemovedAssets(db, userId, now, ctx.potentiallyRemovedAssetIds);

	const userRow = await db.select({ syncSeq: users.syncSeq }).from(users).where(eq(users.id, userId)).get();
	const serverSeq = userRow?.syncSeq ?? maxSeq;

	if (ctx.accepted.length > 0) {
		await updateDeviceWatermark(db, userId, deviceId, now, maxSeq);
		c.executionCtx.waitUntil(notifyUserDevices(c.env, userId, serverSeq));
	}

	return c.json({ accepted: ctx.accepted, conflicts: ctx.conflicts, serverSeq });
});

syncRoutes.get("/pull", async (c) => {
	const parsedQuery = pullQuerySchema.safeParse({
		cursor: c.req.query("cursor"),
		limit: c.req.query("limit"),
		reset: c.req.query("reset"),
	});
	if (!parsedQuery.success) {
		return c.json(
			{
				error: "INVALID_QUERY_PARAMS",
				message: "Invalid pull query parameters",
				issues: parsedQuery.error.issues,
			},
			400,
		);
	}

	const { cursor, limit, reset } = parsedQuery.data;
	const isResetMode = reset === "1";
	const userId = c.get("userId");
	const deviceId = c.get("deviceId");
	const now = Date.now();
	const db = createDb(c.env.DB);

	const { user, poemRows, templateRows, prefsRow } = await fetchPullSnapshot(db, userId, cursor, limit, isResetMode);
	if (!user) {
		return c.json({ error: "NOT_FOUND", message: "User not found" }, 404);
	}

	const backupSettings = {
		cloudSyncEnabled: user.cloudSyncEnabled,
		driveBackupEnabled: user.driveBackupEnabled,
		backupDeviceId: user.backupDeviceId,
	};

	if (cursor > 0 && cursor < user.tombstonesPurgedBeforeSeq && !isResetMode) {
		return c.json({
			resetRequired: true,
			poems: [],
			templates: [],
			prefs: null,
			nextCursor: 0,
			hasMore: true,
			syncSeq: user.syncSeq,
			serverSeq: user.syncSeq,
			backupSettings,
		});
	}

	const { nextCursor, hasMore } = computeNextCursor(cursor, user.syncSeq, poemRows, templateRows, prefsRow, limit);
	await updateDeviceWatermark(db, userId, deviceId, now, nextCursor);

	return c.json({
		resetRequired: false,
		poems: poemRows.filter((p) => p.syncSeq <= nextCursor),
		templates: templateRows.filter((t) => t.syncSeq <= nextCursor),
		prefs: prefsRow && prefsRow.syncSeq <= nextCursor ? prefsRow : null,
		nextCursor,
		hasMore,
		syncSeq: user.syncSeq,
		serverSeq: user.syncSeq,
		backupSettings,
	});
});
