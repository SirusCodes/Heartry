import 'package:google_sign_in/google_sign_in.dart';
import 'package:heartry/models/sync_model/sync_models.dart';
import 'package:heartry/services/auth_service.dart';

import 'fake_sync_service.dart';

class FakeAuthService extends AuthService {
  FakeAuthService(this.fakeApi, {super.googleIdTokenProvider}) : super(deviceService: fakeApi.deviceService);

  final FakeSyncService fakeApi;

  String userId = 'u1';
  String email = 'alice@example.com';
  String displayName = 'Alice';
  String linkedEmail = 'alice.alt@example.com';

  SignInResult? Function()? onSignIn;
  Object? signInError;
  Object? getMeError;
  Object? linkAccountError;
  Object? unlinkAccountError;
  Object? drivePermissionError;
  Object? deleteAccountError;

  int signInCalls = 0;
  int commitLoginTokensCalls = 0;
  int abortPendingLoginCalls = 0;
  int signOutCalls = 0;
  int getMeCalls = 0;
  int linkCalls = 0;
  int unlinkCalls = 0;
  int drivePermissionCalls = 0;
  int deleteAccountCalls = 0;
  int clearLocalAuthStateCalls = 0;
  final List<String> unlinkedAccountIds = [];

  @override
  Future<SignInResult?> signIn({
    String provider = 'google',
    DeviceInfoRecord? deviceInfo,
    bool persistTokens = true,
  }) async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    if (onSignIn != null) {
      final result = onSignIn!();
      if (result != null && persistTokens) fakeApi.signedIn = true;
      return result;
    }
    if (persistTokens) {
      fakeApi.signedIn = true;
    }
    final now = DateTime.now().toUtc();
    if (fakeApi.accounts.isEmpty) {
      fakeApi.accounts.add(SyncAuthAccount(id: 'acc-1', provider: provider, email: email, createdAt: now));
    }
    final device = fakeApi.devices.isNotEmpty
        ? fakeApi.devices.first
        : SyncDevice(
            id: fakeApi.deviceId,
            name: deviceInfo?.name ?? 'Pixel 8',
            platform: deviceInfo?.platform ?? 'android',
            lastSyncedSeq: 0,
            lastSeenAt: now,
          );
    return (
      account: null,
      syncResult: SyncLoginResult(
        accessToken: 'acc',
        refreshToken: 'ref',
        expiresIn: 900,
        user: SyncUser(id: userId, primaryEmail: email, displayName: displayName),
        device: device,
        backupSettings: fakeApi.backupSettings,
      ),
    );
  }

  @override
  Future<void> commitLoginTokens(SyncLoginResult result) async {
    commitLoginTokensCalls++;
    fakeApi.signedIn = true;
  }

  @override
  Future<void> abortPendingLogin(String accessToken) async {
    abortPendingLoginCalls++;
  }

  @override
  Future<void> clearTokens() async {
    fakeApi.clearTokensCalls++;
    fakeApi.signedIn = false;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalls++;
    if (deleteAccountError != null) throw deleteAccountError!;
  }

  @override
  Future<void> clearLocalAuthState() async {
    clearLocalAuthStateCalls++;
    await clearTokens();
    await clearLastSignedInUser();
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    await clearTokens();
  }

  @override
  Future<SyncMeResult> getMe() async {
    getMeCalls++;
    if (getMeError != null) throw getMeError!;
    final now = DateTime.now().toUtc();
    final device = fakeApi.devices.isNotEmpty
        ? fakeApi.devices.first
        : SyncDevice(id: fakeApi.deviceId, name: 'Pixel 8', platform: 'android', lastSyncedSeq: 0, lastSeenAt: now);
    return SyncMeResult(
      user: SyncUser(id: userId, primaryEmail: email, displayName: displayName),
      authAccounts: fakeApi.accounts.isNotEmpty
          ? List.of(fakeApi.accounts)
          : [SyncAuthAccount(id: 'acc-1', provider: 'google', email: email, createdAt: now)],
      device: device,
      backupSettings: fakeApi.backupSettings,
    );
  }

  @override
  Future<SyncAuthAccount?> linkSyncAccount({required String provider}) async {
    linkCalls++;
    if (linkAccountError != null) throw linkAccountError!;
    final acc = SyncAuthAccount(
      id: 'acc-${fakeApi.accounts.length + 1}',
      provider: provider,
      email: linkedEmail,
      createdAt: DateTime.now().toUtc(),
    );
    fakeApi.accounts.add(acc);
    return acc;
  }

  @override
  Future<void> unlinkSyncAccount(String accountId) async {
    unlinkCalls++;
    if (unlinkAccountError != null) throw unlinkAccountError!;
    unlinkedAccountIds.add(accountId);
    fakeApi.accounts.removeWhere((a) => a.id == accountId);
  }

  @override
  Future<GoogleSignInAccount?> requestDriveBackupPermission() async {
    drivePermissionCalls++;
    if (drivePermissionError != null) throw drivePermissionError!;
    return null;
  }
}
