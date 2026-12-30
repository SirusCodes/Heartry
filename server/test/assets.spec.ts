import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { sha256Hex } from "../src/lib/crypto";
import { MAX_USER_STORAGE_BYTES } from "../src/routes/assets";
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

async function login(userToken: string, deviceId: string) {
	const res = await api("/api/v1/auth/login?provider=google", {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({
			idToken: userToken,
			device: { id: deviceId, name: "Test Device", platform: "android" },
		}),
	});
	return (await res.json()) as { accessToken: string };
}

describe("R2 Assets API", () => {
	beforeEach(async () => {
		await resetDatabase(testEnv.DB);
	});

	it("uploads, deduplicates, enforces SHA-256 & MIME type, and isolates users", async () => {
		const alice = await login("alice", "11111111-1111-4111-8111-111111111111");
		const bob = await login("bob", "22222222-2222-4222-8222-222222222222");

		const bytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3]);
		const hash = await sha256Hex(bytes);

		// Reject bad MIME type
		const badMime = await api(`/api/v1/assets/${hash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "text/plain",
			},
			body: bytes,
		});
		expect(badMime.status).toBe(415);

		// Reject mismatched hash
		const badHash = await api(`/api/v1/assets/${"0".repeat(64)}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: bytes,
		});
		expect(badHash.status).toBe(400);

		// Upload succeeds
		const put1 = await api(`/api/v1/assets/${hash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
				"X-Asset-Kind": "profile",
			},
			body: bytes,
		});
		expect(put1.status).toBe(200);
		expect(((await put1.json()) as { deduplicated: boolean }).deduplicated).toBe(false);

		// Second upload deduplicates
		const put2 = await api(`/api/v1/assets/${hash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: bytes,
		});
		expect(put2.status).toBe(200);
		expect(((await put2.json()) as { deduplicated: boolean }).deduplicated).toBe(true);

		// Alice can download
		const getAlice = await api(`/api/v1/assets/${hash}`, {
			headers: { Authorization: `Bearer ${alice.accessToken}` },
		});
		expect(getAlice.status).toBe(200);
		expect(new Uint8Array(await getAlice.arrayBuffer())).toEqual(bytes);

		// Bob gets 404 (strict cross-user isolation)
		const getBob = await api(`/api/v1/assets/${hash}`, {
			headers: { Authorization: `Bearer ${bob.accessToken}` },
		});
		expect(getBob.status).toBe(404);
	});

	it("enforces per-user R2 storage quota while allowing deduplicated re-uploads", async () => {
		const alice = await login("alice", "11111111-1111-4111-8111-111111111111");
		const existingBytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 7, 8, 9]);
		const existingHash = await sha256Hex(existingBytes);

		const initialPut = await api(`/api/v1/assets/${existingHash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: existingBytes,
		});
		expect(initialPut.status).toBe(200);

		// Simulate Alice already occupying the full quota
		await testEnv.DB.prepare("UPDATE assets SET size_bytes = ? WHERE asset_id = ?")
			.bind(MAX_USER_STORAGE_BYTES, existingHash)
			.run();

		// Deduplicated re-upload still succeeds
		const dedupPut = await api(`/api/v1/assets/${existingHash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: existingBytes,
		});
		expect(dedupPut.status).toBe(200);

		// Uploading a new asset exceeds the quota
		const newBytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 9, 9, 9]);
		const newHash = await sha256Hex(newBytes);
		const overQuotaPut = await api(`/api/v1/assets/${newHash}`, {
			method: "PUT",
			headers: {
				Authorization: `Bearer ${alice.accessToken}`,
				"Content-Type": "image/png",
			},
			body: newBytes,
		});
		expect(overQuotaPut.status).toBe(413);
		expect(((await overQuotaPut.json()) as { error: string }).error).toBe("STORAGE_QUOTA_EXCEEDED");
	});
});
