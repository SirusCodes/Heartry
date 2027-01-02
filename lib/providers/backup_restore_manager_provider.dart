import 'dart:convert';
import 'dart:io' as io;

import 'package:crypto/crypto.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/drive/v3.dart' as gapis;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/config.dart';
import '../database/database.dart';
import '../init_get_it.dart';
import '../models/backup_model/backup_model.dart';
import '../utils/app_logger.dart';
import '../utils/poem_utils.dart';
import 'theme_provider.dart';
import 'token_manager.dart';

enum BackupRestoreState { idle, backingUp, success, skipBackup, error }

final backupManagerProvider = NotifierProvider<BackupManagerProvider, BackupRestoreState>(BackupManagerProvider.new);

class BackupManagerProvider extends Notifier<BackupRestoreState> {
  @override
  BackupRestoreState build() {
    return BackupRestoreState.idle;
  }

  Future<void> backup({bool forceBackup = false}) async {
    state = BackupRestoreState.backingUp;
    final manager = ref.read(backupRestoreManagerProvider);
    io.File? file;
    try {
      file = await manager.createBackupFile();
      final backupHash = await manager.getBackupFileHash(file);
      final isSameAsLastBackup = await manager.isSameAsLastBackup(backupHash);

      if (isSameAsLastBackup && !forceBackup) {
        state = BackupRestoreState.skipBackup;
        return;
      }

      final dateTime = await manager.backup(file);
      await manager.setBackupHash(backupHash);
      ref.read(configProvider.notifier).lastBackup = dateTime;
      state = BackupRestoreState.success;
    } catch (e, st) {
      AppLogger.instance.error('Backup operation failed', error: e, stackTrace: st);
      state = BackupRestoreState.error;
    } finally {
      if (file != null && file.existsSync()) {
        try {
          await file.delete();
        } catch (e, st) {
          AppLogger.instance.error('Failed to remove temporary backup file', error: e, stackTrace: st);
        }
      }
    }
  }
}

final backupRestoreManagerProvider = Provider<BackupRestoreManagerProvider>((ref) => BackupRestoreManagerProvider(ref));

class BackupRestoreManagerProvider {
  const BackupRestoreManagerProvider(this.ref);

  static const Set<String> _excludedPrefKeys = {
    'lastBackupFileHash',
    'lastBackup',
    'hasSeenSyncSetupPrompt',
    'backupEmail',
    'isAutoBackupEnabled',
  };

  final Ref ref;

  Future<T> _withDrive<T>(Future<T> Function(gapis.DriveApi drive) action) async {
    final accessToken = await ref.read(tokenManagerProvider).getAccessToken();
    final client = GoogleAuthClient(accessToken);
    try {
      return await action(gapis.DriveApi(client));
    } finally {
      client.close();
    }
  }

  Future<DateTime> backup(io.File file) async {
    await _withDrive((drive) async {
      await _uploadToDrive(file, drive);
      await _deleteOldBackups(drive);
    });

    return DateTime.now().toUtc();
  }

  Future<DateTime> restore(String backupId) async {
    final downloadedFile = await _downloadFromDrive(backupId);
    try {
      final data = await downloadedFile.readAsString();
      final backup = BackupModel.fromJson(json.decode(data));

      final db = locator.get<Database>();
      final config = ref.read(configProvider.notifier);

      final normalizedPoems = _normalizePoems(backup.poems);

      await db.transaction(() async {
        await db.deleteAllPoems();
        await db.insertBatchPoems(normalizedPoems);

        if (backup.templates != null) {
          await db.deleteAllTemplates();
          final templatesModels = backup.templates!.map(templateFromBackupJson).toList();
          await db.insertBatchTemplates(templatesModels);
        }

        await db.resetSyncCursorForRestore();
      });

      await _setAllSharedPrefs(backup.prefs);

      if (backup.image != null) {
        final appDir = await getApplicationDocumentsDirectory();
        final file = io.File(p.join(appDir.path, 'profile.png'));
        await file.writeAsBytes(backup.image!, flush: true);
        config.profile = file.path;
      } else {
        config.profile = null;
      }

      final fileHash = await getBackupFileHash(downloadedFile);
      await setBackupHash(fileHash);

      ref.invalidate(themeProvider);

      return DateTime.now().toUtc();
    } finally {
      if (downloadedFile.existsSync()) {
        try {
          await downloadedFile.delete();
        } catch (e, st) {
          AppLogger.instance.error('Failed to remove temporary restore file', error: e, stackTrace: st);
        }
      }
    }
  }

  Future<BackupModel> getBackupModel(String backupId) async {
    final downloadedFile = await _downloadFromDrive(backupId);
    try {
      final data = await downloadedFile.readAsString();
      final backup = BackupModel.fromJson(json.decode(data));
      return BackupModel(
        poems: _normalizePoems(backup.poems),
        prefs: backup.prefs,
        image: backup.image,
        templates: backup.templates,
      );
    } finally {
      if (downloadedFile.existsSync()) {
        try {
          await downloadedFile.delete();
        } catch (e, st) {
          AppLogger.instance.error('Failed to remove temporary restore file', error: e, stackTrace: st);
        }
      }
    }
  }

  static TemplateModel templateFromBackupJson(Map<String, dynamic> json) {
    final map = Map<String, dynamic>.from(json);
    map['isDefault'] ??= false;
    map['serverVersion'] = 0;
    map['isDirty'] = true;
    return TemplateModel.fromJson(map);
  }

  List<PoemModel> _normalizePoems(List<PoemModel> poems) {
    return poems.map((poemModel) {
      final isRichEmpty = poemModel.poemRich.toPlainText().trim().isEmpty;
      final isPoemNotEmpty = poemModel.poem.trim().isNotEmpty;
      if (isRichEmpty && isPoemNotEmpty) {
        final text = poemModel.poem.endsWith('\n') ? poemModel.poem : '${poemModel.poem}\n';
        final newRich = Delta()..insert(text);
        return poemModel.copyWith(poemRich: newRich);
      }
      return poemModel;
    }).toList();
  }

  Future<bool> hasBackup() async {
    final lastestBackupDate = await getLastestBackupDate();

    return lastestBackupDate != null;
  }

  Future<List<(String id, DateTime dateTime)>?> getAllBackups() async {
    return _withDrive((drive) async {
      final files = await drive.files.list(
        orderBy: "createdTime desc",
        q: "name contains 'backup-'",
        spaces: "appDataFolder",
      );

      return files.files?.map((e) => (e.id!, _getDateFromName(e.name!))).toList();
    });
  }

  Future<void> removeBackup(String id) async {
    await _withDrive((drive) => drive.files.delete(id));
  }

  Future<int> deleteAllBackups() async {
    return _withDrive((drive) async {
      final files = await drive.files.list(
        orderBy: "createdTime desc",
        q: "name contains 'backup-'",
        spaces: "appDataFolder",
      );
      final backupFiles = files.files ?? const <gapis.File>[];
      var deleted = 0;
      for (final file in backupFiles) {
        final id = file.id;
        if (id != null && id.isNotEmpty) {
          await drive.files.delete(id);
          deleted++;
        }
      }
      return deleted;
    });
  }

  Future<DateTime?> getLastestBackupDate() async {
    return _withDrive((drive) async {
      final files = await drive.files.list(
        orderBy: "createdTime desc",
        q: "name contains 'backup-'",
        spaces: "appDataFolder",
      );
      final backupFiles = files.files;
      if (backupFiles == null || backupFiles.isEmpty) {
        return null;
      }

      return _getDateFromName(backupFiles.first.name!);
    });
  }

  Future<io.File> createBackupFile() async {
    final poems = await locator.get<Database>().getPoems();
    final templates = await locator.get<Database>().getTemplates();
    final allPrefs = await _getAllSharedPrefs();

    List<int>? imageBytes;
    final profilePath = allPrefs['profile'];
    if (profilePath is String && profilePath.isNotEmpty) {
      final profileFile = io.File(profilePath);
      if (profileFile.existsSync()) {
        imageBytes = await profileFile.readAsBytes();
      }
    }
    final backup = BackupModel(
      poems: poems,
      prefs: allPrefs,
      image: imageBytes,
      templates: templates.map((t) => t.toJson()).toList(),
    );

    final data = json.encode(backup);
    final dateTime = DateTime.now().toUtc().toIso8601String();
    final tempDir = await getTemporaryDirectory();
    final file = io.File(p.join(tempDir.path, 'backup-$dateTime.json'));
    await file.writeAsString(data, flush: true);

    return file;
  }

  Future<bool> isSameAsLastBackup(String newBackupHash) async {
    final sharedPrefs = await SharedPreferences.getInstance();

    final lastBackupFileHash = sharedPrefs.getString('lastBackupFileHash');
    if (lastBackupFileHash == null) {
      return false;
    }

    return lastBackupFileHash == newBackupHash;
  }

  Future<void> setBackupHash(String newBackupHash) async {
    final sharedPrefs = await SharedPreferences.getInstance();
    await sharedPrefs.setString('lastBackupFileHash', newBackupHash);
  }

  Future<String> getBackupFileHash(io.File file) async {
    final bytes = await file.readAsBytes();

    return md5.convert(bytes).toString();
  }

  DateTime _getDateFromName(String name) {
    final date = name.split('backup-')[1].split('.json')[0];
    return DateTime.parse(date);
  }

  String _sanitizeBackupFilename(String backupId, String? rawName) {
    final safeId = backupId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (rawName != null && rawName.isNotEmpty) {
      final base = p.basename(rawName);
      if (base.isNotEmpty && base != '.' && base != '..' && !base.contains('/') && !base.contains('\\')) {
        return base;
      }
    }
    return 'backup-$safeId.json';
  }

  Future<io.File> _downloadFromDrive(String backupId) async {
    return _withDrive((drive) async {
      final fileMetadata = await drive.files.get(backupId) as gapis.File;
      final targetName = _sanitizeBackupFilename(backupId, fileMetadata.name);

      final file = (await drive.files.get(backupId, downloadOptions: gapis.DownloadOptions.fullMedia)) as gapis.Media;

      final tempDir = await getTemporaryDirectory();
      final downloadedFile = io.File(p.join(tempDir.path, targetName));
      if (!p.isWithin(p.normalize(tempDir.path), p.normalize(downloadedFile.path))) {
        throw StateError('Invalid backup filename');
      }

      if (downloadedFile.existsSync()) {
        await downloadedFile.delete();
      }

      await downloadedFile.create(recursive: true);

      final sink = downloadedFile.openWrite();
      var failed = false;
      try {
        await sink.addStream(file.stream);
        await sink.flush();
      } catch (_) {
        failed = true;
        rethrow;
      } finally {
        await sink.close();
        if (failed && downloadedFile.existsSync()) {
          try {
            await downloadedFile.delete();
          } catch (e, st) {
            AppLogger.instance.error('Failed to remove incomplete download', error: e, stackTrace: st);
          }
        }
      }
      return downloadedFile;
    });
  }

  Future<gapis.File> _uploadToDrive(io.File ioFile, gapis.DriveApi drive) async {
    final file = gapis.File()
      ..name = p.basename(ioFile.path)
      ..copyRequiresWriterPermission = true
      ..createdTime = DateTime.now().toUtc()
      ..parents = ['appDataFolder'];

    final media = gapis.Media(ioFile.openRead(), await ioFile.length(), contentType: 'application/json');
    final uploadedFile = await drive.files.create(file, uploadMedia: media, enforceSingleParent: true);

    return uploadedFile;
  }

  Future<void> _deleteOldBackups(gapis.DriveApi drive) async {
    final backups = await drive.files.list(
      orderBy: "createdTime desc",
      q: "name contains 'backup-'",
      spaces: "appDataFolder",
    );

    final backupFiles = backups.files;
    if (backupFiles == null || backupFiles.isEmpty) {
      return;
    }
    for (int i = 5; i < backupFiles.length; i++) {
      final id = backupFiles[i].id;
      if (id != null && id.isNotEmpty) {
        await drive.files.delete(id);
      }
    }
  }

  Future<Map<String, dynamic>> _getAllSharedPrefs() async {
    final sharedPrefs = await SharedPreferences.getInstance();
    final keys = sharedPrefs.getKeys();
    final prefs = <String, dynamic>{};
    for (final key in keys) {
      if (_excludedPrefKeys.contains(key)) continue;
      prefs[key] = sharedPrefs.get(key);
    }
    return prefs;
  }

  Future<void> _setAllSharedPrefs(Map<String, dynamic>? prefs) async {
    if (prefs == null) return;
    final sharedPrefs = await SharedPreferences.getInstance();
    for (final key in prefs.keys) {
      if (_excludedPrefKeys.contains(key)) continue;
      final value = prefs[key];
      if (value == null) continue;
      switch (value) {
        case int():
          await sharedPrefs.setInt(key, value);
        case double():
          await sharedPrefs.setDouble(key, value);
        case String():
          await sharedPrefs.setString(key, value);
        case bool():
          await sharedPrefs.setBool(key, value);
        case List():
          await sharedPrefs.setStringList(key, value.map((e) => e.toString()).toList());
        default:
          break;
      }
    }
  }
}

class GoogleAuthClient extends http.BaseClient {
  final _client = http.Client();
  final String accessToken;

  GoogleAuthClient(this.accessToken);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll({'Authorization': 'Bearer $accessToken', 'X-Goog-AuthUser': '0'});
    return _client.send(request);
  }

  @override
  void close() {
    _client.close();
    super.close();
  }
}
