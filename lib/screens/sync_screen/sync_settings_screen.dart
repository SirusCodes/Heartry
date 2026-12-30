import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../cubits/auth/auth_cubit.dart';
import '../../cubits/auth/auth_state.dart';
import '../../cubits/backup_settings/backup_settings_cubit.dart';
import '../../cubits/backup_settings/backup_settings_state.dart';
import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../database/config.dart';
import '../../models/config_model/config_model.dart';
import '../../models/sync_model/sync_models.dart';
import '../../providers/backup_restore_manager_provider.dart';
import '../../utils/url_launcher_helper.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../about_screen/widgets/base_info_widget.dart';
import '../sync_setup_screen/sync_setup_screen.dart';
import 'sync_conflicts_screen.dart';
import 'sync_screen_helpers.dart';

enum _SignOutBackupAction { none, cloudSync, driveBackup }

class SyncSettingsScreen extends ConsumerStatefulWidget {
  const SyncSettingsScreen({super.key});

  static const String routePath = '/sync';

  @override
  ConsumerState<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends ConsumerState<SyncSettingsScreen> {
  static final DateFormat _dateFmt = DateFormat.yMMMEd().add_jm();

  bool _promptDriveSyncAfterSignIn = false;
  bool _hasSyncedAfterAuth = false;
  bool _isBackupDialogOpen = false;
  bool _pendingSignOutAfterCloudSync = false;

  @override
  void initState() {
    super.initState();
    _hasSyncedAfterAuth = context.read<AuthCubit>().state is AuthAuthenticated;
  }

  void _setCloudSyncEnabled(bool enableCloudSync) {
    unawaited(context.read<BackupSettingsCubit>().update(cloudSyncEnabled: enableCloudSync));
  }

  Future<void> _setDriveBackupEnabled(bool enableDrive) async {
    final backupSettingsCubit = context.read<BackupSettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);

    if (enableDrive) {
      final permission = await requestDrivePermissionWithSnackBar(messenger: messenger, isMounted: () => mounted);
      if (!mounted || !permission.granted) return;
      if (permission.email != null) {
        ref.read(configProvider.notifier).backupEmail = permission.email;
      }
      unawaited(backupSettingsCubit.update(driveBackupEnabled: true));
      return;
    }

    unawaited(backupSettingsCubit.update(driveBackupEnabled: false));
  }

  void _onBackupSettingsStateChanged(BuildContext context, BackupSettingsState current) {
    if (current is BackupSettingsError) {
      showSyncSnackBar(ScaffoldMessenger.of(context), current.message);
      return;
    }
    if (current is BackupSettingsIdle) {
      unawaited(context.read<SyncEngineCubit>().setSyncEnabled(current.settings.cloudSyncEnabled));
      ref.read(configProvider.notifier).isAutoBackupEnabled = current.settings.driveBackupEnabled;
    }
  }

  void _onSyncEngineStateChanged(BuildContext context, SyncEngineState syncState) {
    if (!_pendingSignOutAfterCloudSync) return;
    if (syncState is SyncEngineError) {
      _pendingSignOutAfterCloudSync = false;
      showSyncSnackBar(
        ScaffoldMessenger.of(context),
        'Cloud sync failed. You are still signed in and local data was kept.',
      );
    } else if (syncState is SyncEngineIdle || syncState is SyncEngineHasConflicts) {
      _pendingSignOutAfterCloudSync = false;
      unawaited(context.read<AuthCubit>().signOut());
    }
  }

  Future<void> _confirmAndSignOut(SyncBackupSettings backup) async {
    final action = await showDialog<_SignOutBackupAction>(
      context: context,
      builder: (dialogContext) =>
          _SignOutDialog(cloudSyncEnabled: backup.cloudSyncEnabled, driveBackupEnabled: backup.driveBackupEnabled),
    );
    if (!mounted || action == null) return;

    final authCubit = context.read<AuthCubit>();
    final syncEngineCubit = context.read<SyncEngineCubit>();
    final messenger = ScaffoldMessenger.of(context);

    if (action == _SignOutBackupAction.cloudSync) {
      _pendingSignOutAfterCloudSync = true;
      await syncEngineCubit.syncNow();
      return;
    }

    if (action == _SignOutBackupAction.driveBackup) {
      final backedUp = await _runDriveBackupForSignOut();
      if (!mounted) return;
      if (!backedUp) {
        showSyncSnackBar(messenger, 'Drive backup failed. You are still signed in and local data was kept.');
        return;
      }
    }

    await authCubit.signOut();
  }

  Future<bool> _runDriveBackupForSignOut() async {
    await ref.read(backupManagerProvider.notifier).backup(forceBackup: true);
    final result = ref.read(backupManagerProvider);
    return result == BackupRestoreState.success || result == BackupRestoreState.skipBackup;
  }

  Future<void> _confirmAndRevokeDevice(SyncDevice device, {required bool isCurrentDevice}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(dialogContext).colorScheme.error),
        title: Text(isCurrentDevice ? 'Remove this device?' : 'Remove device?'),
        content: Text(
          isCurrentDevice
              ? 'Removing "${device.name}" will sign you out and clear local synced data on this device. '
                    'Any unsynced changes may be lost.'
              : 'Removing "${device.name}" will disconnect it from your Heartry account and revoke its access.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isCurrentDevice ? 'Remove & Sign Out' : 'Remove Device'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await context.read<AuthCubit>().revokeDevice(device.id);
  }

  void _onBackupManagerUpdate(BackupRestoreState? previous, BackupRestoreState next) {
    if (next == BackupRestoreState.backingUp) {
      if (_isBackupDialogOpen) return;
      _isBackupDialogOpen = true;
      unawaited(
        showDialog<void>(
          context: context,
          useRootNavigator: true,
          barrierDismissible: false,
          builder: (context) => const PopScope(
            canPop: false,
            child: AlertDialog(
              title: Text('Backup in progress...'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 16),
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text("Please don't close the app"),
                ],
              ),
            ),
          ),
        ).whenComplete(() {
          _isBackupDialogOpen = false;
        }),
      );
    } else if (next == BackupRestoreState.success || next == BackupRestoreState.skipBackup) {
      _dismissBackupDialog();
    } else if (next == BackupRestoreState.error) {
      _dismissBackupDialog();
      showSyncSnackBar(ScaffoldMessenger.of(context), 'Backup failed');
    }
  }

  void _dismissBackupDialog() {
    if (!_isBackupDialogOpen || !mounted) return;
    _isBackupDialogOpen = false;
    final rootNav = Navigator.of(context, rootNavigator: true);
    if (rootNav.canPop()) {
      rootNav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final configAsync = ref.watch(configProvider);
    final backupState = ref.watch(backupManagerProvider);

    ref.listen(backupManagerProvider, _onBackupManagerUpdate);

    return MultiBlocListener(
      listeners: [
        BlocListener<BackupSettingsCubit, BackupSettingsState>(listener: _onBackupSettingsStateChanged),
        BlocListener<SyncEngineCubit, SyncEngineState>(listener: _onSyncEngineStateChanged),
      ],
      child: Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: [
              const CScreenTitle(title: 'Backup & Sync'),
              BlocConsumer<AuthCubit, AuthState>(
                listener: (context, authState) {
                  if (authState is AuthError) {
                    _promptDriveSyncAfterSignIn = false;
                    showSyncSnackBar(ScaffoldMessenger.of(context), authState.message);
                  } else if (authState is AuthUnauthenticated) {
                    _promptDriveSyncAfterSignIn = false;
                    _hasSyncedAfterAuth = false;
                  } else if (authState is AuthAuthenticated) {
                    final backupSettingsCubit = context.read<BackupSettingsCubit>();
                    if (_promptDriveSyncAfterSignIn) {
                      _promptDriveSyncAfterSignIn = false;
                      _hasSyncedAfterAuth = true;
                      unawaited(
                        backupSettingsCubit.refresh().then((_) {
                          if (!context.mounted) return;
                          if (backupSettingsCubit.state.settings.cloudSyncEnabled) {
                            unawaited(context.read<SyncEngineCubit>().setSyncEnabled(true));
                          } else {
                            unawaited(context.push('${SyncSetupScreen.routePath}?defaultCloudSyncOn=true'));
                          }
                        }),
                      );
                    } else if (!_hasSyncedAfterAuth) {
                      _hasSyncedAfterAuth = true;
                      if (backupSettingsCubit.state.settings.cloudSyncEnabled) {
                        unawaited(context.read<SyncEngineCubit>().syncNow());
                      }
                    }
                  }
                },
                builder: (context, authState) {
                  if (authState is AuthLoading || authState is AuthInitial) {
                    return const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (authState is! AuthAuthenticated) {
                    return BaseInfoWidget(
                      title: 'SYNC',
                      children: [
                        ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.cloud_sync)),
                          title: const Text('Sign in with Google to enable Heartry Cloud Sync'),
                          subtitle: const Text(
                            'Keep your poems, bin, custom templates, profile, '
                            'and theme synced across devices. One Heartry '
                            'account per device.',
                          ),
                          onTap: () {
                            _promptDriveSyncAfterSignIn = true;
                            context.read<AuthCubit>().signIn();
                          },
                        ),
                        ListTile(
                          title: const Text('Privacy Policy'),
                          trailing: const Icon(Icons.open_in_new, size: 18),
                          onTap: () => context.safeLaunchURL(
                            'https://heartry.darshanrander.com/policy',
                            name: 'Privacy Statement',
                          ),
                        ),
                      ],
                    );
                  }

                  return BlocBuilder<BackupSettingsCubit, BackupSettingsState>(
                    builder: (context, backupStateSnapshot) {
                      final backup = backupStateSnapshot.settings;
                      final isSavingBackupSettings = backupStateSnapshot is BackupSettingsSaving;
                      final leaderDevice = authState.devices.where((d) => d.id == backup.backupDeviceId).firstOrNull;
                      final isCurrentLeader = backup.backupDeviceId == authState.currentDeviceId;

                      return Column(
                        children: [
                          _AccountSection(user: authState.user, onSignOut: () => unawaited(_confirmAndSignOut(backup))),
                          const SizedBox(height: 8),
                          _SyncStatusSection(
                            cloudSyncEnabled: backup.cloudSyncEnabled,
                            isUpdatingCloudSync: isSavingBackupSettings,
                            dateFmt: _dateFmt,
                            onToggleCloudSync: _setCloudSyncEnabled,
                            onSetupCloudSync: () => context.push(SyncSetupScreen.routePath),
                            onSyncNow: () => context.read<SyncEngineCubit>().syncNow(),
                            onOpenConflicts: () => context.push(SyncConflictsScreen.routePath),
                          ),
                          const SizedBox(height: 8),
                          _DriveBackupSection(
                            driveBackupEnabled: backup.driveBackupEnabled,
                            isCurrentLeader: isCurrentLeader,
                            leaderDeviceName: leaderDevice?.name,
                            isUpdatingDriveBackup: isSavingBackupSettings,
                            isBackingUp: backupState == BackupRestoreState.backingUp,
                            configAsync: configAsync,
                            dateFmt: _dateFmt,
                            onToggleDriveBackup: (value) => unawaited(_setDriveBackupEnabled(value)),
                            onBackupNow: () => ref.read(backupManagerProvider.notifier).backup(forceBackup: true),
                          ),
                          const SizedBox(height: 8),
                          _ConnectedDevicesSection(
                            devices: authState.devices,
                            currentDeviceId: authState.currentDeviceId,
                            backupSettings: backup,
                            dateFmt: _dateFmt,
                            onSetBackupDevice: (deviceId) =>
                                context.read<BackupSettingsCubit>().update(backupDeviceId: deviceId),
                            onRevokeDevice: (device) => unawaited(
                              _confirmAndRevokeDevice(device, isCurrentDevice: device.id == authState.currentDeviceId),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isIOS ? const OnlyBackButtonBottomAppBar() : null,
      ),
    );
  }
}

class _AccountSection extends StatelessWidget {
  const _AccountSection({required this.user, required this.onSignOut});

  final SyncUser user;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final hasDisplayName = user.displayName != null && user.displayName!.trim().isNotEmpty;
    return BaseInfoWidget(
      title: 'ACCOUNT',
      children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(hasDisplayName ? user.displayName! : user.primaryEmail),
          subtitle: hasDisplayName ? Text(user.primaryEmail) : null,
          trailing: TextButton(onPressed: onSignOut, child: const Text('Sign Out')),
        ),
      ],
    );
  }
}

class _SyncStatusSection extends StatelessWidget {
  const _SyncStatusSection({
    required this.cloudSyncEnabled,
    required this.isUpdatingCloudSync,
    required this.dateFmt,
    required this.onToggleCloudSync,
    required this.onSetupCloudSync,
    required this.onSyncNow,
    required this.onOpenConflicts,
  });

  final bool cloudSyncEnabled;
  final bool isUpdatingCloudSync;
  final DateFormat dateFmt;
  final ValueChanged<bool> onToggleCloudSync;
  final VoidCallback onSetupCloudSync;
  final VoidCallback onSyncNow;
  final VoidCallback onOpenConflicts;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<SyncEngineCubit, SyncEngineState>(
      builder: (context, syncState) {
        final statusLabel = !cloudSyncEnabled || syncState is SyncEngineDisabled
            ? 'Disabled'
            : switch (syncState) {
                SyncEngineDisabled() => 'Disabled',
                SyncEngineIdle() => syncState.lastSyncedAt == null ? 'Not synced yet' : 'Up to date',
                SyncEngineSyncing() => 'Syncing...',
                SyncEngineHasConflicts() => '${formatConflictCount(syncState.conflictCount)} need attention',
                SyncEngineError(:final message) => message,
              };

        final canSyncNow = cloudSyncEnabled && syncState is! SyncEngineDisabled && syncState is! SyncEngineSyncing;

        return BaseInfoWidget(
          title: 'SYNC STATUS',
          children: [
            SwitchListTile(
              value: cloudSyncEnabled,
              title: const Text('Enable Heartry Cloud Sync'),
              subtitle: Text(
                cloudSyncEnabled
                    ? 'Sync poems, templates, and preferences across devices.'
                    : 'Cloud Sync is turned off on your account.',
              ),
              onChanged: isUpdatingCloudSync ? null : onToggleCloudSync,
            ),
            if (!cloudSyncEnabled)
              ListTile(
                leading: const Icon(Icons.tune_outlined),
                title: const Text('Set up Cloud Sync'),
                subtitle: const Text('Choose your Cloud Sync and Google Drive Backup preferences.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onSetupCloudSync,
              ),
            if (syncState.conflictCount > 0)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: colorScheme.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.warning_amber_rounded, color: colorScheme.onErrorContainer),
                  title: Text(
                    '${formatConflictCount(syncState.conflictCount)} to resolve',
                    style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.onErrorContainer),
                  ),
                  subtitle: Text(
                    'Review both versions and choose which to keep.',
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                  trailing: Icon(Icons.chevron_right, color: colorScheme.onErrorContainer),
                  onTap: onOpenConflicts,
                ),
              ),
            ListTile(
              title: const Text('Status'),
              subtitle: Text(statusLabel),
              trailing: syncState is SyncEngineSyncing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      icon: const Icon(Icons.sync),
                      tooltip: 'Sync Now',
                      onPressed: canSyncNow ? onSyncNow : null,
                    ),
            ),
            ListTile(
              title: const Text('Last Synced'),
              subtitle: Text(
                syncState.lastSyncedAt == null ? 'Not synced yet' : dateFmt.format(syncState.lastSyncedAt!.toLocal()),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DriveBackupSection extends StatelessWidget {
  const _DriveBackupSection({
    required this.driveBackupEnabled,
    required this.isCurrentLeader,
    required this.leaderDeviceName,
    required this.isUpdatingDriveBackup,
    required this.isBackingUp,
    required this.configAsync,
    required this.dateFmt,
    required this.onToggleDriveBackup,
    required this.onBackupNow,
  });

  final bool driveBackupEnabled;
  final bool isCurrentLeader;
  final String? leaderDeviceName;
  final bool isUpdatingDriveBackup;
  final bool isBackingUp;
  final AsyncValue<ConfigModel> configAsync;
  final DateFormat dateFmt;
  final ValueChanged<bool> onToggleDriveBackup;
  final VoidCallback onBackupNow;

  @override
  Widget build(BuildContext context) {
    return BaseInfoWidget(
      title: 'GOOGLE DRIVE BACKUP',
      children: [
        SwitchListTile(
          value: driveBackupEnabled,
          title: const Text('Enable Google Drive Backup'),
          subtitle: Text(
            !driveBackupEnabled
                ? 'Google Drive backups are disabled on all connected devices.'
                : isCurrentLeader
                ? 'This device handles daily Google Drive backups.'
                : leaderDeviceName != null
                ? 'Backups handled by $leaderDeviceName.'
                : 'No backup device selected.',
          ),
          onChanged: isUpdatingDriveBackup ? null : onToggleDriveBackup,
        ),
        if (driveBackupEnabled && isCurrentLeader) ...[
          const Divider(),
          ListTile(
            enabled: !isBackingUp,
            title: const Text('Backup Now'),
            subtitle: Text(isBackingUp ? 'Backup in progress...' : 'Backup your data to Google Drive immediately.'),
            trailing: isBackingUp
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            onTap: isBackingUp ? null : onBackupNow,
          ),
          ListTile(
            title: const Text('Last Backup'),
            subtitle: configAsync.when(
              data: (model) => model.lastBackup == null
                  ? const Text('Have no backup yet.')
                  : Text(dateFmt.format(model.lastBackup!.toLocal())),
              loading: () => const Text('Loading...'),
              error: (_, _) => const Text('Unavailable'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ConnectedDevicesSection extends StatelessWidget {
  const _ConnectedDevicesSection({
    required this.devices,
    required this.currentDeviceId,
    required this.backupSettings,
    required this.dateFmt,
    required this.onSetBackupDevice,
    required this.onRevokeDevice,
  });

  final List<SyncDevice> devices;
  final String currentDeviceId;
  final SyncBackupSettings backupSettings;
  final DateFormat dateFmt;
  final ValueChanged<String> onSetBackupDevice;
  final ValueChanged<SyncDevice> onRevokeDevice;

  @override
  Widget build(BuildContext context) {
    return BaseInfoWidget(
      title: 'CONNECTED DEVICES',
      children: [
        for (final device in devices)
          ListTile(
            leading: Icon(_platformIcon(device.platform)),
            title: Text(device.id == currentDeviceId ? '${device.name} (This device)' : device.name),
            subtitle: Text(_deviceSubtitle(device.id == backupSettings.backupDeviceId, device.lastSeenAt, dateFmt)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (backupSettings.driveBackupEnabled && device.id != backupSettings.backupDeviceId)
                  TextButton(onPressed: () => onSetBackupDevice(device.id), child: const Text('Set Backup')),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove device',
                  onPressed: () => onRevokeDevice(device),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static IconData _platformIcon(String platform) => switch (platform) {
    'ios' => Icons.phone_iphone,
    'android' => Icons.phone_android,
    'web' => Icons.web,
    _ => Icons.devices,
  };

  static String _deviceSubtitle(bool isBackupLeader, DateTime lastSeenAt, DateFormat dateFmt) {
    final seen = 'Last seen ${dateFmt.format(lastSeenAt.toLocal())}';
    return isBackupLeader ? 'Drive Backup Device · $seen' : seen;
  }
}

class _SignOutDialog extends StatelessWidget {
  const _SignOutDialog({required this.cloudSyncEnabled, required this.driveBackupEnabled});

  final bool cloudSyncEnabled;
  final bool driveBackupEnabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      icon: const Icon(Icons.logout_rounded),
      title: const Text('Sign out of Heartry?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // TODO: Decide if we actually want to clear all the data or just stop sync and backup
          const Text(
            'Signing out will clear all local poems, templates, and preferences from this device. '
            'Unsynced local data will be permanently erased.',
          ),
          const SizedBox(height: 16),
          if (cloudSyncEnabled) ...[
            FilledButton.icon(
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Sync to Cloud & Sign Out'),
              onPressed: () => Navigator.of(context).pop(_SignOutBackupAction.cloudSync),
            ),
            const SizedBox(height: 8),
          ],
          if (driveBackupEnabled) ...[
            FilledButton.tonalIcon(
              icon: const Icon(Icons.add_to_drive_outlined),
              label: const Text('Create Drive Backup & Sign Out'),
              onPressed: () => Navigator.of(context).pop(_SignOutBackupAction.driveBackup),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.error,
              side: BorderSide(color: colorScheme.error),
            ),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Sign Out & Clear Local Data'),
            onPressed: () => Navigator.of(context).pop(_SignOutBackupAction.none),
          ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))],
    );
  }
}
