import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/models/sync_model/sync_models.dart';
import 'package:heartry/services/sync_engine.dart';
import 'package:heartry/utils/workmanager_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/sync_test_fixtures.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SyncTestHarness harness;
  late int prefsAppliedCount;
  late StreamSubscription<SyncPrefsAppliedEvent> prefsSub;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefsAppliedCount = 0;
    harness = await SyncTestHarness.create(prefix: 'heartry_sync_engine_');
    prefsSub = harness.engine.prefsAppliedStream.listen((_) {
      prefsAppliedCount++;
    });
  });

  tearDown(() async {
    await prefsSub.cancel();
    await harness.dispose();
  });

  test('isSyncEnabled defaults to false', () async {
    expect(await harness.engine.isSyncEnabled(), isFalse);
  });

  test('dedupes identical unsynced Welcome poem on first pull', () async {
    await harness.engine.setSyncEnabled(true);
    final delta = Delta()..insert('Welcome to Heartry\n');
    await harness.db.insertPoem(buildPoem(title: 'Welcome!!', poem: 'Welcome to Heartry', poemRich: delta));

    const remoteSyncId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
    harness.api.serverSeq = 1;
    harness.api.serverPoems[remoteSyncId] = buildServerPoem(
      syncId: remoteSyncId,
      title: 'Welcome!!',
      poem: 'Welcome to Heartry',
      poemRich: delta,
      version: 1,
      syncSeq: 1,
    );

    await harness.engine.syncNow();

    final poems = await harness.db.getPoems();
    expect(poems, hasLength(1));
    expect(poems.first.syncId, remoteSyncId);
    expect(poems.first.serverVersion, 1);
    expect(poems.first.isDirty, isFalse);
  });

  test('content hashes do not trim, ignore timestamp drift, and include deletedAt/isHardDeleted', () {
    final h1 = computePoemContentHash(title: 'Hi', poem: 'Body', poemRichJson: '[]');
    final h2 = computePoemContentHash(title: 'Hi ', poem: 'Body', poemRichJson: '[]');
    expect(h1, isNot(equals(h2)));

    final hDeleted = computePoemContentHash(
      title: 'Hi',
      poem: 'Body',
      poemRichJson: '[]',
      deletedAt: DateTime.utc(2026, 5, 1, 10, 0, 0),
    );
    expect(h1, isNot(equals(hDeleted)));

    final hHardDeleted = computePoemContentHash(title: 'Hi', poem: 'Body', poemRichJson: '[]', isHardDeleted: true);
    expect(h1, isNot(equals(hHardDeleted)));

    final t1 = computeTemplateContentHash(name: 'Tpl', dataJson: '{}', isDefault: false);
    final t2 = computeTemplateContentHash(name: 'Tpl ', dataJson: '{}', isDefault: false);
    final tDel = computeTemplateContentHash(
      name: 'Tpl',
      dataJson: '{}',
      isDefault: false,
      deletedAt: DateTime.utc(2026, 5, 1, 10, 0, 0),
    );
    expect(t1, isNot(equals(t2)));
    expect(t1, isNot(equals(tDel)));
  });

  test('purges local tombstone immediately after server ack', () async {
    await harness.engine.setSyncEnabled(true);
    final id = await harness.db.insertPoem(buildPoem(title: 'To Delete', poem: 'Bye'));
    await harness.engine.syncNow();

    final synced = (await harness.db.getPoemById(id))!;
    expect(synced.serverVersion, 1);

    await harness.db.hardDeletePoems([synced]);
    final beforePush = await (harness.db.select(harness.db.poem)).get();
    expect(beforePush.single.isHardDeleted, isTrue);

    await harness.engine.syncNow();

    final afterPush = await (harness.db.select(harness.db.poem)).get();
    expect(afterPush, isEmpty);
  });

  test('CAS keeps poem dirty when edited concurrently during push', () async {
    await harness.engine.setSyncEnabled(true);
    final oldTime = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    final id = await harness.db
        .into(harness.db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('V1'),
            poem: 'Initial',
            syncId: const Value('ffffffff-ffff-4fff-8fff-fffffffffff1'),
            updatedAt: Value(oldTime),
            serverVersion: const Value(0),
            isDirty: const Value(true),
            isHardDeleted: const Value(false),
          ),
        );
    harness.api.onBeforePushResponse = () async {
      final current = (await harness.db.getPoemById(id))!;
      await harness.db.updatePoem(current.copyWith(title: 'V2 concurrent edit'));
    };

    await harness.engine.syncNow();

    final after = (await harness.db.getPoemById(id))!;
    expect(after.serverVersion, 1);
    expect(after.isDirty, isTrue);
    expect(after.title, 'V2 concurrent edit');
  });

  test('detects conflict and resolves with Keep Both', () async {
    await harness.engine.setSyncEnabled(true);
    final id = await harness.db.insertPoem(buildPoem(title: 'Shared', poem: 'Original'));
    await harness.engine.syncNow();
    final synced = (await harness.db.getPoemById(id))!;

    harness.api.serverSeq++;
    harness.api.serverPoems[synced.syncId!] = buildServerPoem(
      syncId: synced.syncId!,
      title: 'Shared (Cloud)',
      poem: 'Cloud body',
      version: 2,
      syncSeq: harness.api.serverSeq,
    );

    await harness.db.updatePoem(
      synced.copyWith(title: 'Shared (Local)', poem: 'Local body', poemRich: Delta()..insert('Local body\n')),
    );

    await harness.engine.syncNow();
    final conflicts = await harness.db.getConflicts();
    expect(conflicts, hasLength(1));

    await harness.engine.resolveConflict(conflicts.first, ConflictResolution.keepBoth);

    expect(await harness.db.getConflicts(), isEmpty);
    final allPoems = await harness.db.getPoems();
    expect(allPoems, hasLength(2));
    expect(allPoems.any((p) => p.title == 'Shared (Cloud)'), isTrue);
    expect(allPoems.any((p) => p.title == 'Shared (Local) (Local Copy)'), isTrue);
  });

  test('handles status: purged conflict with keepLocal and keepCloud', () async {
    await harness.engine.setSyncEnabled(true);
    final idKeep = await harness.db.insertPoem(buildPoem(title: 'Purged Keep Local', poem: 'Save me'));
    final idDrop = await harness.db.insertPoem(buildPoem(title: 'Purged Drop', poem: 'Bye'));
    await harness.engine.syncNow();

    final keepSynced = (await harness.db.getPoemById(idKeep))!;
    final dropSynced = (await harness.db.getPoemById(idDrop))!;

    harness.api.serverPoems.remove(keepSynced.syncId);
    harness.api.serverPoems.remove(dropSynced.syncId);
    harness.api.purgedPoemSyncIds.addAll([keepSynced.syncId!, dropSynced.syncId!]);
    await harness.db.updatePoem(keepSynced.copyWith(title: 'Purged Keep Local v2'));
    await harness.db.updatePoem(dropSynced.copyWith(title: 'Purged Drop v2'));

    await harness.engine.syncNow();
    final conflicts = await harness.db.getConflicts();
    expect(conflicts, hasLength(2));

    final keepConflict = conflicts.firstWhere((c) => c.syncId == keepSynced.syncId);
    final dropConflict = conflicts.firstWhere((c) => c.syncId == dropSynced.syncId);
    expect(jsonDecode(keepConflict.serverPayloadJson)['purged'], isTrue);

    await harness.engine.resolveConflict(keepConflict, ConflictResolution.keepLocal);
    final afterKeep = (await harness.db.getPoemById(idKeep))!;
    // resolveConflict resets serverVersion to 0, then syncNow re-uploads as a new v1 poem
    expect(afterKeep.serverVersion, 1);
    expect(afterKeep.isDirty, isFalse);
    expect(harness.api.serverPoems[keepSynced.syncId]?['title'], 'Purged Keep Local v2');

    await harness.engine.resolveConflict(dropConflict, ConflictResolution.keepCloud);
    expect(await harness.db.getPoemById(idDrop), isNull);
    expect(await harness.db.getConflicts(), isEmpty);
  });

  test('multi-page resetRequired sentinel holds cursor and reconciles atomically', () async {
    await harness.engine.setSyncEnabled(true);
    await harness.db.insertPoem(buildPoem(title: 'Stale Deleted', poem: 'Old'));
    await harness.engine.syncNow();
    expect(await harness.db.getPoems(), hasLength(1));

    harness.api.serverPoems.clear();
    harness.api.serverSeq++;
    harness.api.serverPoems['bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1'] = buildServerPoem(
      syncId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
      title: 'Live After Reset',
      poem: 'Fresh',
      version: 1,
      syncSeq: harness.api.serverSeq,
    );
    harness.api.nextPullResetRequired = true;

    await harness.engine.syncNow();

    expect(harness.api.pullCalls.length, greaterThanOrEqualTo(2));
    expect(harness.api.pullCalls.any((c) => c.reset && c.cursor == 0), isTrue);
    final poems = await harness.db.getPoems();
    expect(poems, hasLength(1));
    expect(poems.first.title, 'Live After Reset');
    expect(await harness.db.getSyncStateValue(SyncPrefKeys.cursorKey), harness.api.serverSeq.toString());
  });

  test('template remote-delete echo with stale serverVersion does not overwrite local edit', () async {
    await harness.engine.setSyncEnabled(true);
    final tplId = await harness.db.insertTemplate(
      const TemplateModel(
        name: 'My Tpl',
        data: '{"type":"solid_background"}',
        isDefault: false,
        serverVersion: 0,
        isDirty: true,
      ),
    );
    await harness.engine.syncNow();
    final synced = (await harness.db.getTemplates()).firstWhere((t) => t.id == tplId);
    expect(synced.serverVersion, 1);

    await harness.db.updateTemplate(synced.copyWith(name: 'My Tpl Local Edit'));

    // Stale remote echo at same serverVersion 1 with deletedAt set
    harness.api.serverSeq++;
    harness.api.serverTemplates[synced.syncId!] = buildServerTemplate(
      syncId: synced.syncId!,
      name: 'My Tpl',
      version: 1,
      syncSeq: harness.api.serverSeq,
      deletedAt: DateTime.now().toUtc(),
    );

    // Disable push by clearing dirty? No, test pull handler via direct pull after remote seq bump
    harness.api.pushError = null;
    // Push would conflict only if server version bumped; here verify pull echo does not create conflict
    await harness.engine.syncNow();
    expect(await harness.db.getConflicts(), isEmpty);
    expect((await harness.db.getTemplates()).any((t) => t.name == 'My Tpl Local Edit'), isTrue);
  });

  test('push batches poems exceeding 50 per request', () async {
    await harness.engine.setSyncEnabled(true);
    for (var i = 0; i < 65; i++) {
      await harness.db.insertPoem(buildPoem(title: 'Batch $i', poem: 'Body $i'));
    }

    await harness.engine.syncNow();

    expect(harness.api.pushCalls.length, greaterThanOrEqualTo(2));
    expect(harness.api.pushCalls.first.poems.length, lessThanOrEqualTo(50));
    expect(harness.api.serverPoems.length, 65);
  });

  test('assigns UUID to dirty row with null syncId before pushing', () async {
    await harness.engine.setSyncEnabled(true);
    final id = await harness.db
        .into(harness.db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('No SyncId'),
            poem: 'Body',
            syncId: const Value(null),
            serverVersion: const Value(0),
            isDirty: const Value(true),
            isHardDeleted: const Value(false),
          ),
        );

    await harness.engine.syncNow();

    final pushed = (await harness.db.getPoemById(id))!;
    expect(pushed.syncId, isNotNull);
    expect(pushed.syncId, isNotEmpty);
    expect(pushed.serverVersion, 1);
    expect(pushed.isDirty, isFalse);
  });

  test('re-entrancy queues follow-up syncNow and dispose completes queued waiters safely', () async {
    await harness.engine.setSyncEnabled(true);
    await harness.db.insertPoem(buildPoem(title: 'First'));
    final first = harness.engine.syncNow();
    final second = harness.engine.syncNow();
    await Future.wait([first, second]);

    await harness.engine.dispose();
    // Should not throw after dispose
    await harness.engine.syncNow();
  });

  test('prefs pull removes name when remote name is null and handles missing avatar file safely', () async {
    await harness.engine.setSyncEnabled(true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SyncPrefKeys.name, 'Old Name');
    await prefs.setString(SyncPrefKeys.profile, '${harness.tempDir.path}/does_not_exist.jpg');

    harness.api.serverSeq++;
    harness.api.serverPrefs = {
      'name': null,
      'theme': 'Dark',
      'accentColor': null,
      'profileAssetId': null,
      'version': 1,
      'syncSeq': harness.api.serverSeq,
      'updatedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
    };

    await harness.engine.syncNow();

    expect(prefs.containsKey(SyncPrefKeys.name), isFalse);
    expect(prefsAppliedCount, 1);
  });

  test('clearLocalDataForAccountSwitch wipes DB and preserves onboarding flag', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SyncPrefKeys.name, 'Alice');
    await prefs.setBool('hasCompletedOnboarding', true);
    await harness.db.insertPoem(buildPoem(title: 'Secret'));

    await harness.engine.clearLocalDataForAccountSwitch();

    expect(await harness.db.getPoems(), isEmpty);
    expect((await harness.db.getTemplates()).every((t) => t.isDefault), isTrue);
    expect(prefs.containsKey(SyncPrefKeys.name), isFalse);
    expect(prefs.getBool('hasCompletedOnboarding'), isTrue);
  });

  test('disableForSignOut keeps local data intact for Case 1 conflict detection', () async {
    const syncId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9';
    harness.api.signedIn = true;
    await harness.engine.setSyncEnabled(true);

    // Seed a synced poem at v1
    harness.api.serverPoems[syncId] = buildServerPoem(
      syncId: syncId,
      title: 'Shared',
      poem: 'v1',
      version: 1,
      syncSeq: 1,
    );
    await harness.engine.syncNow();

    // Sign out without clearing local data
    harness.api.signedIn = false;
    await harness.engine.disableForSignOut();

    // User edits poem locally while signed out
    final localPoem = await harness.db.getPoemBySyncId(syncId);
    expect(localPoem, isNotNull);
    await harness.db.updatePoem(localPoem!.copyWith(poem: 'local offline edit', isDirty: true));

    // User signs back in with the same account; server has v2
    harness.api.signedIn = true;
    harness.api.serverPoems[syncId] = buildServerPoem(
      syncId: syncId,
      title: 'Shared',
      poem: 'remote v2',
      version: 2,
      syncSeq: 2,
    );
    await harness.engine.syncNow();

    final conflicts = await harness.db.getConflicts();
    expect(conflicts, hasLength(1));
    expect(conflicts.first.syncId, syncId);
    expect(conflicts.first.serverVersion, 2);
  });

  test('leader-gates Drive backup, fails closed when offline with empty cache, and handles hour >= 2 delay', () async {
    // Free user (not signed in): allowed
    harness.api.signedIn = false;
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isTrue,
    );

    // Signed in, offline with empty cache: fail closed (false)
    harness.api.signedIn = true;
    harness.api.throwOnListDevices = true;
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isFalse,
    );

    // Online, this device is leader: allowed
    harness.api.throwOnListDevices = false;
    harness.api.backupSettings = SyncBackupSettings(driveBackupEnabled: true, backupDeviceId: harness.api.deviceId);
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isTrue,
    );

    // Different leader: skip
    harness.api.backupSettings = const SyncBackupSettings(
      driveBackupEnabled: true,
      backupDeviceId: '99999999-9999-4999-8999-999999999999',
    );
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isFalse,
    );

    // Disabled globally: skip
    harness.api.backupSettings = SyncBackupSettings(driveBackupEnabled: false, backupDeviceId: harness.api.deviceId);
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isFalse,
    );

    // Offline fallback uses cached value
    harness.api.throwOnListDevices = true;
    expect(
      await shouldRunDriveBackup(
        syncService: harness.api,
        apiClient: harness.api.apiClient,
        deviceService: harness.api.deviceService,
      ),
      isFalse,
    );

    // Jitter bounds before 03:00
    final beforeThree = DateTime(2026, 12, 26, 1, 0, 0);
    expect(computeNightlySyncInitialDelay(now: beforeThree, jitterMinutes: 0), const Duration(hours: 2));
    expect(computeNightlySyncInitialDelay(now: beforeThree, jitterMinutes: 59), const Duration(hours: 2, minutes: 59));

    // At 02:30, schedules for 03:00 today (30m)
    final atTwoThirty = DateTime(2026, 12, 26, 2, 30, 0);
    expect(computeNightlySyncInitialDelay(now: atTwoThirty, jitterMinutes: 0), const Duration(minutes: 30));

    // When hour >= 3, schedules for next day around 03:00
    final afterThree = DateTime(2026, 12, 26, 3, 30, 0);
    expect(computeNightlySyncInitialDelay(now: afterThree, jitterMinutes: 0), const Duration(hours: 23, minutes: 30));
  });
}
