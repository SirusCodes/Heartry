import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'cubits/auth/auth_cubit.dart';
import 'cubits/auth/auth_state.dart';
import 'cubits/backup_settings/backup_settings_cubit.dart';
import 'cubits/sync_engine/sync_engine_cubit.dart';
import 'database/config.dart';
import 'init_get_it.dart';
import 'l10n/app_localizations.dart';
import 'l10n/l10n_ext.dart';
import 'providers/locale_provider.dart';
import 'providers/theme_provider.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/device_service.dart';
import 'services/sync_engine.dart';
import 'services/sync_service.dart';
import 'utils/router.dart';
import 'utils/theme.dart';
import 'utils/workmanager_helper.dart';
import 'widgets/color_scheme_builder.dart';

Future<void> main() async {
  const app = ProviderScope(child: MyApp());

  if (kDebugMode) {
    WidgetsFlutterBinding.ensureInitialized();
  } else {
    SentryWidgetsFlutterBinding.ensureInitialized();
  }

  initGetIt();
  await initWorkmanager();

  if (!kReleaseMode) {
    runApp(app);
    return;
  }

  await SentryFlutter.init(
    (options) {
      options.dsn = const String.fromEnvironment("SENTRY_DSN", defaultValue: "");
      options.sendDefaultPii = true;
      options.captureNativeFailedRequests = true;
      options.tracesSampleRate = 0.5;
      options.replay.sessionSampleRate = 0.1;
      options.replay.onErrorSampleRate = 0.5;
      options.autoInitializeNativeSdk = true;
    },
    appRunner: () async {
      runApp(SentryWidget(child: app));
    },
  );
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  late final SyncService _syncService;
  late final SyncEngine _syncEngine;
  late final BackupSettingsCubit _backupSettingsCubit;
  late final AuthCubit _authCubit;
  late final SyncEngineCubit _syncEngineCubit;
  StreamSubscription<SyncPrefsAppliedEvent>? _prefsAppliedSub;
  StreamSubscription<bool>? _syncEnabledSub;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final deviceService = locator<DeviceService>();
    final authService = locator<AuthService>();
    _syncService = locator<SyncService>();
    _syncEngine = locator<SyncEngine>();
    _prefsAppliedSub = _syncEngine.prefsAppliedStream.listen((event) {
      if (!mounted) return;
      ref.invalidate(configProvider);
      if (event.themeChanged) {
        ref.invalidate(themeProvider);
      }
    });
    _syncEnabledSub = _syncEngine.syncEnabledStream.listen((enabled) {
      if (enabled) {
        unawaited(registerSyncWorkmanager());
      } else {
        unawaited(unregisterSyncWorkmanager());
      }
    });
    _syncEngineCubit = SyncEngineCubit(syncEngine: _syncEngine)..start();
    _backupSettingsCubit = BackupSettingsCubit(
      api: _syncService,
      syncEngine: _syncEngine,
      deviceService: deviceService,
      onEnableWorkmanager: registerSyncWorkmanager,
      onDisableWorkmanager: unregisterSyncWorkmanager,
    );
    _authCubit = AuthCubit(
      apiClient: locator<ApiClient>(),
      authService: authService,
      deviceService: deviceService,
      syncEngine: _syncEngine,
    );

    unawaited(_initSync());
  }

  void _onAuthStateChanged(AuthState authState) {
    if (authState is AuthAuthenticated) {
      _wasAuthenticated = true;
      unawaited(_backupSettingsCubit.refresh());
    } else if (authState is AuthUnauthenticated && _wasAuthenticated) {
      _wasAuthenticated = false;
      unawaited(_handleSignOutCleanup());
    }
  }

  Future<void> _handleSignOutCleanup() async {
    await _syncEngine.disableForSignOut();
    await unregisterSyncWorkmanager();
    await unregisterBackupWorkmanager();
    _backupSettingsCubit.reset();
    _syncEngineCubit.resetForSignOut();
  }

  Future<void> _initSync() async {
    await _authCubit.init();
    if (!mounted) return;
    if (_authCubit.state is AuthAuthenticated) {
      await _backupSettingsCubit.refresh();
      if (!mounted) return;
      if (_backupSettingsCubit.state.settings.cloudSyncEnabled) {
        await _syncEngineCubit.syncNow();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_authCubit.state is AuthAuthenticated && _backupSettingsCubit.state.settings.cloudSyncEnabled) {
        unawaited(_syncEngineCubit.syncNow());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_prefsAppliedSub?.cancel());
    unawaited(_syncEnabledSub?.cancel());
    unawaited(_authCubit.close());
    unawaited(_backupSettingsCubit.close());
    unawaited(_syncEngineCubit.close());
    unawaited(_syncEngine.dispose().whenComplete(_syncService.close));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeDetail = ref.watch(themeProvider);
    final localeOverride = ref.watch(localeProvider).asData?.value;

    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _authCubit),
        BlocProvider.value(value: _backupSettingsCubit),
        BlocProvider.value(value: _syncEngineCubit),
      ],
      child: BlocListener<AuthCubit, AuthState>(
        listener: (_, authState) => _onAuthStateChanged(authState),
        child: themeDetail.when(
          data: (theme) => ColorSchemeBuilder(
            accentColor: theme.accentColor,
            builder: (lightColorScheme, darkColorScheme) {
              return MaterialApp.router(
                locale: localeOverride,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                  FlutterQuillLocalizations.delegate,
                ],
                onGenerateTitle: (context) => context.l10n.appTitle,
                themeMode: _getThemeMode(theme.themeType),
                theme: getLightTheme(lightColorScheme),
                darkTheme: theme.themeType == ThemeType.dark
                    ? getDarkTheme(darkColorScheme)
                    : getBlackTheme(darkColorScheme),
                routerConfig: goRouter,
              );
            },
          ),
          loading: () => const Material(child: Center(child: CircularProgressIndicator())),
          error: (err, st) {
            throw Exception("$err\n${"_" * 25}\n$st");
          },
        ),
      ),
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
