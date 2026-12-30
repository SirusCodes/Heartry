import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../models/sync_model/sync_models.dart';
import '../asset_sync_service.dart';
import '../sync_service.dart';
import 'sync_settings_store.dart';
import 'sync_types.dart';

class _PoemPushEntry {
  const _PoemPushEntry({
    required this.syncId,
    required this.payload,
    required this.expectedUpdatedAt,
    required this.expectedIsHardDeleted,
  });

  final String syncId;
  final SyncPoemPushItem payload;
  final DateTime? expectedUpdatedAt;
  final bool expectedIsHardDeleted;
}

class _TemplatePushEntry {
  const _TemplatePushEntry({
    required this.syncId,
    required this.payload,
    required this.expectedUpdatedAt,
    required this.expectedDeletedAt,
  });

  final String syncId;
  final SyncTemplatePushItem payload;
  final DateTime? expectedUpdatedAt;
  final DateTime? expectedDeletedAt;
}

class SyncPushRunner {
  SyncPushRunner({
    required SyncService apiClient,
    required AssetSyncService assetService,
    required SyncSettingsStore settingsStore,
    required this._sharedPrefsProvider,
  }) : _api = apiClient,
       _assets = assetService,
       _settings = settingsStore;

  static const int _maxPushBatchSize = 50;

  final Database _db = locator<Database>();
  final SyncService _api;
  final AssetSyncService _assets;
  final SyncSettingsStore _settings;
  final Future<SharedPreferences> Function() _sharedPrefsProvider;

  Future<void> pushDirtyRecords() async {
    final conflicts = await _db.getConflicts();
    final conflictedPoemIds = conflicts.where((c) => c.entityType == SyncEntityTypes.poem).map((c) => c.syncId).toSet();
    final conflictedTemplateIds = conflicts
        .where((c) => c.entityType == SyncEntityTypes.template)
        .map((c) => c.syncId)
        .toSet();
    final hasPrefsConflict = conflicts.any((c) => c.entityType == SyncEntityTypes.prefs);

    final poemsBySyncId = <String, _PoemPushEntry>{};
    for (final p in await _db.getDirtyPoems()) {
      final syncId = (p.syncId != null && p.syncId!.isNotEmpty) ? p.syncId! : await _assignPoemSyncId(p);
      if (conflictedPoemIds.contains(syncId)) continue;
      poemsBySyncId[syncId] = _PoemPushEntry(
        syncId: syncId,
        payload: syncPoemToPayload(p, overrideSyncId: syncId),
        expectedUpdatedAt: p.updatedAt,
        expectedIsHardDeleted: p.isHardDeleted,
      );
    }

    final templatesBySyncId = <String, _TemplatePushEntry>{};
    for (final t in await _db.getDirtyTemplates()) {
      final syncId = (t.syncId != null && t.syncId!.isNotEmpty) ? t.syncId! : await _assignTemplateSyncId(t);
      if (conflictedTemplateIds.contains(syncId)) continue;
      final extracted = await _assets.extractTemplateAssets(t.data, uploadToServer: true);
      templatesBySyncId[syncId] = _TemplatePushEntry(
        syncId: syncId,
        payload: syncTemplateToPayload(t, syncId: syncId, extractedDataJson: extracted),
        expectedUpdatedAt: t.updatedAt,
        expectedDeletedAt: t.deletedAt,
      );
    }

    SyncPrefsPushItem? prefsPayload;
    int? capturedPrefsLocalSeq;
    String? uploadedProfileAssetId;
    final prefsLocalSeq = await _settings.getPrefsLocalSeq();
    final prefsSyncedSeq = await _settings.getPrefsSyncedSeq();
    if (prefsLocalSeq > prefsSyncedSeq && !hasPrefsConflict) {
      capturedPrefsLocalSeq = prefsLocalSeq;
      final prefs = await _sharedPrefsProvider();
      final localProfilePath = prefs.getString(SyncPrefKeys.profile);
      if (localProfilePath != null && localProfilePath.isNotEmpty) {
        final uploaded = await _assets.uploadProfileAvatar(localProfilePath);
        // Do not overwrite remote profileAssetId with null when the local file is missing.
        uploadedProfileAssetId = uploaded ?? await _settings.getLastProfileAssetId();
      } else {
        uploadedProfileAssetId = null;
      }
      final baseVersion = await _settings.getPrefsServerVersion();
      prefsPayload = SyncPrefsPushItem(
        baseVersion: baseVersion,
        name: prefs.getString(SyncPrefKeys.name),
        profileAssetId: uploadedProfileAssetId,
        theme: prefs.getString(SyncPrefKeys.theme) ?? SyncPrefKeys.systemDefaultTheme,
        accentColor: prefs.getInt(SyncPrefKeys.accentColor),
        updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
    }

    if (poemsBySyncId.isEmpty && templatesBySyncId.isEmpty && prefsPayload == null) {
      return;
    }

    final poemIter = poemsBySyncId.values.iterator;
    var hasMorePoems = poemIter.moveNext();
    final templateIter = templatesBySyncId.values.iterator;
    var hasMoreTemplates = templateIter.moveNext();
    var sentPrefs = false;

    while (hasMorePoems || hasMoreTemplates || (prefsPayload != null && !sentPrefs)) {
      final batchPoems = <SyncPoemPushItem>[];
      final batchTemplates = <SyncTemplatePushItem>[];
      SyncPrefsPushItem? batchPrefs;
      var count = 0;

      while (hasMorePoems && count < _maxPushBatchSize) {
        batchPoems.add(poemIter.current.payload);
        hasMorePoems = poemIter.moveNext();
        count++;
      }
      while (hasMoreTemplates && count < _maxPushBatchSize) {
        batchTemplates.add(templateIter.current.payload);
        hasMoreTemplates = templateIter.moveNext();
        count++;
      }
      if (prefsPayload != null && !sentPrefs && count < _maxPushBatchSize) {
        batchPrefs = prefsPayload;
        sentPrefs = true;
      }

      final res = await _api.pushChanges(poems: batchPoems, templates: batchTemplates, prefs: batchPrefs);

      for (final acc in res.accepted) {
        switch (acc.entityType) {
          case SyncEntityTypes.poem:
            final entry = poemsBySyncId[acc.syncId];
            await _db.markPoemSynced(
              acc.syncId,
              acc.version,
              expectedUpdatedAt: entry?.expectedUpdatedAt,
              expectedIsHardDeleted: entry?.expectedIsHardDeleted,
            );
          case SyncEntityTypes.template:
            final entry = templatesBySyncId[acc.syncId];
            await _db.markTemplateSynced(
              acc.syncId,
              acc.version,
              expectedUpdatedAt: entry?.expectedUpdatedAt,
              expectedDeletedAt: entry?.expectedDeletedAt,
            );
          case SyncEntityTypes.prefs:
            if (capturedPrefsLocalSeq != null) {
              await _settings.setLastProfileAssetId(uploadedProfileAssetId);
              await _settings.markPrefsSynced(acc.version, expectedLocalSeq: capturedPrefsLocalSeq);
            }
        }
      }

      for (final conflict in res.conflicts) {
        final serverRecord = conflict.serverRecord;
        final isPurged = conflict.status == 'purged' || serverRecord == null;

        // TODO: Avoid requiring the user to tap "Keep Local" a second time on a purged
        // conflict if they already chose Keep Local when resolving a stale conflict —
        // track the pending resolution intent and reset serverVersion to 0 automatically.
        if (isPurged) {
          final localJson = _buildLocalConflictJson(
            entityType: conflict.entityType,
            syncId: conflict.syncId,
            poemsBySyncId: poemsBySyncId,
            templatesBySyncId: templatesBySyncId,
            prefsPayload: prefsPayload,
          );
          await _db.upsertConflict(
            entityType: conflict.entityType,
            syncId: conflict.syncId,
            localPayloadJson: localJson,
            serverPayloadJson: '{"purged":true}',
            serverVersion: 0,
          );
          continue;
        }

        final serverVersion = (serverRecord['version'] as num?)?.toInt() ?? 1;
        if (conflict.entityType == SyncEntityTypes.prefs &&
            prefsPayload != null &&
            capturedPrefsLocalSeq != null &&
            isSamePrefsContent(prefsPayload.toJson(), serverRecord)) {
          await _settings.setLastProfileAssetId(uploadedProfileAssetId);
          await _settings.markPrefsSynced(serverVersion, expectedLocalSeq: capturedPrefsLocalSeq);
          continue;
        }

        final localJson = _buildLocalConflictJson(
          entityType: conflict.entityType,
          syncId: conflict.syncId,
          poemsBySyncId: poemsBySyncId,
          templatesBySyncId: templatesBySyncId,
          prefsPayload: prefsPayload,
        );
        await _db.upsertConflict(
          entityType: conflict.entityType,
          syncId: conflict.syncId,
          localPayloadJson: localJson,
          serverPayloadJson: jsonEncode(serverRecord),
          serverVersion: serverVersion,
        );
      }

      await _db.purgeAcknowledgedTombstones();
    }
  }

  String _buildLocalConflictJson({
    required String entityType,
    required String syncId,
    required Map<String, _PoemPushEntry> poemsBySyncId,
    required Map<String, _TemplatePushEntry> templatesBySyncId,
    required SyncPrefsPushItem? prefsPayload,
  }) => switch (entityType) {
    SyncEntityTypes.poem => jsonEncode(poemsBySyncId[syncId]?.payload.toJson() ?? {'syncId': syncId}),
    SyncEntityTypes.template => jsonEncode(templatesBySyncId[syncId]?.payload.toJson() ?? {'syncId': syncId}),
    SyncEntityTypes.prefs => jsonEncode(prefsPayload?.toJson() ?? const {}),
    _ => '{}',
  };

  Future<String> _assignPoemSyncId(PoemModel p) async {
    final newSyncId = generateSyncId();
    if (p.id != null) {
      await (_db.update(_db.poem)..where((t) => t.id.equals(p.id!))).write(PoemCompanion(syncId: Value(newSyncId)));
    }
    return newSyncId;
  }

  Future<String> _assignTemplateSyncId(TemplateModel t) async {
    final newSyncId = generateSyncId();
    if (t.id != null) {
      await (_db.update(
        _db.templates,
      )..where((row) => row.id.equals(t.id!))).write(TemplatesCompanion(syncId: Value(newSyncId)));
    }
    return newSyncId;
  }
}
