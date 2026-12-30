import { env, createExecutionContext, waitOnExecutionContext } from "cloudflare:test";
import { beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/index";
import { ORPHAN_GRACE_MS, TOMBSTONE_RETENTION_MS, runTombstoneCleanup } from "../src/jobs/cleanup-tombstones";
import { sha256Hex } from "../src/lib/crypto";
import { createTestEnv, resetDatabase } from "./setup";

vi.mock("../src/lib/auth-providers", async (importOriginal) => {
	const actual = await importOriginal<typeof import("../src/lib/auth-providers")>();
	return {
		...actual,
		verifyProviderIdentity: vi.fn<typeof actual.verifyProviderIdentity>(async (_provider: string, idToken: string) => ({
			provider: "google" as const,
			providerAccountId: idToken,
			email: `${idToken}@example.com`,
			name: "Poet Alice",
			picture: null,
		})),
	};
});

const testEnv = createTestEnv(env as unknown as Record<string, unknown>);

async function api(path: string, init?: RequestInit) {
	const req = new Request(`http://example.com${path}`, init);
	const ctx = createExecutionContext();
	const res = await worker.fetch(req, testEnv, ctx);
	await waitOnExecutionContext(ctx);
	return res;
}

async function login(userToken: string, deviceId: string, name: string) {
	const res = await api("/api/v1/auth/login?provider=google", {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify({
			idToken: userToken,
			device: { id: deviceId, name, platform: "android" },
		}),
	});
	expect(res.status).toBe(200);
	return (await res.json()) as {
		accessToken: string;
		user: { id: string };
		backupSettings: {
			cloudSyncEnabled: boolean;
			driveBackupEnabled: boolean;
			backupDeviceId: string | null;
		};
	};
}

describe("Sync engine end-to-end integration", () => {
	beforeEach(async () => {
		await resetDatabase(testEnv.DB);
	});

	it("syncs multi-device pushes, paginates safely, detects conflicts, cleans 30-day tombstones & triggers resetRequired", async () => {
		const devAId = "11111111-1111-4111-8111-111111111111";
		const devBId = "22222222-2222-4222-8222-222222222222";
		const devCId = "33333333-3333-4333-8333-333333333333";

		const devA = await login("alice", devAId, "Pixel 8");
		const devB = await login("alice", devBId, "Tablet");
		const devC = await login("alice", devCId, "Old Phone");

		// New users default to Cloud Sync & Drive Backup disabled (no auto-assigned backup leader)
		expect(devA.backupSettings.cloudSyncEnabled).toBe(false);
		expect(devA.backupSettings.driveBackupEnabled).toBe(false);
		expect(devA.backupSettings.backupDeviceId).toBeNull();
		expect(devB.backupSettings.backupDeviceId).toBeNull();

		const headersA = {
			Authorization: `Bearer ${devA.accessToken}`,
			"Content-Type": "application/json",
		};
		const headersB = {
			Authorization: `Bearer ${devB.accessToken}`,
			"Content-Type": "application/json",
		};
		const headersC = {
			Authorization: `Bearer ${devC.accessToken}`,
			"Content-Type": "application/json",
		};

		// Upload avatar & orphan asset (valid PNG & JPEG magic bytes)
		const avatarBytes = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3, 4]);
		const avatarId = await sha256Hex(avatarBytes);
		expect(
			(
				await api(`/api/v1/assets/${avatarId}`, {
					method: "PUT",
					headers: {
						Authorization: `Bearer ${devA.accessToken}`,
						"Content-Type": "image/png",
						"X-Asset-Kind": "profile",
					},
					body: avatarBytes,
				})
			).status,
		).toBe(200);

		const orphanBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 9, 8, 7, 6]);
		const orphanId = await sha256Hex(orphanBytes);
		expect(
			(
				await api(`/api/v1/assets/${orphanId}`, {
					method: "PUT",
					headers: {
						Authorization: `Bearer ${devA.accessToken}`,
						"Content-Type": "image/jpeg",
					},
					body: orphanBytes,
				})
			).status,
		).toBe(200);

		const p1Id = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1";
		const p2Id = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2";
		const p3Id = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3";
		const tplId = "00000000-0000-4000-8000-000000000001";
		const now = Date.now();

		// Push 3 poems + 1 template + prefs from Device A
		const pushRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers: headersA,
			body: JSON.stringify({
				poems: [
					{
						syncId: p1Id,
						baseVersion: 0,
						title: "One",
						poem: "First",
						poemRichJson: '[{"insert":"First\\n"}]',
						createdAt: now,
						lastEdit: now,
						deletedAt: null,
						isHardDeleted: false,
						updatedAt: now,
					},
					{
						syncId: p2Id,
						baseVersion: 0,
						title: "Two",
						poem: "Second",
						poemRichJson: '[{"insert":"Second\\n"}]',
						createdAt: now,
						lastEdit: now,
						deletedAt: now, // in Bin (NOT a tombstone)
						isHardDeleted: false,
						updatedAt: now,
					},
					{
						syncId: p3Id,
						baseVersion: 0,
						title: "Three",
						poem: "Third",
						poemRichJson: '[{"insert":"Third\\n"}]',
						createdAt: now,
						lastEdit: now,
						deletedAt: null,
						isHardDeleted: false,
						updatedAt: now,
					},
				],
				templates: [
					{
						syncId: tplId,
						baseVersion: 0,
						name: "Solid Background",
						dataJson: '{"type":"solid_background","color":null}',
						isDefault: true,
						deletedAt: null,
						updatedAt: now,
					},
				],
				prefs: {
					baseVersion: 0,
					name: "Alice",
					profileAssetId: avatarId,
					theme: "Dark",
					accentColor: 0xff714ba5,
					updatedAt: now,
				},
			}),
		});
		expect(pushRes.status).toBe(200);
		const pushBody = (await pushRes.json()) as {
			accepted: Array<{ entityType: string; syncId: string; version: number }>;
			conflicts: unknown[];
			serverSeq: number;
		};
		expect(pushBody.accepted).toHaveLength(5);
		expect(pushBody.conflicts).toHaveLength(0);

		// Device B pulls with small page limit=2 and gets all items without skips/duplicates
		const pulledPoems = new Map<string, unknown>();
		const pulledTemplates = new Map<string, unknown>();
		let pulledPrefs: unknown = null;
		let cursor = 0;
		let pages = 0;
		while (true) {
			pages++;
			const res = await api(`/api/v1/sync/pull?cursor=${cursor}&limit=2`, {
				headers: { Authorization: `Bearer ${devB.accessToken}` },
			});
			expect(res.status).toBe(200);
			const page = (await res.json()) as {
				resetRequired: boolean;
				poems: Array<{ syncId: string }>;
				templates: Array<{ syncId: string }>;
				prefs: unknown;
				nextCursor: number;
				hasMore: boolean;
			};
			expect(page.resetRequired).toBe(false);
			for (const p of page.poems) pulledPoems.set(p.syncId, p);
			for (const t of page.templates) pulledTemplates.set(t.syncId, t);
			if (page.prefs) pulledPrefs = page.prefs;
			cursor = page.nextCursor;
			if (!page.hasMore) break;
			if (pages > 10) throw new Error("Pagination loop did not terminate");
		}
		expect(pulledPoems.size).toBe(3);
		expect(pulledTemplates.size).toBe(1);
		expect(pulledPrefs).not.toBeNull();

		// Device C pulls initial cursor (so cursor > 0) before deletion/purge
		const devCInit = (await (
			await api("/api/v1/sync/pull?cursor=0&limit=50", {
				headers: { Authorization: `Bearer ${devC.accessToken}` },
			})
		).json()) as { nextCursor: number };
		const devCStaleCursor = devCInit.nextCursor;
		expect(devCStaleCursor).toBeGreaterThan(0);

		// Conflict test: Device A updates p1 (version 1->2), then Device B pushes stale baseVersion=1 alongside new p4
		const p4Id = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa4";
		const updateA = await api("/api/v1/sync/push", {
			method: "POST",
			headers: headersA,
			body: JSON.stringify({
				poems: [
					{
						syncId: p1Id,
						baseVersion: 1,
						title: "One (Device A)",
						poem: "Edited on A",
						poemRichJson: '[{"insert":"Edited on A\\n"}]',
						createdAt: now,
						lastEdit: now + 1000,
						deletedAt: null,
						isHardDeleted: false,
						updatedAt: now + 1000,
					},
				],
			}),
		});
		expect(updateA.status).toBe(200);

		const conflictPush = (await (
			await api("/api/v1/sync/push", {
				method: "POST",
				headers: headersB,
				body: JSON.stringify({
					poems: [
						{
							syncId: p1Id,
							baseVersion: 1,
							title: "One (Device B)",
							poem: "Edited on B",
							poemRichJson: '[{"insert":"Edited on B\\n"}]',
							createdAt: now,
							lastEdit: now + 2000,
							deletedAt: null,
							isHardDeleted: false,
							updatedAt: now + 2000,
						},
						{
							syncId: p4Id,
							baseVersion: 0,
							title: "Four",
							poem: "Fourth",
							poemRichJson: '[{"insert":"Fourth\\n"}]',
							createdAt: now,
							lastEdit: now + 2000,
							deletedAt: null,
							isHardDeleted: false,
							updatedAt: now + 2000,
						},
					],
				}),
			})
		).json()) as {
			accepted: Array<{ syncId: string }>;
			conflicts: Array<{
				syncId: string;
				serverRecord: { title: string; version: number };
			}>;
		};
		expect(conflictPush.accepted.map((a) => a.syncId)).toEqual([p4Id]);
		expect(conflictPush.conflicts).toHaveLength(1);
		expect(conflictPush.conflicts[0].syncId).toBe(p1Id);
		expect(conflictPush.conflicts[0].serverRecord.title).toBe("One (Device A)");
		expect(conflictPush.conflicts[0].serverRecord.version).toBe(2);

		// Device A permanently deletes p3 (creates tombstone)
		const delTime = now + 3000;
		const delRes = await api("/api/v1/sync/push", {
			method: "POST",
			headers: headersA,
			body: JSON.stringify({
				poems: [
					{
						syncId: p3Id,
						baseVersion: 1,
						title: "Three",
						poem: "Third",
						poemRichJson: '[{"insert":"Third\\n"}]',
						createdAt: now,
						lastEdit: now,
						deletedAt: delTime,
						isHardDeleted: true,
						updatedAt: delTime,
					},
				],
			}),
		});
		expect(delRes.status).toBe(200);

		// Simulate orphan asset created > 24h earlier
		await testEnv.DB.prepare(`UPDATE assets SET created_at = ? WHERE user_id = ? AND asset_id = ?`)
			.bind(delTime - ORPHAN_GRACE_MS - 1000, devA.user.id, orphanId)
			.run();

		// First cleanup pass right after delTime marks orphan deleted_at (tombstone still fresh)
		const pass1 = await runTombstoneCleanup(testEnv, delTime + 1000);
		expect(pass1.purgedPoems).toBe(0);
		expect(pass1.purgedAssets).toBe(0);

		// Second cleanup pass > 30 days later purges tombstone AND orphan R2 asset
		const after31Days = delTime + TOMBSTONE_RETENTION_MS + 60_000;
		const pass2 = await runTombstoneCleanup(testEnv, after31Days);
		expect(pass2.purgedPoems).toBe(1);
		expect(pass2.purgedAssets).toBe(1);

		// Verify orphan asset is gone from R2 while live avatar remains
		expect(await testEnv.ASSETS_BUCKET.head(`users/${devA.user.id}/${orphanId}`)).toBeNull();
		expect(await testEnv.ASSETS_BUCKET.head(`users/${devA.user.id}/${avatarId}`)).not.toBeNull();

		// Device C pulls with stale cursor -> receives sentinel resetRequired: true with empty payload
		const devCSentinel = (await (
			await api(`/api/v1/sync/pull?cursor=${devCStaleCursor}&limit=2`, {
				headers: headersC,
			})
		).json()) as {
			resetRequired: boolean;
			poems: Array<{ syncId: string }>;
			templates: Array<{ syncId: string }>;
			prefs: unknown;
			nextCursor: number;
			hasMore: boolean;
			syncSeq: number;
		};
		expect(devCSentinel.resetRequired).toBe(true);
		expect(devCSentinel.poems).toEqual([]);
		expect(devCSentinel.templates).toEqual([]);
		expect(devCSentinel.prefs).toBeNull();
		expect(devCSentinel.nextCursor).toBe(0);
		expect(devCSentinel.hasMore).toBe(true);
		expect(devCSentinel.syncSeq).toBeGreaterThan(0);

		// Device C restarts cleanly with cursor=0&reset=1 across multiple pages (limit=2)
		const resetPoems: Array<{ syncId: string; isHardDeleted: boolean }> = [];
		let resetCursor = 0;
		let resetPages = 0;
		while (true) {
			resetPages++;
			const page = (await (
				await api(`/api/v1/sync/pull?cursor=${resetCursor}&limit=2&reset=1`, {
					headers: headersC,
				})
			).json()) as {
				resetRequired: boolean;
				poems: Array<{ syncId: string; isHardDeleted: boolean }>;
				nextCursor: number;
				hasMore: boolean;
			};
			expect(page.resetRequired).toBe(false);
			resetPoems.push(...page.poems);
			resetCursor = page.nextCursor;
			if (!page.hasMore) break;
			if (resetPages > 10) throw new Error("Reset pagination loop did not terminate");
		}
		expect(resetPages).toBeGreaterThan(1);
		const devCPoemIds = resetPoems.map((p) => p.syncId).toSorted();
		expect(devCPoemIds).toEqual([p1Id, p2Id, p4Id].toSorted());

		// Drive backup leadership transfer, toggle off, and revoke clearance
		const transfer = (await (
			await api("/api/v1/backup-settings", {
				method: "PATCH",
				headers: headersA,
				body: JSON.stringify({ backupDeviceId: devBId, driveBackupEnabled: false }),
			})
		).json()) as {
			backupSettings: { backupDeviceId: string | null; driveBackupEnabled: boolean };
		};
		expect(transfer.backupSettings).toEqual({
			cloudSyncEnabled: false,
			backupDeviceId: devBId,
			driveBackupEnabled: false,
		});

		const revokeB = await api(`/api/v1/devices/${devBId}`, {
			method: "DELETE",
			headers: headersA,
		});
		expect(revokeB.status).toBe(200);

		const devicesAfter = (await (await api("/api/v1/devices", { headers: headersA })).json()) as {
			devices: Array<{ id: string }>;
			backupSettings: { backupDeviceId: string | null };
		};
		expect(devicesAfter.backupSettings.backupDeviceId).toBeNull();
		expect(devicesAfter.devices.map((d) => d.id)).not.toContain(devBId);
	});
});
