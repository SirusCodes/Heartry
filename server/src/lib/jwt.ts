import { SignJWT, jwtVerify } from "jose";

export const ACCESS_TOKEN_TTL_SECONDS = 15 * 60; // 15 minutes
export const REFRESH_TOKEN_TTL_MS = 90 * 24 * 60 * 60 * 1000; // 90 days
const MIN_JWT_SECRET_LENGTH = 32;

export interface AccessTokenClaims {
	sub: string; // userId
	did: string; // deviceId
	sid: string; // sessionId
}

const encoder = new TextEncoder();

function encodeJwtSecret(secret: string): Uint8Array {
	if (!secret || secret.length < MIN_JWT_SECRET_LENGTH) {
		throw new Error(`JWT_SECRET must be configured and at least ${MIN_JWT_SECRET_LENGTH} characters`);
	}
	return encoder.encode(secret);
}

export async function signAccessToken(claims: AccessTokenClaims, secret: string, ttlSeconds = ACCESS_TOKEN_TTL_SECONDS): Promise<string> {
	const key = encodeJwtSecret(secret);
	return new SignJWT({ did: claims.did, sid: claims.sid })
		.setProtectedHeader({ alg: "HS256" })
		.setSubject(claims.sub)
		.setIssuedAt()
		.setExpirationTime(`${ttlSeconds}s`)
		.sign(key);
}

export async function verifyAccessToken(token: string, secret: string): Promise<AccessTokenClaims> {
	const key = encodeJwtSecret(secret);
	const { payload } = await jwtVerify(token, key, { algorithms: ["HS256"] });
	const sub = payload.sub;
	const did = payload.did;
	const sid = payload.sid;
	if (typeof sub !== "string" || typeof did !== "string" || typeof sid !== "string") {
		throw new Error("Invalid access token claims");
	}
	return { sub, did, sid };
}
