import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/sync_model/sync_models.dart';
import '../../services/device_service.dart';
import '../../services/sync_service.dart';
import '../../services/sync_engine.dart';
import '../../utils/app_logger.dart';
import '../../utils/workmanager_helper.dart';
import '../safe_emit_extension.dart';
import 'backup_settings_state.dart';

class BackupSettingsCubit extends Cubit<BackupSettingsState> {
  BackupSettingsCubit({
    required this._api,
    required this._syncEngine,
    this._deviceService,
    this._onEnableWorkmanager,
    this._onDisableWorkmanager,
  }) : super(const BackupSettingsIdle());

  final SyncService _api;
  final SyncEngine _syncEngine;
  final DeviceService? _deviceService;
  final Future<void> Function()? _onEnableWorkmanager;
  final Future<void> Function()? _onDisableWorkmanager;

  void syncFromServer(SyncBackupSettings settings) {
    safeEmit(BackupSettingsIdle(settings: settings));
  }

  Future<void> refresh() async {
    final deviceService = _deviceService;
    if (deviceService == null) return;
    try {
      final devicesResult = await deviceService.listDevices();
      if (isClosed) return;
      final settings = devicesResult.backupSettings;
      await _syncEngine.cacheBackupSettings(settings);
      if (isClosed) return;
      if (settings.cloudSyncEnabled) {
        await (_onEnableWorkmanager?.call() ?? registerSyncWorkmanager());
      }
      if (isClosed) return;
      safeEmit(BackupSettingsIdle(settings: settings));
    } catch (e, st) {
      AppLogger.instance.error('Failed to refresh backup settings', error: e, stackTrace: st);
      if (isClosed) return;
      safeEmit(BackupSettingsError(message: e.toString(), settings: state.settings));
    }
  }

  void reset() {
    safeEmit(const BackupSettingsIdle());
  }

  Future<void> update({bool? cloudSyncEnabled, bool? driveBackupEnabled, String? backupDeviceId}) async {
    safeEmit(BackupSettingsSaving(settings: state.settings));
    try {
      final updated = await _api.updateBackupSettings(
        cloudSyncEnabled: cloudSyncEnabled,
        driveBackupEnabled: driveBackupEnabled,
        backupDeviceId: backupDeviceId,
        updateBackupDeviceId: backupDeviceId != null,
      );
      if (isClosed) return;
      await _syncEngine.cacheBackupSettings(updated);
      if (isClosed) return;
      if (cloudSyncEnabled == true || (cloudSyncEnabled == null && updated.cloudSyncEnabled)) {
        await (_onEnableWorkmanager?.call() ?? registerSyncWorkmanager());
      } else if (cloudSyncEnabled == false) {
        await (_onDisableWorkmanager?.call() ?? unregisterSyncWorkmanager());
      }
      if (isClosed) return;
      safeEmit(BackupSettingsIdle(settings: updated));
    } catch (e, st) {
      AppLogger.instance.error('Failed to update backup settings', error: e, stackTrace: st);
      if (isClosed) return;
      safeEmit(BackupSettingsError(message: e.toString(), settings: state.settings));
    }
  }
}
