import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { createTestEnv, resetDatabase } from "./setup";

const mockUsers: Record<string, { sub: string; email: string; name: string }> = {
	"tok-alice-1": {
		sub: "google-alice-1",
		email: "alice@example.com",
		name: "Alice",
	},
	"tok-alice-2": {
		sub: "google-alice-2",
		email: "alice.alt@example.com",
		name: "Alice Alt",
	},
	"tok-bob-1": {
		sub: "google-bob-1",
		email: "bob@example.com",
		name: "Bob",
	},
};

vi.mock("../src/lib/auth-providers", async (importOriginal) => {
	const actual = await importOriginal<typeof import("../src/lib/auth-providers")>();
	return {
		...actual,
		verifyProviderIdentity: vi.fn<typeof actual.verifyProviderIdentity>(async (provider: string, idToken: string) => {
			if (provider !== "google") {
				throw new actual.UnsupportedProviderError(provider);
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

async function api(path: string, init?: RequestInit) {
	const req = new Request(`http://example.com${path}`, init);
	const ctx = createExecutionContext();
	const res = await worker.fetch(req, testEnv, ctx);
	await waitOnExecutionContext(ctx);
	return res;
}

describe("Auth & account linking", () => {
	beforeEach(async () => {
		await resetDatabase(testEnv.DB);
	});

	it("rejects unsupported providers on login", async () => {
		const res = await api("/api/v1/auth/login?provider=apple", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "tok-alice-1",
				device: {
					id: "11111111-1111-4111-8111-111111111111",
					name: "Pixel 8",
					platform: "android",
				},
			}),
		});
		expect(res.status).toBe(400);
		const body = (await res.json()) as { error: string };
		expect(body.error).toBe("UNSUPPORTED_PROVIDER");
	});

	it("logs in via ?provider=google, defaults sync & drive backup to false, updates settings, rotates refresh token", async () => {
		const loginRes = await api("/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "tok-alice-1",
				device: {
					id: "11111111-1111-4111-8111-111111111111",
					name: "Pixel 8",
					platform: "android",
					appVersion: "2.12.0",
				},
			}),
		});
		expect(loginRes.status).toBe(200);
		const login = (await loginRes.json()) as {
			accessToken: string;
			refreshToken: string;
			backupSettings: {
				cloudSyncEnabled: boolean;
				driveBackupEnabled: boolean;
				backupDeviceId: string | null;
			};
		};
		expect(login.accessToken).toBeTruthy();
		expect(login.refreshToken).toBeTruthy();
		expect(login.backupSettings).toEqual({
			cloudSyncEnabled: false,
			driveBackupEnabled: false,
			backupDeviceId: null,
		});

		// Enabling cloudSyncEnabled & driveBackupEnabled persists via PATCH /api/v1/backup-settings
		const patchRes = await api("/api/v1/backup-settings", {
			method: "PATCH",
			headers: {
				"Content-Type": "application/json",
				Authorization: `Bearer ${login.accessToken}`,
			},
			body: JSON.stringify({
				cloudSyncEnabled: true,
				driveBackupEnabled: true,
			}),
		});
		expect(patchRes.status).toBe(200);
		const patched = (await patchRes.json()) as {
			backupSettings: {
				cloudSyncEnabled: boolean;
				driveBackupEnabled: boolean;
				backupDeviceId: string | null;
			};
		};
		expect(patched.backupSettings.cloudSyncEnabled).toBe(true);
		expect(patched.backupSettings.driveBackupEnabled).toBe(true);

		// Refresh rotates token
		const refreshRes = await api("/api/v1/auth/refresh", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ refreshToken: login.refreshToken }),
		});
		expect(refreshRes.status).toBe(200);
		const rotated = (await refreshRes.json()) as {
			accessToken: string;
			refreshToken: string;
		};
		expect(rotated.refreshToken).not.toBe(login.refreshToken);

		// Reusing old refresh token fails with 401
		const reuseRes = await api("/api/v1/auth/refresh", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ refreshToken: login.refreshToken }),
		});
		expect(reuseRes.status).toBe(401);
	});

	it("links a second account, handles idempotency & 409 collision, and guards last unlink", async () => {
		const aliceLogin = (await (
			await api("/api/v1/auth/login?provider=google", {
				method: "POST",
				headers: { "Content-Type": "application/json" },
				body: JSON.stringify({
					idToken: "tok-alice-1",
					device: {
						id: "11111111-1111-4111-8111-111111111111",
						name: "Alice Phone",
						platform: "android",
					},
				}),
			})
		).json()) as { accessToken: string; user: { id: string } };

		const bobLogin = (await (
			await api("/api/v1/auth/login?provider=google", {
				method: "POST",
				headers: { "Content-Type": "application/json" },
				body: JSON.stringify({
					idToken: "tok-bob-1",
					device: {
						id: "22222222-2222-4222-8222-222222222222",
						name: "Bob Phone",
						platform: "android",
					},
				}),
			})
		).json()) as { accessToken: string };

		const authHeader = {
			Authorization: `Bearer ${aliceLogin.accessToken}`,
			"Content-Type": "application/json",
		};

		// Link second Google account
		const linkRes = await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: authHeader,
			body: JSON.stringify({ idToken: "tok-alice-2" }),
		});
		expect(linkRes.status).toBe(200);
		const linked = (await linkRes.json()) as {
			account: { id: string };
			alreadyLinked: boolean;
		};
		expect(linked.alreadyLinked).toBe(false);

		// Duplicate self-link is idempotent
		const selfLinkRes = await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: authHeader,
			body: JSON.stringify({ idToken: "tok-alice-2" }),
		});
		expect(selfLinkRes.status).toBe(200);
		expect(((await selfLinkRes.json()) as { alreadyLinked: boolean }).alreadyLinked).toBe(true);

		// Cross-user collision returns 409
		const collisionRes = await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${bobLogin.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({ idToken: "tok-alice-2" }),
		});
		expect(collisionRes.status).toBe(409);

		// Unlink second account succeeds
		const unlink1 = await api(`/api/v1/auth/accounts/${linked.account.id}`, {
			method: "DELETE",
			headers: { Authorization: `Bearer ${aliceLogin.accessToken}` },
		});
		expect(unlink1.status).toBe(200);

		// Attempting to unlink last remaining account fails with 400
		const remaining = (await (
			await api("/api/v1/auth/accounts", {
				headers: { Authorization: `Bearer ${aliceLogin.accessToken}` },
			})
		).json()) as { accounts: Array<{ id: string }> };
		expect(remaining.accounts).toHaveLength(1);

		const unlinkLast = await api(`/api/v1/auth/accounts/${remaining.accounts[0].id}`, {
			method: "DELETE",
			headers: { Authorization: `Bearer ${aliceLogin.accessToken}` },
		});
		expect(unlinkLast.status).toBe(400);
	});

	it("deletes all user data from D1 and R2 without affecting other users", async () => {
		const unauthRes = await api("/api/v1/auth/account", { method: "DELETE" });
		expect(unauthRes.status).toBe(401);

		const aliceLoginRes = await api("/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "tok-alice-1",
				device: {
					id: "11111111-1111-4111-8111-111111111111",
					name: "Pixel 8",
					platform: "android",
				},
			}),
		});
		const aliceLogin = (await aliceLoginRes.json()) as {
			accessToken: string;
			refreshToken: string;
			user: { id: string };
		};

		const bobLoginRes = await api("/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "tok-bob-1",
				device: {
					id: "22222222-2222-4222-8222-222222222222",
					name: "iPhone 15",
					platform: "ios",
				},
			}),
		});
		const bobLogin = (await bobLoginRes.json()) as {
			accessToken: string;
			user: { id: string };
		};

		// Link second account for Alice and push a poem + template + prefs
		await api("/api/v1/auth/link?provider=google", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${aliceLogin.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({ idToken: "tok-alice-2" }),
		});

		const pushRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${aliceLogin.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({
				poems: [
					{
						syncId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
						baseVersion: 0,
						title: "Alice Poem",
						poem: "Hello",
						poemRichJson: '[{"insert":"Hello\\n"}]',
					},
				],
				templates: [
					{
						syncId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb",
						baseVersion: 0,
						name: "Alice Template",
						dataJson: '{"type":"container"}',
					},
				],
				prefs: {
					baseVersion: 0,
					name: "Alice",
					theme: "Dark",
				},
			}),
		});
		expect(pushRes.status).toBe(200);

		const bobPushRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${bobLogin.accessToken}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({
				poems: [
					{
						syncId: "cccccccc-cccc-4ccc-8ccc-cccccccccccc",
						baseVersion: 0,
						title: "Bob Poem",
						poem: "Hi",
						poemRichJson: '[{"insert":"Hi\\n"}]',
					},
				],
			}),
		});
		expect(bobPushRes.status).toBe(200);

		// Seed tracked + orphaned R2 objects for Alice and one for Bob
		const aliceAssetId = "a".repeat(64);
		const aliceOrphanKey = `users/${aliceLogin.user.id}/${"b".repeat(64)}`;
		const bobAssetKey = `users/${bobLogin.user.id}/${"c".repeat(64)}`;
		await testEnv.ASSETS_BUCKET.put(`users/${aliceLogin.user.id}/${aliceAssetId}`, new Uint8Array([1, 2, 3]));
		await testEnv.ASSETS_BUCKET.put(aliceOrphanKey, new Uint8Array([4, 5, 6]));
		await testEnv.ASSETS_BUCKET.put(bobAssetKey, new Uint8Array([7, 8, 9]));
		await testEnv.DB.prepare(
			"INSERT INTO assets (user_id, asset_id, r2_key, kind, content_type, size_bytes, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
		)
			.bind(aliceLogin.user.id, aliceAssetId, `users/${aliceLogin.user.id}/${aliceAssetId}`, "profile", "image/png", 3, Date.now())
			.run();

		// Delete Alice's account
		const deleteRes = await api("/api/v1/auth/account", {
			method: "DELETE",
			headers: { Authorization: `Bearer ${aliceLogin.accessToken}` },
		});
		expect(deleteRes.status).toBe(200);
		const deleteBody = (await deleteRes.json()) as { ok: boolean; deletedAssets: number };
		expect(deleteBody.ok).toBe(true);
		expect(deleteBody.deletedAssets).toBe(2);

		// Verify all D1 tables are empty for Alice
		const tables = ["users", "auth_accounts", "devices", "sessions", "poems", "templates", "user_prefs", "assets"];
		for (const table of tables) {
			const col = table === "users" ? "id" : "user_id";
			const row = await testEnv.DB.prepare(`SELECT COUNT(*) AS cnt FROM ${table} WHERE ${col} = ?`)
				.bind(aliceLogin.user.id)
				.first<{ cnt: number }>();
			expect(row?.cnt, `expected 0 rows in ${table} for Alice`).toBe(0);
		}

		// Verify Alice's R2 objects are gone and Bob's remain intact
		const aliceR2 = await testEnv.ASSETS_BUCKET.list({ prefix: `users/${aliceLogin.user.id}/` });
		expect(aliceR2.objects).toHaveLength(0);
		const bobR2 = await testEnv.ASSETS_BUCKET.list({ prefix: `users/${bobLogin.user.id}/` });
		expect(bobR2.objects).toHaveLength(1);

		// Verify Bob's data in D1 is untouched
		const bobPoem = await testEnv.DB.prepare("SELECT COUNT(*) AS cnt FROM poems WHERE user_id = ?")
			.bind(bobLogin.user.id)
			.first<{ cnt: number }>();
		expect(bobPoem?.cnt).toBe(1);

		// Refreshing Alice's old refresh token now fails
		const refreshRes = await api("/api/v1/auth/refresh", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({ refreshToken: aliceLogin.refreshToken }),
		});
		expect(refreshRes.status).toBe(401);

		// Calling delete again returns 404
		const deleteAgain = await api("/api/v1/auth/account", {
			method: "DELETE",
			headers: { Authorization: `Bearer ${aliceLogin.accessToken}` },
		});
		expect(deleteAgain.status).toBe(404);
	});
});
