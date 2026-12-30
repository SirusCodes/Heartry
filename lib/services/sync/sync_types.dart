import 'dart:convert';

import 'package:flutter_quill/quill_delta.dart';
import 'package:uuid/uuid.dart';

import '../../database/database.dart';
import '../../models/sync_model/sync_models.dart';

enum SyncStatusKind { disabled, idle, syncing, hasConflicts, error }

enum ConflictResolution { keepLocal, keepCloud, keepBoth }

class SyncStatusSnapshot {
  const SyncStatusSnapshot({required this.status, this.lastSyncedAt, this.conflictCount = 0, this.errorMessage});

  final SyncStatusKind status;
  final DateTime? lastSyncedAt;
  final int conflictCount;
  final String? errorMessage;
}

const _uuid = Uuid();

String generateSyncId() => _uuid.v4();

bool syncToBool(dynamic value) => value == true || value == 1;

DateTime? syncToDateTime(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt(), isUtc: true);
  }
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc();
  }
  return null;
}

Delta syncDecodeDelta(String jsonStr) {
  try {
    final decoded = jsonDecode(jsonStr);
    if (decoded is List) return Delta.fromJson(decoded);
  } catch (_) {}
  return Delta();
}

bool isPurgedConflictPayload(Map<String, dynamic> server) => server['purged'] == true;

SyncPoemPushItem syncPoemToPayload(PoemModel p, {String? overrideSyncId}) {
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return SyncPoemPushItem(
    syncId: overrideSyncId ?? p.syncId ?? _uuid.v4(),
    baseVersion: p.serverVersion,
    title: p.title,
    poem: p.poem,
    poemRichJson: jsonEncode(p.poemRich.toJson()),
    createdAt: p.createdAt?.toUtc().millisecondsSinceEpoch,
    lastEdit: p.lastEdit?.toUtc().millisecondsSinceEpoch,
    deletedAt: p.deletedAt?.toUtc().millisecondsSinceEpoch,
    isHardDeleted: p.isHardDeleted,
    updatedAt: p.updatedAt?.toUtc().millisecondsSinceEpoch ?? nowMs,
  );
}

SyncTemplatePushItem syncTemplateToPayload(
  TemplateModel t, {
  required String syncId,
  required String extractedDataJson,
}) {
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return SyncTemplatePushItem(
    syncId: syncId,
    baseVersion: t.serverVersion,
    name: t.name,
    dataJson: extractedDataJson,
    isDefault: t.isDefault,
    deletedAt: t.deletedAt?.toUtc().millisecondsSinceEpoch,
    updatedAt: t.updatedAt?.toUtc().millisecondsSinceEpoch ?? nowMs,
  );
}

/// Builds a conflict payload for a template without embedding raw multi-MB base64 strings.
Map<String, dynamic> syncTemplateToConflictPayload(
  TemplateModel t, {
  required String syncId,
  required String extractedDataJson,
}) => {
  'syncId': syncId,
  'name': t.name,
  'dataJson': extractedDataJson,
  'isDefault': t.isDefault,
  'deletedAt': t.deletedAt?.toUtc().millisecondsSinceEpoch,
  'updatedAt': t.updatedAt?.toUtc().millisecondsSinceEpoch,
};

bool isSamePrefsContent(Map<String, dynamic> local, Map<String, dynamic> remote) {
  final localName = local[SyncPrefKeys.name] as String?;
  final localTheme = (local[SyncPrefKeys.theme] as String?) ?? SyncPrefKeys.systemDefaultTheme;
  final localAccentColor = (local[SyncPrefKeys.accentColor] as num?)?.toInt();
  final localProfileAssetId = local['profileAssetId'] as String?;

  final remoteName = remote[SyncPrefKeys.name] as String?;
  final remoteTheme = (remote[SyncPrefKeys.theme] as String?) ?? SyncPrefKeys.systemDefaultTheme;
  final remoteAccentColor = (remote[SyncPrefKeys.accentColor] as num?)?.toInt();
  final remoteProfileAssetId = remote['profileAssetId'] as String?;

  return localName == remoteName &&
      localTheme == remoteTheme &&
      localAccentColor == remoteAccentColor &&
      localProfileAssetId == remoteProfileAssetId;
}
