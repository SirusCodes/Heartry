import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/database/database.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/l10n/l10n_ext.dart';
import 'package:heartry/providers/locale_provider.dart';
import 'package:heartry/screens/personalize_theme/personalize_theme.dart';
import 'package:heartry/screens/sync_screen/sync_screen_helpers.dart';
import 'package:heartry/utils/theme.dart';
import 'package:heartry/widgets/poem_date_text.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/l10n_test_wrapper.dart';

void main() {
  group('LocaleNotifier', () {
    test('defaults to null when no locale override is saved', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(await container.read(localeProvider.future), isNull);
    });

    test('persists, restores, and clears locale override', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(localeProvider.future);
      await container.read(localeProvider.notifier).setLocale(const Locale('en'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(localePrefKey), 'en');
      expect(container.read(localeProvider).asData?.value, const Locale('en'));

      // Restore from a fresh container reading the same SharedPreferences.
      final restoredContainer = ProviderContainer();
      addTearDown(restoredContainer.dispose);
      expect(await restoredContainer.read(localeProvider.future), const Locale('en'));

      // Clearing removes the key from SharedPreferences and resets state to null.
      await restoredContainer.read(localeProvider.notifier).setLocale(null);
      expect(prefs.containsKey(localePrefKey), isFalse);
      expect(restoredContainer.read(localeProvider).asData?.value, isNull);
    });

    test('parses saved locale tags en, en-US, and en_IN', () async {
      for (final entry in <(String, Locale)>[
        ('en', const Locale('en')),
        ('en-US', const Locale('en', 'US')),
        ('en_IN', const Locale('en', 'IN')),
      ]) {
        SharedPreferences.setMockInitialValues({localePrefKey: entry.$1});
        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(await container.read(localeProvider.future), entry.$2, reason: 'Failed for tag ${entry.$1}');
      }
    });
  });

  group('ICU pluralization & lookupAppLocalizations', () {
    final l10n = lookupAppLocalizations(const Locale('en'));

    test('formats conflict and restore plurals accurately', () {
      expect(l10n.conflictsToResolve(1), '1 conflict to resolve');
      expect(l10n.conflictsToResolve(3), '3 conflicts to resolve');

      expect(l10n.conflictsNeedAttention(1), '1 conflict needs attention');
      expect(l10n.conflictsNeedAttention(2), '2 conflicts need attention');

      expect(l10n.restoreFoundBackups(1), 'Found 1 available backup');
      expect(l10n.restoreFoundBackups(4), 'Found 4 available backups');
    });

    test('returns welcome poem and backup notification strings with interpolation', () {
      expect(l10n.welcomePoemTitle, isNotEmpty);
      expect(l10n.welcomePoemTitle, 'Welcome!!🎉');

      final body = l10n.welcomePoemBody('Ada');
      expect(body, contains('Hey Ada, thanks for using Heartry.'));
      expect(body, contains('**Reader Mode**'));
      expect(body, contains('**Share**'));

      expect(l10n.notificationBackupChannelName, 'Backup Notifications');
      expect(l10n.notificationBackupSuccessTitle, isNotEmpty);
      expect(l10n.notificationBackupSuccessBody('Dec 31, 2026'), 'Backup successful at Dec 31, 2026');
      expect(l10n.notificationBackupFailedTitle, 'Backup failed');
      expect(l10n.notificationBackupFailedBody, isNotEmpty);
    });
  });

  group('ThemeTypeL10n', () {
    test('localizedLabel returns English strings while toString stays unchanged', () {
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(ThemeType.light.localizedLabel(l10n), 'Light');
      expect(ThemeType.dark.localizedLabel(l10n), 'Dark');
      expect(ThemeType.black.localizedLabel(l10n), 'Black');
      expect(ThemeType.system.localizedLabel(l10n), 'System Default');

      expect(ThemeType.light.toString(), 'Light');
      expect(ThemeType.dark.toString(), 'Dark');
      expect(ThemeType.black.toString(), 'Black');
      expect(ThemeType.system.toString(), 'System Default');
    });
  });

  group('formatEntityTypeLabel', () {
    test('maps SyncEntityTypes constants and leaves unknown values unchanged', () {
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(formatEntityTypeLabel(SyncEntityTypes.poem, l10n), 'Poem');
      expect(formatEntityTypeLabel(SyncEntityTypes.template, l10n), 'Template');
      expect(formatEntityTypeLabel(SyncEntityTypes.prefs, l10n), 'Preferences');
      expect(formatEntityTypeLabel('custom_entity', l10n), 'custom_entity');
    });
  });

  group('Widget localization tests', () {
    testWidgets('PersonalizeScreen renders Theme tile without Language picker', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PersonalizeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('System Default'), findsOneWidget);
      expect(find.text('Language'), findsNothing);
    });

    testWidgets('PoemDateText renders localized formatted date', (tester) async {
      final date = DateTime(2026, 7, 30, 14, 30);
      final poem = PoemModel(
        id: 1,
        title: 'Test Poem',
        poem: 'Hello world',
        poemRich: Delta()..insert('Hello world\n'),
        createdAt: date,
        lastEdit: date,
        serverVersion: 0,
        isDirty: false,
        isHardDeleted: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PoemDateText(model: poem)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(DateFormat.yMMMd('en').format(date)), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PoemDateText(model: poem, includeTime: true)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(DateFormat.yMMMd('en').add_jm().format(date)), findsOneWidget);
    });
  });
}
