import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

const _uuid = Uuid();

String _resolveSyncId(String? preferred, [String? fallback]) {
  if (preferred != null && preferred.isNotEmpty) return preferred;
  if (fallback != null && fallback.isNotEmpty) return fallback;
  return _uuid.v4();
}

extension PoemQueries on Database {
  Future<List<PoemModel>> searchPoems(String query) async {
    final sanitized = query.trim().replaceFirst(RegExp(r'\*+$'), '').trim();
    if (sanitized.isEmpty) {
      return [];
    }
    final escapedQuery = sanitized.replaceAll('"', '""');
    final ftsQuery = '"$escapedQuery"*';

    return customSelect(
      'SELECT p.* FROM poem as p JOIN poem_fts as fts ON p.id = fts.rowid '
      'WHERE p.deleted_at IS NULL AND p.is_hard_deleted = 0 '
      'AND poem_fts MATCH ? ORDER BY rank LIMIT 10',
      variables: [Variable<String>(ftsQuery)],
      readsFrom: {poem},
    ).map((row) => poem.map(row.data)).get();
  }

  Stream<List<PoemModel>> get getPoemStream =>
      (select(poem)
            ..where((tbl) => tbl.deletedAt.isNull() & tbl.isHardDeleted.equals(false))
            ..orderBy([(u) => OrderingTerm.desc(u.lastEdit)]))
          .watch();

  Stream<List<PoemModel>> get getBin =>
      (select(poem)
            ..where((tbl) => tbl.deletedAt.isNotNull() & tbl.isHardDeleted.equals(false))
            ..orderBy([(u) => OrderingTerm.desc(u.deletedAt)]))
          .watch();

  Future<List<PoemModel>> getBinPoems() =>
      (select(poem)..where((tbl) => tbl.deletedAt.isNotNull() & tbl.isHardDeleted.equals(false))).get();

  Future<List<PoemModel>> getPoems() =>
      (select(poem)
            ..where((tbl) => tbl.deletedAt.isNull() & tbl.isHardDeleted.equals(false))
            ..orderBy([(u) => OrderingTerm.desc(u.lastEdit)]))
          .get();

  Future<PoemModel?> getPoemById(int id) => (select(poem)..where((tbl) => tbl.id.equals(id))).getSingleOrNull();

  Future<void> insertBatchPoems(List<PoemModel> models) async {
    if (models.isEmpty) return;
    final now = DateTime.now().toUtc();
    await batch((batch) {
      batch.insertAll(
        poem,
        models.map(
          (m) => m.copyWith(
            syncId: Value(_resolveSyncId(m.syncId)),
            updatedAt: Value(m.updatedAt?.toUtc() ?? now),
            serverVersion: 0,
            isDirty: true,
            isHardDeleted: false,
          ),
        ),
      );
    });
    emitLocalChange();
  }

  Future<int> deleteAllPoems() async {
    final count = await delete(poem).go();
    if (count > 0) emitLocalChange();
    return count;
  }

  Future<int> insertPoem(PoemModel model) async {
    final now = DateTime.now().toUtc();
    final id = await into(poem).insert(
      model.copyWith(
        syncId: Value(_resolveSyncId(model.syncId)),
        createdAt: Value(model.createdAt?.toUtc() ?? now),
        lastEdit: Value(model.lastEdit?.toUtc() ?? now),
        updatedAt: Value(now),
        isDirty: true,
        isHardDeleted: false,
      ),
    );
    emitLocalChange();
    return id;
  }

  Future<int> updatePoem(PoemModel model) async {
    final id = model.id;
    if (id == null) return 0;
    final now = DateTime.now().toUtc();
    final count = await transaction(() async {
      final existing = await (select(poem)..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
      if (existing == null) return 0;
      final resolvedSyncId = _resolveSyncId(existing.syncId, model.syncId);
      return (update(poem)..where((tbl) => tbl.id.equals(id))).write(
        PoemCompanion(
          title: Value(model.title),
          poem: Value(model.poem),
          poemRich: Value(model.poemRich),
          createdAt: Value(model.createdAt?.toUtc()),
          lastEdit: Value(model.lastEdit?.toUtc()),
          deletedAt: Value(model.deletedAt?.toUtc()),
          syncId: Value(resolvedSyncId),
          updatedAt: Value(now),
          serverVersion: Value(existing.serverVersion),
          isDirty: const Value(true),
          isHardDeleted: Value(model.isHardDeleted),
        ),
      );
    });
    if (count > 0) emitLocalChange();
    return count;
  }

  Future<int> softDeletePoem(PoemModel model) {
    final now = DateTime.now().toUtc();
    final updatedModel = model.copyWith(deletedAt: Value(now), updatedAt: Value(now), isDirty: true);
    return updatePoem(updatedModel);
  }

  Future<int> deletePoem(PoemModel model) => hardDeletePoems([model]);

  Future<int> softDeletePoems(Iterable<PoemModel> models) async {
    final ids = models.map((e) => e.id).whereType<int>().toList();
    if (ids.isEmpty) return 0;
    final now = DateTime.now().toUtc();
    final count = await (update(poem)..where((tbl) => tbl.id.isIn(ids))).write(
      PoemCompanion(deletedAt: Value(now), updatedAt: Value(now), isDirty: const Value(true)),
    );
    if (count > 0) emitLocalChange();
    return count;
  }

  Future<int> restorePoems(Iterable<PoemModel> models) async {
    final ids = models.map((e) => e.id).whereType<int>().toList();
    if (ids.isEmpty) return 0;
    final now = DateTime.now().toUtc();
    final count = await (update(poem)..where((tbl) => tbl.id.isIn(ids))).write(
      PoemCompanion(
        deletedAt: const Value(null),
        isHardDeleted: const Value(false),
        updatedAt: Value(now),
        isDirty: const Value(true),
      ),
    );
    if (count > 0) emitLocalChange();
    return count;
  }

  Future<int> deleteBinAfter30Days() async {
    final pastDate = DateTime.now().toUtc().subtract(const Duration(days: 30));
    final expired = await (select(
      poem,
    )..where((tbl) => tbl.deletedAt.isSmallerOrEqualValue(pastDate) & tbl.isHardDeleted.equals(false))).get();
    if (expired.isEmpty) return 0;
    return hardDeletePoems(expired);
  }

  Future<int> hardDeletePoems(Iterable<PoemModel> models) async {
    final ids = models.map((e) => e.id).whereType<int>().toList();
    if (ids.isEmpty) return 0;

    final now = DateTime.now().toUtc();
    var affected = 0;
    await transaction(() async {
      affected += await (delete(poem)..where((t) => t.id.isIn(ids) & t.serverVersion.equals(0))).go();
      affected += await (update(poem)..where((t) => t.id.isIn(ids) & t.serverVersion.isBiggerThanValue(0))).write(
        PoemCompanion(
          deletedAt: Value(now),
          isHardDeleted: const Value(true),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
    });
    if (affected > 0) emitLocalChange();
    return affected;
  }
}
