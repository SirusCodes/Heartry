import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_ext.dart';
import '../../services/sync_engine.dart';
import '../../utils/app_logger.dart';
import '../../utils/theme.dart';
import '../../widgets/constrained_width_container.dart';
import 'sync_conflicts_screen.dart';
import 'sync_screen_helpers.dart';

class SyncConflictDetailScreen extends StatefulWidget {
  const SyncConflictDetailScreen({super.key, required this.conflictId, this.conflict});

  static const String routePath = '/sync/conflicts/:id';
  static String route(int id) => '/sync/conflicts/$id';

  final int conflictId;
  final SyncConflictModel? conflict;

  @override
  State<SyncConflictDetailScreen> createState() => _SyncConflictDetailScreenState();
}

class _SyncConflictDetailScreenState extends State<SyncConflictDetailScreen> {
  SyncConflictModel? _conflict;
  String? _loadError;
  bool _loading = false;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    _conflict = widget.conflict;
    if (_conflict == null) {
      _loading = true;
      _loadConflict();
    }
  }

  Future<void> _loadConflict() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final loaded = await locator<Database>().getConflictById(widget.conflictId);
      if (!mounted) return;
      setState(() {
        _conflict = loaded;
        _loading = false;
      });
    } catch (e, st) {
      AppLogger.instance.error('Failed to load sync conflict', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(SyncConflictsScreen.routePath);
    }
  }

  void _resolve(ConflictResolution resolution) {
    final conflict = _conflict;
    if (conflict == null || _resolving) return;
    setState(() => _resolving = true);
    context.read<SyncEngineCubit>().resolveConflict(conflict.id, resolution);
  }

  void _onSyncEngineStateChanged(BuildContext context, SyncEngineState syncState) {
    if (!_resolving) return;
    if (syncState is SyncEngineError) {
      setState(() => _resolving = false);
      showSyncSnackBar(ScaffoldMessenger.of(context), context.l10n.syncResolveConflictError);
      return;
    }
    final stillExists = syncState.pendingConflicts.any((c) => c.id == _conflict?.id);
    if (!stillExists) {
      _resolving = false;
      _navigateBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dateFmt = context.dateFormatYMMMEd(includeTime: true);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.syncResolveConflictTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.syncResolveConflictTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 12),
                Text(l10n.syncFailedToLoadConflict(_loadError!), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _loadConflict,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.restoreRetry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final conflict = _conflict;
    if (conflict == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.syncConflictTitle)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.syncConflictNotFound),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _navigateBack, child: Text(l10n.syncBackToConflicts)),
            ],
          ),
        ),
      );
    }

    final local = tryDecodeJsonMap(conflict.localPayloadJson);
    final server = tryDecodeJsonMap(conflict.serverPayloadJson);
    final entityLabel = formatEntityTypeLabel(conflict.entityType, l10n);

    if (local == null || server == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.syncEntityConflictTitle(entityLabel))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_outlined, size: 48, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 12),
                Text(l10n.syncInvalidConflictPayload, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: _navigateBack, child: Text(l10n.syncBackToConflicts)),
              ],
            ),
          ),
        ),
      );
    }

    final isPrefs = conflict.entityType == 'prefs';
    final isPurged = server['purged'] == true;
    final colorScheme = Theme.of(context).colorScheme;

    return BlocListener<SyncEngineCubit, SyncEngineState>(
      listener: _onSyncEngineStateChanged,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.syncResolveEntityConflictTitle(entityLabel))),
        body: SafeArea(
          child: ConstrainedWidthContainer(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isPurged) ...[
                  Card(
                    color: colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.delete_sweep_outlined, color: colorScheme.onErrorContainer),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.syncPurgedCloudWarning,
                              style: TextStyle(color: colorScheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final localCard = _VersionPreviewCard(
                        label: l10n.syncLocalVersionLabel,
                        entityType: conflict.entityType,
                        payload: local,
                        otherPayload: isPurged ? null : server,
                        dateFmt: dateFmt,
                      );
                      final cloudCard = _VersionPreviewCard(
                        label: l10n.syncCloudVersionLabel,
                        entityType: conflict.entityType,
                        payload: server,
                        otherPayload: isPurged ? null : local,
                        dateFmt: dateFmt,
                        isPurged: isPurged,
                      );

                      if (constraints.maxWidth > 700) {
                        return SingleChildScrollView(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: localCard),
                              const SizedBox(width: 12),
                              Expanded(child: cloudCard),
                            ],
                          ),
                        );
                      }
                      return ListView(children: [localCard, const SizedBox(height: 16), cloudCard]);
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (_resolving) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: isPurged
                      ? [
                          OutlinedButton(
                            onPressed: _resolving ? null : () => _resolve(ConflictResolution.keepCloud),
                            child: Text(l10n.syncDiscardLocal),
                          ),
                          FilledButton(
                            onPressed: _resolving ? null : () => _resolve(ConflictResolution.keepLocal),
                            child: Text(l10n.syncRestoreAsNew),
                          ),
                        ]
                      : [
                          OutlinedButton(
                            onPressed: _resolving ? null : () => _resolve(ConflictResolution.keepLocal),
                            child: Text(l10n.syncKeepLocal),
                          ),
                          FilledButton.tonal(
                            onPressed: _resolving ? null : () => _resolve(ConflictResolution.keepCloud),
                            child: Text(l10n.syncKeepCloud),
                          ),
                          if (!isPrefs)
                            FilledButton(
                              onPressed: _resolving ? null : () => _resolve(ConflictResolution.keepBoth),
                              child: Text(l10n.syncKeepBoth),
                            ),
                        ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionPreviewCard extends StatelessWidget {
  const _VersionPreviewCard({
    required this.label,
    required this.entityType,
    required this.payload,
    required this.otherPayload,
    required this.dateFmt,
    this.isPurged = false,
  });

  final String label;
  final String entityType;
  final Map<String, dynamic> payload;
  final Map<String, dynamic>? otherPayload;
  final DateFormat dateFmt;
  final bool isPurged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final updatedMs = (payload['updatedAt'] as num?)?.toInt();
    final updatedLabel = updatedMs != null
        ? dateFmt.format(DateTime.fromMillisecondsSinceEpoch(updatedMs, isUtc: true).toLocal())
        : null;

    final Widget content;
    if (isPurged) {
      content = Card(
        color: colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: colorScheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.syncPurgedItemCardBody)),
            ],
          ),
        ),
      );
    } else if (entityType == 'poem') {
      content = _PoemPreview(payload: payload, dateFmt: dateFmt);
    } else if (entityType == 'template') {
      content = _TemplatePreview(payload: payload, otherPayload: otherPayload);
    } else {
      content = _PrefsPreview(payload: payload, otherPayload: otherPayload);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
        if (updatedLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(l10n.syncUpdatedAt(updatedLabel), style: theme.textTheme.bodySmall),
          )
        else
          const SizedBox(height: 8),
        content,
      ],
    );
  }
}

class _PoemPreview extends StatelessWidget {
  const _PoemPreview({required this.payload, required this.dateFmt});

  final Map<String, dynamic> payload;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = (payload['title'] as String?) ?? '';
    final poemText = (payload['poem'] as String?) ?? '';
    final isDeleted = payload['deletedAt'] != null || payload['isHardDeleted'] == true;
    final isHardDeleted = payload['isHardDeleted'] == true;

    return Card(
      color: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: isDeleted ? colorScheme.error : colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isDeleted) ...[
              _StatusBadge(
                label: isHardDeleted ? l10n.syncPoemHardDeletedBadge : l10n.syncPoemSoftDeletedBadge,
                icon: Icons.delete_outline,
              ),
              const SizedBox(height: 10),
            ],
            if (title.isNotEmpty)
              Text(title, style: theme.textTheme.headlineSmall)
            else
              Text(
                l10n.syncUntitledPoem,
                style: theme.textTheme.headlineSmall?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            const SizedBox(height: 8),
            if (poemText.isNotEmpty)
              SelectableText(poemText, style: theme.textTheme.bodyLarge)
            else
              Text(
                l10n.syncEmptyPoem,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TemplatePreview extends StatelessWidget {
  const _TemplatePreview({required this.payload, required this.otherPayload});

  final Map<String, dynamic> payload;
  final Map<String, dynamic>? otherPayload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = (payload['name'] as String?) ?? l10n.syncUntitledTemplate;
    final isDeleted = payload['deletedAt'] != null;
    final isDefault = payload['isDefault'] == true;
    final dataJson = (payload['dataJson'] as String?) ?? (payload['data'] as String?) ?? '';
    final otherDataJson = (otherPayload?['dataJson'] as String?) ?? (otherPayload?['data'] as String?) ?? '';

    final summary = _summarizeTemplateStyle(dataJson, l10n);
    final otherSummary = otherPayload != null ? _summarizeTemplateStyle(otherDataJson, l10n) : null;
    final styleChanged = otherPayload != null && dataJson != otherDataJson;

    return Card(
      color: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: isDeleted ? colorScheme.error : colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDeleted) ...[
              _StatusBadge(label: l10n.syncTemplateDeletedBadge, icon: Icons.delete_outline),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                ),
                if (isDefault)
                  Chip(
                    label: Text(l10n.syncDefaultChip),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(summary.description, style: theme.textTheme.bodyMedium),
            if (styleChanged && otherSummary != null) ...[
              const SizedBox(height: 6),
              Text(
                otherSummary.nodeCount != summary.nodeCount
                    ? l10n.syncTemplateStyleDiffersCounts(summary.nodeCount, otherSummary.nodeCount)
                    : l10n.syncTemplateStyleDiffersProps,
                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.primary, fontWeight: FontWeight.w500),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static _TemplateStyleSummary _summarizeTemplateStyle(String rawJson, AppLocalizations l10n) {
    if (rawJson.isEmpty) {
      return _TemplateStyleSummary(nodeCount: 0, description: l10n.syncTemplateNoStyleData);
    }
    final decoded = tryDecodeJsonMap(rawJson);
    if (decoded == null) {
      return _TemplateStyleSummary(nodeCount: 0, description: l10n.syncTemplateCustomStyleData);
    }
    final layerTypes = <String>{};
    var nodeCount = 0;

    void walk(dynamic node) {
      if (node is Map) {
        nodeCount++;
        final type = node['type'];
        if (type is String && type.isNotEmpty) {
          layerTypes.add(type);
        }
        final child = node['child'];
        if (child != null) walk(child);
        final children = node['children'];
        if (children is List) {
          for (final item in children) {
            walk(item);
          }
        }
      }
    }

    walk(decoded);
    final typeText = layerTypes.isEmpty ? '' : ' (${layerTypes.take(4).join(', ')})';
    return _TemplateStyleSummary(nodeCount: nodeCount, description: l10n.syncTemplateLayerCount(nodeCount, typeText));
  }
}

class _TemplateStyleSummary {
  const _TemplateStyleSummary({required this.nodeCount, required this.description});

  final int nodeCount;
  final String description;
}

class _PrefsPreview extends StatelessWidget {
  const _PrefsPreview({required this.payload, required this.otherPayload});

  final Map<String, dynamic> payload;
  final Map<String, dynamic>? otherPayload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = payload['name'] as String?;
    final rawTheme = payload['theme'] as String?;
    final formattedTheme = ThemeType.fromString(rawTheme).localizedLabel(l10n);
    final accentInt = (payload['accentColor'] as num?)?.toInt();
    final profileAssetId = payload['profileAssetId'] as String?;
    final otherProfileAssetId = otherPayload?['profileAssetId'] as String?;
    final avatarDiffers = otherPayload != null && profileAssetId != otherProfileAssetId;

    return Card(
      color: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PrefRow(
              label: l10n.syncSetupNameLabel,
              value: (name != null && name.isNotEmpty) ? name : l10n.syncNotSetParen,
            ),
            const SizedBox(height: 8),
            _PrefRow(label: l10n.syncPrefThemeLabel, value: formattedTheme),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${l10n.syncPrefAccentLabel}: ',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (accentInt != null) ...[
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: Color(accentInt),
                      shape: BoxShape.circle,
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(l10n.syncPrefAccentCustom(accentInt.toRadixString(16).padLeft(8, '0').toUpperCase())),
                ] else
                  Text(l10n.syncPrefAccentDynamic),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${l10n.syncPrefProfilePhotoLabel}: ',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Icon(
                  profileAssetId != null ? Icons.account_circle : Icons.no_accounts_outlined,
                  size: 18,
                  color: avatarDiffers ? colorScheme.primary : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    profileAssetId != null
                        ? (avatarDiffers ? l10n.syncPrefPhotoSetDiffers : l10n.syncPrefPhotoSet)
                        : (avatarDiffers ? l10n.syncPrefPhotoRemoved : l10n.syncPrefPhotoNotSet),
                    style: avatarDiffers
                        ? theme.textTheme.bodyMedium?.copyWith(color: colorScheme.primary, fontWeight: FontWeight.w500)
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PrefRow extends StatelessWidget {
  const _PrefRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.onErrorContainer),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: colorScheme.onErrorContainer, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
