import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../database/database.dart';
import '../init_get_it.dart';
import '../models/sync_model/sync_models.dart';
import 'asset_sync_service.dart';
import 'sync/sync_entity_handlers.dart';
import 'sync/sync_pull_runner.dart';
import 'sync/sync_push_runner.dart';
import 'sync/sync_settings_store.dart';
import 'sync/sync_types.dart';
import 'sync_service.dart';

export 'sync/sync_types.dart' show ConflictResolution, SyncStatusKind, SyncStatusSnapshot;

class SyncEngine {
  SyncEngine({
    required SyncService apiClient,
    Future<bool> Function()? hasSession,
    AssetSyncService? assetService,
    Future<SharedPreferences> Function()? sharedPrefsProvider,
    void Function()? onPrefsApplied,
    void Function()? onThemePrefsApplied,
    Future<void> Function()? onRegisterWorkmanager,
    Future<void> Function()? onUnregisterWorkmanager,
  }) : _hasSession = hasSession ?? (() async => true),
       _assets = assetService ?? AssetSyncService(apiClient: apiClient),
       _sharedPrefsProvider = sharedPrefsProvider ?? SharedPreferences.getInstance,
       _onPrefsApplied = onPrefsApplied,
       _onThemePrefsApplied = onThemePrefsApplied,
       _settings = SyncSettingsStore(
         onRegisterWorkmanager: onRegisterWorkmanager,
         onUnregisterWorkmanager: onUnregisterWorkmanager,
       ) {
    _handlers = SyncEntityHandlers(
      assetService: _assets,
      settingsStore: _settings,
      sharedPrefsProvider: _sharedPrefsProvider,
      onPrefsApplied: onPrefsApplied,
      onThemePrefsApplied: onThemePrefsApplied,
    );
    _pullRunner = SyncPullRunner(
      apiClient: apiClient,
      settingsStore: _settings,
      entityHandlers: _handlers,
    );
    _pushRunner = SyncPushRunner(
      apiClient: apiClient,
      assetService: _assets,
      settingsStore: _settings,
      sharedPrefsProvider: _sharedPrefsProvider,
    );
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
  final Future<bool> Function() _hasSession;
  final AssetSyncService _assets;
  final Future<SharedPreferences> Function() _sharedPrefsProvider;
  final void Function()? _onPrefsApplied;
  final void Function()? _onThemePrefsApplied;
  final SyncSettingsStore _settings;
  late final SyncEntityHandlers _handlers;
  late final SyncPullRunner _pullRunner;
  late final SyncPushRunner _pushRunner;

  final StreamController<SyncStatusSnapshot> _statusController = StreamController<SyncStatusSnapshot>.broadcast();

  Stream<SyncStatusSnapshot> get statusStream => _statusController.stream;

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
  }

  Future<void> markPrefsDirty() => _settings.markPrefsDirty();

  Future<DateTime?> getLastSyncedAt() => _settings.getLastSyncedAt();

  Future<SyncBackupSettings?> getCachedBackupSettings() => _settings.getCachedBackupSettings();

  Future<void> cacheBackupSettings(SyncBackupSettings settings) => _settings.cacheBackupSettings(settings);

  Future<bool> isSyncEnabled() => _settings.isSyncEnabled();

  Future<void> setSyncEnabled(bool enabled) async {
    await _settings.setSyncEnabled(enabled);
    if (!enabled) {
      _emit(SyncStatusSnapshot(status: SyncStatusKind.disabled, lastSyncedAt: await getLastSyncedAt()));
    }
  }

  Future<void> clearLocalDataForSignOut() async {
    await _db.clearAllLocalDataForSignOut();
    _assets.clearUploadedCache();
    final prefs = await _sharedPrefsProvider();
    for (final key in _signOutSharedPrefKeys) {
      await prefs.remove(key);
    }
    _onPrefsApplied?.call();
    _onThemePrefsApplied?.call();
    _emit(const SyncStatusSnapshot(status: SyncStatusKind.disabled));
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

    if (!await _hasSession() || !await isSyncEnabled()) {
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
    } catch (e) {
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
    if (!_disposed && await _hasSession() && await isSyncEnabled()) {
      await syncNow();
    }
  }

  void _emit(SyncStatusSnapshot snapshot) {
    if (!_disposed && !_statusController.isClosed) {
      _statusController.add(snapshot);
    }
  }
}
