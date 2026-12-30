import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../models/sync_model/sync_models.dart';

class SyncSettingsStore {
  SyncSettingsStore({this._onRegisterWorkmanager, this._onUnregisterWorkmanager});

  static const String cursorKey = 'lastSyncCursor';
  static const String lastSyncedAtKey = 'lastSyncedAt';
  static const String prefsServerVersionKey = SyncPrefKeys.prefsServerVersionKey;
  static const String lastProfileAssetIdKey = 'lastProfileAssetId';
  static const String backupDeviceIdKey = 'backupDeviceId';
  static const String driveBackupEnabledKey = 'driveBackupEnabled';
  static const String syncEnabledKey = 'syncEnabled';

  final Database _db = locator<Database>();
  final Future<void> Function()? _onRegisterWorkmanager;
  final Future<void> Function()? _onUnregisterWorkmanager;

  Future<int> getCursor() async {
    final raw = await _db.getSyncStateValue(cursorKey);
    return int.tryParse(raw ?? '0') ?? 0;
  }

  Future<void> setCursor(int cursor) => _db.setSyncStateValue(cursorKey, cursor.toString());

  Future<DateTime?> getLastSyncedAt() async {
    final raw = await _db.getSyncStateValue(lastSyncedAtKey);
    return raw != null ? DateTime.tryParse(raw)?.toUtc() : null;
  }

  Future<void> setLastSyncedAt(DateTime timestamp) =>
      _db.setSyncStateValue(lastSyncedAtKey, timestamp.toUtc().toIso8601String());

  Future<void> markPrefsDirty() => _db.markPrefsDirty();

  Future<int> getPrefsLocalSeq() => _db.getPrefsLocalSeq();

  Future<int> getPrefsSyncedSeq() => _db.getPrefsSyncedSeq();

  Future<bool> isPrefsDirty() async {
    final localSeq = await getPrefsLocalSeq();
    final syncedSeq = await getPrefsSyncedSeq();
    return localSeq > syncedSeq;
  }

  Future<int> getPrefsServerVersion() async {
    final raw = await _db.getSyncStateValue(prefsServerVersionKey);
    return int.tryParse(raw ?? '0') ?? 0;
  }

  Future<void> setPrefsServerVersion(int version) => _db.setSyncStateValue(prefsServerVersionKey, version.toString());

  Future<void> markPrefsSynced(int serverVersion, {required int expectedLocalSeq}) =>
      _db.markPrefsSynced(serverVersion, expectedLocalSeq: expectedLocalSeq);

  Future<String?> getLastProfileAssetId() => _db.getSyncStateValue(lastProfileAssetIdKey);

  Future<void> setLastProfileAssetId(String? assetId) async {
    if (assetId != null && assetId.isNotEmpty) {
      await _db.setSyncStateValue(lastProfileAssetIdKey, assetId);
    } else {
      await _db.deleteSyncStateValue(lastProfileAssetIdKey);
    }
  }

  Future<SyncBackupSettings?> getCachedBackupSettings() async {
    final cloudSyncRaw = await _db.getSyncStateValue(syncEnabledKey);
    final enabledRaw = await _db.getSyncStateValue(driveBackupEnabledKey);
    final deviceId = await _db.getSyncStateValue(backupDeviceIdKey);
    if (cloudSyncRaw == null && enabledRaw == null && deviceId == null) return null;
    return SyncBackupSettings(
      cloudSyncEnabled: cloudSyncRaw == '1',
      driveBackupEnabled: enabledRaw == '1',
      backupDeviceId: (deviceId == null || deviceId.isEmpty) ? null : deviceId,
    );
  }

  Future<void> cacheBackupSettings(SyncBackupSettings settings) async {
    await _db.setSyncStateValue(syncEnabledKey, settings.cloudSyncEnabled ? '1' : '0');
    await _db.setSyncStateValue(driveBackupEnabledKey, settings.driveBackupEnabled ? '1' : '0');
    if (settings.backupDeviceId != null) {
      await _db.setSyncStateValue(backupDeviceIdKey, settings.backupDeviceId!);
    } else {
      await _db.deleteSyncStateValue(backupDeviceIdKey);
    }
  }

  Future<bool> isSyncEnabled() async => (await _db.getSyncStateValue(syncEnabledKey)) == '1';

  Future<void> setSyncEnabled(bool enabled) async {
    await _db.setSyncStateValue(syncEnabledKey, enabled ? '1' : '0');
    if (enabled) {
      await _onRegisterWorkmanager?.call();
    } else {
      await _onUnregisterWorkmanager?.call();
    }
  }
}
