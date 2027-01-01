import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:heartry/cubits/auth/auth_cubit.dart';
import 'package:heartry/cubits/auth/auth_state.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_cubit.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_state.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_cubit.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_state.dart';
import 'package:heartry/database/config.dart';
import 'package:heartry/init_get_it.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/models/config_model/config_model.dart';
import 'package:heartry/models/sync_model/sync_models.dart';
import 'package:heartry/providers/restore_manager_provider.dart';
import 'package:heartry/screens/poems_screen/poems_screen.dart';
import 'package:heartry/screens/restore_screen/restore_backups_screen.dart';
import 'package:heartry/screens/sync_setup_screen/sync_setup_screen.dart';
import 'package:heartry/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/l10n_test_wrapper.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService(this._auth);

  final _FakeAuthCubit _auth;

  @override
  Future<GoogleSignInAccount?> requestDriveBackupPermission() => _auth.requestDrivePermission();
}

class _FakeAuthCubit extends MockCubit<AuthState> implements AuthCubit {
  _FakeAuthCubit({
    this.drivePermissionError,
    this.updateBackupSettingsResult = true,
    this.updateBackupSettingsCompleter,
    this.initialSettings = const SyncBackupSettings(cloudSyncEnabled: false, driveBackupEnabled: false),
    AuthState? initialAuthState,
  }) {
    whenListen(
      this,
      const Stream<AuthState>.empty(),
      initialState:
          initialAuthState ??
          const AuthAuthenticated(
            user: SyncUser(id: 'u1', primaryEmail: 'alice@example.com', displayName: 'Alice'),
            accounts: [],
            devices: [],
            currentDeviceId: 'd1',
          ),
    );
  }

  final Exception? drivePermissionError;
  final bool updateBackupSettingsResult;
  final Future<void> Function()? updateBackupSettingsCompleter;
  final SyncBackupSettings initialSettings;

  bool? lastCloudSyncEnabled;
  bool? lastDriveBackupEnabled;
  int updateBackupSettingsCalls = 0;
  int drivePermissionCalls = 0;
  int signInCalls = 0;

  @override
  Future<void> signIn({String provider = 'google'}) async {
    signInCalls++;
  }

  Future<GoogleSignInAccount?> requestDrivePermission() async {
    drivePermissionCalls++;
    if (drivePermissionError != null) {
      throw drivePermissionError!;
    }
    return null;
  }
}

class _FakeBackupSettingsCubit extends MockCubit<BackupSettingsState> implements BackupSettingsCubit {
  _FakeBackupSettingsCubit(this._auth) {
    whenListen(this, _controller.stream, initialState: BackupSettingsIdle(settings: _auth.initialSettings));
  }

  final _FakeAuthCubit _auth;
  final StreamController<BackupSettingsState> _controller = StreamController<BackupSettingsState>.broadcast();

  @override
  Future<void> update({bool? cloudSyncEnabled, bool? driveBackupEnabled, String? backupDeviceId}) async {
    _auth.updateBackupSettingsCalls++;
    if (_auth.updateBackupSettingsCompleter != null) {
      await _auth.updateBackupSettingsCompleter!();
    }
    _auth.lastCloudSyncEnabled = cloudSyncEnabled;
    _auth.lastDriveBackupEnabled = driveBackupEnabled;
    _controller.add(
      _auth.updateBackupSettingsResult
          ? BackupSettingsIdle(settings: state.settings)
          : BackupSettingsError(message: 'Failed to save sync settings', settings: state.settings),
    );
  }
}

class _FakeSyncEngineCubit extends MockCubit<SyncEngineState> implements SyncEngineCubit {
  _FakeSyncEngineCubit() {
    whenListen(this, const Stream<SyncEngineState>.empty(), initialState: const SyncEngineDisabled());
  }

  bool? lastEnabled;

  @override
  Future<void> setSyncEnabled(bool enabled) async {
    lastEnabled = enabled;
  }
}

class _FakeConfig extends Config {
  bool completedOnboarding = false;
  bool autoBackupEnabled = false;
  String? email;
  String? savedName;

  @override
  Future<ConfigModel> build() async =>
      const ConfigModel(name: 'Alice', backupEmail: null, isAutoBackupEnabled: false, hasCompletedOnboarding: false);

  @override
  set name(String? value) {
    savedName = value;
  }

  @override
  set hasCompletedOnboarding(bool value) {
    completedOnboarding = value;
  }

  @override
  set isAutoBackupEnabled(bool value) {
    autoBackupEnabled = value;
  }

  @override
  set backupEmail(String? value) {
    email = value;
  }
}

class _FakeRestoreManager extends RestoreManagerProvider {
  _FakeRestoreManager({this.hasBackups = false});

  final bool hasBackups;
  int checkBackupCalls = 0;

  @override
  RestoreState build() => const IdleRestoreState();

  @override
  Future<void> checkBackup() async {
    checkBackupCalls++;
    if (hasBackups) {
      state = FoundBackupsRestoreState(backups: [('b1', DateTime(2026, 12, 1))], selectedBackupId: 'b1');
    } else {
      state = const NotFoundBackupRestoreState();
    }
  }
}

Widget _buildTestApp({
  required bool isOnboarding,
  required _FakeAuthCubit authCubit,
  required _FakeSyncEngineCubit engineCubit,
  required _FakeConfig configNotifier,
  _FakeRestoreManager? restoreManager,
}) {
  if (locator.isRegistered<AuthService>()) {
    locator.unregister<AuthService>();
  }
  locator.registerSingleton<AuthService>(_FakeAuthService(authCubit));

  final manager = restoreManager ?? _FakeRestoreManager();
  final router = GoRouter(
    initialLocation: '${SyncSetupScreen.routePath}${isOnboarding ? '?onboarding=true' : ''}',
    routes: [
      GoRoute(
        path: SyncSetupScreen.routePath,
        builder: (_, state) => SyncSetupScreen(isOnboarding: state.uri.queryParameters['onboarding'] == 'true'),
      ),
      GoRoute(
        path: PoemScreen.routePath,
        builder: (_, _) => const Scaffold(body: Text('POEMS_SCREEN')),
      ),
      GoRoute(
        path: RestoreBackupsScreen.routePath,
        builder: (_, _) => const Scaffold(body: Text('RESTORE_BACKUPS_SCREEN')),
      ),
    ],
  );

  return ProviderScope(
    overrides: [configProvider.overrideWith(() => configNotifier), restoreManagerProvider.overrideWith(() => manager)],
    child: MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>.value(value: authCubit),
        BlocProvider<BackupSettingsCubit>.value(value: _FakeBackupSettingsCubit(authCubit)),
        BlocProvider<SyncEngineCubit>.value(value: engineCubit),
      ],
      child: MaterialApp.router(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    if (locator.isRegistered<AuthService>()) {
      locator.unregister<AuthService>();
    }
  });

  testWidgets('Banner and restore subtitle show only during onboarding', (tester) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: true, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('If you have previous poems backed up to Google Drive'), findsOneWidget);
    expect(find.textContaining('restore previous work from your Google Drive'), findsOneWidget);

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: false, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('If you have previous poems backed up to Google Drive'), findsNothing);
    expect(find.textContaining('restore previous work from your Google Drive'), findsNothing);
    expect(find.text('Back up snapshots to your Google Drive. Will ask for Google Drive permission.'), findsOneWidget);
  });

  testWidgets('Cloud Sync default Continue prompts confirmation; Continue without Drive navigates to PoemScreen', (
    tester,
  ) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Continue without Drive'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 0);
    expect(restore.checkBackupCalls, 0);
    expect(auth.lastCloudSyncEnabled, true);
    expect(auth.lastDriveBackupEnabled, false);
    expect(engine.lastEnabled, true);
    expect(config.completedOnboarding, true);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('Continue without Drive -> Enable Drive & Check preserves Cloud Sync and opens RestoreBackupsScreen', (
    tester,
  ) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Enable Drive & Check'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 1);
    expect(auth.lastCloudSyncEnabled, true);
    expect(auth.lastDriveBackupEnabled, true);
    expect(config.completedOnboarding, false);
    expect(find.text('RESTORE_BACKUPS_SCREEN'), findsOneWidget);
  });

  testWidgets('Skip without Drive -> Enable Drive & Check disables Cloud Sync and opens RestoreBackupsScreen', (
    tester,
  ) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Enable Drive & Check'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 1);
    expect(auth.lastCloudSyncEnabled, false);
    expect(auth.lastDriveBackupEnabled, true);
    expect(config.completedOnboarding, false);
    expect(find.text('RESTORE_BACKUPS_SCREEN'), findsOneWidget);
  });

  testWidgets('Dismissing restore confirmation dialog keeps user on SyncSetupScreen', (tester) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Restore from Google Drive?'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsNothing);
    expect(find.text('Set up Backup & Sync'), findsOneWidget);
    expect(auth.drivePermissionCalls, 0);
    expect(restore.checkBackupCalls, 0);
    expect(auth.lastCloudSyncEnabled, isNull);
    expect(config.completedOnboarding, false);
  });

  testWidgets('Non-onboarding Continue/Skip without Drive shows no confirmation dialog', (tester) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: false,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsNothing);
    expect(auth.drivePermissionCalls, 0);
    expect(restore.checkBackupCalls, 0);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('Both Cloud Sync + Drive during onboarding checks Drive and opens RestoreBackupsScreen if found', (
    tester,
  ) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Google Drive Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive Backup'));
    await tester.pump();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 1);
    expect(auth.lastCloudSyncEnabled, true);
    expect(auth.lastDriveBackupEnabled, true);
    expect(config.completedOnboarding, false);
    expect(find.text('RESTORE_BACKUPS_SCREEN'), findsOneWidget);
  });

  testWidgets('Drive-only during onboarding goes to PoemScreen when no Drive backup exists', (tester) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: false);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Heartry Cloud Sync'));
    await tester.pump();
    await tester.ensureVisible(find.text('Google Drive Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive Backup'));
    await tester.pump();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 1);
    expect(config.completedOnboarding, true);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('Drive-only when NOT onboarding does NOT check Drive backups or redirect to restore', (tester) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: false,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Heartry Cloud Sync'));
    await tester.pump();
    await tester.ensureVisible(find.text('Google Drive Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive Backup'));
    await tester.pump();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 0);
    expect(find.text('RESTORE_BACKUPS_SCREEN'), findsNothing);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('Drive permission error shows SnackBar and stays on SyncSetupScreen', (tester) async {
    final auth = _FakeAuthCubit(drivePermissionError: Exception('User canceled'));
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Google Drive Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive Backup'));
    await tester.pump();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 1);
    expect(restore.checkBackupCalls, 0);
    expect(find.textContaining('Drive backup permission was not granted'), findsOneWidget);
    expect(find.text('Set up Backup & Sync'), findsOneWidget);
    expect(config.completedOnboarding, false);
  });

  testWidgets('Skip for now prompts confirmation; Skip without Drive disables both and navigates to PoemScreen', (
    tester,
  ) async {
    final auth = _FakeAuthCubit();
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();
    final restore = _FakeRestoreManager(hasBackups: true);

    await tester.pumpWidget(
      _buildTestApp(
        isOnboarding: true,
        authCubit: auth,
        engineCubit: engine,
        configNotifier: config,
        restoreManager: restore,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Skip without Drive'));
    await tester.pumpAndSettle();

    expect(auth.drivePermissionCalls, 0);
    expect(restore.checkBackupCalls, 0);
    expect(auth.lastCloudSyncEnabled, false);
    expect(auth.lastDriveBackupEnabled, false);
    expect(engine.lastEnabled, false);
    expect(config.completedOnboarding, true);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('updateBackupSettings returning false stays on screen and shows error SnackBar', (tester) async {
    final auth = _FakeAuthCubit(updateBackupSettingsResult: false);
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: false, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(auth.updateBackupSettingsCalls, 1);
    expect(find.textContaining('Failed to save sync settings'), findsOneWidget);
    expect(find.text('Set up Backup & Sync'), findsOneWidget);
    expect(find.text('POEMS_SCREEN'), findsNothing);
    expect(config.autoBackupEnabled, false);
    expect(engine.lastEnabled, isNull);
  });

  testWidgets('non-onboarding Skip for now preserves existing settings and AppBar close button dismisses', (
    tester,
  ) async {
    final auth = _FakeAuthCubit(
      initialSettings: const SyncBackupSettings(cloudSyncEnabled: true, driveBackupEnabled: true),
    );
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: false, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    // AppBar close button exists when not onboarding
    expect(find.byTooltip('Close'), findsOneWidget);

    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(auth.updateBackupSettingsCalls, 0);
    expect(engine.lastEnabled, isNull);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);

    // Also verify Close button dismisses without saving
    await tester.pumpWidget(
      _buildTestApp(isOnboarding: false, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(auth.updateBackupSettingsCalls, 0);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('double-tap on Continue only submits once', (tester) async {
    final completer = Completer<void>();
    final auth = _FakeAuthCubit(updateBackupSettingsCompleter: () => completer.future);
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: false, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pump();
    // Button is disabled while submitting; tapping again is a no-op
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();

    expect(auth.updateBackupSettingsCalls, 1);

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
  });

  testWidgets('unauthenticated onboarding shows sync toggles and Continue with Google invokes signIn', (tester) async {
    final auth = _FakeAuthCubit(initialAuthState: const AuthUnauthenticated());
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: true, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    expect(find.text('Heartry Cloud Sync'), findsOneWidget);
    expect(find.text('Google Drive Backup'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.textContaining('Privacy Statement', findRichText: true), findsOneWidget);

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Continue without Drive'));
    await tester.pump();

    expect(auth.signInCalls, 1);
  });

  testWidgets('unauthenticated onboarding Skip warns about Drive restore then opens name dialog', (tester) async {
    final auth = _FakeAuthCubit(initialAuthState: const AuthUnauthenticated());
    final engine = _FakeSyncEngineCubit();
    final config = _FakeConfig();

    await tester.pumpWidget(
      _buildTestApp(isOnboarding: true, authCubit: auth, engineCubit: engine, configNotifier: config),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(find.text('Restore from Google Drive?'), findsOneWidget);
    await tester.tap(find.text('Skip without Drive'));
    await tester.pumpAndSettle();

    expect(find.text('What should we call you?'), findsOneWidget);

    // Empty name shows validation error
    await tester.tap(find.text('Start Writing'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your name'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Maya');
    await tester.tap(find.text('Start Writing'));
    await tester.pumpAndSettle();

    expect(config.savedName, 'Maya');
    expect(config.completedOnboarding, isTrue);
    expect(find.text('POEMS_SCREEN'), findsOneWidget);
    expect(auth.updateBackupSettingsCalls, 0);
  });
}
