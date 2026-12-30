import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

const _uuid = Uuid();

String _resolveTemplateSyncId(String? preferred, [String? fallback]) {
  if (preferred != null && preferred.isNotEmpty) return preferred;
  if (fallback != null && fallback.isNotEmpty) return fallback;
  return _uuid.v4();
}

extension TemplateQueries on Database {
  Future<List<TemplateModel>> getTemplates() => (select(templates)..where((tbl) => tbl.deletedAt.isNull())).get();

  Stream<List<TemplateModel>> getTemplatesStream() =>
      (select(templates)..where((tbl) => tbl.deletedAt.isNull())).watch();

  Future<int> insertTemplate(TemplateModel model) async {
    final now = DateTime.now().toUtc();
    final id = await into(
      templates,
    ).insert(model.copyWith(syncId: Value(_resolveTemplateSyncId(model.syncId)), updatedAt: Value(now), isDirty: true));
    emitLocalChange();
    return id;
  }

  Future<bool> updateTemplate(TemplateModel model) async {
    final id = model.id;
    if (id == null) return false;
    final now = DateTime.now().toUtc();
    final count = await transaction(() async {
      final existing = await (select(templates)..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
      if (existing == null) return 0;
      return (update(templates)..where((tbl) => tbl.id.equals(id))).write(
        TemplatesCompanion(
          name: Value(model.name),
          data: Value(model.data),
          isDefault: Value(model.isDefault),
          syncId: Value(_resolveTemplateSyncId(existing.syncId, model.syncId)),
          updatedAt: Value(now),
          deletedAt: Value(model.deletedAt?.toUtc()),
          serverVersion: Value(existing.serverVersion),
          isDirty: const Value(true),
        ),
      );
    });
    if (count > 0) emitLocalChange();
    return count > 0;
  }

  Future<int> deleteTemplate(TemplateModel model) async {
    final id = model.id;
    if (id == null) return 0;
    final now = DateTime.now().toUtc();
    final result = await transaction(() async {
      final deleted = await (delete(templates)..where((tbl) => tbl.id.equals(id) & tbl.serverVersion.equals(0))).go();
      if (deleted > 0) return deleted;

      return (update(templates)..where((tbl) => tbl.id.equals(id) & tbl.serverVersion.isBiggerThanValue(0))).write(
        TemplatesCompanion(deletedAt: Value(now), updatedAt: Value(now), isDirty: const Value(true)),
      );
    });
    if (result > 0) emitLocalChange();
    return result;
  }

  Future<void> insertBatchTemplates(List<TemplateModel> models) async {
    if (models.isEmpty) return;
    final now = DateTime.now().toUtc();
    await batch((batch) {
      batch.insertAll(
        templates,
        models.map(
          (m) => m.copyWith(
            syncId: Value(_resolveTemplateSyncId(m.syncId)),
            updatedAt: Value(m.updatedAt?.toUtc() ?? now),
            serverVersion: 0,
            isDirty: true,
          ),
        ),
      );
    });
    emitLocalChange();
  }

  Future<void> deleteAllTemplates() async {
    final count = await delete(templates).go();
    if (count > 0) emitLocalChange();
  }
}
