import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../database/config.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_ext.dart';
import '../../providers/restore_manager_provider.dart';
import '../poems_screen/poems_screen.dart';
import 'restore_backups_screen.dart';

class RestoreScreen extends ConsumerWidget {
  const RestoreScreen({super.key});

  static const String routePath = '/restore';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restoreState = ref.watch(restoreManagerProvider);

    ref.listen<RestoreState>(restoreManagerProvider, (prev, next) {
      if (next is FoundBackupsRestoreState && prev is SearchingBackupRestoreState) {
        context.push(RestoreBackupsScreen.routePath);
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: switch (restoreState) {
            SearchingBackupRestoreState() => const RestoreLoadingWidget(
              message: RestoreLoadingMessage.searchingBackups,
            ),
            NotFoundBackupRestoreState() => _RestoreNotFoundView(state: restoreState),
            ErrorRestoreState() => _RestoreErrorView(state: restoreState),
            _ => _RestoreIdleView(state: restoreState is IdleRestoreState ? restoreState : const IdleRestoreState()),
          },
        ),
      ),
    );
  }
}

enum RestoreLoadingMessage {
  searchingBackups,
  loadingBackups,
  loadingPreview,
  fetchingContents,
  restoringData,
  restoredSuccess;

  String resolve(AppLocalizations l10n) => switch (this) {
    RestoreLoadingMessage.searchingBackups => l10n.restoreSearchingMessage,
    RestoreLoadingMessage.loadingBackups => l10n.restoreLoadingBackups,
    RestoreLoadingMessage.loadingPreview => l10n.restoreLoadingPreview,
    RestoreLoadingMessage.fetchingContents => l10n.restoreFetchingContents,
    RestoreLoadingMessage.restoringData => l10n.restoreRestoringData,
    RestoreLoadingMessage.restoredSuccess => l10n.restoreRestoredSuccessExclamation,
  };
}

class RestoreLoadingWidget extends StatelessWidget {
  const RestoreLoadingWidget({super.key, required this.message});

  final RestoreLoadingMessage message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [const CircularProgressIndicator(), const SizedBox(height: 16), Text(message.resolve(context.l10n))],
      ),
    );
  }
}

class RestoreSkipButton extends ConsumerWidget {
  const RestoreSkipButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton.tonal(
      onPressed: () {
        ref.read(configProvider.notifier).hasCompletedOnboarding = true;
        context.replace(PoemScreen.routePath);
      },
      child: Text(context.l10n.restoreSkip),
    );
  }
}

class RestoreNextButton extends ConsumerWidget {
  const RestoreNextButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: () {
          ref.read(configProvider.notifier).hasCompletedOnboarding = true;
          context.go(PoemScreen.routePath);
        },
        child: Text(context.l10n.restoreNext),
      ),
    );
  }
}

class _RestoreIdleView extends ConsumerWidget {
  const _RestoreIdleView({required this.state});

  final IdleRestoreState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        const Spacer(),
        Icon(Icons.cloud_download_outlined, size: 64, color: colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          state.localizedMessage(l10n, context.localeTag),
          style: textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        Row(
          children: [
            const Expanded(child: RestoreSkipButton()),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () => ref.read(restoreManagerProvider.notifier).checkBackup(),
                child: Text(l10n.restoreCheckBackups),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RestoreNotFoundView extends ConsumerWidget {
  const _RestoreNotFoundView({required this.state});

  final NotFoundBackupRestoreState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        const Spacer(),
        Icon(Icons.cloud_off_outlined, size: 64, color: colorScheme.outline),
        const SizedBox(height: 16),
        Text(
          state.localizedMessage(context.l10n, context.localeTag),
          style: textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        const RestoreNextButton(),
      ],
    );
  }
}

class _RestoreErrorView extends ConsumerWidget {
  const _RestoreErrorView({required this.state});

  final ErrorRestoreState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        const Spacer(),
        Icon(Icons.error_outline, size: 64, color: colorScheme.error),
        const SizedBox(height: 16),
        Text(
          state.localizedMessage(context.l10n, context.localeTag),
          style: textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        const RestoreNextButton(),
      ],
    );
  }
}
