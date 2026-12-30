import { createRemoteJWKSet, decodeProtectedHeader, errors, jwtVerify } from "jose";
import type { AppBindings } from "../types";

export type AuthProviderName = "google";

export interface VerifiedProviderIdentity {
	provider: AuthProviderName;
	providerAccountId: string;
	email: string;
	name: string | null;
	picture: string | null;
}

export class UnsupportedProviderError extends Error {
	constructor(provider: string) {
		super(`Unsupported auth provider: ${provider}`);
		this.name = "UnsupportedProviderError";
	}
}

export class InvalidIdentityTokenError extends Error {
	constructor(message: string) {
		super(message);
		this.name = "InvalidIdentityTokenError";
	}
}

const DEFAULT_GOOGLE_JWKS_URL = "https://www.googleapis.com/oauth2/v3/certs";
const LOOPBACK_HOSTS = new Set(["127.0.0.1", "localhost", "[::1]"]);
const jwksCache = new Map<string, ReturnType<typeof createRemoteJWKSet>>();

function validateJwksUrl(rawUrl: string): URL {
	const parsed = new URL(rawUrl);
	if (parsed.protocol === "https:") {
		return parsed;
	}
	if (parsed.protocol === "http:" && LOOPBACK_HOSTS.has(parsed.hostname)) {
		return parsed;
	}
	throw new Error(`Invalid GOOGLE_JWKS_URL scheme (${parsed.protocol}); must use https: (or http: on loopback)`);
}

function getGoogleJwks(url: string) {
	const validated = validateJwksUrl(url);
	const key = validated.toString();
	let cached = jwksCache.get(key);
	if (!cached) {
		cached = createRemoteJWKSet(validated);
		jwksCache.set(key, cached);
	}
	return cached;
}

type ProviderVerifier = (idToken: string, env: AppBindings) => Promise<VerifiedProviderIdentity>;

function getAllowedGoogleAudiences(env: AppBindings): string[] {
	const audiences = new Set<string>();
	if (env.GOOGLE_CLIENT_ID) {
		audiences.add(env.GOOGLE_CLIENT_ID.trim());
	}
	if (env.GOOGLE_ALLOWED_CLIENT_IDS) {
		for (const raw of env.GOOGLE_ALLOWED_CLIENT_IDS.split(",")) {
			const trimmed = raw.trim();
			if (trimmed) audiences.add(trimmed);
		}
	}
	return Array.from(audiences);
}

function isTokenRejectionError(err: unknown): boolean {
	return (
		err instanceof errors.JWTExpired ||
		err instanceof errors.JWTInvalid ||
		err instanceof errors.JWTClaimValidationFailed ||
		err instanceof errors.JWSSignatureVerificationFailed ||
		err instanceof errors.JWSInvalid ||
		err instanceof errors.JOSEAlgNotAllowed ||
		err instanceof errors.JWKSNoMatchingKey ||
		err instanceof errors.JWKSMultipleMatchingKeys
	);
}

const verifyGoogle: ProviderVerifier = async (idToken, env) => {
	const audiences = getAllowedGoogleAudiences(env);
	if (audiences.length === 0) {
		throw new InvalidIdentityTokenError("No Google client IDs configured");
	}

	let protectedHeader;
	try {
		protectedHeader = decodeProtectedHeader(idToken);
	} catch {
		throw new InvalidIdentityTokenError("Malformed identity token header");
	}
	if (protectedHeader.alg !== "RS256") {
		throw new InvalidIdentityTokenError(`Disallowed identity token algorithm: ${String(protectedHeader.alg)}`);
	}

	const jwks = getGoogleJwks(env.GOOGLE_JWKS_URL?.trim() || DEFAULT_GOOGLE_JWKS_URL);
	const verified = await jwtVerify(idToken, jwks, {
		algorithms: ["RS256"],
		issuer: ["https://accounts.google.com", "accounts.google.com"],
		audience: audiences,
	}).catch((err: unknown) => {
		if (isTokenRejectionError(err)) {
			throw new InvalidIdentityTokenError(err instanceof Error ? err.message : "Invalid identity token");
		}
		throw err;
	});
	const payload = verified.payload;

	if (typeof payload.sub !== "string" || payload.sub.length === 0) {
		throw new InvalidIdentityTokenError("Missing Google subject claim");
	}
	if (typeof payload.email !== "string" || payload.email.length === 0) {
		throw new InvalidIdentityTokenError("Missing Google email claim");
	}
	if (payload.email_verified !== true) {
		throw new InvalidIdentityTokenError("Google email is not verified");
	}

	return {
		provider: "google",
		providerAccountId: payload.sub,
		email: payload.email,
		name: typeof payload.name === "string" ? payload.name : null,
		picture: typeof payload.picture === "string" ? payload.picture : null,
	};
};

const providerHandlers: Partial<Record<AuthProviderName, ProviderVerifier>> = {
	google: verifyGoogle,
	// Future providers: apple, email
};

export async function verifyProviderIdentity(provider: string, idToken: string, env: AppBindings): Promise<VerifiedProviderIdentity> {
	const handler = providerHandlers[provider as AuthProviderName];
	if (!handler) {
		throw new UnsupportedProviderError(provider);
	}
	return await handler(idToken, env);
}
