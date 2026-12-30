import 'dart:async';
import 'dart:developer';

import 'package:drift/drift.dart';
import 'package:flutter_quill/quill_delta.dart';

import 'database_migrations.dart';
import 'open_connection.dart';
import 'tables.dart';

export 'default_templates.dart';
export 'queries/poem_queries.dart';
export 'queries/sync_queries.dart';
export 'queries/template_queries.dart';
export 'tables.dart';

part 'database.g.dart';

@DriftDatabase(tables: [Poem, Templates, SyncConflicts, SyncState])
class Database extends _$Database {
  Database([QueryExecutor? e]) : super(e ?? openConnection());

  final StreamController<void> _localChangesController = StreamController<void>.broadcast();

  Stream<void> get localChanges => _localChangesController.stream;

  void emitLocalChange() {
    if (!_localChangesController.isClosed) {
      _localChangesController.add(null);
    }
  }

  @override
  Future<void> close() async {
    await _localChangesController.close();
    await super.close();
  }

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await createFTS5();
      await createSyncIndexes();
      await prepopulateDefaultTemplates();
    },
    beforeOpen: (details) async {
      log(
        'BEFORE OPEN: WAS CREATED: ${details.wasCreated}, '
        'HAD UPGRADE: ${details.hadUpgrade}, FROM: ${details.versionBefore}, '
        'TO: ${details.versionNow}',
        name: 'Database',
      );
      await customStatement('PRAGMA foreign_keys = ON');
      final triggerRow = await customSelect(
        "SELECT sql FROM sqlite_master WHERE type='trigger' "
        "AND name='poem_fts_update';",
      ).getSingleOrNull();

      if (triggerRow != null) {
        final triggerSql = triggerRow.read<String>('sql');
        if (triggerSql.contains('UPDATE poem_fts')) {
          await recreateTriggersAndRebuildFTS();
        }
      }

      if (details.versionNow >= 8) {
        await ensureMissingSyncIds();
      }
    },
    onUpgrade: (m, from, to) async {
      log('ON UPGRADE CALLED: FROM $from TO $to', name: 'Database');
      await buildUpgradeStrategy()(m, from, to);
    },
  );
}
