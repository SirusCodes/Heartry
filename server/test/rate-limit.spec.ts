import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { sha256Hex } from "../src/lib/crypto";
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

function createCountingLimiter(maxPerKey: number) {
	const counts = new Map<string, number>();
	return {
		counts,
		limiter: {
			limit: async ({ key }: { key: string }) => {
				const next = (counts.get(key) ?? 0) + 1;
				counts.set(key, next);
				return { success: next <= maxPerKey };
			},
		} satisfies RateLimit,
	};
}

function makeRefreshRequest(ip: string) {
	return new Request("http://example.com/api/v1/auth/refresh", {
		method: "POST",
		headers: { "Content-Type": "application/json", "CF-Connecting-IP": ip },
		body: JSON.stringify({ refreshToken: "missing" }),
	});
}

describe("Rate limiting middleware", () => {
	beforeEach(async () => {
		await resetDatabase(env.DB);
	});

	it("returns 429 with Retry-After on auth routes keyed by IP", async () => {
		const auth = createCountingLimiter(1);
		const testEnv = {
			...createTestEnv(env as unknown as Record<string, unknown>),
			AUTH_RATE_LIMITER: auth.limiter,
		};

		const firstCtx = createExecutionContext();
		const first = await worker.fetch(makeRefreshRequest("203.0.113.10"), testEnv, firstCtx);
		await waitOnExecutionContext(firstCtx);
		expect(first.status).toBe(401);

		const secondCtx = createExecutionContext();
		const second = await worker.fetch(makeRefreshRequest("203.0.113.10"), testEnv, secondCtx);
		await waitOnExecutionContext(secondCtx);
		expect(second.status).toBe(429);
		expect(second.headers.get("Retry-After")).toBe("60");
		expect(await second.json()).toEqual({
			error: "RATE_LIMITED",
			message: "Too many requests. Please wait before retrying.",
			retryAfter: 60,
		});

		// Different IP has its own bucket
		const otherCtx = createExecutionContext();
		const other = await worker.fetch(makeRefreshRequest("203.0.113.11"), testEnv, otherCtx);
		await waitOnExecutionContext(otherCtx);
		expect(other.status).toBe(401);
	});

	it("returns 429 keyed by userId on sync and asset upload routes", async () => {
		const sync = createCountingLimiter(1);
		const assetUpload = createCountingLimiter(1);
		const testEnv = {
			...createTestEnv(env as unknown as Record<string, unknown>),
			AUTH_RATE_LIMITER: createCountingLimiter(10).limiter,
			SYNC_RATE_LIMITER: sync.limiter,
			ASSET_UPLOAD_RATE_LIMITER: assetUpload.limiter,
		};

		const loginReq = new Request("http://example.com/api/v1/auth/login?provider=google", {
			method: "POST",
			headers: { "Content-Type": "application/json", "CF-Connecting-IP": "203.0.113.20" },
			body: JSON.stringify({
				idToken: "alice",
				device: { id: "11111111-1111-4111-8111-111111111111", name: "Device", platform: "android" },
			}),
		});
		const loginCtx = createExecutionContext();
		const loginRes = await worker.fetch(loginReq, testEnv, loginCtx);
		await waitOnExecutionContext(loginCtx);
		const { accessToken } = (await loginRes.json()) as { accessToken: string };

		const pullCtx1 = createExecutionContext();
		const pull1 = await worker.fetch(
			new Request("http://example.com/api/v1/sync/pull?cursor=0", {
				headers: { Authorization: `Bearer ${accessToken}` },
			}),
			testEnv,
			pullCtx1,
		);
		await waitOnExecutionContext(pullCtx1);
		expect(pull1.status).toBe(200);

		const pullCtx2 = createExecutionContext();
		const pull2 = await worker.fetch(
			new Request("http://example.com/api/v1/sync/pull?cursor=0", {
				headers: { Authorization: `Bearer ${accessToken}` },
			}),
			testEnv,
			pullCtx2,
		);
		await waitOnExecutionContext(pullCtx2);
		expect(pull2.status).toBe(429);
		expect(pull2.headers.get("Retry-After")).toBe("60");

		// Verify stricter asset upload limiter works independently
		const envWithHighSync = { ...testEnv, SYNC_RATE_LIMITER: createCountingLimiter(10).limiter };
		const bytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3]);
		const hash = await sha256Hex(bytes);

		const putCtx1 = createExecutionContext();
		const put1 = await worker.fetch(
			new Request(`http://example.com/api/v1/assets/${hash}`, {
				method: "PUT",
				headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "image/png" },
				body: bytes,
			}),
			envWithHighSync,
			putCtx1,
		);
		await waitOnExecutionContext(putCtx1);
		expect(put1.status).toBe(200);

		const putCtx2 = createExecutionContext();
		const put2 = await worker.fetch(
			new Request(`http://example.com/api/v1/assets/${hash}`, {
				method: "PUT",
				headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "image/png" },
				body: bytes,
			}),
			envWithHighSync,
			putCtx2,
		);
		await waitOnExecutionContext(putCtx2);
		expect(put2.status).toBe(429);
		expect(put2.headers.get("Retry-After")).toBe("60");
	});
});
