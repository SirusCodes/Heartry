import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'init_get_it.dart';
import 'providers/theme_provider.dart';
import 'utils/router.dart';
import 'utils/theme.dart';
import 'utils/workmanager_helper.dart';
import 'widgets/color_scheme_builder.dart';

Future<void> main() async {
  SentryWidgetsFlutterBinding.ensureInitialized();

  initGetIt();
  initWorkmanager();

  await SentryFlutter.init(
    (options) {
      options.dsn = const String.fromEnvironment(
        "SENTRY_DSN",
        defaultValue: "",
      );
      // Adds request headers and IP for users, for more info visit:
      // https://docs.sentry.io/platforms/dart/guides/flutter/data-management/data-collected/
      options.sendDefaultPii = true;
      options.captureNativeFailedRequests = true;
      // Set tracesSampleRate to 1.0 to capture 100% of transactions for tracing
      // We recommend adjusting this value in production.
      options.tracesSampleRate = 0.5;
      // Configure Session Replay
      options.replay.sessionSampleRate = 0.1;
      options.replay.onErrorSampleRate = 0.5;
      options.autoInitializeNativeSdk = true;
      options.debug = kDebugMode;
    },
    appRunner: () =>
        runApp(SentryWidget(child: const ProviderScope(child: MyApp()))),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final themeDetail = ref.watch(themeProvider);

        return themeDetail.when(
          data: (theme) => ColorSchemeBuilder(
            accentColor: theme.accentColor,
            builder: (lightColorScheme, darkColorScheme) {
              return MaterialApp.router(
                localizationsDelegates: const [
                  FlutterQuillLocalizations.delegate,
                ],
                title: "Heartry",
                themeMode: _getThemeMode(theme.themeType),
                theme: getLightTheme(lightColorScheme),
                darkTheme: theme.themeType == ThemeType.dark
                    ? getDarkTheme(darkColorScheme)
                    : getBlackTheme(darkColorScheme),
                routerConfig: goRouter,
              );
            },
          ),
          loading: () =>
              const Material(child: Center(child: CircularProgressIndicator())),
          error: (err, st) {
            throw Exception("$err\n${"_" * 25}\nst");
          },
        );
      },
    );
  }

  ThemeMode _getThemeMode(ThemeType theme) {
    switch (theme) {
      case ThemeType.light:
        return ThemeMode.light;
      case ThemeType.dark:
      case ThemeType.black:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
