import 'dart:convert';
import 'dart:developer';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'database.steps.dart';

const _uuid = Uuid();

extension DatabaseMigrations on Database {
  OnUpgrade buildUpgradeStrategy() {
    return stepByStep(
      from1To2: (m, schema) async {
        // Drift executes onUpgrade inside a transaction, where SQLite ignores PRAGMA foreign_keys.
        // To update default type of lastEdit column
        // ignore: experimental_member_use
        await m.alterTable(TableMigration(schema.poem));

        await createFTSTableIfNotExist();
      },
      from2To3: (m, schema) async {
        log('RUNNING MIGRATION from2To3', name: 'Database');
        await createFTSTableIfNotExist();
      },
      from3To4: (m, schema) async {
        log('RUNNING MIGRATION from3To4', name: 'Database');
        await createFTSTableIfNotExist();

        if (!await columnExists('poem', 'deleted_at')) {
          await m.addColumn(schema.poem, schema.poem.deletedAt);
        }
      },
      from4To5: (m, schema) async {
        log('RUNNING MIGRATION from4To5', name: 'Database');
        if (!await tableExists('templates')) {
          await m.createTable(schema.templates);
          await prepopulateDefaultTemplatesLegacy();
        }
      },
      from5To6: (m, schema) async {
        log('RUNNING MIGRATION from5To6', name: 'Database');
        if (!await columnExists('poem', 'poem_rich')) {
          await m.addColumn(schema.poem, schema.poem.poemRich);
        } else {
          log('poem_rich column already exists, skipping addColumn', name: 'Database');
        }

        // Migrate existing rows in Dart
        final rows = await customSelect('SELECT id, poem FROM poem').get();
        for (final row in rows) {
          final id = row.read<int>('id');
          final rawPoem = row.read<String>('poem');
          log('MIGRATED id: $id', name: 'Database');

          final deltaJson = jsonEncode([
            {'insert': rawPoem.endsWith('\n') ? rawPoem : '$rawPoem\n'},
          ]);

          await customStatement(
            'UPDATE poem SET poem_rich = jsonb(?) WHERE id = ?'
            ' AND (poem_rich IS NULL OR poem_rich = X\'0b\')',
            [deltaJson, id],
          );
        }
      },
      from6To7: (m, schema) async {
        log('RUNNING MIGRATION from6To7', name: 'Database');
        if (!await columnExists('poem', 'created_at')) {
          await m.addColumn(schema.poem, schema.poem.createdAt);
          await customStatement('UPDATE poem SET created_at = last_edit WHERE created_at IS NULL');
        }
      },
      from7To8: (m, schema) async {
        log('RUNNING MIGRATION from7To8', name: 'Database');
        final hadPoemServerVersion = await columnExists('poem', 'server_version');
        final hadPoemIsDirty = await columnExists('poem', 'is_dirty');
        final hadPoemIsHardDeleted = await columnExists('poem', 'is_hard_deleted');

        if (!await columnExists('poem', 'sync_id')) {
          await m.addColumn(schema.poem, schema.poem.syncId);
        }
        if (!await columnExists('poem', 'updated_at')) {
          await m.addColumn(schema.poem, schema.poem.updatedAt);
        }
        if (!hadPoemServerVersion) {
          await m.addColumn(schema.poem, schema.poem.serverVersion);
        }
        if (!hadPoemIsDirty) {
          await m.addColumn(schema.poem, schema.poem.isDirty);
        }
        if (!hadPoemIsHardDeleted) {
          await m.addColumn(schema.poem, schema.poem.isHardDeleted);
        }

        final hadTemplateServerVersion = await columnExists('templates', 'server_version');
        final hadTemplateIsDirty = await columnExists('templates', 'is_dirty');

        if (!await columnExists('templates', 'sync_id')) {
          await m.addColumn(schema.templates, schema.templates.syncId);
        }
        if (!await columnExists('templates', 'updated_at')) {
          await m.addColumn(schema.templates, schema.templates.updatedAt);
        }
        if (!await columnExists('templates', 'deleted_at')) {
          await m.addColumn(schema.templates, schema.templates.deletedAt);
        }
        if (!hadTemplateServerVersion) {
          await m.addColumn(schema.templates, schema.templates.serverVersion);
        }
        if (!hadTemplateIsDirty) {
          await m.addColumn(schema.templates, schema.templates.isDirty);
        }

        if (!await tableExists('sync_conflicts')) {
          await m.createTable(schema.syncConflicts);
        }
        if (!await tableExists('sync_state')) {
          await m.createTable(schema.syncState);
        }

        final poemRows = await customSelect(
          'SELECT id, last_edit, created_at, deleted_at, sync_id, updated_at, '
          'server_version, is_dirty, is_hard_deleted FROM poem',
        ).get();
        final assignedPoemSyncIds = <String>{};
        final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
        for (final row in poemRows) {
          final id = row.read<int>('id');
          final existingSyncId = row.readNullable<String>('sync_id');
          final existingUpdatedAt = row.readNullable<int>('updated_at');
          final lastEdit = row.readNullable<int>('last_edit');
          final createdAt = row.readNullable<int>('created_at');
          final deletedAt = row.readNullable<int>('deleted_at');
          final existingServerVersion = row.readNullable<int>('server_version');
          final existingIsDirty = row.readNullable<int>('is_dirty');
          final existingIsHardDeleted = row.readNullable<int>('is_hard_deleted');

          final syncId =
              (existingSyncId != null && existingSyncId.isNotEmpty && !assignedPoemSyncIds.contains(existingSyncId))
              ? existingSyncId
              : _uuid.v4();
          assignedPoemSyncIds.add(syncId);

          final updatedAt = existingUpdatedAt ?? deletedAt ?? lastEdit ?? createdAt ?? nowSec;
          final serverVersion = (hadPoemServerVersion && existingServerVersion != null) ? existingServerVersion : 0;
          final isDirty = (hadPoemIsDirty && existingIsDirty != null) ? existingIsDirty : 1;
          final isHardDeleted = (hadPoemIsHardDeleted && existingIsHardDeleted != null) ? existingIsHardDeleted : 0;
          await customStatement(
            'UPDATE poem SET sync_id = ?, updated_at = ?, '
            'server_version = ?, is_dirty = ?, is_hard_deleted = ? '
            'WHERE id = ?',
            [syncId, updatedAt, serverVersion, isDirty, isHardDeleted, id],
          );
        }

        final templateRows = await customSelect(
          'SELECT id, name, is_default, sync_id, updated_at, server_version, is_dirty FROM templates',
        ).get();
        final assignedTemplateSyncIds = <String>{};
        for (final row in templateRows) {
          final id = row.read<int>('id');
          final name = row.read<String>('name');
          final isDefault = row.read<int>('is_default') == 1;
          final existingSyncId = row.readNullable<String>('sync_id');
          final existingUpdatedAt = row.readNullable<int>('updated_at');
          final existingServerVersion = row.readNullable<int>('server_version');
          final existingIsDirty = row.readNullable<int>('is_dirty');

          String syncId;
          var matchedUnclaimedDefault = false;
          if (existingSyncId != null &&
              existingSyncId.isNotEmpty &&
              !assignedTemplateSyncIds.contains(existingSyncId)) {
            syncId = existingSyncId;
          } else {
            final byName = isDefault ? defaultTemplateSyncIdsByName[name] : null;
            if (byName != null && !assignedTemplateSyncIds.contains(byName)) {
              syncId = byName;
              matchedUnclaimedDefault = true;
            } else {
              syncId = _uuid.v4();
            }
          }
          assignedTemplateSyncIds.add(syncId);

          final updatedAt = existingUpdatedAt ?? nowSec;
          final serverVersion = (hadTemplateServerVersion && existingServerVersion != null) ? existingServerVersion : 0;
          final isDirty = (hadTemplateIsDirty && existingIsDirty != null)
              ? existingIsDirty
              : (matchedUnclaimedDefault ? 0 : 1);
          await customStatement(
            'UPDATE templates SET sync_id = ?, updated_at = ?, '
            'server_version = ?, is_dirty = ? WHERE id = ?',
            [syncId, updatedAt, serverVersion, isDirty, id],
          );
        }

        await createSyncIndexes();
      },
    );
  }

  Future<void> ensureMissingSyncIds() async {
    final missingPoems = await (select(poem)..where((t) => t.syncId.isNull() | t.syncId.equals(''))).get();
    for (final row in missingPoems) {
      await (update(poem)..where((t) => t.id.equals(row.id!))).write(PoemCompanion(syncId: Value(_uuid.v4())));
    }

    final missingTemplates = await (select(templates)..where((t) => t.syncId.isNull() | t.syncId.equals(''))).get();
    for (final row in missingTemplates) {
      await (update(
        templates,
      )..where((t) => t.id.equals(row.id!))).write(TemplatesCompanion(syncId: Value(_uuid.v4())));
    }
  }

  Future<void> createSyncIndexes() async {
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS poem_sync_id_unique '
      'ON poem(sync_id) WHERE sync_id IS NOT NULL;',
    );
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS templates_sync_id_unique '
      'ON templates(sync_id) WHERE sync_id IS NOT NULL;',
    );
  }

  Future<bool> columnExists(String tableName, String columnName) async {
    final result = await customSelect(
      'SELECT 1 FROM pragma_table_info(?) WHERE name = ? LIMIT 1',
      variables: [Variable<String>(tableName), Variable<String>(columnName)],
    ).get();
    return result.isNotEmpty;
  }

  Future<bool> tableExists(String tableName) async {
    final result = await customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?;",
      variables: [Variable<String>(tableName)],
    ).get();
    return result.isNotEmpty;
  }

  Future<void> createFTSTableIfNotExist() async {
    final ftsExists = await customSelect("SELECT name FROM sqlite_master WHERE type='table' AND name='poem_fts';")
        .get();

    if (ftsExists.isEmpty) {
      await createFTS5();
    }
  }

  Future<void> createFTS5() async {
    await transaction(() async {
      await customStatement('''
          CREATE VIRTUAL TABLE IF NOT EXISTS poem_fts USING fts5(
            title,
            poem,
            content='poem',
            content_rowid='id'
          );
        ''');

      await customStatement('INSERT INTO poem_fts(poem_fts) VALUES(\'rebuild\')');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_insert AFTER INSERT ON poem BEGIN
            INSERT INTO poem_fts(rowid, title, poem)
            VALUES (new.id, new.title, new.poem);
          END;
        ''');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_update AFTER UPDATE ON poem BEGIN
            INSERT INTO poem_fts(poem_fts, rowid, title, poem)
            VALUES ('delete', old.id, old.title, old.poem);
            INSERT INTO poem_fts(rowid, title, poem)
            VALUES (new.id, new.title, new.poem);
          END;
        ''');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_delete AFTER DELETE ON poem BEGIN
            INSERT INTO poem_fts(poem_fts, rowid, title, poem)
            VALUES ('delete', old.id, old.title, old.poem);
          END;
        ''');
    });
  }

  Future<void> recreateTriggersAndRebuildFTS() async {
    await transaction(() async {
      await customStatement('DROP TRIGGER IF EXISTS poem_fts_insert;');
      await customStatement('DROP TRIGGER IF EXISTS poem_fts_update;');
      await customStatement('DROP TRIGGER IF EXISTS poem_fts_delete;');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_insert AFTER INSERT ON poem BEGIN
            INSERT INTO poem_fts(rowid, title, poem)
            VALUES (new.id, new.title, new.poem);
          END;
        ''');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_update AFTER UPDATE ON poem BEGIN
            INSERT INTO poem_fts(poem_fts, rowid, title, poem)
            VALUES ('delete', old.id, old.title, old.poem);
            INSERT INTO poem_fts(rowid, title, poem)
            VALUES (new.id, new.title, new.poem);
          END;
        ''');

      await customStatement('''
          CREATE TRIGGER IF NOT EXISTS poem_fts_delete AFTER DELETE ON poem BEGIN
            INSERT INTO poem_fts(poem_fts, rowid, title, poem)
            VALUES ('delete', old.id, old.title, old.poem);
          END;
        ''');

      await customStatement('INSERT INTO poem_fts(poem_fts) VALUES(\'rebuild\');');
    });
  }

  Future<void> prepopulateDefaultTemplatesLegacy() async {
    const defaults = [
      (1, 'Solid Background', solidBackgroundTemplate),
      (2, 'Gradient Background', gradientBackgroundTemplate),
      (3, 'Gradient Bubble Overlay', gradientBubbleOverlayTemplate),
      (4, 'Solid Bubble Overlay', solidBubbleOverlayTemplate),
      (5, 'Image Background', imageBackgroundTemplate),
    ];
    for (final (id, name, data) in defaults) {
      await customStatement(
        'INSERT OR REPLACE INTO templates (id, name, data, is_default) '
        'VALUES (?, ?, ?, 1)',
        [id, name, data],
      );
    }
  }

  Future<void> prepopulateDefaultTemplates() async {
    final now = DateTime.now().toUtc();
    final defaultTemplates = [
      TemplateModel(
        id: 1,
        name: 'Solid Background',
        data: solidBackgroundTemplate,
        isDefault: true,
        syncId: defaultTemplateSyncIds[1],
        updatedAt: now,
        serverVersion: 0,
        isDirty: false,
      ),
      TemplateModel(
        id: 2,
        name: 'Gradient Background',
        data: gradientBackgroundTemplate,
        isDefault: true,
        syncId: defaultTemplateSyncIds[2],
        updatedAt: now,
        serverVersion: 0,
        isDirty: false,
      ),
      TemplateModel(
        id: 3,
        name: 'Gradient Bubble Overlay',
        data: gradientBubbleOverlayTemplate,
        isDefault: true,
        syncId: defaultTemplateSyncIds[3],
        updatedAt: now,
        serverVersion: 0,
        isDirty: false,
      ),
      TemplateModel(
        id: 4,
        name: 'Solid Bubble Overlay',
        data: solidBubbleOverlayTemplate,
        isDefault: true,
        syncId: defaultTemplateSyncIds[4],
        updatedAt: now,
        serverVersion: 0,
        isDirty: false,
      ),
      TemplateModel(
        id: 5,
        name: 'Image Background',
        data: imageBackgroundTemplate,
        isDefault: true,
        syncId: defaultTemplateSyncIds[5],
        updatedAt: now,
        serverVersion: 0,
        isDirty: false,
      ),
    ];

    await batch((batch) {
      batch.insertAll(templates, defaultTemplates, mode: InsertMode.insertOrReplace);
    });
  }
}
