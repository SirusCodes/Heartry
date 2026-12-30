import { Hono } from "hono";
import { z } from "zod";
import type { AppEnv } from "../types";
import { authIpRateLimit } from "../middleware/rate-limit";

const GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token";
const OAUTH_TIMEOUT_MS = 10_000;

const oauthRequestSchema = z.object({
	code: z.string().min(1),
});

const refreshTokenRequestSchema = z.object({
	refresh_token: z.string().min(1),
});

async function proxyGoogleTokenRequest(params: Record<string, string>): Promise<Response> {
	let response: Response;
	try {
		response = await fetch(GOOGLE_TOKEN_URL, {
			method: "POST",
			headers: {
				"Content-Type": "application/x-www-form-urlencoded",
			},
			body: new URLSearchParams(params),
			signal: AbortSignal.timeout(OAUTH_TIMEOUT_MS),
		});
	} catch (err) {
		const isTimeout = err instanceof Error && (err.name === "TimeoutError" || err.name === "AbortError");
		console.error("Google OAuth token exchange failed:", err);
		return new Response(
			JSON.stringify({
				error: isTimeout ? "UPSTREAM_TIMEOUT" : "UPSTREAM_ERROR",
				message: isTimeout ? "Google token endpoint timed out" : "Failed to reach Google token endpoint",
			}),
			{
				status: isTimeout ? 504 : 502,
				headers: { "Content-Type": "application/json" },
			},
		);
	}

	const rawText = await response.text();
	let jsonBody: string;
	try {
		JSON.parse(rawText);
		jsonBody = rawText;
	} catch {
		console.error("Google OAuth returned non-JSON response:", response.status);
		jsonBody = JSON.stringify({
			error: "UPSTREAM_INVALID_RESPONSE",
			message: "Invalid response from Google token endpoint",
		});
		return new Response(jsonBody, {
			status: 502,
			headers: { "Content-Type": "application/json" },
		});
	}

	return new Response(jsonBody, {
		status: response.status,
		headers: { "Content-Type": "application/json" },
	});
}

export const legacyOAuthRoutes = new Hono<AppEnv>();

legacyOAuthRoutes.post("/oauth", authIpRateLimit, async (c) => {
	const parsed = oauthRequestSchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Missing or invalid authorization code" }, 400);
	}

	return proxyGoogleTokenRequest({
		client_id: c.env.GOOGLE_CLIENT_ID,
		client_secret: c.env.GOOGLE_CLIENT_SECRET,
		code: parsed.data.code,
		grant_type: "authorization_code",
		redirect_uri: "https://heartry.darshanrander.com/",
	});
});

legacyOAuthRoutes.post("/refresh_token", authIpRateLimit, async (c) => {
	const parsed = refreshTokenRequestSchema.safeParse(await c.req.json().catch(() => null));
	if (!parsed.success) {
		return c.json({ error: "INVALID_REQUEST", message: "Missing or invalid refresh_token" }, 400);
	}

	return proxyGoogleTokenRequest({
		client_id: c.env.GOOGLE_CLIENT_ID,
		client_secret: c.env.GOOGLE_CLIENT_SECRET,
		refresh_token: parsed.data.refresh_token,
		grant_type: "refresh_token",
	});
});
