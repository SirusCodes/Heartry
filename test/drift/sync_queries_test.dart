import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/models/converters.dart';

import '../helpers/sync_test_fixtures.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Database db;

  setUp(() {
    db = Database(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('updatePoem preserves syncId and serverVersion and clears nullable deletedAt', () async {
    const syncId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
    final deletedAt = DateTime.utc(2026, 6, 1, 12, 0, 0);
    final id = await db.insertPoem(
      buildPoem(
        title: 'Original',
        poem: 'Body',
        syncId: syncId,
        serverVersion: 3,
        isDirty: false,
        deletedAt: deletedAt,
      ),
    );
    await db.markPoemSynced(syncId, 3);

    await db.updatePoem(
      buildPoem(
        id: id,
        title: 'Updated',
        poem: 'Updated Body',
        syncId: '', // caller lost syncId
        serverVersion: 0, // caller has stale version
        deletedAt: null, // explicitly clearing nullable deletedAt
      ),
    );

    final updated = (await db.getPoemById(id))!;
    expect(updated.title, 'Updated');
    expect(updated.syncId, syncId);
    expect(updated.serverVersion, 3);
    expect(updated.deletedAt, isNull);
    expect(updated.isDirty, isTrue);
  });

  test('hardDeletePoems transactionally deletes unsynced and tombstones synced rows', () async {
    final unsyncedId = await db.insertPoem(buildPoem(title: 'Unsynced', serverVersion: 0));
    final syncedId = await db.insertPoem(
      buildPoem(title: 'Synced', syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', serverVersion: 2),
    );
    await db.markPoemSynced('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 2);

    final unsynced = (await db.getPoemById(unsyncedId))!;
    final synced = (await db.getPoemById(syncedId))!;

    await db.hardDeletePoems([unsynced, synced]);

    final rows = await db.select(db.poem).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, syncedId);
    expect(rows.single.isHardDeleted, isTrue);
    expect(rows.single.isDirty, isTrue);
    expect(rows.single.syncId, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2');
  });

  test('deleteTemplate deletes unsynced and tombstones synced templates', () async {
    final unsyncedId = await db.insertTemplate(
      const TemplateModel(
        name: 'Temp',
        data: '{"type":"solid_background"}',
        isDefault: false,
        serverVersion: 0,
        isDirty: true,
      ),
    );
    final syncedId = await db.insertTemplate(
      const TemplateModel(
        name: 'Synced',
        data: '{"type":"solid_background"}',
        isDefault: false,
        serverVersion: 0,
        isDirty: true,
      ),
    );
    final unsyncedTpl = (await db.getTemplates()).firstWhere((t) => t.id == unsyncedId);
    final syncedTpl = (await db.getTemplates()).firstWhere((t) => t.id == syncedId);
    await db.markTemplateSynced(syncedTpl.syncId!, 4);

    await db.deleteTemplate(unsyncedTpl);
    await db.deleteTemplate(syncedTpl);

    final remaining = await db.select(db.templates).get();
    final unsyncedRow = remaining.where((t) => t.id == unsyncedId);
    final syncedRow = remaining.firstWhere((t) => t.id == syncedId);
    expect(unsyncedRow, isEmpty);
    expect(syncedRow.deletedAt, isNotNull);
    expect(syncedRow.isDirty, isTrue);
  });

  test('upsertConflict preserves row id on conflict update', () async {
    await db.upsertConflict(
      entityType: SyncEntityTypes.poem,
      syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
      localPayloadJson: '{"title":"v1"}',
      serverPayloadJson: '{"title":"s1"}',
      serverVersion: 1,
    );
    final initial = (await db.getConflicts()).single;

    await db.upsertConflict(
      entityType: SyncEntityTypes.poem,
      syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
      localPayloadJson: '{"title":"v2"}',
      serverPayloadJson: '{"title":"s2"}',
      serverVersion: 2,
    );
    final updated = (await db.getConflicts()).single;

    expect(updated.id, initial.id);
    expect(updated.serverVersion, 2);
    expect(updated.localPayloadJson, '{"title":"v2"}');
  });

  test('reconcileResetPoems and reconcileResetTemplates keep concurrent dirty edits', () async {
    const cleanPoemId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa4';
    const dirtyPoemId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa5';
    await db.insertPoem(buildPoem(title: 'Clean', syncId: cleanPoemId, serverVersion: 1, isDirty: false));
    await db.markPoemSynced(cleanPoemId, 1);
    await db.insertPoem(buildPoem(title: 'Dirty', syncId: dirtyPoemId, serverVersion: 1, isDirty: true));
    await db.markPoemSynced(dirtyPoemId, 1);
    final dirtyRow = (await db.getPoemBySyncId(dirtyPoemId))!;
    await db.updatePoem(dirtyRow.copyWith(title: 'Dirty Local Edit'));

    await db.reconcileResetPoems({});
    final poemsAfter = await db.getPoems();
    expect(poemsAfter.map((p) => p.syncId), [dirtyPoemId]);

    const cleanTplId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1';
    const dirtyTplId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2';
    await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'Clean Tpl',
            data: '{}',
            syncId: const Value(cleanTplId),
            serverVersion: const Value(1),
            isDirty: const Value(false),
          ),
        );
    await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'Dirty Tpl',
            data: '{}',
            syncId: const Value(dirtyTplId),
            serverVersion: const Value(1),
            isDirty: const Value(true),
          ),
        );

    await db.reconcileResetTemplates({});
    final templatesAfter = await db.getTemplates();
    final remainingSyncIds = templatesAfter.map((t) => t.syncId).toSet();
    expect(remainingSyncIds, contains(dirtyTplId));
    expect(remainingSyncIds, isNot(contains(cleanTplId)));
  });

  test('insertBatchPoems keeps syncId and resets serverVersion to 0 and isDirty to true', () async {
    const existingSyncId = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1';
    await db.insertBatchPoems([
      buildPoem(
        title: 'Restored',
        poem: 'From Drive',
        poemRich: Delta()..insert('From Drive\n'),
        syncId: existingSyncId,
        serverVersion: 7,
        isDirty: false,
      ),
    ]);

    final restored = (await db.getPoemBySyncId(existingSyncId))!;
    expect(restored.syncId, existingSyncId);
    expect(restored.serverVersion, 0);
    expect(restored.isDirty, isTrue);

    final converted = const PoemModelConverter()
        .fromJson(
          const PoemModelConverter().toJson([
            buildPoem(title: 'Conv', syncId: existingSyncId, serverVersion: 9, isDirty: false),
          ]),
        )
        .single;
    expect(converted.syncId, existingSyncId);
    expect(converted.serverVersion, 0);
    expect(converted.isDirty, isTrue);
  });

  test('searchPoems strips repeated trailing asterisks', () async {
    await db.insertPoem(buildPoem(title: 'Starlight', poem: 'Shining bright'));
    final results = await db.searchPoems('Star***');
    expect(results, hasLength(1));
  });

  test('markPoemSynced and markTemplateSynced respect CAS tokens', () async {
    const syncId = 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1';
    final t1 = DateTime.utc(2026, 6, 1, 10, 0, 0);
    final t2 = DateTime.utc(2026, 6, 1, 10, 5, 0);
    await db
        .into(db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('CAS Poem'),
            poem: 'V1',
            syncId: const Value(syncId),
            updatedAt: Value(t2),
            serverVersion: const Value(0),
            isDirty: const Value(true),
            isHardDeleted: const Value(false),
          ),
        );

    // Stale token: serverVersion advances, isDirty remains true
    await db.markPoemSynced(syncId, 1, expectedUpdatedAt: t1, expectedIsHardDeleted: false);
    var row = (await db.getPoemBySyncId(syncId))!;
    expect(row.serverVersion, 1);
    expect(row.isDirty, isTrue);

    // Matching token: clears isDirty
    await db.markPoemSynced(syncId, 2, expectedUpdatedAt: t2, expectedIsHardDeleted: false);
    row = (await db.getPoemBySyncId(syncId))!;
    expect(row.serverVersion, 2);
    expect(row.isDirty, isFalse);
  });

  test('clearAllLocalDataForAccountSwitch wipes user data and templates', () async {
    await db.insertPoem(buildPoem(title: 'User Poem'));
    await db.setSyncStateValue(SyncPrefKeys.cursorKey, '42');
    await db.upsertConflict(
      entityType: SyncEntityTypes.poem,
      syncId: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1',
      localPayloadJson: '{}',
      serverPayloadJson: '{}',
      serverVersion: 1,
    );

    await db.clearAllLocalDataForAccountSwitch();

    expect(await db.getPoems(), isEmpty);
    expect(await db.getConflicts(), isEmpty);
    expect(await db.getSyncStateValue(SyncPrefKeys.cursorKey), isNull);
    expect(await db.getTemplates(), isEmpty);
  });

  test('getUnsyncedPoemsForSwitch and getUnsyncedTemplatesForSwitch exclude clean and deleted records', () async {
    await db.insertPoem(buildPoem(title: 'Dirty Live', isDirty: true, isHardDeleted: false));
    await db
        .into(db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('Clean Live'),
            poem: 'Clean',
            isDirty: const Value(false),
            isHardDeleted: const Value(false),
            serverVersion: const Value(1),
          ),
        );
    await db
        .into(db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('Dirty Hard Deleted'),
            poem: 'Deleted',
            isDirty: const Value(true),
            isHardDeleted: const Value(true),
            serverVersion: const Value(1),
          ),
        );
    await db
        .into(db.poem)
        .insert(
          PoemCompanion.insert(
            title: const Value('Dirty Soft Deleted'),
            poem: 'Trashed',
            deletedAt: Value(DateTime.now().toUtc()),
            isDirty: const Value(true),
            isHardDeleted: const Value(false),
            serverVersion: const Value(1),
          ),
        );

    await db.insertTemplate(
      const TemplateModel(name: 'Dirty Template', data: '{}', isDefault: false, serverVersion: 0, isDirty: true),
    );
    await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'Clean Template',
            data: '{}',
            isDirty: const Value(false),
            serverVersion: const Value(1),
          ),
        );
    await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'Deleted Template',
            data: '{}',
            isDirty: const Value(true),
            deletedAt: Value(DateTime.now().toUtc()),
          ),
        );

    final poems = await db.getUnsyncedPoemsForSwitch();
    final templates = await db.getUnsyncedTemplatesForSwitch();

    expect(poems.map((p) => p.title), ['Dirty Live']);
    expect(templates.map((t) => t.name), ['Dirty Template']);
  });

  test(
    'resetSyncCursorForRestore clears conflicts, resets cursor, deletes prefsServerVersion, bumps localSeq',
    () async {
      await db.setSyncStateValue(SyncPrefKeys.cursorKey, '99');
      await db.setSyncStateValue(SyncPrefKeys.prefsServerVersionKey, '5');
      await db.upsertConflict(
        entityType: SyncEntityTypes.prefs,
        syncId: SyncEntityTypes.prefs,
        localPayloadJson: '{}',
        serverPayloadJson: '{}',
        serverVersion: 5,
      );
      final beforeSeq = await db.getPrefsLocalSeq();

      await db.resetSyncCursorForRestore();

      expect(await db.getConflicts(), isEmpty);
      expect(await db.getSyncStateValue(SyncPrefKeys.cursorKey), '0');
      expect(await db.getSyncStateValue(SyncPrefKeys.prefsServerVersionKey), isNull);
      expect(await db.getPrefsLocalSeq(), beforeSeq + 1);
    },
  );

  test('resetSyncMetadataKeepLocalData keeps live data dirty, drops tombstones, and clears sync state', () async {
    final livePoemId = await db.insertPoem(
      buildPoem(title: 'Keep Me', syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa10', serverVersion: 3, isDirty: false),
    );
    final tombstoneId = await db.insertPoem(
      buildPoem(
        title: 'Hard Deleted Tombstone',
        syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa11',
        serverVersion: 4,
        isDirty: false,
        deletedAt: DateTime.utc(2026, 6, 1),
      ),
    );
    await (db.update(
      db.poem,
    )..where((t) => t.id.equals(tombstoneId))).write(const PoemCompanion(isHardDeleted: Value(true)));
    final liveTemplateId = await db.insertTemplate(
      const TemplateModel(
        name: 'Keep Template',
        data: '{}',
        isDefault: false,
        syncId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb10',
        serverVersion: 2,
        isDirty: false,
      ),
    );
    await db.insertTemplate(
      TemplateModel(
        name: 'Deleted Template',
        data: '{}',
        isDefault: false,
        syncId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb11',
        serverVersion: 2,
        isDirty: false,
        deletedAt: DateTime.utc(2026, 6, 1),
      ),
    );
    await db.setSyncStateValue(SyncPrefKeys.cursorKey, '42');
    await db.upsertConflict(
      entityType: SyncEntityTypes.poem,
      syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa10',
      localPayloadJson: '{}',
      serverPayloadJson: '{}',
      serverVersion: 3,
    );

    await db.resetSyncMetadataKeepLocalData();

    final poems = await db.select(db.poem).get();
    expect(poems, hasLength(1));
    expect(poems.single.id, livePoemId);
    expect(poems.single.title, 'Keep Me');
    expect(poems.single.serverVersion, 0);
    expect(poems.single.isDirty, isTrue);

    final templates = await db.select(db.templates).get();
    final keptTemplate = templates.firstWhere((t) => t.id == liveTemplateId);
    expect(keptTemplate.name, 'Keep Template');
    expect(keptTemplate.serverVersion, 0);
    expect(keptTemplate.isDirty, isTrue);
    expect(templates.where((t) => t.name == 'Deleted Template'), isEmpty);

    expect(await db.getConflicts(), isEmpty);
    expect(await db.getSyncStateValue(SyncPrefKeys.cursorKey), isNull);
  });
}
