import type { AppBindings } from "../types";

export async function notifyUserDevices(_env: AppBindings, _userId: string, _syncSeq: number): Promise<void> {
	// No-op in v1 (trigger-based REST delta sync).
	// Future: call UserSyncHub Durable Object stub to broadcast { type: 'sync', seq }.
}
