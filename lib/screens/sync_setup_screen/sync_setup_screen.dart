import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../cubits/auth/auth_cubit.dart';
import '../../cubits/auth/auth_state.dart';
import '../../cubits/backup_settings/backup_settings_cubit.dart';
import '../../cubits/backup_settings/backup_settings_state.dart';
import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../database/config.dart';
import '../../l10n/l10n_ext.dart';
import '../../providers/restore_manager_provider.dart';
import '../../utils/app_logger.dart';
import '../../utils/initial_data_setup.dart';
import '../../utils/url_launcher_helper.dart';
import '../../widgets/constrained_width_container.dart';
import '../poems_screen/poems_screen.dart';
import '../restore_screen/restore_backups_screen.dart';
import '../sync_screen/sync_screen_helpers.dart';

class SyncSetupScreen extends ConsumerStatefulWidget {
  const SyncSetupScreen({super.key, this.isOnboarding = false, this.defaultCloudSyncOn = false});

  static const String routePath = '/sync-setup';

  final bool isOnboarding;
  final bool defaultCloudSyncOn;

  @override
  ConsumerState<SyncSetupScreen> createState() => _SyncSetupScreenState();
}

enum _NoDriveChoice { enableDrive, proceedWithoutDrive }

class _SyncSetupScreenState extends ConsumerState<SyncSetupScreen> {
  bool _enableCloudSync = true;
  bool _enableDriveBackup = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (!widget.isOnboarding) {
      final settings = context.read<BackupSettingsCubit>().state.settings;
      _enableCloudSync = widget.defaultCloudSyncOn || settings.cloudSyncEnabled;
      _enableDriveBackup = settings.driveBackupEnabled;
    }
  }

  Future<_NoDriveChoice?> _confirmWithoutDrive({required bool fromSkip}) {
    final l10n = context.l10n;
    return showDialog<_NoDriveChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.restore_outlined),
        title: Text(l10n.syncSetupRestoreDialogTitle),
        content: Text(l10n.syncSetupRestoreDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(_NoDriveChoice.proceedWithoutDrive),
            child: Text(fromSkip ? l10n.syncSetupSkipWithoutDrive : l10n.syncSetupContinueWithoutDrive),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(_NoDriveChoice.enableDrive),
            child: Text(l10n.syncSetupEnableDriveAndCheck),
          ),
        ],
      ),
    );
  }

  void _dismissNonOnboarding() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(PoemScreen.routePath);
    }
  }

  Future<String?> _showNameDialog() {
    return showDialog<String>(context: context, builder: (_) => const _NameEntryDialog());
  }

  Future<void> _completeOfflineOnboarding() async {
    final l10n = context.l10n;
    final name = await _showNameDialog();
    if (!mounted || name == null) return;

    try {
      await InitialDataSetup.addDetailsInDB(name, l10n);
    } catch (e, st) {
      AppLogger.instance.error('Failed to add initial welcome poem', error: e, stackTrace: st);
    }
    if (!mounted) return;
    final configNotifier = ref.read(configProvider.notifier);
    configNotifier.name = name;
    configNotifier.hasCompletedOnboarding = true;
    context.go(PoemScreen.routePath);
  }

  Future<void> _onAuthStateChanged(AuthState authState) async {
    if (!widget.isOnboarding) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);

    if (authState is AuthError) {
      showSyncSnackBar(messenger, authState.message);
      return;
    }

    if (authState is AuthUnauthenticated) {
      return;
    }

    if (authState is AuthAuthenticated) {
      final configNotifier = ref.read(configProvider.notifier);
      configNotifier.name = authState.user.displayName ?? l10n.syncSetupDefaultUserName;

      final backupSettingsCubit = context.read<BackupSettingsCubit>();
      await backupSettingsCubit.refresh();
      if (!mounted) return;

      await _onContinue(skipDriveConfirm: true);
    }
  }

  Future<void> _onContinue({bool skipDriveConfirm = false, bool? cloudSyncOverride, bool? driveBackupOverride}) async {
    if (_isSubmitting) return;

    var targetCloudSync = cloudSyncOverride ?? _enableCloudSync;
    var targetDriveBackup = driveBackupOverride ?? _enableDriveBackup;

    if (widget.isOnboarding && !targetDriveBackup && !skipDriveConfirm) {
      final choice = await _confirmWithoutDrive(fromSkip: false);
      if (!mounted || choice == null) return;
      if (choice == _NoDriveChoice.enableDrive) {
        targetDriveBackup = true;
      }
    }

    if (widget.isOnboarding) {
      final authState = context.read<AuthCubit>().state;
      final isAuthenticated = authState is AuthAuthenticated;

      if (!isAuthenticated) {
        if (!targetCloudSync && !targetDriveBackup) {
          await _completeOfflineOnboarding();
          return;
        }
        setState(() {
          _enableCloudSync = targetCloudSync;
          _enableDriveBackup = targetDriveBackup;
        });
        await context.read<AuthCubit>().signIn();
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    final l10n = context.l10n;
    final backupSettingsCubit = context.read<BackupSettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      String? grantedEmail;
      if (targetDriveBackup) {
        final permission = await requestDrivePermissionWithSnackBar(
          messenger: messenger,
          l10n: l10n,
          isMounted: () => mounted,
        );
        if (!mounted) return;
        if (!permission.granted) {
          setState(() => _isSubmitting = false);
          return;
        }
        grantedEmail = permission.email;
      }

      // Only commit toggle changes in local UI state after permission succeeds.
      if (targetDriveBackup && grantedEmail != null) {
        ref.read(configProvider.notifier).backupEmail = grantedEmail;
      }
      setState(() {
        _enableCloudSync = targetCloudSync;
        _enableDriveBackup = targetDriveBackup;
      });

      await backupSettingsCubit.update(cloudSyncEnabled: targetCloudSync, driveBackupEnabled: targetDriveBackup);
    } catch (e, st) {
      AppLogger.instance.error('Failed to save sync settings', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showSyncSnackBar(messenger, l10n.syncSetupSaveFailed(e.toString()));
    }
  }

  Future<void> _onBackupSettingsStateChanged(BackupSettingsState backupState) async {
    if (!_isSubmitting) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);

    if (backupState is BackupSettingsError) {
      setState(() => _isSubmitting = false);
      showSyncSnackBar(messenger, backupState.message);
      return;
    }

    if (backupState is BackupSettingsIdle) {
      ref.read(configProvider.notifier).isAutoBackupEnabled = _enableDriveBackup;
      await context.read<SyncEngineCubit>().setSyncEnabled(_enableCloudSync);
      if (!mounted) return;

      if (widget.isOnboarding) {
        if (_enableDriveBackup) {
          await ref.read(restoreManagerProvider.notifier).checkBackup();
          if (!mounted) return;
          final restoreState = ref.read(restoreManagerProvider);
          if (restoreState is FoundBackupsRestoreState) {
            context.go(RestoreBackupsScreen.routePath);
            return;
          }
          if (restoreState is ErrorRestoreState) {
            showSyncSnackBar(messenger, l10n.syncSetupCheckDriveFailed(restoreState.error.toString()));
          }
        }
        ref.read(configProvider.notifier).hasCompletedOnboarding = true;
        context.go(PoemScreen.routePath);
      } else {
        _dismissNonOnboarding();
      }
    }
  }

  Future<void> _onSkip() async {
    if (_isSubmitting) return;

    if (!widget.isOnboarding) {
      _dismissNonOnboarding();
      return;
    }

    if (!_enableDriveBackup) {
      final choice = await _confirmWithoutDrive(fromSkip: true);
      if (!mounted || choice == null) return;
      if (choice == _NoDriveChoice.enableDrive) {
        await _onContinue(skipDriveConfirm: true, cloudSyncOverride: false, driveBackupOverride: true);
        return;
      }
    }

    final authState = context.read<AuthCubit>().state;
    if (authState is! AuthAuthenticated) {
      await _completeOfflineOnboarding();
      return;
    }

    final configNotifier = ref.read(configProvider.notifier);
    final syncEngineCubit = context.read<SyncEngineCubit>();
    unawaited(context.read<BackupSettingsCubit>().update(cloudSyncEnabled: false, driveBackupEnabled: false));
    configNotifier.isAutoBackupEnabled = false;
    try {
      await syncEngineCubit.setSyncEnabled(false);
    } catch (e, st) {
      AppLogger.instance.error('Failed to disable sync while skipping setup', error: e, stackTrace: st);
      // Allow skipping onboarding even if sync engine fails.
    }
    if (!mounted) return;
    configNotifier.hasCompletedOnboarding = true;
    context.go(PoemScreen.routePath);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return MultiBlocListener(
      listeners: [
        BlocListener<BackupSettingsCubit, BackupSettingsState>(
          listener: (_, state) => unawaited(_onBackupSettingsStateChanged(state)),
        ),
        BlocListener<AuthCubit, AuthState>(
          listenWhen: (previous, current) => widget.isOnboarding && previous is AuthLoading && current is! AuthLoading,
          listener: (_, state) => unawaited(_onAuthStateChanged(state)),
        ),
      ],
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final isAuthLoading = widget.isOnboarding && authState is AuthLoading;
          final isUnauthenticated = widget.isOnboarding && authState is! AuthAuthenticated;
          final isBusy = _isSubmitting || isAuthLoading;
          final needsGoogleSignIn = isUnauthenticated && (_enableCloudSync || _enableDriveBackup);

          return Scaffold(
            appBar: widget.isOnboarding
                ? null
                : AppBar(
                    leading: IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: l10n.syncSetupCloseTooltip,
                      onPressed: isBusy ? null : _dismissNonOnboarding,
                    ),
                  ),
            body: SafeArea(
              child: ConstrainedWidthContainer(
                maxWidth: 600,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Icon(Icons.cloud_done_outlined, size: 64, color: colorScheme.primary),
                              const SizedBox(height: 20),
                              Text(
                                l10n.syncSetupTitle,
                                style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.syncSetupSubtitle,
                                style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),
                              if (widget.isOnboarding) ...[const _DriveRestoreBanner(), const SizedBox(height: 16)],
                              _SetupOptionCard(
                                icon: Icons.cloud_sync_outlined,
                                title: l10n.syncSetupCloudSyncTitle,
                                subtitle: l10n.syncSetupCloudSyncSubtitle,
                                selected: _enableCloudSync,
                                enabled: !isBusy,
                                onChanged: (value) => setState(() => _enableCloudSync = value),
                              ),
                              const SizedBox(height: 12),
                              _SetupOptionCard(
                                icon: Icons.add_to_drive_outlined,
                                title: l10n.syncSetupDriveBackupTitle,
                                subtitle: widget.isOnboarding
                                    ? l10n.syncSetupDriveBackupOnboardingSubtitle
                                    : l10n.syncSetupDriveBackupSubtitle,
                                selected: _enableDriveBackup,
                                enabled: !isBusy,
                                onChanged: (value) => setState(() => _enableDriveBackup = value),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isUnauthenticated) ...[
                      RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
                          children: [
                            TextSpan(text: l10n.syncSetupPrivacyPrefix),
                            TextSpan(
                              text: l10n.syncSetupPrivacyStatement,
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  context.safeLaunchURL(
                                    'https://heartry.darshanrander.com/policy',
                                    name: l10n.syncSetupPrivacyStatement,
                                  );
                                },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: isBusy ? null : _onContinue,
                      child: isBusy
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(needsGoogleSignIn ? l10n.syncSetupContinueWithGoogle : l10n.syncSetupContinue),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: isBusy ? null : _onSkip, child: Text(l10n.syncSetupSkipForNow)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SetupOptionCard extends StatelessWidget {
  const _SetupOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      color: selected ? colorScheme.primaryContainer.withValues(alpha: 0.45) : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? colorScheme.primary : colorScheme.outlineVariant, width: selected ? 1.5 : 1),
      ),
      child: CheckboxListTile(
        value: selected,
        enabled: enabled,
        onChanged: enabled ? (value) => onChanged(value ?? false) : null,
        secondary: Icon(icon, color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant),
        title: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle)),
        controlAffinity: ListTileControlAffinity.trailing,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

class _DriveRestoreBanner extends StatelessWidget {
  const _DriveRestoreBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.restore_outlined, color: colorScheme.onSecondaryContainer, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.l10n.syncSetupDriveRestoreBanner,
              style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameEntryDialog extends StatefulWidget {
  const _NameEntryDialog();

  @override
  State<_NameEntryDialog> createState() => _NameEntryDialogState();
}

class _NameEntryDialogState extends State<_NameEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      icon: const Icon(Icons.edit_outlined),
      title: Text(l10n.syncSetupNameDialogTitle),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.syncSetupNameDialogHint,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.syncSetupNameLabel,
                  hintText: l10n.syncSetupNamePlaceholder,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.syncSetupNameRequired;
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.syncCancel)),
        FilledButton(onPressed: _submit, child: Text(l10n.syncSetupStartWriting)),
      ],
    );
  }
}
