import { and, asc, eq, inArray, isNotNull, isNull, lte, max, or, sql } from "drizzle-orm";
import { createDb, type DrizzleDb } from "../db/client";
import { assets, poems, sessions, templates, userPrefs, users } from "../db/schema";
import type { AppBindings } from "../types";

export const TOMBSTONE_RETENTION_MS = 30 * 24 * 60 * 60 * 1000; // 30 days
export const ORPHAN_GRACE_MS = 24 * 60 * 60 * 1000; // 24 hours before marking abandoned uploads
const MAX_USERS_PER_RUN = 50;
const MAX_ABANDONED_ASSETS_PER_RUN = 200;
const MAX_EXPIRED_ASSETS_PER_RUN = 200;
const MAX_SESSIONS_PRUNED_PER_RUN = 500;

export async function runTombstoneCleanup(
	env: AppBindings,
	now = Date.now(),
): Promise<{
	purgedUsers: number;
	purgedPoems: number;
	purgedTemplates: number;
	purgedAssets: number;
	purgedSessions: number;
}> {
	const db = createDb(env.DB);
	const cutoff = now - TOMBSTONE_RETENTION_MS;
	const orphanGraceCutoff = now - ORPHAN_GRACE_MS;

	const { purgedUsers, purgedPoems, purgedTemplates } = await purgeExpiredTombstones(db, now, cutoff);
	await markAbandonedAssets(db, now, orphanGraceCutoff);
	const purgedAssets = await purgeExpiredAssets(db, env.ASSETS_BUCKET, cutoff);
	const purgedSessions = await pruneExpiredSessions(db, now, cutoff);

	return { purgedUsers, purgedPoems, purgedTemplates, purgedAssets, purgedSessions };
}

async function purgeExpiredTombstones(db: DrizzleDb, now: number, cutoff: number) {
	const expiredPoems = and(eq(poems.isHardDeleted, true), lte(poems.updatedAt, cutoff));
	const expiredTemplates = and(isNotNull(templates.deletedAt), lte(templates.updatedAt, cutoff));

	const [poemMaxes, templateMaxes] = await db.batch([
		db
			.select({ userId: poems.userId, maxSeq: max(poems.syncSeq) })
			.from(poems)
			.where(expiredPoems)
			.groupBy(poems.userId)
			.orderBy(asc(poems.userId))
			.limit(MAX_USERS_PER_RUN),
		db
			.select({ userId: templates.userId, maxSeq: max(templates.syncSeq) })
			.from(templates)
			.where(expiredTemplates)
			.groupBy(templates.userId)
			.orderBy(asc(templates.userId))
			.limit(MAX_USERS_PER_RUN),
	]);

	const maxSeqByUser = new Map<string, number>();
	for (const row of [...poemMaxes, ...templateMaxes]) {
		const prev = maxSeqByUser.get(row.userId) ?? 0;
		maxSeqByUser.set(row.userId, Math.max(prev, row.maxSeq ?? 0));
	}

	const userIds = Array.from(maxSeqByUser.keys()).toSorted().slice(0, MAX_USERS_PER_RUN);
	let purgedPoems = 0;
	let purgedTemplates = 0;

	for (const userId of userIds) {
		const maxPurgedSeq = maxSeqByUser.get(userId) ?? 0;
		if (maxPurgedSeq <= 0) continue;

		const [, poemRes, templateRes] = await db.batch([
			db
				.update(users)
				.set({
					tombstonesPurgedBeforeSeq: sql`MAX(${users.tombstonesPurgedBeforeSeq}, ${maxPurgedSeq})`,
					tombstonesPurgedAt: now,
					updatedAt: now,
				})
				.where(eq(users.id, userId)),
			db.delete(poems).where(and(eq(poems.userId, userId), expiredPoems, lte(poems.syncSeq, maxPurgedSeq))),
			db.delete(templates).where(and(eq(templates.userId, userId), expiredTemplates, lte(templates.syncSeq, maxPurgedSeq))),
		]);

		purgedPoems += poemRes.meta.changes ?? 0;
		purgedTemplates += templateRes.meta.changes ?? 0;
	}

	return { purgedUsers: userIds.length, purgedPoems, purgedTemplates };
}

/**
 * Sweeps abandoned uploads (uploaded via PUT /assets/:id but never referenced by a push)
 * using the `assets_unreferenced_idx` index. Active, referenced assets are never scanned.
 */
async function markAbandonedAssets(db: DrizzleDb, now: number, orphanGraceCutoff: number) {
	const abandoned = await db
		.select({ userId: assets.userId, assetId: assets.assetId })
		.from(assets)
		.where(and(isNull(assets.referencedAt), isNull(assets.deletedAt), lte(assets.createdAt, orphanGraceCutoff)))
		.orderBy(asc(assets.createdAt))
		.limit(MAX_ABANDONED_ASSETS_PER_RUN)
		.all();

	if (abandoned.length === 0) return;

	const updates = abandoned.map(({ userId, assetId }) =>
		// Re-check references atomically in case a push referenced this asset concurrently
		db
			.update(assets)
			.set({ deletedAt: now })
			.where(
				and(
					eq(assets.userId, userId),
					eq(assets.assetId, assetId),
					isNull(assets.referencedAt),
					isNull(assets.deletedAt),
					lte(assets.createdAt, orphanGraceCutoff),
					sql`NOT EXISTS (SELECT 1 FROM ${userPrefs} WHERE ${userPrefs.userId} = ${userId} AND ${userPrefs.profileAssetId} = ${assetId})`,
					sql`NOT EXISTS (SELECT 1 FROM ${templates} WHERE ${templates.userId} = ${userId} AND ${templates.deletedAt} IS NULL AND instr(${templates.dataJson}, ${assetId}) > 0)`,
				),
			),
	);

	const [first, ...rest] = updates;
	await db.batch([first, ...rest]);
}

async function purgeExpiredAssets(db: DrizzleDb, bucket: R2Bucket, cutoff: number): Promise<number> {
	const expiredAssets = await db
		.select()
		.from(assets)
		.where(and(isNotNull(assets.deletedAt), lte(assets.deletedAt, cutoff)))
		.orderBy(asc(assets.deletedAt), asc(assets.userId), asc(assets.assetId))
		.limit(MAX_EXPIRED_ASSETS_PER_RUN)
		.all();

	const deletes = [];
	for (const asset of expiredAssets) {
		try {
			await bucket.delete(asset.r2Key);
			deletes.push(db.delete(assets).where(and(eq(assets.userId, asset.userId), eq(assets.assetId, asset.assetId))));
		} catch (err) {
			console.error(`Failed to delete R2 asset ${asset.r2Key} during cleanup; will retry:`, err);
		}
	}

	if (deletes.length > 0) {
		const [first, ...rest] = deletes;
		await db.batch([first, ...rest]);
	}

	return deletes.length;
}

async function pruneExpiredSessions(db: DrizzleDb, now: number, cutoff: number): Promise<number> {
	const expiredSessionIds = db
		.select({ id: sessions.id })
		.from(sessions)
		.where(or(lte(sessions.expiresAt, now), and(isNotNull(sessions.revokedAt), lte(sessions.revokedAt, cutoff))))
		.orderBy(asc(sessions.expiresAt))
		.limit(MAX_SESSIONS_PRUNED_PER_RUN);

	const res = await db.delete(sessions).where(inArray(sessions.id, expiredSessionIds)).run();
	return res.meta.changes ?? 0;
}
