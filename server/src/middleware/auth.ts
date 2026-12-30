import { defineMiddleware } from "hono/handler";
import { verifyAccessToken } from "../lib/jwt";
import type { AppEnv } from "../types";

export const requireAuth = defineMiddleware<AppEnv>(async (c, next) => {
	const header = c.req.header("Authorization");
	if (!header || !header.startsWith("Bearer ")) {
		return c.json({ error: "UNAUTHORIZED", message: "Missing bearer token" }, 401);
	}
	const token = header.slice("Bearer ".length).trim();
	if (!token) {
		return c.json({ error: "UNAUTHORIZED", message: "Empty bearer token" }, 401);
	}

	let claims;
	try {
		claims = await verifyAccessToken(token, c.env.JWT_SECRET);
	} catch {
		return c.json({ error: "UNAUTHORIZED", message: "Invalid or expired token" }, 401);
	}

	c.set("userId", claims.sub);
	c.set("deviceId", claims.did);
	c.set("sessionId", claims.sid);

	await next();
});
