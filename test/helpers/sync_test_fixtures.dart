import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/init_get_it.dart';
import 'package:heartry/models/sync_model/sync_models.dart';
import 'package:heartry/services/asset_sync_service.dart';
import 'package:heartry/services/sync_engine.dart';

import 'fake_sync_service.dart';

PoemModel buildPoem({
  int? id,
  String title = 'Test Title',
  String poem = 'Test body',
  Delta? poemRich,
  String? syncId,
  int serverVersion = 0,
  bool isDirty = true,
  bool isHardDeleted = false,
  DateTime? createdAt,
  DateTime? lastEdit,
  DateTime? deletedAt,
}) {
  return PoemModel(
    id: id,
    title: title,
    poem: poem,
    poemRich: poemRich ?? (Delta()..insert('$poem\n')),
    syncId: syncId,
    serverVersion: serverVersion,
    isDirty: isDirty,
    isHardDeleted: isHardDeleted,
    createdAt: createdAt,
    lastEdit: lastEdit,
    deletedAt: deletedAt,
  );
}

Map<String, dynamic> buildServerPoem({
  required String syncId,
  required int version,
  required int syncSeq,
  String title = 'Cloud Title',
  String poem = 'Cloud body',
  Delta? poemRich,
  bool isHardDeleted = false,
  DateTime? updatedAt,
  DateTime? createdAt,
  DateTime? lastEdit,
  DateTime? deletedAt,
}) {
  final delta = poemRich ?? (Delta()..insert('$poem\n'));
  final nowMs = (updatedAt ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
  return {
    'syncId': syncId,
    'title': title,
    'poem': poem,
    'poemRichJson': jsonEncode(delta.toJson()),
    'version': version,
    'syncSeq': syncSeq,
    'isHardDeleted': isHardDeleted,
    'updatedAt': nowMs,
    if (createdAt != null) 'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    if (lastEdit != null) 'lastEdit': lastEdit.toUtc().millisecondsSinceEpoch,
    'deletedAt': deletedAt?.toUtc().millisecondsSinceEpoch,
  };
}

Map<String, dynamic> buildServerTemplate({
  required String syncId,
  required int version,
  required int syncSeq,
  String name = 'Cloud Template',
  String data = '{"type":"solid_background"}',
  bool isDefault = false,
  DateTime? deletedAt,
  DateTime? updatedAt,
}) {
  return {
    'syncId': syncId,
    'name': name,
    'data': data,
    'isDefault': isDefault,
    'version': version,
    'syncSeq': syncSeq,
    'deletedAt': deletedAt?.toUtc().millisecondsSinceEpoch,
    'updatedAt': (updatedAt ?? DateTime.now().toUtc()).millisecondsSinceEpoch,
  };
}

SyncDevice buildSyncDevice({
  String id = '11111111-1111-4111-8111-111111111111',
  String name = 'Pixel 8',
  String platform = 'android',
  int lastSyncedSeq = 0,
  DateTime? lastSeenAt,
}) {
  return SyncDevice(
    id: id,
    name: name,
    platform: platform,
    lastSyncedSeq: lastSyncedSeq,
    lastSeenAt: lastSeenAt ?? DateTime.now().toUtc(),
  );
}

class SyncTestHarness {
  SyncTestHarness._({
    required this.db,
    required this.api,
    required this.assetService,
    required this.engine,
    required this.tempDir,
  });

  final Database db;
  final FakeSyncService api;
  final AssetSyncService assetService;
  final SyncEngine engine;
  final Directory tempDir;

  static Future<SyncTestHarness> create({
    String prefix = 'heartry_sync_test_',
    FakeSyncService? api,
    Future<void> Function()? onPrefsApplied,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp(prefix);
    final db = Database(NativeDatabase.memory());
    if (locator.isRegistered<Database>()) {
      await locator.unregister<Database>();
    }
    locator.registerSingleton<Database>(db);
    final apiClient = api ?? FakeSyncService();
    final assetService = AssetSyncService(apiClient: apiClient, baseDirProvider: () async => tempDir);
    final engine = SyncEngine(
      apiClient: apiClient,
      hasSession: () async => apiClient.signedIn,
      assetService: assetService,
      onPrefsApplied: onPrefsApplied,
    );
    return SyncTestHarness._(db: db, api: apiClient, assetService: assetService, engine: engine, tempDir: tempDir);
  }

  Future<void> dispose() async {
    await engine.dispose();
    if (locator.isRegistered<Database>() && identical(locator<Database>(), db)) {
      await locator.unregister<Database>();
    }
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  }
}
