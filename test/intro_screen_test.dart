import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:heartry/screens/intro_screen/intro_screen.dart';
import 'package:heartry/utils/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/l10n_test_wrapper.dart';

Widget _buildIntroTestApp({ThemeData? theme}) {
  final router = GoRouter(
    initialLocation: IntroScreen.routePath,
    routes: [
      GoRoute(path: IntroScreen.routePath, builder: (_, _) => const IntroScreen()),
      GoRoute(
        path: '/sync-setup',
        builder: (_, state) => Scaffold(body: Text('SYNC_SETUP:${state.uri.queryParameters['onboarding']}')),
      ),
    ],
  );

  return MaterialApp.router(
    theme: theme ?? getLightTheme(heartryLightColorScheme),
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: router,
  );
}

void main() {
  testWidgets('renders welcome slide and advances through feature slides to sync setup', (tester) async {
    await tester.pumpWidget(_buildIntroTestApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Heart + Poetry = Heartry'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Write & Share Beautifully'), findsOneWidget);
    expect(find.text('Distraction-free writing'), findsOneWidget);
    expect(find.text('Reader Mode'), findsOneWidget);
    expect(find.text('Poem images & templates'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Always Safe & In Sync'), findsOneWidget);
    expect(find.text('Heartry Cloud Sync'), findsOneWidget);
    expect(find.text('Google Drive backups'), findsOneWidget);
    expect(find.text('Offline-first & private'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Write & Share Beautifully'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('SYNC_SETUP:true'), findsOneWidget);
  });

  testWidgets('Skip navigates directly to onboarding sync setup', (tester) async {
    await tester.pumpWidget(_buildIntroTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('SYNC_SETUP:true'), findsOneWidget);
  });

  testWidgets('respects dark theme color scheme', (tester) async {
    await tester.pumpWidget(_buildIntroTestApp(theme: getDarkTheme(heartryDarkColorScheme)));
    await tester.pumpAndSettle();

    final scaffoldContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffoldContext).brightness, Brightness.dark);
    expect(find.text('Welcome!'), findsOneWidget);
  });
}
