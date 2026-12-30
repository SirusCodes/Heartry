import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:googleapis/drive/v3.dart';
import 'package:http/http.dart' as http;

import '../init_get_it.dart';
import '../services/sync_service.dart';

final tokenManagerProvider = Provider<TokenManager>(
  (_) => locator.isRegistered<TokenManager>() ? locator<TokenManager>() : TokenManager(),
);

class TokenManager {
  TokenManager({String? baseUrl, this._httpClient}) : _uri = Uri.parse(baseUrl ?? defaultSyncBaseUrl);

  static const storage = FlutterSecureStorage();
  static const Duration _timeout = Duration(seconds: 20);

  static const String _accessTokenKey = "accessToken", _refreshToken = "refreshToken", _expireDate = "expireDate";

  final Uri _uri;
  final http.Client? _httpClient;
  Completer<String>? _refreshLock;

  Uri _buildUri(String path) {
    final basePath = _uri.path.endsWith('/') ? _uri.path.substring(0, _uri.path.length - 1) : _uri.path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return _uri.replace(path: '$basePath$cleanPath');
  }

  Future<http.Response> _post(Uri uri, {required Map<String, dynamic> body}) {
    final headers = {'Content-Type': 'application/json'};
    final encoded = jsonEncode(body);
    final future = _httpClient != null
        ? _httpClient.post(uri, headers: headers, body: encoded)
        : http.post(uri, headers: headers, body: encoded);
    return future.timeout(_timeout);
  }

  Future<String> getAccessToken() async {
    final expired = await _isTokenExpired();
    if (!expired) {
      final accessToken = await storage.read(key: _accessTokenKey);
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Access token is null');
      }

      return accessToken;
    }

    return _getAccessTokenFromRefreshToken();
  }

  Future<void> getAndSaveTokensFromAuthCode(String serverAuthCode) async {
    final response = await _post(_buildUri('/api/oauth'), body: {'code': serverAuthCode});

    if (response.statusCode != 200) {
      throw Exception('Failed to get tokens from auth code (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid OAuth token response');
    }

    final accessToken = decoded['access_token'];
    final expiresIn = decoded['expires_in'];
    final scope = decoded['scope']?.toString() ?? '';

    if (accessToken is! String || accessToken.isEmpty) {
      throw Exception('Missing access token in OAuth response');
    }
    if (expiresIn is! num) {
      throw Exception('Missing expires_in in OAuth response');
    }
    if (!scope.contains(DriveApi.driveAppdataScope)) {
      throw Exception('Invalid scope');
    }

    final expireDate = DateTime.now().toUtc().add(Duration(seconds: expiresIn.toInt()));
    final rawRefresh = decoded['refresh_token'];
    final refreshToken = (rawRefresh is String && rawRefresh.isNotEmpty)
        ? rawRefresh
        : await storage.read(key: _refreshToken);

    if (refreshToken == null || refreshToken.isEmpty) {
      throw Exception(
        'Refresh token was not provided by Google. '
        'Resetting connection—please tap "Continue with Google" again.',
      );
    }

    await _saveTokensAndExpireDate(refreshToken: refreshToken, accessToken: accessToken, expireDate: expireDate);
  }

  Future<void> clearTokens() {
    return Future.wait([
      storage.delete(key: _refreshToken),
      storage.delete(key: _accessTokenKey),
      storage.delete(key: _expireDate),
    ]);
  }

  Future<bool> hasRefreshToken() {
    return storage.read(key: _refreshToken).then((value) => value != null && value.isNotEmpty).catchError((_) => false);
  }

  Future<bool> _isTokenExpired() async {
    final expireDateString = await storage.read(key: _expireDate);
    if (expireDateString == null || expireDateString.isEmpty) return true;

    final expireDate = DateTime.tryParse(expireDateString)?.toUtc();
    if (expireDate == null) return true;
    return expireDate.isBefore(DateTime.now().toUtc());
  }

  Future<String> _getAccessTokenFromRefreshToken() async {
    final existingLock = _refreshLock;
    if (existingLock != null) {
      return existingLock.future;
    }

    final completer = Completer<String>();
    _refreshLock = completer;

    try {
      final refreshToken = await storage.read(key: _refreshToken);
      if (refreshToken == null || refreshToken.isEmpty) {
        throw Exception('Not signed in to Google. Please sign in to access backups.');
      }

      final response = await _post(_buildUri('/api/refresh_token'), body: {'refresh_token': refreshToken});

      if (response.statusCode != 200) {
        throw Exception('Failed to get access token from refresh token (${response.statusCode})');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid refresh token response');
      }

      final accessToken = decoded['access_token'];
      final expiresIn = decoded['expires_in'];
      final scope = decoded['scope']?.toString() ?? '';

      if (accessToken is! String || accessToken.isEmpty) {
        throw Exception('Missing access token in refresh response');
      }
      if (expiresIn is! num) {
        throw Exception('Missing expires_in in refresh response');
      }
      if (!scope.contains(DriveApi.driveAppdataScope)) {
        throw Exception('Invalid scope: $scope');
      }

      final expireDate = DateTime.now().toUtc().add(Duration(seconds: expiresIn.toInt()));
      await updateAccessToken(accessToken: accessToken, expireDate: expireDate);

      completer.complete(accessToken);
      return accessToken;
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _refreshLock = null;
    }
  }

  Future<void> _saveTokensAndExpireDate({
    required String refreshToken,
    required String accessToken,
    required DateTime expireDate,
  }) async {
    await Future.wait([
      storage.write(key: _refreshToken, value: refreshToken),
      storage.write(key: _accessTokenKey, value: accessToken),
      storage.write(key: _expireDate, value: expireDate.toUtc().toIso8601String()),
    ]);
  }

  Future<void> updateAccessToken({required String accessToken, required DateTime expireDate}) async {
    await Future.wait([
      storage.write(key: _accessTokenKey, value: accessToken),
      storage.write(key: _expireDate, value: expireDate.toUtc().toIso8601String()),
    ]);
  }
}
