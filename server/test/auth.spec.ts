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
});
