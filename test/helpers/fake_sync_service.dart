import 'dart:typed_data';

import 'package:heartry/models/sync_model/sync_models.dart';
import 'package:heartry/services/api_client.dart';
import 'package:heartry/services/device_service.dart';
import 'package:heartry/services/sync_service.dart';

class InMemoryTokenStore implements TokenStore {
  final Map<String, String> _values = {};

  Map<String, String> get values => Map.unmodifiable(_values);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

class FakeSyncService extends SyncService {
  FakeSyncService({
    this.signedIn = true,
    this.deviceId = '11111111-1111-4111-8111-111111111111',
    List<SyncDevice>? devices,
    List<SyncAuthAccount>? accounts,
    SyncBackupSettings? backupSettings,
  }) : devices = devices ?? [],
       accounts = accounts ?? [],
       backupSettings =
           backupSettings ??
           SyncBackupSettings(cloudSyncEnabled: true, driveBackupEnabled: true, backupDeviceId: deviceId);

  bool signedIn;
  final String deviceId;
  int serverSeq = 0;

  final Map<String, Map<String, dynamic>> serverPoems = {};
  final Map<String, Map<String, dynamic>> serverTemplates = {};
  Map<String, dynamic>? serverPrefs;
  final Set<String> purgedPoemSyncIds = {};
  final Set<String> purgedTemplateSyncIds = {};

  final List<SyncDevice> devices;
  final List<SyncAuthAccount> accounts;
  SyncBackupSettings backupSettings;

  final Map<String, Uint8List> assetStore = {};
  int uploadAssetCount = 0;
  int downloadAssetCount = 0;
  final List<String> uploadedAssetIds = [];
  final List<String> uploadedAssetContentTypes = [];
  final List<String> uploadedAssetKinds = [];

  bool nextPullResetRequired = false;
  bool throwOnListDevices = false;
  Object? pullError;
  Object? pushError;
  Object? updateBackupSettingsError;
  Object? listDevicesError;
  Object? revokeDeviceError;

  int clearTokensCalls = 0;
  int closeCalls = 0;
  final List<String> revokedDeviceIds = [];
  final List<({List<SyncPoemPushItem> poems, List<SyncTemplatePushItem> templates, SyncPrefsPushItem? prefs})>
  pushCalls = [];
  final List<({int cursor, int limit, bool reset})> pullCalls = [];

  /// Optional hook invoked right before applying a push response (useful for CAS tests).
  Future<void> Function()? onBeforePushResponse;

  /// Optional hook invoked right before returning a pull response.
  Future<void> Function(int cursor, bool reset)? onBeforePullResponse;

  late final FakeApiClient apiClient = FakeApiClient(this);
  late final FakeDeviceService deviceService = FakeDeviceService(this);

  @override
  void close() {
    closeCalls++;
  }

  @override
  Future<SyncBackupSettings> updateBackupSettings({
    bool? cloudSyncEnabled,
    bool? driveBackupEnabled,
    String? backupDeviceId,
    bool updateBackupDeviceId = false,
  }) async {
    if (updateBackupSettingsError != null) throw updateBackupSettingsError!;
    backupSettings = SyncBackupSettings(
      cloudSyncEnabled: cloudSyncEnabled ?? backupSettings.cloudSyncEnabled,
      driveBackupEnabled: driveBackupEnabled ?? backupSettings.driveBackupEnabled,
      backupDeviceId: updateBackupDeviceId ? backupDeviceId : backupSettings.backupDeviceId,
    );
    return backupSettings;
  }

  @override
  Future<SyncPullResponse> pullChanges({required int cursor, int limit = 50, bool reset = false}) async {
    if (pullError != null) throw pullError!;
    pullCalls.add((cursor: cursor, limit: limit, reset: reset));

    if (onBeforePullResponse != null) {
      await onBeforePullResponse!(cursor, reset);
    }

    if (nextPullResetRequired && !reset) {
      nextPullResetRequired = false;
      return SyncPullResponse(
        resetRequired: true,
        poems: const [],
        templates: const [],
        nextCursor: 0,
        hasMore: true,
        serverSeq: serverSeq,
        backupSettings: backupSettings,
      );
    }

    final poems =
        serverPoems.values
            .where((p) => (reset ? p['isHardDeleted'] != true : true) && (p['syncSeq'] as int) > cursor)
            .toList()
          ..sort((a, b) => (a['syncSeq'] as int).compareTo(b['syncSeq'] as int));
    final templates =
        serverTemplates.values
            .where((t) => (reset ? t['deletedAt'] == null : true) && (t['syncSeq'] as int) > cursor)
            .toList()
          ..sort((a, b) => (a['syncSeq'] as int).compareTo(b['syncSeq'] as int));

    final prefs = serverPrefs != null && (serverPrefs!['syncSeq'] as int) > cursor ? serverPrefs : null;

    final pagePoems = poems.take(limit).toList();
    final pageTemplates = templates.take(limit).toList();
    final hasMore = poems.length > limit || templates.length > limit;
    final pageSeqs = <int>[
      for (final p in pagePoems) p['syncSeq'] as int,
      for (final t in pageTemplates) t['syncSeq'] as int,
      if (prefs != null) prefs['syncSeq'] as int,
    ];
    final nextCursor = hasMore && pageSeqs.isNotEmpty
        ? pageSeqs.reduce((a, b) => a > b ? a : b)
        : serverSeq;

    return SyncPullResponse(
      resetRequired: false,
      poems: pagePoems.map(SyncPoemRecord.fromJson).toList(),
      templates: pageTemplates.map(SyncTemplateRecord.fromJson).toList(),
      prefs: prefs != null ? SyncPrefsRecord.fromJson(prefs) : null,
      nextCursor: nextCursor,
      hasMore: hasMore,
      serverSeq: serverSeq,
      backupSettings: backupSettings,
    );
  }

  @override
  Future<SyncPushResponse> pushChanges({
    List<SyncPoemPushItem> poems = const [],
    List<SyncTemplatePushItem> templates = const [],
    SyncPrefsPushItem? prefs,
  }) async {
    if (pushError != null) throw pushError!;
    pushCalls.add((poems: poems, templates: templates, prefs: prefs));

    final accepted = <SyncAcceptedItem>[];
    final conflicts = <SyncConflictItem>[];

    for (final p in poems) {
      final syncId = p.syncId;
      final baseVersion = p.baseVersion;
      if (purgedPoemSyncIds.contains(syncId)) {
        if (baseVersion > 0) {
          conflicts.add(
            const SyncConflictItem(entityType: 'poem', syncId: '', status: 'purged').copyWithSyncId(syncId),
          );
          continue;
        }
        purgedPoemSyncIds.remove(syncId);
      }
      final existing = serverPoems[syncId];
      if (existing != null && existing['version'] != baseVersion) {
        conflicts.add(
          SyncConflictItem(entityType: 'poem', syncId: syncId, serverRecord: Map<String, dynamic>.from(existing)),
        );
        continue;
      }
      serverSeq++;
      final nextVersion = ((existing?['version'] as int?) ?? 0) + 1;
      serverPoems[syncId] = {...p.toJson(), 'version': nextVersion, 'syncSeq': serverSeq};
      accepted.add(SyncAcceptedItem(entityType: 'poem', syncId: syncId, version: nextVersion, syncSeq: serverSeq));
    }

    for (final t in templates) {
      final syncId = t.syncId;
      final baseVersion = t.baseVersion;
      if (purgedTemplateSyncIds.contains(syncId)) {
        if (baseVersion > 0) {
          conflicts.add(SyncConflictItem(entityType: 'template', syncId: syncId, status: 'purged'));
          continue;
        }
        purgedTemplateSyncIds.remove(syncId);
      }
      final existing = serverTemplates[syncId];
      if (existing != null && existing['version'] != baseVersion) {
        conflicts.add(
          SyncConflictItem(entityType: 'template', syncId: syncId, serverRecord: Map<String, dynamic>.from(existing)),
        );
        continue;
      }
      serverSeq++;
      final nextVersion = ((existing?['version'] as int?) ?? 0) + 1;
      serverTemplates[syncId] = {...t.toJson(), 'version': nextVersion, 'syncSeq': serverSeq};
      accepted.add(SyncAcceptedItem(entityType: 'template', syncId: syncId, version: nextVersion, syncSeq: serverSeq));
    }

    if (prefs != null) {
      final baseVersion = prefs.baseVersion;
      if (serverPrefs != null && serverPrefs!['version'] != baseVersion) {
        conflicts.add(
          SyncConflictItem(entityType: 'prefs', syncId: 'prefs', serverRecord: Map<String, dynamic>.from(serverPrefs!)),
        );
      } else {
        serverSeq++;
        final nextVersion = ((serverPrefs?['version'] as int?) ?? 0) + 1;
        serverPrefs = {...prefs.toJson(), 'version': nextVersion, 'syncSeq': serverSeq};
        accepted.add(SyncAcceptedItem(entityType: 'prefs', syncId: 'prefs', version: nextVersion, syncSeq: serverSeq));
      }
    }

    if (onBeforePushResponse != null) {
      await onBeforePushResponse!();
    }

    return SyncPushResponse(accepted: accepted, conflicts: conflicts, serverSeq: serverSeq);
  }

  @override
  Future<void> uploadAsset({
    required String assetId,
    required Uint8List bytes,
    required String contentType,
    String kind = 'template_bg',
  }) async {
    uploadAssetCount++;
    uploadedAssetIds.add(assetId);
    uploadedAssetContentTypes.add(contentType);
    uploadedAssetKinds.add(kind);
    assetStore[assetId] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List> downloadAsset(String assetId) async {
    downloadAssetCount++;
    final bytes = assetStore[assetId];
    if (bytes == null) {
      throw const SyncApiException(statusCode: 404, code: 'NOT_FOUND', message: 'Missing');
    }
    return Uint8List.fromList(bytes);
  }
}

extension on SyncConflictItem {
  SyncConflictItem copyWithSyncId(String id) =>
      SyncConflictItem(entityType: entityType, syncId: id, serverRecord: serverRecord, status: status);
}

class FakeApiClient extends ApiClient {
  FakeApiClient(this._fake) : super(tokenStore: InMemoryTokenStore());

  final FakeSyncService _fake;

  @override
  Future<bool> hasSession() async => _fake.signedIn;

  @override
  Future<void> clearTokens() async {
    _fake.clearTokensCalls++;
    _fake.signedIn = false;
  }
}

class FakeDeviceService extends DeviceService {
  FakeDeviceService(this._fake);

  final FakeSyncService _fake;

  @override
  Future<String> getOrCreateDeviceId() async => _fake.deviceId;

  @override
  Future<SyncDevicesResult> listDevices() async {
    if (_fake.listDevicesError != null) throw _fake.listDevicesError!;
    if (_fake.throwOnListDevices) throw Exception('Offline');
    return SyncDevicesResult(devices: List.of(_fake.devices), backupSettings: _fake.backupSettings);
  }

  @override
  Future<void> revokeDevice(String deviceId) async {
    if (_fake.revokeDeviceError != null) throw _fake.revokeDeviceError!;
    _fake.revokedDeviceIds.add(deviceId);
    _fake.devices.removeWhere((d) => d.id == deviceId);
  }
}
