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
import '../../init_get_it.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_ext.dart';
import '../../models/config_model/config_model.dart';
import '../../models/sync_model/sync_models.dart';
import '../../providers/backup_restore_manager_provider.dart';
import '../../providers/token_manager.dart';
import '../../services/auth_service.dart';
import '../../utils/app_logger.dart';
import '../../utils/url_launcher_helper.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../about_screen/widgets/base_info_widget.dart';
import '../sync_setup_screen/sync_setup_screen.dart';
import 'account_switch_details_screen.dart';
import 'sync_conflicts_screen.dart';
import 'sync_screen_helpers.dart';

class SyncSettingsScreen extends ConsumerStatefulWidget {
  const SyncSettingsScreen({super.key});

  static const String routePath = '/sync';

  @override
  ConsumerState<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends ConsumerState<SyncSettingsScreen> {
  bool _promptDriveSyncAfterSignIn = false;
  bool _hasSyncedAfterAuth = false;
  bool _isBackupDialogOpen = false;
  bool _isAccountSwitchDialogOpen = false;
  LastSignedInUser? _lastSignedInUser;

  @override
  void initState() {
    super.initState();
    _hasSyncedAfterAuth = context.read<AuthCubit>().state is AuthAuthenticated;
    unawaited(_loadLastSignedInUser());
  }

  Future<void> _loadLastSignedInUser() async {
    if (!locator.isRegistered<AuthService>()) return;
    final lastUser = await locator<AuthService>().getLastSignedInUser();
    if (!mounted) return;
    setState(() => _lastSignedInUser = lastUser);
  }

  void _setCloudSyncEnabled(bool enableCloudSync) {
    unawaited(context.read<BackupSettingsCubit>().update(cloudSyncEnabled: enableCloudSync));
  }

  Future<void> _setDriveBackupEnabled(bool enableDrive) async {
    final l10n = context.l10n;
    final backupSettingsCubit = context.read<BackupSettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);

    if (enableDrive) {
      final permission = await requestDrivePermissionWithSnackBar(
        messenger: messenger,
        l10n: l10n,
        isMounted: () => mounted,
      );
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

  Future<void> _signOut(SyncBackupSettings backup) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: Text(l10n.syncSignOutDialogTitle),
        content: Text(l10n.syncSignOutDialogBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(l10n.syncCancel)),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(l10n.syncSignOut)),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final authCubit = context.read<AuthCubit>();
    final syncEngineCubit = context.read<SyncEngineCubit>();
    final messenger = ScaffoldMessenger.of(context);

    if (backup.cloudSyncEnabled) {
      try {
        await syncEngineCubit.syncNow();
        if (syncEngineCubit.state is SyncEngineError) {
          showSyncSnackBar(messenger, l10n.syncCloudSyncFailedStayLocal);
        }
      } catch (e, st) {
        AppLogger.instance.error('Cloud sync failed', error: e, stackTrace: st);
        showSyncSnackBar(messenger, l10n.syncCloudSyncFailedStayLocal);
      }
    }

    if (backup.driveBackupEnabled && mounted) {
      try {
        final backedUp = await _runDriveBackupForSignOut();
        if (!backedUp) {
          showSyncSnackBar(messenger, l10n.syncDriveBackupFailedStayLocal);
        }
      } catch (e, st) {
        AppLogger.instance.error('Drive backup failed', error: e, stackTrace: st);
        showSyncSnackBar(messenger, l10n.syncDriveBackupFailedStayLocal);
      }
    }

    // TODO: later move all the sync logic inside the cubit
    await authCubit.signOut();
  }

  Future<void> _confirmAndDeleteAccount() async {
    final l10n = context.l10n;
    final hasDriveTokens = await ref.read(tokenManagerProvider).hasRefreshToken();
    if (!mounted) return;

    var deleteDriveBackups = hasDriveTokens;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            icon: Icon(Icons.delete_forever_rounded, color: colorScheme.error),
            title: Text(l10n.syncDeleteAccountDialogTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.syncDeleteAccountDialogBody),
                if (hasDriveTokens) ...[
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: deleteDriveBackups,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(l10n.syncDeleteDriveBackupsCheckbox),
                    onChanged: (value) {
                      setDialogState(() => deleteDriveBackups = value ?? false);
                    },
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(l10n.syncCancel)),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: colorScheme.error, foregroundColor: colorScheme.onError),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.syncDeleteAccountConfirm),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || confirmed != true) return;

    final authCubit = context.read<AuthCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final backupManager = ref.read(backupRestoreManagerProvider);

    var driveBackupDeleteFailed = false;
    if (deleteDriveBackups) {
      try {
        await backupManager.deleteAllBackups();
      } catch (e, st) {
        driveBackupDeleteFailed = true;
        AppLogger.instance.error(
          'Failed to delete Google Drive backups during account deletion',
          error: e,
          stackTrace: st,
        );
      }
    }

    final deleted = await authCubit.deleteAccount();
    if (!deleted) return;

    showSyncSnackBar(
      messenger,
      driveBackupDeleteFailed ? l10n.syncDeleteAccountDriveFailed : l10n.syncDeleteAccountSuccess,
    );
  }

  Future<void> _showAccountSwitchDialog(AuthAccountSwitchRequired switchState) async {
    if (_isAccountSwitchDialogOpen || !mounted) return;
    _isAccountSwitchDialogOpen = true;
    final shouldSwitch = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _AccountSwitchDialog(
        previousUser: switchState.previousUser,
        newUser: switchState.pendingResult.user,
        unsyncedPoemTitles: switchState.unsyncedPoemTitles,
        unsyncedTemplateTitles: switchState.unsyncedTemplateTitles,
        onSeeDetails: () {
          unawaited(
            dialogContext.push(
              AccountSwitchDetailsScreen.routePath,
              extra: AccountSwitchDetailsArgs(
                poemTitles: switchState.unsyncedPoemTitles,
                templateTitles: switchState.unsyncedTemplateTitles,
              ),
            ),
          );
        },
      ),
    );
    _isAccountSwitchDialogOpen = false;
    if (!mounted) return;
    final authCubit = context.read<AuthCubit>();
    if (shouldSwitch == true) {
      _promptDriveSyncAfterSignIn = true;
      await authCubit.confirmAccountSwitch();
    } else {
      _promptDriveSyncAfterSignIn = false;
      await authCubit.cancelAccountSwitch();
    }
  }

  // TODO: when migrate to bloc. Move this logic in auth cubit itself
  Future<bool> _runDriveBackupForSignOut() async {
    await ref.read(backupManagerProvider.notifier).backup(forceBackup: true);
    final result = ref.read(backupManagerProvider);
    return result == BackupRestoreState.success || result == BackupRestoreState.skipBackup;
  }

  Future<void> _confirmAndRevokeDevice(SyncDevice device, {required bool isCurrentDevice}) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(dialogContext).colorScheme.error),
        title: Text(isCurrentDevice ? l10n.syncRemoveThisDeviceTitle : l10n.syncRemoveDeviceTitle),
        content: Text(
          isCurrentDevice ? l10n.syncRemoveThisDeviceBody(device.name) : l10n.syncRemoveDeviceBody(device.name),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(l10n.syncCancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isCurrentDevice ? l10n.syncRemoveAndSignOut : l10n.syncRemoveDevice),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await context.read<AuthCubit>().revokeDevice(device.id);
  }

  void _onBackupManagerUpdate(BackupRestoreState? previous, BackupRestoreState next) {
    final l10n = context.l10n;
    if (next == BackupRestoreState.backingUp) {
      if (_isBackupDialogOpen) return;
      _isBackupDialogOpen = true;
      unawaited(
        showDialog<void>(
          context: context,
          useRootNavigator: true,
          barrierDismissible: false,
          builder: (context) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: Text(l10n.syncBackupInProgress),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16),
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l10n.syncPleaseDoNotCloseApp),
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
      showSyncSnackBar(ScaffoldMessenger.of(context), l10n.syncBackupFailed);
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
    final l10n = context.l10n;
    final dateFmt = context.dateFormatYMMMd();
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final configAsync = ref.watch(configProvider);
    final backupState = ref.watch(backupManagerProvider);

    ref.listen(backupManagerProvider, _onBackupManagerUpdate);

    return MultiBlocListener(
      listeners: [BlocListener<BackupSettingsCubit, BackupSettingsState>(listener: _onBackupSettingsStateChanged)],
      child: Scaffold(
        body: SafeArea(
          child: ConstrainedWidthContainer(
            child: ListView(
              children: [
                CScreenTitle(title: l10n.syncScreenTitle),
                BlocConsumer<AuthCubit, AuthState>(
                  listener: (context, authState) {
                    if (authState is AuthError) {
                      _promptDriveSyncAfterSignIn = false;
                      showSyncSnackBar(ScaffoldMessenger.of(context), authState.message);
                    } else if (authState is AuthAccountSwitchRequired) {
                      unawaited(_showAccountSwitchDialog(authState));
                    } else if (authState is AuthUnauthenticated) {
                      _promptDriveSyncAfterSignIn = false;
                      _hasSyncedAfterAuth = false;
                      unawaited(_loadLastSignedInUser());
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
                      final lastUser = _lastSignedInUser;
                      final lastUserLabel = lastUser == null
                          ? null
                          : (lastUser.displayName != null && lastUser.displayName!.trim().isNotEmpty)
                          ? '${lastUser.displayName!} (${lastUser.email})'
                          : lastUser.email;

                      return BaseInfoWidget(
                        title: l10n.syncSectionHeaderSync,
                        children: [
                          ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.cloud_sync)),
                            title: Text(l10n.syncSignInTitle),
                            subtitle: Text(l10n.syncSignInSubtitle),
                            onTap: () {
                              _promptDriveSyncAfterSignIn = true;
                              context.read<AuthCubit>().signIn();
                            },
                          ),
                          if (lastUserLabel != null)
                            ListTile(
                              leading: const Icon(Icons.history),
                              title: Text(l10n.syncLastAccount),
                              subtitle: Text(lastUserLabel),
                            ),
                          ListTile(
                            title: Text(l10n.syncPrivacyPolicy),
                            trailing: const Icon(Icons.open_in_new, size: 18),
                            onTap: () => context.safeLaunchURL(
                              'https://heartry.darshanrander.com/policy',
                              name: l10n.syncSetupPrivacyStatement,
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
                            _AccountSection(
                              user: authState.user,
                              onSignOut: () => unawaited(_signOut(backup)),
                              onDeleteAccount: () => unawaited(_confirmAndDeleteAccount()),
                            ),
                            const SizedBox(height: 8),
                            _SyncStatusSection(
                              cloudSyncEnabled: backup.cloudSyncEnabled,
                              isUpdatingCloudSync: isSavingBackupSettings,
                              dateFmt: dateFmt,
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
                              dateFmt: dateFmt,
                              onToggleDriveBackup: (value) => unawaited(_setDriveBackupEnabled(value)),
                              onBackupNow: () => ref.read(backupManagerProvider.notifier).backup(forceBackup: true),
                            ),
                            const SizedBox(height: 8),
                            _ConnectedDevicesSection(
                              devices: authState.devices,
                              currentDeviceId: authState.currentDeviceId,
                              backupSettings: backup,
                              dateFmt: dateFmt,
                              onSetBackupDevice: (deviceId) =>
                                  context.read<BackupSettingsCubit>().update(backupDeviceId: deviceId),
                              onRevokeDevice: (device) => unawaited(
                                _confirmAndRevokeDevice(
                                  device,
                                  isCurrentDevice: device.id == authState.currentDeviceId,
                                ),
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
  const _AccountSection({required this.user, required this.onSignOut, required this.onDeleteAccount});

  final SyncUser user;
  final VoidCallback onSignOut;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final hasDisplayName = user.displayName != null && user.displayName!.trim().isNotEmpty;
    return BaseInfoWidget(
      title: l10n.syncSectionHeaderAccount,
      children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(hasDisplayName ? user.displayName! : user.primaryEmail),
          subtitle: hasDisplayName ? Text(user.primaryEmail) : null,
          trailing: TextButton(onPressed: onSignOut, child: Text(l10n.syncSignOut)),
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.delete_forever_outlined, color: colorScheme.error),
          title: Text(l10n.syncDeleteAccountTitle, style: TextStyle(color: colorScheme.error)),
          subtitle: Text(l10n.syncDeleteAccountSubtitle),
          onTap: onDeleteAccount,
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
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<SyncEngineCubit, SyncEngineState>(
      builder: (context, syncState) {
        final statusLabel = !cloudSyncEnabled || syncState is SyncEngineDisabled
            ? l10n.syncStatusDisabled
            : switch (syncState) {
                SyncEngineDisabled() => l10n.syncStatusDisabled,
                SyncEngineIdle() =>
                  syncState.lastSyncedAt == null ? l10n.syncStatusNotSyncedYet : l10n.syncStatusUpToDate,
                SyncEngineSyncing() => l10n.syncStatusSyncing,
                SyncEngineHasConflicts() => l10n.conflictsNeedAttention(syncState.conflictCount),
                SyncEngineError(:final message) => message,
              };

        final canSyncNow = cloudSyncEnabled && syncState is! SyncEngineDisabled && syncState is! SyncEngineSyncing;

        return BaseInfoWidget(
          title: l10n.syncSectionHeaderStatus,
          children: [
            SwitchListTile(
              value: cloudSyncEnabled,
              title: Text(l10n.syncEnableCloudSync),
              subtitle: Text(
                cloudSyncEnabled ? l10n.syncEnableCloudSyncOnSubtitle : l10n.syncEnableCloudSyncOffSubtitle,
              ),
              onChanged: isUpdatingCloudSync ? null : onToggleCloudSync,
            ),
            if (!cloudSyncEnabled)
              ListTile(
                leading: const Icon(Icons.tune_outlined),
                title: Text(l10n.syncSetUpCloudSync),
                subtitle: Text(l10n.syncSetUpCloudSyncSubtitle),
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
                    l10n.conflictsToResolve(syncState.conflictCount),
                    style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.onErrorContainer),
                  ),
                  subtitle: Text(
                    l10n.syncConflictsBannerSubtitle,
                    style: TextStyle(color: colorScheme.onErrorContainer),
                  ),
                  trailing: Icon(Icons.chevron_right, color: colorScheme.onErrorContainer),
                  onTap: onOpenConflicts,
                ),
              ),
            ListTile(
              title: Text(l10n.syncStatusLabel),
              subtitle: Text(statusLabel),
              trailing: syncState is SyncEngineSyncing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      icon: const Icon(Icons.sync),
                      tooltip: l10n.syncNowTooltip,
                      onPressed: canSyncNow ? onSyncNow : null,
                    ),
            ),
            ListTile(
              title: Text(l10n.syncLastSyncedLabel),
              subtitle: Text(
                syncState.lastSyncedAt == null
                    ? l10n.syncStatusNotSyncedYet
                    : dateFmt.format(syncState.lastSyncedAt!.toLocal()),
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
    final l10n = context.l10n;
    return BaseInfoWidget(
      title: l10n.syncSectionHeaderDriveBackup,
      children: [
        SwitchListTile(
          value: driveBackupEnabled,
          title: Text(l10n.syncEnableDriveBackup),
          subtitle: Text(
            !driveBackupEnabled
                ? l10n.syncDriveDisabledSubtitle
                : isCurrentLeader
                ? l10n.syncDriveLeaderThisDeviceSubtitle
                : leaderDeviceName != null
                ? l10n.syncDriveLeaderOtherDeviceSubtitle(leaderDeviceName!)
                : l10n.syncDriveNoLeaderSubtitle,
          ),
          onChanged: isUpdatingDriveBackup ? null : onToggleDriveBackup,
        ),
        if (driveBackupEnabled && isCurrentLeader) ...[
          const Divider(),
          ListTile(
            enabled: !isBackingUp,
            title: Text(l10n.syncBackupNow),
            subtitle: Text(isBackingUp ? l10n.syncBackupInProgress : l10n.syncBackupNowSubtitle),
            trailing: isBackingUp
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            onTap: isBackingUp ? null : onBackupNow,
          ),
          ListTile(
            title: Text(l10n.syncLastBackupLabel),
            subtitle: configAsync.when(
              data: (model) => model.lastBackup == null
                  ? Text(l10n.syncNoBackupYet)
                  : Text(dateFmt.format(model.lastBackup!.toLocal())),
              loading: () => Text(l10n.syncLoading),
              error: (_, _) => Text(l10n.syncUnavailable),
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
    final l10n = context.l10n;
    return BaseInfoWidget(
      title: l10n.syncSectionHeaderDevices,
      children: [
        for (final device in devices)
          ListTile(
            leading: Icon(_platformIcon(device.platform)),
            title: Text(device.id == currentDeviceId ? l10n.syncDeviceThisDevice(device.name) : device.name),
            subtitle: Text(
              _deviceSubtitle(l10n, device.id == backupSettings.backupDeviceId, device.lastSeenAt, dateFmt),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (backupSettings.driveBackupEnabled && device.id != backupSettings.backupDeviceId)
                  TextButton(onPressed: () => onSetBackupDevice(device.id), child: Text(l10n.syncSetBackup)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.syncRemoveDeviceTooltip,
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

  static String _deviceSubtitle(AppLocalizations l10n, bool isBackupLeader, DateTime lastSeenAt, DateFormat dateFmt) {
    final seen = l10n.syncDeviceLastSeen(dateFmt.format(lastSeenAt.toLocal()));
    return isBackupLeader ? l10n.syncDeviceBackupLeaderPrefix(seen) : seen;
  }
}

class _AccountSwitchDialog extends StatelessWidget {
  const _AccountSwitchDialog({
    required this.previousUser,
    required this.newUser,
    required this.unsyncedPoemTitles,
    required this.unsyncedTemplateTitles,
    required this.onSeeDetails,
  });

  final LastSignedInUser previousUser;
  final SyncUser newUser;
  final List<String> unsyncedPoemTitles;
  final List<String> unsyncedTemplateTitles;
  final VoidCallback onSeeDetails;

  String _summaryText(AppLocalizations l10n) {
    final poemCount = unsyncedPoemTitles.length;
    final templateCount = unsyncedTemplateTitles.length;
    if (poemCount > 0 && templateCount > 0) {
      return l10n.syncAccountSwitchUnsyncedBothBody(
        l10n.syncUnsyncedPoemCount(poemCount),
        l10n.syncUnsyncedTemplateCount(templateCount),
      );
    }
    final single = poemCount > 0
        ? l10n.syncUnsyncedPoemCount(poemCount)
        : l10n.syncUnsyncedTemplateCount(templateCount);
    return l10n.syncAccountSwitchUnsyncedSingleBody(single);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final hasUnsynced = unsyncedPoemTitles.isNotEmpty || unsyncedTemplateTitles.isNotEmpty;

    return AlertDialog(
      icon: Icon(
        hasUnsynced ? Icons.warning_amber_rounded : Icons.switch_account_outlined,
        color: hasUnsynced ? colorScheme.error : colorScheme.primary,
      ),
      title: Text(l10n.syncAccountSwitchDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.syncAccountSwitchEmails(previousUser.email, newUser.primaryEmail)),
          const SizedBox(height: 12),
          Text(hasUnsynced ? _summaryText(l10n) : l10n.syncAccountSwitchAllSyncedBody),
          if (hasUnsynced) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onSeeDetails,
              icon: const Icon(Icons.list_alt_outlined),
              label: Text(l10n.syncSeeDetails),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.syncCancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colorScheme.error, foregroundColor: colorScheme.onError),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.syncSwitchAndClearData),
        ),
      ],
    );
  }
}
