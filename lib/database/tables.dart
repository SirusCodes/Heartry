import 'package:drift/drift.dart';
import 'package:flutter_quill/quill_delta.dart';

final poemRichConverter = TypeConverter.jsonb<Delta>(
  fromJson: (json) {
    if (json is List) {
      return Delta.fromJson(json);
    }
    return Delta();
  },
  toJson: (delta) => delta.toJson(),
);

@DataClassName("PoemModel")
class Poem extends Table {
  IntColumn get id => integer().nullable().autoIncrement()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get lastEdit => dateTime().nullable().withDefault(currentDateAndTime)();
  TextColumn get title => text().withDefault(const Constant(""))();
  TextColumn get poem => text()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BlobColumn get poemRich => blob().withDefault(Constant(Uint8List.fromList([11]))).map(poemRichConverter)();
  TextColumn get syncId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();
  BoolColumn get isHardDeleted => boolean().withDefault(const Constant(false))();
}

@DataClassName("TemplateModel")
class Templates extends Table {
  IntColumn get id => integer().nullable().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get data => text()(); // Stores recursive JSON layer tree
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  TextColumn get syncId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get serverVersion => integer().withDefault(const Constant(0))();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();
}

@DataClassName("SyncConflictModel")
class SyncConflicts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()(); // 'poem' | 'template' | 'prefs'
  TextColumn get syncId => text()();
  TextColumn get localPayloadJson => text()();
  TextColumn get serverPayloadJson => text()();
  IntColumn get serverVersion => integer()();
  DateTimeColumn get detectedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {entityType, syncId},
  ];
}

// TODO: Move everything from shared prefs to this table, and remove the shared prefs dependency from SyncEngine
@DataClassName("SyncStateEntry")
class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
