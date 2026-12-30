import migration0Sql from "../drizzle/0000_init.sql?raw";
import { vi } from "vitest";
import type { AppBindings } from "../src/types";

export const MIGRATION_0_SQL = migration0Sql;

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

const allowAllRateLimiter: RateLimit = {
	limit: async () => ({ success: true }),
};

export function createTestEnv(baseEnv: Record<string, unknown>): AppBindings {
	return {
		...(baseEnv as unknown as AppBindings),
		AUTH_RATE_LIMITER: allowAllRateLimiter,
		SYNC_RATE_LIMITER: allowAllRateLimiter,
		ASSET_UPLOAD_RATE_LIMITER: allowAllRateLimiter,
		GOOGLE_CLIENT_ID: "test-google-client-id",
		GOOGLE_CLIENT_SECRET: "test-google-secret",
		GOOGLE_ALLOWED_CLIENT_IDS: "test-android-client-id",
		JWT_SECRET: "test-jwt-secret-that-is-at-least-32-bytes-long",
	};
}

export function mockGoogleIdentityVerifier(
	tokens: Record<string, { sub: string; email: string; name?: string | null; picture?: string | null }>,
) {
	return vi.doMock("../src/lib/auth-providers", async (importOriginal) => {
		const original = await importOriginal<typeof import("../src/lib/auth-providers")>();
		return {
			...original,
			verifyProviderIdentity: vi.fn<typeof original.verifyProviderIdentity>(async (provider: string, idToken: string) => {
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
