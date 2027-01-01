import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n_ext.dart';
import '../../providers/restore_manager_provider.dart';
import 'restore_preview_screen.dart';
import 'restore_screen.dart';

class RestoreBackupsScreen extends ConsumerWidget {
  const RestoreBackupsScreen({super.key});

  static const String routePath = '/restore/backups';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final restoreState = ref.watch(restoreManagerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.restoreSelectBackupTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: switch (restoreState) {
            FoundBackupsRestoreState() => _RestoreBackupsListView(state: restoreState),
            _ => const RestoreLoadingWidget(message: RestoreLoadingMessage.loadingBackups),
          },
        ),
      ),
    );
  }
}

class _RestoreBackupsListView extends ConsumerWidget {
  const _RestoreBackupsListView({required this.state});

  final FoundBackupsRestoreState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.restoreAvailableBackups, style: textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          l10n.restoreAvailableBackupsSubtitle,
          style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: RadioGroup<String>(
            groupValue: state.selectedBackupId,
            onChanged: (val) {
              if (val != null) {
                ref.read(restoreManagerProvider.notifier).selectBackup(val);
              }
            },
            child: ListView.builder(
              itemCount: state.backups.length,
              itemBuilder: (context, index) {
                final backup = state.backups[index];
                final isSelected = backup.$1 == state.selectedBackupId;

                return _BackupOptionCard(isSelected: isSelected, backup: backup);
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(child: RestoreSkipButton()),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: state.selectedBackupId != null ? () => _restore(ref, context) : null,
                child: Text(l10n.restorePreviewAndRestore),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _restore(WidgetRef ref, BuildContext context) {
    ref.read(restoreManagerProvider.notifier).selectBackupForPreview(state.selectedBackupId!);
    context.push(RestorePreviewScreen.routePath);
  }
}

class _BackupOptionCard extends ConsumerWidget {
  const _BackupOptionCard({required this.isSelected, required this.backup});

  final bool isSelected;
  final (String, DateTime) backup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final formattedDate = context.dateFormatYMMMEd(includeTime: true).format(backup.$2);

    return Card(
      elevation: isSelected ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2),
      ),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Radio<String>(value: backup.$1),
        title: Text(formattedDate, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(l10n.restoreBackupId(backup.$1)),
        onTap: () {
          ref.read(restoreManagerProvider.notifier).selectBackup(backup.$1);
        },
      ),
    );
  }
}
