import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_cubit.dart';
import 'package:heartry/cubits/sync_auth/sync_auth_cubit.dart';
import 'package:heartry/cubits/sync_auth/sync_auth_state.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_cubit.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/init_get_it.dart';
import 'package:heartry/screens/sync_screen/sync_conflict_detail_screen.dart';
import 'package:heartry/screens/sync_screen/sync_conflicts_screen.dart';
import 'package:heartry/screens/sync_screen/sync_settings_screen.dart';
import 'package:heartry/screens/sync_setup_screen/sync_setup_screen.dart';
import 'package:heartry/services/api_client.dart';
import 'package:heartry/services/asset_sync_service.dart';
import 'package:heartry/services/device_service.dart';
import 'package:heartry/services/auth_service.dart';
import 'package:heartry/services/sync_service.dart';
import 'package:heartry/services/sync_engine.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/fake_auth_service.dart';
import '../test/helpers/fake_sync_service.dart';
import '../test/helpers/sync_test_fixtures.dart';

const String _liveBaseUrl = String.fromEnvironment('SYNC_BASE_URL');
const String _harnessUrl = String.fromEnvironment('HARNESS_URL');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('full 2-device sync flow: sign in, link account, backup leader switch, '
      'and conflict Keep Both', (tester) async {
    final isLiveMode = _liveBaseUrl.isNotEmpty && _harnessUrl.isNotEmpty;
    SharedPreferences.setMockInitialValues({});
    final tempDir = await Directory.systemTemp.createTemp('heartry_int_sync_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    String primaryToken = 'mock-primary-token';
    String altToken = 'mock-alt-token';
    if (isLiveMode) {
      final tokensRes = await http.get(Uri.parse('$_harnessUrl/tokens'));
      expect(tokensRes.statusCode, 200);
      final tokens = jsonDecode(tokensRes.body) as Map<String, dynamic>;
      primaryToken = tokens['primaryToken'] as String;
      altToken = tokens['altToken'] as String;
    }

    var tokenCallCount = 0;
    Future<String?> fakeGoogleToken() async {
      tokenCallCount++;
      return tokenCallCount == 1 ? primaryToken : altToken;
    }

    if (locator.isRegistered<Database>()) {
      await locator<Database>().close();
    }
    await locator.reset();
    final db = Database(NativeDatabase.memory());
    locator.registerSingleton<Database>(db);
    addTearDown(() async {
      if (locator.isRegistered<Database>()) {
        await locator<Database>().close();
      }
      await locator.reset();
    });

    final httpClient = isLiveMode ? ApiClient(baseUrl: _liveBaseUrl, tokenStore: InMemoryTokenStore()) : null;
    final api = isLiveMode
        ? SyncService(apiClient: httpClient)
        : FakeSyncService(
            signedIn: false,
            devices: [
              buildSyncDevice(id: '11111111-1111-4111-8111-111111111111', name: 'Pixel 8'),
              buildSyncDevice(id: '22222222-2222-4222-8222-222222222222', name: 'Tablet (Device B)'),
            ],
          );
    addTearDown(api.close);

    final engine = SyncEngine(
      database: db,
      apiClient: api,
      hasSession: isLiveMode ? httpClient!.hasSession : () async => (api as FakeSyncService).signedIn,
      assetService: AssetSyncService(apiClient: api, baseDirProvider: () async => tempDir),
    );
    addTearDown(engine.dispose);

    final deviceService = isLiveMode ? DeviceService(apiClient: httpClient) : (api as FakeSyncService).deviceService;
    final authService = isLiveMode
        ? AuthService(
            apiClient: httpClient,
            deviceService: deviceService,
            syncApiClient: api,
            googleIdTokenProvider: fakeGoogleToken,
          )
        : FakeAuthService(api as FakeSyncService, googleIdTokenProvider: fakeGoogleToken);

    final backupSettingsCubit = BackupSettingsCubit(
      api: api,
      syncEngine: engine,
      onEnableWorkmanager: () async {},
      onDisableWorkmanager: () async {},
    );
    addTearDown(backupSettingsCubit.close);

    final authCubit = SyncAuthCubit(
      syncEngine: engine,
      authService: authService,
      onBackupSettingsLoaded: backupSettingsCubit.syncFromServer,
      onSignedIn: () async {},
      onSignedOut: () async {},
    );
    addTearDown(authCubit.close);
    await authCubit.init();

    final syncCubit = SyncEngineCubit(syncEngine: engine, debounceDuration: const Duration(days: 1))..start();
    addTearDown(syncCubit.close);

    final poemLocalId = await db.insertPoem(
      PoemModel(
        title: 'Heartry Poem',
        poem: 'Original line',
        poemRich: Delta()..insert('Original line\n'),
        serverVersion: 0,
        isDirty: true,
        isHardDeleted: false,
      ),
    );

    final router = GoRouter(
      initialLocation: SyncSettingsScreen.routePath,
      routes: [
        GoRoute(path: SyncSettingsScreen.routePath, builder: (_, _) => const SyncSettingsScreen()),
        GoRoute(
          path: SyncSetupScreen.routePath,
          builder: (_, state) => SyncSetupScreen(
            isOnboarding: state.uri.queryParameters['onboarding'] == 'true',
            defaultCloudSyncOn: state.uri.queryParameters['defaultCloudSyncOn'] == 'true',
          ),
        ),
        GoRoute(path: SyncConflictsScreen.routePath, builder: (_, _) => const SyncConflictsScreen()),
        GoRoute(
          path: SyncConflictDetailScreen.routePath,
          builder: (_, state) => SyncConflictDetailScreen(
            conflictId: int.parse(state.pathParameters['id']!),
            conflict: state.extra as SyncConflictModel?,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: backupSettingsCubit),
            BlocProvider.value(value: syncCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Sign in as Device A and push initial poem
    await tester.tap(find.text('Sign in with Google to enable Heartry Cloud Sync'));
    await tester.pumpAndSettle();
    if (find.text('Set up Backup & Sync').evaluate().isNotEmpty) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    expect(find.text('alice@example.com'), findsWidgets);

    final synced = (await db.getPoemById(poemLocalId))!;
    expect(synced.serverVersion, 1);
    expect(synced.isDirty, isFalse);

    // 2. Link a second Google sign-in method (alice.alt@example.com)
    await authCubit.linkAccount();
    await tester.pumpAndSettle();
    final authedState = authCubit.state as SyncAuthAuthenticated;
    expect(authedState.accounts.any((a) => a.email == 'alice.alt@example.com'), isTrue);

    // 3. Device B updates Heartry Poem (v1 -> v2) AND creates a new poem
    if (isLiveMode) {
      final devBRes = await http.post(
        Uri.parse('$_harnessUrl/trigger-device-b'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'syncId': synced.syncId}),
      );
      expect(devBRes.statusCode, 200);
      await authCubit.refresh();
      await tester.pumpAndSettle();
    } else {
      final fake = api as FakeSyncService;
      fake.serverSeq++;
      fake.serverPoems[synced.syncId!] = buildServerPoem(
        syncId: synced.syncId!,
        title: 'Heartry Poem (Cloud)',
        poem: 'Edited on Device B',
        version: 2,
        syncSeq: fake.serverSeq,
      );
      fake.serverSeq++;
      fake.serverPoems['bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1'] = buildServerPoem(
        syncId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
        title: 'From Device B',
        poem: 'Created on Device B script',
        version: 1,
        syncSeq: fake.serverSeq,
      );
    }

    // 4. Switch Drive backup leader to Tablet (Device B)
    if (!backupSettingsCubit.state.settings.driveBackupEnabled) {
      expect(await backupSettingsCubit.update(driveBackupEnabled: true), isTrue);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Set Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Backup'));
    await tester.pumpAndSettle();
    final devicesAfter = await deviceService.listDevices();
    expect(devicesAfter.backupSettings.backupDeviceId, '22222222-2222-4222-8222-222222222222');

    // 5. Device A edits offline -> gets Device B's poem + 1 conflict
    await db.updatePoem(
      synced.copyWith(title: 'Heartry Poem (Local)', poem: 'Local edit', poemRich: Delta()..insert('Local edit\n')),
    );
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('1 conflict to resolve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 conflict to resolve'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Heartry Poem (Local)'));
    await tester.pumpAndSettle();

    expect(find.text('Local Version (This Device)'), findsOneWidget);
    expect(find.text('Cloud Version (Server)'), findsOneWidget);
    await tester.tap(find.text('Keep Both'));
    await tester.pumpAndSettle();

    expect(find.text('All conflicts resolved!'), findsOneWidget);

    // 6. Push resolved local copy and verify all 3 poems converged locally AND on server
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    final localPoems = await db.getPoems();
    expect(localPoems, hasLength(3));
    expect(
      localPoems.map((p) => p.title).toSet(),
      containsAll(['Heartry Poem (Cloud)', 'Heartry Poem (Local) (Local Copy)', 'From Device B']),
    );

    if (isLiveMode) {
      final pulled = await api.pullChanges(cursor: 0, limit: 50, reset: true);
      final serverTitles = pulled.poems.map((p) => p.title).toSet();
      expect(serverTitles, containsAll(['Heartry Poem (Cloud)', 'Heartry Poem (Local) (Local Copy)', 'From Device B']));
    } else {
      final fake = api as FakeSyncService;
      expect(fake.serverPoems, hasLength(3));
      expect(
        fake.serverPoems.values.map((p) => p['title']).toSet(),
        containsAll(['Heartry Poem (Cloud)', 'Heartry Poem (Local) (Local Copy)', 'From Device B']),
      );
    }
  });
}
