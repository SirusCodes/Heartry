import http from "node:http";
import crypto from "node:crypto";
import fs from "node:fs";
import { SignJWT, exportJWK } from "jose";

const HARNESS_PORT = Number(process.env.HARNESS_PORT ?? "8799");
const WORKER_URL = process.env.WORKER_URL ?? "http://127.0.0.1:8787";
const GOOGLE_AUDIENCE = process.env.GOOGLE_CLIENT_ID ?? "local-test-client-id";
const DEVICE_B_ID = "22222222-2222-4222-8222-222222222222";
const DEVICE_B_POEM_ID = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1";
const TOKENS_FILE = process.env.TOKENS_FILE ?? "";
const FETCH_TIMEOUT_MS = 15_000;
const MAX_TRIGGER_BODY_BYTES = 64 * 1024; // 64 KiB

const { publicKey, privateKey } = crypto.generateKeyPairSync("rsa", {
	modulusLength: 2048,
});
const publicJwk = await exportJWK(publicKey);
publicJwk.kid = "local-test-key-1";
publicJwk.alg = "RS256";
publicJwk.use = "sig";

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

async function runDeviceBSync(targetSyncId) {
	// 1. Login as Device B using a real RS256-signed ID token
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
	const { accessToken } = await loginRes.json();
	const headers = {
		Authorization: `Bearer ${accessToken}`,
		"Content-Type": "application/json",
	};

	// 2. Pull existing poems pushed by Device A
	const pullRes = await fetch(`${WORKER_URL}/api/v1/sync/pull?cursor=0&limit=50`, {
		headers,
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	if (!pullRes.ok) {
		throw new Error(`Device B pull failed (${pullRes.status}): ${await pullRes.text()}`);
	}
	const pulled = await pullRes.json();
	const targetPoem = pulled.poems.find((p) => (targetSyncId ? p.syncId === targetSyncId : p.title === "Heartry Poem"));
	if (!targetPoem) {
		throw new Error(`Device B could not find target poem in pull (${pulled.poems.length} poems)`);
	}

	const now = Date.now();
	// 3. Push an edit to Device A's poem (v1 -> v2) AND a brand-new poem from Device B
	const pushRes = await fetch(`${WORKER_URL}/api/v1/sync/push`, {
		method: "POST",
		headers,
		body: JSON.stringify({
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
		}),
		signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
	});
	if (!pushRes.ok) {
		throw new Error(`Device B push failed (${pushRes.status}): ${await pushRes.text()}`);
	}
	return {
		deviceBId: DEVICE_B_ID,
		deviceBPoemId: DEVICE_B_POEM_ID,
		updatedPoemSyncId: targetPoem.syncId,
		pushResult: await pushRes.json(),
	};
}

const server = http.createServer(async (req, res) => {
	try {
		if (req.method === "GET" && req.url === "/jwks.json") {
			res.writeHead(200, { "Content-Type": "application/json" });
			res.end(JSON.stringify({ keys: [publicJwk] }));
			return;
		}
		if (req.method === "GET" && req.url === "/tokens") {
			res.writeHead(200, { "Content-Type": "application/json" });
			res.end(JSON.stringify({ primaryToken, altToken }));
			return;
		}
		if (req.method === "POST" && req.url === "/trigger-device-b") {
			const body = await readBodyWithLimit(req, MAX_TRIGGER_BODY_BYTES);
			let parsed = {};
			if (body) {
				try {
					parsed = JSON.parse(body);
				} catch {
					res.writeHead(400, { "Content-Type": "application/json" });
					res.end(JSON.stringify({ error: "Invalid JSON body" }));
					return;
				}
			}
			const result = await runDeviceBSync(parsed.syncId);
			res.writeHead(200, { "Content-Type": "application/json" });
			res.end(JSON.stringify(result));
			return;
		}
		res.writeHead(404);
		res.end("Not found");
	} catch (err) {
		const status = err && typeof err === "object" && "statusCode" in err ? err.statusCode : 500;
		res.writeHead(status, { "Content-Type": "application/json" });
		res.end(JSON.stringify({ error: String(err) }));
	}
});

server.listen(HARNESS_PORT, "0.0.0.0", () => {
	console.log(`HARNESS_READY port=${HARNESS_PORT} worker=${WORKER_URL}`);
});
