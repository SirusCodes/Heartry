// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:heartry/cubits/auth/auth_cubit.dart';
import 'package:heartry/cubits/auth/auth_state.dart';
import 'package:heartry/services/api_client.dart';
import 'package:heartry/services/auth_service.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_auth_service.dart';
import 'helpers/fake_sync_service.dart';
import 'helpers/sync_test_fixtures.dart';

class _MockGoogleSignInPlatform extends Fake with MockPlatformInterfaceMixin implements GoogleSignInPlatform {
  @override
  Stream<AuthenticationEvent>? get authenticationEvents => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initWithParams || invocation.memberName == #init) {
      return Future<void>.value();
    }
    if (invocation.memberName == #attemptLightweightAuthentication) {
      return Future<Object?>.value(null);
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleSignInPlatform.instance = _MockGoogleSignInPlatform();
  });

  group('AuthService & AuthCubit unauthenticated behavior', () {
    test('AuthService reports no session when token store is empty', () async {
      final apiClient = ApiClient(tokenStore: InMemoryTokenStore());
      final authService = AuthService(
        apiClient: apiClient,
        googleIdTokenProvider: () async => null,
      );

      expect(await apiClient.hasSession(), isFalse);
      final result = await authService.signIn();
      expect(result, isNull);
    });

    test('AuthCubit emits Unauthenticated when no session exists on init', () async {
      final harness = await SyncTestHarness.create(prefix: 'heartry_auth_test_', api: FakeSyncService(signedIn: false));
      addTearDown(harness.dispose);

      final cubit = AuthCubit(
        apiClient: harness.api.apiClient,
        authService: FakeAuthService(harness.api),
        deviceService: harness.api.deviceService,
      );
      addTearDown(cubit.close);

      await cubit.init();
      expect(cubit.state, const AuthUnauthenticated());
    });
  });
}
