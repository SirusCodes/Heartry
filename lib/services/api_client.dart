import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/sync_model/sync_models.dart';

class ApiException implements Exception {
  const ApiException({required this.statusCode, required this.code, required this.message});

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

class RateLimitException extends ApiException {
  const RateLimitException({
    required super.message,
    required this.retryAfter,
    super.code = 'RATE_LIMITED',
  }) : super(statusCode: 429);

  final Duration retryAfter;

  @override
  String toString() => 'RateLimitException(429, $code, retryAfter: ${retryAfter.inSeconds}s): $message';
}

abstract interface class TokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Reusable wrapper around [http.Client] with base URL resolution,
/// default headers, timeouts, JSON helpers, optional authentication
/// (defaulting to authenticated) with automatic token refresh, and
/// standardized error decoding.
class ApiClient {
  ApiClient({
    this.baseUrl,
    http.Client? httpClient,
    TokenStore? tokenStore,
    this.refreshPath = '/api/v1/auth/refresh',
    this.accessTokenKey = defaultAccessTokenKey,
    this.refreshTokenKey = defaultRefreshTokenKey,
    this.accessExpiresAtKey = defaultAccessExpiresAtKey,
    this.defaultTimeout = const Duration(seconds: 20),
    this.defaultHeaders = const {},
    this.maxRateLimitWait = const Duration(seconds: 60),
    this.maxRateLimitRetries = 1,
    this.defaultRetryAfter = const Duration(seconds: 60),
    this.rateLimitReleaseSpacing = const Duration(milliseconds: 500),
    this.rateLimitMaxJitter = const Duration(milliseconds: 500),
    Future<void> Function(Duration duration)? delay,
    DateTime Function()? clock,
    Random? random,
  }) : _httpClient = httpClient ?? http.Client(),
       _tokenStore = tokenStore ?? const SecureTokenStore(),
       _delay = delay ?? Future<void>.delayed,
       _clock = clock ?? _utcNow,
       _random = random ?? Random();

  static DateTime _utcNow() => DateTime.now().toUtc();

  static const String defaultAccessTokenKey = 'heartryAccessToken';
  static const String defaultRefreshTokenKey = 'heartryRefreshToken';
  static const String defaultAccessExpiresAtKey = 'heartryAccessExpiresAt';

  final String? baseUrl;
  final http.Client _httpClient;
  final TokenStore _tokenStore;
  final String refreshPath;
  final String accessTokenKey;
  final String refreshTokenKey;
  final String accessExpiresAtKey;
  final Duration defaultTimeout;
  final Map<String, String> defaultHeaders;
  final Duration maxRateLimitWait;
  final int maxRateLimitRetries;
  final Duration defaultRetryAfter;
  final Duration rateLimitReleaseSpacing;
  final Duration rateLimitMaxJitter;
  final Future<void> Function(Duration duration) _delay;
  final DateTime Function() _clock;
  final Random _random;

  Completer<void>? _refreshLock;
  String? _refreshingFailedToken;
  int _sessionGeneration = 0;
  DateTime? _rateLimitedUntil;
  DateTime? _nextCooldownRelease;

  TokenStore get tokenStore => _tokenStore;

  void close() => _httpClient.close();

  Future<bool> hasSession() async {
    final refresh = await _tokenStore.read(refreshTokenKey);
    return refresh != null && refresh.isNotEmpty;
  }

  Future<void> clearTokens() async {
    _sessionGeneration++;
    await Future.wait([
      _tokenStore.delete(accessTokenKey),
      _tokenStore.delete(refreshTokenKey),
      _tokenStore.delete(accessExpiresAtKey),
    ]);
  }

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    required int expiresInSeconds,
  }) async {
    _sessionGeneration++;
    final expiresAt = DateTime.now().toUtc().add(Duration(seconds: expiresInSeconds)).toIso8601String();
    await Future.wait([
      _tokenStore.write(accessTokenKey, accessToken),
      _tokenStore.write(refreshTokenKey, refreshToken),
      _tokenStore.write(accessExpiresAtKey, expiresAt),
    ]);
  }

  Uri buildUri(String path, [Map<String, String>? query]) {
    final base = baseUrl;
    if (base == null || base.isEmpty) {
      final parsed = Uri.parse(path);
      return query != null ? parsed.replace(queryParameters: query) : parsed;
    }
    final parsed = Uri.parse(base);
    final basePath = parsed.path.endsWith('/') ? parsed.path.substring(0, parsed.path.length - 1) : parsed.path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return parsed.replace(path: '$basePath$cleanPath', queryParameters: query);
  }

  Future<http.Response> get(
    Uri uri, {
    Map<String, String>? headers,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) => send('GET', uri, headers: headers, authenticated: authenticated, skipRefresh: skipRefresh, timeout: timeout);

  Future<http.Response> post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) => send(
    'POST',
    uri,
    headers: headers,
    body: body,
    authenticated: authenticated,
    skipRefresh: skipRefresh,
    timeout: timeout,
  );

  Future<http.Response> put(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) => send(
    'PUT',
    uri,
    headers: headers,
    body: body,
    authenticated: authenticated,
    skipRefresh: skipRefresh,
    timeout: timeout,
  );

  Future<http.Response> patch(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) => send(
    'PATCH',
    uri,
    headers: headers,
    body: body,
    authenticated: authenticated,
    skipRefresh: skipRefresh,
    timeout: timeout,
  );

  Future<http.Response> delete(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) => send(
    'DELETE',
    uri,
    headers: headers,
    body: body,
    authenticated: authenticated,
    skipRefresh: skipRefresh,
    timeout: timeout,
  );

  Future<http.Response> send(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) {
    if (authenticated) {
      return _sendAuthenticated(method, uri, headers: headers, body: body, skipRefresh: skipRefresh, timeout: timeout);
    }
    return _dispatch(method, uri, headers: headers, body: body, timeout: timeout);
  }

  Future<Map<String, dynamic>> postJson(
    Uri uri, {
    Map<String, String>? headers,
    required Map<String, dynamic> body,
    bool authenticated = true,
    bool skipRefresh = false,
    Duration? timeout,
  }) async {
    final response = await post(
      uri,
      headers: {'Content-Type': 'application/json', ...?headers},
      body: jsonEncode(body),
      authenticated: authenticated,
      skipRefresh: skipRefresh,
      timeout: timeout,
    );
    return decodeJsonResponse(response);
  }

  Future<http.Response> _dispatch(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    Duration? timeout,
    int rateLimitRetryCount = 0,
  }) async {
    await _waitForRateLimitCooldown();

    final mergedHeaders = <String, String>{...defaultHeaders, ...?headers};
    final effectiveTimeout = timeout ?? defaultTimeout;
    final pendingResponse = switch (method.toUpperCase()) {
      'GET' => _httpClient.get(uri, headers: mergedHeaders),
      'POST' => _httpClient.post(uri, headers: mergedHeaders, body: body),
      'PUT' => _httpClient.put(uri, headers: mergedHeaders, body: body),
      'PATCH' => _httpClient.patch(uri, headers: mergedHeaders, body: body),
      'DELETE' => _httpClient.delete(uri, headers: mergedHeaders, body: body),
      _ => throw UnsupportedError('Unsupported HTTP method: $method'),
    };
    final response = await pendingResponse.timeout(effectiveTimeout);

    if (response.statusCode == 429) {
      final retryAfter = _parseRetryAfter(response);
      final willRetry = rateLimitRetryCount < maxRateLimitRetries && retryAfter <= maxRateLimitWait;
      final retrySlot = _recordRateLimitCooldown(retryAfter, reserveSlot: willRetry);
      if (willRetry && retrySlot != null) {
        final waitDuration = retrySlot.difference(_clock());
        if (waitDuration > Duration.zero) {
          await _delay(waitDuration);
        }
        return _dispatch(
          method,
          uri,
          headers: headers,
          body: body,
          timeout: timeout,
          rateLimitRetryCount: rateLimitRetryCount + 1,
        );
      }
    }

    return response;
  }

  Future<void> _waitForRateLimitCooldown() async {
    while (true) {
      final now = _clock();
      final until = _rateLimitedUntil;
      if (until == null || !until.isAfter(now)) {
        _rateLimitedUntil = null;
        if (_nextCooldownRelease != null && !_nextCooldownRelease!.isAfter(now)) {
          _nextCooldownRelease = null;
        }
        return;
      }

      final baseRemaining = until.difference(now);
      if (baseRemaining > maxRateLimitWait) {
        throw RateLimitException(
          message: 'Rate limited. Please try again in ${baseRemaining.inSeconds} seconds.',
          retryAfter: baseRemaining,
        );
      }

      // Stagger concurrent waiters so they don't all fire at the exact same instant.
      final slot = _claimNextReleaseSlot(until);
      final waitDuration = slot.difference(now);
      if (waitDuration > Duration.zero) {
        await _delay(waitDuration);
      }

      // Loop once more in case another request received a newer 429 while we waited.
      if (_rateLimitedUntil == null || !_rateLimitedUntil!.isAfter(_clock())) {
        return;
      }
    }
  }

  DateTime _claimNextReleaseSlot(DateTime baseUntil) {
    final currentRelease = _nextCooldownRelease;
    final slot = (currentRelease != null && currentRelease.isAfter(baseUntil)) ? currentRelease : baseUntil;
    _nextCooldownRelease = slot.add(rateLimitReleaseSpacing).add(_nextJitter());
    return slot;
  }

  DateTime? _recordRateLimitCooldown(Duration retryAfter, {required bool reserveSlot}) {
    final candidate = _clock().add(retryAfter);
    final currentUntil = _rateLimitedUntil;
    if (currentUntil == null || candidate.isAfter(currentUntil)) {
      _rateLimitedUntil = candidate;
    }
    return reserveSlot ? _claimNextReleaseSlot(_rateLimitedUntil!) : null;
  }

  Duration _nextJitter() {
    final maxMs = rateLimitMaxJitter.inMilliseconds;
    if (maxMs <= 0) return Duration.zero;
    return Duration(milliseconds: _random.nextInt(maxMs + 1));
  }

  Duration _parseRetryAfter(http.Response response) {
    String? headerValue;
    for (final entry in response.headers.entries) {
      if (entry.key.toLowerCase() == 'retry-after') {
        headerValue = entry.value.trim();
        break;
      }
    }
    if (headerValue != null && headerValue.isNotEmpty) {
      final seconds = int.tryParse(headerValue);
      if (seconds != null) {
        return Duration(seconds: seconds < 1 ? 1 : seconds);
      }
      try {
        final date = HttpDate.parse(headerValue).toUtc();
        final diff = date.difference(_clock());
        return diff < const Duration(seconds: 1) ? const Duration(seconds: 1) : diff;
      } catch (_) {}
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final retryAfterVal = decoded['retryAfter'];
        if (retryAfterVal is num) {
          final seconds = retryAfterVal.ceil();
          return Duration(seconds: seconds < 1 ? 1 : seconds);
        }
      }
    } catch (_) {}

    return defaultRetryAfter;
  }

  Future<http.Response> _sendAuthenticated(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
    bool isRetry = false,
    bool skipRefresh = false,
    Duration? timeout,
  }) async {
    final accessToken = skipRefresh ? (await _tokenStore.read(accessTokenKey) ?? '') : await _getValidAccessToken();
    if (skipRefresh && accessToken.isEmpty) {
      throw const ApiException(statusCode: 401, code: 'UNAUTHORIZED', message: 'No access token stored');
    }
    final reqHeaders = <String, String>{...?headers, 'Authorization': 'Bearer $accessToken'};

    final response = await _dispatch(method, uri, headers: reqHeaders, body: body, timeout: timeout);

    if (response.statusCode == 401 && !isRetry && !skipRefresh) {
      if (_refreshLock != null && _refreshingFailedToken == accessToken) {
        await _refreshLock!.future;
      } else {
        await refreshSession(failedWithToken: accessToken);
      }
      return _sendAuthenticated(method, uri, headers: headers, body: body, isRetry: true, timeout: timeout);
    }

    return response;
  }

  Future<void> refreshSession({String? failedWithToken}) async {
    if (_refreshLock != null) {
      return _refreshLock!.future;
    }

    final completer = Completer<void>();
    _refreshLock = completer;
    _refreshingFailedToken = failedWithToken;
    final startGeneration = _sessionGeneration;

    try {
      // If another caller already rotated while this request was in flight, avoid duplicate rotation.
      if (failedWithToken != null) {
        final currentAccess = await _tokenStore.read(accessTokenKey);
        if (currentAccess != null && currentAccess.isNotEmpty && currentAccess != failedWithToken) {
          completer.complete();
          return;
        }
      }

      final refreshToken = await _tokenStore.read(refreshTokenKey);
      if (refreshToken == null || refreshToken.isEmpty) {
        throw const ApiException(statusCode: 401, code: 'UNAUTHORIZED', message: 'No refresh token stored');
      }

      final SyncRefreshResponse refreshResult;
      try {
        final json = await postJson(
          buildUri(refreshPath),
          body: SyncRefreshRequest(refreshToken: refreshToken).toJson(),
          authenticated: false,
        );
        refreshResult = SyncRefreshResponse.fromJson(json);
      } on ApiException catch (e) {
        if (e.statusCode == 401 && _sessionGeneration == startGeneration) {
          await clearTokens();
        }
        rethrow;
      }

      // If sign-out or a fresh login occurred during the in-flight refresh, do not resurrect stale tokens.
      if (_sessionGeneration != startGeneration) {
        throw const ApiException(
          statusCode: 401,
          code: 'SESSION_CHANGED',
          message: 'Session changed while refreshing token',
        );
      }

      final expiresAt = DateTime.now().toUtc().add(Duration(seconds: refreshResult.expiresIn)).toIso8601String();
      await Future.wait([
        _tokenStore.write(accessTokenKey, refreshResult.accessToken),
        _tokenStore.write(refreshTokenKey, refreshResult.refreshToken),
        _tokenStore.write(accessExpiresAtKey, expiresAt),
      ]);
      completer.complete();
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _refreshLock = null;
      _refreshingFailedToken = null;
    }
  }

  Future<String> _getValidAccessToken() async {
    final expiresAtStr = await _tokenStore.read(accessExpiresAtKey);
    final accessToken = await _tokenStore.read(accessTokenKey);
    final isExpired =
        expiresAtStr == null ||
        accessToken == null ||
        DateTime.tryParse(expiresAtStr)?.toUtc().isBefore(DateTime.now().toUtc().add(const Duration(seconds: 30))) !=
            false;

    if (isExpired) {
      await refreshSession();
      final refreshed = await _tokenStore.read(accessTokenKey);
      if (refreshed == null) {
        throw const ApiException(
          statusCode: 401,
          code: 'UNAUTHORIZED',
          message: 'Failed to read refreshed access token',
        );
      }
      return refreshed;
    }
    return accessToken;
  }

  Map<String, dynamic> decodeJsonResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return const {};
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw toApiException(response);
  }

  String sanitizeErrorBody(String body, int statusCode) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return 'Request failed with status $statusCode';
    }
    final lower = trimmed.toLowerCase();
    if (trimmed.startsWith('<') || lower.contains('<!doctype') || lower.contains('<html')) {
      return 'Server returned an unexpected error (HTTP $statusCode)';
    }
    if (trimmed.length > 300) {
      return '${trimmed.substring(0, 300)}...';
    }
    return trimmed;
  }

  ApiException toApiException(http.Response response) {
    final retryAfter = response.statusCode == 429 ? _parseRetryAfter(response) : null;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final code = (decoded['error'] as String?) ?? 'UNKNOWN_ERROR';
        final message = (decoded['message'] as String?) ?? sanitizeErrorBody(response.body, response.statusCode);
        if (response.statusCode == 429 && retryAfter != null) {
          return RateLimitException(code: code, message: message, retryAfter: retryAfter);
        }
        return ApiException(statusCode: response.statusCode, code: code, message: message);
      }
    } catch (_) {}
    if (response.statusCode == 429 && retryAfter != null) {
      return RateLimitException(
        code: 'RATE_LIMITED',
        message: sanitizeErrorBody(response.body, response.statusCode),
        retryAfter: retryAfter,
      );
    }
    return ApiException(
      statusCode: response.statusCode,
      code: 'HTTP_${response.statusCode}',
      message: sanitizeErrorBody(response.body, response.statusCode),
    );
  }
}
