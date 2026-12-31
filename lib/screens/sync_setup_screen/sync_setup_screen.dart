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
    return showDialog<_NoDriveChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.restore_outlined),
        title: const Text('Restore from Google Drive?'),
        content: const Text(
          'If you have previous poems backed up to Google Drive, enable '
          'Google Drive Backup so we can check and restore them.\n\n'
          'You can also turn this on later in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(_NoDriveChoice.proceedWithoutDrive),
            child: Text(fromSkip ? 'Skip without Drive' : 'Continue without Drive'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(_NoDriveChoice.enableDrive),
            child: const Text('Enable Drive & Check'),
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
    final name = await _showNameDialog();
    if (!mounted || name == null) return;

    try {
      await InitialDataSetup.addDetailsInDB(name);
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
      configNotifier.name = authState.user.displayName ?? 'User';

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

    final backupSettingsCubit = context.read<BackupSettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      String? grantedEmail;
      if (targetDriveBackup) {
        final permission = await requestDrivePermissionWithSnackBar(messenger: messenger, isMounted: () => mounted);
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
      showSyncSnackBar(messenger, 'Failed to save sync settings: $e');
    }
  }

  Future<void> _onBackupSettingsStateChanged(BackupSettingsState backupState) async {
    if (!_isSubmitting) return;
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
            showSyncSnackBar(messenger, 'Could not check Drive backups: ${restoreState.error}');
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
                      tooltip: 'Close',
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
                                'Set up Backup & Sync',
                                style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Choose how you would like to keep your poems safe. You can change these anytime in Settings.',
                                style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),
                              if (widget.isOnboarding) ...[const _DriveRestoreBanner(), const SizedBox(height: 16)],
                              _SetupOptionCard(
                                icon: Icons.cloud_sync_outlined,
                                title: 'Heartry Cloud Sync',
                                subtitle: 'Sync poems, templates, and settings across devices. No Google Drive permission needed.',
                                selected: _enableCloudSync,
                                enabled: !isBusy,
                                onChanged: (value) => setState(() => _enableCloudSync = value),
                              ),
                              const SizedBox(height: 12),
                              _SetupOptionCard(
                                icon: Icons.add_to_drive_outlined,
                                title: 'Google Drive Backup',
                                subtitle: widget.isOnboarding
                                    ? 'Back up snapshots and restore previous work from your Google Drive. Will ask for Google Drive permission.'
                                    : 'Back up snapshots to your Google Drive. Will ask for Google Drive permission.',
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
                            const TextSpan(text: 'By continuing you accept our '),
                            TextSpan(
                              text: 'Privacy Statement',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  context.safeLaunchURL(
                                    'https://heartry.darshanrander.com/policy',
                                    name: 'Privacy Statement',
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
                          : Text(needsGoogleSignIn ? 'Continue with Google' : 'Continue'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: isBusy ? null : _onSkip, child: const Text('Skip for now')),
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
              'If you have previous poems backed up to Google Drive, select Google Drive Backup below '
              'to check and restore them.',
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
    return AlertDialog(
      icon: const Icon(Icons.edit_outlined),
      title: const Text('What should we call you?'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'You can enable Cloud Sync or Google Drive Backup anytime in Settings.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Your Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your name';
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
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Start Writing')),
      ],
    );
  }
}
