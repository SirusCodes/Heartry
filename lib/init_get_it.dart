import 'package:get_it/get_it.dart';

import 'database/database.dart';
import 'providers/token_manager.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/device_service.dart';
import 'services/sync_engine.dart';
import 'services/sync_service.dart';

final locator = GetIt.instance;

void initGetIt() {
  final db = Database();
  final tokenManager = TokenManager();
  final apiClient = ApiClient(baseUrl: defaultSyncBaseUrl);
  final deviceService = DeviceService(apiClient: apiClient);
  final syncService = SyncService(apiClient: apiClient);
  final authService = AuthService(
    tokenManager: tokenManager,
    apiClient: apiClient,
    deviceService: deviceService,
    database: db,
  );
  locator.registerSingleton<Database>(db);
  final syncEngine = SyncEngine(syncService: syncService, apiClient: apiClient);

  locator.registerSingleton<TokenManager>(tokenManager);
  locator.registerSingleton<ApiClient>(apiClient);
  locator.registerSingleton<DeviceService>(deviceService);
  locator.registerSingleton<SyncService>(syncService);
  locator.registerSingleton<AuthService>(authService);
  locator.registerSingleton<SyncEngine>(syncEngine);
}
