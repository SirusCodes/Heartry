import '../../database/database.dart';
import '../../init_get_it.dart';
import '../sync_service.dart';
import 'sync_entity_handlers.dart';
import 'sync_settings_store.dart';

class SyncPullRunner {
  SyncPullRunner({
    required SyncService apiClient,
    required SyncSettingsStore settingsStore,
    required SyncEntityHandlers entityHandlers,
  }) : _api = apiClient,
       _settings = settingsStore,
       _handlers = entityHandlers;

  static const int _pageLimit = 50;

  final Database _db = locator<Database>();
  final SyncService _api;
  final SyncSettingsStore _settings;
  final SyncEntityHandlers _handlers;

  Future<void> pullAllPages() async {
    var cursor = await _settings.getCursor();
    var isResetPull = false;
    final livePoemIds = <String>{};
    final liveTemplateIds = <String>{};

    while (true) {
      final page = await _api.pullChanges(cursor: cursor, limit: _pageLimit, reset: isResetPull);
      await _settings.cacheBackupSettings(page.backupSettings);

      if (page.resetRequired) {
        if (isResetPull) {
          throw StateError('Server requested sync reset repeatedly during an active reset pull');
        }
        // Reset sentinel response: switch to cursor=0 & reset=1 and discard in-memory state.
        isResetPull = true;
        cursor = 0;
        livePoemIds.clear();
        liveTemplateIds.clear();
        continue;
      }

      for (final poem in page.poems) {
        if (!poem.isHardDeleted) livePoemIds.add(poem.syncId);
        await _handlers.applyPulledPoem(poem);
      }

      for (final template in page.templates) {
        if (template.deletedAt == null) liveTemplateIds.add(template.syncId);
        await _handlers.applyPulledTemplate(template);
      }

      if (page.prefs != null) {
        await _handlers.applyPulledPrefs(page.prefs!);
      }

      cursor = page.nextCursor;
      if (!isResetPull) {
        await _settings.setCursor(cursor);
      }

      if (!page.hasMore) break;
    }

    if (isResetPull) {
      await _db.transaction(() async {
        await _db.reconcileResetPoems(livePoemIds);
        await _db.reconcileResetTemplates(liveTemplateIds);
        await _settings.setCursor(cursor);
      });
    }
  }
}
