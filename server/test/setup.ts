import migration0Sql from "../drizzle/0000_thick_ezekiel_stane.sql?raw";
import migration1Sql from "../drizzle/0001_silly_quentin_quire.sql?raw";
import migration2Sql from "../drizzle/0002_black_thunderbolt.sql?raw";
import { vi } from "vitest";
import type { AppBindings } from "../src/types";

export const MIGRATION_0_SQL = migration0Sql;
export const MIGRATION_1_SQL = migration1Sql;
export const MIGRATION_2_SQL = migration2Sql;

export async function runSqlStatements(d1: D1Database, sql: string): Promise<void> {
	const cleaned = sql.replaceAll("--> statement-breakpoint", "").trim();
	const statements = cleaned
		.split(";")
		.map((s) => s.trim())
		.filter(Boolean);
	for (const stmt of statements) {
		await d1.prepare(stmt).run();
	}
}

export async function applyMigrations(d1: D1Database): Promise<void> {
	const tables = await d1.prepare("SELECT name FROM sqlite_master WHERE type='table' AND name='users'").all<{ name: string }>();
	if ((tables.results ?? []).length === 0) {
		await runSqlStatements(d1, migration0Sql);
	}

	const cols = await d1.prepare("PRAGMA table_info(users)").all<{ name: string }>();
	const hasCloudSync = (cols.results ?? []).some((c) => c.name === "cloud_sync_enabled");
	if (!hasCloudSync) {
		await runSqlStatements(d1, migration1Sql);
	}

	const devCols = await d1.prepare("PRAGMA table_info(devices)").all<{ name: string; pk: number }>();
	const pkCols = (devCols.results ?? []).filter((c) => c.pk > 0);
	const hasCompositePk = pkCols.length === 2 && pkCols.some((c) => c.name === "user_id") && pkCols.some((c) => c.name === "id");
	if (!hasCompositePk) {
		await runSqlStatements(d1, migration2Sql);
	}
}

export async function resetDatabase(d1: D1Database): Promise<void> {
	await applyMigrations(d1);
	await d1.batch([
		d1.prepare("DELETE FROM assets"),
		d1.prepare("DELETE FROM user_prefs"),
		d1.prepare("DELETE FROM templates"),
		d1.prepare("DELETE FROM poems"),
		d1.prepare("DELETE FROM sessions"),
		d1.prepare("DELETE FROM devices"),
		d1.prepare("DELETE FROM auth_accounts"),
		d1.prepare("DELETE FROM users"),
	]);
}

export function createTestEnv(baseEnv: Record<string, unknown>): AppBindings {
	return {
		...(baseEnv as unknown as AppBindings),
		GOOGLE_CLIENT_ID: "test-google-client-id",
		GOOGLE_CLIENT_SECRET: "test-google-secret",
		GOOGLE_ALLOWED_CLIENT_IDS: "test-android-client-id",
		JWT_SECRET: "test-jwt-secret-that-is-at-least-32-bytes-long",
	};
}

export function mockGoogleIdentityVerifier(
	tokens: Record<string, { sub: string; email: string; name?: string | null; picture?: string | null }>,
) {
	return vi.mock("../src/lib/auth-providers", async (importOriginal) => {
		const original = await importOriginal<typeof import("../src/lib/auth-providers")>();
		return {
			...original,
			verifyProviderIdentity: vi.fn(async (provider: string, idToken: string) => {
				if (provider !== "google") {
					throw new original.UnsupportedProviderError(provider);
				}
				const entry = tokens[idToken];
				if (!entry) {
					throw new original.InvalidIdentityTokenError("Unknown mock token");
				}
				return {
					provider: "google" as const,
					providerAccountId: entry.sub,
					email: entry.email,
					name: entry.name ?? null,
					picture: entry.picture ?? null,
				};
			}),
		};
	});
}
