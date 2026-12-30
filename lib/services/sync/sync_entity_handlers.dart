import 'dart:convert';
import 'dart:developer';

import 'package:drift/drift.dart' show Value;
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../models/sync_model/sync_models.dart';
import '../asset_sync_service.dart';
import 'sync_settings_store.dart';
import 'sync_types.dart';

class SyncEntityHandlers {
  SyncEntityHandlers({
    required AssetSyncService assetService,
    required SyncSettingsStore settingsStore,
    required this._sharedPrefsProvider,
    this._onPrefsApplied,
    this._onThemePrefsApplied,
  }) : _assets = assetService,
       _settings = settingsStore;

  final Database _db = locator<Database>();
  final AssetSyncService _assets;
  final SyncSettingsStore _settings;
  final Future<SharedPreferences> Function() _sharedPrefsProvider;
  final void Function()? _onPrefsApplied;
  final void Function()? _onThemePrefsApplied;

  Future<void> applyPulledPoem(SyncPoemRecord remote) async {
    final syncId = remote.syncId;
    final title = remote.title;
    final body = remote.poem;
    final poemRichJson = remote.poemRichJson;
    final serverVersion = remote.version;
    final isHardDeleted = remote.isHardDeleted;
    final createdAt = syncToDateTime(remote.createdAt);
    final lastEdit = syncToDateTime(remote.lastEdit);
    final deletedAt = syncToDateTime(remote.deletedAt);
    final updatedAt = syncToDateTime(remote.updatedAt) ?? DateTime.now().toUtc();

    final local = await _db.getPoemBySyncId(syncId);
    if (local == null) {
      // First-time merge dedupe against unsynced local poems (e.g. Welcome)
      if (!isHardDeleted) {
        final remoteHash = computePoemContentHash(
          title: title,
          poem: body,
          poemRichJson: poemRichJson,
          deletedAt: deletedAt,
          isHardDeleted: isHardDeleted,
        );
        final unsynced = await _db.getUnsyncedLocalPoems();
        for (final candidate in unsynced) {
          final candidateHash = computePoemContentHash(
            title: candidate.title,
            poem: candidate.poem,
            poemRichJson: jsonEncode(candidate.poemRich.toJson()),
            deletedAt: candidate.deletedAt,
            isHardDeleted: candidate.isHardDeleted,
          );
          if (candidateHash == remoteHash) {
            await _db.adoptRemotePoemSyncId(
              candidate.id!,
              syncId,
              serverVersion,
              expectedUpdatedAt: candidate.updatedAt,
            );
            return;
          }
        }
      }

      await _db.applyRemotePoem(
        syncId: syncId,
        title: title,
        body: body,
        poemRich: syncDecodeDelta(poemRichJson),
        createdAt: createdAt,
        lastEdit: lastEdit,
        deletedAt: deletedAt,
        isHardDeleted: isHardDeleted,
        updatedAt: updatedAt,
        serverVersion: serverVersion,
      );
      return;
    }

    if (!local.isDirty) {
      await _db.applyRemotePoem(
        syncId: syncId,
        title: title,
        body: body,
        poemRich: syncDecodeDelta(poemRichJson),
        createdAt: createdAt,
        lastEdit: lastEdit,
        deletedAt: deletedAt,
        isHardDeleted: isHardDeleted,
        updatedAt: updatedAt,
        serverVersion: serverVersion,
      );
      return;
    }

    // Echo of our own previously synced version — do not conflict with self
    if (local.serverVersion >= serverVersion) {
      return;
    }

    // Dual hard-delete converges cleanly without conflict
    if (local.isHardDeleted && isHardDeleted) {
      await _db.markPoemSynced(
        syncId,
        serverVersion,
        expectedUpdatedAt: local.updatedAt,
        expectedIsHardDeleted: local.isHardDeleted,
      );
      return;
    }

    // Both dirty locally and changed remotely: check if content matches
    final localHash = computePoemContentHash(
      title: local.title,
      poem: local.poem,
      poemRichJson: jsonEncode(local.poemRich.toJson()),
      deletedAt: local.deletedAt,
      isHardDeleted: local.isHardDeleted,
    );
    final remoteHash = computePoemContentHash(
      title: title,
      poem: body,
      poemRichJson: poemRichJson,
      deletedAt: deletedAt,
      isHardDeleted: isHardDeleted,
    );
    if (localHash == remoteHash) {
      await _db.markPoemSynced(
        syncId,
        serverVersion,
        expectedUpdatedAt: local.updatedAt,
        expectedIsHardDeleted: local.isHardDeleted,
      );
      return;
    }

    await _db.upsertConflict(
      entityType: SyncEntityTypes.poem,
      syncId: syncId,
      localPayloadJson: jsonEncode(syncPoemToPayload(local).toJson()),
      serverPayloadJson: jsonEncode(remote.toJson()),
      serverVersion: serverVersion,
    );
  }

  Future<void> applyPulledTemplate(SyncTemplateRecord remote) async {
    final syncId = remote.syncId;
    final name = remote.name;
    final remoteDataJson = remote.dataJson;
    final isDefault = remote.isDefault;
    final deletedAt = syncToDateTime(remote.deletedAt);
    final updatedAt = syncToDateTime(remote.updatedAt) ?? DateTime.now().toUtc();
    final serverVersion = remote.version;

    final local = await _db.getTemplateBySyncId(syncId);
    if (local != null && local.isDirty && local.serverVersion >= serverVersion) {
      return;
    }

    if (deletedAt != null) {
      if (local != null && local.isDirty) {
        // Dual delete converges cleanly without conflict
        if (local.deletedAt != null) {
          await _db.markTemplateSynced(
            syncId,
            serverVersion,
            expectedUpdatedAt: local.updatedAt,
            expectedDeletedAt: local.deletedAt,
          );
          return;
        }
        final localExtracted = await _assets.extractTemplateAssets(local.data, uploadToServer: false);
        await _db.upsertConflict(
          entityType: SyncEntityTypes.template,
          syncId: syncId,
          localPayloadJson: jsonEncode(
            syncTemplateToConflictPayload(local, syncId: syncId, extractedDataJson: localExtracted),
          ),
          serverPayloadJson: jsonEncode(remote.toJson()),
          serverVersion: serverVersion,
        );
      } else {
        await _db.applyRemoteTemplate(
          syncId: syncId,
          name: name,
          data: remoteDataJson,
          isDefault: isDefault,
          deletedAt: deletedAt,
          updatedAt: updatedAt,
          serverVersion: serverVersion,
        );
      }
      return;
    }

    if (local == null || !local.isDirty) {
      final hydrated = await _assets.hydrateTemplateAssets(remoteDataJson);
      await _db.applyRemoteTemplate(
        syncId: syncId,
        name: name,
        data: hydrated,
        isDefault: isDefault,
        deletedAt: null,
        updatedAt: updatedAt,
        serverVersion: serverVersion,
      );
      return;
    }

    final localExtracted = await _assets.extractTemplateAssets(local.data, uploadToServer: false);
    final localHash = computeTemplateContentHash(
      name: local.name,
      dataJson: localExtracted,
      isDefault: local.isDefault,
      deletedAt: local.deletedAt,
    );
    final remoteHash = computeTemplateContentHash(
      name: name,
      dataJson: remoteDataJson,
      isDefault: isDefault,
      deletedAt: deletedAt,
    );
    if (localHash == remoteHash) {
      await _db.markTemplateSynced(
        syncId,
        serverVersion,
        expectedUpdatedAt: local.updatedAt,
        expectedDeletedAt: local.deletedAt,
      );
      return;
    }

    await _db.upsertConflict(
      entityType: SyncEntityTypes.template,
      syncId: syncId,
      localPayloadJson: jsonEncode(
        syncTemplateToConflictPayload(local, syncId: syncId, extractedDataJson: localExtracted),
      ),
      serverPayloadJson: jsonEncode(remote.toJson()),
      serverVersion: serverVersion,
    );
  }

  Future<void> applyPulledPrefs(SyncPrefsRecord remote) async {
    final prefs = await _sharedPrefsProvider();
    final localSeq = await _settings.getPrefsLocalSeq();
    final syncedSeq = await _settings.getPrefsSyncedSeq();
    final isDirty = localSeq > syncedSeq;
    final serverVersion = remote.version;
    final remoteMap = remote.toJson();

    if (isDirty) {
      final localVersion = await _settings.getPrefsServerVersion();
      if (localVersion >= serverVersion) {
        return;
      }
      final localProfilePath = prefs.getString(SyncPrefKeys.profile);
      final localProfileAssetId = await _assets.computeProfileAssetId(localProfilePath);
      final effectiveLocalAssetId = localProfileAssetId ?? await _settings.getLastProfileAssetId();
      final localComparable = {
        SyncPrefKeys.name: prefs.getString(SyncPrefKeys.name),
        'profileAssetId': effectiveLocalAssetId,
        SyncPrefKeys.theme: prefs.getString(SyncPrefKeys.theme) ?? SyncPrefKeys.systemDefaultTheme,
        SyncPrefKeys.accentColor: prefs.getInt(SyncPrefKeys.accentColor),
      };
      if (isSamePrefsContent(localComparable, remoteMap)) {
        await _settings.markPrefsSynced(serverVersion, expectedLocalSeq: localSeq);
        return;
      }
      final localPayload = {
        SyncPrefKeys.name: prefs.getString(SyncPrefKeys.name),
        SyncPrefKeys.profile: localProfilePath,
        SyncPrefKeys.theme: prefs.getString(SyncPrefKeys.theme) ?? SyncPrefKeys.systemDefaultTheme,
        SyncPrefKeys.accentColor: prefs.getInt(SyncPrefKeys.accentColor),
      };
      await _db.upsertConflict(
        entityType: SyncEntityTypes.prefs,
        syncId: SyncEntityTypes.prefs,
        localPayloadJson: jsonEncode(localPayload),
        serverPayloadJson: jsonEncode(remoteMap),
        serverVersion: serverVersion,
      );
      return;
    }

    await writeRemotePrefsToSharedPrefs(prefs, remoteMap, serverVersion, expectedLocalSeq: localSeq);
  }

  Future<void> writeRemotePrefsToSharedPrefs(
    SharedPreferences prefs,
    Map<String, dynamic> remote,
    int serverVersion, {
    int? expectedLocalSeq,
  }) async {
    final prevTheme = prefs.getString(SyncPrefKeys.theme);
    final prevAccent = prefs.getInt(SyncPrefKeys.accentColor);

    final name = remote[SyncPrefKeys.name] as String?;
    final profileAssetId = remote['profileAssetId'] as String?;
    final theme = (remote[SyncPrefKeys.theme] as String?) ?? SyncPrefKeys.systemDefaultTheme;
    final accentColor = (remote[SyncPrefKeys.accentColor] as num?)?.toInt();

    if (name != null) {
      await prefs.setString(SyncPrefKeys.name, name);
    } else {
      await prefs.remove(SyncPrefKeys.name);
    }

    await prefs.setString(SyncPrefKeys.theme, theme);
    if (accentColor != null) {
      await prefs.setInt(SyncPrefKeys.accentColor, accentColor);
    } else {
      await prefs.remove(SyncPrefKeys.accentColor);
    }

    if (profileAssetId != null) {
      await _settings.setLastProfileAssetId(profileAssetId);
      try {
        final localAvatarPath = await _assets.downloadProfileAvatar(profileAssetId);
        if (localAvatarPath != null) {
          await prefs.setString(SyncPrefKeys.profile, localAvatarPath);
        }
      } catch (e, st) {
        // Isolate avatar download errors so the rest of the pull succeeds.
        log('Failed to download profile avatar $profileAssetId: $e', name: 'SyncEngine', error: e, stackTrace: st);
      }
    } else {
      await _settings.setLastProfileAssetId(null);
      await prefs.remove(SyncPrefKeys.profile);
    }

    final seq = expectedLocalSeq ?? await _settings.getPrefsLocalSeq();
    await _settings.markPrefsSynced(serverVersion, expectedLocalSeq: seq);

    final themeChanged = prevTheme != theme || prevAccent != accentColor;
    _onPrefsApplied?.call();
    if (themeChanged) {
      _onThemePrefsApplied?.call();
    }
  }

  Future<void> resolveConflict(SyncConflictModel conflict, ConflictResolution resolution) async {
    final decoded = jsonDecode(conflict.serverPayloadJson);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Invalid conflict server payload for ${conflict.entityType}:${conflict.syncId}');
    }
    final serverVersion = conflict.serverVersion;

    switch (conflict.entityType) {
      case SyncEntityTypes.poem:
        await _resolvePoemConflict(conflict, decoded, serverVersion, resolution);
      case SyncEntityTypes.template:
        await _resolveTemplateConflict(conflict, decoded, serverVersion, resolution);
      case SyncEntityTypes.prefs:
        await _resolvePrefsConflict(decoded, serverVersion, resolution);
      default:
        throw ArgumentError.value(conflict.entityType, 'conflict.entityType', 'Unknown entity type');
    }

    await _db.deleteConflict(conflict.id);
  }

  Future<void> _resolvePoemConflict(
    SyncConflictModel conflict,
    Map<String, dynamic> server,
    int serverVersion,
    ConflictResolution resolution,
  ) async {
    final local = await _db.getPoemBySyncId(conflict.syncId);

    if (isPurgedConflictPayload(server)) {
      if (resolution == ConflictResolution.keepLocal) {
        if (local != null) {
          await (_db.update(_db.poem)..where((t) => t.syncId.equals(conflict.syncId))).write(
            const PoemCompanion(serverVersion: Value(0), isDirty: Value(true)),
          );
        }
        return;
      }
      if (resolution == ConflictResolution.keepCloud) {
        if (local != null) {
          await (_db.delete(_db.poem)..where((t) => t.syncId.equals(conflict.syncId))).go();
        }
        return;
      }
      throw ArgumentError.value(resolution, 'resolution', 'Purged conflicts only support keepLocal or keepCloud');
    }

    if (resolution == ConflictResolution.keepLocal) {
      if (local != null) {
        await (_db.update(_db.poem)..where((t) => t.syncId.equals(conflict.syncId))).write(
          PoemCompanion(serverVersion: Value(serverVersion), isDirty: const Value(true)),
        );
      }
      return;
    }

    if (resolution == ConflictResolution.keepBoth && local != null) {
      await _db.insertLocalCopyPoem(local);
    }

    await _db.applyRemotePoem(
      syncId: conflict.syncId,
      title: (server['title'] as String?) ?? '',
      body: (server['poem'] as String?) ?? '',
      poemRich: syncDecodeDelta((server['poemRichJson'] as String?) ?? '[]'),
      createdAt: syncToDateTime(server['createdAt']),
      lastEdit: syncToDateTime(server['lastEdit']),
      deletedAt: syncToDateTime(server['deletedAt']),
      isHardDeleted: syncToBool(server['isHardDeleted']),
      updatedAt: syncToDateTime(server['updatedAt']) ?? DateTime.now().toUtc(),
      serverVersion: serverVersion,
    );
  }

  Future<void> _resolveTemplateConflict(
    SyncConflictModel conflict,
    Map<String, dynamic> server,
    int serverVersion,
    ConflictResolution resolution,
  ) async {
    final local = await _db.getTemplateBySyncId(conflict.syncId);

    if (isPurgedConflictPayload(server)) {
      if (resolution == ConflictResolution.keepLocal) {
        if (local != null) {
          await (_db.update(_db.templates)..where((t) => t.syncId.equals(conflict.syncId))).write(
            const TemplatesCompanion(serverVersion: Value(0), isDirty: Value(true)),
          );
        }
        return;
      }
      if (resolution == ConflictResolution.keepCloud) {
        if (local != null) {
          await (_db.delete(_db.templates)..where((t) => t.syncId.equals(conflict.syncId))).go();
        }
        return;
      }
      throw ArgumentError.value(resolution, 'resolution', 'Purged conflicts only support keepLocal or keepCloud');
    }

    if (resolution == ConflictResolution.keepLocal) {
      if (local != null) {
        await (_db.update(_db.templates)..where((t) => t.syncId.equals(conflict.syncId))).write(
          TemplatesCompanion(serverVersion: Value(serverVersion), isDirty: const Value(true)),
        );
      }
      return;
    }

    if (resolution == ConflictResolution.keepBoth && local != null) {
      await _db.insertLocalCopyTemplate(name: local.name, data: local.data);
    }

    final deletedAt = syncToDateTime(server['deletedAt']);
    final remoteDataJson = (server['dataJson'] as String?) ?? '{}';
    final hydrated = deletedAt == null ? await _assets.hydrateTemplateAssets(remoteDataJson) : remoteDataJson;

    await _db.applyRemoteTemplate(
      syncId: conflict.syncId,
      name: (server['name'] as String?) ?? '',
      data: hydrated,
      isDefault: syncToBool(server['isDefault']),
      deletedAt: deletedAt,
      updatedAt: syncToDateTime(server['updatedAt']) ?? DateTime.now().toUtc(),
      serverVersion: serverVersion,
    );
  }

  Future<void> _resolvePrefsConflict(
    Map<String, dynamic> server,
    int serverVersion,
    ConflictResolution resolution,
  ) async {
    if (resolution == ConflictResolution.keepBoth) {
      throw ArgumentError.value(resolution, 'resolution', 'Preferences conflicts do not support keepBoth');
    }
    if (resolution == ConflictResolution.keepLocal) {
      await _settings.setPrefsServerVersion(serverVersion);
      if (!await _settings.isPrefsDirty()) {
        await _settings.markPrefsDirty();
      }
      return;
    }
    final prefs = await _sharedPrefsProvider();
    await writeRemotePrefsToSharedPrefs(prefs, server, serverVersion);
  }
}
