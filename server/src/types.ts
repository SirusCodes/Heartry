export interface AppBindings {
	DB: D1Database;
	ASSETS_BUCKET: R2Bucket;
	GOOGLE_CLIENT_ID: string;
	GOOGLE_CLIENT_SECRET: string;
	GOOGLE_ALLOWED_CLIENT_IDS?: string;
	GOOGLE_JWKS_URL?: string;
	JWT_SECRET: string;
}

export interface AppVariables {
	userId: string;
	deviceId: string;
	sessionId: string;
}

export type AppEnv = {
	Bindings: AppBindings;
	Variables: AppVariables;
};
