import 'package:equatable/equatable.dart';

import '../../models/sync_model/sync_models.dart';

sealed class BackupSettingsState extends Equatable {
  const BackupSettingsState({
    this.settings = const SyncBackupSettings(cloudSyncEnabled: false, driveBackupEnabled: false),
  });

  final SyncBackupSettings settings;

  @override
  List<Object?> get props => [settings];
}

class BackupSettingsIdle extends BackupSettingsState {
  const BackupSettingsIdle({super.settings});
}

class BackupSettingsSaving extends BackupSettingsState {
  const BackupSettingsSaving({super.settings});
}

class BackupSettingsError extends BackupSettingsState {
  const BackupSettingsError({required this.message, super.settings});

  final String message;

  @override
  List<Object?> get props => [message, settings];
}
