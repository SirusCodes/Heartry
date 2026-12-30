import { env } from "cloudflare:test";
import { SignJWT, exportJWK, generateKeyPair } from "jose";
import { afterEach, describe, expect, it, vi } from "vitest";
import { InvalidIdentityTokenError, verifyProviderIdentity } from "../src/lib/auth-providers";
import { createTestEnv } from "./setup";

const baseTestEnv = createTestEnv(env as unknown as Record<string, unknown>);

describe("Real RS256 JWKS verification", () => {
	afterEach(() => {
		vi.restoreAllMocks();
	});

	it("verifies a real RS256-signed ID token and rejects wrong algorithm, wrong audience, unverified email, and bad JWKS scheme", async () => {
		const { publicKey, privateKey } = await generateKeyPair("RS256");
		const publicJwk = await exportJWK(publicKey);
		publicJwk.kid = "spec-key-1";
		publicJwk.alg = "RS256";
		publicJwk.use = "sig";

		const jwksUrl = "https://jwks.example.test/certs";
		vi.spyOn(globalThis, "fetch").mockImplementation(async (input) => {
			const url = typeof input === "string" ? input : input instanceof URL ? input.toString() : input.url;
			if (url === jwksUrl) {
				return new Response(JSON.stringify({ keys: [publicJwk] }), {
					status: 200,
					headers: { "Content-Type": "application/json" },
				});
			}
			throw new Error(`Unexpected fetch URL: ${url}`);
		});

		const envWithJwks = { ...baseTestEnv, GOOGLE_JWKS_URL: jwksUrl };

		const validToken = await new SignJWT({
			email: "poet@example.com",
			email_verified: true,
			name: "Poet",
		})
			.setProtectedHeader({ alg: "RS256", kid: "spec-key-1" })
			.setIssuer("https://accounts.google.com")
			.setAudience("test-google-client-id")
			.setSubject("google-sub-123")
			.setIssuedAt()
			.setExpirationTime("1h")
			.sign(privateKey);

		const verified = await verifyProviderIdentity("google", validToken, envWithJwks);
		expect(verified).toEqual({
			provider: "google",
			providerAccountId: "google-sub-123",
			email: "poet@example.com",
			name: "Poet",
			picture: null,
		});

		// Wrong audience rejected as InvalidIdentityTokenError
		const wrongAudToken = await new SignJWT({
			email: "poet@example.com",
			email_verified: true,
		})
			.setProtectedHeader({ alg: "RS256", kid: "spec-key-1" })
			.setIssuer("https://accounts.google.com")
			.setAudience("someone-elses-client-id")
			.setSubject("google-sub-123")
			.setIssuedAt()
			.setExpirationTime("1h")
			.sign(privateKey);
		await expect(verifyProviderIdentity("google", wrongAudToken, envWithJwks)).rejects.toBeInstanceOf(InvalidIdentityTokenError);

		// Unverified email rejected
		const unverifiedEmailToken = await new SignJWT({
			email: "poet@example.com",
			email_verified: false,
		})
			.setProtectedHeader({ alg: "RS256", kid: "spec-key-1" })
			.setIssuer("https://accounts.google.com")
			.setAudience("test-google-client-id")
			.setSubject("google-sub-123")
			.setIssuedAt()
			.setExpirationTime("1h")
			.sign(privateKey);
		await expect(verifyProviderIdentity("google", unverifiedEmailToken, envWithJwks)).rejects.toBeInstanceOf(InvalidIdentityTokenError);

		// Non-RS256 (HS256) token rejected
		const hs256Token = await new SignJWT({
			email: "poet@example.com",
			email_verified: true,
		})
			.setProtectedHeader({ alg: "HS256" })
			.setIssuer("https://accounts.google.com")
			.setAudience("test-google-client-id")
			.setSubject("google-sub-123")
			.setIssuedAt()
			.setExpirationTime("1h")
			.sign(new TextEncoder().encode("super-secret-symmetric-key-123456"));
		let algErr: unknown;
		try {
			await verifyProviderIdentity("google", hs256Token, envWithJwks);
		} catch (err) {
			algErr = err;
		}
		expect(algErr).toBeInstanceOf(InvalidIdentityTokenError);

		// Insecure non-loopback HTTP JWKS URL rejected
		let schemeErr: unknown;
		try {
			await verifyProviderIdentity("google", validToken, {
				...baseTestEnv,
				GOOGLE_JWKS_URL: "http://evil.example.com/jwks.json",
			});
		} catch (err) {
			schemeErr = err;
		}
		expect(schemeErr).toBeInstanceOf(Error);
		expect((schemeErr as Error).message).toMatch(/GOOGLE_JWKS_URL scheme/);
	});
});
