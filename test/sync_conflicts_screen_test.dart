import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heartry/cubits/sync_engine/sync_engine_cubit.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/init_get_it.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/screens/sync_screen/sync_conflict_detail_screen.dart';
import 'package:heartry/screens/sync_screen/sync_conflicts_screen.dart';
import 'package:heartry/services/asset_sync_service.dart';
import 'package:heartry/services/sync_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_sync_service.dart';
import 'helpers/l10n_test_wrapper.dart';

Future<void> _waitForConflictCount(SyncEngineCubit cubit, int expected) async {
  if (cubit.state.conflictCount == expected) return;
  await cubit.stream.firstWhere((s) => s.conflictCount == expected).timeout(const Duration(seconds: 5));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Database db;
  late SyncEngine engine;
  late SyncEngineCubit cubit;
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('heartry_conflict_ui_');
    db = Database(NativeDatabase.memory());
    if (locator.isRegistered<Database>()) {
      await locator<Database>().close();
      await locator.reset();
    }
    locator.registerSingleton<Database>(db);
    final api = FakeSyncService(signedIn: false);
    engine = SyncEngine(
      syncService: api,
      apiClient: api.apiClient,
      assetService: AssetSyncService(syncService: api, baseDirProvider: () async => tempDir),
    );
    cubit = SyncEngineCubit(syncEngine: engine, debounceDuration: const Duration(days: 1))..start();
  });

  tearDown(() async {
    await cubit.close();
    await engine.dispose();
    await db.close();
    await locator.reset();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  testWidgets('lists conflicts and resolves poem via Keep Both with poem previews', (tester) async {
    const syncId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
    await tester.runAsync(() async {
      final localId = await db.insertPoem(
        PoemModel(
          title: 'Local Draft',
          poem: 'Local text',
          poemRich: Delta()..insert('Local text\n'),
          syncId: syncId,
          serverVersion: 1,
          isDirty: true,
          isHardDeleted: false,
        ),
      );
      expect(localId, isPositive);

      await db.upsertConflict(
        entityType: 'poem',
        syncId: syncId,
        localPayloadJson: jsonEncode({
          'syncId': syncId,
          'title': 'Local Draft',
          'poem': 'Local text',
          'poemRichJson': jsonEncode((Delta()..insert('Local text\n')).toJson()),
        }),
        serverPayloadJson: jsonEncode({
          'syncId': syncId,
          'title': 'Cloud Draft',
          'poem': 'Cloud text',
          'poemRichJson': jsonEncode((Delta()..insert('Cloud text\n')).toJson()),
          'version': 2,
        }),
        serverVersion: 2,
      );
      await _waitForConflictCount(cubit, 1);
    });

    final router = GoRouter(
      initialLocation: SyncConflictsScreen.routePath,
      routes: [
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
      BlocProvider.value(
        value: cubit,
        child: MaterialApp.router(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Local Draft'), findsOneWidget);
    await tester.tap(find.text('Local Draft'));
    await tester.pumpAndSettle();

    expect(find.text('Local Version (This Device)'), findsOneWidget);
    expect(find.text('Cloud Version (Server)'), findsOneWidget);
    expect(find.text('Local Draft'), findsOneWidget);
    expect(find.text('Cloud Draft'), findsOneWidget);
    expect(find.text('Local text'), findsOneWidget);
    expect(find.text('Cloud text'), findsOneWidget);

    await tester.tap(find.text('Keep Both'));
    await tester.runAsync(() => _waitForConflictCount(cubit, 0));
    await tester.pumpAndSettle();

    expect(find.text('All conflicts resolved!'), findsOneWidget);
    final poems = await tester.runAsync(() => db.getPoems());
    expect(poems, hasLength(2));
  });
}
