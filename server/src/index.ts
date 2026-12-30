import { Hono } from "hono";
import { cors } from "hono/cors";
import { runTombstoneCleanup } from "./jobs/cleanup-tombstones";
import { assetRoutes } from "./routes/assets";
import { authRoutes } from "./routes/auth";
import { deviceRoutes } from "./routes/devices";
import { legacyOAuthRoutes } from "./routes/legacy-oauth";
import { syncRoutes } from "./routes/sync";
import type { AppBindings, AppEnv } from "./types";

export type Env = AppBindings;

export const app = new Hono<AppEnv>();

app.use(
	"*",
	cors({
		origin: "*",
		allowMethods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
		allowHeaders: ["Authorization", "Content-Type", "X-Asset-Kind", "If-None-Match"],
		exposeHeaders: ["ETag", "Content-Type", "Cache-Control", "Retry-After"],
		maxAge: 86400,
	}),
);

app.use("*", async (c, next) => {
	await next();
	c.header("X-Content-Type-Options", "nosniff");
	const path = c.req.path;
	if (path.startsWith("/api/v1/auth/") || path === "/api/oauth" || path === "/api/refresh_token") {
		c.header("Cache-Control", "no-store");
	}
});

app.onError((err, c) => {
	console.error("Unhandled worker error:", err);
	return c.json({ error: "INTERNAL_ERROR", message: "Internal server error" }, 500);
});

app.get("/", (c) => c.text("Hello World!"));

app.get("/health", (c) => {
	c.header("Cache-Control", "no-store");
	return c.json({ status: "ok", timestamp: new Date().toISOString() });
});

// Legacy Google Drive OAuth routes (preserved for v2.12.0 clients & Drive backup)
app.route("/api", legacyOAuthRoutes);

// Sync Engine v1 API
app.route("/api/v1/auth", authRoutes);
app.route("/api/v1", deviceRoutes);
app.route("/api/v1/assets", assetRoutes);
app.route("/api/v1/sync", syncRoutes);

app.notFound((c) => c.json({ error: "NOT_FOUND", message: "Route not found" }, 404));

export default {
	fetch: (request: Request, env: AppBindings, ctx: ExecutionContext) => app.fetch(request, env, ctx),
	scheduled: async (controller: ScheduledController, env: AppBindings, ctx: ExecutionContext) => {
		if (controller.cron === "0 3 * * *") {
			ctx.waitUntil(
				runTombstoneCleanup(env).catch((err) => {
					console.error("Scheduled tombstone cleanup failed:", err);
				}),
			);
		}
	},
} satisfies ExportedHandler<AppBindings>;
