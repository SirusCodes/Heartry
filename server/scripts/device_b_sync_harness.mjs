import http from "node:http";
import crypto from "node:crypto";
import fs from "node:fs";
import { execFileSync } from "node:child_process";
import { SignJWT, exportJWK } from "jose";

const HARNESS_PORT = Number(process.env.HARNESS_PORT ?? "8799");
const WORKER_URL = process.env.WORKER_URL ?? "http://127.0.0.1:8787";
const GOOGLE_AUDIENCE = process.env.GOOGLE_CLIENT_ID ?? "local-test-client-id";
const STATE_DIR = process.env.STATE_DIR ?? "";
const SERVER_DIR = process.env.SERVER_DIR ?? process.cwd();
const DEVICE_B_ID = "22222222-2222-4222-8222-222222222222";
const DEVICE_B_POEM_ID = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1";
const DEVICE_B_TEMPLATE_ID = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb10";
const TOKENS_FILE = process.env.TOKENS_FILE ?? "";
const FETCH_TIMEOUT_MS = 15_000;
const MAX_TRIGGER_BODY_BYTES = 64 * 1024; // 64 KiB
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const { publicKey, privateKey } = crypto.generateKeyPairSync("rsa", {
	modulusLength: 2048,
});
const publicJwk = await exportJWK(publicKey);
publicJwk.kid = "local-test-key-1";
publicJwk.alg = "RS256";
publicJwk.use = "sig";

let cachedDeviceBAccessToken = null;
let cachedDeviceBRefreshToken = null;

async function mintIdToken({ sub, email, name }) {
	return new SignJWT({
		email,
		email_verified: true,
		name,
	})
		.setProtectedHeader({ alg: "RS256", kid: "local-test-key-1" })
		.setIssuer("https://accounts.google.com")
		.setAudience(GOOGLE_AUDIENCE)
		.setSubject(sub)
		.setIssuedAt()
		.setExpirationTime("2h")
		.sign(privateKey);
}

const primaryToken = await mintIdToken({
	sub: "local-google-alice-1",
	email: "alice@example.com",
	name: "Alice Local",
});
const altToken = await mintIdToken({
	sub: "local-google-alice-2",
	email: "alice.alt@example.com",
	name: "Alice Alt",
});

if (TOKENS_FILE) {
	fs.writeFileSync(TOKENS_FILE, JSON.stringify({ primaryToken, altToken, jwksUrl: `http://127.0.0.1:${HARNESS_PORT}/jwks.json` }, null, 2));
}

async function readBodyWithLimit(req, maxBytes) {
	const chunks = [];
	let total = 0;
	for await (const chunk of req) {
		const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
		total += buf.length;
		if (total > maxBytes) {
			const err = new Error("Request body too large");
			err.statusCode = 413;
			throw err;
		}
		chunks.push(buf);
	}
	return Buffer.concat(chunks).toString("utf8");
}

function runD1Sql(sql) {
	if (!STATE_DIR) {
		throw new Error("STATE_DIR is not configured on harness");
	}
	return execFileSync(
		"pnpm",
		["exec", "wrangler", "d1", "execute", "heartry-sync-db", "--local", "--persist-to", STATE_DIR, "--command", sql],
		{ cwd: SERVER_DIR, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] },
	);
}

async function loginDeviceB({ forceRefresh = false } = {}) {
	if (!forceRefresh && cachedDeviceBAccessToken) {
		return { accessToken: cachedDeviceBAccessToken, refreshToken: cachedDeviceBRefreshToken };
	}
	const loginRes = await fetch(`${WORKER_URL}/api/v1/auth/login?provider=google`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({
			idToken: primaryToken,
			device: {
				id: DEVICE_B_ID,
				name: "Tablet (Device B)",
				platform: "android",
				appVersion: "2.12.0",
			},
		}),
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	if (!loginRes.ok) {
		throw new Error(`Device B login failed (${loginRes.status}): ${await loginRes.text()}`);
	}
	const data = await loginRes.json();
	cachedDeviceBAccessToken = data.accessToken;
	cachedDeviceBRefreshToken = data.refreshToken;
	return data;
}

function authHeaders(accessToken, contentType = "application/json") {
	return {
		Authorization: `Bearer ${accessToken}`,
		...(contentType ? { "Content-Type": contentType } : {}),
	};
}

async function pullDeviceBAll() {
	const { accessToken } = await loginDeviceB();
	const headers = authHeaders(accessToken);
	const poems = [];
	const templates = [];
	let prefs = null;
	let cursor = 0;
	while (true) {
		const pullRes = await fetch(`${WORKER_URL}/api/v1/sync/pull?cursor=${cursor}&limit=50`, {
			headers,
			signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
		});
		if (!pullRes.ok) {
			throw new Error(`Device B pull failed (${pullRes.status}): ${await pullRes.text()}`);
		}
		const page = await pullRes.json();
		poems.push(...(page.poems ?? []));
		templates.push(...(page.templates ?? []));
		if (page.prefs) prefs = page.prefs;
		cursor = page.nextCursor;
		if (!page.hasMore) break;
	}
	return { poems, templates, prefs };
}

async function pushDeviceB(payload) {
	const { accessToken } = await loginDeviceB();
	const pushRes = await fetch(`${WORKER_URL}/api/v1/sync/push`, {
		method: "POST",
		headers: authHeaders(accessToken),
		body: JSON.stringify(payload),
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	if (!pushRes.ok) {
		throw new Error(`Device B push failed (${pushRes.status}): ${await pushRes.text()}`);
	}
	return pushRes.json();
}

async function runDeviceBSync(targetSyncId) {
	await loginDeviceB({ forceRefresh: true });
	const pulled = await pullDeviceBAll();
	const targetPoem = pulled.poems.find((p) => (targetSyncId ? p.syncId === targetSyncId : p.title === "Heartry Poem"));
	if (!targetPoem) {
		throw new Error(`Device B could not find target poem in pull (${pulled.poems.length} poems)`);
	}

	const now = Date.now();
	const pushResult = await pushDeviceB({
		poems: [
			{
				syncId: targetPoem.syncId,
				baseVersion: targetPoem.version,
				title: "Heartry Poem (Cloud)",
				poem: "Edited on Device B",
				poemRichJson: JSON.stringify([{ insert: "Edited on Device B\n" }]),
				createdAt: targetPoem.createdAt ?? now,
				lastEdit: now,
				deletedAt: null,
				isHardDeleted: false,
				updatedAt: now,
			},
			{
				syncId: DEVICE_B_POEM_ID,
				baseVersion: 0,
				title: "From Device B",
				poem: "Created on Device B script",
				poemRichJson: JSON.stringify([{ insert: "Created on Device B script\n" }]),
				createdAt: now,
				lastEdit: now,
				deletedAt: null,
				isHardDeleted: false,
				updatedAt: now,
			},
		],
	});
	return {
		deviceBId: DEVICE_B_ID,
		deviceBPoemId: DEVICE_B_POEM_ID,
		updatedPoemSyncId: targetPoem.syncId,
		pushResult,
	};
}

async function uploadDeviceBTemplateWithAsset({ templateSyncId, name, imageBase64 }) {
	const { accessToken } = await loginDeviceB();
	// Default: valid 1x1 PNG (blue pixel, distinct from Device A's red pixel)
	const defaultPngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkWPjfDwAEfQHz98a3rQAAAABJRU5ErkJggg==";
	const bytes = Buffer.from(imageBase64 ?? defaultPngBase64, "base64");
	const assetId = crypto.createHash("sha256").update(bytes).digest("hex");

	const uploadRes = await fetch(`${WORKER_URL}/api/v1/assets/${assetId}`, {
		method: "PUT",
		headers: {
			Authorization: `Bearer ${accessToken}`,
			"Content-Type": "image/png",
			"X-Asset-Kind": "template_bg",
		},
		body: bytes,
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	if (!uploadRes.ok) {
		throw new Error(`Device B asset upload failed (${uploadRes.status}): ${await uploadRes.text()}`);
	}

	const now = Date.now();
	const syncId = templateSyncId ?? DEVICE_B_TEMPLATE_ID;
	const dataJson = JSON.stringify({
		type: "image_background",
		image_asset_id: assetId,
	});
	const pushResult = await pushDeviceB({
		templates: [
			{
				syncId,
				baseVersion: 0,
				name: name ?? "Template From Device B",
				dataJson,
				isDefault: false,
				deletedAt: null,
				updatedAt: now,
			},
		],
	});
	return { assetId, templateSyncId: syncId, pushResult };
}

async function updateDeviceBPrefs({ name, theme, accentColor }) {
	const pulled = await pullDeviceBAll();
	const baseVersion = pulled.prefs?.version ?? 0;
	const now = Date.now();
	const pushResult = await pushDeviceB({
		prefs: {
			baseVersion,
			name: name ?? "Alice Cloud Prefs",
			profileAssetId: pulled.prefs?.profileAssetId ?? null,
			theme: theme ?? "Dark",
			accentColor: accentColor ?? 0xff112233,
			updatedAt: now,
		},
	});
	return { baseVersion, pushResult };
}

async function updateDeviceBPoem({ syncId, title, poem, baseVersion }) {
	let resolvedBase = baseVersion;
	let createdAt = Date.now();
	if (resolvedBase === undefined || resolvedBase === null) {
		const pulled = await pullDeviceBAll();
		const existing = pulled.poems.find((p) => p.syncId === syncId);
		if (!existing) {
			throw new Error(`Device B could not find poem ${syncId}`);
		}
		resolvedBase = existing.version;
		createdAt = existing.createdAt ?? createdAt;
	}
	const now = Date.now();
	const pushResult = await pushDeviceB({
		poems: [
			{
				syncId,
				baseVersion: resolvedBase,
				title,
				poem,
				poemRichJson: JSON.stringify([{ insert: `${poem}\n` }]),
				createdAt,
				lastEdit: now,
				deletedAt: null,
				isHardDeleted: false,
				updatedAt: now,
			},
		],
	});
	return { syncId, baseVersion: resolvedBase, pushResult };
}

async function seedDeviceBPoems(count = 55) {
	const now = Date.now();
	const items = [];
	for (let i = 1; i <= count; i++) {
		const padded = String(i).padStart(4, "0");
		const syncId = `cccccccc-cccc-4ccc-8ccc-00000000${padded}`;
		items.push({
			syncId,
			baseVersion: 0,
			title: `Paginated Poem ${padded}`,
			poem: `Body for paginated poem ${i}`,
			poemRichJson: JSON.stringify([{ insert: `Body for paginated poem ${i}\n` }]),
			createdAt: now + i,
			lastEdit: now + i,
			deletedAt: null,
			isHardDeleted: false,
			updatedAt: now + i,
		});
	}
	const BATCH = 50;
	for (let i = 0; i < items.length; i += BATCH) {
		await pushDeviceB({ poems: items.slice(i, i + BATCH) });
	}
	return { count: items.length, syncIds: items.map((p) => p.syncId) };
}

async function checkDeviceBAuth() {
	if (!cachedDeviceBRefreshToken) {
		return { ok: false, status: 0, error: "Device B not logged in" };
	}
	const res = await fetch(`${WORKER_URL}/api/v1/auth/refresh`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({ refreshToken: cachedDeviceBRefreshToken }),
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	return { ok: res.ok, status: res.status };
}

async function parseJsonBody(req) {
	const body = await readBodyWithLimit(req, MAX_TRIGGER_BODY_BYTES);
	if (!body) return {};
	return JSON.parse(body);
}

const server = http.createServer(async (req, res) => {
	const respondJson = (status, data) => {
		res.writeHead(status, { "Content-Type": "application/json" });
		res.end(JSON.stringify(data));
	};

	try {
		if (req.method === "GET" && req.url === "/jwks.json") {
			return respondJson(200, { keys: [publicJwk] });
		}
		if (req.method === "GET" && req.url === "/tokens") {
			return respondJson(200, { primaryToken, altToken });
		}
		if (req.method === "POST" && req.url === "/trigger-device-b") {
			const parsed = await parseJsonBody(req);
			return respondJson(200, await runDeviceBSync(parsed.syncId));
		}
		if (req.method === "POST" && req.url === "/device-b/upload-template-with-asset") {
			const parsed = await parseJsonBody(req);
			return respondJson(200, await uploadDeviceBTemplateWithAsset(parsed));
		}
		if (req.method === "POST" && req.url === "/device-b/update-prefs") {
			const parsed = await parseJsonBody(req);
			return respondJson(200, await updateDeviceBPrefs(parsed));
		}
		if (req.method === "POST" && req.url === "/device-b/update-poem") {
			const parsed = await parseJsonBody(req);
			return respondJson(200, await updateDeviceBPoem(parsed));
		}
		if (req.method === "POST" && req.url === "/device-b/seed-poems") {
			const parsed = await parseJsonBody(req);
			return respondJson(200, await seedDeviceBPoems(parsed.count ?? 55));
		}
		if (req.method === "POST" && req.url === "/device-b/check-auth") {
			return respondJson(200, await checkDeviceBAuth());
		}
		if (req.method === "POST" && req.url === "/test/purge-poem") {
			const parsed = await parseJsonBody(req);
			if (typeof parsed.syncId !== "string" || !UUID_RE.test(parsed.syncId)) {
				return respondJson(400, { error: "Valid UUID syncId required" });
			}
			runD1Sql(`DELETE FROM poems WHERE sync_id = '${parsed.syncId}';`);
			return respondJson(200, { purgedSyncId: parsed.syncId });
		}
		if (req.method === "POST" && req.url === "/test/advance-tombstone-watermark") {
			runD1Sql("UPDATE users SET tombstones_purged_before_seq = sync_seq + 1;");
			return respondJson(200, { ok: true });
		}
		res.writeHead(404);
		res.end("Not found");
	} catch (err) {
		const status = err && typeof err === "object" && "statusCode" in err ? err.statusCode : 500;
		respondJson(status, { error: String(err) });
	}
});

server.listen(HARNESS_PORT, "0.0.0.0", () => {
	console.log(`HARNESS_READY port=${HARNESS_PORT} worker=${WORKER_URL}`);
});
