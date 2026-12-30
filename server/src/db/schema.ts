import { sqliteTable, text, integer, uniqueIndex, index, primaryKey, foreignKey } from "drizzle-orm/sqlite-core";

export const users = sqliteTable("users", {
	id: text().primaryKey(), // UUID
	primaryEmail: text().notNull(),
	displayName: text(),
	avatarUrl: text(),
	syncSeq: integer().notNull().default(0),
	tombstonesPurgedBeforeSeq: integer().notNull().default(0),
	tombstonesPurgedAt: integer(),
	cloudSyncEnabled: integer({ mode: "boolean" }).notNull().default(false),
	driveBackupEnabled: integer({ mode: "boolean" }).notNull().default(false),
	backupDeviceId: text(), // logical FK -> devices.id
	createdAt: integer().notNull(),
	updatedAt: integer().notNull(),
});

// Multi-provider login table (v1 uses ?provider=google; ready for 'apple', 'email', multiple Google accounts)
export const authAccounts = sqliteTable(
	"auth_accounts",
	{
		id: text().primaryKey(),
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		provider: text({ enum: ["google", "apple", "email"] }).notNull(),
		providerAccountId: text().notNull(), // Google `sub`, Apple `sub`, etc.
		email: text(),
		createdAt: integer().notNull(),
	},
	(t) => [uniqueIndex("auth_accounts_provider_sub_idx").on(t.provider, t.providerAccountId), index("auth_accounts_user_idx").on(t.userId)],
);

export const devices = sqliteTable(
	"devices",
	{
		id: text().notNull(), // client-generated UUID persisted per install
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		name: text().notNull(),
		platform: text({
			enum: ["android", "ios", "web", "macos", "windows", "linux"],
		}).notNull(),
		appVersion: text(),
		lastSyncedSeq: integer().notNull().default(0),
		lastSeenAt: integer().notNull(),
		revokedAt: integer(),
		createdAt: integer().notNull(),
	},
	(t) => [primaryKey({ columns: [t.userId, t.id] }), index("devices_user_idx").on(t.userId)],
);

export const sessions = sqliteTable(
	"sessions",
	{
		id: text().primaryKey(),
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		deviceId: text().notNull(),
		refreshTokenHash: text().notNull(), // SHA-256 hex
		expiresAt: integer().notNull(),
		revokedAt: integer(),
		createdAt: integer().notNull(),
	},
	(t) => [
		foreignKey({
			columns: [t.userId, t.deviceId],
			foreignColumns: [devices.userId, devices.id],
			name: "sessions_user_device_fk",
		}).onDelete("cascade"),
		uniqueIndex("sessions_refresh_token_hash_unique").on(t.refreshTokenHash),
		index("sessions_user_device_idx").on(t.userId, t.deviceId),
		index("sessions_expires_at_idx").on(t.expiresAt),
	],
);

export const poems = sqliteTable(
	"poems",
	{
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		syncId: text().notNull(),
		title: text().notNull().default(""),
		poem: text().notNull().default(""),
		poemRichJson: text().notNull(), // JSON-encoded Quill Delta ops array
		createdAt: integer(),
		lastEdit: integer(),
		deletedAt: integer(), // soft-delete bin timestamp (NOT a tombstone)
		isHardDeleted: integer({ mode: "boolean" }).notNull().default(false), // permanent delete tombstone (purged 30 days after updatedAt)
		contentHash: text().notNull(),
		version: integer().notNull().default(1),
		syncSeq: integer().notNull(),
		updatedAt: integer().notNull(),
		updatedByDeviceId: text(),
	},
	(t) => [
		primaryKey({ columns: [t.userId, t.syncId] }),
		index("poems_user_seq_idx").on(t.userId, t.syncSeq),
		index("poems_tombstone_cleanup_idx").on(t.isHardDeleted, t.updatedAt),
	],
);

export const templates = sqliteTable(
	"templates",
	{
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		syncId: text().notNull(), // deterministic UUIDs for 5 defaults
		name: text().notNull(),
		dataJson: text().notNull(), // layer tree JSON with image_asset_id instead of image_base64
		isDefault: integer({ mode: "boolean" }).notNull().default(false),
		deletedAt: integer(), // tombstone (purged 30 days after updatedAt)
		contentHash: text().notNull(),
		version: integer().notNull().default(1),
		syncSeq: integer().notNull(),
		updatedAt: integer().notNull(),
		updatedByDeviceId: text(),
	},
	(t) => [
		primaryKey({ columns: [t.userId, t.syncId] }),
		index("templates_user_seq_idx").on(t.userId, t.syncSeq),
		index("templates_tombstone_cleanup_idx").on(t.deletedAt, t.updatedAt),
	],
);

export const userPrefs = sqliteTable("user_prefs", {
	userId: text()
		.primaryKey()
		.references(() => users.id, { onDelete: "cascade" }),
	name: text(),
	profileAssetId: text(), // R2 asset ID for avatar
	theme: text().notNull().default("System Default"),
	accentColor: integer(), // nullable ARGB32
	contentHash: text().notNull(),
	version: integer().notNull().default(1),
	syncSeq: integer().notNull(),
	updatedAt: integer().notNull(),
	updatedByDeviceId: text(),
});

export const assets = sqliteTable(
	"assets",
	{
		userId: text()
			.notNull()
			.references(() => users.id, { onDelete: "cascade" }),
		assetId: text().notNull(), // SHA-256 hex of bytes (content-addressed per user)
		r2Key: text().notNull(), // users/{userId}/{assetId}
		kind: text({ enum: ["profile", "template_bg"] }).notNull(),
		contentType: text().notNull(),
		sizeBytes: integer().notNull(),
		referencedAt: integer(),
		deletedAt: integer(),
		createdAt: integer().notNull(),
	},
	(t) => [
		primaryKey({ columns: [t.userId, t.assetId] }),
		index("assets_cleanup_idx").on(t.deletedAt, t.createdAt),
		index("assets_unreferenced_idx").on(t.referencedAt, t.createdAt),
	],
);
