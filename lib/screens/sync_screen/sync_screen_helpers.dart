import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../init_get_it.dart';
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

/// Formats a conflict count with proper singular/plural wording.
String formatConflictCount(int count) => '$count ${count == 1 ? 'conflict' : 'conflicts'}';

/// Maps a sync entity type identifier to a user-facing label.
String formatEntityTypeLabel(String entityType) => switch (entityType) {
  'poem' => 'Poem',
  'template' => 'Template',
  'prefs' => 'Preferences',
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
  bool Function()? isMounted,
}) async {
  try {
    final account = await locator<AuthService>().requestDriveBackupPermission();
    return DrivePermissionResult(granted: true, email: account?.email);
  } catch (e) {
    if (isMounted?.call() ?? true) {
      showSyncSnackBar(messenger, 'Drive backup permission was not granted: $e');
    }
    return const DrivePermissionResult(granted: false);
  }
}
