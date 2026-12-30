import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../database/config.dart';
import '../../providers/restore_manager_provider.dart';
import '../poems_screen/poems_screen.dart';
import '../poems_screen/widgets/poem_card.dart';
import 'restore_backups_screen.dart';
import 'restore_screen.dart';

class RestorePreviewScreen extends ConsumerStatefulWidget {
  const RestorePreviewScreen({super.key});

  static const String routePath = '/restore/preview';

  @override
  ConsumerState<RestorePreviewScreen> createState() => _RestorePreviewScreenState();
}

class _RestorePreviewScreenState extends ConsumerState<RestorePreviewScreen> {
  bool _hasNavigated = false;

  void _navigateToHome() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    ref.read(configProvider.notifier).hasCompletedOnboarding = true;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup restored successfully!')));
    context.go(PoemScreen.routePath);
  }

  @override
  Widget build(BuildContext context) {
    final restoreState = ref.watch(restoreManagerProvider);

    ref.listen<RestoreState>(restoreManagerProvider, (prev, next) {
      if (next is SuccessRestoreState) {
        _navigateToHome();
      }
    });

    if (restoreState is SuccessRestoreState && !_hasNavigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateToHome();
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Backup Content Preview")),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: switch (restoreState) {
            PreviewBackupRestoreState() => _RestorePreviewView(state: restoreState),
            RestoringRestoreState() => const RestoreLoadingWidget(message: "Restoring data..."),
            SuccessRestoreState() => const RestoreLoadingWidget(message: "Restored successfully!"),
            ErrorRestoreState() => _RestorePreviewErrorView(state: restoreState),
            _ => const RestoreLoadingWidget(message: "Loading preview..."),
          },
        ),
      ),
    );
  }
}

class _RestorePreviewErrorView extends ConsumerWidget {
  const _RestorePreviewErrorView({required this.state});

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
        Text(state.message, style: textTheme.headlineSmall, textAlign: TextAlign.center),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              ref.read(restoreManagerProvider.notifier).backToBackupList();
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RestoreBackupsScreen.routePath);
              }
            },
            child: const Text("Back"),
          ),
        ),
      ],
    );
  }
}

class _RestorePreviewView extends ConsumerWidget {
  const _RestorePreviewView({required this.state});

  final PreviewBackupRestoreState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.isLoading) {
      return const RestoreLoadingWidget(message: "Fetching backup contents...");
    }

    if (state.error != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("Failed to load preview: ${state.error}"),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              ref.read(restoreManagerProvider.notifier).selectBackupForPreview(state.backupId);
            },
            child: const Text("Retry"),
          ),
        ],
      );
    }

    final model = state.backupModel;
    if (model == null) {
      return const Center(child: Text("No preview data available"));
    }

    final poems = model.poems;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: poems.isEmpty
              ? const Center(child: Text("No poems in this backup"))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: poems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return PoemCard(model: poems[index], onPressed: () {});
                  },
                ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  ref.read(restoreManagerProvider.notifier).backToBackupList();
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(RestoreBackupsScreen.routePath);
                  }
                },
                child: const Text("Back"),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  await ref.read(restoreManagerProvider.notifier).restore(state.backupId);
                },
                child: const Text('Confirm Restore'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
