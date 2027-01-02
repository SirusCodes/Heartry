import 'package:drift/drift.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

const _uuid = Uuid();
const _sqlInChunkSize = 500;

abstract final class SyncPrefKeys {
  static const String name = 'name';
  static const String profile = 'profile';
  static const String theme = 'theme';
  static const String accentColor = 'accentColor';
  static const String systemDefaultTheme = 'System Default';
  static const String prefsLocalSeqKey = 'prefs_local_seq';
  static const String prefsSyncedSeqKey = 'prefs_synced_seq';
  static const String prefsServerVersionKey = 'prefsServerVersion';
  static const String cursorKey = 'lastSyncCursor';
}

abstract final class SyncEntityTypes {
  static const String poem = 'poem';
  static const String template = 'template';
  static const String prefs = 'prefs';
}

abstract final class SyncUserKeys {
  static const String userId = 'lastSignedInUserId';
  static const String email = 'lastSignedInUserEmail';
  static const String displayName = 'lastSignedInUserName';
}

bool _sameEpochSecond(DateTime? a, DateTime? b) {
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  return (a.toUtc().millisecondsSinceEpoch ~/ 1000) == (b.toUtc().millisecondsSinceEpoch ~/ 1000);
}

/// Sync-internal DAO helpers (do NOT mark dirty or emit localChanges unless documented).
extension SyncQueries on Database {
  Future<List<PoemModel>> getDirtyPoems() => (select(poem)..where((t) => t.isDirty.equals(true))).get();

  Future<List<TemplateModel>> getDirtyTemplates() => (select(templates)..where((t) => t.isDirty.equals(true))).get();

  Future<List<PoemModel>> getUnsyncedLocalPoems() =>
      (select(poem)..where((t) => t.serverVersion.equals(0) & t.isHardDeleted.equals(false))).get();

  Future<List<TemplateModel>> getUnsyncedLocalTemplates() =>
      (select(templates)..where((t) => t.serverVersion.equals(0) & t.deletedAt.isNull())).get();

  Future<List<PoemModel>> getUnsyncedPoemsForSwitch() =>
      (select(poem)..where((t) => t.isDirty.equals(true) & t.isHardDeleted.equals(false) & t.deletedAt.isNull())).get();

  Future<List<TemplateModel>> getUnsyncedTemplatesForSwitch() =>
      (select(templates)..where((t) => t.isDirty.equals(true) & t.deletedAt.isNull())).get();

  Future<PoemModel?> getPoemBySyncId(String syncId) =>
      (select(poem)..where((t) => t.syncId.equals(syncId))).getSingleOrNull();

  Future<TemplateModel?> getTemplateBySyncId(String syncId) =>
      (select(templates)..where((t) => t.syncId.equals(syncId))).getSingleOrNull();

  Future<int> getPrefsLocalSeq() async {
    final raw = await getSyncStateValue(SyncPrefKeys.prefsLocalSeqKey);
    return int.tryParse(raw ?? '0') ?? 0;
  }

  Future<int> getPrefsSyncedSeq() async {
    final raw = await getSyncStateValue(SyncPrefKeys.prefsSyncedSeqKey);
    return int.tryParse(raw ?? '0') ?? 0;
  }

  /// Marks local synced preferences as dirty by bumping the monotonic local sequence
  /// and notifying [localChanges] listeners so debounced sync runs fire.
  Future<void> markPrefsDirty() async {
    await transaction(() async {
      final current = await getPrefsLocalSeq();
      await setSyncStateValue(SyncPrefKeys.prefsLocalSeqKey, (current + 1).toString());
    });
    emitLocalChange();
  }

  /// Always advances [SyncPrefKeys.prefsServerVersionKey], and marks prefs clean
  /// (`prefs_synced_seq = expectedLocalSeq`) only if no newer local edit occurred.
  Future<void> markPrefsSynced(int serverVersion, {required int expectedLocalSeq}) async {
    await transaction(() async {
      await setSyncStateValue(SyncPrefKeys.prefsServerVersionKey, serverVersion.toString());
      final currentLocalSeq = await getPrefsLocalSeq();
      if (currentLocalSeq <= expectedLocalSeq) {
        await setSyncStateValue(SyncPrefKeys.prefsSyncedSeqKey, expectedLocalSeq.toString());
      }
    });
  }

  /// Always updates [serverVersion]. Clears `isDirty` only when supplied CAS tokens match.
  Future<void> markPoemSynced(
    String syncId,
    int serverVersion, {
    DateTime? expectedUpdatedAt,
    bool? expectedIsHardDeleted,
  }) async {
    await transaction(() async {
      final existing = await getPoemBySyncId(syncId);
      if (existing == null) return;
      final updatedAtMatches = expectedUpdatedAt == null || _sameEpochSecond(existing.updatedAt, expectedUpdatedAt);
      final hardDeleteMatches = expectedIsHardDeleted == null || existing.isHardDeleted == expectedIsHardDeleted;
      if (updatedAtMatches && hardDeleteMatches) {
        await (update(poem)..where((t) => t.id.equals(existing.id!))).write(
          PoemCompanion(serverVersion: Value(serverVersion), isDirty: const Value(false)),
        );
      } else {
        await (update(
          poem,
        )..where((t) => t.id.equals(existing.id!))).write(PoemCompanion(serverVersion: Value(serverVersion)));
      }
    });
  }

  /// Always updates [serverVersion]. Clears `isDirty` only when supplied CAS tokens match.
  Future<void> markTemplateSynced(
    String syncId,
    int serverVersion, {
    DateTime? expectedUpdatedAt,
    DateTime? expectedDeletedAt,
  }) async {
    await transaction(() async {
      final existing = await getTemplateBySyncId(syncId);
      if (existing == null) return;
      final updatedAtMatches = expectedUpdatedAt == null || _sameEpochSecond(existing.updatedAt, expectedUpdatedAt);
      final deletedAtMatches = expectedDeletedAt == null || _sameEpochSecond(existing.deletedAt, expectedDeletedAt);
      if (updatedAtMatches && deletedAtMatches) {
        await (update(templates)..where((t) => t.id.equals(existing.id!))).write(
          TemplatesCompanion(serverVersion: Value(serverVersion), isDirty: const Value(false)),
        );
      } else {
        await (update(
          templates,
        )..where((t) => t.id.equals(existing.id!))).write(TemplatesCompanion(serverVersion: Value(serverVersion)));
      }
    });
  }

  Future<bool> adoptRemotePoemSyncId(
    int localId,
    String remoteSyncId,
    int serverVersion, {
    DateTime? expectedUpdatedAt,
  }) async {
    return transaction(() async {
      final existing = await (select(poem)..where((t) => t.id.equals(localId))).getSingleOrNull();
      if (existing == null || existing.serverVersion != 0) return false;
      if (expectedUpdatedAt != null && !_sameEpochSecond(existing.updatedAt, expectedUpdatedAt)) {
        return false;
      }
      final updated = await (update(poem)..where((t) => t.id.equals(localId) & t.serverVersion.equals(0))).write(
        PoemCompanion(syncId: Value(remoteSyncId), serverVersion: Value(serverVersion), isDirty: const Value(false)),
      );
      return updated > 0;
    });
  }

  Future<bool> adoptRemoteTemplateSyncId(
    int localId,
    String remoteSyncId,
    int serverVersion, {
    DateTime? expectedUpdatedAt,
  }) async {
    return transaction(() async {
      final existing = await (select(templates)..where((t) => t.id.equals(localId))).getSingleOrNull();
      if (existing == null || existing.serverVersion != 0) return false;
      if (expectedUpdatedAt != null && !_sameEpochSecond(existing.updatedAt, expectedUpdatedAt)) {
        return false;
      }
      final updated = await (update(templates)..where((t) => t.id.equals(localId) & t.serverVersion.equals(0))).write(
        TemplatesCompanion(
          syncId: Value(remoteSyncId),
          serverVersion: Value(serverVersion),
          isDirty: const Value(false),
        ),
      );
      return updated > 0;
    });
  }

  Future<void> applyRemotePoem({
    required String syncId,
    required String title,
    required String body,
    required Delta poemRich,
    required DateTime? createdAt,
    required DateTime? lastEdit,
    required DateTime? deletedAt,
    required bool isHardDeleted,
    required DateTime updatedAt,
    required int serverVersion,
  }) async {
    await transaction(() async {
      final existing = await getPoemBySyncId(syncId);
      if (isHardDeleted) {
        if (existing != null) {
          await (delete(poem)..where((t) => t.id.equals(existing.id!))).go();
        }
        return;
      }

      final companion = PoemCompanion(
        syncId: Value(syncId),
        title: Value(title),
        poem: Value(body),
        poemRich: Value(poemRich),
        createdAt: Value(createdAt?.toUtc()),
        lastEdit: Value(lastEdit?.toUtc()),
        deletedAt: Value(deletedAt?.toUtc()),
        isHardDeleted: const Value(false),
        updatedAt: Value(updatedAt.toUtc()),
        serverVersion: Value(serverVersion),
        isDirty: const Value(false),
      );

      if (existing != null) {
        await (update(poem)..where((t) => t.id.equals(existing.id!))).write(companion);
      } else {
        await into(poem).insert(companion);
      }
    });
  }

  Future<void> applyRemoteTemplate({
    required String syncId,
    required String name,
    required String data,
    required bool isDefault,
    required DateTime? deletedAt,
    required DateTime updatedAt,
    required int serverVersion,
  }) async {
    await transaction(() async {
      final existing = await getTemplateBySyncId(syncId);
      if (deletedAt != null) {
        if (existing != null) {
          await (delete(templates)..where((t) => t.id.equals(existing.id!))).go();
        }
        return;
      }

      final companion = TemplatesCompanion(
        syncId: Value(syncId),
        name: Value(name),
        data: Value(data),
        isDefault: Value(isDefault),
        deletedAt: const Value(null),
        updatedAt: Value(updatedAt.toUtc()),
        serverVersion: Value(serverVersion),
        isDirty: const Value(false),
      );

      if (existing != null) {
        await (update(templates)..where((t) => t.id.equals(existing.id!))).write(companion);
      } else {
        await into(templates).insert(companion);
      }
    });
  }

  Future<int> insertLocalCopyPoem(PoemModel original) async {
    final now = DateTime.now().toUtc();
    final copyTitle = original.title.isEmpty ? 'Local Copy' : '${original.title} (Local Copy)';
    final id = await into(poem).insert(
      PoemCompanion.insert(
        title: Value(copyTitle),
        poem: original.poem,
        poemRich: Value(original.poemRich),
        createdAt: Value(original.createdAt?.toUtc() ?? now),
        lastEdit: Value(now),
        deletedAt: Value(original.deletedAt?.toUtc()),
        syncId: Value(_uuid.v4()),
        updatedAt: Value(now),
        serverVersion: const Value(0),
        isDirty: const Value(true),
        isHardDeleted: const Value(false),
      ),
    );
    emitLocalChange();
    return id;
  }

  Future<int> insertLocalCopyTemplate({required String name, required String data}) async {
    final now = DateTime.now().toUtc();
    final id = await into(templates).insert(
      TemplatesCompanion.insert(
        name: '$name (Local Copy)',
        data: data,
        isDefault: const Value(false),
        syncId: Value(_uuid.v4()),
        updatedAt: Value(now),
        serverVersion: const Value(0),
        isDirty: const Value(true),
      ),
    );
    emitLocalChange();
    return id;
  }

  Future<void> purgeAcknowledgedTombstones() async {
    await transaction(() async {
      await (delete(poem)..where((t) => t.isHardDeleted.equals(true) & t.isDirty.equals(false))).go();
      await (delete(templates)..where((t) => t.deletedAt.isNotNull() & t.isDirty.equals(false))).go();
    });
  }

  Future<void> reconcileResetPoems(Set<String> liveSyncIds) async {
    await transaction(() async {
      final cleanSynced = await (select(
        poem,
      )..where((t) => t.isDirty.equals(false) & t.serverVersion.isBiggerThanValue(0))).get();
      final toDelete = cleanSynced
          .where((p) => p.syncId != null && p.syncId!.isNotEmpty && !liveSyncIds.contains(p.syncId))
          .map((p) => p.id!)
          .toList();
      for (var i = 0; i < toDelete.length; i += _sqlInChunkSize) {
        final end = (i + _sqlInChunkSize < toDelete.length) ? i + _sqlInChunkSize : toDelete.length;
        final chunk = toDelete.sublist(i, end);
        await (delete(
          poem,
        )..where((t) => t.id.isIn(chunk) & t.isDirty.equals(false) & t.serverVersion.isBiggerThanValue(0))).go();
      }
    });
  }

  Future<void> reconcileResetTemplates(Set<String> liveSyncIds) async {
    await transaction(() async {
      final cleanSynced = await (select(
        templates,
      )..where((t) => t.isDirty.equals(false) & t.serverVersion.isBiggerThanValue(0))).get();
      final toDelete = cleanSynced
          .where((t) => t.syncId != null && t.syncId!.isNotEmpty && !liveSyncIds.contains(t.syncId))
          .map((t) => t.id!)
          .toList();
      for (var i = 0; i < toDelete.length; i += _sqlInChunkSize) {
        final end = (i + _sqlInChunkSize < toDelete.length) ? i + _sqlInChunkSize : toDelete.length;
        final chunk = toDelete.sublist(i, end);
        await (delete(
          templates,
        )..where((t) => t.id.isIn(chunk) & t.isDirty.equals(false) & t.serverVersion.isBiggerThanValue(0))).go();
      }
    });
  }

  /// Clears all user data and sync metadata (e.g. when switching to a different account).
  Future<void> clearAllLocalDataForAccountSwitch() async {
    await transaction(() async {
      await delete(poem).go();
      await delete(templates).go();
      await delete(syncConflicts).go();
      await delete(syncState).go();
    });
    emitLocalChange();
  }

  /// Clears sync metadata after server account deletion while preserving all
  /// local poems, templates, and preferences so they can sync fresh later.
  Future<void> resetSyncMetadataKeepLocalData() async {
    await transaction(() async {
      await (delete(poem)..where((t) => t.isHardDeleted.equals(true))).go();
      await (delete(templates)..where((t) => t.deletedAt.isNotNull())).go();
      await update(poem).write(const PoemCompanion(serverVersion: Value(0), isDirty: Value(true)));
      await update(templates).write(const TemplatesCompanion(serverVersion: Value(0), isDirty: Value(true)));
      await delete(syncConflicts).go();
      await delete(syncState).go();
    });
  }

  /// Resets sync cursor and conflict queue after restoring a local Drive backup.
  Future<void> resetSyncCursorForRestore() async {
    await transaction(() async {
      await clearConflicts();
      await setSyncStateValue(SyncPrefKeys.cursorKey, '0');
      await deleteSyncStateValue(SyncPrefKeys.prefsServerVersionKey);
      final current = await getPrefsLocalSeq();
      await setSyncStateValue(SyncPrefKeys.prefsLocalSeqKey, (current + 1).toString());
    });
    emitLocalChange();
  }

  Future<void> upsertConflict({
    required String entityType,
    required String syncId,
    required String localPayloadJson,
    required String serverPayloadJson,
    required int serverVersion,
  }) async {
    final now = DateTime.now().toUtc();
    await into(syncConflicts).insert(
      SyncConflictsCompanion.insert(
        entityType: entityType,
        syncId: syncId,
        localPayloadJson: localPayloadJson,
        serverPayloadJson: serverPayloadJson,
        serverVersion: serverVersion,
        detectedAt: now,
      ),
      onConflict: DoUpdate(
        (old) => SyncConflictsCompanion(
          localPayloadJson: Value(localPayloadJson),
          serverPayloadJson: Value(serverPayloadJson),
          serverVersion: Value(serverVersion),
          detectedAt: Value(now),
        ),
        target: [syncConflicts.entityType, syncConflicts.syncId],
      ),
    );
  }

  Stream<List<SyncConflictModel>> watchConflicts() =>
      (select(syncConflicts)..orderBy([(t) => OrderingTerm.desc(t.detectedAt)])).watch();

  Future<List<SyncConflictModel>> getConflicts() =>
      (select(syncConflicts)..orderBy([(t) => OrderingTerm.desc(t.detectedAt)])).get();

  Future<SyncConflictModel?> getConflictById(int id) =>
      (select(syncConflicts)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> deleteConflict(int id) => (delete(syncConflicts)..where((t) => t.id.equals(id))).go();

  Future<void> clearConflicts() => delete(syncConflicts).go();

  Future<String?> getSyncStateValue(String key) async {
    final row = await (select(syncState)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setSyncStateValue(String key, String value) async {
    await into(syncState).insertOnConflictUpdate(SyncStateCompanion.insert(key: key, value: value));
  }

  Future<void> deleteSyncStateValue(String key) => (delete(syncState)..where((t) => t.key.equals(key))).go();

  Future<void> clearSyncState() => delete(syncState).go();
}
