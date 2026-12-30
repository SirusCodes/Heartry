import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/device_service.dart';
import '../safe_emit_extension.dart';
import 'auth_state.dart';

export '../../services/auth_service.dart' show DeviceInfoRecord, GoogleIdTokenProvider;

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required this._authService, required this._deviceService}) : super(const AuthInitial());

  final AuthService _authService;
  final DeviceService _deviceService;

  Future<void> init() async {
    safeEmit(const AuthLoading());
    try {
      final hasSession = await _authService.hasSession();
      if (isClosed) return;
      if (!hasSession) {
        safeEmit(const AuthUnauthenticated());
        return;
      }
      await _loadAuthenticatedState();
    } on ApiException catch (e) {
      if (isClosed) return;
      if (e.statusCode == 401) {
        await _authService.clearTokens();
        safeEmit(const AuthUnauthenticated());
      } else {
        safeEmit(AuthError(e.message));
      }
    } catch (e) {
      safeEmit(AuthError(e.toString()));
    }
  }

  Future<void> signIn({String provider = 'google'}) async {
    safeEmit(const AuthLoading());
    try {
      final result = await _authService.signIn(provider: provider);
      if (isClosed) return;
      if (result == null) {
        safeEmit(
          const AuthError(
            'Google sign-in did not return an ID token. Check GOOGLE_CLIENT_ID configuration and try again.',
          ),
        );
        return;
      }
      await _loadAuthenticatedState();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        safeEmit(const AuthUnauthenticated());
      } else {
        safeEmit(AuthError(e.toString()));
      }
    } catch (e) {
      safeEmit(AuthError(e.toString()));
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
    } catch (e) {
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
    } catch (e) {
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
    } catch (e) {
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
        await signOut();
        return;
      }
      await _loadAuthenticatedState();
    } catch (e) {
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
    } catch (e) {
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
