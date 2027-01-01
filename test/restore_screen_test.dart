import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heartry/database/config.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/models/backup_model/backup_model.dart';
import 'package:heartry/providers/backup_restore_manager_provider.dart';
import 'package:heartry/screens/poems_screen/poems_screen.dart';
import 'package:heartry/screens/restore_screen/restore_backups_screen.dart';
import 'package:heartry/screens/restore_screen/restore_preview_screen.dart';
import 'package:heartry/screens/restore_screen/restore_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/l10n_test_wrapper.dart';
import 'restore_manager_test.dart';

GoRouter _createTestRouter({String initialLocation = RestoreScreen.routePath}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: RestoreScreen.routePath, builder: (context, state) => const RestoreScreen()),
      GoRoute(path: RestoreBackupsScreen.routePath, builder: (context, state) => const RestoreBackupsScreen()),
      GoRoute(path: RestorePreviewScreen.routePath, builder: (context, state) => const RestorePreviewScreen()),
      GoRoute(
        path: PoemScreen.routePath,
        builder: (context, state) => const Scaffold(body: Text('Home Poems Screen')),
      ),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'hasCompletedOnboarding': false});
  });

  group('Multi-screen Restore Flow Tests', () {
    testWidgets('Renders idle state on initial RestoreScreen', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RestoreScreen(),
          ),
        ),
      );

      expect(find.text('Would you like to restore a backup?'), findsOneWidget);
      expect(find.text('Check backups'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
    });

    testWidgets('Navigates to RestoreBackupsScreen when backups are found', (tester) async {
      final date = DateTime.parse('2026-07-30T10:00:00.000');
      final fakeManager = FakeBackupRestoreManagerProvider(backupsList: [('backup-1', date)]);
      final testRouter = _createTestRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [backupRestoreManagerProvider.overrideWithValue(fakeManager)],
          child: MaterialApp.router(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: testRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Trigger checkBackup
      await tester.tap(find.text('Check backups'));
      await tester.pumpAndSettle();

      expect(find.text('Available Backups'), findsOneWidget);
      expect(find.text('Backup ID: backup-1'), findsOneWidget);
      expect(find.text('Preview & Restore'), findsOneWidget);
    });

    testWidgets('Navigates to RestorePreviewScreen when Preview & Restore is tapped', (tester) async {
      final date = DateTime.parse('2026-07-30T10:00:00.000');
      final backupModel = BackupModel(
        poems: [
          PoemModel(
            id: 10,
            title: 'Sample Preview Poem',
            poem: 'Sample preview line 1\nSample line 2',
            poemRich: Delta()..insert('Sample preview line 1\n'),
            lastEdit: date,
            serverVersion: 0,
            isDirty: true,
            isHardDeleted: false,
          ),
        ],
        prefs: {},
        image: null,
      );

      final fakeManager = FakeBackupRestoreManagerProvider(backupsList: [('backup-1', date)], backupModel: backupModel);
      final testRouter = _createTestRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [backupRestoreManagerProvider.overrideWithValue(fakeManager)],
          child: MaterialApp.router(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: testRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Check backups
      await tester.tap(find.text('Check backups'));
      await tester.pumpAndSettle();

      // Step 2: Tap Preview & Restore
      await tester.tap(find.text('Preview & Restore'));
      await tester.pumpAndSettle();

      // Step 3: Verify preview screen content
      expect(find.text('Backup Content Preview'), findsOneWidget);
      expect(find.text('Sample Preview Poem'), findsOneWidget);
      expect(find.text('Sample preview line 1\nSample line 2'), findsOneWidget);
      expect(find.text('Confirm Restore'), findsOneWidget);
    });

    testWidgets('Confirm Restore navigates to PoemScreen and clears stack', (tester) async {
      final date = DateTime.parse('2026-07-30T10:00:00.000');
      final backupModel = BackupModel(
        poems: [
          PoemModel(
            id: 10,
            title: 'Sample Preview Poem',
            poem: 'Sample preview line 1',
            poemRich: Delta()..insert('Sample preview line 1\n'),
            lastEdit: date,
            serverVersion: 0,
            isDirty: true,
            isHardDeleted: false,
          ),
        ],
        prefs: {},
        image: null,
      );

      final fakeManager = FakeBackupRestoreManagerProvider(backupsList: [('backup-1', date)], backupModel: backupModel);
      final testRouter = _createTestRouter();

      final container = ProviderContainer(overrides: [backupRestoreManagerProvider.overrideWithValue(fakeManager)]);
      addTearDown(container.dispose);
      await container.read(configProvider.future);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: testRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Check backups'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Preview & Restore'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Restore'));
      await tester.pumpAndSettle();

      expect(find.text('Home Poems Screen'), findsOneWidget);
      expect(testRouter.canPop(), isFalse);
      expect(fakeManager.restoredBackupId, 'backup-1');
      expect(container.read(configProvider).value?.hasCompletedOnboarding, isTrue);
    });

    testWidgets('Confirm Restore shows error view instead of loading forever on failure', (tester) async {
      final date = DateTime.parse('2026-07-30T10:00:00.000');
      final backupModel = BackupModel(
        poems: [
          PoemModel(
            id: 10,
            title: 'Sample Preview Poem',
            poem: 'Sample preview line 1',
            poemRich: Delta()..insert('Sample preview line 1\n'),
            lastEdit: date,
            serverVersion: 0,
            isDirty: true,
            isHardDeleted: false,
          ),
        ],
        prefs: {},
        image: null,
      );

      final fakeManager = FakeBackupRestoreManagerProvider(
        backupsList: [('backup-1', date)],
        backupModel: backupModel,
        shouldThrowOnRestore: true,
      );

      final testRouter = _createTestRouter();

      final container = ProviderContainer(overrides: [backupRestoreManagerProvider.overrideWithValue(fakeManager)]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: testRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Check backups'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Preview & Restore'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Restore'));
      await tester.pumpAndSettle();

      expect(fakeManager.restoredBackupId, 'backup-1');
      expect(find.textContaining('Restore error'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}
