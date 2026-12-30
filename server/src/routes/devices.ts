import { Hono } from "hono";
import { z } from "zod";
import { and, eq, isNull, sql } from "drizzle-orm";
import { createDb } from "../db/client";
import { devices, sessions, users } from "../db/schema";
import { requireAuth } from "../middleware/auth";
import { syncUserRateLimit } from "../middleware/rate-limit";
import type { AppEnv } from "../types";

const deviceIdParamSchema = z.string().uuid();

const backupSettingsSchema = z.object({
	cloudSyncEnabled: z.boolean().optional(),
	driveBackupEnabled: z.boolean().optional(),
	backupDeviceId: z.string().uuid().nullable().optional(),
});

export const deviceRoutes = new Hono<AppEnv>();

deviceRoutes.get("/devices", requireAuth, syncUserRateLimit, async (c) => {
	const db = createDb(c.env.DB);
	const userId = c.get("userId");

	const [activeDevices, [user]] = await db.batch([
		db
			.select()
			.from(devices)
			.where(and(eq(devices.userId, userId), isNull(devices.revokedAt))),
		db
			.select({
				cloudSyncEnabled: users.cloudSyncEnabled,
				driveBackupEnabled: users.driveBackupEnabled,
				backupDeviceId: users.backupDeviceId,
			})
			.from(users)
			.where(eq(users.id, userId)),
	]);

	return c.json({
		devices: activeDevices,
		backupSettings: {
			cloudSyncEnabled: user?.cloudSyncEnabled ?? false,
			driveBackupEnabled: user?.driveBackupEnabled ?? false,
			backupDeviceId: user?.backupDeviceId ?? null,
		},
	});
});

deviceRoutes.delete("/devices/:deviceId", requireAuth, syncUserRateLimit, async (c) => {
	const parsedId = deviceIdParamSchema.safeParse(c.req.param("deviceId"));
	if (!parsedId.success) {
		return c.json({ error: "INVALID_DEVICE_ID", message: "deviceId must be a valid UUID" }, 400);
	}

	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const deviceId = parsedId.data;
	const now = Date.now();

	const target = await db
		.select({ id: devices.id })
		.from(devices)
		.where(and(eq(devices.id, deviceId), eq(devices.userId, userId)))
		.get();

	if (!target) {
		return c.json({ error: "NOT_FOUND", message: "Device not found" }, 404);
	}

	await db.batch([
		db
			.update(devices)
			.set({ revokedAt: now })
			.where(and(eq(devices.id, deviceId), eq(devices.userId, userId), isNull(devices.revokedAt))),
		db
			.update(sessions)
			.set({ revokedAt: now })
			.where(and(eq(sessions.deviceId, deviceId), eq(sessions.userId, userId), isNull(sessions.revokedAt))),
		db
			.update(users)
			.set({ backupDeviceId: null, updatedAt: now })
			.where(and(eq(users.id, userId), eq(users.backupDeviceId, deviceId))),
	]);

	return c.json({ ok: true });
});

deviceRoutes.patch("/backup-settings", requireAuth, syncUserRateLimit, async (c) => {
	const parsed = backupSettingsSchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Invalid backup settings payload" }, 400);
	}

	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const callerDeviceId = c.get("deviceId");
	const now = Date.now();

	if (parsed.data.backupDeviceId !== undefined && parsed.data.backupDeviceId !== null) {
		const target = await db
			.select({ id: devices.id })
			.from(devices)
			.where(and(eq(devices.id, parsed.data.backupDeviceId), eq(devices.userId, userId), isNull(devices.revokedAt)))
			.get();

		if (!target) {
			return c.json({ error: "INVALID_DEVICE", message: "Backup device does not exist or is revoked" }, 400);
		}
	}

	const updates: {
		cloudSyncEnabled?: boolean;
		driveBackupEnabled?: boolean;
		backupDeviceId?: string | null | ReturnType<typeof sql<string>>;
		updatedAt?: number;
	} = {};

	if (parsed.data.cloudSyncEnabled !== undefined) {
		updates.cloudSyncEnabled = parsed.data.cloudSyncEnabled;
	}
	if (parsed.data.driveBackupEnabled !== undefined) {
		updates.driveBackupEnabled = parsed.data.driveBackupEnabled;
	}
	if (parsed.data.backupDeviceId !== undefined) {
		updates.backupDeviceId = parsed.data.backupDeviceId;
	} else if (parsed.data.driveBackupEnabled === true) {
		// Auto-claim caller's device atomically if no backup leader is currently assigned
		updates.backupDeviceId = sql<string>`COALESCE(${users.backupDeviceId}, ${callerDeviceId})`;
	}

	if (Object.keys(updates).length === 0) {
		const current = await db
			.select({
				cloudSyncEnabled: users.cloudSyncEnabled,
				driveBackupEnabled: users.driveBackupEnabled,
				backupDeviceId: users.backupDeviceId,
			})
			.from(users)
			.where(eq(users.id, userId))
			.get();

		if (!current) {
			return c.json({ error: "NOT_FOUND", message: "User not found" }, 404);
		}
		return c.json({ backupSettings: current });
	}

	updates.updatedAt = now;

	const [updated] = await db.update(users).set(updates).where(eq(users.id, userId)).returning({
		cloudSyncEnabled: users.cloudSyncEnabled,
		driveBackupEnabled: users.driveBackupEnabled,
		backupDeviceId: users.backupDeviceId,
	});

	if (!updated) {
		return c.json({ error: "NOT_FOUND", message: "User not found" }, 404);
	}

	return c.json({
		backupSettings: updated,
	});
});
