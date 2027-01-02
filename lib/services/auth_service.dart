import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../database/database.dart';
import '../init_get_it.dart';
import '../models/sync_model/sync_models.dart';
import '../providers/token_manager.dart';
import 'api_client.dart';
import 'device_service.dart';
import 'sync_service.dart' show defaultSyncBaseUrl;

const List<String> googleSignInScopes = ['email', 'profile'];
const List<String> googleDriveScopes = [DriveApi.driveAppdataScope, 'email', 'profile'];

typedef GoogleIdTokenProvider = Future<String?> Function();

typedef DeviceInfoRecord = ({String name, String platform, String? appVersion});

typedef LastSignedInUser = ({String id, String email, String? displayName});

typedef SignInResult = ({GoogleSignInAccount? account, SyncLoginResult syncResult});

class AuthService {
  AuthService({
    GoogleSignIn? googleSignIn,
    this._tokenManager,
    ApiClient? apiClient,
    DeviceService? deviceService,
    this._database,
    this._googleIdTokenProvider,
  }) : _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
       _apiClient = apiClient ?? ApiClient(baseUrl: defaultSyncBaseUrl) {
    _deviceService = deviceService ?? DeviceService(apiClient: _apiClient);
  }

  final GoogleSignIn _googleSignIn;
  final TokenManager? _tokenManager;
  final ApiClient _apiClient;
  final Database? _database;
  late final DeviceService _deviceService;
  final GoogleIdTokenProvider? _googleIdTokenProvider;

  Database? get _db => _database ?? (locator.isRegistered<Database>() ? locator<Database>() : null);

  bool _initialized = false;

  static Future<DeviceInfoRecord> defaultDeviceInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    String name = 'Heartry Device';
    String platform = 'android';
    if (kIsWeb) {
      platform = 'web';
      name = 'Web Browser';
    } else if (Platform.isAndroid) {
      platform = 'android';
      final info = await DeviceInfoPlugin().androidInfo;
      name = '${info.manufacturer} ${info.model}'.trim();
    } else if (Platform.isIOS) {
      platform = 'ios';
      final info = await DeviceInfoPlugin().iosInfo;
      name = info.name.isNotEmpty ? info.name : info.model;
    } else if (Platform.isMacOS) {
      platform = 'macos';
      try {
        final info = await DeviceInfoPlugin().macOsInfo;
        name = info.computerName.isNotEmpty ? info.computerName : info.model;
      } catch (_) {
        name = 'macOS Device';
      }
    } else if (Platform.isWindows) {
      platform = 'windows';
      try {
        final info = await DeviceInfoPlugin().windowsInfo;
        name = info.computerName.isNotEmpty ? info.computerName : 'Windows Device';
      } catch (_) {
        name = 'Windows Device';
      }
    } else if (Platform.isLinux) {
      platform = 'linux';
      try {
        final info = await DeviceInfoPlugin().linuxInfo;
        name = info.prettyName.isNotEmpty ? info.prettyName : info.name;
      } catch (_) {
        name = 'Linux Device';
      }
    }
    return (name: name, platform: platform, appVersion: packageInfo.version);
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    const serverClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
    await _googleSignIn.initialize(serverClientId: serverClientId.isEmpty ? null : serverClientId);
    _initialized = true;
  }

  Future<GoogleSignInAccount> authenticateGoogle({bool includeDriveScope = false}) async {
    await ensureInitialized();
    final scopes = includeDriveScope ? googleDriveScopes : googleSignInScopes;
    return _googleSignIn.authenticate(scopeHint: scopes);
  }

  Future<GoogleSignInAccount?> attemptLightweightSignIn() async {
    await ensureInitialized();
    return _googleSignIn.attemptLightweightAuthentication();
  }

  Future<void> saveDriveTokensForAccount(GoogleSignInAccount account) async {
    final serverAuth = await account.authorizationClient.authorizeServer(googleDriveScopes);
    if (serverAuth == null) {
      throw Exception('Failed to get server auth');
    }
    await _tokenManager?.getAndSaveTokensFromAuthCode(serverAuth.serverAuthCode);
  }

  Future<GoogleSignInAccount?> requestDriveBackupPermission() async {
    if (_googleIdTokenProvider != null) {
      return null;
    }
    final account = await attemptLightweightSignIn() ?? await authenticateGoogle(includeDriveScope: true);
    await saveDriveTokensForAccount(account);
    return account;
  }

  Future<SignInResult?> signIn({
    String provider = 'google',
    DeviceInfoRecord? deviceInfo,
    bool persistTokens = true,
  }) async {
    GoogleSignInAccount? account;
    String? idToken;
    if (_googleIdTokenProvider != null) {
      idToken = await _googleIdTokenProvider();
    } else {
      account = await authenticateGoogle();
      idToken = account.authentication.idToken;
    }

    if (idToken == null || idToken.isEmpty) {
      return null;
    }

    final resolvedDeviceInfo = deviceInfo ?? await defaultDeviceInfo();
    final syncResult = await _loginBackend(
      provider: provider,
      idToken: idToken,
      deviceInfo: resolvedDeviceInfo,
      persistTokens: persistTokens,
    );

    return (account: account, syncResult: syncResult);
  }

  Future<void> commitLoginTokens(SyncLoginResult result) => _apiClient.saveTokens(
    accessToken: result.accessToken,
    refreshToken: result.refreshToken,
    expiresInSeconds: result.expiresIn,
  );

  Future<void> abortPendingLogin(String accessToken) async {
    try {
      await _apiClient.post(
        _apiClient.buildUri('/api/v1/auth/logout'),
        headers: {'Authorization': 'Bearer $accessToken'},
        authenticated: false,
        skipRefresh: true,
        timeout: const Duration(seconds: 5),
      );
    } catch (_) {
      // Best-effort server logout for cancelled account switch.
    }
    if (_googleIdTokenProvider == null) {
      try {
        await ensureInitialized();
        await _googleSignIn.disconnect();
      } catch (_) {}
    }
  }

  Future<SyncLoginResult> _loginBackend({
    required String provider,
    required String idToken,
    required DeviceInfoRecord deviceInfo,
    bool persistTokens = true,
  }) async {
    final deviceId = await _deviceService.getOrCreateDeviceId();
    final request = SyncLoginRequest(
      idToken: idToken,
      device: SyncDeviceInput(
        id: deviceId,
        name: deviceInfo.name,
        platform: deviceInfo.platform,
        appVersion: deviceInfo.appVersion,
      ),
    );
    final json = await _apiClient.postJson(
      _apiClient.buildUri('/api/v1/auth/login', {'provider': provider}),
      body: request.toJson(),
      authenticated: false,
    );
    final result = SyncLoginResult.fromJson(json);
    if (persistTokens) {
      await commitLoginTokens(result);
    }
    return result;
  }

  Future<SyncMeResult> getMe() async {
    final res = await _apiClient.get(_apiClient.buildUri('/api/v1/auth/me'));
    return SyncMeResult.fromJson(_apiClient.decodeJsonResponse(res));
  }

  Future<List<SyncAuthAccount>> listAccounts() async {
    final res = await _apiClient.get(_apiClient.buildUri('/api/v1/auth/accounts'));
    return SyncAuthAccountsResponse.fromJson(_apiClient.decodeJsonResponse(res)).accounts;
  }

  Future<SyncAuthAccount?> linkSyncAccount({required String provider}) async {
    final idToken = _googleIdTokenProvider != null
        ? await _googleIdTokenProvider()
        : (await authenticateGoogle()).authentication.idToken;
    if (idToken == null || idToken.isEmpty) return null;
    final res = await _apiClient.post(
      _apiClient.buildUri('/api/v1/auth/link', {'provider': provider}),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(SyncLinkAccountRequest(idToken: idToken).toJson()),
    );
    return SyncLinkAccountResponse.fromJson(_apiClient.decodeJsonResponse(res)).account;
  }

  Future<void> unlinkSyncAccount(String accountId) async {
    final encodedId = Uri.encodeComponent(accountId);
    final res = await _apiClient.delete(_apiClient.buildUri('/api/v1/auth/accounts/$encodedId'));
    _apiClient.decodeJsonResponse(res);
  }

  Future<void> clearTokens() => _apiClient.clearTokens();

  Future<LastSignedInUser?> getLastSignedInUser() async {
    final db = _db;
    if (db == null) return null;
    final id = await db.getSyncStateValue(SyncUserKeys.userId);
    final email = await db.getSyncStateValue(SyncUserKeys.email);
    if (id == null || id.isEmpty || email == null || email.isEmpty) {
      return null;
    }
    final displayName = await db.getSyncStateValue(SyncUserKeys.displayName);
    return (id: id, email: email, displayName: (displayName == null || displayName.isEmpty) ? null : displayName);
  }

  Future<void> saveLastSignedInUser(SyncUser user) async {
    final db = _db;
    if (db == null) return;
    await db.setSyncStateValue(SyncUserKeys.userId, user.id);
    await db.setSyncStateValue(SyncUserKeys.email, user.primaryEmail);
    final name = user.displayName;
    if (name != null && name.isNotEmpty) {
      await db.setSyncStateValue(SyncUserKeys.displayName, name);
    } else {
      await db.deleteSyncStateValue(SyncUserKeys.displayName);
    }
  }

  Future<void> clearLastSignedInUser() async {
    final db = _db;
    if (db == null) return;
    await db.deleteSyncStateValue(SyncUserKeys.userId);
    await db.deleteSyncStateValue(SyncUserKeys.email);
    await db.deleteSyncStateValue(SyncUserKeys.displayName);
  }

  Future<void> deleteAccount() async {
    final res = await _apiClient.delete(_apiClient.buildUri('/api/v1/auth/account'));
    _apiClient.decodeJsonResponse(res);
  }

  Future<void> clearLocalAuthState() async {
    await _apiClient.clearTokens();
    await _tokenManager?.clearTokens();
    await clearLastSignedInUser();
    if (_googleIdTokenProvider == null) {
      try {
        await ensureInitialized();
        await _googleSignIn.disconnect();
      } catch (_) {}
    }
  }

  Future<void> signOut() async {
    try {
      await _apiClient.post(
        _apiClient.buildUri('/api/v1/auth/logout'),
        skipRefresh: true,
        timeout: const Duration(seconds: 5),
      );
    } catch (_) {
      // Ignore network/logout errors and still clear local tokens.
    } finally {
      await _apiClient.clearTokens();
    }
    await _tokenManager?.clearTokens();
    if (_googleIdTokenProvider == null) {
      try {
        await ensureInitialized();
        await _googleSignIn.disconnect();
      } catch (_) {}
    }
  }
}
