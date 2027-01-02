import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../database/database.dart';
import '../init_get_it.dart';
import '../models/sync_model/sync_models.dart';
import '../utils/app_logger.dart';
import 'api_client.dart';
import 'asset_sync_service.dart';
import 'sync/sync_entity_handlers.dart';
import 'sync/sync_pull_runner.dart';
import 'sync/sync_push_runner.dart';
import 'sync/sync_settings_store.dart';
import 'sync/sync_types.dart';
import 'sync_service.dart';

export 'sync/sync_types.dart' show ConflictResolution, SyncStatusKind, SyncStatusSnapshot;

typedef SyncPrefsAppliedEvent = ({bool themeChanged});
typedef UnsyncedAccountSwitchSummary = ({List<String> poemTitles, List<String> templateTitles});

class SyncEngine {
  SyncEngine({required this._syncService, required this._apiClient, AssetSyncService? assetService})
    : _assets = assetService ?? AssetSyncService(syncService: _syncService),
      _settings = SyncSettingsStore() {
    _handlers = SyncEntityHandlers(
      assetService: _assets,
      settingsStore: _settings,
      onPrefsApplied: ({required bool themeChanged}) => _emitPrefsApplied(themeChanged: themeChanged),
    );
    _pullRunner = SyncPullRunner(syncService: _syncService, settingsStore: _settings, entityHandlers: _handlers);
    _pushRunner = SyncPushRunner(syncService: _syncService, assetService: _assets, settingsStore: _settings);
  }

  static const String cursorKey = SyncSettingsStore.cursorKey;
  static const String lastSyncedAtKey = SyncSettingsStore.lastSyncedAtKey;
  static const String prefsServerVersionKey = SyncSettingsStore.prefsServerVersionKey;
  static const String backupDeviceIdKey = SyncSettingsStore.backupDeviceIdKey;
  static const String driveBackupEnabledKey = SyncSettingsStore.driveBackupEnabledKey;
  static const String syncEnabledKey = SyncSettingsStore.syncEnabledKey;

  static const List<String> _signOutSharedPrefKeys = [
    SyncPrefKeys.name,
    SyncPrefKeys.profile,
    SyncPrefKeys.theme,
    SyncPrefKeys.accentColor,
    'backupEmail',
    'isAutoBackupEnabled',
    'hasSeenSyncSetupPrompt',
  ];

  final Database _db = locator<Database>();
  final SyncService _syncService;
  final ApiClient _apiClient;
  final AssetSyncService _assets;
  final SyncSettingsStore _settings;
  late final SyncEntityHandlers _handlers;
  late final SyncPullRunner _pullRunner;
  late final SyncPushRunner _pushRunner;

  final StreamController<SyncStatusSnapshot> _statusController = StreamController<SyncStatusSnapshot>.broadcast();
  final StreamController<SyncPrefsAppliedEvent> _prefsAppliedController =
      StreamController<SyncPrefsAppliedEvent>.broadcast();
  final StreamController<bool> _syncEnabledController = StreamController<bool>.broadcast();

  Stream<SyncStatusSnapshot> get statusStream => _statusController.stream;
  Stream<SyncPrefsAppliedEvent> get prefsAppliedStream => _prefsAppliedController.stream;
  Stream<bool> get syncEnabledStream => _syncEnabledController.stream;

  bool _isSyncing = false;
  bool _hasQueuedRun = false;
  bool _disposed = false;
  Future<void>? _activeRun;
  Completer<void>? _queuedRunCompleter;

  Future<void> dispose() async {
    _disposed = true;
    final queued = _queuedRunCompleter;
    _queuedRunCompleter = null;
    if (queued != null && !queued.isCompleted) {
      queued.complete();
    }
    await _statusController.close();
    await _prefsAppliedController.close();
    await _syncEnabledController.close();
  }

  Future<void> markPrefsDirty() => _settings.markPrefsDirty();

  Future<DateTime?> getLastSyncedAt() => _settings.getLastSyncedAt();

  Future<SyncBackupSettings?> getCachedBackupSettings() => _settings.getCachedBackupSettings();

  Future<void> cacheBackupSettings(SyncBackupSettings settings) => _settings.cacheBackupSettings(settings);

  Future<bool> isSyncEnabled() => _settings.isSyncEnabled();

  Future<void> setSyncEnabled(bool enabled) async {
    await _settings.setSyncEnabled(enabled);
    if (!_disposed && !_syncEnabledController.isClosed) {
      _syncEnabledController.add(enabled);
    }
    if (!enabled) {
      _emit(SyncStatusSnapshot(status: SyncStatusKind.disabled, lastSyncedAt: await getLastSyncedAt()));
    }
  }

  Future<UnsyncedAccountSwitchSummary> getUnsyncedSummaryForAccountSwitch() async {
    final poems = await _db.getUnsyncedPoemsForSwitch();
    final templates = await _db.getUnsyncedTemplatesForSwitch();
    return (
      poemTitles: poems.map((p) => p.title.trim().isEmpty ? 'Untitled poem' : p.title.trim()).toList(),
      templateTitles: templates.map((t) => t.name.trim().isEmpty ? 'Untitled template' : t.name.trim()).toList(),
    );
  }

  Future<void> clearLocalDataForAccountSwitch() async {
    await _db.clearAllLocalDataForAccountSwitch();
    _assets.clearUploadedCache();
    final prefs = await SharedPreferences.getInstance();
    for (final key in _signOutSharedPrefKeys) {
      await prefs.remove(key);
    }
    _emitPrefsApplied(themeChanged: true);
    _emit(const SyncStatusSnapshot(status: SyncStatusKind.disabled));
  }

  /// Clears sync metadata and uploaded-asset cache after server account deletion
  /// while keeping all local poems, templates, assets, and preferences intact.
  Future<void> resetSyncStateKeepLocalData() async {
    await _db.resetSyncMetadataKeepLocalData();
    _assets.clearUploadedCache();
    _emit(const SyncStatusSnapshot(status: SyncStatusKind.disabled));
  }

  Future<void> disableForSignOut() async {
    _emit(SyncStatusSnapshot(status: SyncStatusKind.disabled, lastSyncedAt: await getLastSyncedAt()));
  }

  Future<void> syncNow() {
    if (_disposed) return Future<void>.value();

    if (_isSyncing) {
      _hasQueuedRun = true;
      _queuedRunCompleter ??= Completer<void>();
      return _queuedRunCompleter!.future;
    }

    final future = _runSyncCycle();
    _activeRun = future;
    return future;
  }

  Future<void> _runSyncCycle() async {
    if (_disposed) return;

    if (!await _apiClient.hasSession() || !await isSyncEnabled()) {
      _emit(const SyncStatusSnapshot(status: SyncStatusKind.disabled));
      return;
    }

    _isSyncing = true;
    final lastSynced = await getLastSyncedAt();
    _emit(SyncStatusSnapshot(status: SyncStatusKind.syncing, lastSyncedAt: lastSynced));

    try {
      await _pullRunner.pullAllPages();
      if (_disposed) return;
      await _pushRunner.pushDirtyRecords();
      if (_disposed) return;

      final now = DateTime.now().toUtc();
      await _settings.setLastSyncedAt(now);

      final conflicts = await _db.getConflicts();
      _emit(
        SyncStatusSnapshot(
          status: conflicts.isNotEmpty ? SyncStatusKind.hasConflicts : SyncStatusKind.idle,
          lastSyncedAt: now,
          conflictCount: conflicts.length,
        ),
      );
    } catch (e, st) {
      AppLogger.instance.error('Sync cycle failed', error: e, stackTrace: st);
      if (!_disposed) {
        final conflicts = await _db.getConflicts();
        _emit(
          SyncStatusSnapshot(
            status: SyncStatusKind.error,
            lastSyncedAt: lastSynced,
            conflictCount: conflicts.length,
            errorMessage: e.toString(),
          ),
        );
      }
      rethrow;
    } finally {
      _isSyncing = false;
      _activeRun = null;
      if (_hasQueuedRun && !_disposed) {
        _hasQueuedRun = false;
        final completer = _queuedRunCompleter;
        _queuedRunCompleter = null;
        final queuedFuture = _runSyncCycle();
        _activeRun = queuedFuture;
        if (completer != null) {
          unawaited(
            queuedFuture.then(
              (_) {
                if (!completer.isCompleted) completer.complete();
              },
              onError: (Object error, StackTrace stackTrace) {
                if (!completer.isCompleted) completer.completeError(error, stackTrace);
              },
            ),
          );
        } else {
          unawaited(queuedFuture.catchError((_) {}));
        }
      } else if (_queuedRunCompleter != null && !_queuedRunCompleter!.isCompleted) {
        final completer = _queuedRunCompleter!;
        _queuedRunCompleter = null;
        completer.complete();
      }
    }
  }

  Future<void> waitForIdle() async {
    while (_activeRun != null) {
      try {
        await _activeRun;
      } catch (_) {}
    }
  }

  Future<void> resolveConflict(SyncConflictModel conflict, ConflictResolution resolution) async {
    await _handlers.resolveConflict(conflict, resolution);
    if (!_disposed && await _apiClient.hasSession() && await isSyncEnabled()) {
      await syncNow();
    }
  }

  void _emit(SyncStatusSnapshot snapshot) {
    if (!_disposed && !_statusController.isClosed) {
      _statusController.add(snapshot);
    }
  }

  void _emitPrefsApplied({required bool themeChanged}) {
    if (!_disposed && !_prefsAppliedController.isClosed) {
      _prefsAppliedController.add((themeChanged: themeChanged));
    }
  }
}
