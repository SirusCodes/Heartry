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
    return AuthCubit(
      apiClient: harness.api.apiClient,
      authService: authService,
      deviceService: harness.api.deviceService,
      syncEngine: harness.engine,
    );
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
      expect((await authService.getLastSignedInUser())?.id, 'u1');
    });

    test('deleteAccount deletes server account, clears auth, keeps local data, and resets sync metadata', () async {
      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      final poemId = await harness.db.insertPoem(
        buildPoem(
          title: 'Local Keep',
          syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa99',
          serverVersion: 5,
          isDirty: false,
        ),
      );
      await harness.db.setSyncStateValue(SyncPrefKeys.cursorKey, '12');

      final deleted = await cubit.deleteAccount();

      expect(deleted, isTrue);
      expect(authService.deleteAccountCalls, 1);
      expect(authService.clearLocalAuthStateCalls, 1);
      expect(cubit.state, const AuthUnauthenticated());
      expect(await authService.getLastSignedInUser(), isNull);
      expect(await harness.db.getSyncStateValue(SyncPrefKeys.cursorKey), isNull);

      final poem = (await harness.db.getPoemById(poemId))!;
      expect(poem.title, 'Local Keep');
      expect(poem.serverVersion, 0);
      expect(poem.isDirty, isTrue);
    });

    test('deleteAccount restores authenticated state and keeps sync state on server failure', () async {
      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      await harness.db.setSyncStateValue(SyncPrefKeys.cursorKey, '12');
      authService.deleteAccountError = const SyncApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Server failed',
      );

      final states = <AuthState>[];
      final sub = cubit.stream.listen(states.add);
      addTearDown(sub.cancel);

      final deleted = await cubit.deleteAccount();
      await Future<void>.delayed(Duration.zero);

      expect(deleted, isFalse);
      expect(authService.deleteAccountCalls, 1);
      expect(authService.clearLocalAuthStateCalls, 0);
      expect(states.any((s) => s is AuthError), isTrue);
      expect(cubit.state, isA<AuthAuthenticated>());
      expect(await harness.db.getSyncStateValue(SyncPrefKeys.cursorKey), '12');
    });

    test('Case 1 same account sign-in commits tokens without AuthAccountSwitchRequired', () async {
      final cubit = buildAuthCubit();
      addTearDown(cubit.close);

      await cubit.signIn();
      await cubit.signOut();

      await cubit.signIn();
      expect(cubit.state, isA<AuthAuthenticated>());
      expect(authService.commitLoginTokensCalls, 2);
    });

    test(
      'Case 2 different account emits AuthAccountSwitchRequired, cancel preserves data, confirm clears data',
      () async {
        final cubit = buildAuthCubit();
        addTearDown(cubit.close);

        await cubit.signIn();
        await harness.db.insertPoem(buildPoem(title: 'Unsynced Poem', isDirty: true));
        await harness.db.insertTemplate(
          const TemplateModel(name: 'Unsynced Template', data: '{}', isDefault: false, serverVersion: 0, isDirty: true),
        );
        await cubit.signOut();

        // Switch to user u2
        authService.userId = 'u2';
        authService.email = 'bob@example.com';
        authService.displayName = 'Bob';

        await cubit.signIn();
        expect(cubit.state, isA<AuthAccountSwitchRequired>());
        final switchState = cubit.state as AuthAccountSwitchRequired;
        expect(switchState.previousUser.id, 'u1');
        expect(switchState.pendingResult.user.id, 'u2');
        expect(switchState.unsyncedPoemTitles, ['Unsynced Poem']);
        expect(switchState.unsyncedTemplateTitles, ['Unsynced Template']);
        expect(authService.commitLoginTokensCalls, 1); // Not committed yet!

        // Cancel preserves local data and previous user
        await cubit.cancelAccountSwitch();
        expect(cubit.state, const AuthUnauthenticated());
        expect(authService.abortPendingLoginCalls, 1);
        expect((await harness.db.getPoems()).map((p) => p.title), ['Unsynced Poem']);
        expect((await authService.getLastSignedInUser())?.id, 'u1');

        // Try again and confirm switch
        await cubit.signIn();
        expect(cubit.state, isA<AuthAccountSwitchRequired>());
        await cubit.confirmAccountSwitch();
        expect(cubit.state, isA<AuthAuthenticated>());
        expect(authService.commitLoginTokensCalls, 2);
        expect(await harness.db.getPoems(), isEmpty);
        expect((await authService.getLastSignedInUser())?.id, 'u2');
      },
    );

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

      // Revoke current device disables sync and triggers signOut
      await harness.engine.setSyncEnabled(true);
      await cubit.revokeDevice(authed.currentDeviceId);
      expect(await harness.engine.isSyncEnabled(), isFalse);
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

    test(
      'resolveConflict emits SyncEngineError on missing conflict and preserves error state from watchConflicts',
      () async {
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
      },
    );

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
