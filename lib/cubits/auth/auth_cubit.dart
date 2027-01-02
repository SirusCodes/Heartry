import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/device_service.dart';
import '../../services/sync_engine.dart';
import '../../utils/app_logger.dart';
import '../safe_emit_extension.dart';
import 'auth_state.dart';

export '../../services/auth_service.dart' show DeviceInfoRecord, GoogleIdTokenProvider, LastSignedInUser;

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required this._apiClient, required this._authService, required this._deviceService, this._syncEngine})
    : super(const AuthInitial());

  final ApiClient _apiClient;
  final AuthService _authService;
  final DeviceService _deviceService;
  final SyncEngine? _syncEngine;

  Future<void> init() async {
    safeEmit(const AuthLoading());
    try {
      final hasSession = await _apiClient.hasSession();
      if (isClosed) return;
      if (!hasSession) {
        safeEmit(const AuthUnauthenticated());
        return;
      }
      await _loadAuthenticatedState();
    } on ApiException catch (e, st) {
      if (e.statusCode != 401) {
        AppLogger.instance.error('Authentication initialization failed', error: e, stackTrace: st);
      }
      if (isClosed) return;
      if (e.statusCode == 401) {
        await _authService.clearTokens();
        safeEmit(const AuthUnauthenticated());
      } else {
        safeEmit(AuthError(e.message));
      }
    } catch (e, st) {
      AppLogger.instance.error('Authentication initialization failed', error: e, stackTrace: st);
      safeEmit(AuthError(e.toString()));
    }
  }

  Future<void> signIn({String provider = 'google'}) async {
    safeEmit(const AuthLoading());
    try {
      final result = await _authService.signIn(provider: provider, persistTokens: false);
      if (isClosed) return;
      if (result == null) {
        safeEmit(
          const AuthError(
            'Google sign-in did not return an ID token. Check GOOGLE_CLIENT_ID configuration and try again.',
          ),
        );
        return;
      }

      final previousUser = await _authService.getLastSignedInUser();
      if (isClosed) return;

      if (previousUser != null && previousUser.id != result.syncResult.user.id) {
        final summary =
            await _syncEngine?.getUnsyncedSummaryForAccountSwitch() ??
            (poemTitles: const <String>[], templateTitles: const <String>[]);
        if (isClosed) return;
        safeEmit(
          AuthAccountSwitchRequired(
            previousUser: previousUser,
            pendingResult: result.syncResult,
            unsyncedPoemTitles: summary.poemTitles,
            unsyncedTemplateTitles: summary.templateTitles,
          ),
        );
        return;
      }

      await _authService.commitLoginTokens(result.syncResult);
      if (isClosed) return;
      await _authService.saveLastSignedInUser(result.syncResult.user);
      if (isClosed) return;
      await _loadAuthenticatedState();
    } on GoogleSignInException catch (e, st) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        safeEmit(const AuthUnauthenticated());
      } else {
        AppLogger.instance.error('Sign-in failed', error: e, stackTrace: st);
        safeEmit(AuthError(e.toString()));
      }
    } catch (e, st) {
      AppLogger.instance.error('Sign-in failed', error: e, stackTrace: st);
      safeEmit(AuthError(e.toString()));
    }
  }

  Future<void> confirmAccountSwitch() async {
    final current = state;
    if (current is! AuthAccountSwitchRequired) return;
    safeEmit(const AuthLoading());
    try {
      await _syncEngine?.clearLocalDataForAccountSwitch();
      if (isClosed) return;
      await _authService.commitLoginTokens(current.pendingResult);
      if (isClosed) return;
      await _authService.saveLastSignedInUser(current.pendingResult.user);
      if (isClosed) return;
      await _loadAuthenticatedState();
    } catch (e, st) {
      AppLogger.instance.error('Account switch failed', error: e, stackTrace: st);
      if (isClosed) return;
      safeEmit(AuthError(e.toString()));
      safeEmit(const AuthUnauthenticated());
    }
  }

  Future<void> cancelAccountSwitch() async {
    final current = state;
    if (current is! AuthAccountSwitchRequired) return;
    safeEmit(const AuthLoading());
    try {
      await _authService.abortPendingLogin(current.pendingResult.accessToken);
    } finally {
      if (!isClosed) {
        safeEmit(const AuthUnauthenticated());
      }
    }
  }

  Future<bool> deleteAccount() async {
    final previousState = state;
    safeEmit(const AuthLoading());
    try {
      // Delete on the server first so a network/server error leaves the session intact for retry.
      await _authService.deleteAccount();
      if (isClosed) return true;

      await _authService.clearLocalAuthState();
      if (isClosed) return true;

      await _syncEngine?.resetSyncStateKeepLocalData();
      if (isClosed) return true;

      safeEmit(const AuthUnauthenticated());
      return true;
    } catch (e, st) {
      AppLogger.instance.error('Account deletion failed', error: e, stackTrace: st);
      if (!isClosed) {
        safeEmit(AuthError(e.toString()));
        safeEmit(previousState);
      }
      return false;
    }
  }

  Future<void> signOut() async {
    final previousState = state;
    safeEmit(const AuthLoading());
    var didCompleteSignOut = false;
    try {
      await _authService.signOut();
      if (isClosed) return;
      didCompleteSignOut = true;
      safeEmit(const AuthUnauthenticated());
    } catch (e, st) {
      AppLogger.instance.error('Sign-out failed', error: e, stackTrace: st);
      if (!didCompleteSignOut && !isClosed) {
        safeEmit(AuthError(e.toString()));
        safeEmit(previousState);
      }
    } finally {
      if (!didCompleteSignOut && !isClosed && state is AuthLoading) {
        safeEmit(previousState);
      }
    }
  }

  Future<void> linkAccount({String provider = 'google'}) async {
    if (state is! AuthAuthenticated) return;
    try {
      final linked = await _authService.linkSyncAccount(provider: provider);
      if (isClosed || linked == null) return;
      await _loadAuthenticatedState();
    } catch (e, st) {
      AppLogger.instance.error('Account linking failed', error: e, stackTrace: st);
      if (isClosed) return;
      final latest = state;
      safeEmit(AuthError(e.toString()));
      if (latest is AuthAuthenticated) {
        safeEmit(latest);
      }
    }
  }

  Future<void> unlinkAccount(String accountId) async {
    if (state is! AuthAuthenticated) return;
    try {
      await _authService.unlinkSyncAccount(accountId);
      if (isClosed) return;
      await _loadAuthenticatedState();
    } catch (e, st) {
      AppLogger.instance.error('Account unlinking failed', error: e, stackTrace: st);
      if (isClosed) return;
      final latest = state;
      safeEmit(AuthError(e.toString()));
      if (latest is AuthAuthenticated) {
        safeEmit(latest);
      }
    }
  }

  Future<void> revokeDevice(String deviceId) async {
    final current = state;
    if (current is! AuthAuthenticated) return;
    try {
      await _deviceService.revokeDevice(deviceId);
      if (isClosed) return;
      if (deviceId == current.currentDeviceId) {
        await _syncEngine?.setSyncEnabled(false);
        await signOut();
        return;
      }
      await _loadAuthenticatedState();
    } catch (e, st) {
      AppLogger.instance.error('Device revocation failed', error: e, stackTrace: st);
      if (isClosed) return;
      final latest = state;
      safeEmit(AuthError(e.toString()));
      if (latest is AuthAuthenticated) {
        safeEmit(latest);
      }
    }
  }

  Future<void> refresh() async {
    if (state is! AuthAuthenticated) return;
    try {
      await _loadAuthenticatedState();
    } catch (e, st) {
      AppLogger.instance.error('Authentication refresh failed', error: e, stackTrace: st);
      if (isClosed) return;
      final latest = state;
      safeEmit(AuthError(e.toString()));
      if (latest is AuthAuthenticated) {
        safeEmit(latest);
      }
    }
  }

  Future<void> _loadAuthenticatedState() async {
    final me = await _authService.getMe();
    if (isClosed) return;
    final devicesResult = await _deviceService.listDevices();
    if (isClosed) return;
    final deviceId = await _deviceService.getOrCreateDeviceId();
    if (isClosed) return;
    await _authService.saveLastSignedInUser(me.user);
    if (isClosed) return;
    safeEmit(
      AuthAuthenticated(
        user: me.user,
        accounts: me.authAccounts,
        devices: devicesResult.devices,
        currentDeviceId: deviceId,
      ),
    );
  }
}
