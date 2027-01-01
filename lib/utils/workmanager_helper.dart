import 'dart:developer';
import 'dart:io' as io;
import 'dart:math' hide log;
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
// ignore: depend_on_referenced_packages
import 'package:riverpod/riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../database/database.dart';
import '../init_get_it.dart';
import '../l10n/app_localizations.dart';
import '../providers/backup_restore_manager_provider.dart';
import '../providers/locale_provider.dart';
import '../services/api_client.dart';
import '../services/asset_sync_service.dart';
import '../services/device_service.dart';
import '../services/sync_service.dart';
import '../services/sync_engine.dart';
import 'app_logger.dart';

Locale _resolveBackgroundLocale(SharedPreferences prefs) {
  final tag = prefs.getString(localePrefKey);
  final candidate = (tag != null && tag.isNotEmpty)
      ? Locale(tag.split(RegExp('[-_]')).first)
      : PlatformDispatcher.instance.locale;
  final supported = AppLocalizations.supportedLocales;
  return supported.firstWhere((l) => l.languageCode == candidate.languageCode, orElse: () => const Locale('en'));
}

AndroidNotificationDetails _buildBackupNotificationDetails(AppLocalizations l10n) => AndroidNotificationDetails(
  'heartry_backup',
  l10n.notificationBackupChannelName,
  importance: Importance.defaultImportance,
  silent: true,
  priority: Priority.defaultPriority,
  icon: "@mipmap/ic_launcher",
);

const _backupName = "backup-task";
const _backupTask = "backup";

const _syncName = "sync-task";
const _syncTask = "sync";

const _deleteBinName = "delete-bin-task";
const _deleteBinTask = "deleteBin";

Future<bool> shouldRunDriveBackup({
  required SyncService syncService,
  required ApiClient apiClient,
  required DeviceService deviceService,
}) async {
  if (!await apiClient.hasSession()) {
    return true; // Free Drive backup users unaffected
  }

  final localDeviceId = await deviceService.getOrCreateDeviceId();
  final engine = SyncEngine(
    syncService: syncService,
    apiClient: apiClient,
    assetService: AssetSyncService(syncService: syncService),
  );

  try {
    final devices = await deviceService.listDevices();
    await engine.cacheBackupSettings(devices.backupSettings);
    if (!devices.backupSettings.driveBackupEnabled) return false;
    return devices.backupSettings.backupDeviceId == null || devices.backupSettings.backupDeviceId == localDeviceId;
  } catch (_) {
    final cached = await engine.getCachedBackupSettings();
    // Fail closed when signed in, offline, and no cached backup settings exist.
    if (cached == null) return false;
    if (!cached.driveBackupEnabled) return false;
    return cached.backupDeviceId == null || cached.backupDeviceId == localDeviceId;
  } finally {
    await engine.dispose();
  }
}

Duration computeNightlySyncInitialDelay({DateTime? now, int? jitterMinutes}) {
  final current = now ?? DateTime.now();
  final day = current.hour >= 3 ? current.day + 1 : current.day;
  final jitter = Duration(minutes: jitterMinutes ?? Random().nextInt(60));
  final target = DateTime(current.year, current.month, day, 3, 0, 0).add(jitter);
  return target.difference(current);
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (!locator.isRegistered<Database>()) {
      initGetIt();
    }
    final sharedprefs = await SharedPreferences.getInstance();
    if (sharedprefs.getBool("hasCompletedOnboarding") != true) {
      return true;
    }

    final db = locator<Database>();

    if (task == _deleteBinTask) {
      await db.deleteBinAfter30Days();

      // Unregister if bin is empty
      final rows = await db.getBinPoems();
      if (rows.isEmpty) {
        await unregisterDeleteBinWorkmanager();
      }

      return true;
    }

    if (task == _syncTask) {
      final apiClient = ApiClient(baseUrl: defaultSyncBaseUrl);
      final syncService = SyncService(apiClient: apiClient);
      final engine = SyncEngine(
        syncService: syncService,
        apiClient: apiClient,
        assetService: AssetSyncService(syncService: syncService),
      );
      try {
        if (!await apiClient.hasSession()) {
          return true;
        }
        await engine.syncNow();
        return true;
      } catch (e, st) {
        AppLogger.instance.error('Nightly sync failed', error: e, stackTrace: st);
        return false;
      } finally {
        await engine.dispose();
        apiClient.close();
      }
    }

    if (task != _backupTask) {
      return true;
    }

    // Leader-gated Google Drive backup when Cloud Sync is signed in
    final apiClient = ApiClient(baseUrl: defaultSyncBaseUrl);
    final syncService = SyncService(apiClient: apiClient);
    final deviceService = DeviceService(apiClient: apiClient);
    final bool allowed;
    try {
      allowed = await shouldRunDriveBackup(
        syncService: syncService,
        apiClient: apiClient,
        deviceService: deviceService,
      );
    } finally {
      apiClient.close();
    }
    if (!allowed) {
      log("Skipping Drive backup: disabled or handled by another device", name: "Backup");
      return true;
    }

    final locale = _resolveBackgroundLocale(sharedprefs);
    final l10n = lookupAppLocalizations(locale);
    final notificationDetails = NotificationDetails(android: _buildBackupNotificationDetails(l10n));

    final container = ProviderContainer();
    io.File? backupFile;
    try {
      final backupManager = container.read(backupRestoreManagerProvider);
      backupFile = await backupManager.createBackupFile();
      final backupHash = await backupManager.getBackupFileHash(backupFile);
      final isSameAsLastBackup = await backupManager.isSameAsLastBackup(backupHash);

      if (isSameAsLastBackup) {
        return true;
      }

      final date = await backupManager.backup(backupFile);
      await sharedprefs.setString("lastBackup", date.toIso8601String());
      await backupManager.setBackupHash(backupHash);

      final dateFomatter = DateFormat.yMMMEd(locale.toLanguageTag()).add_jm();
      await FlutterLocalNotificationsPlugin().show(
        id: 0,
        title: l10n.notificationBackupSuccessTitle,
        body: l10n.notificationBackupSuccessBody(dateFomatter.format(DateTime.now())),
        notificationDetails: notificationDetails,
      );
    } catch (e, st) {
      AppLogger.instance.error('Automatic backup failed', error: e, stackTrace: st);
      await FlutterLocalNotificationsPlugin().show(
        id: 0,
        title: l10n.notificationBackupFailedTitle,
        body: l10n.notificationBackupFailedBody,
        notificationDetails: notificationDetails,
      );

      return false;
    } finally {
      if (backupFile != null && backupFile.existsSync()) {
        try {
          await backupFile.delete();
        } catch (e, st) {
          AppLogger.instance.error('Failed to remove temporary backup file', error: e, stackTrace: st);
        }
      }
      container.dispose();
    }
    return true;
  });
}

Future<void> initWorkmanager() async {
  await Workmanager().initialize(callbackDispatcher);
}

Future<void> registerSyncWorkmanager() async {
  final initialDelay = computeNightlySyncInitialDelay();
  await Workmanager().registerPeriodicTask(
    _syncName,
    _syncTask,
    frequency: const Duration(days: 1),
    initialDelay: initialDelay,
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    backoffPolicy: BackoffPolicy.exponential,
    backoffPolicyDelay: const Duration(minutes: 5),
    constraints: Constraints(networkType: NetworkType.connected, requiresBatteryNotLow: true),
  );
}

Future<void> unregisterSyncWorkmanager() async {
  await Workmanager().cancelByUniqueName(_syncName);
}

Future<void> registerBackupWorkmanager() async {
  final now = DateTime.now();
  final day = now.hour >= 2 ? now.day + 1 : now.day;
  final startBackupAt = DateTime(now.year, now.month, day, 2, 0, 0);

  const backupFrequency = Duration(days: 1);

  await Workmanager().registerPeriodicTask(
    _backupName,
    _backupTask,
    frequency: backupFrequency,
    initialDelay: startBackupAt.difference(now),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    backoffPolicy: BackoffPolicy.linear,
    backoffPolicyDelay: const Duration(seconds: 10),
    constraints: Constraints(networkType: NetworkType.connected, requiresBatteryNotLow: true),
  );
}

Future<void> unregisterBackupWorkmanager() async {
  await Workmanager().cancelByUniqueName(_backupName);
}

Future<void> registerDeleteBinWorkmanager() async {
  await Workmanager().registerPeriodicTask(
    _deleteBinName,
    _deleteBinTask,
    frequency: const Duration(days: 1),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(requiresBatteryNotLow: true, networkType: NetworkType.notRequired),
  );
}

Future<void> unregisterDeleteBinWorkmanager() async {
  await Workmanager().cancelByUniqueName(_deleteBinName);
}
