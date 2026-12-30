// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $PoemTable extends Poem with TableInfo<$PoemTable, PoemModel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PoemTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    true,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastEditMeta = const VerificationMeta('lastEdit');
  @override
  late final GeneratedColumn<DateTime> lastEdit = GeneratedColumn<DateTime>(
    'last_edit',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(""),
  );
  static const VerificationMeta _poemMeta = const VerificationMeta('poem');
  @override
  late final GeneratedColumn<String> poem = GeneratedColumn<String>(
    'poem',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Delta, Uint8List> poemRich = GeneratedColumn<Uint8List>(
    'poem_rich',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
    defaultValue: Constant(Uint8List.fromList([11])),
  ).withConverter<Delta>($PoemTable.$converterpoemRich);
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta('serverVersion');
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDirtyMeta = const VerificationMeta('isDirty');
  @override
  late final GeneratedColumn<bool> isDirty = GeneratedColumn<bool>(
    'is_dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_dirty" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isHardDeletedMeta = const VerificationMeta('isHardDeleted');
  @override
  late final GeneratedColumn<bool> isHardDeleted = GeneratedColumn<bool>(
    'is_hard_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_hard_deleted" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    lastEdit,
    title,
    poem,
    deletedAt,
    poemRich,
    syncId,
    updatedAt,
    serverVersion,
    isDirty,
    isHardDeleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'poem';
  @override
  VerificationContext validateIntegrity(Insertable<PoemModel> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('last_edit')) {
      context.handle(_lastEditMeta, lastEdit.isAcceptableOrUnknown(data['last_edit']!, _lastEditMeta));
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('poem')) {
      context.handle(_poemMeta, poem.isAcceptableOrUnknown(data['poem']!, _poemMeta));
    } else if (isInserting) {
      context.missing(_poemMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(_syncIdMeta, syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(data['server_version']!, _serverVersionMeta),
      );
    }
    if (data.containsKey('is_dirty')) {
      context.handle(_isDirtyMeta, isDirty.isAcceptableOrUnknown(data['is_dirty']!, _isDirtyMeta));
    }
    if (data.containsKey('is_hard_deleted')) {
      context.handle(
        _isHardDeletedMeta,
        isHardDeleted.isAcceptableOrUnknown(data['is_hard_deleted']!, _isHardDeletedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PoemModel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PoemModel(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id']),
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at']),
      lastEdit: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}last_edit']),
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      poem: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}poem'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      poemRich: $PoemTable.$converterpoemRich.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.blob, data['${effectivePrefix}poem_rich'])!,
      ),
      syncId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sync_id']),
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at']),
      serverVersion: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}server_version'])!,
      isDirty: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_dirty'])!,
      isHardDeleted: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_hard_deleted'])!,
    );
  }

  @override
  $PoemTable createAlias(String alias) {
    return $PoemTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<Delta, Uint8List, Object?> $converterpoemRich = poemRichConverter;
}

class PoemModel extends DataClass implements Insertable<PoemModel> {
  final int? id;
  final DateTime? createdAt;
  final DateTime? lastEdit;
  final String title;
  final String poem;
  final DateTime? deletedAt;
  final Delta poemRich;
  final String? syncId;
  final DateTime? updatedAt;
  final int serverVersion;
  final bool isDirty;
  final bool isHardDeleted;
  const PoemModel({
    this.id,
    this.createdAt,
    this.lastEdit,
    required this.title,
    required this.poem,
    this.deletedAt,
    required this.poemRich,
    this.syncId,
    this.updatedAt,
    required this.serverVersion,
    required this.isDirty,
    required this.isHardDeleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<DateTime>(createdAt);
    }
    if (!nullToAbsent || lastEdit != null) {
      map['last_edit'] = Variable<DateTime>(lastEdit);
    }
    map['title'] = Variable<String>(title);
    map['poem'] = Variable<String>(poem);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    {
      map['poem_rich'] = Variable<Uint8List>($PoemTable.$converterpoemRich.toSql(poemRich));
    }
    if (!nullToAbsent || syncId != null) {
      map['sync_id'] = Variable<String>(syncId);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    map['server_version'] = Variable<int>(serverVersion);
    map['is_dirty'] = Variable<bool>(isDirty);
    map['is_hard_deleted'] = Variable<bool>(isHardDeleted);
    return map;
  }

  PoemCompanion toCompanion(bool nullToAbsent) {
    return PoemCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      createdAt: createdAt == null && nullToAbsent ? const Value.absent() : Value(createdAt),
      lastEdit: lastEdit == null && nullToAbsent ? const Value.absent() : Value(lastEdit),
      title: Value(title),
      poem: Value(poem),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      poemRich: Value(poemRich),
      syncId: syncId == null && nullToAbsent ? const Value.absent() : Value(syncId),
      updatedAt: updatedAt == null && nullToAbsent ? const Value.absent() : Value(updatedAt),
      serverVersion: Value(serverVersion),
      isDirty: Value(isDirty),
      isHardDeleted: Value(isHardDeleted),
    );
  }

  factory PoemModel.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PoemModel(
      id: serializer.fromJson<int?>(json['id']),
      createdAt: serializer.fromJson<DateTime?>(json['createdAt']),
      lastEdit: serializer.fromJson<DateTime?>(json['lastEdit']),
      title: serializer.fromJson<String>(json['title']),
      poem: serializer.fromJson<String>(json['poem']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      poemRich: $PoemTable.$converterpoemRich.fromJson(serializer.fromJson<Object?>(json['poemRich'])),
      syncId: serializer.fromJson<String?>(json['syncId']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      isDirty: serializer.fromJson<bool>(json['isDirty']),
      isHardDeleted: serializer.fromJson<bool>(json['isHardDeleted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'createdAt': serializer.toJson<DateTime?>(createdAt),
      'lastEdit': serializer.toJson<DateTime?>(lastEdit),
      'title': serializer.toJson<String>(title),
      'poem': serializer.toJson<String>(poem),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'poemRich': serializer.toJson<Object?>($PoemTable.$converterpoemRich.toJson(poemRich)),
      'syncId': serializer.toJson<String?>(syncId),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'isDirty': serializer.toJson<bool>(isDirty),
      'isHardDeleted': serializer.toJson<bool>(isHardDeleted),
    };
  }

  PoemModel copyWith({
    Value<int?> id = const Value.absent(),
    Value<DateTime?> createdAt = const Value.absent(),
    Value<DateTime?> lastEdit = const Value.absent(),
    String? title,
    String? poem,
    Value<DateTime?> deletedAt = const Value.absent(),
    Delta? poemRich,
    Value<String?> syncId = const Value.absent(),
    Value<DateTime?> updatedAt = const Value.absent(),
    int? serverVersion,
    bool? isDirty,
    bool? isHardDeleted,
  }) => PoemModel(
    id: id.present ? id.value : this.id,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    lastEdit: lastEdit.present ? lastEdit.value : this.lastEdit,
    title: title ?? this.title,
    poem: poem ?? this.poem,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    poemRich: poemRich ?? this.poemRich,
    syncId: syncId.present ? syncId.value : this.syncId,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    serverVersion: serverVersion ?? this.serverVersion,
    isDirty: isDirty ?? this.isDirty,
    isHardDeleted: isHardDeleted ?? this.isHardDeleted,
  );
  PoemModel copyWithCompanion(PoemCompanion data) {
    return PoemModel(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastEdit: data.lastEdit.present ? data.lastEdit.value : this.lastEdit,
      title: data.title.present ? data.title.value : this.title,
      poem: data.poem.present ? data.poem.value : this.poem,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      poemRich: data.poemRich.present ? data.poemRich.value : this.poemRich,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      serverVersion: data.serverVersion.present ? data.serverVersion.value : this.serverVersion,
      isDirty: data.isDirty.present ? data.isDirty.value : this.isDirty,
      isHardDeleted: data.isHardDeleted.present ? data.isHardDeleted.value : this.isHardDeleted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PoemModel(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastEdit: $lastEdit, ')
          ..write('title: $title, ')
          ..write('poem: $poem, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('poemRich: $poemRich, ')
          ..write('syncId: $syncId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('isDirty: $isDirty, ')
          ..write('isHardDeleted: $isHardDeleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    lastEdit,
    title,
    poem,
    deletedAt,
    poemRich,
    syncId,
    updatedAt,
    serverVersion,
    isDirty,
    isHardDeleted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PoemModel &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.lastEdit == this.lastEdit &&
          other.title == this.title &&
          other.poem == this.poem &&
          other.deletedAt == this.deletedAt &&
          other.poemRich == this.poemRich &&
          other.syncId == this.syncId &&
          other.updatedAt == this.updatedAt &&
          other.serverVersion == this.serverVersion &&
          other.isDirty == this.isDirty &&
          other.isHardDeleted == this.isHardDeleted);
}

class PoemCompanion extends UpdateCompanion<PoemModel> {
  final Value<int?> id;
  final Value<DateTime?> createdAt;
  final Value<DateTime?> lastEdit;
  final Value<String> title;
  final Value<String> poem;
  final Value<DateTime?> deletedAt;
  final Value<Delta> poemRich;
  final Value<String?> syncId;
  final Value<DateTime?> updatedAt;
  final Value<int> serverVersion;
  final Value<bool> isDirty;
  final Value<bool> isHardDeleted;
  const PoemCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastEdit = const Value.absent(),
    this.title = const Value.absent(),
    this.poem = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.poemRich = const Value.absent(),
    this.syncId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.isDirty = const Value.absent(),
    this.isHardDeleted = const Value.absent(),
  });
  PoemCompanion.insert({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastEdit = const Value.absent(),
    this.title = const Value.absent(),
    required String poem,
    this.deletedAt = const Value.absent(),
    this.poemRich = const Value.absent(),
    this.syncId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.isDirty = const Value.absent(),
    this.isHardDeleted = const Value.absent(),
  }) : poem = Value(poem);
  static Insertable<PoemModel> custom({
    Expression<int>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastEdit,
    Expression<String>? title,
    Expression<String>? poem,
    Expression<DateTime>? deletedAt,
    Expression<Uint8List>? poemRich,
    Expression<String>? syncId,
    Expression<DateTime>? updatedAt,
    Expression<int>? serverVersion,
    Expression<bool>? isDirty,
    Expression<bool>? isHardDeleted,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (lastEdit != null) 'last_edit': lastEdit,
      if (title != null) 'title': title,
      if (poem != null) 'poem': poem,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (poemRich != null) 'poem_rich': poemRich,
      if (syncId != null) 'sync_id': syncId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (serverVersion != null) 'server_version': serverVersion,
      if (isDirty != null) 'is_dirty': isDirty,
      if (isHardDeleted != null) 'is_hard_deleted': isHardDeleted,
    });
  }

  PoemCompanion copyWith({
    Value<int?>? id,
    Value<DateTime?>? createdAt,
    Value<DateTime?>? lastEdit,
    Value<String>? title,
    Value<String>? poem,
    Value<DateTime?>? deletedAt,
    Value<Delta>? poemRich,
    Value<String?>? syncId,
    Value<DateTime?>? updatedAt,
    Value<int>? serverVersion,
    Value<bool>? isDirty,
    Value<bool>? isHardDeleted,
  }) {
    return PoemCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      lastEdit: lastEdit ?? this.lastEdit,
      title: title ?? this.title,
      poem: poem ?? this.poem,
      deletedAt: deletedAt ?? this.deletedAt,
      poemRich: poemRich ?? this.poemRich,
      syncId: syncId ?? this.syncId,
      updatedAt: updatedAt ?? this.updatedAt,
      serverVersion: serverVersion ?? this.serverVersion,
      isDirty: isDirty ?? this.isDirty,
      isHardDeleted: isHardDeleted ?? this.isHardDeleted,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastEdit.present) {
      map['last_edit'] = Variable<DateTime>(lastEdit.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (poem.present) {
      map['poem'] = Variable<String>(poem.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (poemRich.present) {
      map['poem_rich'] = Variable<Uint8List>($PoemTable.$converterpoemRich.toSql(poemRich.value));
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (isDirty.present) {
      map['is_dirty'] = Variable<bool>(isDirty.value);
    }
    if (isHardDeleted.present) {
      map['is_hard_deleted'] = Variable<bool>(isHardDeleted.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PoemCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastEdit: $lastEdit, ')
          ..write('title: $title, ')
          ..write('poem: $poem, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('poemRich: $poemRich, ')
          ..write('syncId: $syncId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('isDirty: $isDirty, ')
          ..write('isHardDeleted: $isHardDeleted')
          ..write(')'))
        .toString();
  }
}

class $TemplatesTable extends Templates with TableInfo<$TemplatesTable, TemplateModel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    true,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta('isDefault');
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_default" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta('serverVersion');
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDirtyMeta = const VerificationMeta('isDirty');
  @override
  late final GeneratedColumn<bool> isDirty = GeneratedColumn<bool>(
    'is_dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_dirty" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    data,
    isDefault,
    syncId,
    updatedAt,
    deletedAt,
    serverVersion,
    isDirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'templates';
  @override
  VerificationContext validateIntegrity(Insertable<TemplateModel> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('data')) {
      context.handle(_dataMeta, this.data.isAcceptableOrUnknown(data['data']!, _dataMeta));
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(_isDefaultMeta, isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta));
    }
    if (data.containsKey('sync_id')) {
      context.handle(_syncIdMeta, syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(data['server_version']!, _serverVersionMeta),
      );
    }
    if (data.containsKey('is_dirty')) {
      context.handle(_isDirtyMeta, isDirty.isAcceptableOrUnknown(data['is_dirty']!, _isDirtyMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TemplateModel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TemplateModel(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id']),
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      data: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}data'])!,
      isDefault: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_default'])!,
      syncId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sync_id']),
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at']),
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      serverVersion: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}server_version'])!,
      isDirty: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_dirty'])!,
    );
  }

  @override
  $TemplatesTable createAlias(String alias) {
    return $TemplatesTable(attachedDatabase, alias);
  }
}

class TemplateModel extends DataClass implements Insertable<TemplateModel> {
  final int? id;
  final String name;
  final String data;
  final bool isDefault;
  final String? syncId;
  final DateTime? updatedAt;
  final DateTime? deletedAt;
  final int serverVersion;
  final bool isDirty;
  const TemplateModel({
    this.id,
    required this.name,
    required this.data,
    required this.isDefault,
    this.syncId,
    this.updatedAt,
    this.deletedAt,
    required this.serverVersion,
    required this.isDirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['name'] = Variable<String>(name);
    map['data'] = Variable<String>(data);
    map['is_default'] = Variable<bool>(isDefault);
    if (!nullToAbsent || syncId != null) {
      map['sync_id'] = Variable<String>(syncId);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['server_version'] = Variable<int>(serverVersion);
    map['is_dirty'] = Variable<bool>(isDirty);
    return map;
  }

  TemplatesCompanion toCompanion(bool nullToAbsent) {
    return TemplatesCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      name: Value(name),
      data: Value(data),
      isDefault: Value(isDefault),
      syncId: syncId == null && nullToAbsent ? const Value.absent() : Value(syncId),
      updatedAt: updatedAt == null && nullToAbsent ? const Value.absent() : Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      serverVersion: Value(serverVersion),
      isDirty: Value(isDirty),
    );
  }

  factory TemplateModel.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TemplateModel(
      id: serializer.fromJson<int?>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      data: serializer.fromJson<String>(json['data']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      syncId: serializer.fromJson<String?>(json['syncId']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      isDirty: serializer.fromJson<bool>(json['isDirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'name': serializer.toJson<String>(name),
      'data': serializer.toJson<String>(data),
      'isDefault': serializer.toJson<bool>(isDefault),
      'syncId': serializer.toJson<String?>(syncId),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'isDirty': serializer.toJson<bool>(isDirty),
    };
  }

  TemplateModel copyWith({
    Value<int?> id = const Value.absent(),
    String? name,
    String? data,
    bool? isDefault,
    Value<String?> syncId = const Value.absent(),
    Value<DateTime?> updatedAt = const Value.absent(),
    Value<DateTime?> deletedAt = const Value.absent(),
    int? serverVersion,
    bool? isDirty,
  }) => TemplateModel(
    id: id.present ? id.value : this.id,
    name: name ?? this.name,
    data: data ?? this.data,
    isDefault: isDefault ?? this.isDefault,
    syncId: syncId.present ? syncId.value : this.syncId,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    serverVersion: serverVersion ?? this.serverVersion,
    isDirty: isDirty ?? this.isDirty,
  );
  TemplateModel copyWithCompanion(TemplatesCompanion data) {
    return TemplateModel(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      data: data.data.present ? data.data.value : this.data,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      serverVersion: data.serverVersion.present ? data.serverVersion.value : this.serverVersion,
      isDirty: data.isDirty.present ? data.isDirty.value : this.isDirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TemplateModel(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('data: $data, ')
          ..write('isDefault: $isDefault, ')
          ..write('syncId: $syncId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('isDirty: $isDirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, data, isDefault, syncId, updatedAt, deletedAt, serverVersion, isDirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TemplateModel &&
          other.id == this.id &&
          other.name == this.name &&
          other.data == this.data &&
          other.isDefault == this.isDefault &&
          other.syncId == this.syncId &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.serverVersion == this.serverVersion &&
          other.isDirty == this.isDirty);
}

class TemplatesCompanion extends UpdateCompanion<TemplateModel> {
  final Value<int?> id;
  final Value<String> name;
  final Value<String> data;
  final Value<bool> isDefault;
  final Value<String?> syncId;
  final Value<DateTime?> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> serverVersion;
  final Value<bool> isDirty;
  const TemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.data = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.syncId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.isDirty = const Value.absent(),
  });
  TemplatesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String data,
    this.isDefault = const Value.absent(),
    this.syncId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.isDirty = const Value.absent(),
  }) : name = Value(name),
       data = Value(data);
  static Insertable<TemplateModel> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? data,
    Expression<bool>? isDefault,
    Expression<String>? syncId,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? serverVersion,
    Expression<bool>? isDirty,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (data != null) 'data': data,
      if (isDefault != null) 'is_default': isDefault,
      if (syncId != null) 'sync_id': syncId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (serverVersion != null) 'server_version': serverVersion,
      if (isDirty != null) 'is_dirty': isDirty,
    });
  }

  TemplatesCompanion copyWith({
    Value<int?>? id,
    Value<String>? name,
    Value<String>? data,
    Value<bool>? isDefault,
    Value<String?>? syncId,
    Value<DateTime?>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? serverVersion,
    Value<bool>? isDirty,
  }) {
    return TemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      data: data ?? this.data,
      isDefault: isDefault ?? this.isDefault,
      syncId: syncId ?? this.syncId,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      serverVersion: serverVersion ?? this.serverVersion,
      isDirty: isDirty ?? this.isDirty,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (isDirty.present) {
      map['is_dirty'] = Variable<bool>(isDirty.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('data: $data, ')
          ..write('isDefault: $isDefault, ')
          ..write('syncId: $syncId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('isDirty: $isDirty')
          ..write(')'))
        .toString();
  }
}

class $SyncConflictsTable extends SyncConflicts with TableInfo<$SyncConflictsTable, SyncConflictModel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncConflictsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta('entityType');
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  @override
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPayloadJsonMeta = const VerificationMeta('localPayloadJson');
  @override
  late final GeneratedColumn<String> localPayloadJson = GeneratedColumn<String>(
    'local_payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverPayloadJsonMeta = const VerificationMeta('serverPayloadJson');
  @override
  late final GeneratedColumn<String> serverPayloadJson = GeneratedColumn<String>(
    'server_payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta('serverVersion');
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detectedAtMeta = const VerificationMeta('detectedAt');
  @override
  late final GeneratedColumn<DateTime> detectedAt = GeneratedColumn<DateTime>(
    'detected_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entityType,
    syncId,
    localPayloadJson,
    serverPayloadJson,
    serverVersion,
    detectedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_conflicts';
  @override
  VerificationContext validateIntegrity(Insertable<SyncConflictModel> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('entity_type')) {
      context.handle(_entityTypeMeta, entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta));
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('sync_id')) {
      context.handle(_syncIdMeta, syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta));
    } else if (isInserting) {
      context.missing(_syncIdMeta);
    }
    if (data.containsKey('local_payload_json')) {
      context.handle(
        _localPayloadJsonMeta,
        localPayloadJson.isAcceptableOrUnknown(data['local_payload_json']!, _localPayloadJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_localPayloadJsonMeta);
    }
    if (data.containsKey('server_payload_json')) {
      context.handle(
        _serverPayloadJsonMeta,
        serverPayloadJson.isAcceptableOrUnknown(data['server_payload_json']!, _serverPayloadJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_serverPayloadJsonMeta);
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(data['server_version']!, _serverVersionMeta),
      );
    } else if (isInserting) {
      context.missing(_serverVersionMeta);
    }
    if (data.containsKey('detected_at')) {
      context.handle(_detectedAtMeta, detectedAt.isAcceptableOrUnknown(data['detected_at']!, _detectedAtMeta));
    } else if (isInserting) {
      context.missing(_detectedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {entityType, syncId},
  ];
  @override
  SyncConflictModel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncConflictModel(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      entityType: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}entity_type'])!,
      syncId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sync_id'])!,
      localPayloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_payload_json'],
      )!,
      serverPayloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_payload_json'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}server_version'])!,
      detectedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}detected_at'])!,
    );
  }

  @override
  $SyncConflictsTable createAlias(String alias) {
    return $SyncConflictsTable(attachedDatabase, alias);
  }
}

class SyncConflictModel extends DataClass implements Insertable<SyncConflictModel> {
  final int id;
  final String entityType;
  final String syncId;
  final String localPayloadJson;
  final String serverPayloadJson;
  final int serverVersion;
  final DateTime detectedAt;
  const SyncConflictModel({
    required this.id,
    required this.entityType,
    required this.syncId,
    required this.localPayloadJson,
    required this.serverPayloadJson,
    required this.serverVersion,
    required this.detectedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['sync_id'] = Variable<String>(syncId);
    map['local_payload_json'] = Variable<String>(localPayloadJson);
    map['server_payload_json'] = Variable<String>(serverPayloadJson);
    map['server_version'] = Variable<int>(serverVersion);
    map['detected_at'] = Variable<DateTime>(detectedAt);
    return map;
  }

  SyncConflictsCompanion toCompanion(bool nullToAbsent) {
    return SyncConflictsCompanion(
      id: Value(id),
      entityType: Value(entityType),
      syncId: Value(syncId),
      localPayloadJson: Value(localPayloadJson),
      serverPayloadJson: Value(serverPayloadJson),
      serverVersion: Value(serverVersion),
      detectedAt: Value(detectedAt),
    );
  }

  factory SyncConflictModel.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncConflictModel(
      id: serializer.fromJson<int>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      syncId: serializer.fromJson<String>(json['syncId']),
      localPayloadJson: serializer.fromJson<String>(json['localPayloadJson']),
      serverPayloadJson: serializer.fromJson<String>(json['serverPayloadJson']),
      serverVersion: serializer.fromJson<int>(json['serverVersion']),
      detectedAt: serializer.fromJson<DateTime>(json['detectedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'entityType': serializer.toJson<String>(entityType),
      'syncId': serializer.toJson<String>(syncId),
      'localPayloadJson': serializer.toJson<String>(localPayloadJson),
      'serverPayloadJson': serializer.toJson<String>(serverPayloadJson),
      'serverVersion': serializer.toJson<int>(serverVersion),
      'detectedAt': serializer.toJson<DateTime>(detectedAt),
    };
  }

  SyncConflictModel copyWith({
    int? id,
    String? entityType,
    String? syncId,
    String? localPayloadJson,
    String? serverPayloadJson,
    int? serverVersion,
    DateTime? detectedAt,
  }) => SyncConflictModel(
    id: id ?? this.id,
    entityType: entityType ?? this.entityType,
    syncId: syncId ?? this.syncId,
    localPayloadJson: localPayloadJson ?? this.localPayloadJson,
    serverPayloadJson: serverPayloadJson ?? this.serverPayloadJson,
    serverVersion: serverVersion ?? this.serverVersion,
    detectedAt: detectedAt ?? this.detectedAt,
  );
  SyncConflictModel copyWithCompanion(SyncConflictsCompanion data) {
    return SyncConflictModel(
      id: data.id.present ? data.id.value : this.id,
      entityType: data.entityType.present ? data.entityType.value : this.entityType,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
      localPayloadJson: data.localPayloadJson.present ? data.localPayloadJson.value : this.localPayloadJson,
      serverPayloadJson: data.serverPayloadJson.present ? data.serverPayloadJson.value : this.serverPayloadJson,
      serverVersion: data.serverVersion.present ? data.serverVersion.value : this.serverVersion,
      detectedAt: data.detectedAt.present ? data.detectedAt.value : this.detectedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflictModel(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('syncId: $syncId, ')
          ..write('localPayloadJson: $localPayloadJson, ')
          ..write('serverPayloadJson: $serverPayloadJson, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('detectedAt: $detectedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, entityType, syncId, localPayloadJson, serverPayloadJson, serverVersion, detectedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncConflictModel &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.syncId == this.syncId &&
          other.localPayloadJson == this.localPayloadJson &&
          other.serverPayloadJson == this.serverPayloadJson &&
          other.serverVersion == this.serverVersion &&
          other.detectedAt == this.detectedAt);
}

class SyncConflictsCompanion extends UpdateCompanion<SyncConflictModel> {
  final Value<int> id;
  final Value<String> entityType;
  final Value<String> syncId;
  final Value<String> localPayloadJson;
  final Value<String> serverPayloadJson;
  final Value<int> serverVersion;
  final Value<DateTime> detectedAt;
  const SyncConflictsCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.syncId = const Value.absent(),
    this.localPayloadJson = const Value.absent(),
    this.serverPayloadJson = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.detectedAt = const Value.absent(),
  });
  SyncConflictsCompanion.insert({
    this.id = const Value.absent(),
    required String entityType,
    required String syncId,
    required String localPayloadJson,
    required String serverPayloadJson,
    required int serverVersion,
    required DateTime detectedAt,
  }) : entityType = Value(entityType),
       syncId = Value(syncId),
       localPayloadJson = Value(localPayloadJson),
       serverPayloadJson = Value(serverPayloadJson),
       serverVersion = Value(serverVersion),
       detectedAt = Value(detectedAt);
  static Insertable<SyncConflictModel> custom({
    Expression<int>? id,
    Expression<String>? entityType,
    Expression<String>? syncId,
    Expression<String>? localPayloadJson,
    Expression<String>? serverPayloadJson,
    Expression<int>? serverVersion,
    Expression<DateTime>? detectedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (syncId != null) 'sync_id': syncId,
      if (localPayloadJson != null) 'local_payload_json': localPayloadJson,
      if (serverPayloadJson != null) 'server_payload_json': serverPayloadJson,
      if (serverVersion != null) 'server_version': serverVersion,
      if (detectedAt != null) 'detected_at': detectedAt,
    });
  }

  SyncConflictsCompanion copyWith({
    Value<int>? id,
    Value<String>? entityType,
    Value<String>? syncId,
    Value<String>? localPayloadJson,
    Value<String>? serverPayloadJson,
    Value<int>? serverVersion,
    Value<DateTime>? detectedAt,
  }) {
    return SyncConflictsCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      syncId: syncId ?? this.syncId,
      localPayloadJson: localPayloadJson ?? this.localPayloadJson,
      serverPayloadJson: serverPayloadJson ?? this.serverPayloadJson,
      serverVersion: serverVersion ?? this.serverVersion,
      detectedAt: detectedAt ?? this.detectedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    if (localPayloadJson.present) {
      map['local_payload_json'] = Variable<String>(localPayloadJson.value);
    }
    if (serverPayloadJson.present) {
      map['server_payload_json'] = Variable<String>(serverPayloadJson.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (detectedAt.present) {
      map['detected_at'] = Variable<DateTime>(detectedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflictsCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('syncId: $syncId, ')
          ..write('localPayloadJson: $localPayloadJson, ')
          ..write('serverPayloadJson: $serverPayloadJson, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('detectedAt: $detectedAt')
          ..write(')'))
        .toString();
  }
}

class $SyncStateTable extends SyncState with TableInfo<$SyncStateTable, SyncStateEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  VerificationContext validateIntegrity(Insertable<SyncStateEntry> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SyncStateEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncStateEntry(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SyncStateTable createAlias(String alias) {
    return $SyncStateTable(attachedDatabase, alias);
  }
}

class SyncStateEntry extends DataClass implements Insertable<SyncStateEntry> {
  final String key;
  final String value;
  const SyncStateEntry({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SyncStateCompanion toCompanion(bool nullToAbsent) {
    return SyncStateCompanion(key: Value(key), value: Value(value));
  }

  factory SyncStateEntry.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncStateEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'key': serializer.toJson<String>(key), 'value': serializer.toJson<String>(value)};
  }

  SyncStateEntry copyWith({String? key, String? value}) =>
      SyncStateEntry(key: key ?? this.key, value: value ?? this.value);
  SyncStateEntry copyWithCompanion(SyncStateCompanion data) {
    return SyncStateEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateEntry(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SyncStateEntry && other.key == this.key && other.value == this.value);
}

class SyncStateCompanion extends UpdateCompanion<SyncStateEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SyncStateCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncStateCompanion.insert({required String key, required String value, this.rowid = const Value.absent()})
    : key = Value(key),
      value = Value(value);
  static Insertable<SyncStateEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncStateCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SyncStateCompanion(key: key ?? this.key, value: value ?? this.value, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$Database extends GeneratedDatabase {
  _$Database(QueryExecutor e) : super(e);
  $DatabaseManager get managers => $DatabaseManager(this);
  late final $PoemTable poem = $PoemTable(this);
  late final $TemplatesTable templates = $TemplatesTable(this);
  late final $SyncConflictsTable syncConflicts = $SyncConflictsTable(this);
  late final $SyncStateTable syncState = $SyncStateTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [poem, templates, syncConflicts, syncState];
}

typedef $$PoemTableCreateCompanionBuilder = PoemCompanion Function({
  Value<int?> id,
  Value<DateTime?> createdAt,
  Value<DateTime?> lastEdit,
  Value<String> title,
  required String poem,
  Value<DateTime?> deletedAt,
  Value<Delta> poemRich,
  Value<String?> syncId,
  Value<DateTime?> updatedAt,
  Value<int> serverVersion,
  Value<bool> isDirty,
  Value<bool> isHardDeleted,
});
typedef $$PoemTableUpdateCompanionBuilder = PoemCompanion Function({
  Value<int?> id,
  Value<DateTime?> createdAt,
  Value<DateTime?> lastEdit,
  Value<String> title,
  Value<String> poem,
  Value<DateTime?> deletedAt,
  Value<Delta> poemRich,
  Value<String?> syncId,
  Value<DateTime?> updatedAt,
  Value<int> serverVersion,
  Value<bool> isDirty,
  Value<bool> isHardDeleted,
});

class $$PoemTableFilterComposer extends Composer<_$Database, $PoemTable> {
  $$PoemTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastEdit =>
      $composableBuilder(column: $table.lastEdit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get poem => $composableBuilder(column: $table.poem, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Delta, Delta, Uint8List> get poemRich =>
      $composableBuilder(column: $table.poemRich, builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDirty =>
      $composableBuilder(column: $table.isDirty, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isHardDeleted =>
      $composableBuilder(column: $table.isHardDeleted, builder: (column) => ColumnFilters(column));
}

class $$PoemTableOrderingComposer extends Composer<_$Database, $PoemTable> {
  $$PoemTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastEdit =>
      $composableBuilder(column: $table.lastEdit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get poem =>
      $composableBuilder(column: $table.poem, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get poemRich =>
      $composableBuilder(column: $table.poemRich, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDirty =>
      $composableBuilder(column: $table.isDirty, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isHardDeleted =>
      $composableBuilder(column: $table.isHardDeleted, builder: (column) => ColumnOrderings(column));
}

class $$PoemTableAnnotationComposer extends Composer<_$Database, $PoemTable> {
  $$PoemTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastEdit => $composableBuilder(column: $table.lastEdit, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get poem => $composableBuilder(column: $table.poem, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Delta, Uint8List> get poemRich =>
      $composableBuilder(column: $table.poemRich, builder: (column) => column);

  GeneratedColumn<String> get syncId => $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => column);

  GeneratedColumn<bool> get isDirty => $composableBuilder(column: $table.isDirty, builder: (column) => column);

  GeneratedColumn<bool> get isHardDeleted =>
      $composableBuilder(column: $table.isHardDeleted, builder: (column) => column);
}

class $$PoemTableTableManager
    extends
        RootTableManager<
          _$Database,
          $PoemTable,
          PoemModel,
          $$PoemTableFilterComposer,
          $$PoemTableOrderingComposer,
          $$PoemTableAnnotationComposer,
          $$PoemTableCreateCompanionBuilder,
          $$PoemTableUpdateCompanionBuilder,
          (PoemModel, BaseReferences<_$Database, $PoemTable, PoemModel>),
          PoemModel,
          PrefetchHooks Function()
        > {
  $$PoemTableTableManager(_$Database db, $PoemTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$PoemTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$PoemTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$PoemTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<DateTime?> lastEdit = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> poem = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<Delta> poemRich = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<bool> isDirty = const Value.absent(),
                Value<bool> isHardDeleted = const Value.absent(),
              }) => PoemCompanion(
                id: id,
                createdAt: createdAt,
                lastEdit: lastEdit,
                title: title,
                poem: poem,
                deletedAt: deletedAt,
                poemRich: poemRich,
                syncId: syncId,
                updatedAt: updatedAt,
                serverVersion: serverVersion,
                isDirty: isDirty,
                isHardDeleted: isHardDeleted,
              ),
          createCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                Value<DateTime?> createdAt = const Value.absent(),
                Value<DateTime?> lastEdit = const Value.absent(),
                Value<String> title = const Value.absent(),
                required String poem,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<Delta> poemRich = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<bool> isDirty = const Value.absent(),
                Value<bool> isHardDeleted = const Value.absent(),
              }) => PoemCompanion.insert(
                id: id,
                createdAt: createdAt,
                lastEdit: lastEdit,
                title: title,
                poem: poem,
                deletedAt: deletedAt,
                poemRich: poemRich,
                syncId: syncId,
                updatedAt: updatedAt,
                serverVersion: serverVersion,
                isDirty: isDirty,
                isHardDeleted: isHardDeleted,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PoemTable, PoemModel>(table),
                  BaseReferences<_$Database, $PoemTable, PoemModel>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PoemTableProcessedTableManager =
    ProcessedTableManager<
      _$Database,
      $PoemTable,
      PoemModel,
      $$PoemTableFilterComposer,
      $$PoemTableOrderingComposer,
      $$PoemTableAnnotationComposer,
      $$PoemTableCreateCompanionBuilder,
      $$PoemTableUpdateCompanionBuilder,
      (PoemModel, BaseReferences<_$Database, $PoemTable, PoemModel>),
      PoemModel,
      PrefetchHooks Function()
    >;
typedef $$TemplatesTableCreateCompanionBuilder = TemplatesCompanion Function({
  Value<int?> id,
  required String name,
  required String data,
  Value<bool> isDefault,
  Value<String?> syncId,
  Value<DateTime?> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> serverVersion,
  Value<bool> isDirty,
});
typedef $$TemplatesTableUpdateCompanionBuilder = TemplatesCompanion Function({
  Value<int?> id,
  Value<String> name,
  Value<String> data,
  Value<bool> isDefault,
  Value<String?> syncId,
  Value<DateTime?> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> serverVersion,
  Value<bool> isDirty,
});

class $$TemplatesTableFilterComposer extends Composer<_$Database, $TemplatesTable> {
  $$TemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get data => $composableBuilder(column: $table.data, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDirty =>
      $composableBuilder(column: $table.isDirty, builder: (column) => ColumnFilters(column));
}

class $$TemplatesTableOrderingComposer extends Composer<_$Database, $TemplatesTable> {
  $$TemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDirty =>
      $composableBuilder(column: $table.isDirty, builder: (column) => ColumnOrderings(column));
}

class $$TemplatesTableAnnotationComposer extends Composer<_$Database, $TemplatesTable> {
  $$TemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get data => $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<bool> get isDefault => $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<String> get syncId => $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => column);

  GeneratedColumn<bool> get isDirty => $composableBuilder(column: $table.isDirty, builder: (column) => column);
}

class $$TemplatesTableTableManager
    extends
        RootTableManager<
          _$Database,
          $TemplatesTable,
          TemplateModel,
          $$TemplatesTableFilterComposer,
          $$TemplatesTableOrderingComposer,
          $$TemplatesTableAnnotationComposer,
          $$TemplatesTableCreateCompanionBuilder,
          $$TemplatesTableUpdateCompanionBuilder,
          (TemplateModel, BaseReferences<_$Database, $TemplatesTable, TemplateModel>),
          TemplateModel,
          PrefetchHooks Function()
        > {
  $$TemplatesTableTableManager(_$Database db, $TemplatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$TemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$TemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$TemplatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<bool> isDirty = const Value.absent(),
              }) => TemplatesCompanion(
                id: id,
                name: name,
                data: data,
                isDefault: isDefault,
                syncId: syncId,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                serverVersion: serverVersion,
                isDirty: isDirty,
              ),
          createCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                required String name,
                required String data,
                Value<bool> isDefault = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<bool> isDirty = const Value.absent(),
              }) => TemplatesCompanion.insert(
                id: id,
                name: name,
                data: data,
                isDefault: isDefault,
                syncId: syncId,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                serverVersion: serverVersion,
                isDirty: isDirty,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TemplatesTable, TemplateModel>(table),
                  BaseReferences<_$Database, $TemplatesTable, TemplateModel>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$Database,
      $TemplatesTable,
      TemplateModel,
      $$TemplatesTableFilterComposer,
      $$TemplatesTableOrderingComposer,
      $$TemplatesTableAnnotationComposer,
      $$TemplatesTableCreateCompanionBuilder,
      $$TemplatesTableUpdateCompanionBuilder,
      (TemplateModel, BaseReferences<_$Database, $TemplatesTable, TemplateModel>),
      TemplateModel,
      PrefetchHooks Function()
    >;
typedef $$SyncConflictsTableCreateCompanionBuilder = SyncConflictsCompanion Function({
  Value<int> id,
  required String entityType,
  required String syncId,
  required String localPayloadJson,
  required String serverPayloadJson,
  required int serverVersion,
  required DateTime detectedAt,
});
typedef $$SyncConflictsTableUpdateCompanionBuilder = SyncConflictsCompanion Function({
  Value<int> id,
  Value<String> entityType,
  Value<String> syncId,
  Value<String> localPayloadJson,
  Value<String> serverPayloadJson,
  Value<int> serverVersion,
  Value<DateTime> detectedAt,
});

class $$SyncConflictsTableFilterComposer extends Composer<_$Database, $SyncConflictsTable> {
  $$SyncConflictsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityType =>
      $composableBuilder(column: $table.entityType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localPayloadJson =>
      $composableBuilder(column: $table.localPayloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get serverPayloadJson =>
      $composableBuilder(column: $table.serverPayloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get detectedAt =>
      $composableBuilder(column: $table.detectedAt, builder: (column) => ColumnFilters(column));
}

class $$SyncConflictsTableOrderingComposer extends Composer<_$Database, $SyncConflictsTable> {
  $$SyncConflictsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityType =>
      $composableBuilder(column: $table.entityType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localPayloadJson =>
      $composableBuilder(column: $table.localPayloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get serverPayloadJson =>
      $composableBuilder(column: $table.serverPayloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get detectedAt =>
      $composableBuilder(column: $table.detectedAt, builder: (column) => ColumnOrderings(column));
}

class $$SyncConflictsTableAnnotationComposer extends Composer<_$Database, $SyncConflictsTable> {
  $$SyncConflictsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(column: $table.entityType, builder: (column) => column);

  GeneratedColumn<String> get syncId => $composableBuilder(column: $table.syncId, builder: (column) => column);

  GeneratedColumn<String> get localPayloadJson =>
      $composableBuilder(column: $table.localPayloadJson, builder: (column) => column);

  GeneratedColumn<String> get serverPayloadJson =>
      $composableBuilder(column: $table.serverPayloadJson, builder: (column) => column);

  GeneratedColumn<int> get serverVersion =>
      $composableBuilder(column: $table.serverVersion, builder: (column) => column);

  GeneratedColumn<DateTime> get detectedAt =>
      $composableBuilder(column: $table.detectedAt, builder: (column) => column);
}

class $$SyncConflictsTableTableManager
    extends
        RootTableManager<
          _$Database,
          $SyncConflictsTable,
          SyncConflictModel,
          $$SyncConflictsTableFilterComposer,
          $$SyncConflictsTableOrderingComposer,
          $$SyncConflictsTableAnnotationComposer,
          $$SyncConflictsTableCreateCompanionBuilder,
          $$SyncConflictsTableUpdateCompanionBuilder,
          (SyncConflictModel, BaseReferences<_$Database, $SyncConflictsTable, SyncConflictModel>),
          SyncConflictModel,
          PrefetchHooks Function()
        > {
  $$SyncConflictsTableTableManager(_$Database db, $SyncConflictsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SyncConflictsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SyncConflictsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SyncConflictsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> syncId = const Value.absent(),
                Value<String> localPayloadJson = const Value.absent(),
                Value<String> serverPayloadJson = const Value.absent(),
                Value<int> serverVersion = const Value.absent(),
                Value<DateTime> detectedAt = const Value.absent(),
              }) => SyncConflictsCompanion(
                id: id,
                entityType: entityType,
                syncId: syncId,
                localPayloadJson: localPayloadJson,
                serverPayloadJson: serverPayloadJson,
                serverVersion: serverVersion,
                detectedAt: detectedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String entityType,
                required String syncId,
                required String localPayloadJson,
                required String serverPayloadJson,
                required int serverVersion,
                required DateTime detectedAt,
              }) => SyncConflictsCompanion.insert(
                id: id,
                entityType: entityType,
                syncId: syncId,
                localPayloadJson: localPayloadJson,
                serverPayloadJson: serverPayloadJson,
                serverVersion: serverVersion,
                detectedAt: detectedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncConflictsTable, SyncConflictModel>(table),
                  BaseReferences<_$Database, $SyncConflictsTable, SyncConflictModel>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncConflictsTableProcessedTableManager =
    ProcessedTableManager<
      _$Database,
      $SyncConflictsTable,
      SyncConflictModel,
      $$SyncConflictsTableFilterComposer,
      $$SyncConflictsTableOrderingComposer,
      $$SyncConflictsTableAnnotationComposer,
      $$SyncConflictsTableCreateCompanionBuilder,
      $$SyncConflictsTableUpdateCompanionBuilder,
      (SyncConflictModel, BaseReferences<_$Database, $SyncConflictsTable, SyncConflictModel>),
      SyncConflictModel,
      PrefetchHooks Function()
    >;
typedef $$SyncStateTableCreateCompanionBuilder = SyncStateCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SyncStateTableUpdateCompanionBuilder = SyncStateCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SyncStateTableFilterComposer extends Composer<_$Database, $SyncStateTable> {
  $$SyncStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SyncStateTableOrderingComposer extends Composer<_$Database, $SyncStateTable> {
  $$SyncStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SyncStateTableAnnotationComposer extends Composer<_$Database, $SyncStateTable> {
  $$SyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key => $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value => $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SyncStateTableTableManager
    extends
        RootTableManager<
          _$Database,
          $SyncStateTable,
          SyncStateEntry,
          $$SyncStateTableFilterComposer,
          $$SyncStateTableOrderingComposer,
          $$SyncStateTableAnnotationComposer,
          $$SyncStateTableCreateCompanionBuilder,
          $$SyncStateTableUpdateCompanionBuilder,
          (SyncStateEntry, BaseReferences<_$Database, $SyncStateTable, SyncStateEntry>),
          SyncStateEntry,
          PrefetchHooks Function()
        > {
  $$SyncStateTableTableManager(_$Database db, $SyncStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SyncStateCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SyncStateCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncStateTable, SyncStateEntry>(table),
                  BaseReferences<_$Database, $SyncStateTable, SyncStateEntry>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncStateTableProcessedTableManager =
    ProcessedTableManager<
      _$Database,
      $SyncStateTable,
      SyncStateEntry,
      $$SyncStateTableFilterComposer,
      $$SyncStateTableOrderingComposer,
      $$SyncStateTableAnnotationComposer,
      $$SyncStateTableCreateCompanionBuilder,
      $$SyncStateTableUpdateCompanionBuilder,
      (SyncStateEntry, BaseReferences<_$Database, $SyncStateTable, SyncStateEntry>),
      SyncStateEntry,
      PrefetchHooks Function()
    >;

class $DatabaseManager {
  final _$Database _db;
  $DatabaseManager(this._db);
  $$PoemTableTableManager get poem => $$PoemTableTableManager(_db, _db.poem);
  $$TemplatesTableTableManager get templates => $$TemplatesTableTableManager(_db, _db.templates);
  $$SyncConflictsTableTableManager get syncConflicts => $$SyncConflictsTableTableManager(_db, _db.syncConflicts);
  $$SyncStateTableTableManager get syncState => $$SyncStateTableTableManager(_db, _db.syncState);
}
