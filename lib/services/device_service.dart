import 'dart:async';
import 'dart:io';

import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/sync_model/sync_models.dart';
import 'api_client.dart';
import 'sync_service.dart';

class DeviceService {
  DeviceService({ApiClient? apiClient, TokenStore? tokenStore})
    : _apiClient = apiClient ?? ApiClient(baseUrl: defaultSyncBaseUrl),
      _tokenStore = tokenStore ?? apiClient?.tokenStore ?? const SecureTokenStore();

  static const String deviceIdKey = 'deviceId';
  static const String _deviceIdNamespace = '7f9e3c4a-5b2d-4e8a-9c1f-2d6e8a4b7c01';

  final ApiClient _apiClient;
  final TokenStore _tokenStore;

  Future<String>? _deviceIdFuture;

  Future<String> getOrCreateDeviceId() {
    final inFlight = _deviceIdFuture;
    if (inFlight != null) return inFlight;
    final future = _getOrCreateDeviceIdImpl().whenComplete(() {
      _deviceIdFuture = null;
    });
    _deviceIdFuture = future;
    return future;
  }

  Future<String> _getOrCreateDeviceIdImpl() async {
    final existing = await _tokenStore.read(deviceIdKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final platformSeed = await _readPlatformDeviceSeed();
    final created = platformSeed != null ? const Uuid().v5(_deviceIdNamespace, platformSeed) : const Uuid().v4();
    await _tokenStore.write(deviceIdKey, created);
    return created;
  }

  Future<String?> _readPlatformDeviceSeed() async {
    if (kIsWeb) return null;
    try {
      if (Platform.isAndroid) {
        final androidId = await const AndroidId().getId();
        if (androidId != null && androidId.isNotEmpty) {
          return 'android:$androidId';
        }
      } else if (Platform.isIOS) {
        final iosInfo = await DeviceInfoPlugin().iosInfo;
        final vendorId = iosInfo.identifierForVendor;
        if (vendorId != null && vendorId.isNotEmpty) {
          return 'ios:$vendorId';
        }
      }
    } catch (_) {
      // Fallback to random UUID v4 when platform channel or plugin is unavailable.
    }
    return null;
  }

  Future<SyncDevicesResult> listDevices() async {
    final res = await _apiClient.get(_apiClient.buildUri('/api/v1/devices'));
    return SyncDevicesResult.fromJson(_apiClient.decodeJsonResponse(res));
  }

  Future<void> revokeDevice(String deviceId) async {
    final encodedId = Uri.encodeComponent(deviceId);
    final res = await _apiClient.delete(_apiClient.buildUri('/api/v1/devices/$encodedId'));
    _apiClient.decodeJsonResponse(res);
  }
}
