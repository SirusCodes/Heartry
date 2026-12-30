import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { ORPHAN_GRACE_MS, TOMBSTONE_RETENTION_MS, runTombstoneCleanup } from "../src/jobs/cleanup-tombstones";
import { sha256Hex } from "../src/lib/crypto";
import { signAccessToken, verifyAccessToken } from "../src/lib/jwt";
import { MIGRATION_0_SQL, MIGRATION_1_SQL, MIGRATION_2_SQL, createTestEnv, resetDatabase, runSqlStatements } from "./setup";

const mockUsers: Record<string, { sub: string; email: string; name: string }> = {
	"tok-alice": { sub: "sub-alice", email: "alice@example.com", name: "Alice" },
	"tok-alice-2": { sub: "sub-alice-2", email: "alice2@example.com", name: "Alice 2" },
	"tok-bob": { sub: "sub-bob", email: "bob@example.com", name: "Bob" },
};

vi.mock("../src/lib/auth-providers", async (importOriginal) => {
	const actual = await importOriginal<typeof import("../src/lib/auth-providers")>();
	return {
		...actual,
		verifyProviderIdentity: vi.fn(async (provider: string, idToken: string) => {
			if (provider !== "google") {
				throw new actual.UnsupportedProviderError(provider);
			}
			if (idToken === "tok-jwks-down") {
				throw new Error("JWKS endpoint unreachable");
			}
			const u = mockUsers[idToken];
			if (!u) {
				throw new actual.InvalidIdentityTokenError("Invalid mock idToken");
			}
			return {
				provider: "google" as const,
				providerAccountId: u.sub,
				email: u.email,
				name: u.name,
				picture: null,
			};
		}),
	};
});

const testEnv = createTestEnv(env as unknown as Record<string, unknown>);

const PNG_HEADER = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const JPEG_HEADER = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
const WEBP_HEADER = new Uint8Array([0x52, 0x49, 0x46, 0x46, 0x10, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50]);

function concatBytes(a: Uint8Array, b: Uint8Array): Uint8Array {
	const out = new Uint8Array(a.byteLength + b.byteLength);
	out.set(a, 0);
	out.set(b, a.byteLength);
	return out;
}

async function api(path: string, init?: RequestInit) {
	const req = new Request(`http://example.com${path}`, init);
	const ctx = createExecutionContext();
	const res = await worker.fetch(req, testEnv, ctx);
	await waitOnExecutionContext(ctx);
	return res;
}

async function login(token: string, deviceId: string, platform: "android" | "ios" | "web" | "macos" | "windows" | "linux" = "android") {
	const res = await api("/api/v1/auth/login?provider=google", {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({
			idToken: token,
			device: { id: deviceId, name: `Device ${platform}`, platform },
		}),
	});
	expect(res.status).toBe(200);
	return (await res.json()) as {
		accessToken: string;
		refreshToken: string;
		user: { id: string };
		device: { id: string; userId: string; platform: string };
		backupSettings: {
			cloudSyncEnabled: boolean;
			driveBackupEnabled: boolean;
			backupDeviceId: string | null;
		};
	};
}

describe("Server regression suite", () => {
	beforeEach(async () => {
		vi.restoreAllMocks();
		await resetDatabase(testEnv.DB);
	});

	it("migrates populated 0000 -> 0001 -> 0002 with zero child row loss and composite devices PK", async () => {
		// Drop all tables to start from a completely clean slate
		for (const table of ["assets", "user_prefs", "templates", "poems", "sessions", "devices", "auth_accounts", "users"]) {
			await testEnv.DB.prepare(`DROP TABLE IF EXISTS ${table}`).run();
		}

		await runSqlStatements(testEnv.DB, MIGRATION_0_SQL);

		const now = Date.now();
		await testEnv.DB.batch([
			testEnv.DB.prepare(
				`INSERT INTO users (id, primary_email, display_name, avatar_url, sync_seq, tombstones_purged_before_seq, drive_backup_enabled, backup_device_id, created_at, updated_at)
				 VALUES ('u1', 'u1@example.com', 'User 1', NULL, 5, 0, 1, 'd1', ?, ?)`,
			).bind(now, now),
			testEnv.DB.prepare(
				`INSERT INTO auth_accounts (id, user_id, provider, provider_account_id, email, created_at)
				 VALUES ('a1', 'u1', 'google', 'sub-1', 'u1@example.com', ?)`,
			).bind(now),
			testEnv.DB.prepare(
				`INSERT INTO devices (id, user_id, name, platform, last_synced_seq, last_seen_at, created_at)
				 VALUES ('d1', 'u1', 'Phone', 'android', 5, ?, ?)`,
			).bind(now, now),
			testEnv.DB.prepare(
				`INSERT INTO sessions (id, user_id, device_id, refresh_token_hash, expires_at, created_at)
				 VALUES ('s1', 'u1', 'd1', 'hash-1', ?, ?)`,
			).bind(now + 60_000, now),
			testEnv.DB.prepare(
				`INSERT INTO poems (user_id, sync_id, title, poem, poem_rich_json, content_hash, version, sync_seq, updated_at)
				 VALUES ('u1', 'p1', 'Title', 'Body', '[]', 'ch1', 1, 1, ?)`,
			).bind(now),
			testEnv.DB.prepare(
				`INSERT INTO templates (user_id, sync_id, name, data_json, is_default, content_hash, version, sync_seq, updated_at)
				 VALUES ('u1', 't1', 'Tpl', '{}', 1, 'ch2', 1, 2, ?)`,
			).bind(now),
			testEnv.DB.prepare(
				`INSERT INTO user_prefs (user_id, name, theme, content_hash, version, sync_seq, updated_at)
				 VALUES ('u1', 'User 1', 'Dark', 'ch3', 1, 3, ?)`,
			).bind(now),
			testEnv.DB.prepare(
				`INSERT INTO assets (user_id, asset_id, r2_key, kind, content_type, size_bytes, created_at)
				 VALUES ('u1', '${"a".repeat(64)}', 'users/u1/${"a".repeat(64)}', 'profile', 'image/png', 100, ?)`,
			).bind(now),
		]);

		// Apply 0001 on the populated DB and verify zero child row loss
		await runSqlStatements(testEnv.DB, MIGRATION_1_SQL);
		const countsAfter1 = await Promise.all([
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM users").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM auth_accounts").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM devices").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM sessions").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM poems").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM templates").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM user_prefs").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM assets").first<{ c: number }>(),
		]);
		expect(
			countsAfter1.map((r) => r?.c),
			"after 0001",
		).toEqual([1, 1, 1, 1, 1, 1, 1, 1]);

		// Apply 0002 on the populated DB and verify zero child row loss
		await runSqlStatements(testEnv.DB, MIGRATION_2_SQL);

		// Verify zero child row loss across all 8 tables
		const counts = await Promise.all([
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM users").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM auth_accounts").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM devices").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM sessions").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM poems").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM templates").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM user_prefs").first<{ c: number }>(),
			testEnv.DB.prepare("SELECT COUNT(*) AS c FROM assets").first<{ c: number }>(),
		]);
		expect(counts.map((r) => r?.c)).toEqual([1, 1, 1, 1, 1, 1, 1, 1]);

		// Verify composite PK on devices (user_id, id)
		const devInfo = await testEnv.DB.prepare("PRAGMA table_info(devices)").all<{
			name: string;
			pk: number;
		}>();
		const pkCols = (devInfo.results ?? [])
			.filter((c) => c.pk > 0)
			.sort((a, b) => a.pk - b.pk)
			.map((c) => c.name);
		expect(pkCols).toEqual(["user_id", "id"]);

		// Verify foreign_key_check is completely clean
		const fkCheck = await testEnv.DB.prepare("PRAGMA foreign_key_check").all();
		expect(fkCheck.results ?? []).toEqual([]);

		// Verify new cleanup indexes exist
		const indexes = await testEnv.DB.prepare(
			"SELECT name FROM sqlite_master WHERE type='index' AND name IN ('assets_cleanup_idx', 'sessions_expires_at_idx')",
		).all<{ name: string }>();
		expect((indexes.results ?? []).map((r) => r.name).sort()).toEqual(["assets_cleanup_idx", "sessions_expires_at_idx"]);

		// Verify cloud_sync_enabled was backfilled to 1 for user with sync_seq = 5
		const userRow = await testEnv.DB.prepare("SELECT cloud_sync_enabled FROM users WHERE id = ?")
			.bind("u1")
			.first<{ cloud_sync_enabled: number }>();
		expect(userRow?.cloud_sync_enabled).toBe(1);
	});

	it("isolates devices by composite (user_id, id) across users and accepts desktop platforms", async () => {
		const sharedDeviceId = "11111111-1111-4111-8111-111111111111";
		const alice = await login("tok-alice", sharedDeviceId, "macos");
		const bob = await login("tok-bob", sharedDeviceId, "linux");
		const bobWin = await login("tok-bob", "22222222-2222-4222-8222-222222222222", "windows");

		expect(alice.device.platform).toBe("macos");
		expect(bob.device.platform).toBe("linux");
		expect(bobWin.device.platform).toBe("windows");

		// Revoking Alice's device must NOT affect Bob's device with the same UUID
		const revokeAlice = await api(`/api/v1/devices/${sharedDeviceId}`, {
			method: "DELETE",
			headers: { Authorization: `Bearer ${alice.accessToken}` },
		});
		expect(revokeAlice.status).toBe(200);

		// Alice's token is now revoked
		expect(
			(
				await api("/api/v1/auth/me", {
					headers: { Authorization: `Bearer ${alice.accessToken}` },
				})
			).status,
		).toBe(401);

		// Bob's session on the same device UUID stays active
		const bobMe = await api("/api/v1/auth/me", {
			headers: { Authorization: `Bearer ${bob.accessToken}` },
		});
		expect(bobMe.status).toBe(200);
	});

	it("returns 503 on unexpected JWKS/provider errors instead of 401", async () => {
		const loginRes = await api("/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "tok-jwks-down",
				device: {
					id: "11111111-1111-4111-8111-111111111111",
					name: "Test",
					platform: "android",
				},
			}),
		});
		expect(loginRes.status).toBe(503);

		const alice = await login("tok-alice", "11111111-1111-4111-8111-111111111111");
		const linkRes = await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({ idToken: "tok-jwks-down" }),
		});
		expect(linkRes.status).toBe(503);
	});

	it("enforces atomic DELETE /auth/accounts/:id so concurrent unlinks leave one account", async () => {
		const alice = await login("tok-alice", "11111111-1111-4111-8111-111111111111");
		const linkRes = await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({ idToken: "tok-alice-2" }),
		});
		expect(linkRes.status).toBe(200);

		const accountsRes = (await (
			await api("/api/v1/auth/accounts", {
				headers: { Authorization: `Bearer ${alice.accessToken}` },
			})
		).json()) as { accounts: Array<{ id: string }> };
		expect(accountsRes.accounts).toHaveLength(2);

		const [res1, res2] = await Promise.all([
			api(`/api/v1/auth/accounts/${accountsRes.accounts[0].id}`, {
				method: "DELETE",
				headers: { Authorization: `Bearer ${alice.accessToken}` },
			}),
			api(`/api/v1/auth/accounts/${accountsRes.accounts[1].id}`, {
				method: "DELETE",
				headers: { Authorization: `Bearer ${alice.accessToken}` },
			}),
		]);
		const statuses = [res1.status, res2.status].sort();
		expect(statuses).toEqual([200, 400]);

		const remaining = (await (
			await api("/api/v1/auth/accounts", {
				headers: { Authorization: `Bearer ${alice.accessToken}` },
			})
		).json()) as { accounts: Array<{ id: string }> };
		expect(remaining.accounts).toHaveLength(1);
	});

	it("stamps server updatedAt, returns status: purged, rejects invalid push/pull inputs and enforces body caps", async () => {
		const alice = await login("tok-alice", "11111111-1111-4111-8111-111111111111");
		const headers = {
			Authorization: `Bearer ${alice.accessToken}`,
			"Content-Type": "application/json",
		};

		// Strict Zod validation on GET /pull query params
		for (const query of ["cursor=-1", "cursor=abc", "limit=0", "limit=101", "reset=2"]) {
			const res = await api(`/api/v1/sync/pull?${query}`, { headers });
			expect(res.status).toBe(400);
		}

		// Duplicate syncId rejected
		const dupId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1";
		const dupRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers,
			body: JSON.stringify({
				poems: [
					{ syncId: dupId, baseVersion: 0, title: "A", poem: "", poemRichJson: "[]" },
					{ syncId: dupId, baseVersion: 0, title: "B", poem: "", poemRichJson: "[]" },
				],
			}),
		});
		expect(dupRes.status).toBe(400);
		expect(((await dupRes.json()) as { error: string }).error).toBe("DUPLICATE_SYNC_ID");

		// isHardDeleted: true requires deletedAt != null
		const badHardDel = await api("/api/v1/sync/push", {
			method: "POST",
			headers,
			body: JSON.stringify({
				poems: [
					{
						syncId: dupId,
						baseVersion: 0,
						title: "A",
						poem: "",
						poemRichJson: "[]",
						deletedAt: null,
						isHardDeleted: true,
					},
				],
			}),
		});
		expect(badHardDel.status).toBe(400);

		// accentColor out of 32-bit bounds rejected
		const badAccent = await api("/api/v1/sync/push", {
			method: "POST",
			headers,
			body: JSON.stringify({
				prefs: { baseVersion: 0, theme: "Dark", accentColor: 0x1_0000_0000 },
			}),
		});
		expect(badAccent.status).toBe(400);

		// Deeply nested template JSON rejected cleanly (no stack overflow)
		let deepJson = "{}";
		for (let i = 0; i < 40; i++) {
			deepJson = `{"child":${deepJson}}`;
		}
		const deepRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers,
			body: JSON.stringify({
				templates: [
					{
						syncId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1",
						baseVersion: 0,
						name: "Deep",
						dataJson: deepJson,
					},
				],
			}),
		});
		expect(deepRes.status).toBe(400);

		// Streaming 10 MiB body cap on /sync/push returns 413
		const hugeStream = new ReadableStream({
			start(controller) {
				const chunk = new Uint8Array(1024 * 1024);
				chunk.fill(0x20);
				for (let i = 0; i < 11; i++) {
					controller.enqueue(chunk);
				}
				controller.close();
			},
		});
		const hugeReq = new Request("http://example.com/api/v1/sync/push", {
			method: "POST",
			headers,
			body: hugeStream,
			// @ts-expect-error duplex required by fetch for streaming bodies
			duplex: "half",
		});
		const hugeCtx = createExecutionContext();
		const hugeRes = await worker.fetch(hugeReq, testEnv, hugeCtx);
		await waitOnExecutionContext(hugeCtx);
		expect(hugeRes.status).toBe(413);

		// status: 'purged' when !existing && baseVersion > 0 and not a delete
		const purgedRes = (await (
			await api("/api/v1/sync/push", {
				method: "POST",
				headers,
				body: JSON.stringify({
					poems: [
						{
							syncId: "cccccccc-cccc-4ccc-8ccc-ccccccccccc1",
							baseVersion: 2,
							title: "Ghost",
							poem: "Body",
							poemRichJson: "[]",
							isHardDeleted: false,
						},
					],
					templates: [
						{
							syncId: "dddddddd-dddd-4ddd-8ddd-ddddddddddd1",
							baseVersion: 3,
							name: "Ghost Tpl",
							dataJson: "{}",
							deletedAt: null,
						},
					],
				}),
			})
		).json()) as {
			conflicts: Array<{ entityType: string; syncId: string; serverRecord: null; status: string }>;
		};
		expect(purgedRes.conflicts).toEqual([
			{
				entityType: "poem",
				syncId: "cccccccc-cccc-4ccc-8ccc-ccccccccccc1",
				serverRecord: null,
				status: "purged",
			},
			{
				entityType: "template",
				syncId: "dddddddd-dddd-4ddd-8ddd-ddddddddddd1",
				serverRecord: null,
				status: "purged",
			},
		]);

		// Client sends ancient updatedAt=1000 for a hard-deleted poem; server stamps Date.now()
		const before = Date.now();
		const tombstonePush = await api("/api/v1/sync/push", {
			method: "POST",
			headers,
			body: JSON.stringify({
				poems: [
					{
						syncId: dupId,
						baseVersion: 0,
						title: "Tomb",
						poem: "",
						poemRichJson: "[]",
						deletedAt: 1000,
						isHardDeleted: true,
						updatedAt: 1000,
					},
				],
			}),
		});
		expect(tombstonePush.status).toBe(200);
		const stored = await testEnv.DB.prepare("SELECT updated_at FROM poems WHERE user_id = ? AND sync_id = ?")
			.bind(alice.user.id, dupId)
			.first<{ updated_at: number }>();
		expect(stored?.updated_at).toBeGreaterThanOrEqual(before);

		// Cleanup right now must NOT purge it despite client's updatedAt=1000
		const cleanupNow = await runTombstoneCleanup(testEnv, Date.now() + 1000);
		expect(cleanupNow.purgedPoems).toBe(0);
	});

	it("validates asset magic bytes, X-Asset-Kind, 5 MiB stream cap, security headers, 304, and revive", async () => {
		const alice = await login("tok-alice", "11111111-1111-4111-8111-111111111111");
		const pngBytes = concatBytes(PNG_HEADER, new Uint8Array([1, 2, 3, 4]));
		const pngId = await sha256Hex(pngBytes);
		const webpBytes = concatBytes(WEBP_HEADER, new Uint8Array([5, 6, 7, 8]));
		const webpId = await sha256Hex(webpBytes);
		const jpegBytes = concatBytes(JPEG_HEADER, new Uint8Array([9, 10]));
		const jpegId = await sha256Hex(jpegBytes);

		// Invalid X-Asset-Kind -> 400
		const badKind = await api(`/api/v1/assets/${pngId}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
				"X-Asset-Kind": "malware",
			},
			body: pngBytes,
		});
		expect(badKind.status).toBe(400);

		// Magic bytes mismatch (JPEG bytes declared as image/png) -> 400
		const badMagic = await api(`/api/v1/assets/${jpegId}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: jpegBytes,
		});
		expect(badMagic.status).toBe(400);

		// Valid PNG and WebP uploads succeed
		expect(
			(
				await api(`/api/v1/assets/${pngId}`, {
					method: "PUT",
					headers: {
						Authorization: `Bearer ${alice.accessToken}`,
						"Content-Type": "image/png",
						"X-Asset-Kind": "template_bg",
					},
					body: pngBytes,
				})
			).status,
		).toBe(200);
		expect(
			(
				await api(`/api/v1/assets/${webpId}`, {
					method: "PUT",
					headers: {
						Authorization: `Bearer ${alice.accessToken}`,
						"Content-Type": "image/webp",
					},
					body: webpBytes,
				})
			).status,
		).toBe(200);

		// Streaming 5 MiB cap returns 413
		const overLimit = new ReadableStream({
			start(controller) {
				const chunk = new Uint8Array(1024 * 1024);
				for (let i = 0; i < 6; i++) controller.enqueue(chunk);
				controller.close();
			},
		});
		const bigReq = new Request(`http://example.com/api/v1/assets/${pngId}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: overLimit,
			// @ts-expect-error duplex required by fetch for streaming bodies
			duplex: "half",
		});
		const bigCtx = createExecutionContext();
		const bigRes = await worker.fetch(bigReq, testEnv, bigCtx);
		await waitOnExecutionContext(bigCtx);
		expect(bigRes.status).toBe(413);

		// GET returns security headers + ETag and supports If-None-Match -> 304
		const getRes = await api(`/api/v1/assets/${pngId}`, {
			headers: { Authorization: `Bearer ${alice.accessToken}` },
		});
		expect(getRes.status).toBe(200);
		expect(getRes.headers.get("X-Content-Type-Options")).toBe("nosniff");
		expect(getRes.headers.get("Content-Security-Policy")).toBe("default-src 'none'; sandbox");
		const etag = getRes.headers.get("ETag");
		expect(etag).toBeTruthy();
		expect(new Uint8Array(await getRes.arrayBuffer())).toEqual(pngBytes);

		const notModified = await api(`/api/v1/assets/${pngId}`, {
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"If-None-Match": etag!,
			},
		});
		expect(notModified.status).toBe(304);

		// Soft-delete asset with stale created_at and stale size_bytes, then revive
		const oldTime = Date.now() - ORPHAN_GRACE_MS * 10;
		await testEnv.DB.prepare("UPDATE assets SET deleted_at = ?, created_at = ?, size_bytes = 999 WHERE user_id = ? AND asset_id = ?")
			.bind(oldTime, oldTime, alice.user.id, pngId)
			.run();

		const reviveBefore = Date.now();
		const reviveRes = await api(`/api/v1/assets/${pngId}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
				"X-Asset-Kind": "profile",
			},
			body: pngBytes,
		});
		expect(reviveRes.status).toBe(200);
		const reviveBody = (await reviveRes.json()) as { sizeBytes: number; deduplicated: boolean };
		expect(reviveBody.sizeBytes).toBe(pngBytes.byteLength);
		expect(reviveBody.deduplicated).toBe(true);

		const revivedRow = await testEnv.DB.prepare("SELECT deleted_at, created_at FROM assets WHERE user_id = ? AND asset_id = ?")
			.bind(alice.user.id, pngId)
			.first<{ deleted_at: number | null; created_at: number }>();
		expect(revivedRow?.deleted_at).toBeNull();
		expect(revivedRow?.created_at).toBeGreaterThanOrEqual(reviveBefore);
	});

	it("coordinates asset ownership/un-delete on sync/push and handles cleanup malformed JSON, R2 errors & session pruning", async () => {
		const alice = await login("tok-alice", "11111111-1111-4111-8111-111111111111");
		const bob = await login("tok-bob", "22222222-2222-4222-8222-222222222222");

		const pngBytes = concatBytes(PNG_HEADER, new Uint8Array([42, 43, 44]));
		const assetId = await sha256Hex(pngBytes);
		expect(
			(
				await api(`/api/v1/assets/${assetId}`, {
					method: "PUT",
					headers: {
						Authorization: `Bearer ${alice.accessToken}`,
						"Content-Type": "image/png",
					},
					body: pngBytes,
				})
			).status,
		).toBe(200);

		// Bob cannot reference Alice's asset in sync/push
		const crossRef = await api("/api/v1/sync/push", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${bob.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({
				prefs: { baseVersion: 0, profileAssetId: assetId, theme: "Dark" },
			}),
		});
		expect(crossRef.status).toBe(400);
		expect(((await crossRef.json()) as { error: string }).error).toBe("INVALID_ASSET_REFERENCE");

		// Soft-delete Alice's asset, then push a template referencing it -> asset is revived!
		const now = Date.now();
		await testEnv.DB.prepare("UPDATE assets SET deleted_at = ?, created_at = ? WHERE user_id = ? AND asset_id = ?")
			.bind(now - 1000, now - ORPHAN_GRACE_MS - 5000, alice.user.id, assetId)
			.run();

		const tplPush = await api("/api/v1/sync/push", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({
				templates: [
					{
						syncId: "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1",
						baseVersion: 0,
						name: "Bg Template",
						dataJson: JSON.stringify({ image_asset_id: assetId }),
					},
				],
			}),
		});
		expect(tplPush.status).toBe(200);
		const afterPush = await testEnv.DB.prepare("SELECT deleted_at FROM assets WHERE user_id = ? AND asset_id = ?")
			.bind(alice.user.id, assetId)
			.first<{ deleted_at: number | null }>();
		expect(afterPush?.deleted_at).toBeNull();

		// Malformed template JSON must prevent orphan-marking for that user
		const orphanBytes = concatBytes(JPEG_HEADER, new Uint8Array([1, 2, 3]));
		const orphanId = await sha256Hex(orphanBytes);
		await api(`/api/v1/assets/${orphanId}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/jpeg",
			},
			body: orphanBytes,
		});
		await testEnv.DB.prepare("UPDATE assets SET created_at = ? WHERE user_id = ? AND asset_id = ?")
			.bind(now - ORPHAN_GRACE_MS - 5000, alice.user.id, orphanId)
			.run();
		await testEnv.DB.prepare(
			`INSERT INTO templates (user_id, sync_id, name, data_json, is_default, deleted_at, content_hash, version, sync_seq, updated_at)
			 VALUES (?, 'bad-tpl-1', 'Corrupt', '{not json', 0, NULL, 'ch', 1, 99, ?)`,
		)
			.bind(alice.user.id, now)
			.run();

		await runTombstoneCleanup(testEnv, now);
		const orphanAfterMalformed = await testEnv.DB.prepare("SELECT deleted_at FROM assets WHERE user_id = ? AND asset_id = ?")
			.bind(alice.user.id, orphanId)
			.first<{ deleted_at: number | null }>();
		expect(orphanAfterMalformed?.deleted_at).toBeNull();

		// R2 delete error leaves D1 row intact for retry
		const expiredTime = now - TOMBSTONE_RETENTION_MS - 5000;
		await testEnv.DB.prepare("UPDATE assets SET deleted_at = ? WHERE user_id = ? AND asset_id = ?")
			.bind(expiredTime, alice.user.id, orphanId)
			.run();
		const deleteSpy = vi.spyOn(testEnv.ASSETS_BUCKET, "delete").mockRejectedValueOnce(new Error("R2 temporary outage"));
		const errPass = await runTombstoneCleanup(testEnv, now);
		expect(deleteSpy).toHaveBeenCalledTimes(1);
		expect(errPass.purgedAssets).toBe(0);

		const stillInDb = await testEnv.DB.prepare("SELECT asset_id FROM assets WHERE user_id = ? AND asset_id = ?")
			.bind(alice.user.id, orphanId)
			.first<{ asset_id: string }>();
		expect(stillInDb?.asset_id).toBe(orphanId);

		// Add an expired session and verify cleanup prunes it
		await testEnv.DB.prepare(
			`INSERT INTO sessions (id, user_id, device_id, refresh_token_hash, expires_at, revoked_at, created_at)
			 VALUES ('expired-sess', ?, '11111111-1111-4111-8111-111111111111', 'expired-hash', ?, NULL, ?)`,
		)
			.bind(alice.user.id, now - 1000, now - 5000)
			.run();
		const prunePass = await runTombstoneCleanup(testEnv, now);
		expect(prunePass.purgedAssets).toBe(1);
		expect(prunePass.purgedSessions).toBe(1);
	});

	it("supports partial PATCH /backup-settings with atomic auto-claim and validates :deviceId UUID", async () => {
		const devA = "11111111-1111-4111-8111-111111111111";
		const devB = "22222222-2222-4222-8222-222222222222";
		const aliceA = await login("tok-alice", devA);
		const aliceB = await login("tok-alice", devB);

		// Invalid UUID on DELETE /devices/:deviceId -> 400
		const badDel = await api("/api/v1/devices/not-a-uuid", {
			method: "DELETE",
			headers: { Authorization: `Bearer ${aliceA.accessToken}` },
		});
		expect(badDel.status).toBe(400);

		// Enabling driveBackupEnabled without backupDeviceId auto-claims caller's device
		const claimRes = (await (
			await api("/api/v1/backup-settings", {
				method: "PATCH",
				headers: {
					Authorization: `Bearer ${aliceA.accessToken}`,
					"Content-Type": "application/json",
				},
				body: JSON.stringify({ driveBackupEnabled: true }),
			})
		).json()) as {
			backupSettings: {
				cloudSyncEnabled: boolean;
				driveBackupEnabled: boolean;
				backupDeviceId: string | null;
			};
		};
		expect(claimRes.backupSettings).toEqual({
			cloudSyncEnabled: false,
			driveBackupEnabled: true,
			backupDeviceId: devA,
		});

		// Partial update from Device B does NOT overwrite existing backupDeviceId or driveBackupEnabled
		const partialRes = (await (
			await api("/api/v1/backup-settings", {
				method: "PATCH",
				headers: {
					Authorization: `Bearer ${aliceB.accessToken}`,
					"Content-Type": "application/json",
				},
				body: JSON.stringify({ cloudSyncEnabled: true, driveBackupEnabled: true }),
			})
		).json()) as {
			backupSettings: {
				cloudSyncEnabled: boolean;
				driveBackupEnabled: boolean;
				backupDeviceId: string | null;
			};
		};
		expect(partialRes.backupSettings).toEqual({
			cloudSyncEnabled: true,
			driveBackupEnabled: true,
			backupDeviceId: devA,
		});
	});

	it("validates legacy OAuth routes, handles upstream errors, enforces JWT secret length, and sets security/CORS headers", async () => {
		// Short JWT secret fails fast
		await expect(signAccessToken({ sub: "u", did: "d", sid: "s" }, "too-short")).rejects.toThrow(/32/);
		await expect(verifyAccessToken("a.b.c", "")).rejects.toThrow(/32/);

		// Security & CORS headers
		const rootRes = await api("/", {
			headers: { Origin: "https://heartry.app" },
		});
		expect(rootRes.headers.get("X-Content-Type-Options")).toBe("nosniff");
		expect(rootRes.headers.get("Access-Control-Allow-Origin")).toBe("*");

		// Auth responses send Cache-Control: no-store
		const authErrRes = await api("/api/v1/auth/me");
		expect(authErrRes.headers.get("Cache-Control")).toBe("no-store");

		// Legacy OAuth validation
		expect(
			(
				await api("/api/oauth", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({}),
				})
			).status,
		).toBe(400);
		expect(
			(
				await api("/api/refresh_token", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({ refresh_token: "" }),
				})
			).status,
		).toBe(400);

		// Legacy OAuth non-JSON upstream response -> 502 JSON
		const fetchSpy = vi.spyOn(globalThis, "fetch").mockResolvedValueOnce(new Response("<html>bad gateway</html>", { status: 502 }));
		const badUpstream = await api("/api/oauth", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ code: "abc" }),
		});
		expect(badUpstream.status).toBe(502);
		expect(await badUpstream.json()).toMatchObject({ error: "UPSTREAM_INVALID_RESPONSE" });

		// Legacy OAuth valid JSON upstream pass-through
		fetchSpy.mockResolvedValueOnce(
			new Response(JSON.stringify({ access_token: "ok" }), {
				status: 200,
				headers: { "Content-Type": "application/json" },
			}),
		);
		const okUpstream = await api("/api/refresh_token", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ refresh_token: "rt-1" }),
		});
		expect(okUpstream.status).toBe(200);
		expect(await okUpstream.json()).toEqual({ access_token: "ok" });
	});
});
