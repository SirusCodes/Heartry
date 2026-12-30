import type { Context } from "hono";
import { defineMiddleware } from "hono/handler";
import type { AppEnv } from "../types";

export const DEFAULT_RETRY_AFTER_SECONDS = 60;

export function getClientIp(c: Context<AppEnv>): string {
	return c.req.header("CF-Connecting-IP") ?? c.req.header("X-Forwarded-For")?.split(",")[0]?.trim() ?? "unknown";
}

function createRateLimitMiddleware(
	getLimiter: (env: AppEnv["Bindings"]) => RateLimit,
	getKey: (c: Context<AppEnv>) => string,
	retryAfterSeconds = DEFAULT_RETRY_AFTER_SECONDS,
) {
	return defineMiddleware<AppEnv>(async (c, next) => {
		const limiter = getLimiter(c.env);
		const { success } = await limiter.limit({ key: getKey(c) });
		if (!success) {
			c.header("Retry-After", String(retryAfterSeconds));
			return c.json(
				{
					error: "RATE_LIMITED",
					message: "Too many requests. Please wait before retrying.",
					retryAfter: retryAfterSeconds,
				},
				429,
			);
		}
		await next();
	});
}

export const authIpRateLimit = createRateLimitMiddleware((env) => env.AUTH_RATE_LIMITER, getClientIp, 60);

export const syncUserRateLimit = createRateLimitMiddleware(
	(env) => env.SYNC_RATE_LIMITER,
	(c) => `user:${c.get("userId")}`,
	60,
);

export const assetUploadUserRateLimit = createRateLimitMiddleware(
	(env) => env.ASSET_UPLOAD_RATE_LIMITER,
	(c) => `asset-upload:${c.get("userId")}`,
	60,
);
