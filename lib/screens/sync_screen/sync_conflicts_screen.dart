import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../database/database.dart';
import '../../l10n/l10n_ext.dart';
import '../../widgets/constrained_width_container.dart';
import 'sync_conflict_detail_screen.dart';
import 'sync_screen_helpers.dart';

class SyncConflictsScreen extends StatelessWidget {
  const SyncConflictsScreen({super.key});

  static const String routePath = '/sync/conflicts';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dateFmt = context.dateFormatYMMMEd(includeTime: true);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncConflictsTitle)),
      body: SafeArea(
        child: ConstrainedWidthContainer(
          padding: const EdgeInsets.all(16.0),
          child: BlocBuilder<SyncEngineCubit, SyncEngineState>(
            builder: (context, state) {
              final errorMessage = state is SyncEngineError && state.message.isNotEmpty ? state.message : null;

              if (state.pendingConflicts.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (errorMessage != null) ...[_ErrorBanner(message: errorMessage), const SizedBox(height: 16)],
                      Icon(Icons.check_circle_outline, size: 64, color: colorScheme.primary),
                      const SizedBox(height: 12),
                      Text(l10n.syncConflictsAllResolved, style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMessage != null) ...[_ErrorBanner(message: errorMessage), const SizedBox(height: 12)],
                  Expanded(
                    child: ListView.separated(
                      itemCount: state.pendingConflicts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final conflict = state.pendingConflicts[index];
                        return _ConflictCard(
                          conflict: conflict,
                          dateFmt: dateFmt,
                          onTap: () => context.push(SyncConflictDetailScreen.route(conflict.id), extra: conflict),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: colorScheme.onErrorContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard({required this.conflict, required this.dateFmt, required this.onTap});

  final SyncConflictModel conflict;
  final DateFormat dateFmt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localMap = tryDecodeJsonMap(conflict.localPayloadJson);
    final serverMap = tryDecodeJsonMap(conflict.serverPayloadJson);
    final isPurged = serverMap?['purged'] == true;

    final title = switch (conflict.entityType) {
      'poem' =>
        ((localMap?['title'] as String?)?.isNotEmpty == true) ? localMap!['title'] as String : l10n.syncUntitledPoem,
      'template' => (localMap?['name'] as String?) ?? l10n.entityTypeTemplate,
      'prefs' => l10n.syncProfileAndThemePrefs,
      _ => conflict.syncId,
    };

    final icon = switch (conflict.entityType) {
      'poem' => Icons.article_outlined,
      'template' => Icons.style_outlined,
      'prefs' => Icons.tune,
      _ => Icons.warning_amber_rounded,
    };

    final entityLabel = formatEntityTypeLabel(conflict.entityType, l10n);
    final detectedLabel = dateFmt.format(conflict.detectedAt.toLocal());
    final subtitleText = isPurged
        ? l10n.syncConflictSubtitlePurged(entityLabel, detectedLabel)
        : l10n.syncConflictSubtitle(entityLabel, detectedLabel);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitleText),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
