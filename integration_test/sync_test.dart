import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heartry/cubits/auth/auth_cubit.dart';
import 'package:heartry/cubits/auth/auth_state.dart';
import 'package:heartry/cubits/backup_settings/backup_settings_cubit.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_cubit.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/init_get_it.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/screens/sync_screen/account_switch_details_screen.dart';
import 'package:heartry/screens/sync_screen/sync_conflict_detail_screen.dart';
import 'package:heartry/screens/sync_screen/sync_conflicts_screen.dart';
import 'package:heartry/screens/sync_screen/sync_settings_screen.dart';
import 'package:heartry/screens/sync_setup_screen/sync_setup_screen.dart';
import 'package:heartry/services/api_client.dart';
import 'package:heartry/services/asset_sync_service.dart';
import 'package:heartry/services/auth_service.dart';
import 'package:heartry/services/device_service.dart';
import 'package:heartry/services/sync_engine.dart';
import 'package:heartry/services/sync_service.dart';
import 'package:heartry/utils/workmanager_helper.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/fake_auth_service.dart';
import '../test/helpers/fake_sync_service.dart';
import '../test/helpers/sync_test_fixtures.dart';

const String _liveBaseUrl = String.fromEnvironment('SYNC_BASE_URL');
const String _harnessUrl = String.fromEnvironment('HARNESS_URL');

const String _deviceBId = '22222222-2222-4222-8222-222222222222';
const String _deviceBPoemId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1';
const String _deviceBTemplateId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb10';

// Valid 1x1 red PNG (Device A template asset)
const String _deviceAPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
// Valid 1x1 blue PNG (Device B template asset)
const String _deviceBPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkWPjfDwAEfQHz98a3rQAAAABJRU5ErkJggg==';

Future<Map<String, dynamic>> _harnessPost(String path, [Map<String, dynamic>? body]) async {
  final res = await http.post(
    Uri.parse('$_harnessUrl$path'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode(body ?? const {}),
  );
  expect(res.statusCode, 200, reason: 'Harness POST $path failed: ${res.body}');
  return jsonDecode(res.body) as Map<String, dynamic>;
}

Future<void> _openFirstConflict(WidgetTester tester, String listText) async {
  await tester.pumpAndSettle();
  final banner = find.textContaining('conflict to resolve');
  final pluralBanner = find.textContaining('conflicts to resolve');
  final target = banner.evaluate().isNotEmpty ? banner : pluralBanner;
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(listText));
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initWorkmanager();
  });

  testWidgets('full 2-device sync flow: sign in, templates/assets, prefs, conflicts, '
      'hard-delete/purge, pagination/resetRequired, token rotation & revocation', (tester) async {
    final isLiveMode = _liveBaseUrl.isNotEmpty && _harnessUrl.isNotEmpty;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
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

    final tokenStore = InMemoryTokenStore();
    final httpClient = isLiveMode ? ApiClient(baseUrl: _liveBaseUrl, tokenStore: tokenStore) : null;
    final api = isLiveMode
        ? SyncService(apiClient: httpClient)
        : FakeSyncService(
            signedIn: false,
            devices: [
              buildSyncDevice(id: '11111111-1111-4111-8111-111111111111', name: 'Pixel 8'),
              buildSyncDevice(id: _deviceBId, name: 'Tablet (Device B)'),
            ],
          );
    addTearDown(api.close);

    final assetService = AssetSyncService(
      syncService: api,
      baseDirProvider: () async => tempDir,
      compressor: (bytes, {required maxWidth, required maxHeight, required quality}) async => bytes,
    );

    final apiClient = isLiveMode ? httpClient! : (api as FakeSyncService).apiClient;
    final engine = SyncEngine(syncService: api, apiClient: apiClient, assetService: assetService);
    addTearDown(engine.dispose);

    final deviceService = isLiveMode ? DeviceService(apiClient: httpClient) : (api as FakeSyncService).deviceService;
    final authService = isLiveMode
        ? AuthService(apiClient: httpClient, deviceService: deviceService, googleIdTokenProvider: fakeGoogleToken)
        : FakeAuthService(api as FakeSyncService, googleIdTokenProvider: fakeGoogleToken);

    final backupSettingsCubit = BackupSettingsCubit(
      api: api,
      syncEngine: engine,
      deviceService: deviceService,
      onEnableWorkmanager: () async {},
      onDisableWorkmanager: () async {},
    );
    addTearDown(backupSettingsCubit.close);

    final authCubit = AuthCubit(apiClient: apiClient, authService: authService, deviceService: deviceService);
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
        GoRoute(
          path: AccountSwitchDetailsScreen.routePath,
          builder: (_, state) {
            final args = state.extra is AccountSwitchDetailsArgs
                ? state.extra! as AccountSwitchDetailsArgs
                : const AccountSwitchDetailsArgs(poemTitles: [], templateTitles: []);
            return AccountSwitchDetailsScreen(poemTitles: args.poemTitles, templateTitles: args.templateTitles);
          },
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
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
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
    final authedState = authCubit.state as AuthAuthenticated;
    expect(authedState.accounts.any((a) => a.email == 'alice.alt@example.com'), isTrue);

    // 3. Device B updates Heartry Poem (v1 -> v2) AND creates a new poem
    if (isLiveMode) {
      await _harnessPost('/trigger-device-b', {'syncId': synced.syncId});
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
      fake.serverPoems[_deviceBPoemId] = buildServerPoem(
        syncId: _deviceBPoemId,
        title: 'From Device B',
        poem: 'Created on Device B script',
        version: 1,
        syncSeq: fake.serverSeq,
      );
    }

    // 4. Switch Drive backup leader to Tablet (Device B)
    if (!backupSettingsCubit.state.settings.driveBackupEnabled) {
      await backupSettingsCubit.update(driveBackupEnabled: true);
      expect(backupSettingsCubit.state.settings.driveBackupEnabled, isTrue);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Set Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Backup'));
    await tester.pumpAndSettle();
    final devicesAfter = await deviceService.listDevices();
    expect(devicesAfter.backupSettings.backupDeviceId, _deviceBId);

    // 5. Device A edits offline -> gets Device B's poem + 1 conflict -> Keep Both
    await db.updatePoem(
      synced.copyWith(title: 'Heartry Poem (Local)', poem: 'Local edit', poemRich: Delta()..insert('Local edit\n')),
    );
    await syncCubit.syncNow();
    await _openFirstConflict(tester, 'Heartry Poem (Local)');

    expect(find.text('Local Version (This Device)'), findsOneWidget);
    expect(find.text('Cloud Version (Server)'), findsOneWidget);
    await tester.tap(find.text('Keep Both'));
    await tester.pumpAndSettle();

    expect(find.text('All conflicts resolved!'), findsOneWidget);
    router.go(SyncSettingsScreen.routePath);
    await tester.pumpAndSettle();

    // Push resolved local copy and verify all 3 poems converged
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    final localPoems = await db.getPoems();
    expect(localPoems, hasLength(3));
    expect(
      localPoems.map((p) => p.title).toSet(),
      containsAll(['Heartry Poem (Cloud)', 'Heartry Poem (Local) (Local Copy)', 'From Device B']),
    );

    // 6. Template & asset (R2) sync / upload / download
    final deviceAPngBytes = base64Decode(_deviceAPngBase64);
    final deviceAAssetId = sha256.convert(deviceAPngBytes).toString();
    final deviceBPngBytes = base64Decode(_deviceBPngBase64);
    final deviceBAssetId = sha256.convert(deviceBPngBytes).toString();

    final tplLocalId = await db.insertTemplate(
      TemplateModel(
        name: 'Device A Image Template',
        data: jsonEncode({'type': 'image_background', 'image_base64': _deviceAPngBase64}),
        isDefault: false,
        serverVersion: 0,
        isDirty: true,
      ),
    );
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    final syncedTpl = (await db.getTemplates()).firstWhere((t) => t.id == tplLocalId);
    expect(syncedTpl.serverVersion, 1);
    expect(syncedTpl.isDirty, isFalse);

    // Verify Device A asset was uploaded and replaced with image_asset_id on server
    final downloadedA = await api.downloadAsset(deviceAAssetId);
    expect(downloadedA, deviceAPngBytes);
    if (isLiveMode) {
      final pulledTpl = (await api.pullChanges(
        cursor: 0,
        limit: 50,
        reset: true,
      )).templates.firstWhere((t) => t.syncId == syncedTpl.syncId);
      final pulledData = jsonDecode(pulledTpl.dataJson) as Map<String, dynamic>;
      expect(pulledData['image_asset_id'], deviceAAssetId);
      expect(pulledData['image_base64'], isNull);
      await _harnessPost('/device-b/upload-template-with-asset', {
        'templateSyncId': _deviceBTemplateId,
        'name': 'Template From Device B',
        'imageBase64': _deviceBPngBase64,
      });
    } else {
      final fake = api as FakeSyncService;
      final serverTpl = fake.serverTemplates[syncedTpl.syncId!]!;
      final serverData = jsonDecode(serverTpl['dataJson'] as String) as Map<String, dynamic>;
      expect(serverData['image_asset_id'], deviceAAssetId);
      expect(serverData['image_base64'], isNull);
      fake.assetStore[deviceBAssetId] = Uint8List.fromList(deviceBPngBytes);
      fake.serverSeq++;
      fake.serverTemplates[_deviceBTemplateId] = {
        'syncId': _deviceBTemplateId,
        'name': 'Template From Device B',
        'dataJson': jsonEncode({'type': 'image_background', 'image_asset_id': deviceBAssetId}),
        'isDefault': false,
        'version': 1,
        'syncSeq': fake.serverSeq,
        'deletedAt': null,
        'updatedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
      };
    }

    await syncCubit.syncNow();
    await tester.pumpAndSettle();
    final allTemplates = await db.getTemplates();
    expect(allTemplates.any((t) => t.syncId == _deviceBTemplateId && t.name == 'Template From Device B'), isTrue);
    final cachedB = await assetService.ensureAssetCached(deviceBAssetId, downloadMissing: false);
    expect(cachedB, deviceBPngBytes);

    // 7. user_prefs sync & conflict resolution (Keep Cloud; Keep Both must be hidden)
    await prefs.setString(SyncPrefKeys.name, 'Alice Initial');
    await prefs.setString(SyncPrefKeys.theme, 'Light');
    await prefs.setInt(SyncPrefKeys.accentColor, 0xff224466);
    await engine.markPrefsDirty();
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    if (isLiveMode) {
      await _harnessPost('/device-b/update-prefs', {
        'name': 'Alice Cloud Prefs',
        'theme': 'Dark',
        'accentColor': 0xff112233,
      });
    } else {
      final fake = api as FakeSyncService;
      fake.serverSeq++;
      fake.serverPrefs = {
        'name': 'Alice Cloud Prefs',
        'profileAssetId': null,
        'theme': 'Dark',
        'accentColor': 0xff112233,
        'version': 2,
        'syncSeq': fake.serverSeq,
      };
    }

    await prefs.setString(SyncPrefKeys.name, 'Alice Local Edit');
    await prefs.setString(SyncPrefKeys.theme, 'Light');
    await engine.markPrefsDirty();
    await syncCubit.syncNow();
    await _openFirstConflict(tester, 'Profile & Theme Preferences');

    expect(find.text('Keep Both'), findsNothing);
    await tester.tap(find.text('Keep Cloud'));
    await tester.pumpAndSettle();
    expect(find.text('All conflicts resolved!'), findsOneWidget);
    expect(prefs.getString(SyncPrefKeys.name), 'Alice Cloud Prefs');
    expect(prefs.getString(SyncPrefKeys.theme), 'Dark');
    expect(prefs.getInt(SyncPrefKeys.accentColor), 0xff112233);
    router.go(SyncSettingsScreen.routePath);
    await tester.pumpAndSettle();

    // 8. Keep Local & Keep Cloud poem conflict resolutions
    final deviceBPoem = (await db.getPoemBySyncId(_deviceBPoemId))!;
    if (isLiveMode) {
      await _harnessPost('/device-b/update-poem', {
        'syncId': _deviceBPoemId,
        'title': 'Cloud Loser',
        'poem': 'Cloud edit to discard',
      });
    } else {
      final fake = api as FakeSyncService;
      fake.serverSeq++;
      fake.serverPoems[_deviceBPoemId] = buildServerPoem(
        syncId: _deviceBPoemId,
        version: deviceBPoem.serverVersion + 1,
        syncSeq: fake.serverSeq,
        title: 'Cloud Loser',
        poem: 'Cloud edit to discard',
      );
    }
    await db.updatePoem(
      deviceBPoem.copyWith(title: 'Local Winner', poem: 'Local edit wins', poemRich: Delta()..insert('Local edit\n')),
    );
    await syncCubit.syncNow();
    await _openFirstConflict(tester, 'Local Winner');
    await tester.tap(find.text('Keep Local'));
    await tester.pumpAndSettle();
    router.go(SyncSettingsScreen.routePath);
    await tester.pumpAndSettle();

    await syncCubit.syncNow();
    await tester.pumpAndSettle();
    if (isLiveMode) {
      final serverPoem = (await api.pullChanges(
        cursor: 0,
        limit: 50,
        reset: true,
      )).poems.firstWhere((p) => p.syncId == _deviceBPoemId);
      expect(serverPoem.title, 'Local Winner');
    } else {
      expect((api as FakeSyncService).serverPoems[_deviceBPoemId]!['title'], 'Local Winner');
    }

    final winningPoem = (await db.getPoemBySyncId(_deviceBPoemId))!;
    if (isLiveMode) {
      await _harnessPost('/device-b/update-poem', {
        'syncId': _deviceBPoemId,
        'title': 'Cloud Winner',
        'poem': 'Cloud edit wins',
      });
    } else {
      final fake = api as FakeSyncService;
      fake.serverSeq++;
      fake.serverPoems[_deviceBPoemId] = buildServerPoem(
        syncId: _deviceBPoemId,
        version: winningPoem.serverVersion + 1,
        syncSeq: fake.serverSeq,
        title: 'Cloud Winner',
        poem: 'Cloud edit wins',
      );
    }
    await db.updatePoem(
      winningPoem.copyWith(title: 'Local Loser', poem: 'Local edit discarded', poemRich: Delta()..insert('Lose\n')),
    );
    await syncCubit.syncNow();
    await _openFirstConflict(tester, 'Local Loser');
    await tester.tap(find.text('Keep Cloud'));
    await tester.pumpAndSettle();
    router.go(SyncSettingsScreen.routePath);
    await tester.pumpAndSettle();
    expect((await db.getPoemBySyncId(_deviceBPoemId))!.title, 'Cloud Winner');

    // 9. Hard-delete / tombstone & purge flows
    final toDeleteLocalId = await db.insertPoem(buildPoem(title: 'To Hard Delete', poem: 'Tombstone body'));
    final toPurgeLocalId = await db.insertPoem(buildPoem(title: 'To Purge', poem: 'Purge body'));
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    final toDelete = (await db.getPoemById(toDeleteLocalId))!;
    final toPurge = (await db.getPoemById(toPurgeLocalId))!;
    await db.hardDeletePoems([toDelete]);
    await syncCubit.syncNow();
    await tester.pumpAndSettle();

    expect((await db.getPoems()).any((p) => p.syncId == toDelete.syncId), isFalse);
    expect((await db.getBinPoems()).any((p) => p.syncId == toDelete.syncId), isFalse);
    if (isLiveMode) {
      final tombstone = (await api.pullChanges(
        cursor: 0,
        limit: 50,
      )).poems.firstWhere((p) => p.syncId == toDelete.syncId);
      expect(tombstone.isHardDeleted, isTrue);
      expect(tombstone.deletedAt, isNotNull);
    } else {
      final tombstone = (api as FakeSyncService).serverPoems[toDelete.syncId!]!;
      expect(tombstone['isHardDeleted'], isTrue);
      expect(tombstone['deletedAt'], isNotNull);
    }

    // Purge flow: remove from server, edit locally, sync -> purged conflict -> Restore as new
    if (isLiveMode) {
      await _harnessPost('/test/purge-poem', {'syncId': toPurge.syncId});
    } else {
      final fake = api as FakeSyncService;
      fake.serverPoems.remove(toPurge.syncId!);
      fake.purgedPoemSyncIds.add(toPurge.syncId!);
    }
    await db.updatePoem(
      toPurge.copyWith(title: 'Restored After Purge', poem: 'Kept locally', poemRich: Delta()..insert('Kept\n')),
    );
    await syncCubit.syncNow();
    await _openFirstConflict(tester, 'Restored After Purge');
    expect(find.textContaining('deleted and purged from the cloud after 30 days'), findsWidgets);
    expect(find.text('Discard local'), findsOneWidget);
    await tester.tap(find.text('Restore as new'));
    await tester.pumpAndSettle();
    router.go(SyncSettingsScreen.routePath);
    await tester.pumpAndSettle();

    await syncCubit.syncNow();
    await tester.pumpAndSettle();
    final restored = (await db.getPoems()).firstWhere((p) => p.title == 'Restored After Purge');
    expect(restored.syncId, toPurge.syncId);
    expect(restored.serverVersion, 1);
    expect(restored.isDirty, isFalse);

    // 10. Multi-page pull pagination (>50 poems) & resetRequired
    if (isLiveMode) {
      await _harnessPost('/device-b/seed-poems', {'count': 55});
    } else {
      final fake = api as FakeSyncService;
      for (var i = 1; i <= 55; i++) {
        final padded = i.toString().padLeft(4, '0');
        fake.serverSeq++;
        fake.serverPoems['cccccccc-cccc-4ccc-8ccc-00000000$padded'] = buildServerPoem(
          syncId: 'cccccccc-cccc-4ccc-8ccc-00000000$padded',
          title: 'Paginated Poem $padded',
          poem: 'Body $i',
          version: 1,
          syncSeq: fake.serverSeq,
        );
      }
    }
    await syncCubit.syncNow();
    await tester.pumpAndSettle();
    final afterPagination = await db.getPoems();
    expect(afterPagination.where((p) => p.title.startsWith('Paginated Poem ')).length, 55);

    // Insert a stale clean poem that should be pruned by reconcileResetPoems on resetRequired
    const staleSyncId = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
    await db.applyRemotePoem(
      syncId: staleSyncId,
      title: 'Stale Local Poem',
      body: 'Should be pruned on reset pull',
      poemRich: Delta()..insert('Should be pruned\n'),
      createdAt: DateTime.now().toUtc(),
      lastEdit: DateTime.now().toUtc(),
      deletedAt: null,
      isHardDeleted: false,
      updatedAt: DateTime.now().toUtc(),
      serverVersion: 1,
    );
    if (isLiveMode) {
      await _harnessPost('/test/advance-tombstone-watermark');
    } else {
      (api as FakeSyncService).nextPullResetRequired = true;
    }
    await syncCubit.syncNow();
    await tester.pumpAndSettle();
    expect(await db.getPoemBySyncId(staleSyncId), isNull);
    expect((await db.getPoems()).where((p) => p.title.startsWith('Paginated Poem ')).length, 55);

    // 11. Token refresh / rotation & device revocation
    if (isLiveMode) {
      final oldRefreshToken = await tokenStore.read(ApiClient.defaultRefreshTokenKey);
      expect(oldRefreshToken, isNotNull);
      // Force an expired/invalid access token so ApiClient triggers refresh rotation
      await tokenStore.write(ApiClient.defaultAccessTokenKey, 'invalid-expired-token');
      await deviceService.listDevices();
      final rotatedRefreshToken = await tokenStore.read(ApiClient.defaultRefreshTokenKey);
      expect(rotatedRefreshToken, isNotNull);
      expect(rotatedRefreshToken, isNot(oldRefreshToken));

      // Reusing old refresh token must fail with 401
      final reuseRes = await http.post(
        Uri.parse('$_liveBaseUrl/api/v1/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': oldRefreshToken}),
      );
      expect(reuseRes.statusCode, 401);
    }

    await deviceService.revokeDevice(_deviceBId);
    final devicesAfterRevoke = await deviceService.listDevices();
    expect(devicesAfterRevoke.devices.any((d) => d.id == _deviceBId), isFalse);
    if (isLiveMode) {
      final checkRes = await _harnessPost('/device-b/check-auth');
      expect(checkRes['status'], 401);
    } else {
      expect((api as FakeSyncService).revokedDeviceIds, contains(_deviceBId));
    }
  });

  testWidgets('sign out preserves local data, Case 1 keeps offline edits, Case 2 shows details & cancel/confirm', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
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

    final api = FakeSyncService(signedIn: false);
    final authService = FakeAuthService(api);
    locator.registerSingleton<AuthService>(authService);
    final engine = SyncEngine(syncService: api, apiClient: api.apiClient);
    locator.registerSingleton<SyncEngine>(engine);
    addTearDown(engine.dispose);

    final authCubit = AuthCubit(
      apiClient: api.apiClient,
      authService: authService,
      deviceService: api.deviceService,
      syncEngine: engine,
    );
    addTearDown(authCubit.close);
    await authCubit.init();
    final backupCubit = BackupSettingsCubit(
      api: api,
      syncEngine: engine,
      deviceService: api.deviceService,
      onEnableWorkmanager: () async {},
      onDisableWorkmanager: () async {},
    );
    addTearDown(backupCubit.close);
    final syncCubit = SyncEngineCubit(syncEngine: engine, debounceDuration: const Duration(days: 1))..start();
    addTearDown(syncCubit.close);

    final router = GoRouter(
      initialLocation: SyncSettingsScreen.routePath,
      routes: [
        GoRoute(path: SyncSettingsScreen.routePath, builder: (_, _) => const SyncSettingsScreen()),
        GoRoute(
          path: AccountSwitchDetailsScreen.routePath,
          builder: (_, state) {
            final args = state.extra is AccountSwitchDetailsArgs
                ? state.extra! as AccountSwitchDetailsArgs
                : const AccountSwitchDetailsArgs(poemTitles: [], templateTitles: []);
            return AccountSwitchDetailsScreen(poemTitles: args.poemTitles, templateTitles: args.templateTitles);
          },
        ),
        GoRoute(
          path: SyncSetupScreen.routePath,
          builder: (_, state) => SyncSetupScreen(
            isOnboarding: state.uri.queryParameters['onboarding'] == 'true',
            defaultCloudSyncOn: state.uri.queryParameters['defaultCloudSyncOn'] == 'true',
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: backupCubit),
            BlocProvider.value(value: syncCubit),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sign in as Alice (u1)
    await authCubit.signIn();
    await tester.pumpAndSettle();
    await db.insertPoem(
      PoemModel(
        title: 'Offline Draft',
        poem: 'Kept after sign out',
        poemRich: Delta()..insert('Kept after sign out\n'),
        serverVersion: 0,
        isDirty: true,
        isHardDeleted: false,
      ),
    );

    // Tap Sign Out and confirm in the dialog
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out of Heartry?'), findsOneWidget);
    expect(find.textContaining('sync and Google Drive backup will be stopped'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
    await tester.pumpAndSettle();
    expect(authCubit.state, isA<AuthUnauthenticated>());
    expect(find.text('Last account'), findsOneWidget);
    expect(find.textContaining('alice@example.com'), findsOneWidget);
    expect((await db.getPoems()).map((p) => p.title), ['Offline Draft']);

    // Case 2: attempt sign-in as Bob (u2)
    authService.userId = 'u2';
    authService.email = 'bob@example.com';
    authService.displayName = 'Bob';
    await authCubit.signIn();
    await tester.pumpAndSettle();

    expect(find.text('Switch Heartry account?'), findsOneWidget);
    expect(find.textContaining('1 unsynced poem'), findsOneWidget);

    // Navigate to details page
    await tester.tap(find.text('See details'));
    await tester.pumpAndSettle();
    expect(find.text('Unsynced Items'), findsOneWidget);
    expect(find.text('Offline Draft'), findsOneWidget);

    // Return to dialog and Cancel
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(authCubit.state, isA<AuthUnauthenticated>());
    expect((await db.getPoems()).map((p) => p.title), ['Offline Draft']);
    expect((await authService.getLastSignedInUser())?.id, 'u1');

    // Attempt again and Confirm switch
    await authCubit.signIn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch & Clear Data'));
    await tester.pumpAndSettle();
    expect(authCubit.state, isA<AuthAuthenticated>());
    expect(await db.getPoems(), isEmpty);
    expect((await authService.getLastSignedInUser())?.id, 'u2');
  });

  testWidgets(
    'delete account & cloud data removes server account, preserves local poems/templates, resets sync state',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tempDir = await Directory.systemTemp.createTemp('heartry_int_delete_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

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

      final api = FakeSyncService(
        signedIn: false,
        devices: [buildSyncDevice(id: '11111111-1111-4111-8111-111111111111', name: 'Pixel 8')],
      );
      final authService = FakeAuthService(api);
      final engine = SyncEngine(
        syncService: api,
        apiClient: api.apiClient,
        assetService: AssetSyncService(syncService: api, baseDirProvider: () async => tempDir),
      );
      final authCubit = AuthCubit(
        apiClient: api.apiClient,
        authService: authService,
        deviceService: api.deviceService,
        syncEngine: engine,
      );
      final backupSettingsCubit = BackupSettingsCubit(
        api: api,
        syncEngine: engine,
        deviceService: api.deviceService,
        onEnableWorkmanager: () async {},
        onDisableWorkmanager: () async {},
      );
      final syncEngineCubit = SyncEngineCubit(syncEngine: engine)..start();
      addTearDown(() async {
        await authCubit.close();
        await backupSettingsCubit.close();
        await syncEngineCubit.close();
        await engine.dispose();
      });

      await authCubit.signIn();
      final poemId = await db.insertPoem(
        PoemModel(
          title: 'Kept Poem',
          poem: 'Still on device',
          poemRich: Delta()..insert('Still on device\n'),
          syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa55',
          serverVersion: 3,
          isDirty: false,
          isHardDeleted: false,
        ),
      );
      final tplId = await db.insertTemplate(
        const TemplateModel(
          name: 'Kept Template',
          data: '{}',
          isDefault: false,
          syncId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbb55',
          serverVersion: 2,
          isDirty: false,
        ),
      );
      await db.setSyncStateValue(SyncPrefKeys.cursorKey, '25');
      await db.upsertConflict(
        entityType: SyncEntityTypes.poem,
        syncId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa55',
        localPayloadJson: '{}',
        serverPayloadJson: '{}',
        serverVersion: 3,
      );

      final router = GoRouter(
        initialLocation: SyncSettingsScreen.routePath,
        routes: [GoRoute(path: SyncSettingsScreen.routePath, builder: (_, _) => const SyncSettingsScreen())],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: authCubit),
              BlocProvider.value(value: backupSettingsCubit),
              BlocProvider.value(value: syncEngineCubit),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Cancel first to verify nothing is deleted
      await tester.tap(find.text('Delete account & cloud data'));
      await tester.pumpAndSettle();
      expect(find.text('Delete account and cloud data?'), findsOneWidget);
      expect(find.textContaining('Your local data on this device will not be deleted'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(authService.deleteAccountCalls, 0);
      expect(authCubit.state, isA<AuthAuthenticated>());
      expect(await db.getSyncStateValue(SyncPrefKeys.cursorKey), '25');

      // Confirm deletion
      await tester.tap(find.text('Delete account & cloud data'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
      await tester.pumpAndSettle();

      expect(authService.deleteAccountCalls, 1);
      expect(authService.clearLocalAuthStateCalls, 1);
      expect(authCubit.state, isA<AuthUnauthenticated>());
      expect(find.text('Your account and cloud data have been deleted. Local data was kept.'), findsOneWidget);

      // Local poems and templates remain intact, reset to dirty/unsynced
      final keptPoem = (await db.getPoemById(poemId))!;
      expect(keptPoem.title, 'Kept Poem');
      expect(keptPoem.serverVersion, 0);
      expect(keptPoem.isDirty, isTrue);

      final keptTemplates = await db.select(db.templates).get();
      final keptTpl = keptTemplates.firstWhere((t) => t.id == tplId);
      expect(keptTpl.name, 'Kept Template');
      expect(keptTpl.serverVersion, 0);
      expect(keptTpl.isDirty, isTrue);

      expect(await db.getConflicts(), isEmpty);
      expect(await db.getSyncStateValue(SyncPrefKeys.cursorKey), isNull);
    },
  );
}
