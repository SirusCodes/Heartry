import { Hono } from "hono";
import { z } from "zod";
import { and, eq, gt, isNull, sql } from "drizzle-orm";
import { createDb } from "../db/client";
import { authAccounts, assets, devices, poems, sessions, templates, userPrefs, users } from "../db/schema";
import { InvalidIdentityTokenError, UnsupportedProviderError, verifyProviderIdentity } from "../lib/auth-providers";
import { generateOpaqueToken, sha256Hex } from "../lib/crypto";
import { ACCESS_TOKEN_TTL_SECONDS, REFRESH_TOKEN_TTL_MS, signAccessToken } from "../lib/jwt";
import { requireAuth } from "../middleware/auth";
import { authIpRateLimit, syncUserRateLimit } from "../middleware/rate-limit";
import type { AppEnv } from "../types";

const providerQuerySchema = z.enum(["google"]);

const loginBodySchema = z.object({
	idToken: z.string().min(1),
	device: z.object({
		id: z.string().uuid(),
		name: z.string().min(1).max(120),
		platform: z.enum(["android", "ios", "web", "macos", "windows", "linux"]),
		appVersion: z.string().max(40).optional(),
	}),
});

const refreshBodySchema = z.object({
	refreshToken: z.string().min(1),
});

const linkBodySchema = z.object({
	idToken: z.string().min(1),
});

function isUniqueConstraintError(err: unknown): boolean {
	const msg = err instanceof Error ? err.message : String(err);
	return /UNIQUE constraint failed/i.test(msg);
}

export const authRoutes = new Hono<AppEnv>();

authRoutes.post("/login", authIpRateLimit, async (c) => {
	const providerParam = providerQuerySchema.safeParse(c.req.query("provider"));
	if (!providerParam.success) {
		return c.json({ error: "UNSUPPORTED_PROVIDER", message: "Invalid or missing provider query parameter" }, 400);
	}

	const parsed = loginBodySchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Invalid login payload", issues: parsed.error.issues }, 400);
	}

	let identity;
	try {
		identity = await verifyProviderIdentity(providerParam.data, parsed.data.idToken, c.env);
	} catch (err) {
		if (err instanceof UnsupportedProviderError) {
			return c.json({ error: "UNSUPPORTED_PROVIDER", message: err.message }, 400);
		}
		if (err instanceof InvalidIdentityTokenError) {
			return c.json({ error: "INVALID_IDENTITY_TOKEN", message: err.message }, 401);
		}
		console.error("Unexpected identity verification error on /login:", err);
		return c.json({ error: "IDENTITY_PROVIDER_UNAVAILABLE", message: "Identity verification service unavailable" }, 503);
	}

	const db = createDb(c.env.DB);
	const now = Date.now();
	const deviceInput = parsed.data.device;

	const existingAccount = await db
		.select()
		.from(authAccounts)
		.where(and(eq(authAccounts.provider, identity.provider), eq(authAccounts.providerAccountId, identity.providerAccountId)))
		.get();

	let userId: string;
	if (existingAccount) {
		userId = existingAccount.userId;
	} else {
		userId = crypto.randomUUID();
		const accountId = crypto.randomUUID();
		try {
			await db.batch([
				db.insert(users).values({
					id: userId,
					primaryEmail: identity.email,
					displayName: identity.name,
					avatarUrl: identity.picture,
					syncSeq: 0,
					tombstonesPurgedBeforeSeq: 0,
					cloudSyncEnabled: false,
					driveBackupEnabled: false,
					backupDeviceId: null,
					createdAt: now,
					updatedAt: now,
				}),
				db.insert(authAccounts).values({
					id: accountId,
					userId,
					provider: identity.provider,
					providerAccountId: identity.providerAccountId,
					email: identity.email,
					createdAt: now,
				}),
			]);
		} catch (err) {
			if (!isUniqueConstraintError(err)) {
				throw err;
			}
			const raced = await db
				.select()
				.from(authAccounts)
				.where(and(eq(authAccounts.provider, identity.provider), eq(authAccounts.providerAccountId, identity.providerAccountId)))
				.get();
			if (!raced) {
				throw err;
			}
			userId = raced.userId;
		}
	}

	// Upsert device scoped by composite (user_id, id)
	await db
		.insert(devices)
		.values({
			id: deviceInput.id,
			userId,
			name: deviceInput.name,
			platform: deviceInput.platform,
			appVersion: deviceInput.appVersion ?? null,
			lastSyncedSeq: 0,
			lastSeenAt: now,
			revokedAt: null,
			createdAt: now,
		})
		.onConflictDoUpdate({
			target: [devices.userId, devices.id],
			set: {
				name: deviceInput.name,
				platform: deviceInput.platform,
				appVersion: deviceInput.appVersion ?? null,
				lastSeenAt: now,
				revokedAt: null,
			},
		});

	// Assign first device as Drive backup leader if enabled and none assigned
	await db
		.update(users)
		.set({ backupDeviceId: deviceInput.id, updatedAt: now })
		.where(and(eq(users.id, userId), eq(users.driveBackupEnabled, true), isNull(users.backupDeviceId)));

	const sessionId = crypto.randomUUID();
	const refreshToken = generateOpaqueToken(32);
	const refreshTokenHash = await sha256Hex(refreshToken);

	await db.insert(sessions).values({
		id: sessionId,
		userId,
		deviceId: deviceInput.id,
		refreshTokenHash,
		expiresAt: now + REFRESH_TOKEN_TTL_MS,
		revokedAt: null,
		createdAt: now,
	});

	const accessToken = await signAccessToken({ sub: userId, did: deviceInput.id, sid: sessionId }, c.env.JWT_SECRET);

	const [[user], [device]] = await db.batch([
		db.select().from(users).where(eq(users.id, userId)),
		db
			.select()
			.from(devices)
			.where(and(eq(devices.userId, userId), eq(devices.id, deviceInput.id))),
	]);

	return c.json({
		accessToken,
		refreshToken,
		expiresIn: ACCESS_TOKEN_TTL_SECONDS,
		user: user
			? {
					id: user.id,
					primaryEmail: user.primaryEmail,
					displayName: user.displayName,
					avatarUrl: user.avatarUrl,
				}
			: null,
		device,
		backupSettings: {
			cloudSyncEnabled: user?.cloudSyncEnabled ?? false,
			driveBackupEnabled: user?.driveBackupEnabled ?? false,
			backupDeviceId: user?.backupDeviceId ?? null,
		},
	});
});

authRoutes.post("/refresh", authIpRateLimit, async (c) => {
	const parsed = refreshBodySchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Missing refreshToken" }, 400);
	}

	const db = createDb(c.env.DB);
	const now = Date.now();
	const currentHash = await sha256Hex(parsed.data.refreshToken);

	const session = await db
		.select({
			id: sessions.id,
			userId: sessions.userId,
			deviceId: sessions.deviceId,
			expiresAt: sessions.expiresAt,
			revokedAt: sessions.revokedAt,
			deviceRevokedAt: devices.revokedAt,
		})
		.from(sessions)
		.innerJoin(devices, and(eq(sessions.deviceId, devices.id), eq(devices.userId, sessions.userId)))
		.where(eq(sessions.refreshTokenHash, currentHash))
		.get();

	if (!session || session.revokedAt !== null || session.deviceRevokedAt !== null || session.expiresAt <= now) {
		return c.json({ error: "UNAUTHORIZED", message: "Invalid or expired refresh token" }, 401);
	}

	const nextRefreshToken = generateOpaqueToken(32);
	const nextRefreshTokenHash = await sha256Hex(nextRefreshToken);
	const nextExpiresAt = now + REFRESH_TOKEN_TTL_MS;

	const rotateRes = await db
		.update(sessions)
		.set({ refreshTokenHash: nextRefreshTokenHash, expiresAt: nextExpiresAt })
		.where(and(eq(sessions.id, session.id), eq(sessions.refreshTokenHash, currentHash), isNull(sessions.revokedAt)))
		.run();

	if ((rotateRes.meta.changes ?? 0) !== 1) {
		// Concurrent rotation / potential refresh-token reuse: revoke session family
		await db
			.update(sessions)
			.set({ revokedAt: now })
			.where(and(eq(sessions.userId, session.userId), eq(sessions.deviceId, session.deviceId), isNull(sessions.revokedAt)));
		return c.json({ error: "UNAUTHORIZED", message: "Refresh token already rotated" }, 401);
	}

	await db
		.update(devices)
		.set({ lastSeenAt: now })
		.where(and(eq(devices.userId, session.userId), eq(devices.id, session.deviceId)));

	const accessToken = await signAccessToken({ sub: session.userId, did: session.deviceId, sid: session.id }, c.env.JWT_SECRET);

	return c.json({
		accessToken,
		refreshToken: nextRefreshToken,
		expiresIn: ACCESS_TOKEN_TTL_SECONDS,
	});
});

authRoutes.post("/logout", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const sessionId = c.get("sessionId");
	const now = Date.now();
	await db.update(sessions).set({ revokedAt: now }).where(eq(sessions.id, sessionId));
	return c.json({ ok: true });
});

authRoutes.get("/me", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const deviceId = c.get("deviceId");

	const [[user], accounts, [device]] = await db.batch([
		db.select().from(users).where(eq(users.id, userId)),
		db
			.select({
				id: authAccounts.id,
				provider: authAccounts.provider,
				email: authAccounts.email,
				createdAt: authAccounts.createdAt,
			})
			.from(authAccounts)
			.where(eq(authAccounts.userId, userId)),
		db
			.select()
			.from(devices)
			.where(and(eq(devices.userId, userId), eq(devices.id, deviceId))),
	]);

	if (!user) {
		return c.json({ error: "NOT_FOUND", message: "User not found" }, 404);
	}

	return c.json({
		user: {
			id: user.id,
			primaryEmail: user.primaryEmail,
			displayName: user.displayName,
			avatarUrl: user.avatarUrl,
		},
		authAccounts: accounts,
		device,
		backupSettings: {
			cloudSyncEnabled: user.cloudSyncEnabled,
			driveBackupEnabled: user.driveBackupEnabled,
			backupDeviceId: user.backupDeviceId,
		},
	});
});

authRoutes.get("/accounts", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const accounts = await db
		.select({
			id: authAccounts.id,
			provider: authAccounts.provider,
			email: authAccounts.email,
			createdAt: authAccounts.createdAt,
		})
		.from(authAccounts)
		.where(eq(authAccounts.userId, userId))
		.all();
	return c.json({ accounts });
});

// TODO: Reconsider having linking
authRoutes.post("/link", requireAuth, syncUserRateLimit, async (c) => {
	const providerParam = providerQuerySchema.safeParse(c.req.query("provider"));
	if (!providerParam.success) {
		return c.json({ error: "UNSUPPORTED_PROVIDER", message: "Invalid or missing provider query parameter" }, 400);
	}

	const parsed = linkBodySchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Invalid link payload" }, 400);
	}

	let identity;
	try {
		identity = await verifyProviderIdentity(providerParam.data, parsed.data.idToken, c.env);
	} catch (err) {
		if (err instanceof UnsupportedProviderError) {
			return c.json({ error: "UNSUPPORTED_PROVIDER", message: err.message }, 400);
		}
		if (err instanceof InvalidIdentityTokenError) {
			return c.json({ error: "INVALID_IDENTITY_TOKEN", message: err.message }, 401);
		}
		console.error("Unexpected identity verification error on /link:", err);
		return c.json({ error: "IDENTITY_PROVIDER_UNAVAILABLE", message: "Identity verification service unavailable" }, 503);
	}

	const db = createDb(c.env.DB);
	const userId = c.get("userId");

	const existing = await db
		.select()
		.from(authAccounts)
		.where(and(eq(authAccounts.provider, identity.provider), eq(authAccounts.providerAccountId, identity.providerAccountId)))
		.get();

	if (existing) {
		if (existing.userId !== userId) {
			return c.json(
				{
					error: "ACCOUNT_ALREADY_LINKED",
					message: "This sign-in account is already linked to another Heartry user",
				},
				409,
			);
		}
		return c.json({
			account: {
				id: existing.id,
				provider: existing.provider,
				email: existing.email,
				createdAt: existing.createdAt,
			},
			alreadyLinked: true,
		});
	}

	const account = {
		id: crypto.randomUUID(),
		userId,
		provider: identity.provider,
		providerAccountId: identity.providerAccountId,
		email: identity.email,
		createdAt: Date.now(),
	};

	try {
		await db.insert(authAccounts).values(account);
	} catch (err) {
		if (!isUniqueConstraintError(err)) {
			throw err;
		}
		const raced = await db
			.select()
			.from(authAccounts)
			.where(and(eq(authAccounts.provider, identity.provider), eq(authAccounts.providerAccountId, identity.providerAccountId)))
			.get();
		if (!raced) {
			throw err;
		}
		if (raced.userId !== userId) {
			return c.json(
				{
					error: "ACCOUNT_ALREADY_LINKED",
					message: "This sign-in account is already linked to another Heartry user",
				},
				409,
			);
		}
		return c.json({
			account: {
				id: raced.id,
				provider: raced.provider,
				email: raced.email,
				createdAt: raced.createdAt,
			},
			alreadyLinked: true,
		});
	}

	return c.json(
		{
			account: {
				id: account.id,
				provider: account.provider,
				email: account.email,
				createdAt: account.createdAt,
			},
			alreadyLinked: false,
		},
		200,
	);
});

authRoutes.delete("/accounts/:accountId", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const accountId = c.req.param("accountId");

	const delRes = await db
		.delete(authAccounts)
		.where(
			and(
				eq(authAccounts.id, accountId),
				eq(authAccounts.userId, userId),
				gt(sql<number>`(SELECT COUNT(*) FROM ${authAccounts} WHERE ${authAccounts.userId} = ${userId})`, 1),
			),
		)
		.run();

	if ((delRes.meta.changes ?? 0) === 1) {
		return c.json({ ok: true });
	}

	const target = await db
		.select({ id: authAccounts.id })
		.from(authAccounts)
		.where(and(eq(authAccounts.id, accountId), eq(authAccounts.userId, userId)))
		.get();

	if (!target) {
		return c.json({ error: "NOT_FOUND", message: "Linked account not found" }, 404);
	}

	return c.json(
		{
			error: "CANNOT_UNLINK_LAST_ACCOUNT",
			message: "Cannot unlink the last remaining sign-in method",
		},
		400,
	);
});

async function deleteUserR2Objects(bucket: R2Bucket, userId: string): Promise<number> {
	const prefix = `users/${userId}/`;
	let cursor: string | undefined;
	let deletedCount = 0;

	do {
		const listed = await bucket.list({ prefix, limit: 1000, cursor });
		const keys = listed.objects.map((obj) => obj.key);
		if (keys.length > 0) {
			await bucket.delete(keys);
			deletedCount += keys.length;
		}
		cursor = listed.truncated ? listed.cursor : undefined;
	} while (cursor);

	return deletedCount;
}

authRoutes.delete("/account", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const userId = c.get("userId");

	const existingUser = await db.select({ id: users.id }).from(users).where(eq(users.id, userId)).get();
	if (!existingUser) {
		return c.json({ error: "NOT_FOUND", message: "User not found" }, 404);
	}

	// Delete R2 objects before removing the D1 user row so a transient R2 failure
	// leaves the account intact and allows the user to retry cleanly.
	const deletedAssets = await deleteUserR2Objects(c.env.ASSETS_BUCKET, userId);

	// Explicitly delete child tables before users in one batch so cleanup does not
	// depend on PRAGMA foreign_keys state in D1.
	await db.batch([
		db.delete(sessions).where(eq(sessions.userId, userId)),
		db.delete(devices).where(eq(devices.userId, userId)),
		db.delete(authAccounts).where(eq(authAccounts.userId, userId)),
		db.delete(poems).where(eq(poems.userId, userId)),
		db.delete(templates).where(eq(templates.userId, userId)),
		db.delete(userPrefs).where(eq(userPrefs.userId, userId)),
		db.delete(assets).where(eq(assets.userId, userId)),
		db.delete(users).where(eq(users.id, userId)),
	]);

	return c.json({ ok: true, deletedAssets });
});
