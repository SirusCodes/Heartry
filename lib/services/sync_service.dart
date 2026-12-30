import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/sync_model/sync_models.dart';
import 'api_client.dart';

const String defaultSyncBaseUrl = String.fromEnvironment(
  'SYNC_BASE_URL',
  defaultValue: 'https://api.heartry.darshanrander.com',
);

class SyncApiException extends ApiException {
  const SyncApiException({required super.statusCode, required super.code, required super.message});

  factory SyncApiException.fromApiException(ApiException e) =>
      SyncApiException(statusCode: e.statusCode, code: e.code, message: e.message);

  @override
  String toString() => 'SyncApiException($statusCode, $code): $message';
}

class SyncService {
  SyncService({String? baseUrl, http.Client? httpClient, ApiClient? apiClient, TokenStore? tokenStore})
    : baseUrl = baseUrl ?? defaultSyncBaseUrl,
      _apiClient =
          apiClient ??
          ApiClient(
            baseUrl: baseUrl ?? defaultSyncBaseUrl,
            httpClient: httpClient,
            tokenStore: tokenStore ?? const SecureTokenStore(),
            defaultTimeout: defaultTimeout,
          );

  static const Duration defaultTimeout = Duration(seconds: 20);
  static const Duration assetTimeout = Duration(seconds: 60);

  final String baseUrl;
  final ApiClient _apiClient;

  void close() => _apiClient.close();

  Future<SyncBackupSettings> updateBackupSettings({
    bool? cloudSyncEnabled,
    bool? driveBackupEnabled,
    String? backupDeviceId,
    bool updateBackupDeviceId = false,
  }) async {
    final request = UpdateBackupSettingsRequest(
      cloudSyncEnabled: cloudSyncEnabled,
      driveBackupEnabled: driveBackupEnabled,
      backupDeviceId: backupDeviceId,
      updateBackupDeviceId: updateBackupDeviceId,
    );
    final res = await _apiClient.patch(
      _apiClient.buildUri('/api/v1/backup-settings'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );
    return SyncBackupSettingsResponse.fromJson(_apiClient.decodeJsonResponse(res)).backupSettings;
  }

  Future<SyncPushResponse> pushChanges({
    List<SyncPoemPushItem> poems = const [],
    List<SyncTemplatePushItem> templates = const [],
    SyncPrefsPushItem? prefs,
  }) async {
    final request = SyncPushRequest(poems: poems, templates: templates, prefs: prefs);
    final res = await _apiClient.post(
      _apiClient.buildUri('/api/v1/sync/push'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );
    return SyncPushResponse.fromJson(_apiClient.decodeJsonResponse(res));
  }

  Future<SyncPullResponse> pullChanges({required int cursor, int limit = 50, bool reset = false}) async {
    final query = <String, String>{'cursor': cursor.toString(), 'limit': limit.toString(), if (reset) 'reset': '1'};
    final res = await _apiClient.get(_apiClient.buildUri('/api/v1/sync/pull', query));
    return SyncPullResponse.fromJson(_apiClient.decodeJsonResponse(res));
  }

  Future<void> uploadAsset({
    required String assetId,
    required Uint8List bytes,
    required String contentType,
    String kind = 'template_bg',
  }) async {
    final encodedId = Uri.encodeComponent(assetId);
    final res = await _apiClient.put(
      _apiClient.buildUri('/api/v1/assets/$encodedId'),
      headers: {'Content-Type': contentType, 'X-Asset-Kind': kind},
      body: bytes,
      timeout: assetTimeout,
    );
    _apiClient.decodeJsonResponse(res);
  }

  Future<Uint8List> downloadAsset(String assetId) async {
    final encodedId = Uri.encodeComponent(assetId);
    final res = await _apiClient.get(_apiClient.buildUri('/api/v1/assets/$encodedId'), timeout: assetTimeout);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes;
    }
    throw SyncApiException.fromApiException(_apiClient.toApiException(res));
  }
}
