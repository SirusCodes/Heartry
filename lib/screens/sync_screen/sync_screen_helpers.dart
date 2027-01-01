import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../database/queries/sync_queries.dart';
import '../../init_get_it.dart';
import '../../l10n/app_localizations.dart';
import '../../services/auth_service.dart';

/// Safely decodes a JSON object string, returning `null` if invalid or not a map.
Map<String, dynamic>? tryDecodeJsonMap(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
  } catch (_) {}
  return null;
}

/// Maps a sync entity type identifier to a user-facing localized label.
String formatEntityTypeLabel(String entityType, AppLocalizations l10n) => switch (entityType) {
  SyncEntityTypes.poem => l10n.entityTypePoem,
  SyncEntityTypes.template => l10n.entityTypeTemplate,
  SyncEntityTypes.prefs => l10n.entityTypePreferences,
  _ => entityType,
};

/// Shows a SnackBar with standard duration for sync/backup feedback.
void showSyncSnackBar(
  ScaffoldMessengerState messenger,
  String message, {
  Duration duration = const Duration(seconds: 4),
}) {
  messenger.showSnackBar(SnackBar(content: Text(message), duration: duration));
}

/// Result of requesting Google Drive backup permission.
class DrivePermissionResult {
  const DrivePermissionResult({required this.granted, this.email});

  final bool granted;
  final String? email;
}

/// Requests Google Drive backup permission and displays a SnackBar on failure.
Future<DrivePermissionResult> requestDrivePermissionWithSnackBar({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  bool Function()? isMounted,
}) async {
  try {
    final account = await locator<AuthService>().requestDriveBackupPermission();
    return DrivePermissionResult(granted: true, email: account?.email);
  } catch (e) {
    if (isMounted?.call() ?? true) {
      showSyncSnackBar(messenger, l10n.drivePermissionDenied(e.toString()));
    }
    return const DrivePermissionResult(granted: false);
  }
}
