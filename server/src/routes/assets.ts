import { Hono } from "hono";
import { and, eq, isNull, sql } from "drizzle-orm";
import { createDb } from "../db/client";
import { assets } from "../db/schema";
import { BodyTooLargeError, readBodyWithLimit } from "../lib/body-limit";
import { sha256Hex } from "../lib/crypto";
import { ASSET_ID_RE } from "../lib/template-json";
import { requireAuth } from "../middleware/auth";
import { assetUploadUserRateLimit, syncUserRateLimit } from "../middleware/rate-limit";
import type { AppEnv } from "../types";

const MAX_ASSET_BYTES = 5 * 1024 * 1024; // 5 MiB
export const MAX_USER_STORAGE_BYTES = 500 * 1024 * 1024; // 500 MiB per user
const ALLOWED_MIME_TYPES = new Set(["image/png", "image/jpeg", "image/webp"]);
const ALLOWED_KINDS = new Set(["profile", "template_bg"]);
const ASSET_SECURITY_HEADERS: Record<string, string> = {
	"X-Content-Type-Options": "nosniff",
	"Content-Security-Policy": "default-src 'none'; sandbox",
};

function matchesImageMagicBytes(bytes: Uint8Array, contentType: string): boolean {
	if (contentType === "image/png") {
		return (
			bytes.byteLength >= 8 &&
			bytes[0] === 0x89 &&
			bytes[1] === 0x50 &&
			bytes[2] === 0x4e &&
			bytes[3] === 0x47 &&
			bytes[4] === 0x0d &&
			bytes[5] === 0x0a &&
			bytes[6] === 0x1a &&
			bytes[7] === 0x0a
		);
	}
	if (contentType === "image/jpeg") {
		return bytes.byteLength >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
	}
	if (contentType === "image/webp") {
		return (
			bytes.byteLength >= 12 &&
			bytes[0] === 0x52 && // R
			bytes[1] === 0x49 && // I
			bytes[2] === 0x46 && // F
			bytes[3] === 0x46 && // F
			bytes[8] === 0x57 && // W
			bytes[9] === 0x45 && // E
			bytes[10] === 0x42 && // B
			bytes[11] === 0x50 // P
		);
	}
	return false;
}

const normalize = (value: string) => value.trim().replace(/^W\//i, "");
function etagMatches(ifNoneMatch: string | undefined, etag: string): boolean {
	if (!ifNoneMatch) return false;
	const target = normalize(etag);
	return ifNoneMatch.split(",").some((candidate) => candidate.trim() === "*" || normalize(candidate) === target);
}

export const assetRoutes = new Hono<AppEnv>();

assetRoutes.use("*", requireAuth, syncUserRateLimit);

assetRoutes.put("/:assetId", assetUploadUserRateLimit, async (c) => {
	const assetId = c.req.param("assetId");
	if (!ASSET_ID_RE.test(assetId)) {
		return c.json({ error: "INVALID_ASSET_ID", message: "assetId must be a 64-char lowercase SHA-256 hex string" }, 400);
	}

	const contentType = (c.req.header("Content-Type") ?? "").split(";")[0].trim().toLowerCase();
	if (!ALLOWED_MIME_TYPES.has(contentType)) {
		return c.json({ error: "UNSUPPORTED_MEDIA_TYPE", message: "Only image/png, image/jpeg, and image/webp are allowed" }, 415);
	}

	const kindHeader = c.req.header("X-Asset-Kind");
	if (kindHeader !== undefined && !ALLOWED_KINDS.has(kindHeader)) {
		return c.json({ error: "INVALID_ASSET_KIND", message: "X-Asset-Kind must be profile or template_bg" }, 400);
	}
	const kind: "profile" | "template_bg" = kindHeader === "profile" ? "profile" : "template_bg";

	let bytes: Uint8Array;
	try {
		bytes = await readBodyWithLimit(c.req.raw, MAX_ASSET_BYTES);
	} catch (err) {
		if (err instanceof BodyTooLargeError) {
			return c.json({ error: "PAYLOAD_TOO_LARGE", message: "Asset exceeds 5 MiB limit" }, 413);
		}
		throw err;
	}

	if (bytes.byteLength === 0) {
		return c.json({ error: "INVALID_REQUEST", message: "Empty asset body" }, 400);
	}

	if (!matchesImageMagicBytes(bytes, contentType)) {
		return c.json({ error: "INVALID_IMAGE_CONTENT", message: "Asset bytes do not match declared Content-Type" }, 400);
	}

	const actualHash = await sha256Hex(bytes);
	if (actualHash !== assetId) {
		return c.json({ error: "HASH_MISMATCH", message: "Uploaded bytes SHA-256 does not match assetId" }, 400);
	}

	const db = createDb(c.env.DB);
	const userId = c.get("userId");
	const r2Key = `users/${userId}/${assetId}`;
	const now = Date.now();

	const existing = await db
		.select()
		.from(assets)
		.where(and(eq(assets.userId, userId), eq(assets.assetId, assetId)))
		.get();

	if (existing && existing.deletedAt === null) {
		return c.json({ assetId, sizeBytes: existing.sizeBytes, deduplicated: true });
	}

	const usageRow = await db
		.select({ totalBytes: sql<number>`COALESCE(SUM(${assets.sizeBytes}), 0)` })
		.from(assets)
		.where(and(eq(assets.userId, userId), isNull(assets.deletedAt)))
		.get();
	const usedBytes = Number(usageRow?.totalBytes ?? 0);
	if (usedBytes + bytes.byteLength > MAX_USER_STORAGE_BYTES) {
		return c.json(
			{
				error: "STORAGE_QUOTA_EXCEEDED",
				message: `Cloud storage quota (${MAX_USER_STORAGE_BYTES / (1024 * 1024)} MiB) exceeded`,
			},
			413,
		);
	}

	if (existing) {
		await c.env.ASSETS_BUCKET.put(r2Key, bytes, {
			httpMetadata: { contentType },
		});
		await db
			.update(assets)
			.set({
				deletedAt: null,
				referencedAt: null,
				contentType,
				sizeBytes: bytes.byteLength,
				kind,
				createdAt: now,
			})
			.where(and(eq(assets.userId, userId), eq(assets.assetId, assetId)));
		return c.json({ assetId, sizeBytes: bytes.byteLength, deduplicated: true });
	}

	await c.env.ASSETS_BUCKET.put(r2Key, bytes, {
		httpMetadata: { contentType },
	});

	const insertRes = await db
		.insert(assets)
		.values({
			userId,
			assetId,
			r2Key,
			kind,
			contentType,
			sizeBytes: bytes.byteLength,
			referencedAt: null,
			deletedAt: null,
			createdAt: now,
		})
		.onConflictDoNothing({ target: [assets.userId, assets.assetId] })
		.run();

	return c.json({
		assetId,
		sizeBytes: bytes.byteLength,
		deduplicated: (insertRes.meta.changes ?? 0) === 0,
	});
});

assetRoutes.get("/:assetId", async (c) => {
	const assetId = c.req.param("assetId");
	if (!ASSET_ID_RE.test(assetId)) {
		return c.json({ error: "INVALID_ASSET_ID", message: "Invalid assetId format" }, 400);
	}

	const db = createDb(c.env.DB);
	const userId = c.get("userId");

	const record = await db
		.select()
		.from(assets)
		.where(and(eq(assets.userId, userId), eq(assets.assetId, assetId), isNull(assets.deletedAt)))
		.get();

	if (!record) {
		return c.json({ error: "NOT_FOUND", message: "Asset not found" }, 404);
	}

	const object = await c.env.ASSETS_BUCKET.get(record.r2Key);
	if (!object) {
		return c.json({ error: "NOT_FOUND", message: "Asset blob not found" }, 404);
	}

	const headers = new Headers(ASSET_SECURITY_HEADERS);
	object.writeHttpMetadata(headers);
	if (!headers.get("Content-Type")) {
		headers.set("Content-Type", record.contentType);
	}
	headers.set("ETag", object.httpEtag);
	headers.set("Cache-Control", "private, max-age=31536000, immutable");

	if (etagMatches(c.req.header("If-None-Match"), object.httpEtag)) {
		object.body?.cancel?.().catch(() => {});
		return new Response(null, { status: 304, headers });
	}

	return new Response(object.body, { headers });
});
