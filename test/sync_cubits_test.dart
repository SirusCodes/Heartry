import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:heartry/cubits/auth/auth_cubit.dart';
import 'package:heartry/cubits/auth/auth_state.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_cubit.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_state.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_cubit.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_state.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/services/sync_service.dart';
import 'package:heartry/services/sync_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_auth_service.dart';
import 'helpers/fake_sync_service.dart';
import 'helpers/sync_test_fixtures.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SyncTestHarness harness;
  late FakeAuthService authService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    harness = await SyncTestHarness.create(
      prefix: 'heartry_cubits_test_',
      api: FakeSyncService(
        signedIn: false,
        devices: [
          buildSyncDevice(id: '11111111-1111-4111-8111-111111111111', name: 'Pixel 8'),
          buildSyncDevice(id: '22222222-2222-4222-8222-222222222222', name: 'Tablet'),
        ],
      ),
    );
    authService = FakeAuthService(harness.api);
  });

  tearDown(() async {
    await harness.dispose();
  });

  AuthCubit buildAuthCubit() {
    return AuthCubit(authService: authService, deviceService: harness.api.deviceService);
  }

  group('AuthCubit', () {
    blocTest<AuthCubit, AuthState>(
      'emits Unauthenticated when no session exists on init',
      build: buildAuthCubit,
      act: (cubit) => cubit.init(),
      expect: () => [const AuthLoading(), const AuthUnauthenticated()],
    );

    blocTest<AuthCubit, AuthState>(
      'emits Authenticated when valid session exists on init',
      setUp: () => harness.api.signedIn = true,
      build: buildAuthCubit,
      act: (cubit) => cubit.init(),
      expect: () => [const AuthLoading(), isA<AuthAuthenticated>()],
    );

    blocTest<AuthCubit, AuthState>(
      'clears tokens and emits Unauthenticated on 401 during init',
      setUp: () {
        harness.api.signedIn = true;
        authService.getMeError = const SyncApiException(statusCode: 401, code: 'UNAUTHORIZED', message: 'Expired');
      },
      build: buildAuthCubit,
      act: (cubit) => cubit.init(),
      expect: () => [const AuthLoading(), const AuthUnauthenticated()],
      verify: (_) {
        expect(harness.api.clearTokensCalls, 1);
      },
    );

    blocTest<AuthCubit, AuthState>(
      'emits AuthError on non-401 error during init',
      setUp: () {
        harness.api.signedIn = true;
        authService.getMeError = const SyncApiException(statusCode: 500, code: 'SERVER_ERROR', message: 'Boom');
      },
      build: buildAuthCubit,
      act: (cubit) => cubit.init(),
      expect: () => [const AuthLoading(), const AuthError('Boom')],
      verify: (_) {
        expect(harness.api.clearTokensCalls, 0);
      },
    );

    blocTest<AuthCubit, AuthState>(
      'signIn emits Unauthenticated on GoogleSignInException canceled',
      setUp: () {
        authService.signInError = const GoogleSignInException(code: GoogleSignInExceptionCode.canceled);
      },
      build: buildAuthCubit,
      act: (cubit) => cubit.signIn(),
      expect: () => [const AuthLoading(), const AuthUnauthenticated()],
    );

    blocTest<AuthCubit, AuthState>(
      'signIn emits AuthError when signIn returns null',
      setUp: () {
        authService.onSignIn = () => null;
      },
      build: buildAuthCubit,
      act: (cubit) => cubit.signIn(),
      expect: () => [const AuthLoading(), isA<AuthError>()],
    );

    test('signOut calls authService.signOut and emits Unauthenticated', () async {
      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      expect(cubit.state, isA<AuthAuthenticated>());

      await cubit.signOut();
      expect(authService.signOutCalls, 1);
      expect(cubit.state, const AuthUnauthenticated());
    });

    test('linkAccount, unlinkAccount, revokeDevice (other & self) work cleanly', () async {
      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      await cubit.linkAccount();
      var authed = cubit.state as AuthAuthenticated;
      expect(authed.accounts, hasLength(2));
      expect(authed.accounts.any((a) => a.email == 'alice.alt@example.com'), isTrue);

      final linkedId = authed.accounts.firstWhere((a) => a.email == 'alice.alt@example.com').id;
      await cubit.unlinkAccount(linkedId);
      authed = cubit.state as AuthAuthenticated;
      expect(authed.accounts, hasLength(1));

      // Revoke other device stays signed in
      await cubit.revokeDevice('22222222-2222-4222-8222-222222222222');
      authed = cubit.state as AuthAuthenticated;
      expect(authed.devices, hasLength(1));

      // Revoke current device triggers signOut
      await cubit.revokeDevice(authed.currentDeviceId);
      expect(cubit.state, const AuthUnauthenticated());
    });

    test('BackupSettingsCubit.update emits BackupSettingsIdle on success and BackupSettingsError on failure while preserving settings', () async {
      final settingsCubit = BackupSettingsCubit(
        api: harness.api,
        syncEngine: harness.engine,
        onEnableWorkmanager: () async {},
        onDisableWorkmanager: () async {},
      );
      addTearDown(settingsCubit.close);

      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      await settingsCubit.update(cloudSyncEnabled: false);
      expect(settingsCubit.state, isA<BackupSettingsIdle>());
      expect(settingsCubit.state.settings.cloudSyncEnabled, isFalse);

      harness.api.updateBackupSettingsError = Exception('503');
      await settingsCubit.update(cloudSyncEnabled: true);
      expect(settingsCubit.state, isA<BackupSettingsError>());
      expect((settingsCubit.state as BackupSettingsError).message, isNotEmpty);
      expect(settingsCubit.state.settings.cloudSyncEnabled, isFalse);
    });

    test('handles closed cubit safely during async init', () async {
      harness.api.signedIn = true;
      final cubit = buildAuthCubit();
      final initFuture = cubit.init();
      await cubit.close();
      await initFuture; // Must not throw StateError: Cannot emit new states after calling close
    });
  });

  group('SyncEngineCubit', () {
    test('transitions syncing -> idle deterministically on syncNow', () async {
      harness.api.signedIn = true;
      await harness.engine.setSyncEnabled(true);
      final cubit = SyncEngineCubit(syncEngine: harness.engine, debounceDuration: const Duration(days: 1))..start();
      addTearDown(cubit.close);

      final states = <SyncEngineState>[];
      final done = Completer<void>();
      final sub = cubit.stream.listen((s) {
        states.add(s);
        if (s is SyncEngineIdle && states.any((st) => st is SyncEngineSyncing) && !done.isCompleted) {
          done.complete();
        }
      });
      addTearDown(sub.cancel);

      await harness.db.insertPoem(buildPoem(title: 'Quick', poem: 'Note'));
      await cubit.syncNow();
      await done.future.timeout(const Duration(seconds: 5));

      expect(states, containsAllInOrder([isA<SyncEngineSyncing>(), isA<SyncEngineIdle>()]));
    });

    test('resolveConflict emits SyncEngineError on missing conflict and preserves error state from watchConflicts', () async {
      final cubit = SyncEngineCubit(syncEngine: harness.engine, debounceDuration: const Duration(days: 1))..start();
      addTearDown(cubit.close);

      await cubit.resolveConflict(99999, ConflictResolution.keepLocal);
      expect(cubit.state, isA<SyncEngineError>());
      expect((cubit.state as SyncEngineError).message, isNotEmpty);

      // Inserting a conflict while in error state should not clobber error status
      final updatedCompleter = Completer<void>();
      final sub = cubit.stream.listen((s) {
        if (s.pendingConflicts.length == 1 && !updatedCompleter.isCompleted) {
          updatedCompleter.complete();
        }
      });
      addTearDown(sub.cancel);

      await harness.db.upsertConflict(
        entityType: SyncEntityTypes.poem,
        syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        localPayloadJson: '{}',
        serverPayloadJson: '{}',
        serverVersion: 1,
      );
      await updatedCompleter.future.timeout(const Duration(seconds: 5));
      expect(cubit.state, isA<SyncEngineError>());
    });

    test('does not fire debounce sync when disabled and resetForSignOut clears state', () async {
      harness.api.signedIn = true;
      final cubit = SyncEngineCubit(syncEngine: harness.engine, debounceDuration: const Duration(milliseconds: 20))
        ..start();
      addTearDown(cubit.close);

      cubit.resetForSignOut();
      expect(cubit.state, isA<SyncEngineDisabled>());
      expect(cubit.state.lastSyncedAt, isNull);
      expect(cubit.state.pendingConflicts, isEmpty);

      cubit.onLocalDataChanged();
      await pumpEventQueue(times: 5);
      expect(harness.api.pushCalls, isEmpty);
    });
  });
}
