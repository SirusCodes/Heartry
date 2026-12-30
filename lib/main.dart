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
import 'providers/theme_provider.dart';
import 'providers/token_manager.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/device_service.dart';
import 'services/sync_service.dart';
import 'services/sync_engine.dart';
import 'utils/router.dart';
import 'utils/theme.dart';
import 'utils/workmanager_helper.dart';
import 'widgets/color_scheme_builder.dart';

Future<void> main() async {
  SentryWidgetsFlutterBinding.ensureInitialized();

  initGetIt();
  await initWorkmanager();

  await SentryFlutter.init((options) {
    options.dsn = const String.fromEnvironment("SENTRY_DSN", defaultValue: "");
    options.sendDefaultPii = true;
    options.captureNativeFailedRequests = true;
    options.tracesSampleRate = 0.5;
    options.replay.sessionSampleRate = 0.1;
    options.replay.onErrorSampleRate = 0.5;
    options.autoInitializeNativeSdk = true;
    options.debug = kDebugMode;
  }, appRunner: () => runApp(SentryWidget(child: const ProviderScope(child: MyApp()))));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  late final ApiClient _apiClient;
  late final SyncService _syncApiClient;
  late final SyncEngine _syncEngine;
  late final BackupSettingsCubit _backupSettingsCubit;
  late final AuthCubit _authCubit;
  late final SyncEngineCubit _syncEngineCubit;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _apiClient = ApiClient(baseUrl: defaultSyncBaseUrl);
    final deviceService = DeviceService(apiClient: _apiClient);
    _syncApiClient = SyncService(apiClient: _apiClient);
    final authService = AuthService(
      tokenManager: ref.read(tokenManagerProvider),
      apiClient: _apiClient,
      deviceService: deviceService,
    );
    if (!locator.isRegistered<AuthService>()) {
      locator.registerSingleton<AuthService>(authService);
    }
    _syncEngine = SyncEngine(
      apiClient: _syncApiClient,
      hasSession: _apiClient.hasSession,
      onPrefsApplied: () {
        if (!mounted) return;
        ref.invalidate(configProvider);
      },
      onThemePrefsApplied: () {
        if (!mounted) return;
        ref.invalidate(themeProvider);
      },
      onRegisterWorkmanager: registerSyncWorkmanager,
      onUnregisterWorkmanager: unregisterSyncWorkmanager,
    );
    _syncEngineCubit = SyncEngineCubit(syncEngine: _syncEngine)..start();
    _backupSettingsCubit = BackupSettingsCubit(
      api: _syncApiClient,
      syncEngine: _syncEngine,
      deviceService: deviceService,
      onEnableWorkmanager: registerSyncWorkmanager,
      onDisableWorkmanager: unregisterSyncWorkmanager,
    );
    _authCubit = AuthCubit(authService: authService, deviceService: deviceService);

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
    await _syncEngine.clearLocalDataForSignOut();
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
    unawaited(_authCubit.close());
    unawaited(_backupSettingsCubit.close());
    unawaited(_syncEngineCubit.close());
    unawaited(_syncEngine.dispose().whenComplete(_syncApiClient.close));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeDetail = ref.watch(themeProvider);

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
                localizationsDelegates: const [FlutterQuillLocalizations.delegate],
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
