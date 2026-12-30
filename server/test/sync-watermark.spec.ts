import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { DEVICE_LAST_SEEN_STALE_MS } from "../src/routes/sync";
import { createTestEnv, resetDatabase } from "./setup";

vi.mock("../src/lib/auth-providers", async (importOriginal) => {
	const actual = await importOriginal<typeof import("../src/lib/auth-providers")>();
	return {
		...actual,
		verifyProviderIdentity: vi.fn<typeof actual.verifyProviderIdentity>(async (_provider: string, idToken: string) => ({
			provider: "google" as const,
			providerAccountId: idToken,
			email: `${idToken}@example.com`,
			name: idToken,
			picture: null,
		})),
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

describe("Device watermark D1 write optimization", () => {
	beforeEach(async () => {
		await resetDatabase(testEnv.DB);
	});

	it("skips updating devices.lastSeenAt on no-op pulls when fresh, and updates when stale or watermark advances", async () => {
		const deviceId = "11111111-1111-4111-8111-111111111111";
		const loginRes = await api("/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json" },
			body: JSON.stringify({
				idToken: "alice",
				device: { id: deviceId, name: "Phone", platform: "android" },
			}),
		});
		const { accessToken } = (await loginRes.json()) as { accessToken: string };

		// Capture initial last_seen_at after login
		const beforePull = await testEnv.DB.prepare("SELECT last_seen_at, last_synced_seq FROM devices WHERE id = ?")
			.bind(deviceId)
			.first<{ last_seen_at: number; last_synced_seq: number }>();
		expect(beforePull).not.toBeNull();

		// Immediate no-op pull should NOT bump last_seen_at
		const pull1 = await api("/api/v1/sync/pull?cursor=0", {
			headers: { Authorization: `Bearer ${accessToken}` },
		});
		expect(pull1.status).toBe(200);

		const afterFreshPull = await testEnv.DB.prepare("SELECT last_seen_at, last_synced_seq FROM devices WHERE id = ?")
			.bind(deviceId)
			.first<{ last_seen_at: number; last_synced_seq: number }>();
		expect(afterFreshPull?.last_seen_at).toBe(beforePull?.last_seen_at);
		expect(afterFreshPull?.last_synced_seq).toBe(0);

		// Make last_seen_at stale (> 1 hour old); next pull should update it
		const staleTimestamp = Date.now() - DEVICE_LAST_SEEN_STALE_MS - 5000;
		await testEnv.DB.prepare("UPDATE devices SET last_seen_at = ? WHERE id = ?").bind(staleTimestamp, deviceId).run();

		const pull2 = await api("/api/v1/sync/pull?cursor=0", {
			headers: { Authorization: `Bearer ${accessToken}` },
		});
		expect(pull2.status).toBe(200);

		const afterStalePull = await testEnv.DB.prepare("SELECT last_seen_at FROM devices WHERE id = ?")
			.bind(deviceId)
			.first<{ last_seen_at: number }>();
		expect(afterStalePull!.last_seen_at).toBeGreaterThan(staleTimestamp);

		// Even while fresh, advancing syncSeq via push updates last_synced_seq immediately
		const pushRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
			body: JSON.stringify({
				poems: [
					{
						syncId: "22222222-2222-4222-8222-222222222222",
						baseVersion: 0,
						title: "Test",
						poem: "Line",
						poemRichJson: '[{"insert":"Line\\n"}]',
					},
				],
			}),
		});
		expect(pushRes.status).toBe(200);

		const afterPush = await testEnv.DB.prepare("SELECT last_synced_seq FROM devices WHERE id = ?")
			.bind(deviceId)
			.first<{ last_synced_seq: number }>();
		expect(afterPush?.last_synced_seq).toBeGreaterThan(0);
	});
});
