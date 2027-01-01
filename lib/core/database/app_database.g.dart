// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $GradesTable extends Grades with TableInfo<$GradesTable, Grade> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GradesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<int> level = GeneratedColumn<int>(
      'level', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  @override
  List<GeneratedColumn> get $columns => [id, level];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'grades';
  @override
  VerificationContext validateIntegrity(Insertable<Grade> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('level')) {
      context.handle(
          _levelMeta, level.isAcceptableOrUnknown(data['level']!, _levelMeta));
    } else if (isInserting) {
      context.missing(_levelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Grade map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Grade(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      level: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}level'])!,
    );
  }

  @override
  $GradesTable createAlias(String alias) {
    return $GradesTable(attachedDatabase, alias);
  }
}

class Grade extends DataClass implements Insertable<Grade> {
  final int id;
  final int level;
  const Grade({required this.id, required this.level});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['level'] = Variable<int>(level);
    return map;
  }

  GradesCompanion toCompanion(bool nullToAbsent) {
    return GradesCompanion(
      id: Value(id),
      level: Value(level),
    );
  }

  factory Grade.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Grade(
      id: serializer.fromJson<int>(json['id']),
      level: serializer.fromJson<int>(json['level']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'level': serializer.toJson<int>(level),
    };
  }

  Grade copyWith({int? id, int? level}) => Grade(
        id: id ?? this.id,
        level: level ?? this.level,
      );
  Grade copyWithCompanion(GradesCompanion data) {
    return Grade(
      id: data.id.present ? data.id.value : this.id,
      level: data.level.present ? data.level.value : this.level,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Grade(')
          ..write('id: $id, ')
          ..write('level: $level')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, level);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Grade && other.id == this.id && other.level == this.level);
}

class GradesCompanion extends UpdateCompanion<Grade> {
  final Value<int> id;
  final Value<int> level;
  const GradesCompanion({
    this.id = const Value.absent(),
    this.level = const Value.absent(),
  });
  GradesCompanion.insert({
    this.id = const Value.absent(),
    required int level,
  }) : level = Value(level);
  static Insertable<Grade> custom({
    Expression<int>? id,
    Expression<int>? level,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (level != null) 'level': level,
    });
  }

  GradesCompanion copyWith({Value<int>? id, Value<int>? level}) {
    return GradesCompanion(
      id: id ?? this.id,
      level: level ?? this.level,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (level.present) {
      map['level'] = Variable<int>(level.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GradesCompanion(')
          ..write('id: $id, ')
          ..write('level: $level')
          ..write(')'))
        .toString();
  }
}

class $StreamsTable extends Streams with TableInfo<$StreamsTable, Stream> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StreamsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _slugMeta = const VerificationMeta('slug');
  @override
  late final GeneratedColumn<String> slug = GeneratedColumn<String>(
      'slug', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  @override
  List<GeneratedColumn> get $columns => [id, slug];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'streams';
  @override
  VerificationContext validateIntegrity(Insertable<Stream> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('slug')) {
      context.handle(
          _slugMeta, slug.isAcceptableOrUnknown(data['slug']!, _slugMeta));
    } else if (isInserting) {
      context.missing(_slugMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Stream map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Stream(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      slug: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}slug'])!,
    );
  }

  @override
  $StreamsTable createAlias(String alias) {
    return $StreamsTable(attachedDatabase, alias);
  }
}

class Stream extends DataClass implements Insertable<Stream> {
  final int id;
  final String slug;
  const Stream({required this.id, required this.slug});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['slug'] = Variable<String>(slug);
    return map;
  }

  StreamsCompanion toCompanion(bool nullToAbsent) {
    return StreamsCompanion(
      id: Value(id),
      slug: Value(slug),
    );
  }

  factory Stream.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Stream(
      id: serializer.fromJson<int>(json['id']),
      slug: serializer.fromJson<String>(json['slug']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'slug': serializer.toJson<String>(slug),
    };
  }

  Stream copyWith({int? id, String? slug}) => Stream(
        id: id ?? this.id,
        slug: slug ?? this.slug,
      );
  Stream copyWithCompanion(StreamsCompanion data) {
    return Stream(
      id: data.id.present ? data.id.value : this.id,
      slug: data.slug.present ? data.slug.value : this.slug,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Stream(')
          ..write('id: $id, ')
          ..write('slug: $slug')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, slug);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Stream && other.id == this.id && other.slug == this.slug);
}

class StreamsCompanion extends UpdateCompanion<Stream> {
  final Value<int> id;
  final Value<String> slug;
  const StreamsCompanion({
    this.id = const Value.absent(),
    this.slug = const Value.absent(),
  });
  StreamsCompanion.insert({
    this.id = const Value.absent(),
    required String slug,
  }) : slug = Value(slug);
  static Insertable<Stream> custom({
    Expression<int>? id,
    Expression<String>? slug,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (slug != null) 'slug': slug,
    });
  }

  StreamsCompanion copyWith({Value<int>? id, Value<String>? slug}) {
    return StreamsCompanion(
      id: id ?? this.id,
      slug: slug ?? this.slug,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (slug.present) {
      map['slug'] = Variable<String>(slug.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StreamsCompanion(')
          ..write('id: $id, ')
          ..write('slug: $slug')
          ..write(')'))
        .toString();
  }
}

class $SubjectsTable extends Subjects with TableInfo<$SubjectsTable, Subject> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _streamIdMeta =
      const VerificationMeta('streamId');
  @override
  late final GeneratedColumn<int> streamId = GeneratedColumn<int>(
      'stream_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES streams (id)'));
  static const VerificationMeta _slugMeta = const VerificationMeta('slug');
  @override
  late final GeneratedColumn<String> slug = GeneratedColumn<String>(
      'slug', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, streamId, slug, title];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subjects';
  @override
  VerificationContext validateIntegrity(Insertable<Subject> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('stream_id')) {
      context.handle(_streamIdMeta,
          streamId.isAcceptableOrUnknown(data['stream_id']!, _streamIdMeta));
    } else if (isInserting) {
      context.missing(_streamIdMeta);
    }
    if (data.containsKey('slug')) {
      context.handle(
          _slugMeta, slug.isAcceptableOrUnknown(data['slug']!, _slugMeta));
    } else if (isInserting) {
      context.missing(_slugMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {streamId, slug},
      ];
  @override
  Subject map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Subject(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      streamId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}stream_id'])!,
      slug: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}slug'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
    );
  }

  @override
  $SubjectsTable createAlias(String alias) {
    return $SubjectsTable(attachedDatabase, alias);
  }
}

class Subject extends DataClass implements Insertable<Subject> {
  final int id;
  final int streamId;
  final String slug;
  final String title;
  const Subject(
      {required this.id,
      required this.streamId,
      required this.slug,
      required this.title});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['stream_id'] = Variable<int>(streamId);
    map['slug'] = Variable<String>(slug);
    map['title'] = Variable<String>(title);
    return map;
  }

  SubjectsCompanion toCompanion(bool nullToAbsent) {
    return SubjectsCompanion(
      id: Value(id),
      streamId: Value(streamId),
      slug: Value(slug),
      title: Value(title),
    );
  }

  factory Subject.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Subject(
      id: serializer.fromJson<int>(json['id']),
      streamId: serializer.fromJson<int>(json['streamId']),
      slug: serializer.fromJson<String>(json['slug']),
      title: serializer.fromJson<String>(json['title']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'streamId': serializer.toJson<int>(streamId),
      'slug': serializer.toJson<String>(slug),
      'title': serializer.toJson<String>(title),
    };
  }

  Subject copyWith({int? id, int? streamId, String? slug, String? title}) =>
      Subject(
        id: id ?? this.id,
        streamId: streamId ?? this.streamId,
        slug: slug ?? this.slug,
        title: title ?? this.title,
      );
  Subject copyWithCompanion(SubjectsCompanion data) {
    return Subject(
      id: data.id.present ? data.id.value : this.id,
      streamId: data.streamId.present ? data.streamId.value : this.streamId,
      slug: data.slug.present ? data.slug.value : this.slug,
      title: data.title.present ? data.title.value : this.title,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Subject(')
          ..write('id: $id, ')
          ..write('streamId: $streamId, ')
          ..write('slug: $slug, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, streamId, slug, title);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Subject &&
          other.id == this.id &&
          other.streamId == this.streamId &&
          other.slug == this.slug &&
          other.title == this.title);
}

class SubjectsCompanion extends UpdateCompanion<Subject> {
  final Value<int> id;
  final Value<int> streamId;
  final Value<String> slug;
  final Value<String> title;
  const SubjectsCompanion({
    this.id = const Value.absent(),
    this.streamId = const Value.absent(),
    this.slug = const Value.absent(),
    this.title = const Value.absent(),
  });
  SubjectsCompanion.insert({
    this.id = const Value.absent(),
    required int streamId,
    required String slug,
    required String title,
  })  : streamId = Value(streamId),
        slug = Value(slug),
        title = Value(title);
  static Insertable<Subject> custom({
    Expression<int>? id,
    Expression<int>? streamId,
    Expression<String>? slug,
    Expression<String>? title,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (streamId != null) 'stream_id': streamId,
      if (slug != null) 'slug': slug,
      if (title != null) 'title': title,
    });
  }

  SubjectsCompanion copyWith(
      {Value<int>? id,
      Value<int>? streamId,
      Value<String>? slug,
      Value<String>? title}) {
    return SubjectsCompanion(
      id: id ?? this.id,
      streamId: streamId ?? this.streamId,
      slug: slug ?? this.slug,
      title: title ?? this.title,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (streamId.present) {
      map['stream_id'] = Variable<int>(streamId.value);
    }
    if (slug.present) {
      map['slug'] = Variable<String>(slug.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubjectsCompanion(')
          ..write('id: $id, ')
          ..write('streamId: $streamId, ')
          ..write('slug: $slug, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }
}

class $ContentPacksTable extends ContentPacks
    with TableInfo<$ContentPacksTable, ContentPack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ContentPacksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _packKeyMeta =
      const VerificationMeta('packKey');
  @override
  late final GeneratedColumn<String> packKey = GeneratedColumn<String>(
      'pack_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _subjectIdMeta =
      const VerificationMeta('subjectId');
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
      'subject_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES subjects (id)'));
  static const VerificationMeta _packVersionMeta =
      const VerificationMeta('packVersion');
  @override
  late final GeneratedColumn<String> packVersion = GeneratedColumn<String>(
      'pack_version', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _schemaVersionMeta =
      const VerificationMeta('schemaVersion');
  @override
  late final GeneratedColumn<String> schemaVersion = GeneratedColumn<String>(
      'schema_version', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _generatedAtMeta =
      const VerificationMeta('generatedAt');
  @override
  late final GeneratedColumn<String> generatedAt = GeneratedColumn<String>(
      'generated_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _checksumMeta =
      const VerificationMeta('checksum');
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
      'checksum', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _minimumAppVersionMeta =
      const VerificationMeta('minimumAppVersion');
  @override
  late final GeneratedColumn<String> minimumAppVersion =
      GeneratedColumn<String>('minimum_app_version', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _importedAtMeta =
      const VerificationMeta('importedAt');
  @override
  late final GeneratedColumn<String> importedAt = GeneratedColumn<String>(
      'imported_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        packKey,
        subjectId,
        packVersion,
        schemaVersion,
        generatedAt,
        checksum,
        minimumAppVersion,
        importedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'content_packs';
  @override
  VerificationContext validateIntegrity(Insertable<ContentPack> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('pack_key')) {
      context.handle(_packKeyMeta,
          packKey.isAcceptableOrUnknown(data['pack_key']!, _packKeyMeta));
    } else if (isInserting) {
      context.missing(_packKeyMeta);
    }
    if (data.containsKey('subject_id')) {
      context.handle(_subjectIdMeta,
          subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta));
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('pack_version')) {
      context.handle(
          _packVersionMeta,
          packVersion.isAcceptableOrUnknown(
              data['pack_version']!, _packVersionMeta));
    } else if (isInserting) {
      context.missing(_packVersionMeta);
    }
    if (data.containsKey('schema_version')) {
      context.handle(
          _schemaVersionMeta,
          schemaVersion.isAcceptableOrUnknown(
              data['schema_version']!, _schemaVersionMeta));
    } else if (isInserting) {
      context.missing(_schemaVersionMeta);
    }
    if (data.containsKey('generated_at')) {
      context.handle(
          _generatedAtMeta,
          generatedAt.isAcceptableOrUnknown(
              data['generated_at']!, _generatedAtMeta));
    } else if (isInserting) {
      context.missing(_generatedAtMeta);
    }
    if (data.containsKey('checksum')) {
      context.handle(_checksumMeta,
          checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta));
    } else if (isInserting) {
      context.missing(_checksumMeta);
    }
    if (data.containsKey('minimum_app_version')) {
      context.handle(
          _minimumAppVersionMeta,
          minimumAppVersion.isAcceptableOrUnknown(
              data['minimum_app_version']!, _minimumAppVersionMeta));
    } else if (isInserting) {
      context.missing(_minimumAppVersionMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
          _importedAtMeta,
          importedAt.isAcceptableOrUnknown(
              data['imported_at']!, _importedAtMeta));
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {packKey, packVersion},
      ];
  @override
  ContentPack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ContentPack(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      packKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_key'])!,
      subjectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}subject_id'])!,
      packVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_version'])!,
      schemaVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}schema_version'])!,
      generatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}generated_at'])!,
      checksum: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}checksum'])!,
      minimumAppVersion: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}minimum_app_version'])!,
      importedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}imported_at'])!,
    );
  }

  @override
  $ContentPacksTable createAlias(String alias) {
    return $ContentPacksTable(attachedDatabase, alias);
  }
}

class ContentPack extends DataClass implements Insertable<ContentPack> {
  final String id;
  final String packKey;
  final int subjectId;
  final String packVersion;
  final String schemaVersion;
  final String generatedAt;
  final String checksum;
  final String minimumAppVersion;
  final String importedAt;
  const ContentPack(
      {required this.id,
      required this.packKey,
      required this.subjectId,
      required this.packVersion,
      required this.schemaVersion,
      required this.generatedAt,
      required this.checksum,
      required this.minimumAppVersion,
      required this.importedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['pack_key'] = Variable<String>(packKey);
    map['subject_id'] = Variable<int>(subjectId);
    map['pack_version'] = Variable<String>(packVersion);
    map['schema_version'] = Variable<String>(schemaVersion);
    map['generated_at'] = Variable<String>(generatedAt);
    map['checksum'] = Variable<String>(checksum);
    map['minimum_app_version'] = Variable<String>(minimumAppVersion);
    map['imported_at'] = Variable<String>(importedAt);
    return map;
  }

  ContentPacksCompanion toCompanion(bool nullToAbsent) {
    return ContentPacksCompanion(
      id: Value(id),
      packKey: Value(packKey),
      subjectId: Value(subjectId),
      packVersion: Value(packVersion),
      schemaVersion: Value(schemaVersion),
      generatedAt: Value(generatedAt),
      checksum: Value(checksum),
      minimumAppVersion: Value(minimumAppVersion),
      importedAt: Value(importedAt),
    );
  }

  factory ContentPack.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ContentPack(
      id: serializer.fromJson<String>(json['id']),
      packKey: serializer.fromJson<String>(json['packKey']),
      subjectId: serializer.fromJson<int>(json['subjectId']),
      packVersion: serializer.fromJson<String>(json['packVersion']),
      schemaVersion: serializer.fromJson<String>(json['schemaVersion']),
      generatedAt: serializer.fromJson<String>(json['generatedAt']),
      checksum: serializer.fromJson<String>(json['checksum']),
      minimumAppVersion: serializer.fromJson<String>(json['minimumAppVersion']),
      importedAt: serializer.fromJson<String>(json['importedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'packKey': serializer.toJson<String>(packKey),
      'subjectId': serializer.toJson<int>(subjectId),
      'packVersion': serializer.toJson<String>(packVersion),
      'schemaVersion': serializer.toJson<String>(schemaVersion),
      'generatedAt': serializer.toJson<String>(generatedAt),
      'checksum': serializer.toJson<String>(checksum),
      'minimumAppVersion': serializer.toJson<String>(minimumAppVersion),
      'importedAt': serializer.toJson<String>(importedAt),
    };
  }

  ContentPack copyWith(
          {String? id,
          String? packKey,
          int? subjectId,
          String? packVersion,
          String? schemaVersion,
          String? generatedAt,
          String? checksum,
          String? minimumAppVersion,
          String? importedAt}) =>
      ContentPack(
        id: id ?? this.id,
        packKey: packKey ?? this.packKey,
        subjectId: subjectId ?? this.subjectId,
        packVersion: packVersion ?? this.packVersion,
        schemaVersion: schemaVersion ?? this.schemaVersion,
        generatedAt: generatedAt ?? this.generatedAt,
        checksum: checksum ?? this.checksum,
        minimumAppVersion: minimumAppVersion ?? this.minimumAppVersion,
        importedAt: importedAt ?? this.importedAt,
      );
  ContentPack copyWithCompanion(ContentPacksCompanion data) {
    return ContentPack(
      id: data.id.present ? data.id.value : this.id,
      packKey: data.packKey.present ? data.packKey.value : this.packKey,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      packVersion:
          data.packVersion.present ? data.packVersion.value : this.packVersion,
      schemaVersion: data.schemaVersion.present
          ? data.schemaVersion.value
          : this.schemaVersion,
      generatedAt:
          data.generatedAt.present ? data.generatedAt.value : this.generatedAt,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      minimumAppVersion: data.minimumAppVersion.present
          ? data.minimumAppVersion.value
          : this.minimumAppVersion,
      importedAt:
          data.importedAt.present ? data.importedAt.value : this.importedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ContentPack(')
          ..write('id: $id, ')
          ..write('packKey: $packKey, ')
          ..write('subjectId: $subjectId, ')
          ..write('packVersion: $packVersion, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('checksum: $checksum, ')
          ..write('minimumAppVersion: $minimumAppVersion, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, packKey, subjectId, packVersion,
      schemaVersion, generatedAt, checksum, minimumAppVersion, importedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ContentPack &&
          other.id == this.id &&
          other.packKey == this.packKey &&
          other.subjectId == this.subjectId &&
          other.packVersion == this.packVersion &&
          other.schemaVersion == this.schemaVersion &&
          other.generatedAt == this.generatedAt &&
          other.checksum == this.checksum &&
          other.minimumAppVersion == this.minimumAppVersion &&
          other.importedAt == this.importedAt);
}

class ContentPacksCompanion extends UpdateCompanion<ContentPack> {
  final Value<String> id;
  final Value<String> packKey;
  final Value<int> subjectId;
  final Value<String> packVersion;
  final Value<String> schemaVersion;
  final Value<String> generatedAt;
  final Value<String> checksum;
  final Value<String> minimumAppVersion;
  final Value<String> importedAt;
  final Value<int> rowid;
  const ContentPacksCompanion({
    this.id = const Value.absent(),
    this.packKey = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.packVersion = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.generatedAt = const Value.absent(),
    this.checksum = const Value.absent(),
    this.minimumAppVersion = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ContentPacksCompanion.insert({
    required String id,
    required String packKey,
    required int subjectId,
    required String packVersion,
    required String schemaVersion,
    required String generatedAt,
    required String checksum,
    required String minimumAppVersion,
    required String importedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        packKey = Value(packKey),
        subjectId = Value(subjectId),
        packVersion = Value(packVersion),
        schemaVersion = Value(schemaVersion),
        generatedAt = Value(generatedAt),
        checksum = Value(checksum),
        minimumAppVersion = Value(minimumAppVersion),
        importedAt = Value(importedAt);
  static Insertable<ContentPack> custom({
    Expression<String>? id,
    Expression<String>? packKey,
    Expression<int>? subjectId,
    Expression<String>? packVersion,
    Expression<String>? schemaVersion,
    Expression<String>? generatedAt,
    Expression<String>? checksum,
    Expression<String>? minimumAppVersion,
    Expression<String>? importedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (packKey != null) 'pack_key': packKey,
      if (subjectId != null) 'subject_id': subjectId,
      if (packVersion != null) 'pack_version': packVersion,
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (generatedAt != null) 'generated_at': generatedAt,
      if (checksum != null) 'checksum': checksum,
      if (minimumAppVersion != null) 'minimum_app_version': minimumAppVersion,
      if (importedAt != null) 'imported_at': importedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ContentPacksCompanion copyWith(
      {Value<String>? id,
      Value<String>? packKey,
      Value<int>? subjectId,
      Value<String>? packVersion,
      Value<String>? schemaVersion,
      Value<String>? generatedAt,
      Value<String>? checksum,
      Value<String>? minimumAppVersion,
      Value<String>? importedAt,
      Value<int>? rowid}) {
    return ContentPacksCompanion(
      id: id ?? this.id,
      packKey: packKey ?? this.packKey,
      subjectId: subjectId ?? this.subjectId,
      packVersion: packVersion ?? this.packVersion,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      generatedAt: generatedAt ?? this.generatedAt,
      checksum: checksum ?? this.checksum,
      minimumAppVersion: minimumAppVersion ?? this.minimumAppVersion,
      importedAt: importedAt ?? this.importedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (packKey.present) {
      map['pack_key'] = Variable<String>(packKey.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (packVersion.present) {
      map['pack_version'] = Variable<String>(packVersion.value);
    }
    if (schemaVersion.present) {
      map['schema_version'] = Variable<String>(schemaVersion.value);
    }
    if (generatedAt.present) {
      map['generated_at'] = Variable<String>(generatedAt.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (minimumAppVersion.present) {
      map['minimum_app_version'] = Variable<String>(minimumAppVersion.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<String>(importedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ContentPacksCompanion(')
          ..write('id: $id, ')
          ..write('packKey: $packKey, ')
          ..write('subjectId: $subjectId, ')
          ..write('packVersion: $packVersion, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('checksum: $checksum, ')
          ..write('minimumAppVersion: $minimumAppVersion, ')
          ..write('importedAt: $importedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChaptersTable extends Chapters with TableInfo<$ChaptersTable, Chapter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChaptersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _subjectIdMeta =
      const VerificationMeta('subjectId');
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
      'subject_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES subjects (id)'));
  static const VerificationMeta _gradeIdMeta =
      const VerificationMeta('gradeId');
  @override
  late final GeneratedColumn<int> gradeId = GeneratedColumn<int>(
      'grade_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES grades (id)'));
  static const VerificationMeta _sourcePackIdMeta =
      const VerificationMeta('sourcePackId');
  @override
  late final GeneratedColumn<String> sourcePackId = GeneratedColumn<String>(
      'source_pack_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES content_packs (id)'));
  static const VerificationMeta _packLocalIdMeta =
      const VerificationMeta('packLocalId');
  @override
  late final GeneratedColumn<String> packLocalId = GeneratedColumn<String>(
      'pack_local_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _orderIndexMeta =
      const VerificationMeta('orderIndex');
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
      'order_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, subjectId, gradeId, sourcePackId, packLocalId, title, orderIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapters';
  @override
  VerificationContext validateIntegrity(Insertable<Chapter> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('subject_id')) {
      context.handle(_subjectIdMeta,
          subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta));
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('grade_id')) {
      context.handle(_gradeIdMeta,
          gradeId.isAcceptableOrUnknown(data['grade_id']!, _gradeIdMeta));
    } else if (isInserting) {
      context.missing(_gradeIdMeta);
    }
    if (data.containsKey('source_pack_id')) {
      context.handle(
          _sourcePackIdMeta,
          sourcePackId.isAcceptableOrUnknown(
              data['source_pack_id']!, _sourcePackIdMeta));
    } else if (isInserting) {
      context.missing(_sourcePackIdMeta);
    }
    if (data.containsKey('pack_local_id')) {
      context.handle(
          _packLocalIdMeta,
          packLocalId.isAcceptableOrUnknown(
              data['pack_local_id']!, _packLocalIdMeta));
    } else if (isInserting) {
      context.missing(_packLocalIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
          _orderIndexMeta,
          orderIndex.isAcceptableOrUnknown(
              data['order_index']!, _orderIndexMeta));
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourcePackId, packLocalId},
      ];
  @override
  Chapter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Chapter(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      subjectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}subject_id'])!,
      gradeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}grade_id'])!,
      sourcePackId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_pack_id'])!,
      packLocalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_local_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      orderIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_index'])!,
    );
  }

  @override
  $ChaptersTable createAlias(String alias) {
    return $ChaptersTable(attachedDatabase, alias);
  }
}

class Chapter extends DataClass implements Insertable<Chapter> {
  final int id;
  final int subjectId;
  final int gradeId;
  final String sourcePackId;
  final String packLocalId;
  final String title;
  final int orderIndex;
  const Chapter(
      {required this.id,
      required this.subjectId,
      required this.gradeId,
      required this.sourcePackId,
      required this.packLocalId,
      required this.title,
      required this.orderIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['subject_id'] = Variable<int>(subjectId);
    map['grade_id'] = Variable<int>(gradeId);
    map['source_pack_id'] = Variable<String>(sourcePackId);
    map['pack_local_id'] = Variable<String>(packLocalId);
    map['title'] = Variable<String>(title);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  ChaptersCompanion toCompanion(bool nullToAbsent) {
    return ChaptersCompanion(
      id: Value(id),
      subjectId: Value(subjectId),
      gradeId: Value(gradeId),
      sourcePackId: Value(sourcePackId),
      packLocalId: Value(packLocalId),
      title: Value(title),
      orderIndex: Value(orderIndex),
    );
  }

  factory Chapter.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Chapter(
      id: serializer.fromJson<int>(json['id']),
      subjectId: serializer.fromJson<int>(json['subjectId']),
      gradeId: serializer.fromJson<int>(json['gradeId']),
      sourcePackId: serializer.fromJson<String>(json['sourcePackId']),
      packLocalId: serializer.fromJson<String>(json['packLocalId']),
      title: serializer.fromJson<String>(json['title']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'subjectId': serializer.toJson<int>(subjectId),
      'gradeId': serializer.toJson<int>(gradeId),
      'sourcePackId': serializer.toJson<String>(sourcePackId),
      'packLocalId': serializer.toJson<String>(packLocalId),
      'title': serializer.toJson<String>(title),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  Chapter copyWith(
          {int? id,
          int? subjectId,
          int? gradeId,
          String? sourcePackId,
          String? packLocalId,
          String? title,
          int? orderIndex}) =>
      Chapter(
        id: id ?? this.id,
        subjectId: subjectId ?? this.subjectId,
        gradeId: gradeId ?? this.gradeId,
        sourcePackId: sourcePackId ?? this.sourcePackId,
        packLocalId: packLocalId ?? this.packLocalId,
        title: title ?? this.title,
        orderIndex: orderIndex ?? this.orderIndex,
      );
  Chapter copyWithCompanion(ChaptersCompanion data) {
    return Chapter(
      id: data.id.present ? data.id.value : this.id,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      gradeId: data.gradeId.present ? data.gradeId.value : this.gradeId,
      sourcePackId: data.sourcePackId.present
          ? data.sourcePackId.value
          : this.sourcePackId,
      packLocalId:
          data.packLocalId.present ? data.packLocalId.value : this.packLocalId,
      title: data.title.present ? data.title.value : this.title,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Chapter(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('gradeId: $gradeId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('title: $title, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, subjectId, gradeId, sourcePackId, packLocalId, title, orderIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Chapter &&
          other.id == this.id &&
          other.subjectId == this.subjectId &&
          other.gradeId == this.gradeId &&
          other.sourcePackId == this.sourcePackId &&
          other.packLocalId == this.packLocalId &&
          other.title == this.title &&
          other.orderIndex == this.orderIndex);
}

class ChaptersCompanion extends UpdateCompanion<Chapter> {
  final Value<int> id;
  final Value<int> subjectId;
  final Value<int> gradeId;
  final Value<String> sourcePackId;
  final Value<String> packLocalId;
  final Value<String> title;
  final Value<int> orderIndex;
  const ChaptersCompanion({
    this.id = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.gradeId = const Value.absent(),
    this.sourcePackId = const Value.absent(),
    this.packLocalId = const Value.absent(),
    this.title = const Value.absent(),
    this.orderIndex = const Value.absent(),
  });
  ChaptersCompanion.insert({
    this.id = const Value.absent(),
    required int subjectId,
    required int gradeId,
    required String sourcePackId,
    required String packLocalId,
    required String title,
    required int orderIndex,
  })  : subjectId = Value(subjectId),
        gradeId = Value(gradeId),
        sourcePackId = Value(sourcePackId),
        packLocalId = Value(packLocalId),
        title = Value(title),
        orderIndex = Value(orderIndex);
  static Insertable<Chapter> custom({
    Expression<int>? id,
    Expression<int>? subjectId,
    Expression<int>? gradeId,
    Expression<String>? sourcePackId,
    Expression<String>? packLocalId,
    Expression<String>? title,
    Expression<int>? orderIndex,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (subjectId != null) 'subject_id': subjectId,
      if (gradeId != null) 'grade_id': gradeId,
      if (sourcePackId != null) 'source_pack_id': sourcePackId,
      if (packLocalId != null) 'pack_local_id': packLocalId,
      if (title != null) 'title': title,
      if (orderIndex != null) 'order_index': orderIndex,
    });
  }

  ChaptersCompanion copyWith(
      {Value<int>? id,
      Value<int>? subjectId,
      Value<int>? gradeId,
      Value<String>? sourcePackId,
      Value<String>? packLocalId,
      Value<String>? title,
      Value<int>? orderIndex}) {
    return ChaptersCompanion(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      gradeId: gradeId ?? this.gradeId,
      sourcePackId: sourcePackId ?? this.sourcePackId,
      packLocalId: packLocalId ?? this.packLocalId,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (gradeId.present) {
      map['grade_id'] = Variable<int>(gradeId.value);
    }
    if (sourcePackId.present) {
      map['source_pack_id'] = Variable<String>(sourcePackId.value);
    }
    if (packLocalId.present) {
      map['pack_local_id'] = Variable<String>(packLocalId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChaptersCompanion(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('gradeId: $gradeId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('title: $title, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }
}

class $TopicsTable extends Topics with TableInfo<$TopicsTable, Topic> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TopicsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _chapterIdMeta =
      const VerificationMeta('chapterId');
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
      'chapter_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES chapters (id)'));
  static const VerificationMeta _sourcePackIdMeta =
      const VerificationMeta('sourcePackId');
  @override
  late final GeneratedColumn<String> sourcePackId = GeneratedColumn<String>(
      'source_pack_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES content_packs (id)'));
  static const VerificationMeta _packLocalIdMeta =
      const VerificationMeta('packLocalId');
  @override
  late final GeneratedColumn<String> packLocalId = GeneratedColumn<String>(
      'pack_local_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _orderIndexMeta =
      const VerificationMeta('orderIndex');
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
      'order_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, chapterId, sourcePackId, packLocalId, title, orderIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'topics';
  @override
  VerificationContext validateIntegrity(Insertable<Topic> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('chapter_id')) {
      context.handle(_chapterIdMeta,
          chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta));
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('source_pack_id')) {
      context.handle(
          _sourcePackIdMeta,
          sourcePackId.isAcceptableOrUnknown(
              data['source_pack_id']!, _sourcePackIdMeta));
    } else if (isInserting) {
      context.missing(_sourcePackIdMeta);
    }
    if (data.containsKey('pack_local_id')) {
      context.handle(
          _packLocalIdMeta,
          packLocalId.isAcceptableOrUnknown(
              data['pack_local_id']!, _packLocalIdMeta));
    } else if (isInserting) {
      context.missing(_packLocalIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
          _orderIndexMeta,
          orderIndex.isAcceptableOrUnknown(
              data['order_index']!, _orderIndexMeta));
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourcePackId, packLocalId},
      ];
  @override
  Topic map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Topic(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      chapterId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}chapter_id'])!,
      sourcePackId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_pack_id'])!,
      packLocalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_local_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      orderIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_index'])!,
    );
  }

  @override
  $TopicsTable createAlias(String alias) {
    return $TopicsTable(attachedDatabase, alias);
  }
}

class Topic extends DataClass implements Insertable<Topic> {
  final int id;
  final int chapterId;
  final String sourcePackId;
  final String packLocalId;
  final String title;
  final int orderIndex;
  const Topic(
      {required this.id,
      required this.chapterId,
      required this.sourcePackId,
      required this.packLocalId,
      required this.title,
      required this.orderIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['chapter_id'] = Variable<int>(chapterId);
    map['source_pack_id'] = Variable<String>(sourcePackId);
    map['pack_local_id'] = Variable<String>(packLocalId);
    map['title'] = Variable<String>(title);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  TopicsCompanion toCompanion(bool nullToAbsent) {
    return TopicsCompanion(
      id: Value(id),
      chapterId: Value(chapterId),
      sourcePackId: Value(sourcePackId),
      packLocalId: Value(packLocalId),
      title: Value(title),
      orderIndex: Value(orderIndex),
    );
  }

  factory Topic.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Topic(
      id: serializer.fromJson<int>(json['id']),
      chapterId: serializer.fromJson<int>(json['chapterId']),
      sourcePackId: serializer.fromJson<String>(json['sourcePackId']),
      packLocalId: serializer.fromJson<String>(json['packLocalId']),
      title: serializer.fromJson<String>(json['title']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'chapterId': serializer.toJson<int>(chapterId),
      'sourcePackId': serializer.toJson<String>(sourcePackId),
      'packLocalId': serializer.toJson<String>(packLocalId),
      'title': serializer.toJson<String>(title),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  Topic copyWith(
          {int? id,
          int? chapterId,
          String? sourcePackId,
          String? packLocalId,
          String? title,
          int? orderIndex}) =>
      Topic(
        id: id ?? this.id,
        chapterId: chapterId ?? this.chapterId,
        sourcePackId: sourcePackId ?? this.sourcePackId,
        packLocalId: packLocalId ?? this.packLocalId,
        title: title ?? this.title,
        orderIndex: orderIndex ?? this.orderIndex,
      );
  Topic copyWithCompanion(TopicsCompanion data) {
    return Topic(
      id: data.id.present ? data.id.value : this.id,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      sourcePackId: data.sourcePackId.present
          ? data.sourcePackId.value
          : this.sourcePackId,
      packLocalId:
          data.packLocalId.present ? data.packLocalId.value : this.packLocalId,
      title: data.title.present ? data.title.value : this.title,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Topic(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('title: $title, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, chapterId, sourcePackId, packLocalId, title, orderIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Topic &&
          other.id == this.id &&
          other.chapterId == this.chapterId &&
          other.sourcePackId == this.sourcePackId &&
          other.packLocalId == this.packLocalId &&
          other.title == this.title &&
          other.orderIndex == this.orderIndex);
}

class TopicsCompanion extends UpdateCompanion<Topic> {
  final Value<int> id;
  final Value<int> chapterId;
  final Value<String> sourcePackId;
  final Value<String> packLocalId;
  final Value<String> title;
  final Value<int> orderIndex;
  const TopicsCompanion({
    this.id = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.sourcePackId = const Value.absent(),
    this.packLocalId = const Value.absent(),
    this.title = const Value.absent(),
    this.orderIndex = const Value.absent(),
  });
  TopicsCompanion.insert({
    this.id = const Value.absent(),
    required int chapterId,
    required String sourcePackId,
    required String packLocalId,
    required String title,
    required int orderIndex,
  })  : chapterId = Value(chapterId),
        sourcePackId = Value(sourcePackId),
        packLocalId = Value(packLocalId),
        title = Value(title),
        orderIndex = Value(orderIndex);
  static Insertable<Topic> custom({
    Expression<int>? id,
    Expression<int>? chapterId,
    Expression<String>? sourcePackId,
    Expression<String>? packLocalId,
    Expression<String>? title,
    Expression<int>? orderIndex,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chapterId != null) 'chapter_id': chapterId,
      if (sourcePackId != null) 'source_pack_id': sourcePackId,
      if (packLocalId != null) 'pack_local_id': packLocalId,
      if (title != null) 'title': title,
      if (orderIndex != null) 'order_index': orderIndex,
    });
  }

  TopicsCompanion copyWith(
      {Value<int>? id,
      Value<int>? chapterId,
      Value<String>? sourcePackId,
      Value<String>? packLocalId,
      Value<String>? title,
      Value<int>? orderIndex}) {
    return TopicsCompanion(
      id: id ?? this.id,
      chapterId: chapterId ?? this.chapterId,
      sourcePackId: sourcePackId ?? this.sourcePackId,
      packLocalId: packLocalId ?? this.packLocalId,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (sourcePackId.present) {
      map['source_pack_id'] = Variable<String>(sourcePackId.value);
    }
    if (packLocalId.present) {
      map['pack_local_id'] = Variable<String>(packLocalId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TopicsCompanion(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('title: $title, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }
}

class $QuestionsTable extends Questions
    with TableInfo<$QuestionsTable, Question> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sourcePackIdMeta =
      const VerificationMeta('sourcePackId');
  @override
  late final GeneratedColumn<String> sourcePackId = GeneratedColumn<String>(
      'source_pack_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES content_packs (id)'));
  static const VerificationMeta _packLocalIdMeta =
      const VerificationMeta('packLocalId');
  @override
  late final GeneratedColumn<String> packLocalId = GeneratedColumn<String>(
      'pack_local_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _promptMeta = const VerificationMeta('prompt');
  @override
  late final GeneratedColumn<String> prompt = GeneratedColumn<String>(
      'prompt', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _choicesJsonMeta =
      const VerificationMeta('choicesJson');
  @override
  late final GeneratedColumn<String> choicesJson = GeneratedColumn<String>(
      'choices_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _correctChoiceIndexMeta =
      const VerificationMeta('correctChoiceIndex');
  @override
  late final GeneratedColumn<int> correctChoiceIndex = GeneratedColumn<int>(
      'correct_choice_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _explanationMeta =
      const VerificationMeta('explanation');
  @override
  late final GeneratedColumn<String> explanation = GeneratedColumn<String>(
      'explanation', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _textbookReferenceMeta =
      const VerificationMeta('textbookReference');
  @override
  late final GeneratedColumn<String> textbookReference =
      GeneratedColumn<String>('textbook_reference', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _examYearEcMeta =
      const VerificationMeta('examYearEc');
  @override
  late final GeneratedColumn<int> examYearEc = GeneratedColumn<int>(
      'exam_year_ec', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _imageReferenceMeta =
      const VerificationMeta('imageReference');
  @override
  late final GeneratedColumn<String> imageReference = GeneratedColumn<String>(
      'image_reference', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _graphReferenceMeta =
      const VerificationMeta('graphReference');
  @override
  late final GeneratedColumn<String> graphReference = GeneratedColumn<String>(
      'graph_reference', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _diagramReferenceMeta =
      const VerificationMeta('diagramReference');
  @override
  late final GeneratedColumn<String> diagramReference = GeneratedColumn<String>(
      'diagram_reference', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _tableReferenceMeta =
      const VerificationMeta('tableReference');
  @override
  late final GeneratedColumn<String> tableReference = GeneratedColumn<String>(
      'table_reference', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourcePackId,
        packLocalId,
        prompt,
        choicesJson,
        correctChoiceIndex,
        explanation,
        textbookReference,
        examYearEc,
        imageReference,
        graphReference,
        diagramReference,
        tableReference
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'questions';
  @override
  VerificationContext validateIntegrity(Insertable<Question> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_pack_id')) {
      context.handle(
          _sourcePackIdMeta,
          sourcePackId.isAcceptableOrUnknown(
              data['source_pack_id']!, _sourcePackIdMeta));
    } else if (isInserting) {
      context.missing(_sourcePackIdMeta);
    }
    if (data.containsKey('pack_local_id')) {
      context.handle(
          _packLocalIdMeta,
          packLocalId.isAcceptableOrUnknown(
              data['pack_local_id']!, _packLocalIdMeta));
    } else if (isInserting) {
      context.missing(_packLocalIdMeta);
    }
    if (data.containsKey('prompt')) {
      context.handle(_promptMeta,
          prompt.isAcceptableOrUnknown(data['prompt']!, _promptMeta));
    } else if (isInserting) {
      context.missing(_promptMeta);
    }
    if (data.containsKey('choices_json')) {
      context.handle(
          _choicesJsonMeta,
          choicesJson.isAcceptableOrUnknown(
              data['choices_json']!, _choicesJsonMeta));
    } else if (isInserting) {
      context.missing(_choicesJsonMeta);
    }
    if (data.containsKey('correct_choice_index')) {
      context.handle(
          _correctChoiceIndexMeta,
          correctChoiceIndex.isAcceptableOrUnknown(
              data['correct_choice_index']!, _correctChoiceIndexMeta));
    } else if (isInserting) {
      context.missing(_correctChoiceIndexMeta);
    }
    if (data.containsKey('explanation')) {
      context.handle(
          _explanationMeta,
          explanation.isAcceptableOrUnknown(
              data['explanation']!, _explanationMeta));
    }
    if (data.containsKey('textbook_reference')) {
      context.handle(
          _textbookReferenceMeta,
          textbookReference.isAcceptableOrUnknown(
              data['textbook_reference']!, _textbookReferenceMeta));
    }
    if (data.containsKey('exam_year_ec')) {
      context.handle(
          _examYearEcMeta,
          examYearEc.isAcceptableOrUnknown(
              data['exam_year_ec']!, _examYearEcMeta));
    }
    if (data.containsKey('image_reference')) {
      context.handle(
          _imageReferenceMeta,
          imageReference.isAcceptableOrUnknown(
              data['image_reference']!, _imageReferenceMeta));
    }
    if (data.containsKey('graph_reference')) {
      context.handle(
          _graphReferenceMeta,
          graphReference.isAcceptableOrUnknown(
              data['graph_reference']!, _graphReferenceMeta));
    }
    if (data.containsKey('diagram_reference')) {
      context.handle(
          _diagramReferenceMeta,
          diagramReference.isAcceptableOrUnknown(
              data['diagram_reference']!, _diagramReferenceMeta));
    }
    if (data.containsKey('table_reference')) {
      context.handle(
          _tableReferenceMeta,
          tableReference.isAcceptableOrUnknown(
              data['table_reference']!, _tableReferenceMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourcePackId, packLocalId},
      ];
  @override
  Question map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Question(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourcePackId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_pack_id'])!,
      packLocalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_local_id'])!,
      prompt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}prompt'])!,
      choicesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}choices_json'])!,
      correctChoiceIndex: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}correct_choice_index'])!,
      explanation: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}explanation']),
      textbookReference: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}textbook_reference']),
      examYearEc: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}exam_year_ec']),
      imageReference: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}image_reference']),
      graphReference: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}graph_reference']),
      diagramReference: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}diagram_reference']),
      tableReference: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}table_reference']),
    );
  }

  @override
  $QuestionsTable createAlias(String alias) {
    return $QuestionsTable(attachedDatabase, alias);
  }
}

class Question extends DataClass implements Insertable<Question> {
  final int id;
  final String sourcePackId;
  final String packLocalId;
  final String prompt;
  final String choicesJson;
  final int correctChoiceIndex;
  final String? explanation;
  final String? textbookReference;
  final int? examYearEc;
  final String? imageReference;
  final String? graphReference;
  final String? diagramReference;
  final String? tableReference;
  const Question(
      {required this.id,
      required this.sourcePackId,
      required this.packLocalId,
      required this.prompt,
      required this.choicesJson,
      required this.correctChoiceIndex,
      this.explanation,
      this.textbookReference,
      this.examYearEc,
      this.imageReference,
      this.graphReference,
      this.diagramReference,
      this.tableReference});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_pack_id'] = Variable<String>(sourcePackId);
    map['pack_local_id'] = Variable<String>(packLocalId);
    map['prompt'] = Variable<String>(prompt);
    map['choices_json'] = Variable<String>(choicesJson);
    map['correct_choice_index'] = Variable<int>(correctChoiceIndex);
    if (!nullToAbsent || explanation != null) {
      map['explanation'] = Variable<String>(explanation);
    }
    if (!nullToAbsent || textbookReference != null) {
      map['textbook_reference'] = Variable<String>(textbookReference);
    }
    if (!nullToAbsent || examYearEc != null) {
      map['exam_year_ec'] = Variable<int>(examYearEc);
    }
    if (!nullToAbsent || imageReference != null) {
      map['image_reference'] = Variable<String>(imageReference);
    }
    if (!nullToAbsent || graphReference != null) {
      map['graph_reference'] = Variable<String>(graphReference);
    }
    if (!nullToAbsent || diagramReference != null) {
      map['diagram_reference'] = Variable<String>(diagramReference);
    }
    if (!nullToAbsent || tableReference != null) {
      map['table_reference'] = Variable<String>(tableReference);
    }
    return map;
  }

  QuestionsCompanion toCompanion(bool nullToAbsent) {
    return QuestionsCompanion(
      id: Value(id),
      sourcePackId: Value(sourcePackId),
      packLocalId: Value(packLocalId),
      prompt: Value(prompt),
      choicesJson: Value(choicesJson),
      correctChoiceIndex: Value(correctChoiceIndex),
      explanation: explanation == null && nullToAbsent
          ? const Value.absent()
          : Value(explanation),
      textbookReference: textbookReference == null && nullToAbsent
          ? const Value.absent()
          : Value(textbookReference),
      examYearEc: examYearEc == null && nullToAbsent
          ? const Value.absent()
          : Value(examYearEc),
      imageReference: imageReference == null && nullToAbsent
          ? const Value.absent()
          : Value(imageReference),
      graphReference: graphReference == null && nullToAbsent
          ? const Value.absent()
          : Value(graphReference),
      diagramReference: diagramReference == null && nullToAbsent
          ? const Value.absent()
          : Value(diagramReference),
      tableReference: tableReference == null && nullToAbsent
          ? const Value.absent()
          : Value(tableReference),
    );
  }

  factory Question.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Question(
      id: serializer.fromJson<int>(json['id']),
      sourcePackId: serializer.fromJson<String>(json['sourcePackId']),
      packLocalId: serializer.fromJson<String>(json['packLocalId']),
      prompt: serializer.fromJson<String>(json['prompt']),
      choicesJson: serializer.fromJson<String>(json['choicesJson']),
      correctChoiceIndex: serializer.fromJson<int>(json['correctChoiceIndex']),
      explanation: serializer.fromJson<String?>(json['explanation']),
      textbookReference:
          serializer.fromJson<String?>(json['textbookReference']),
      examYearEc: serializer.fromJson<int?>(json['examYearEc']),
      imageReference: serializer.fromJson<String?>(json['imageReference']),
      graphReference: serializer.fromJson<String?>(json['graphReference']),
      diagramReference: serializer.fromJson<String?>(json['diagramReference']),
      tableReference: serializer.fromJson<String?>(json['tableReference']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourcePackId': serializer.toJson<String>(sourcePackId),
      'packLocalId': serializer.toJson<String>(packLocalId),
      'prompt': serializer.toJson<String>(prompt),
      'choicesJson': serializer.toJson<String>(choicesJson),
      'correctChoiceIndex': serializer.toJson<int>(correctChoiceIndex),
      'explanation': serializer.toJson<String?>(explanation),
      'textbookReference': serializer.toJson<String?>(textbookReference),
      'examYearEc': serializer.toJson<int?>(examYearEc),
      'imageReference': serializer.toJson<String?>(imageReference),
      'graphReference': serializer.toJson<String?>(graphReference),
      'diagramReference': serializer.toJson<String?>(diagramReference),
      'tableReference': serializer.toJson<String?>(tableReference),
    };
  }

  Question copyWith(
          {int? id,
          String? sourcePackId,
          String? packLocalId,
          String? prompt,
          String? choicesJson,
          int? correctChoiceIndex,
          Value<String?> explanation = const Value.absent(),
          Value<String?> textbookReference = const Value.absent(),
          Value<int?> examYearEc = const Value.absent(),
          Value<String?> imageReference = const Value.absent(),
          Value<String?> graphReference = const Value.absent(),
          Value<String?> diagramReference = const Value.absent(),
          Value<String?> tableReference = const Value.absent()}) =>
      Question(
        id: id ?? this.id,
        sourcePackId: sourcePackId ?? this.sourcePackId,
        packLocalId: packLocalId ?? this.packLocalId,
        prompt: prompt ?? this.prompt,
        choicesJson: choicesJson ?? this.choicesJson,
        correctChoiceIndex: correctChoiceIndex ?? this.correctChoiceIndex,
        explanation: explanation.present ? explanation.value : this.explanation,
        textbookReference: textbookReference.present
            ? textbookReference.value
            : this.textbookReference,
        examYearEc: examYearEc.present ? examYearEc.value : this.examYearEc,
        imageReference:
            imageReference.present ? imageReference.value : this.imageReference,
        graphReference:
            graphReference.present ? graphReference.value : this.graphReference,
        diagramReference: diagramReference.present
            ? diagramReference.value
            : this.diagramReference,
        tableReference:
            tableReference.present ? tableReference.value : this.tableReference,
      );
  Question copyWithCompanion(QuestionsCompanion data) {
    return Question(
      id: data.id.present ? data.id.value : this.id,
      sourcePackId: data.sourcePackId.present
          ? data.sourcePackId.value
          : this.sourcePackId,
      packLocalId:
          data.packLocalId.present ? data.packLocalId.value : this.packLocalId,
      prompt: data.prompt.present ? data.prompt.value : this.prompt,
      choicesJson:
          data.choicesJson.present ? data.choicesJson.value : this.choicesJson,
      correctChoiceIndex: data.correctChoiceIndex.present
          ? data.correctChoiceIndex.value
          : this.correctChoiceIndex,
      explanation:
          data.explanation.present ? data.explanation.value : this.explanation,
      textbookReference: data.textbookReference.present
          ? data.textbookReference.value
          : this.textbookReference,
      examYearEc:
          data.examYearEc.present ? data.examYearEc.value : this.examYearEc,
      imageReference: data.imageReference.present
          ? data.imageReference.value
          : this.imageReference,
      graphReference: data.graphReference.present
          ? data.graphReference.value
          : this.graphReference,
      diagramReference: data.diagramReference.present
          ? data.diagramReference.value
          : this.diagramReference,
      tableReference: data.tableReference.present
          ? data.tableReference.value
          : this.tableReference,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Question(')
          ..write('id: $id, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('prompt: $prompt, ')
          ..write('choicesJson: $choicesJson, ')
          ..write('correctChoiceIndex: $correctChoiceIndex, ')
          ..write('explanation: $explanation, ')
          ..write('textbookReference: $textbookReference, ')
          ..write('examYearEc: $examYearEc, ')
          ..write('imageReference: $imageReference, ')
          ..write('graphReference: $graphReference, ')
          ..write('diagramReference: $diagramReference, ')
          ..write('tableReference: $tableReference')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sourcePackId,
      packLocalId,
      prompt,
      choicesJson,
      correctChoiceIndex,
      explanation,
      textbookReference,
      examYearEc,
      imageReference,
      graphReference,
      diagramReference,
      tableReference);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Question &&
          other.id == this.id &&
          other.sourcePackId == this.sourcePackId &&
          other.packLocalId == this.packLocalId &&
          other.prompt == this.prompt &&
          other.choicesJson == this.choicesJson &&
          other.correctChoiceIndex == this.correctChoiceIndex &&
          other.explanation == this.explanation &&
          other.textbookReference == this.textbookReference &&
          other.examYearEc == this.examYearEc &&
          other.imageReference == this.imageReference &&
          other.graphReference == this.graphReference &&
          other.diagramReference == this.diagramReference &&
          other.tableReference == this.tableReference);
}

class QuestionsCompanion extends UpdateCompanion<Question> {
  final Value<int> id;
  final Value<String> sourcePackId;
  final Value<String> packLocalId;
  final Value<String> prompt;
  final Value<String> choicesJson;
  final Value<int> correctChoiceIndex;
  final Value<String?> explanation;
  final Value<String?> textbookReference;
  final Value<int?> examYearEc;
  final Value<String?> imageReference;
  final Value<String?> graphReference;
  final Value<String?> diagramReference;
  final Value<String?> tableReference;
  const QuestionsCompanion({
    this.id = const Value.absent(),
    this.sourcePackId = const Value.absent(),
    this.packLocalId = const Value.absent(),
    this.prompt = const Value.absent(),
    this.choicesJson = const Value.absent(),
    this.correctChoiceIndex = const Value.absent(),
    this.explanation = const Value.absent(),
    this.textbookReference = const Value.absent(),
    this.examYearEc = const Value.absent(),
    this.imageReference = const Value.absent(),
    this.graphReference = const Value.absent(),
    this.diagramReference = const Value.absent(),
    this.tableReference = const Value.absent(),
  });
  QuestionsCompanion.insert({
    this.id = const Value.absent(),
    required String sourcePackId,
    required String packLocalId,
    required String prompt,
    required String choicesJson,
    required int correctChoiceIndex,
    this.explanation = const Value.absent(),
    this.textbookReference = const Value.absent(),
    this.examYearEc = const Value.absent(),
    this.imageReference = const Value.absent(),
    this.graphReference = const Value.absent(),
    this.diagramReference = const Value.absent(),
    this.tableReference = const Value.absent(),
  })  : sourcePackId = Value(sourcePackId),
        packLocalId = Value(packLocalId),
        prompt = Value(prompt),
        choicesJson = Value(choicesJson),
        correctChoiceIndex = Value(correctChoiceIndex);
  static Insertable<Question> custom({
    Expression<int>? id,
    Expression<String>? sourcePackId,
    Expression<String>? packLocalId,
    Expression<String>? prompt,
    Expression<String>? choicesJson,
    Expression<int>? correctChoiceIndex,
    Expression<String>? explanation,
    Expression<String>? textbookReference,
    Expression<int>? examYearEc,
    Expression<String>? imageReference,
    Expression<String>? graphReference,
    Expression<String>? diagramReference,
    Expression<String>? tableReference,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourcePackId != null) 'source_pack_id': sourcePackId,
      if (packLocalId != null) 'pack_local_id': packLocalId,
      if (prompt != null) 'prompt': prompt,
      if (choicesJson != null) 'choices_json': choicesJson,
      if (correctChoiceIndex != null)
        'correct_choice_index': correctChoiceIndex,
      if (explanation != null) 'explanation': explanation,
      if (textbookReference != null) 'textbook_reference': textbookReference,
      if (examYearEc != null) 'exam_year_ec': examYearEc,
      if (imageReference != null) 'image_reference': imageReference,
      if (graphReference != null) 'graph_reference': graphReference,
      if (diagramReference != null) 'diagram_reference': diagramReference,
      if (tableReference != null) 'table_reference': tableReference,
    });
  }

  QuestionsCompanion copyWith(
      {Value<int>? id,
      Value<String>? sourcePackId,
      Value<String>? packLocalId,
      Value<String>? prompt,
      Value<String>? choicesJson,
      Value<int>? correctChoiceIndex,
      Value<String?>? explanation,
      Value<String?>? textbookReference,
      Value<int?>? examYearEc,
      Value<String?>? imageReference,
      Value<String?>? graphReference,
      Value<String?>? diagramReference,
      Value<String?>? tableReference}) {
    return QuestionsCompanion(
      id: id ?? this.id,
      sourcePackId: sourcePackId ?? this.sourcePackId,
      packLocalId: packLocalId ?? this.packLocalId,
      prompt: prompt ?? this.prompt,
      choicesJson: choicesJson ?? this.choicesJson,
      correctChoiceIndex: correctChoiceIndex ?? this.correctChoiceIndex,
      explanation: explanation ?? this.explanation,
      textbookReference: textbookReference ?? this.textbookReference,
      examYearEc: examYearEc ?? this.examYearEc,
      imageReference: imageReference ?? this.imageReference,
      graphReference: graphReference ?? this.graphReference,
      diagramReference: diagramReference ?? this.diagramReference,
      tableReference: tableReference ?? this.tableReference,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourcePackId.present) {
      map['source_pack_id'] = Variable<String>(sourcePackId.value);
    }
    if (packLocalId.present) {
      map['pack_local_id'] = Variable<String>(packLocalId.value);
    }
    if (prompt.present) {
      map['prompt'] = Variable<String>(prompt.value);
    }
    if (choicesJson.present) {
      map['choices_json'] = Variable<String>(choicesJson.value);
    }
    if (correctChoiceIndex.present) {
      map['correct_choice_index'] = Variable<int>(correctChoiceIndex.value);
    }
    if (explanation.present) {
      map['explanation'] = Variable<String>(explanation.value);
    }
    if (textbookReference.present) {
      map['textbook_reference'] = Variable<String>(textbookReference.value);
    }
    if (examYearEc.present) {
      map['exam_year_ec'] = Variable<int>(examYearEc.value);
    }
    if (imageReference.present) {
      map['image_reference'] = Variable<String>(imageReference.value);
    }
    if (graphReference.present) {
      map['graph_reference'] = Variable<String>(graphReference.value);
    }
    if (diagramReference.present) {
      map['diagram_reference'] = Variable<String>(diagramReference.value);
    }
    if (tableReference.present) {
      map['table_reference'] = Variable<String>(tableReference.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionsCompanion(')
          ..write('id: $id, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('prompt: $prompt, ')
          ..write('choicesJson: $choicesJson, ')
          ..write('correctChoiceIndex: $correctChoiceIndex, ')
          ..write('explanation: $explanation, ')
          ..write('textbookReference: $textbookReference, ')
          ..write('examYearEc: $examYearEc, ')
          ..write('imageReference: $imageReference, ')
          ..write('graphReference: $graphReference, ')
          ..write('diagramReference: $diagramReference, ')
          ..write('tableReference: $tableReference')
          ..write(')'))
        .toString();
  }
}

class $QuestionTopicsTable extends QuestionTopics
    with TableInfo<$QuestionTopicsTable, QuestionTopic> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionTopicsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _questionIdMeta =
      const VerificationMeta('questionId');
  @override
  late final GeneratedColumn<int> questionId = GeneratedColumn<int>(
      'question_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES questions (id)'));
  static const VerificationMeta _topicIdMeta =
      const VerificationMeta('topicId');
  @override
  late final GeneratedColumn<int> topicId = GeneratedColumn<int>(
      'topic_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES topics (id)'));
  @override
  List<GeneratedColumn> get $columns => [questionId, topicId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'question_topics';
  @override
  VerificationContext validateIntegrity(Insertable<QuestionTopic> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('question_id')) {
      context.handle(
          _questionIdMeta,
          questionId.isAcceptableOrUnknown(
              data['question_id']!, _questionIdMeta));
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('topic_id')) {
      context.handle(_topicIdMeta,
          topicId.isAcceptableOrUnknown(data['topic_id']!, _topicIdMeta));
    } else if (isInserting) {
      context.missing(_topicIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {questionId, topicId};
  @override
  QuestionTopic map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuestionTopic(
      questionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}question_id'])!,
      topicId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}topic_id'])!,
    );
  }

  @override
  $QuestionTopicsTable createAlias(String alias) {
    return $QuestionTopicsTable(attachedDatabase, alias);
  }
}

class QuestionTopic extends DataClass implements Insertable<QuestionTopic> {
  final int questionId;
  final int topicId;
  const QuestionTopic({required this.questionId, required this.topicId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['question_id'] = Variable<int>(questionId);
    map['topic_id'] = Variable<int>(topicId);
    return map;
  }

  QuestionTopicsCompanion toCompanion(bool nullToAbsent) {
    return QuestionTopicsCompanion(
      questionId: Value(questionId),
      topicId: Value(topicId),
    );
  }

  factory QuestionTopic.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuestionTopic(
      questionId: serializer.fromJson<int>(json['questionId']),
      topicId: serializer.fromJson<int>(json['topicId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'questionId': serializer.toJson<int>(questionId),
      'topicId': serializer.toJson<int>(topicId),
    };
  }

  QuestionTopic copyWith({int? questionId, int? topicId}) => QuestionTopic(
        questionId: questionId ?? this.questionId,
        topicId: topicId ?? this.topicId,
      );
  QuestionTopic copyWithCompanion(QuestionTopicsCompanion data) {
    return QuestionTopic(
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      topicId: data.topicId.present ? data.topicId.value : this.topicId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuestionTopic(')
          ..write('questionId: $questionId, ')
          ..write('topicId: $topicId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(questionId, topicId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionTopic &&
          other.questionId == this.questionId &&
          other.topicId == this.topicId);
}

class QuestionTopicsCompanion extends UpdateCompanion<QuestionTopic> {
  final Value<int> questionId;
  final Value<int> topicId;
  final Value<int> rowid;
  const QuestionTopicsCompanion({
    this.questionId = const Value.absent(),
    this.topicId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuestionTopicsCompanion.insert({
    required int questionId,
    required int topicId,
    this.rowid = const Value.absent(),
  })  : questionId = Value(questionId),
        topicId = Value(topicId);
  static Insertable<QuestionTopic> custom({
    Expression<int>? questionId,
    Expression<int>? topicId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (questionId != null) 'question_id': questionId,
      if (topicId != null) 'topic_id': topicId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuestionTopicsCompanion copyWith(
      {Value<int>? questionId, Value<int>? topicId, Value<int>? rowid}) {
    return QuestionTopicsCompanion(
      questionId: questionId ?? this.questionId,
      topicId: topicId ?? this.topicId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (questionId.present) {
      map['question_id'] = Variable<int>(questionId.value);
    }
    if (topicId.present) {
      map['topic_id'] = Variable<int>(topicId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionTopicsCompanion(')
          ..write('questionId: $questionId, ')
          ..write('topicId: $topicId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExamsTable extends Exams with TableInfo<$ExamsTable, Exam> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sourcePackIdMeta =
      const VerificationMeta('sourcePackId');
  @override
  late final GeneratedColumn<String> sourcePackId = GeneratedColumn<String>(
      'source_pack_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES content_packs (id)'));
  static const VerificationMeta _packLocalIdMeta =
      const VerificationMeta('packLocalId');
  @override
  late final GeneratedColumn<String> packLocalId = GeneratedColumn<String>(
      'pack_local_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _subjectIdMeta =
      const VerificationMeta('subjectId');
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
      'subject_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES subjects (id)'));
  static const VerificationMeta _examYearEcMeta =
      const VerificationMeta('examYearEc');
  @override
  late final GeneratedColumn<int> examYearEc = GeneratedColumn<int>(
      'exam_year_ec', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _durationSecondsMeta =
      const VerificationMeta('durationSeconds');
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
      'duration_seconds', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourcePackId,
        packLocalId,
        subjectId,
        examYearEc,
        title,
        durationSeconds
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exams';
  @override
  VerificationContext validateIntegrity(Insertable<Exam> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_pack_id')) {
      context.handle(
          _sourcePackIdMeta,
          sourcePackId.isAcceptableOrUnknown(
              data['source_pack_id']!, _sourcePackIdMeta));
    } else if (isInserting) {
      context.missing(_sourcePackIdMeta);
    }
    if (data.containsKey('pack_local_id')) {
      context.handle(
          _packLocalIdMeta,
          packLocalId.isAcceptableOrUnknown(
              data['pack_local_id']!, _packLocalIdMeta));
    } else if (isInserting) {
      context.missing(_packLocalIdMeta);
    }
    if (data.containsKey('subject_id')) {
      context.handle(_subjectIdMeta,
          subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta));
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('exam_year_ec')) {
      context.handle(
          _examYearEcMeta,
          examYearEc.isAcceptableOrUnknown(
              data['exam_year_ec']!, _examYearEcMeta));
    } else if (isInserting) {
      context.missing(_examYearEcMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
          _durationSecondsMeta,
          durationSeconds.isAcceptableOrUnknown(
              data['duration_seconds']!, _durationSecondsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourcePackId, packLocalId},
        {sourcePackId, subjectId, examYearEc},
      ];
  @override
  Exam map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Exam(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourcePackId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_pack_id'])!,
      packLocalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_local_id'])!,
      subjectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}subject_id'])!,
      examYearEc: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}exam_year_ec'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title']),
      durationSeconds: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_seconds']),
    );
  }

  @override
  $ExamsTable createAlias(String alias) {
    return $ExamsTable(attachedDatabase, alias);
  }
}

class Exam extends DataClass implements Insertable<Exam> {
  final int id;
  final String sourcePackId;
  final String packLocalId;
  final int subjectId;
  final int examYearEc;
  final String? title;
  final int? durationSeconds;
  const Exam(
      {required this.id,
      required this.sourcePackId,
      required this.packLocalId,
      required this.subjectId,
      required this.examYearEc,
      this.title,
      this.durationSeconds});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_pack_id'] = Variable<String>(sourcePackId);
    map['pack_local_id'] = Variable<String>(packLocalId);
    map['subject_id'] = Variable<int>(subjectId);
    map['exam_year_ec'] = Variable<int>(examYearEc);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || durationSeconds != null) {
      map['duration_seconds'] = Variable<int>(durationSeconds);
    }
    return map;
  }

  ExamsCompanion toCompanion(bool nullToAbsent) {
    return ExamsCompanion(
      id: Value(id),
      sourcePackId: Value(sourcePackId),
      packLocalId: Value(packLocalId),
      subjectId: Value(subjectId),
      examYearEc: Value(examYearEc),
      title:
          title == null && nullToAbsent ? const Value.absent() : Value(title),
      durationSeconds: durationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(durationSeconds),
    );
  }

  factory Exam.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Exam(
      id: serializer.fromJson<int>(json['id']),
      sourcePackId: serializer.fromJson<String>(json['sourcePackId']),
      packLocalId: serializer.fromJson<String>(json['packLocalId']),
      subjectId: serializer.fromJson<int>(json['subjectId']),
      examYearEc: serializer.fromJson<int>(json['examYearEc']),
      title: serializer.fromJson<String?>(json['title']),
      durationSeconds: serializer.fromJson<int?>(json['durationSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourcePackId': serializer.toJson<String>(sourcePackId),
      'packLocalId': serializer.toJson<String>(packLocalId),
      'subjectId': serializer.toJson<int>(subjectId),
      'examYearEc': serializer.toJson<int>(examYearEc),
      'title': serializer.toJson<String?>(title),
      'durationSeconds': serializer.toJson<int?>(durationSeconds),
    };
  }

  Exam copyWith(
          {int? id,
          String? sourcePackId,
          String? packLocalId,
          int? subjectId,
          int? examYearEc,
          Value<String?> title = const Value.absent(),
          Value<int?> durationSeconds = const Value.absent()}) =>
      Exam(
        id: id ?? this.id,
        sourcePackId: sourcePackId ?? this.sourcePackId,
        packLocalId: packLocalId ?? this.packLocalId,
        subjectId: subjectId ?? this.subjectId,
        examYearEc: examYearEc ?? this.examYearEc,
        title: title.present ? title.value : this.title,
        durationSeconds: durationSeconds.present
            ? durationSeconds.value
            : this.durationSeconds,
      );
  Exam copyWithCompanion(ExamsCompanion data) {
    return Exam(
      id: data.id.present ? data.id.value : this.id,
      sourcePackId: data.sourcePackId.present
          ? data.sourcePackId.value
          : this.sourcePackId,
      packLocalId:
          data.packLocalId.present ? data.packLocalId.value : this.packLocalId,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      examYearEc:
          data.examYearEc.present ? data.examYearEc.value : this.examYearEc,
      title: data.title.present ? data.title.value : this.title,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Exam(')
          ..write('id: $id, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('subjectId: $subjectId, ')
          ..write('examYearEc: $examYearEc, ')
          ..write('title: $title, ')
          ..write('durationSeconds: $durationSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, sourcePackId, packLocalId, subjectId,
      examYearEc, title, durationSeconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Exam &&
          other.id == this.id &&
          other.sourcePackId == this.sourcePackId &&
          other.packLocalId == this.packLocalId &&
          other.subjectId == this.subjectId &&
          other.examYearEc == this.examYearEc &&
          other.title == this.title &&
          other.durationSeconds == this.durationSeconds);
}

class ExamsCompanion extends UpdateCompanion<Exam> {
  final Value<int> id;
  final Value<String> sourcePackId;
  final Value<String> packLocalId;
  final Value<int> subjectId;
  final Value<int> examYearEc;
  final Value<String?> title;
  final Value<int?> durationSeconds;
  const ExamsCompanion({
    this.id = const Value.absent(),
    this.sourcePackId = const Value.absent(),
    this.packLocalId = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.examYearEc = const Value.absent(),
    this.title = const Value.absent(),
    this.durationSeconds = const Value.absent(),
  });
  ExamsCompanion.insert({
    this.id = const Value.absent(),
    required String sourcePackId,
    required String packLocalId,
    required int subjectId,
    required int examYearEc,
    this.title = const Value.absent(),
    this.durationSeconds = const Value.absent(),
  })  : sourcePackId = Value(sourcePackId),
        packLocalId = Value(packLocalId),
        subjectId = Value(subjectId),
        examYearEc = Value(examYearEc);
  static Insertable<Exam> custom({
    Expression<int>? id,
    Expression<String>? sourcePackId,
    Expression<String>? packLocalId,
    Expression<int>? subjectId,
    Expression<int>? examYearEc,
    Expression<String>? title,
    Expression<int>? durationSeconds,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourcePackId != null) 'source_pack_id': sourcePackId,
      if (packLocalId != null) 'pack_local_id': packLocalId,
      if (subjectId != null) 'subject_id': subjectId,
      if (examYearEc != null) 'exam_year_ec': examYearEc,
      if (title != null) 'title': title,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
    });
  }

  ExamsCompanion copyWith(
      {Value<int>? id,
      Value<String>? sourcePackId,
      Value<String>? packLocalId,
      Value<int>? subjectId,
      Value<int>? examYearEc,
      Value<String?>? title,
      Value<int?>? durationSeconds}) {
    return ExamsCompanion(
      id: id ?? this.id,
      sourcePackId: sourcePackId ?? this.sourcePackId,
      packLocalId: packLocalId ?? this.packLocalId,
      subjectId: subjectId ?? this.subjectId,
      examYearEc: examYearEc ?? this.examYearEc,
      title: title ?? this.title,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourcePackId.present) {
      map['source_pack_id'] = Variable<String>(sourcePackId.value);
    }
    if (packLocalId.present) {
      map['pack_local_id'] = Variable<String>(packLocalId.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (examYearEc.present) {
      map['exam_year_ec'] = Variable<int>(examYearEc.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamsCompanion(')
          ..write('id: $id, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('subjectId: $subjectId, ')
          ..write('examYearEc: $examYearEc, ')
          ..write('title: $title, ')
          ..write('durationSeconds: $durationSeconds')
          ..write(')'))
        .toString();
  }
}

class $ExamQuestionsTable extends ExamQuestions
    with TableInfo<$ExamQuestionsTable, ExamQuestion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamQuestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _examIdMeta = const VerificationMeta('examId');
  @override
  late final GeneratedColumn<int> examId = GeneratedColumn<int>(
      'exam_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES exams (id)'));
  static const VerificationMeta _questionIdMeta =
      const VerificationMeta('questionId');
  @override
  late final GeneratedColumn<int> questionId = GeneratedColumn<int>(
      'question_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES questions (id)'));
  static const VerificationMeta _orderIndexMeta =
      const VerificationMeta('orderIndex');
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
      'order_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [examId, questionId, orderIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exam_questions';
  @override
  VerificationContext validateIntegrity(Insertable<ExamQuestion> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exam_id')) {
      context.handle(_examIdMeta,
          examId.isAcceptableOrUnknown(data['exam_id']!, _examIdMeta));
    } else if (isInserting) {
      context.missing(_examIdMeta);
    }
    if (data.containsKey('question_id')) {
      context.handle(
          _questionIdMeta,
          questionId.isAcceptableOrUnknown(
              data['question_id']!, _questionIdMeta));
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
          _orderIndexMeta,
          orderIndex.isAcceptableOrUnknown(
              data['order_index']!, _orderIndexMeta));
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {examId, questionId};
  @override
  ExamQuestion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamQuestion(
      examId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}exam_id'])!,
      questionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}question_id'])!,
      orderIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_index'])!,
    );
  }

  @override
  $ExamQuestionsTable createAlias(String alias) {
    return $ExamQuestionsTable(attachedDatabase, alias);
  }
}

class ExamQuestion extends DataClass implements Insertable<ExamQuestion> {
  final int examId;
  final int questionId;
  final int orderIndex;
  const ExamQuestion(
      {required this.examId,
      required this.questionId,
      required this.orderIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exam_id'] = Variable<int>(examId);
    map['question_id'] = Variable<int>(questionId);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  ExamQuestionsCompanion toCompanion(bool nullToAbsent) {
    return ExamQuestionsCompanion(
      examId: Value(examId),
      questionId: Value(questionId),
      orderIndex: Value(orderIndex),
    );
  }

  factory ExamQuestion.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamQuestion(
      examId: serializer.fromJson<int>(json['examId']),
      questionId: serializer.fromJson<int>(json['questionId']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'examId': serializer.toJson<int>(examId),
      'questionId': serializer.toJson<int>(questionId),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  ExamQuestion copyWith({int? examId, int? questionId, int? orderIndex}) =>
      ExamQuestion(
        examId: examId ?? this.examId,
        questionId: questionId ?? this.questionId,
        orderIndex: orderIndex ?? this.orderIndex,
      );
  ExamQuestion copyWithCompanion(ExamQuestionsCompanion data) {
    return ExamQuestion(
      examId: data.examId.present ? data.examId.value : this.examId,
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamQuestion(')
          ..write('examId: $examId, ')
          ..write('questionId: $questionId, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(examId, questionId, orderIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamQuestion &&
          other.examId == this.examId &&
          other.questionId == this.questionId &&
          other.orderIndex == this.orderIndex);
}

class ExamQuestionsCompanion extends UpdateCompanion<ExamQuestion> {
  final Value<int> examId;
  final Value<int> questionId;
  final Value<int> orderIndex;
  final Value<int> rowid;
  const ExamQuestionsCompanion({
    this.examId = const Value.absent(),
    this.questionId = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExamQuestionsCompanion.insert({
    required int examId,
    required int questionId,
    required int orderIndex,
    this.rowid = const Value.absent(),
  })  : examId = Value(examId),
        questionId = Value(questionId),
        orderIndex = Value(orderIndex);
  static Insertable<ExamQuestion> custom({
    Expression<int>? examId,
    Expression<int>? questionId,
    Expression<int>? orderIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (examId != null) 'exam_id': examId,
      if (questionId != null) 'question_id': questionId,
      if (orderIndex != null) 'order_index': orderIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExamQuestionsCompanion copyWith(
      {Value<int>? examId,
      Value<int>? questionId,
      Value<int>? orderIndex,
      Value<int>? rowid}) {
    return ExamQuestionsCompanion(
      examId: examId ?? this.examId,
      questionId: questionId ?? this.questionId,
      orderIndex: orderIndex ?? this.orderIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (examId.present) {
      map['exam_id'] = Variable<int>(examId.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<int>(questionId.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamQuestionsCompanion(')
          ..write('examId: $examId, ')
          ..write('questionId: $questionId, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ResourcesTable extends Resources
    with TableInfo<$ResourcesTable, Resource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ResourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _topicIdMeta =
      const VerificationMeta('topicId');
  @override
  late final GeneratedColumn<int> topicId = GeneratedColumn<int>(
      'topic_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES topics (id)'));
  static const VerificationMeta _sourcePackIdMeta =
      const VerificationMeta('sourcePackId');
  @override
  late final GeneratedColumn<String> sourcePackId = GeneratedColumn<String>(
      'source_pack_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES content_packs (id)'));
  static const VerificationMeta _packLocalIdMeta =
      const VerificationMeta('packLocalId');
  @override
  late final GeneratedColumn<String> packLocalId = GeneratedColumn<String>(
      'pack_local_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _contentMeta =
      const VerificationMeta('content');
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
      'content', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _orderIndexMeta =
      const VerificationMeta('orderIndex');
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
      'order_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        topicId,
        sourcePackId,
        packLocalId,
        type,
        title,
        content,
        orderIndex
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'resources';
  @override
  VerificationContext validateIntegrity(Insertable<Resource> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('topic_id')) {
      context.handle(_topicIdMeta,
          topicId.isAcceptableOrUnknown(data['topic_id']!, _topicIdMeta));
    } else if (isInserting) {
      context.missing(_topicIdMeta);
    }
    if (data.containsKey('source_pack_id')) {
      context.handle(
          _sourcePackIdMeta,
          sourcePackId.isAcceptableOrUnknown(
              data['source_pack_id']!, _sourcePackIdMeta));
    } else if (isInserting) {
      context.missing(_sourcePackIdMeta);
    }
    if (data.containsKey('pack_local_id')) {
      context.handle(
          _packLocalIdMeta,
          packLocalId.isAcceptableOrUnknown(
              data['pack_local_id']!, _packLocalIdMeta));
    } else if (isInserting) {
      context.missing(_packLocalIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('content')) {
      context.handle(_contentMeta,
          content.isAcceptableOrUnknown(data['content']!, _contentMeta));
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
          _orderIndexMeta,
          orderIndex.isAcceptableOrUnknown(
              data['order_index']!, _orderIndexMeta));
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourcePackId, packLocalId},
      ];
  @override
  Resource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Resource(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      topicId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}topic_id'])!,
      sourcePackId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_pack_id'])!,
      packLocalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_local_id'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title']),
      content: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}content'])!,
      orderIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_index'])!,
    );
  }

  @override
  $ResourcesTable createAlias(String alias) {
    return $ResourcesTable(attachedDatabase, alias);
  }
}

class Resource extends DataClass implements Insertable<Resource> {
  final int id;
  final int topicId;
  final String sourcePackId;
  final String packLocalId;
  final String type;
  final String? title;
  final String content;
  final int orderIndex;
  const Resource(
      {required this.id,
      required this.topicId,
      required this.sourcePackId,
      required this.packLocalId,
      required this.type,
      this.title,
      required this.content,
      required this.orderIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['topic_id'] = Variable<int>(topicId);
    map['source_pack_id'] = Variable<String>(sourcePackId);
    map['pack_local_id'] = Variable<String>(packLocalId);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['content'] = Variable<String>(content);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  ResourcesCompanion toCompanion(bool nullToAbsent) {
    return ResourcesCompanion(
      id: Value(id),
      topicId: Value(topicId),
      sourcePackId: Value(sourcePackId),
      packLocalId: Value(packLocalId),
      type: Value(type),
      title:
          title == null && nullToAbsent ? const Value.absent() : Value(title),
      content: Value(content),
      orderIndex: Value(orderIndex),
    );
  }

  factory Resource.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Resource(
      id: serializer.fromJson<int>(json['id']),
      topicId: serializer.fromJson<int>(json['topicId']),
      sourcePackId: serializer.fromJson<String>(json['sourcePackId']),
      packLocalId: serializer.fromJson<String>(json['packLocalId']),
      type: serializer.fromJson<String>(json['type']),
      title: serializer.fromJson<String?>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'topicId': serializer.toJson<int>(topicId),
      'sourcePackId': serializer.toJson<String>(sourcePackId),
      'packLocalId': serializer.toJson<String>(packLocalId),
      'type': serializer.toJson<String>(type),
      'title': serializer.toJson<String?>(title),
      'content': serializer.toJson<String>(content),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  Resource copyWith(
          {int? id,
          int? topicId,
          String? sourcePackId,
          String? packLocalId,
          String? type,
          Value<String?> title = const Value.absent(),
          String? content,
          int? orderIndex}) =>
      Resource(
        id: id ?? this.id,
        topicId: topicId ?? this.topicId,
        sourcePackId: sourcePackId ?? this.sourcePackId,
        packLocalId: packLocalId ?? this.packLocalId,
        type: type ?? this.type,
        title: title.present ? title.value : this.title,
        content: content ?? this.content,
        orderIndex: orderIndex ?? this.orderIndex,
      );
  Resource copyWithCompanion(ResourcesCompanion data) {
    return Resource(
      id: data.id.present ? data.id.value : this.id,
      topicId: data.topicId.present ? data.topicId.value : this.topicId,
      sourcePackId: data.sourcePackId.present
          ? data.sourcePackId.value
          : this.sourcePackId,
      packLocalId:
          data.packLocalId.present ? data.packLocalId.value : this.packLocalId,
      type: data.type.present ? data.type.value : this.type,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Resource(')
          ..write('id: $id, ')
          ..write('topicId: $topicId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, topicId, sourcePackId, packLocalId, type, title, content, orderIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Resource &&
          other.id == this.id &&
          other.topicId == this.topicId &&
          other.sourcePackId == this.sourcePackId &&
          other.packLocalId == this.packLocalId &&
          other.type == this.type &&
          other.title == this.title &&
          other.content == this.content &&
          other.orderIndex == this.orderIndex);
}

class ResourcesCompanion extends UpdateCompanion<Resource> {
  final Value<int> id;
  final Value<int> topicId;
  final Value<String> sourcePackId;
  final Value<String> packLocalId;
  final Value<String> type;
  final Value<String?> title;
  final Value<String> content;
  final Value<int> orderIndex;
  const ResourcesCompanion({
    this.id = const Value.absent(),
    this.topicId = const Value.absent(),
    this.sourcePackId = const Value.absent(),
    this.packLocalId = const Value.absent(),
    this.type = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.orderIndex = const Value.absent(),
  });
  ResourcesCompanion.insert({
    this.id = const Value.absent(),
    required int topicId,
    required String sourcePackId,
    required String packLocalId,
    required String type,
    this.title = const Value.absent(),
    required String content,
    required int orderIndex,
  })  : topicId = Value(topicId),
        sourcePackId = Value(sourcePackId),
        packLocalId = Value(packLocalId),
        type = Value(type),
        content = Value(content),
        orderIndex = Value(orderIndex);
  static Insertable<Resource> custom({
    Expression<int>? id,
    Expression<int>? topicId,
    Expression<String>? sourcePackId,
    Expression<String>? packLocalId,
    Expression<String>? type,
    Expression<String>? title,
    Expression<String>? content,
    Expression<int>? orderIndex,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (topicId != null) 'topic_id': topicId,
      if (sourcePackId != null) 'source_pack_id': sourcePackId,
      if (packLocalId != null) 'pack_local_id': packLocalId,
      if (type != null) 'type': type,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (orderIndex != null) 'order_index': orderIndex,
    });
  }

  ResourcesCompanion copyWith(
      {Value<int>? id,
      Value<int>? topicId,
      Value<String>? sourcePackId,
      Value<String>? packLocalId,
      Value<String>? type,
      Value<String?>? title,
      Value<String>? content,
      Value<int>? orderIndex}) {
    return ResourcesCompanion(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      sourcePackId: sourcePackId ?? this.sourcePackId,
      packLocalId: packLocalId ?? this.packLocalId,
      type: type ?? this.type,
      title: title ?? this.title,
      content: content ?? this.content,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (topicId.present) {
      map['topic_id'] = Variable<int>(topicId.value);
    }
    if (sourcePackId.present) {
      map['source_pack_id'] = Variable<String>(sourcePackId.value);
    }
    if (packLocalId.present) {
      map['pack_local_id'] = Variable<String>(packLocalId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ResourcesCompanion(')
          ..write('id: $id, ')
          ..write('topicId: $topicId, ')
          ..write('sourcePackId: $sourcePackId, ')
          ..write('packLocalId: $packLocalId, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }
}

class $AttemptsTable extends Attempts with TableInfo<$AttemptsTable, Attempt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttemptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _questionIdMeta =
      const VerificationMeta('questionId');
  @override
  late final GeneratedColumn<int> questionId = GeneratedColumn<int>(
      'question_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES questions (id)'));
  static const VerificationMeta _selectedChoiceIndexMeta =
      const VerificationMeta('selectedChoiceIndex');
  @override
  late final GeneratedColumn<int> selectedChoiceIndex = GeneratedColumn<int>(
      'selected_choice_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _isCorrectMeta =
      const VerificationMeta('isCorrect');
  @override
  late final GeneratedColumn<int> isCorrect = GeneratedColumn<int>(
      'is_correct', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _attemptedAtMeta =
      const VerificationMeta('attemptedAt');
  @override
  late final GeneratedColumn<String> attemptedAt = GeneratedColumn<String>(
      'attempted_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
      'mode', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _durationSecondsMeta =
      const VerificationMeta('durationSeconds');
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
      'duration_seconds', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _subjectIdMeta =
      const VerificationMeta('subjectId');
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
      'subject_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES subjects (id)'));
  static const VerificationMeta _chapterIdMeta =
      const VerificationMeta('chapterId');
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
      'chapter_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES chapters (id)'));
  static const VerificationMeta _examIdMeta = const VerificationMeta('examId');
  @override
  late final GeneratedColumn<int> examId = GeneratedColumn<int>(
      'exam_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES exams (id)'));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        questionId,
        selectedChoiceIndex,
        isCorrect,
        attemptedAt,
        mode,
        durationSeconds,
        subjectId,
        chapterId,
        examId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attempts';
  @override
  VerificationContext validateIntegrity(Insertable<Attempt> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('question_id')) {
      context.handle(
          _questionIdMeta,
          questionId.isAcceptableOrUnknown(
              data['question_id']!, _questionIdMeta));
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('selected_choice_index')) {
      context.handle(
          _selectedChoiceIndexMeta,
          selectedChoiceIndex.isAcceptableOrUnknown(
              data['selected_choice_index']!, _selectedChoiceIndexMeta));
    } else if (isInserting) {
      context.missing(_selectedChoiceIndexMeta);
    }
    if (data.containsKey('is_correct')) {
      context.handle(_isCorrectMeta,
          isCorrect.isAcceptableOrUnknown(data['is_correct']!, _isCorrectMeta));
    } else if (isInserting) {
      context.missing(_isCorrectMeta);
    }
    if (data.containsKey('attempted_at')) {
      context.handle(
          _attemptedAtMeta,
          attemptedAt.isAcceptableOrUnknown(
              data['attempted_at']!, _attemptedAtMeta));
    } else if (isInserting) {
      context.missing(_attemptedAtMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
          _modeMeta, mode.isAcceptableOrUnknown(data['mode']!, _modeMeta));
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
          _durationSecondsMeta,
          durationSeconds.isAcceptableOrUnknown(
              data['duration_seconds']!, _durationSecondsMeta));
    }
    if (data.containsKey('subject_id')) {
      context.handle(_subjectIdMeta,
          subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta));
    }
    if (data.containsKey('chapter_id')) {
      context.handle(_chapterIdMeta,
          chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta));
    }
    if (data.containsKey('exam_id')) {
      context.handle(_examIdMeta,
          examId.isAcceptableOrUnknown(data['exam_id']!, _examIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Attempt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Attempt(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      questionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}question_id'])!,
      selectedChoiceIndex: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}selected_choice_index'])!,
      isCorrect: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}is_correct'])!,
      attemptedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}attempted_at'])!,
      mode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mode']),
      durationSeconds: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_seconds']),
      subjectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}subject_id']),
      chapterId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}chapter_id']),
      examId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}exam_id']),
    );
  }

  @override
  $AttemptsTable createAlias(String alias) {
    return $AttemptsTable(attachedDatabase, alias);
  }
}

class Attempt extends DataClass implements Insertable<Attempt> {
  final int id;
  final int questionId;
  final int selectedChoiceIndex;
  final int isCorrect;
  final String attemptedAt;
  final String? mode;
  final int? durationSeconds;
  final int? subjectId;
  final int? chapterId;
  final int? examId;
  const Attempt(
      {required this.id,
      required this.questionId,
      required this.selectedChoiceIndex,
      required this.isCorrect,
      required this.attemptedAt,
      this.mode,
      this.durationSeconds,
      this.subjectId,
      this.chapterId,
      this.examId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['question_id'] = Variable<int>(questionId);
    map['selected_choice_index'] = Variable<int>(selectedChoiceIndex);
    map['is_correct'] = Variable<int>(isCorrect);
    map['attempted_at'] = Variable<String>(attemptedAt);
    if (!nullToAbsent || mode != null) {
      map['mode'] = Variable<String>(mode);
    }
    if (!nullToAbsent || durationSeconds != null) {
      map['duration_seconds'] = Variable<int>(durationSeconds);
    }
    if (!nullToAbsent || subjectId != null) {
      map['subject_id'] = Variable<int>(subjectId);
    }
    if (!nullToAbsent || chapterId != null) {
      map['chapter_id'] = Variable<int>(chapterId);
    }
    if (!nullToAbsent || examId != null) {
      map['exam_id'] = Variable<int>(examId);
    }
    return map;
  }

  AttemptsCompanion toCompanion(bool nullToAbsent) {
    return AttemptsCompanion(
      id: Value(id),
      questionId: Value(questionId),
      selectedChoiceIndex: Value(selectedChoiceIndex),
      isCorrect: Value(isCorrect),
      attemptedAt: Value(attemptedAt),
      mode: mode == null && nullToAbsent ? const Value.absent() : Value(mode),
      durationSeconds: durationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(durationSeconds),
      subjectId: subjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(subjectId),
      chapterId: chapterId == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterId),
      examId:
          examId == null && nullToAbsent ? const Value.absent() : Value(examId),
    );
  }

  factory Attempt.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Attempt(
      id: serializer.fromJson<int>(json['id']),
      questionId: serializer.fromJson<int>(json['questionId']),
      selectedChoiceIndex:
          serializer.fromJson<int>(json['selectedChoiceIndex']),
      isCorrect: serializer.fromJson<int>(json['isCorrect']),
      attemptedAt: serializer.fromJson<String>(json['attemptedAt']),
      mode: serializer.fromJson<String?>(json['mode']),
      durationSeconds: serializer.fromJson<int?>(json['durationSeconds']),
      subjectId: serializer.fromJson<int?>(json['subjectId']),
      chapterId: serializer.fromJson<int?>(json['chapterId']),
      examId: serializer.fromJson<int?>(json['examId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'questionId': serializer.toJson<int>(questionId),
      'selectedChoiceIndex': serializer.toJson<int>(selectedChoiceIndex),
      'isCorrect': serializer.toJson<int>(isCorrect),
      'attemptedAt': serializer.toJson<String>(attemptedAt),
      'mode': serializer.toJson<String?>(mode),
      'durationSeconds': serializer.toJson<int?>(durationSeconds),
      'subjectId': serializer.toJson<int?>(subjectId),
      'chapterId': serializer.toJson<int?>(chapterId),
      'examId': serializer.toJson<int?>(examId),
    };
  }

  Attempt copyWith(
          {int? id,
          int? questionId,
          int? selectedChoiceIndex,
          int? isCorrect,
          String? attemptedAt,
          Value<String?> mode = const Value.absent(),
          Value<int?> durationSeconds = const Value.absent(),
          Value<int?> subjectId = const Value.absent(),
          Value<int?> chapterId = const Value.absent(),
          Value<int?> examId = const Value.absent()}) =>
      Attempt(
        id: id ?? this.id,
        questionId: questionId ?? this.questionId,
        selectedChoiceIndex: selectedChoiceIndex ?? this.selectedChoiceIndex,
        isCorrect: isCorrect ?? this.isCorrect,
        attemptedAt: attemptedAt ?? this.attemptedAt,
        mode: mode.present ? mode.value : this.mode,
        durationSeconds: durationSeconds.present
            ? durationSeconds.value
            : this.durationSeconds,
        subjectId: subjectId.present ? subjectId.value : this.subjectId,
        chapterId: chapterId.present ? chapterId.value : this.chapterId,
        examId: examId.present ? examId.value : this.examId,
      );
  Attempt copyWithCompanion(AttemptsCompanion data) {
    return Attempt(
      id: data.id.present ? data.id.value : this.id,
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      selectedChoiceIndex: data.selectedChoiceIndex.present
          ? data.selectedChoiceIndex.value
          : this.selectedChoiceIndex,
      isCorrect: data.isCorrect.present ? data.isCorrect.value : this.isCorrect,
      attemptedAt:
          data.attemptedAt.present ? data.attemptedAt.value : this.attemptedAt,
      mode: data.mode.present ? data.mode.value : this.mode,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      examId: data.examId.present ? data.examId.value : this.examId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Attempt(')
          ..write('id: $id, ')
          ..write('questionId: $questionId, ')
          ..write('selectedChoiceIndex: $selectedChoiceIndex, ')
          ..write('isCorrect: $isCorrect, ')
          ..write('attemptedAt: $attemptedAt, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('subjectId: $subjectId, ')
          ..write('chapterId: $chapterId, ')
          ..write('examId: $examId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      questionId,
      selectedChoiceIndex,
      isCorrect,
      attemptedAt,
      mode,
      durationSeconds,
      subjectId,
      chapterId,
      examId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Attempt &&
          other.id == this.id &&
          other.questionId == this.questionId &&
          other.selectedChoiceIndex == this.selectedChoiceIndex &&
          other.isCorrect == this.isCorrect &&
          other.attemptedAt == this.attemptedAt &&
          other.mode == this.mode &&
          other.durationSeconds == this.durationSeconds &&
          other.subjectId == this.subjectId &&
          other.chapterId == this.chapterId &&
          other.examId == this.examId);
}

class AttemptsCompanion extends UpdateCompanion<Attempt> {
  final Value<int> id;
  final Value<int> questionId;
  final Value<int> selectedChoiceIndex;
  final Value<int> isCorrect;
  final Value<String> attemptedAt;
  final Value<String?> mode;
  final Value<int?> durationSeconds;
  final Value<int?> subjectId;
  final Value<int?> chapterId;
  final Value<int?> examId;
  const AttemptsCompanion({
    this.id = const Value.absent(),
    this.questionId = const Value.absent(),
    this.selectedChoiceIndex = const Value.absent(),
    this.isCorrect = const Value.absent(),
    this.attemptedAt = const Value.absent(),
    this.mode = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.examId = const Value.absent(),
  });
  AttemptsCompanion.insert({
    this.id = const Value.absent(),
    required int questionId,
    required int selectedChoiceIndex,
    required int isCorrect,
    required String attemptedAt,
    this.mode = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.examId = const Value.absent(),
  })  : questionId = Value(questionId),
        selectedChoiceIndex = Value(selectedChoiceIndex),
        isCorrect = Value(isCorrect),
        attemptedAt = Value(attemptedAt);
  static Insertable<Attempt> custom({
    Expression<int>? id,
    Expression<int>? questionId,
    Expression<int>? selectedChoiceIndex,
    Expression<int>? isCorrect,
    Expression<String>? attemptedAt,
    Expression<String>? mode,
    Expression<int>? durationSeconds,
    Expression<int>? subjectId,
    Expression<int>? chapterId,
    Expression<int>? examId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (questionId != null) 'question_id': questionId,
      if (selectedChoiceIndex != null)
        'selected_choice_index': selectedChoiceIndex,
      if (isCorrect != null) 'is_correct': isCorrect,
      if (attemptedAt != null) 'attempted_at': attemptedAt,
      if (mode != null) 'mode': mode,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (subjectId != null) 'subject_id': subjectId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (examId != null) 'exam_id': examId,
    });
  }

  AttemptsCompanion copyWith(
      {Value<int>? id,
      Value<int>? questionId,
      Value<int>? selectedChoiceIndex,
      Value<int>? isCorrect,
      Value<String>? attemptedAt,
      Value<String?>? mode,
      Value<int?>? durationSeconds,
      Value<int?>? subjectId,
      Value<int?>? chapterId,
      Value<int?>? examId}) {
    return AttemptsCompanion(
      id: id ?? this.id,
      questionId: questionId ?? this.questionId,
      selectedChoiceIndex: selectedChoiceIndex ?? this.selectedChoiceIndex,
      isCorrect: isCorrect ?? this.isCorrect,
      attemptedAt: attemptedAt ?? this.attemptedAt,
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      subjectId: subjectId ?? this.subjectId,
      chapterId: chapterId ?? this.chapterId,
      examId: examId ?? this.examId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<int>(questionId.value);
    }
    if (selectedChoiceIndex.present) {
      map['selected_choice_index'] = Variable<int>(selectedChoiceIndex.value);
    }
    if (isCorrect.present) {
      map['is_correct'] = Variable<int>(isCorrect.value);
    }
    if (attemptedAt.present) {
      map['attempted_at'] = Variable<String>(attemptedAt.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (examId.present) {
      map['exam_id'] = Variable<int>(examId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttemptsCompanion(')
          ..write('id: $id, ')
          ..write('questionId: $questionId, ')
          ..write('selectedChoiceIndex: $selectedChoiceIndex, ')
          ..write('isCorrect: $isCorrect, ')
          ..write('attemptedAt: $attemptedAt, ')
          ..write('mode: $mode, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('subjectId: $subjectId, ')
          ..write('chapterId: $chapterId, ')
          ..write('examId: $examId')
          ..write(')'))
        .toString();
  }
}

class $InstallIdentitiesTable extends InstallIdentities
    with TableInfo<$InstallIdentitiesTable, InstallIdentity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstallIdentitiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _installIdMeta =
      const VerificationMeta('installId');
  @override
  late final GeneratedColumn<String> installId = GeneratedColumn<String>(
      'install_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
      'created_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, installId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'install_identities';
  @override
  VerificationContext validateIntegrity(Insertable<InstallIdentity> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('install_id')) {
      context.handle(_installIdMeta,
          installId.isAcceptableOrUnknown(data['install_id']!, _installIdMeta));
    } else if (isInserting) {
      context.missing(_installIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  InstallIdentity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstallIdentity(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      installId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_id'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $InstallIdentitiesTable createAlias(String alias) {
    return $InstallIdentitiesTable(attachedDatabase, alias);
  }
}

class InstallIdentity extends DataClass implements Insertable<InstallIdentity> {
  final int id;
  final String installId;
  final String createdAt;
  const InstallIdentity(
      {required this.id, required this.installId, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['install_id'] = Variable<String>(installId);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  InstallIdentitiesCompanion toCompanion(bool nullToAbsent) {
    return InstallIdentitiesCompanion(
      id: Value(id),
      installId: Value(installId),
      createdAt: Value(createdAt),
    );
  }

  factory InstallIdentity.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstallIdentity(
      id: serializer.fromJson<int>(json['id']),
      installId: serializer.fromJson<String>(json['installId']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'installId': serializer.toJson<String>(installId),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  InstallIdentity copyWith({int? id, String? installId, String? createdAt}) =>
      InstallIdentity(
        id: id ?? this.id,
        installId: installId ?? this.installId,
        createdAt: createdAt ?? this.createdAt,
      );
  InstallIdentity copyWithCompanion(InstallIdentitiesCompanion data) {
    return InstallIdentity(
      id: data.id.present ? data.id.value : this.id,
      installId: data.installId.present ? data.installId.value : this.installId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InstallIdentity(')
          ..write('id: $id, ')
          ..write('installId: $installId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, installId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstallIdentity &&
          other.id == this.id &&
          other.installId == this.installId &&
          other.createdAt == this.createdAt);
}

class InstallIdentitiesCompanion extends UpdateCompanion<InstallIdentity> {
  final Value<int> id;
  final Value<String> installId;
  final Value<String> createdAt;
  const InstallIdentitiesCompanion({
    this.id = const Value.absent(),
    this.installId = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  InstallIdentitiesCompanion.insert({
    this.id = const Value.absent(),
    required String installId,
    required String createdAt,
  })  : installId = Value(installId),
        createdAt = Value(createdAt);
  static Insertable<InstallIdentity> custom({
    Expression<int>? id,
    Expression<String>? installId,
    Expression<String>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (installId != null) 'install_id': installId,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  InstallIdentitiesCompanion copyWith(
      {Value<int>? id, Value<String>? installId, Value<String>? createdAt}) {
    return InstallIdentitiesCompanion(
      id: id ?? this.id,
      installId: installId ?? this.installId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (installId.present) {
      map['install_id'] = Variable<String>(installId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstallIdentitiesCompanion(')
          ..write('id: $id, ')
          ..write('installId: $installId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $PaymentRequestsTable extends PaymentRequests
    with TableInfo<$PaymentRequestsTable, PaymentRequest> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PaymentRequestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _requestIdMeta =
      const VerificationMeta('requestId');
  @override
  late final GeneratedColumn<String> requestId = GeneratedColumn<String>(
      'request_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _installIdMeta =
      const VerificationMeta('installId');
  @override
  late final GeneratedColumn<String> installId = GeneratedColumn<String>(
      'install_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES install_identities (install_id)'));
  static const VerificationMeta _streamIdMeta =
      const VerificationMeta('streamId');
  @override
  late final GeneratedColumn<int> streamId = GeneratedColumn<int>(
      'stream_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES streams (id)'));
  static const VerificationMeta _proofTypeMeta =
      const VerificationMeta('proofType');
  @override
  late final GeneratedColumn<String> proofType = GeneratedColumn<String>(
      'proof_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _proofValueMeta =
      const VerificationMeta('proofValue');
  @override
  late final GeneratedColumn<String> proofValue = GeneratedColumn<String>(
      'proof_value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _rejectionReasonMeta =
      const VerificationMeta('rejectionReason');
  @override
  late final GeneratedColumn<String> rejectionReason = GeneratedColumn<String>(
      'rejection_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _submittedAtMeta =
      const VerificationMeta('submittedAt');
  @override
  late final GeneratedColumn<String> submittedAt = GeneratedColumn<String>(
      'submitted_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _verifiedAtMeta =
      const VerificationMeta('verifiedAt');
  @override
  late final GeneratedColumn<String> verifiedAt = GeneratedColumn<String>(
      'verified_at', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        requestId,
        installId,
        streamId,
        proofType,
        proofValue,
        status,
        rejectionReason,
        submittedAt,
        verifiedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'payment_requests';
  @override
  VerificationContext validateIntegrity(Insertable<PaymentRequest> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('request_id')) {
      context.handle(_requestIdMeta,
          requestId.isAcceptableOrUnknown(data['request_id']!, _requestIdMeta));
    } else if (isInserting) {
      context.missing(_requestIdMeta);
    }
    if (data.containsKey('install_id')) {
      context.handle(_installIdMeta,
          installId.isAcceptableOrUnknown(data['install_id']!, _installIdMeta));
    } else if (isInserting) {
      context.missing(_installIdMeta);
    }
    if (data.containsKey('stream_id')) {
      context.handle(_streamIdMeta,
          streamId.isAcceptableOrUnknown(data['stream_id']!, _streamIdMeta));
    } else if (isInserting) {
      context.missing(_streamIdMeta);
    }
    if (data.containsKey('proof_type')) {
      context.handle(_proofTypeMeta,
          proofType.isAcceptableOrUnknown(data['proof_type']!, _proofTypeMeta));
    } else if (isInserting) {
      context.missing(_proofTypeMeta);
    }
    if (data.containsKey('proof_value')) {
      context.handle(
          _proofValueMeta,
          proofValue.isAcceptableOrUnknown(
              data['proof_value']!, _proofValueMeta));
    } else if (isInserting) {
      context.missing(_proofValueMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('rejection_reason')) {
      context.handle(
          _rejectionReasonMeta,
          rejectionReason.isAcceptableOrUnknown(
              data['rejection_reason']!, _rejectionReasonMeta));
    }
    if (data.containsKey('submitted_at')) {
      context.handle(
          _submittedAtMeta,
          submittedAt.isAcceptableOrUnknown(
              data['submitted_at']!, _submittedAtMeta));
    } else if (isInserting) {
      context.missing(_submittedAtMeta);
    }
    if (data.containsKey('verified_at')) {
      context.handle(
          _verifiedAtMeta,
          verifiedAt.isAcceptableOrUnknown(
              data['verified_at']!, _verifiedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {requestId};
  @override
  PaymentRequest map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PaymentRequest(
      requestId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}request_id'])!,
      installId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_id'])!,
      streamId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}stream_id'])!,
      proofType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}proof_type'])!,
      proofValue: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}proof_value'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      rejectionReason: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}rejection_reason']),
      submittedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}submitted_at'])!,
      verifiedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}verified_at']),
    );
  }

  @override
  $PaymentRequestsTable createAlias(String alias) {
    return $PaymentRequestsTable(attachedDatabase, alias);
  }
}

class PaymentRequest extends DataClass implements Insertable<PaymentRequest> {
  final String requestId;
  final String installId;
  final int streamId;
  final String proofType;
  final String proofValue;
  final String status;
  final String? rejectionReason;
  final String submittedAt;
  final String? verifiedAt;
  const PaymentRequest(
      {required this.requestId,
      required this.installId,
      required this.streamId,
      required this.proofType,
      required this.proofValue,
      required this.status,
      this.rejectionReason,
      required this.submittedAt,
      this.verifiedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['request_id'] = Variable<String>(requestId);
    map['install_id'] = Variable<String>(installId);
    map['stream_id'] = Variable<int>(streamId);
    map['proof_type'] = Variable<String>(proofType);
    map['proof_value'] = Variable<String>(proofValue);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || rejectionReason != null) {
      map['rejection_reason'] = Variable<String>(rejectionReason);
    }
    map['submitted_at'] = Variable<String>(submittedAt);
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<String>(verifiedAt);
    }
    return map;
  }

  PaymentRequestsCompanion toCompanion(bool nullToAbsent) {
    return PaymentRequestsCompanion(
      requestId: Value(requestId),
      installId: Value(installId),
      streamId: Value(streamId),
      proofType: Value(proofType),
      proofValue: Value(proofValue),
      status: Value(status),
      rejectionReason: rejectionReason == null && nullToAbsent
          ? const Value.absent()
          : Value(rejectionReason),
      submittedAt: Value(submittedAt),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
    );
  }

  factory PaymentRequest.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PaymentRequest(
      requestId: serializer.fromJson<String>(json['requestId']),
      installId: serializer.fromJson<String>(json['installId']),
      streamId: serializer.fromJson<int>(json['streamId']),
      proofType: serializer.fromJson<String>(json['proofType']),
      proofValue: serializer.fromJson<String>(json['proofValue']),
      status: serializer.fromJson<String>(json['status']),
      rejectionReason: serializer.fromJson<String?>(json['rejectionReason']),
      submittedAt: serializer.fromJson<String>(json['submittedAt']),
      verifiedAt: serializer.fromJson<String?>(json['verifiedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'requestId': serializer.toJson<String>(requestId),
      'installId': serializer.toJson<String>(installId),
      'streamId': serializer.toJson<int>(streamId),
      'proofType': serializer.toJson<String>(proofType),
      'proofValue': serializer.toJson<String>(proofValue),
      'status': serializer.toJson<String>(status),
      'rejectionReason': serializer.toJson<String?>(rejectionReason),
      'submittedAt': serializer.toJson<String>(submittedAt),
      'verifiedAt': serializer.toJson<String?>(verifiedAt),
    };
  }

  PaymentRequest copyWith(
          {String? requestId,
          String? installId,
          int? streamId,
          String? proofType,
          String? proofValue,
          String? status,
          Value<String?> rejectionReason = const Value.absent(),
          String? submittedAt,
          Value<String?> verifiedAt = const Value.absent()}) =>
      PaymentRequest(
        requestId: requestId ?? this.requestId,
        installId: installId ?? this.installId,
        streamId: streamId ?? this.streamId,
        proofType: proofType ?? this.proofType,
        proofValue: proofValue ?? this.proofValue,
        status: status ?? this.status,
        rejectionReason: rejectionReason.present
            ? rejectionReason.value
            : this.rejectionReason,
        submittedAt: submittedAt ?? this.submittedAt,
        verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
      );
  PaymentRequest copyWithCompanion(PaymentRequestsCompanion data) {
    return PaymentRequest(
      requestId: data.requestId.present ? data.requestId.value : this.requestId,
      installId: data.installId.present ? data.installId.value : this.installId,
      streamId: data.streamId.present ? data.streamId.value : this.streamId,
      proofType: data.proofType.present ? data.proofType.value : this.proofType,
      proofValue:
          data.proofValue.present ? data.proofValue.value : this.proofValue,
      status: data.status.present ? data.status.value : this.status,
      rejectionReason: data.rejectionReason.present
          ? data.rejectionReason.value
          : this.rejectionReason,
      submittedAt:
          data.submittedAt.present ? data.submittedAt.value : this.submittedAt,
      verifiedAt:
          data.verifiedAt.present ? data.verifiedAt.value : this.verifiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PaymentRequest(')
          ..write('requestId: $requestId, ')
          ..write('installId: $installId, ')
          ..write('streamId: $streamId, ')
          ..write('proofType: $proofType, ')
          ..write('proofValue: $proofValue, ')
          ..write('status: $status, ')
          ..write('rejectionReason: $rejectionReason, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('verifiedAt: $verifiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(requestId, installId, streamId, proofType,
      proofValue, status, rejectionReason, submittedAt, verifiedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PaymentRequest &&
          other.requestId == this.requestId &&
          other.installId == this.installId &&
          other.streamId == this.streamId &&
          other.proofType == this.proofType &&
          other.proofValue == this.proofValue &&
          other.status == this.status &&
          other.rejectionReason == this.rejectionReason &&
          other.submittedAt == this.submittedAt &&
          other.verifiedAt == this.verifiedAt);
}

class PaymentRequestsCompanion extends UpdateCompanion<PaymentRequest> {
  final Value<String> requestId;
  final Value<String> installId;
  final Value<int> streamId;
  final Value<String> proofType;
  final Value<String> proofValue;
  final Value<String> status;
  final Value<String?> rejectionReason;
  final Value<String> submittedAt;
  final Value<String?> verifiedAt;
  final Value<int> rowid;
  const PaymentRequestsCompanion({
    this.requestId = const Value.absent(),
    this.installId = const Value.absent(),
    this.streamId = const Value.absent(),
    this.proofType = const Value.absent(),
    this.proofValue = const Value.absent(),
    this.status = const Value.absent(),
    this.rejectionReason = const Value.absent(),
    this.submittedAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PaymentRequestsCompanion.insert({
    required String requestId,
    required String installId,
    required int streamId,
    required String proofType,
    required String proofValue,
    required String status,
    this.rejectionReason = const Value.absent(),
    required String submittedAt,
    this.verifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : requestId = Value(requestId),
        installId = Value(installId),
        streamId = Value(streamId),
        proofType = Value(proofType),
        proofValue = Value(proofValue),
        status = Value(status),
        submittedAt = Value(submittedAt);
  static Insertable<PaymentRequest> custom({
    Expression<String>? requestId,
    Expression<String>? installId,
    Expression<int>? streamId,
    Expression<String>? proofType,
    Expression<String>? proofValue,
    Expression<String>? status,
    Expression<String>? rejectionReason,
    Expression<String>? submittedAt,
    Expression<String>? verifiedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (requestId != null) 'request_id': requestId,
      if (installId != null) 'install_id': installId,
      if (streamId != null) 'stream_id': streamId,
      if (proofType != null) 'proof_type': proofType,
      if (proofValue != null) 'proof_value': proofValue,
      if (status != null) 'status': status,
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
      if (submittedAt != null) 'submitted_at': submittedAt,
      if (verifiedAt != null) 'verified_at': verifiedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PaymentRequestsCompanion copyWith(
      {Value<String>? requestId,
      Value<String>? installId,
      Value<int>? streamId,
      Value<String>? proofType,
      Value<String>? proofValue,
      Value<String>? status,
      Value<String?>? rejectionReason,
      Value<String>? submittedAt,
      Value<String?>? verifiedAt,
      Value<int>? rowid}) {
    return PaymentRequestsCompanion(
      requestId: requestId ?? this.requestId,
      installId: installId ?? this.installId,
      streamId: streamId ?? this.streamId,
      proofType: proofType ?? this.proofType,
      proofValue: proofValue ?? this.proofValue,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (requestId.present) {
      map['request_id'] = Variable<String>(requestId.value);
    }
    if (installId.present) {
      map['install_id'] = Variable<String>(installId.value);
    }
    if (streamId.present) {
      map['stream_id'] = Variable<int>(streamId.value);
    }
    if (proofType.present) {
      map['proof_type'] = Variable<String>(proofType.value);
    }
    if (proofValue.present) {
      map['proof_value'] = Variable<String>(proofValue.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rejectionReason.present) {
      map['rejection_reason'] = Variable<String>(rejectionReason.value);
    }
    if (submittedAt.present) {
      map['submitted_at'] = Variable<String>(submittedAt.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<String>(verifiedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PaymentRequestsCompanion(')
          ..write('requestId: $requestId, ')
          ..write('installId: $installId, ')
          ..write('streamId: $streamId, ')
          ..write('proofType: $proofType, ')
          ..write('proofValue: $proofValue, ')
          ..write('status: $status, ')
          ..write('rejectionReason: $rejectionReason, ')
          ..write('submittedAt: $submittedAt, ')
          ..write('verifiedAt: $verifiedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EntitlementsTable extends Entitlements
    with TableInfo<$EntitlementsTable, Entitlement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntitlementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _installIdMeta =
      const VerificationMeta('installId');
  @override
  late final GeneratedColumn<String> installId = GeneratedColumn<String>(
      'install_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES install_identities (install_id)'));
  static const VerificationMeta _streamIdMeta =
      const VerificationMeta('streamId');
  @override
  late final GeneratedColumn<int> streamId = GeneratedColumn<int>(
      'stream_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES streams (id)'));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _grantedAtMeta =
      const VerificationMeta('grantedAt');
  @override
  late final GeneratedColumn<String> grantedAt = GeneratedColumn<String>(
      'granted_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _revokedAtMeta =
      const VerificationMeta('revokedAt');
  @override
  late final GeneratedColumn<String> revokedAt = GeneratedColumn<String>(
      'revoked_at', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _sourcePaymentRequestIdMeta =
      const VerificationMeta('sourcePaymentRequestId');
  @override
  late final GeneratedColumn<String> sourcePaymentRequestId =
      GeneratedColumn<String>('source_payment_request_id', aliasedName, true,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'REFERENCES payment_requests (request_id)'));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        installId,
        streamId,
        status,
        grantedAt,
        revokedAt,
        sourcePaymentRequestId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entitlements';
  @override
  VerificationContext validateIntegrity(Insertable<Entitlement> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('install_id')) {
      context.handle(_installIdMeta,
          installId.isAcceptableOrUnknown(data['install_id']!, _installIdMeta));
    } else if (isInserting) {
      context.missing(_installIdMeta);
    }
    if (data.containsKey('stream_id')) {
      context.handle(_streamIdMeta,
          streamId.isAcceptableOrUnknown(data['stream_id']!, _streamIdMeta));
    } else if (isInserting) {
      context.missing(_streamIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('granted_at')) {
      context.handle(_grantedAtMeta,
          grantedAt.isAcceptableOrUnknown(data['granted_at']!, _grantedAtMeta));
    } else if (isInserting) {
      context.missing(_grantedAtMeta);
    }
    if (data.containsKey('revoked_at')) {
      context.handle(_revokedAtMeta,
          revokedAt.isAcceptableOrUnknown(data['revoked_at']!, _revokedAtMeta));
    }
    if (data.containsKey('source_payment_request_id')) {
      context.handle(
          _sourcePaymentRequestIdMeta,
          sourcePaymentRequestId.isAcceptableOrUnknown(
              data['source_payment_request_id']!, _sourcePaymentRequestIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Entitlement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Entitlement(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      installId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_id'])!,
      streamId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}stream_id'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      grantedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}granted_at'])!,
      revokedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}revoked_at']),
      sourcePaymentRequestId: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source_payment_request_id']),
    );
  }

  @override
  $EntitlementsTable createAlias(String alias) {
    return $EntitlementsTable(attachedDatabase, alias);
  }
}

class Entitlement extends DataClass implements Insertable<Entitlement> {
  final int id;
  final String installId;
  final int streamId;
  final String status;
  final String grantedAt;
  final String? revokedAt;
  final String? sourcePaymentRequestId;
  const Entitlement(
      {required this.id,
      required this.installId,
      required this.streamId,
      required this.status,
      required this.grantedAt,
      this.revokedAt,
      this.sourcePaymentRequestId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['install_id'] = Variable<String>(installId);
    map['stream_id'] = Variable<int>(streamId);
    map['status'] = Variable<String>(status);
    map['granted_at'] = Variable<String>(grantedAt);
    if (!nullToAbsent || revokedAt != null) {
      map['revoked_at'] = Variable<String>(revokedAt);
    }
    if (!nullToAbsent || sourcePaymentRequestId != null) {
      map['source_payment_request_id'] =
          Variable<String>(sourcePaymentRequestId);
    }
    return map;
  }

  EntitlementsCompanion toCompanion(bool nullToAbsent) {
    return EntitlementsCompanion(
      id: Value(id),
      installId: Value(installId),
      streamId: Value(streamId),
      status: Value(status),
      grantedAt: Value(grantedAt),
      revokedAt: revokedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(revokedAt),
      sourcePaymentRequestId: sourcePaymentRequestId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourcePaymentRequestId),
    );
  }

  factory Entitlement.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Entitlement(
      id: serializer.fromJson<int>(json['id']),
      installId: serializer.fromJson<String>(json['installId']),
      streamId: serializer.fromJson<int>(json['streamId']),
      status: serializer.fromJson<String>(json['status']),
      grantedAt: serializer.fromJson<String>(json['grantedAt']),
      revokedAt: serializer.fromJson<String?>(json['revokedAt']),
      sourcePaymentRequestId:
          serializer.fromJson<String?>(json['sourcePaymentRequestId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'installId': serializer.toJson<String>(installId),
      'streamId': serializer.toJson<int>(streamId),
      'status': serializer.toJson<String>(status),
      'grantedAt': serializer.toJson<String>(grantedAt),
      'revokedAt': serializer.toJson<String?>(revokedAt),
      'sourcePaymentRequestId':
          serializer.toJson<String?>(sourcePaymentRequestId),
    };
  }

  Entitlement copyWith(
          {int? id,
          String? installId,
          int? streamId,
          String? status,
          String? grantedAt,
          Value<String?> revokedAt = const Value.absent(),
          Value<String?> sourcePaymentRequestId = const Value.absent()}) =>
      Entitlement(
        id: id ?? this.id,
        installId: installId ?? this.installId,
        streamId: streamId ?? this.streamId,
        status: status ?? this.status,
        grantedAt: grantedAt ?? this.grantedAt,
        revokedAt: revokedAt.present ? revokedAt.value : this.revokedAt,
        sourcePaymentRequestId: sourcePaymentRequestId.present
            ? sourcePaymentRequestId.value
            : this.sourcePaymentRequestId,
      );
  Entitlement copyWithCompanion(EntitlementsCompanion data) {
    return Entitlement(
      id: data.id.present ? data.id.value : this.id,
      installId: data.installId.present ? data.installId.value : this.installId,
      streamId: data.streamId.present ? data.streamId.value : this.streamId,
      status: data.status.present ? data.status.value : this.status,
      grantedAt: data.grantedAt.present ? data.grantedAt.value : this.grantedAt,
      revokedAt: data.revokedAt.present ? data.revokedAt.value : this.revokedAt,
      sourcePaymentRequestId: data.sourcePaymentRequestId.present
          ? data.sourcePaymentRequestId.value
          : this.sourcePaymentRequestId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Entitlement(')
          ..write('id: $id, ')
          ..write('installId: $installId, ')
          ..write('streamId: $streamId, ')
          ..write('status: $status, ')
          ..write('grantedAt: $grantedAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('sourcePaymentRequestId: $sourcePaymentRequestId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, installId, streamId, status, grantedAt,
      revokedAt, sourcePaymentRequestId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Entitlement &&
          other.id == this.id &&
          other.installId == this.installId &&
          other.streamId == this.streamId &&
          other.status == this.status &&
          other.grantedAt == this.grantedAt &&
          other.revokedAt == this.revokedAt &&
          other.sourcePaymentRequestId == this.sourcePaymentRequestId);
}

class EntitlementsCompanion extends UpdateCompanion<Entitlement> {
  final Value<int> id;
  final Value<String> installId;
  final Value<int> streamId;
  final Value<String> status;
  final Value<String> grantedAt;
  final Value<String?> revokedAt;
  final Value<String?> sourcePaymentRequestId;
  const EntitlementsCompanion({
    this.id = const Value.absent(),
    this.installId = const Value.absent(),
    this.streamId = const Value.absent(),
    this.status = const Value.absent(),
    this.grantedAt = const Value.absent(),
    this.revokedAt = const Value.absent(),
    this.sourcePaymentRequestId = const Value.absent(),
  });
  EntitlementsCompanion.insert({
    this.id = const Value.absent(),
    required String installId,
    required int streamId,
    required String status,
    required String grantedAt,
    this.revokedAt = const Value.absent(),
    this.sourcePaymentRequestId = const Value.absent(),
  })  : installId = Value(installId),
        streamId = Value(streamId),
        status = Value(status),
        grantedAt = Value(grantedAt);
  static Insertable<Entitlement> custom({
    Expression<int>? id,
    Expression<String>? installId,
    Expression<int>? streamId,
    Expression<String>? status,
    Expression<String>? grantedAt,
    Expression<String>? revokedAt,
    Expression<String>? sourcePaymentRequestId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (installId != null) 'install_id': installId,
      if (streamId != null) 'stream_id': streamId,
      if (status != null) 'status': status,
      if (grantedAt != null) 'granted_at': grantedAt,
      if (revokedAt != null) 'revoked_at': revokedAt,
      if (sourcePaymentRequestId != null)
        'source_payment_request_id': sourcePaymentRequestId,
    });
  }

  EntitlementsCompanion copyWith(
      {Value<int>? id,
      Value<String>? installId,
      Value<int>? streamId,
      Value<String>? status,
      Value<String>? grantedAt,
      Value<String?>? revokedAt,
      Value<String?>? sourcePaymentRequestId}) {
    return EntitlementsCompanion(
      id: id ?? this.id,
      installId: installId ?? this.installId,
      streamId: streamId ?? this.streamId,
      status: status ?? this.status,
      grantedAt: grantedAt ?? this.grantedAt,
      revokedAt: revokedAt ?? this.revokedAt,
      sourcePaymentRequestId:
          sourcePaymentRequestId ?? this.sourcePaymentRequestId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (installId.present) {
      map['install_id'] = Variable<String>(installId.value);
    }
    if (streamId.present) {
      map['stream_id'] = Variable<int>(streamId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (grantedAt.present) {
      map['granted_at'] = Variable<String>(grantedAt.value);
    }
    if (revokedAt.present) {
      map['revoked_at'] = Variable<String>(revokedAt.value);
    }
    if (sourcePaymentRequestId.present) {
      map['source_payment_request_id'] =
          Variable<String>(sourcePaymentRequestId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntitlementsCompanion(')
          ..write('id: $id, ')
          ..write('installId: $installId, ')
          ..write('streamId: $streamId, ')
          ..write('status: $status, ')
          ..write('grantedAt: $grantedAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('sourcePaymentRequestId: $sourcePaymentRequestId')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
      'key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<Setting> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
          _keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      key: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class Setting extends DataClass implements Insertable<Setting> {
  final String key;
  final String value;
  const Setting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(
      key: Value(key),
      value: Value(value),
    );
  }

  factory Setting.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Setting copyWith({String? key, String? value}) => Setting(
        key: key ?? this.key,
        value: value ?? this.value,
      );
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Setting && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  })  : key = Value(key),
        value = Value(value);
  static Insertable<Setting> custom({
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

  SettingsCompanion copyWith(
      {Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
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
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PackAccessTiersTable extends PackAccessTiers
    with TableInfo<$PackAccessTiersTable, PackAccessTier> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PackAccessTiersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _packIdMeta = const VerificationMeta('packId');
  @override
  late final GeneratedColumn<String> packId = GeneratedColumn<String>(
      'pack_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
      'tier', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _recordedAtMeta =
      const VerificationMeta('recordedAt');
  @override
  late final GeneratedColumn<String> recordedAt = GeneratedColumn<String>(
      'recorded_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [packId, tier, recordedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pack_access_tiers';
  @override
  VerificationContext validateIntegrity(Insertable<PackAccessTier> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pack_id')) {
      context.handle(_packIdMeta,
          packId.isAcceptableOrUnknown(data['pack_id']!, _packIdMeta));
    } else if (isInserting) {
      context.missing(_packIdMeta);
    }
    if (data.containsKey('tier')) {
      context.handle(
          _tierMeta, tier.isAcceptableOrUnknown(data['tier']!, _tierMeta));
    } else if (isInserting) {
      context.missing(_tierMeta);
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
          _recordedAtMeta,
          recordedAt.isAcceptableOrUnknown(
              data['recorded_at']!, _recordedAtMeta));
    } else if (isInserting) {
      context.missing(_recordedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {packId};
  @override
  PackAccessTier map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PackAccessTier(
      packId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}pack_id'])!,
      tier: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tier'])!,
      recordedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}recorded_at'])!,
    );
  }

  @override
  $PackAccessTiersTable createAlias(String alias) {
    return $PackAccessTiersTable(attachedDatabase, alias);
  }
}

class PackAccessTier extends DataClass implements Insertable<PackAccessTier> {
  final String packId;

  /// `open`, `trial` or `paid`.
  final String tier;
  final String recordedAt;
  const PackAccessTier(
      {required this.packId, required this.tier, required this.recordedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pack_id'] = Variable<String>(packId);
    map['tier'] = Variable<String>(tier);
    map['recorded_at'] = Variable<String>(recordedAt);
    return map;
  }

  PackAccessTiersCompanion toCompanion(bool nullToAbsent) {
    return PackAccessTiersCompanion(
      packId: Value(packId),
      tier: Value(tier),
      recordedAt: Value(recordedAt),
    );
  }

  factory PackAccessTier.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PackAccessTier(
      packId: serializer.fromJson<String>(json['packId']),
      tier: serializer.fromJson<String>(json['tier']),
      recordedAt: serializer.fromJson<String>(json['recordedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'packId': serializer.toJson<String>(packId),
      'tier': serializer.toJson<String>(tier),
      'recordedAt': serializer.toJson<String>(recordedAt),
    };
  }

  PackAccessTier copyWith({String? packId, String? tier, String? recordedAt}) =>
      PackAccessTier(
        packId: packId ?? this.packId,
        tier: tier ?? this.tier,
        recordedAt: recordedAt ?? this.recordedAt,
      );
  PackAccessTier copyWithCompanion(PackAccessTiersCompanion data) {
    return PackAccessTier(
      packId: data.packId.present ? data.packId.value : this.packId,
      tier: data.tier.present ? data.tier.value : this.tier,
      recordedAt:
          data.recordedAt.present ? data.recordedAt.value : this.recordedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PackAccessTier(')
          ..write('packId: $packId, ')
          ..write('tier: $tier, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(packId, tier, recordedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PackAccessTier &&
          other.packId == this.packId &&
          other.tier == this.tier &&
          other.recordedAt == this.recordedAt);
}

class PackAccessTiersCompanion extends UpdateCompanion<PackAccessTier> {
  final Value<String> packId;
  final Value<String> tier;
  final Value<String> recordedAt;
  final Value<int> rowid;
  const PackAccessTiersCompanion({
    this.packId = const Value.absent(),
    this.tier = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PackAccessTiersCompanion.insert({
    required String packId,
    required String tier,
    required String recordedAt,
    this.rowid = const Value.absent(),
  })  : packId = Value(packId),
        tier = Value(tier),
        recordedAt = Value(recordedAt);
  static Insertable<PackAccessTier> custom({
    Expression<String>? packId,
    Expression<String>? tier,
    Expression<String>? recordedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (packId != null) 'pack_id': packId,
      if (tier != null) 'tier': tier,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PackAccessTiersCompanion copyWith(
      {Value<String>? packId,
      Value<String>? tier,
      Value<String>? recordedAt,
      Value<int>? rowid}) {
    return PackAccessTiersCompanion(
      packId: packId ?? this.packId,
      tier: tier ?? this.tier,
      recordedAt: recordedAt ?? this.recordedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (packId.present) {
      map['pack_id'] = Variable<String>(packId.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<String>(recordedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PackAccessTiersCompanion(')
          ..write('packId: $packId, ')
          ..write('tier: $tier, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountSessionsTable extends AccountSessions
    with TableInfo<$AccountSessionsTable, AccountSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _emailMeta = const VerificationMeta('email');
  @override
  late final GeneratedColumn<String> email = GeneratedColumn<String>(
      'email', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _refreshTokenMeta =
      const VerificationMeta('refreshToken');
  @override
  late final GeneratedColumn<String> refreshToken = GeneratedColumn<String>(
      'refresh_token', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _signedInAtMeta =
      const VerificationMeta('signedInAt');
  @override
  late final GeneratedColumn<String> signedInAt = GeneratedColumn<String>(
      'signed_in_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, userId, email, refreshToken, signedInAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'account_sessions';
  @override
  VerificationContext validateIntegrity(Insertable<AccountSession> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('email')) {
      context.handle(
          _emailMeta, email.isAcceptableOrUnknown(data['email']!, _emailMeta));
    }
    if (data.containsKey('refresh_token')) {
      context.handle(
          _refreshTokenMeta,
          refreshToken.isAcceptableOrUnknown(
              data['refresh_token']!, _refreshTokenMeta));
    } else if (isInserting) {
      context.missing(_refreshTokenMeta);
    }
    if (data.containsKey('signed_in_at')) {
      context.handle(
          _signedInAtMeta,
          signedInAt.isAcceptableOrUnknown(
              data['signed_in_at']!, _signedInAtMeta));
    } else if (isInserting) {
      context.missing(_signedInAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountSession(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      email: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}email']),
      refreshToken: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}refresh_token'])!,
      signedInAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}signed_in_at'])!,
    );
  }

  @override
  $AccountSessionsTable createAlias(String alias) {
    return $AccountSessionsTable(attachedDatabase, alias);
  }
}

class AccountSession extends DataClass implements Insertable<AccountSession> {
  final int id;
  final String userId;
  final String? email;
  final String refreshToken;
  final String signedInAt;
  const AccountSession(
      {required this.id,
      required this.userId,
      this.email,
      required this.refreshToken,
      required this.signedInAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['user_id'] = Variable<String>(userId);
    if (!nullToAbsent || email != null) {
      map['email'] = Variable<String>(email);
    }
    map['refresh_token'] = Variable<String>(refreshToken);
    map['signed_in_at'] = Variable<String>(signedInAt);
    return map;
  }

  AccountSessionsCompanion toCompanion(bool nullToAbsent) {
    return AccountSessionsCompanion(
      id: Value(id),
      userId: Value(userId),
      email:
          email == null && nullToAbsent ? const Value.absent() : Value(email),
      refreshToken: Value(refreshToken),
      signedInAt: Value(signedInAt),
    );
  }

  factory AccountSession.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountSession(
      id: serializer.fromJson<int>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      email: serializer.fromJson<String?>(json['email']),
      refreshToken: serializer.fromJson<String>(json['refreshToken']),
      signedInAt: serializer.fromJson<String>(json['signedInAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'userId': serializer.toJson<String>(userId),
      'email': serializer.toJson<String?>(email),
      'refreshToken': serializer.toJson<String>(refreshToken),
      'signedInAt': serializer.toJson<String>(signedInAt),
    };
  }

  AccountSession copyWith(
          {int? id,
          String? userId,
          Value<String?> email = const Value.absent(),
          String? refreshToken,
          String? signedInAt}) =>
      AccountSession(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        email: email.present ? email.value : this.email,
        refreshToken: refreshToken ?? this.refreshToken,
        signedInAt: signedInAt ?? this.signedInAt,
      );
  AccountSession copyWithCompanion(AccountSessionsCompanion data) {
    return AccountSession(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      email: data.email.present ? data.email.value : this.email,
      refreshToken: data.refreshToken.present
          ? data.refreshToken.value
          : this.refreshToken,
      signedInAt:
          data.signedInAt.present ? data.signedInAt.value : this.signedInAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountSession(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('email: $email, ')
          ..write('refreshToken: $refreshToken, ')
          ..write('signedInAt: $signedInAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, email, refreshToken, signedInAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountSession &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.email == this.email &&
          other.refreshToken == this.refreshToken &&
          other.signedInAt == this.signedInAt);
}

class AccountSessionsCompanion extends UpdateCompanion<AccountSession> {
  final Value<int> id;
  final Value<String> userId;
  final Value<String?> email;
  final Value<String> refreshToken;
  final Value<String> signedInAt;
  const AccountSessionsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.email = const Value.absent(),
    this.refreshToken = const Value.absent(),
    this.signedInAt = const Value.absent(),
  });
  AccountSessionsCompanion.insert({
    this.id = const Value.absent(),
    required String userId,
    this.email = const Value.absent(),
    required String refreshToken,
    required String signedInAt,
  })  : userId = Value(userId),
        refreshToken = Value(refreshToken),
        signedInAt = Value(signedInAt);
  static Insertable<AccountSession> custom({
    Expression<int>? id,
    Expression<String>? userId,
    Expression<String>? email,
    Expression<String>? refreshToken,
    Expression<String>? signedInAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (email != null) 'email': email,
      if (refreshToken != null) 'refresh_token': refreshToken,
      if (signedInAt != null) 'signed_in_at': signedInAt,
    });
  }

  AccountSessionsCompanion copyWith(
      {Value<int>? id,
      Value<String>? userId,
      Value<String?>? email,
      Value<String>? refreshToken,
      Value<String>? signedInAt}) {
    return AccountSessionsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      refreshToken: refreshToken ?? this.refreshToken,
      signedInAt: signedInAt ?? this.signedInAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (email.present) {
      map['email'] = Variable<String>(email.value);
    }
    if (refreshToken.present) {
      map['refresh_token'] = Variable<String>(refreshToken.value);
    }
    if (signedInAt.present) {
      map['signed_in_at'] = Variable<String>(signedInAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountSessionsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('email: $email, ')
          ..write('refreshToken: $refreshToken, ')
          ..write('signedInAt: $signedInAt')
          ..write(')'))
        .toString();
  }
}

class $AccountEntitlementsTable extends AccountEntitlements
    with TableInfo<$AccountEntitlementsTable, AccountEntitlement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountEntitlementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _productIdMeta =
      const VerificationMeta('productId');
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
      'product_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _grantedAtMeta =
      const VerificationMeta('grantedAt');
  @override
  late final GeneratedColumn<String> grantedAt = GeneratedColumn<String>(
      'granted_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _revokedAtMeta =
      const VerificationMeta('revokedAt');
  @override
  late final GeneratedColumn<String> revokedAt = GeneratedColumn<String>(
      'revoked_at', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<String> syncedAt = GeneratedColumn<String>(
      'synced_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [userId, productId, status, grantedAt, revokedAt, syncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'account_entitlements';
  @override
  VerificationContext validateIntegrity(Insertable<AccountEntitlement> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('product_id')) {
      context.handle(_productIdMeta,
          productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta));
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('granted_at')) {
      context.handle(_grantedAtMeta,
          grantedAt.isAcceptableOrUnknown(data['granted_at']!, _grantedAtMeta));
    } else if (isInserting) {
      context.missing(_grantedAtMeta);
    }
    if (data.containsKey('revoked_at')) {
      context.handle(_revokedAtMeta,
          revokedAt.isAcceptableOrUnknown(data['revoked_at']!, _revokedAtMeta));
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    } else if (isInserting) {
      context.missing(_syncedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId, productId};
  @override
  AccountEntitlement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountEntitlement(
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      productId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}product_id'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      grantedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}granted_at'])!,
      revokedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}revoked_at']),
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}synced_at'])!,
    );
  }

  @override
  $AccountEntitlementsTable createAlias(String alias) {
    return $AccountEntitlementsTable(attachedDatabase, alias);
  }
}

class AccountEntitlement extends DataClass
    implements Insertable<AccountEntitlement> {
  final String userId;
  final String productId;

  /// `active` or `revoked`.
  final String status;
  final String grantedAt;
  final String? revokedAt;
  final String syncedAt;
  const AccountEntitlement(
      {required this.userId,
      required this.productId,
      required this.status,
      required this.grantedAt,
      this.revokedAt,
      required this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['product_id'] = Variable<String>(productId);
    map['status'] = Variable<String>(status);
    map['granted_at'] = Variable<String>(grantedAt);
    if (!nullToAbsent || revokedAt != null) {
      map['revoked_at'] = Variable<String>(revokedAt);
    }
    map['synced_at'] = Variable<String>(syncedAt);
    return map;
  }

  AccountEntitlementsCompanion toCompanion(bool nullToAbsent) {
    return AccountEntitlementsCompanion(
      userId: Value(userId),
      productId: Value(productId),
      status: Value(status),
      grantedAt: Value(grantedAt),
      revokedAt: revokedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(revokedAt),
      syncedAt: Value(syncedAt),
    );
  }

  factory AccountEntitlement.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountEntitlement(
      userId: serializer.fromJson<String>(json['userId']),
      productId: serializer.fromJson<String>(json['productId']),
      status: serializer.fromJson<String>(json['status']),
      grantedAt: serializer.fromJson<String>(json['grantedAt']),
      revokedAt: serializer.fromJson<String?>(json['revokedAt']),
      syncedAt: serializer.fromJson<String>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'productId': serializer.toJson<String>(productId),
      'status': serializer.toJson<String>(status),
      'grantedAt': serializer.toJson<String>(grantedAt),
      'revokedAt': serializer.toJson<String?>(revokedAt),
      'syncedAt': serializer.toJson<String>(syncedAt),
    };
  }

  AccountEntitlement copyWith(
          {String? userId,
          String? productId,
          String? status,
          String? grantedAt,
          Value<String?> revokedAt = const Value.absent(),
          String? syncedAt}) =>
      AccountEntitlement(
        userId: userId ?? this.userId,
        productId: productId ?? this.productId,
        status: status ?? this.status,
        grantedAt: grantedAt ?? this.grantedAt,
        revokedAt: revokedAt.present ? revokedAt.value : this.revokedAt,
        syncedAt: syncedAt ?? this.syncedAt,
      );
  AccountEntitlement copyWithCompanion(AccountEntitlementsCompanion data) {
    return AccountEntitlement(
      userId: data.userId.present ? data.userId.value : this.userId,
      productId: data.productId.present ? data.productId.value : this.productId,
      status: data.status.present ? data.status.value : this.status,
      grantedAt: data.grantedAt.present ? data.grantedAt.value : this.grantedAt,
      revokedAt: data.revokedAt.present ? data.revokedAt.value : this.revokedAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountEntitlement(')
          ..write('userId: $userId, ')
          ..write('productId: $productId, ')
          ..write('status: $status, ')
          ..write('grantedAt: $grantedAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userId, productId, status, grantedAt, revokedAt, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountEntitlement &&
          other.userId == this.userId &&
          other.productId == this.productId &&
          other.status == this.status &&
          other.grantedAt == this.grantedAt &&
          other.revokedAt == this.revokedAt &&
          other.syncedAt == this.syncedAt);
}

class AccountEntitlementsCompanion extends UpdateCompanion<AccountEntitlement> {
  final Value<String> userId;
  final Value<String> productId;
  final Value<String> status;
  final Value<String> grantedAt;
  final Value<String?> revokedAt;
  final Value<String> syncedAt;
  final Value<int> rowid;
  const AccountEntitlementsCompanion({
    this.userId = const Value.absent(),
    this.productId = const Value.absent(),
    this.status = const Value.absent(),
    this.grantedAt = const Value.absent(),
    this.revokedAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountEntitlementsCompanion.insert({
    required String userId,
    required String productId,
    required String status,
    required String grantedAt,
    this.revokedAt = const Value.absent(),
    required String syncedAt,
    this.rowid = const Value.absent(),
  })  : userId = Value(userId),
        productId = Value(productId),
        status = Value(status),
        grantedAt = Value(grantedAt),
        syncedAt = Value(syncedAt);
  static Insertable<AccountEntitlement> custom({
    Expression<String>? userId,
    Expression<String>? productId,
    Expression<String>? status,
    Expression<String>? grantedAt,
    Expression<String>? revokedAt,
    Expression<String>? syncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (productId != null) 'product_id': productId,
      if (status != null) 'status': status,
      if (grantedAt != null) 'granted_at': grantedAt,
      if (revokedAt != null) 'revoked_at': revokedAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountEntitlementsCompanion copyWith(
      {Value<String>? userId,
      Value<String>? productId,
      Value<String>? status,
      Value<String>? grantedAt,
      Value<String?>? revokedAt,
      Value<String>? syncedAt,
      Value<int>? rowid}) {
    return AccountEntitlementsCompanion(
      userId: userId ?? this.userId,
      productId: productId ?? this.productId,
      status: status ?? this.status,
      grantedAt: grantedAt ?? this.grantedAt,
      revokedAt: revokedAt ?? this.revokedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (grantedAt.present) {
      map['granted_at'] = Variable<String>(grantedAt.value);
    }
    if (revokedAt.present) {
      map['revoked_at'] = Variable<String>(revokedAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<String>(syncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountEntitlementsCompanion(')
          ..write('userId: $userId, ')
          ..write('productId: $productId, ')
          ..write('status: $status, ')
          ..write('grantedAt: $grantedAt, ')
          ..write('revokedAt: $revokedAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DeviceKeysTable extends DeviceKeys
    with TableInfo<$DeviceKeysTable, DeviceKey> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeviceKeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _wrappedMeta =
      const VerificationMeta('wrapped');
  @override
  late final GeneratedColumn<String> wrapped = GeneratedColumn<String>(
      'wrapped', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
      'created_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [name, wrapped, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'device_keys';
  @override
  VerificationContext validateIntegrity(Insertable<DeviceKey> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('wrapped')) {
      context.handle(_wrappedMeta,
          wrapped.isAcceptableOrUnknown(data['wrapped']!, _wrappedMeta));
    } else if (isInserting) {
      context.missing(_wrappedMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  DeviceKey map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceKey(
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      wrapped: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}wrapped'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $DeviceKeysTable createAlias(String alias) {
    return $DeviceKeysTable(attachedDatabase, alias);
  }
}

class DeviceKey extends DataClass implements Insertable<DeviceKey> {
  final String name;
  final String wrapped;
  final String createdAt;
  const DeviceKey(
      {required this.name, required this.wrapped, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['wrapped'] = Variable<String>(wrapped);
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  DeviceKeysCompanion toCompanion(bool nullToAbsent) {
    return DeviceKeysCompanion(
      name: Value(name),
      wrapped: Value(wrapped),
      createdAt: Value(createdAt),
    );
  }

  factory DeviceKey.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceKey(
      name: serializer.fromJson<String>(json['name']),
      wrapped: serializer.fromJson<String>(json['wrapped']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'wrapped': serializer.toJson<String>(wrapped),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  DeviceKey copyWith({String? name, String? wrapped, String? createdAt}) =>
      DeviceKey(
        name: name ?? this.name,
        wrapped: wrapped ?? this.wrapped,
        createdAt: createdAt ?? this.createdAt,
      );
  DeviceKey copyWithCompanion(DeviceKeysCompanion data) {
    return DeviceKey(
      name: data.name.present ? data.name.value : this.name,
      wrapped: data.wrapped.present ? data.wrapped.value : this.wrapped,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceKey(')
          ..write('name: $name, ')
          ..write('wrapped: $wrapped, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, wrapped, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceKey &&
          other.name == this.name &&
          other.wrapped == this.wrapped &&
          other.createdAt == this.createdAt);
}

class DeviceKeysCompanion extends UpdateCompanion<DeviceKey> {
  final Value<String> name;
  final Value<String> wrapped;
  final Value<String> createdAt;
  final Value<int> rowid;
  const DeviceKeysCompanion({
    this.name = const Value.absent(),
    this.wrapped = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DeviceKeysCompanion.insert({
    required String name,
    required String wrapped,
    required String createdAt,
    this.rowid = const Value.absent(),
  })  : name = Value(name),
        wrapped = Value(wrapped),
        createdAt = Value(createdAt);
  static Insertable<DeviceKey> custom({
    Expression<String>? name,
    Expression<String>? wrapped,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (wrapped != null) 'wrapped': wrapped,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DeviceKeysCompanion copyWith(
      {Value<String>? name,
      Value<String>? wrapped,
      Value<String>? createdAt,
      Value<int>? rowid}) {
    return DeviceKeysCompanion(
      name: name ?? this.name,
      wrapped: wrapped ?? this.wrapped,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (wrapped.present) {
      map['wrapped'] = Variable<String>(wrapped.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeviceKeysCompanion(')
          ..write('name: $name, ')
          ..write('wrapped: $wrapped, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExamResultsTable extends ExamResults
    with TableInfo<$ExamResultsTable, ExamResult> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamResultsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _examIdMeta = const VerificationMeta('examId');
  @override
  late final GeneratedColumn<int> examId = GeneratedColumn<int>(
      'exam_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES exams (id)'));
  static const VerificationMeta _handedInAtMeta =
      const VerificationMeta('handedInAt');
  @override
  late final GeneratedColumn<String> handedInAt = GeneratedColumn<String>(
      'handed_in_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _answersJsonMeta =
      const VerificationMeta('answersJson');
  @override
  late final GeneratedColumn<String> answersJson = GeneratedColumn<String>(
      'answers_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _correctCountMeta =
      const VerificationMeta('correctCount');
  @override
  late final GeneratedColumn<int> correctCount = GeneratedColumn<int>(
      'correct_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _totalCountMeta =
      const VerificationMeta('totalCount');
  @override
  late final GeneratedColumn<int> totalCount = GeneratedColumn<int>(
      'total_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _secondsUsedMeta =
      const VerificationMeta('secondsUsed');
  @override
  late final GeneratedColumn<int> secondsUsed = GeneratedColumn<int>(
      'seconds_used', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        examId,
        handedInAt,
        answersJson,
        correctCount,
        totalCount,
        secondsUsed
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exam_results';
  @override
  VerificationContext validateIntegrity(Insertable<ExamResult> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('exam_id')) {
      context.handle(_examIdMeta,
          examId.isAcceptableOrUnknown(data['exam_id']!, _examIdMeta));
    } else if (isInserting) {
      context.missing(_examIdMeta);
    }
    if (data.containsKey('handed_in_at')) {
      context.handle(
          _handedInAtMeta,
          handedInAt.isAcceptableOrUnknown(
              data['handed_in_at']!, _handedInAtMeta));
    } else if (isInserting) {
      context.missing(_handedInAtMeta);
    }
    if (data.containsKey('answers_json')) {
      context.handle(
          _answersJsonMeta,
          answersJson.isAcceptableOrUnknown(
              data['answers_json']!, _answersJsonMeta));
    } else if (isInserting) {
      context.missing(_answersJsonMeta);
    }
    if (data.containsKey('correct_count')) {
      context.handle(
          _correctCountMeta,
          correctCount.isAcceptableOrUnknown(
              data['correct_count']!, _correctCountMeta));
    } else if (isInserting) {
      context.missing(_correctCountMeta);
    }
    if (data.containsKey('total_count')) {
      context.handle(
          _totalCountMeta,
          totalCount.isAcceptableOrUnknown(
              data['total_count']!, _totalCountMeta));
    } else if (isInserting) {
      context.missing(_totalCountMeta);
    }
    if (data.containsKey('seconds_used')) {
      context.handle(
          _secondsUsedMeta,
          secondsUsed.isAcceptableOrUnknown(
              data['seconds_used']!, _secondsUsedMeta));
    } else if (isInserting) {
      context.missing(_secondsUsedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExamResult map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamResult(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      examId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}exam_id'])!,
      handedInAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}handed_in_at'])!,
      answersJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}answers_json'])!,
      correctCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}correct_count'])!,
      totalCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_count'])!,
      secondsUsed: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seconds_used'])!,
    );
  }

  @override
  $ExamResultsTable createAlias(String alias) {
    return $ExamResultsTable(attachedDatabase, alias);
  }
}

class ExamResult extends DataClass implements Insertable<ExamResult> {
  final int id;
  final int examId;
  final String handedInAt;

  /// Chosen option by question id, as JSON. Blank questions are absent.
  final String answersJson;
  final int correctCount;
  final int totalCount;
  final int secondsUsed;
  const ExamResult(
      {required this.id,
      required this.examId,
      required this.handedInAt,
      required this.answersJson,
      required this.correctCount,
      required this.totalCount,
      required this.secondsUsed});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['exam_id'] = Variable<int>(examId);
    map['handed_in_at'] = Variable<String>(handedInAt);
    map['answers_json'] = Variable<String>(answersJson);
    map['correct_count'] = Variable<int>(correctCount);
    map['total_count'] = Variable<int>(totalCount);
    map['seconds_used'] = Variable<int>(secondsUsed);
    return map;
  }

  ExamResultsCompanion toCompanion(bool nullToAbsent) {
    return ExamResultsCompanion(
      id: Value(id),
      examId: Value(examId),
      handedInAt: Value(handedInAt),
      answersJson: Value(answersJson),
      correctCount: Value(correctCount),
      totalCount: Value(totalCount),
      secondsUsed: Value(secondsUsed),
    );
  }

  factory ExamResult.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamResult(
      id: serializer.fromJson<int>(json['id']),
      examId: serializer.fromJson<int>(json['examId']),
      handedInAt: serializer.fromJson<String>(json['handedInAt']),
      answersJson: serializer.fromJson<String>(json['answersJson']),
      correctCount: serializer.fromJson<int>(json['correctCount']),
      totalCount: serializer.fromJson<int>(json['totalCount']),
      secondsUsed: serializer.fromJson<int>(json['secondsUsed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'examId': serializer.toJson<int>(examId),
      'handedInAt': serializer.toJson<String>(handedInAt),
      'answersJson': serializer.toJson<String>(answersJson),
      'correctCount': serializer.toJson<int>(correctCount),
      'totalCount': serializer.toJson<int>(totalCount),
      'secondsUsed': serializer.toJson<int>(secondsUsed),
    };
  }

  ExamResult copyWith(
          {int? id,
          int? examId,
          String? handedInAt,
          String? answersJson,
          int? correctCount,
          int? totalCount,
          int? secondsUsed}) =>
      ExamResult(
        id: id ?? this.id,
        examId: examId ?? this.examId,
        handedInAt: handedInAt ?? this.handedInAt,
        answersJson: answersJson ?? this.answersJson,
        correctCount: correctCount ?? this.correctCount,
        totalCount: totalCount ?? this.totalCount,
        secondsUsed: secondsUsed ?? this.secondsUsed,
      );
  ExamResult copyWithCompanion(ExamResultsCompanion data) {
    return ExamResult(
      id: data.id.present ? data.id.value : this.id,
      examId: data.examId.present ? data.examId.value : this.examId,
      handedInAt:
          data.handedInAt.present ? data.handedInAt.value : this.handedInAt,
      answersJson:
          data.answersJson.present ? data.answersJson.value : this.answersJson,
      correctCount: data.correctCount.present
          ? data.correctCount.value
          : this.correctCount,
      totalCount:
          data.totalCount.present ? data.totalCount.value : this.totalCount,
      secondsUsed:
          data.secondsUsed.present ? data.secondsUsed.value : this.secondsUsed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamResult(')
          ..write('id: $id, ')
          ..write('examId: $examId, ')
          ..write('handedInAt: $handedInAt, ')
          ..write('answersJson: $answersJson, ')
          ..write('correctCount: $correctCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('secondsUsed: $secondsUsed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, examId, handedInAt, answersJson,
      correctCount, totalCount, secondsUsed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamResult &&
          other.id == this.id &&
          other.examId == this.examId &&
          other.handedInAt == this.handedInAt &&
          other.answersJson == this.answersJson &&
          other.correctCount == this.correctCount &&
          other.totalCount == this.totalCount &&
          other.secondsUsed == this.secondsUsed);
}

class ExamResultsCompanion extends UpdateCompanion<ExamResult> {
  final Value<int> id;
  final Value<int> examId;
  final Value<String> handedInAt;
  final Value<String> answersJson;
  final Value<int> correctCount;
  final Value<int> totalCount;
  final Value<int> secondsUsed;
  const ExamResultsCompanion({
    this.id = const Value.absent(),
    this.examId = const Value.absent(),
    this.handedInAt = const Value.absent(),
    this.answersJson = const Value.absent(),
    this.correctCount = const Value.absent(),
    this.totalCount = const Value.absent(),
    this.secondsUsed = const Value.absent(),
  });
  ExamResultsCompanion.insert({
    this.id = const Value.absent(),
    required int examId,
    required String handedInAt,
    required String answersJson,
    required int correctCount,
    required int totalCount,
    required int secondsUsed,
  })  : examId = Value(examId),
        handedInAt = Value(handedInAt),
        answersJson = Value(answersJson),
        correctCount = Value(correctCount),
        totalCount = Value(totalCount),
        secondsUsed = Value(secondsUsed);
  static Insertable<ExamResult> custom({
    Expression<int>? id,
    Expression<int>? examId,
    Expression<String>? handedInAt,
    Expression<String>? answersJson,
    Expression<int>? correctCount,
    Expression<int>? totalCount,
    Expression<int>? secondsUsed,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (examId != null) 'exam_id': examId,
      if (handedInAt != null) 'handed_in_at': handedInAt,
      if (answersJson != null) 'answers_json': answersJson,
      if (correctCount != null) 'correct_count': correctCount,
      if (totalCount != null) 'total_count': totalCount,
      if (secondsUsed != null) 'seconds_used': secondsUsed,
    });
  }

  ExamResultsCompanion copyWith(
      {Value<int>? id,
      Value<int>? examId,
      Value<String>? handedInAt,
      Value<String>? answersJson,
      Value<int>? correctCount,
      Value<int>? totalCount,
      Value<int>? secondsUsed}) {
    return ExamResultsCompanion(
      id: id ?? this.id,
      examId: examId ?? this.examId,
      handedInAt: handedInAt ?? this.handedInAt,
      answersJson: answersJson ?? this.answersJson,
      correctCount: correctCount ?? this.correctCount,
      totalCount: totalCount ?? this.totalCount,
      secondsUsed: secondsUsed ?? this.secondsUsed,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (examId.present) {
      map['exam_id'] = Variable<int>(examId.value);
    }
    if (handedInAt.present) {
      map['handed_in_at'] = Variable<String>(handedInAt.value);
    }
    if (answersJson.present) {
      map['answers_json'] = Variable<String>(answersJson.value);
    }
    if (correctCount.present) {
      map['correct_count'] = Variable<int>(correctCount.value);
    }
    if (totalCount.present) {
      map['total_count'] = Variable<int>(totalCount.value);
    }
    if (secondsUsed.present) {
      map['seconds_used'] = Variable<int>(secondsUsed.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamResultsCompanion(')
          ..write('id: $id, ')
          ..write('examId: $examId, ')
          ..write('handedInAt: $handedInAt, ')
          ..write('answersJson: $answersJson, ')
          ..write('correctCount: $correctCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('secondsUsed: $secondsUsed')
          ..write(')'))
        .toString();
  }
}

class $QuestionLinksTable extends QuestionLinks
    with TableInfo<$QuestionLinksTable, QuestionLink> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionLinksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _oldQuestionIdMeta =
      const VerificationMeta('oldQuestionId');
  @override
  late final GeneratedColumn<int> oldQuestionId = GeneratedColumn<int>(
      'old_question_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES questions (id)'));
  static const VerificationMeta _newQuestionIdMeta =
      const VerificationMeta('newQuestionId');
  @override
  late final GeneratedColumn<int> newQuestionId = GeneratedColumn<int>(
      'new_question_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES questions (id)'));
  static const VerificationMeta _choicesJsonMeta =
      const VerificationMeta('choicesJson');
  @override
  late final GeneratedColumn<String> choicesJson = GeneratedColumn<String>(
      'choices_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _correctChoiceIndexMeta =
      const VerificationMeta('correctChoiceIndex');
  @override
  late final GeneratedColumn<int> correctChoiceIndex = GeneratedColumn<int>(
      'correct_choice_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [oldQuestionId, newQuestionId, choicesJson, correctChoiceIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'question_links';
  @override
  VerificationContext validateIntegrity(Insertable<QuestionLink> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('old_question_id')) {
      context.handle(
          _oldQuestionIdMeta,
          oldQuestionId.isAcceptableOrUnknown(
              data['old_question_id']!, _oldQuestionIdMeta));
    }
    if (data.containsKey('new_question_id')) {
      context.handle(
          _newQuestionIdMeta,
          newQuestionId.isAcceptableOrUnknown(
              data['new_question_id']!, _newQuestionIdMeta));
    } else if (isInserting) {
      context.missing(_newQuestionIdMeta);
    }
    if (data.containsKey('choices_json')) {
      context.handle(
          _choicesJsonMeta,
          choicesJson.isAcceptableOrUnknown(
              data['choices_json']!, _choicesJsonMeta));
    }
    if (data.containsKey('correct_choice_index')) {
      context.handle(
          _correctChoiceIndexMeta,
          correctChoiceIndex.isAcceptableOrUnknown(
              data['correct_choice_index']!, _correctChoiceIndexMeta));
    } else if (isInserting) {
      context.missing(_correctChoiceIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {oldQuestionId};
  @override
  QuestionLink map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuestionLink(
      oldQuestionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}old_question_id'])!,
      newQuestionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}new_question_id'])!,
      choicesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}choices_json']),
      correctChoiceIndex: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}correct_choice_index'])!,
    );
  }

  @override
  $QuestionLinksTable createAlias(String alias) {
    return $QuestionLinksTable(attachedDatabase, alias);
  }
}

class QuestionLink extends DataClass implements Insertable<QuestionLink> {
  final int oldQuestionId;
  final int newQuestionId;

  /// For each old option its place in the new question, or null where it is
  /// gone, as JSON. Null when the question itself was replaced.
  final String? choicesJson;
  final int correctChoiceIndex;
  const QuestionLink(
      {required this.oldQuestionId,
      required this.newQuestionId,
      this.choicesJson,
      required this.correctChoiceIndex});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['old_question_id'] = Variable<int>(oldQuestionId);
    map['new_question_id'] = Variable<int>(newQuestionId);
    if (!nullToAbsent || choicesJson != null) {
      map['choices_json'] = Variable<String>(choicesJson);
    }
    map['correct_choice_index'] = Variable<int>(correctChoiceIndex);
    return map;
  }

  QuestionLinksCompanion toCompanion(bool nullToAbsent) {
    return QuestionLinksCompanion(
      oldQuestionId: Value(oldQuestionId),
      newQuestionId: Value(newQuestionId),
      choicesJson: choicesJson == null && nullToAbsent
          ? const Value.absent()
          : Value(choicesJson),
      correctChoiceIndex: Value(correctChoiceIndex),
    );
  }

  factory QuestionLink.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuestionLink(
      oldQuestionId: serializer.fromJson<int>(json['oldQuestionId']),
      newQuestionId: serializer.fromJson<int>(json['newQuestionId']),
      choicesJson: serializer.fromJson<String?>(json['choicesJson']),
      correctChoiceIndex: serializer.fromJson<int>(json['correctChoiceIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'oldQuestionId': serializer.toJson<int>(oldQuestionId),
      'newQuestionId': serializer.toJson<int>(newQuestionId),
      'choicesJson': serializer.toJson<String?>(choicesJson),
      'correctChoiceIndex': serializer.toJson<int>(correctChoiceIndex),
    };
  }

  QuestionLink copyWith(
          {int? oldQuestionId,
          int? newQuestionId,
          Value<String?> choicesJson = const Value.absent(),
          int? correctChoiceIndex}) =>
      QuestionLink(
        oldQuestionId: oldQuestionId ?? this.oldQuestionId,
        newQuestionId: newQuestionId ?? this.newQuestionId,
        choicesJson: choicesJson.present ? choicesJson.value : this.choicesJson,
        correctChoiceIndex: correctChoiceIndex ?? this.correctChoiceIndex,
      );
  QuestionLink copyWithCompanion(QuestionLinksCompanion data) {
    return QuestionLink(
      oldQuestionId: data.oldQuestionId.present
          ? data.oldQuestionId.value
          : this.oldQuestionId,
      newQuestionId: data.newQuestionId.present
          ? data.newQuestionId.value
          : this.newQuestionId,
      choicesJson:
          data.choicesJson.present ? data.choicesJson.value : this.choicesJson,
      correctChoiceIndex: data.correctChoiceIndex.present
          ? data.correctChoiceIndex.value
          : this.correctChoiceIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuestionLink(')
          ..write('oldQuestionId: $oldQuestionId, ')
          ..write('newQuestionId: $newQuestionId, ')
          ..write('choicesJson: $choicesJson, ')
          ..write('correctChoiceIndex: $correctChoiceIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      oldQuestionId, newQuestionId, choicesJson, correctChoiceIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionLink &&
          other.oldQuestionId == this.oldQuestionId &&
          other.newQuestionId == this.newQuestionId &&
          other.choicesJson == this.choicesJson &&
          other.correctChoiceIndex == this.correctChoiceIndex);
}

class QuestionLinksCompanion extends UpdateCompanion<QuestionLink> {
  final Value<int> oldQuestionId;
  final Value<int> newQuestionId;
  final Value<String?> choicesJson;
  final Value<int> correctChoiceIndex;
  const QuestionLinksCompanion({
    this.oldQuestionId = const Value.absent(),
    this.newQuestionId = const Value.absent(),
    this.choicesJson = const Value.absent(),
    this.correctChoiceIndex = const Value.absent(),
  });
  QuestionLinksCompanion.insert({
    this.oldQuestionId = const Value.absent(),
    required int newQuestionId,
    this.choicesJson = const Value.absent(),
    required int correctChoiceIndex,
  })  : newQuestionId = Value(newQuestionId),
        correctChoiceIndex = Value(correctChoiceIndex);
  static Insertable<QuestionLink> custom({
    Expression<int>? oldQuestionId,
    Expression<int>? newQuestionId,
    Expression<String>? choicesJson,
    Expression<int>? correctChoiceIndex,
  }) {
    return RawValuesInsertable({
      if (oldQuestionId != null) 'old_question_id': oldQuestionId,
      if (newQuestionId != null) 'new_question_id': newQuestionId,
      if (choicesJson != null) 'choices_json': choicesJson,
      if (correctChoiceIndex != null)
        'correct_choice_index': correctChoiceIndex,
    });
  }

  QuestionLinksCompanion copyWith(
      {Value<int>? oldQuestionId,
      Value<int>? newQuestionId,
      Value<String?>? choicesJson,
      Value<int>? correctChoiceIndex}) {
    return QuestionLinksCompanion(
      oldQuestionId: oldQuestionId ?? this.oldQuestionId,
      newQuestionId: newQuestionId ?? this.newQuestionId,
      choicesJson: choicesJson ?? this.choicesJson,
      correctChoiceIndex: correctChoiceIndex ?? this.correctChoiceIndex,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (oldQuestionId.present) {
      map['old_question_id'] = Variable<int>(oldQuestionId.value);
    }
    if (newQuestionId.present) {
      map['new_question_id'] = Variable<int>(newQuestionId.value);
    }
    if (choicesJson.present) {
      map['choices_json'] = Variable<String>(choicesJson.value);
    }
    if (correctChoiceIndex.present) {
      map['correct_choice_index'] = Variable<int>(correctChoiceIndex.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionLinksCompanion(')
          ..write('oldQuestionId: $oldQuestionId, ')
          ..write('newQuestionId: $newQuestionId, ')
          ..write('choicesJson: $choicesJson, ')
          ..write('correctChoiceIndex: $correctChoiceIndex')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $GradesTable grades = $GradesTable(this);
  late final $StreamsTable streams = $StreamsTable(this);
  late final $SubjectsTable subjects = $SubjectsTable(this);
  late final $ContentPacksTable contentPacks = $ContentPacksTable(this);
  late final $ChaptersTable chapters = $ChaptersTable(this);
  late final $TopicsTable topics = $TopicsTable(this);
  late final $QuestionsTable questions = $QuestionsTable(this);
  late final $QuestionTopicsTable questionTopics = $QuestionTopicsTable(this);
  late final $ExamsTable exams = $ExamsTable(this);
  late final $ExamQuestionsTable examQuestions = $ExamQuestionsTable(this);
  late final $ResourcesTable resources = $ResourcesTable(this);
  late final $AttemptsTable attempts = $AttemptsTable(this);
  late final $InstallIdentitiesTable installIdentities =
      $InstallIdentitiesTable(this);
  late final $PaymentRequestsTable paymentRequests =
      $PaymentRequestsTable(this);
  late final $EntitlementsTable entitlements = $EntitlementsTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $PackAccessTiersTable packAccessTiers =
      $PackAccessTiersTable(this);
  late final $AccountSessionsTable accountSessions =
      $AccountSessionsTable(this);
  late final $AccountEntitlementsTable accountEntitlements =
      $AccountEntitlementsTable(this);
  late final $DeviceKeysTable deviceKeys = $DeviceKeysTable(this);
  late final $ExamResultsTable examResults = $ExamResultsTable(this);
  late final $QuestionLinksTable questionLinks = $QuestionLinksTable(this);
  late final Index idxChaptersSubjectGrade = Index('idx_chapters_subject_grade',
      'CREATE INDEX idx_chapters_subject_grade ON chapters (subject_id, grade_id)');
  late final Index idxTopicsChapterId = Index('idx_topics_chapter_id',
      'CREATE INDEX idx_topics_chapter_id ON topics (chapter_id)');
  late final Index idxQuestionsSourcePack = Index('idx_questions_source_pack',
      'CREATE INDEX idx_questions_source_pack ON questions (source_pack_id)');
  late final Index idxQuestionTopicsTopic = Index('idx_question_topics_topic',
      'CREATE INDEX idx_question_topics_topic ON question_topics (topic_id)');
  late final Index idxExamsSubjectYear = Index('idx_exams_subject_year',
      'CREATE INDEX idx_exams_subject_year ON exams (subject_id, exam_year_ec)');
  late final Index idxExamQuestionsQuestion = Index(
      'idx_exam_questions_question',
      'CREATE INDEX idx_exam_questions_question ON exam_questions (question_id)');
  late final Index idxResourcesTopicId = Index('idx_resources_topic_id',
      'CREATE INDEX idx_resources_topic_id ON resources (topic_id)');
  late final Index idxAttemptsQuestionId = Index('idx_attempts_question_id',
      'CREATE INDEX idx_attempts_question_id ON attempts (question_id)');
  late final Index idxAttemptsAttemptedAt = Index('idx_attempts_attempted_at',
      'CREATE INDEX idx_attempts_attempted_at ON attempts (attempted_at)');
  late final Index idxAttemptsSubjectId = Index('idx_attempts_subject_id',
      'CREATE INDEX idx_attempts_subject_id ON attempts (subject_id)');
  late final Index idxAttemptsChapterId = Index('idx_attempts_chapter_id',
      'CREATE INDEX idx_attempts_chapter_id ON attempts (chapter_id)');
  late final Index idxAttemptsExamId = Index('idx_attempts_exam_id',
      'CREATE INDEX idx_attempts_exam_id ON attempts (exam_id)');
  late final Index idxEntitlementsInstall = Index('idx_entitlements_install',
      'CREATE INDEX idx_entitlements_install ON entitlements (install_id, stream_id)');
  late final Index idxPaymentRequestsInstall = Index(
      'idx_payment_requests_install',
      'CREATE INDEX idx_payment_requests_install ON payment_requests (install_id)');
  late final Index idxExamResultsExamId = Index('idx_exam_results_exam_id',
      'CREATE INDEX idx_exam_results_exam_id ON exam_results (exam_id)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        grades,
        streams,
        subjects,
        contentPacks,
        chapters,
        topics,
        questions,
        questionTopics,
        exams,
        examQuestions,
        resources,
        attempts,
        installIdentities,
        paymentRequests,
        entitlements,
        settings,
        packAccessTiers,
        accountSessions,
        accountEntitlements,
        deviceKeys,
        examResults,
        questionLinks,
        idxChaptersSubjectGrade,
        idxTopicsChapterId,
        idxQuestionsSourcePack,
        idxQuestionTopicsTopic,
        idxExamsSubjectYear,
        idxExamQuestionsQuestion,
        idxResourcesTopicId,
        idxAttemptsQuestionId,
        idxAttemptsAttemptedAt,
        idxAttemptsSubjectId,
        idxAttemptsChapterId,
        idxAttemptsExamId,
        idxEntitlementsInstall,
        idxPaymentRequestsInstall,
        idxExamResultsExamId
      ];
}

typedef $$GradesTableCreateCompanionBuilder = GradesCompanion Function({
  Value<int> id,
  required int level,
});
typedef $$GradesTableUpdateCompanionBuilder = GradesCompanion Function({
  Value<int> id,
  Value<int> level,
});

final class $$GradesTableReferences
    extends BaseReferences<_$AppDatabase, $GradesTable, Grade> {
  $$GradesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ChaptersTable, List<Chapter>> _chaptersRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.chapters,
          aliasName: 'grades__id__chapters__grade_id');

  $$ChaptersTableProcessedTableManager get chaptersRefs {
    final manager = $$ChaptersTableTableManager($_db, $_db.chapters)
        .filter((f) => f.gradeId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_chaptersRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$GradesTableFilterComposer
    extends Composer<_$AppDatabase, $GradesTable> {
  $$GradesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get level => $composableBuilder(
      column: $table.level, builder: (column) => ColumnFilters(column));

  Expression<bool> chaptersRefs(
      Expression<bool> Function($$ChaptersTableFilterComposer f) f) {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.gradeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableFilterComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$GradesTableOrderingComposer
    extends Composer<_$AppDatabase, $GradesTable> {
  $$GradesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get level => $composableBuilder(
      column: $table.level, builder: (column) => ColumnOrderings(column));
}

class $$GradesTableAnnotationComposer
    extends Composer<_$AppDatabase, $GradesTable> {
  $$GradesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  Expression<T> chaptersRefs<T extends Object>(
      Expression<T> Function($$ChaptersTableAnnotationComposer a) f) {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.gradeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableAnnotationComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$GradesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GradesTable,
    Grade,
    $$GradesTableFilterComposer,
    $$GradesTableOrderingComposer,
    $$GradesTableAnnotationComposer,
    $$GradesTableCreateCompanionBuilder,
    $$GradesTableUpdateCompanionBuilder,
    (Grade, $$GradesTableReferences),
    Grade,
    PrefetchHooks Function({bool chaptersRefs})> {
  $$GradesTableTableManager(_$AppDatabase db, $GradesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GradesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GradesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GradesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> level = const Value.absent(),
          }) =>
              GradesCompanion(
            id: id,
            level: level,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int level,
          }) =>
              GradesCompanion.insert(
            id: id,
            level: level,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$GradesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({chaptersRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (chaptersRefs) db.chapters],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (chaptersRefs)
                    await $_getPrefetchedData<Grade, $GradesTable, Chapter>(
                        currentTable: table,
                        referencedTable:
                            $$GradesTableReferences._chaptersRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$GradesTableReferences(db, table, p0).chaptersRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.gradeId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$GradesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GradesTable,
    Grade,
    $$GradesTableFilterComposer,
    $$GradesTableOrderingComposer,
    $$GradesTableAnnotationComposer,
    $$GradesTableCreateCompanionBuilder,
    $$GradesTableUpdateCompanionBuilder,
    (Grade, $$GradesTableReferences),
    Grade,
    PrefetchHooks Function({bool chaptersRefs})>;
typedef $$StreamsTableCreateCompanionBuilder = StreamsCompanion Function({
  Value<int> id,
  required String slug,
});
typedef $$StreamsTableUpdateCompanionBuilder = StreamsCompanion Function({
  Value<int> id,
  Value<String> slug,
});

final class $$StreamsTableReferences
    extends BaseReferences<_$AppDatabase, $StreamsTable, Stream> {
  $$StreamsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SubjectsTable, List<Subject>> _subjectsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.subjects,
          aliasName: 'streams__id__subjects__stream_id');

  $$SubjectsTableProcessedTableManager get subjectsRefs {
    final manager = $$SubjectsTableTableManager($_db, $_db.subjects)
        .filter((f) => f.streamId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_subjectsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$PaymentRequestsTable, List<PaymentRequest>>
      _paymentRequestsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.paymentRequests,
              aliasName: 'streams__id__payment_requests__stream_id');

  $$PaymentRequestsTableProcessedTableManager get paymentRequestsRefs {
    final manager =
        $$PaymentRequestsTableTableManager($_db, $_db.paymentRequests)
            .filter((f) => f.streamId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_paymentRequestsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$EntitlementsTable, List<Entitlement>>
      _entitlementsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.entitlements,
              aliasName: 'streams__id__entitlements__stream_id');

  $$EntitlementsTableProcessedTableManager get entitlementsRefs {
    final manager = $$EntitlementsTableTableManager($_db, $_db.entitlements)
        .filter((f) => f.streamId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_entitlementsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$StreamsTableFilterComposer
    extends Composer<_$AppDatabase, $StreamsTable> {
  $$StreamsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get slug => $composableBuilder(
      column: $table.slug, builder: (column) => ColumnFilters(column));

  Expression<bool> subjectsRefs(
      Expression<bool> Function($$SubjectsTableFilterComposer f) f) {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableFilterComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> paymentRequestsRefs(
      Expression<bool> Function($$PaymentRequestsTableFilterComposer f) f) {
    final $$PaymentRequestsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableFilterComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> entitlementsRefs(
      Expression<bool> Function($$EntitlementsTableFilterComposer f) f) {
    final $$EntitlementsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableFilterComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$StreamsTableOrderingComposer
    extends Composer<_$AppDatabase, $StreamsTable> {
  $$StreamsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get slug => $composableBuilder(
      column: $table.slug, builder: (column) => ColumnOrderings(column));
}

class $$StreamsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StreamsTable> {
  $$StreamsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get slug =>
      $composableBuilder(column: $table.slug, builder: (column) => column);

  Expression<T> subjectsRefs<T extends Object>(
      Expression<T> Function($$SubjectsTableAnnotationComposer a) f) {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableAnnotationComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> paymentRequestsRefs<T extends Object>(
      Expression<T> Function($$PaymentRequestsTableAnnotationComposer a) f) {
    final $$PaymentRequestsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableAnnotationComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> entitlementsRefs<T extends Object>(
      Expression<T> Function($$EntitlementsTableAnnotationComposer a) f) {
    final $$EntitlementsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.streamId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableAnnotationComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$StreamsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $StreamsTable,
    Stream,
    $$StreamsTableFilterComposer,
    $$StreamsTableOrderingComposer,
    $$StreamsTableAnnotationComposer,
    $$StreamsTableCreateCompanionBuilder,
    $$StreamsTableUpdateCompanionBuilder,
    (Stream, $$StreamsTableReferences),
    Stream,
    PrefetchHooks Function(
        {bool subjectsRefs, bool paymentRequestsRefs, bool entitlementsRefs})> {
  $$StreamsTableTableManager(_$AppDatabase db, $StreamsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StreamsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StreamsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StreamsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> slug = const Value.absent(),
          }) =>
              StreamsCompanion(
            id: id,
            slug: slug,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String slug,
          }) =>
              StreamsCompanion.insert(
            id: id,
            slug: slug,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$StreamsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {subjectsRefs = false,
              paymentRequestsRefs = false,
              entitlementsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (subjectsRefs) db.subjects,
                if (paymentRequestsRefs) db.paymentRequests,
                if (entitlementsRefs) db.entitlements
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (subjectsRefs)
                    await $_getPrefetchedData<Stream, $StreamsTable, Subject>(
                        currentTable: table,
                        referencedTable:
                            $$StreamsTableReferences._subjectsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StreamsTableReferences(db, table, p0)
                                .subjectsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.streamId == item.id),
                        typedResults: items),
                  if (paymentRequestsRefs)
                    await $_getPrefetchedData<Stream, $StreamsTable,
                            PaymentRequest>(
                        currentTable: table,
                        referencedTable: $$StreamsTableReferences
                            ._paymentRequestsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StreamsTableReferences(db, table, p0)
                                .paymentRequestsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.streamId == item.id),
                        typedResults: items),
                  if (entitlementsRefs)
                    await $_getPrefetchedData<Stream, $StreamsTable,
                            Entitlement>(
                        currentTable: table,
                        referencedTable:
                            $$StreamsTableReferences._entitlementsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$StreamsTableReferences(db, table, p0)
                                .entitlementsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.streamId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$StreamsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $StreamsTable,
    Stream,
    $$StreamsTableFilterComposer,
    $$StreamsTableOrderingComposer,
    $$StreamsTableAnnotationComposer,
    $$StreamsTableCreateCompanionBuilder,
    $$StreamsTableUpdateCompanionBuilder,
    (Stream, $$StreamsTableReferences),
    Stream,
    PrefetchHooks Function(
        {bool subjectsRefs, bool paymentRequestsRefs, bool entitlementsRefs})>;
typedef $$SubjectsTableCreateCompanionBuilder = SubjectsCompanion Function({
  Value<int> id,
  required int streamId,
  required String slug,
  required String title,
});
typedef $$SubjectsTableUpdateCompanionBuilder = SubjectsCompanion Function({
  Value<int> id,
  Value<int> streamId,
  Value<String> slug,
  Value<String> title,
});

final class $$SubjectsTableReferences
    extends BaseReferences<_$AppDatabase, $SubjectsTable, Subject> {
  $$SubjectsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $StreamsTable _streamIdTable(_$AppDatabase db) =>
      db.streams.createAlias('subjects__stream_id__streams__id');

  $$StreamsTableProcessedTableManager get streamId {
    final $_column = $_itemColumn<int>('stream_id')!;

    final manager = $$StreamsTableTableManager($_db, $_db.streams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_streamIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$ContentPacksTable, List<ContentPack>>
      _contentPacksRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.contentPacks,
              aliasName: 'subjects__id__content_packs__subject_id');

  $$ContentPacksTableProcessedTableManager get contentPacksRefs {
    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_contentPacksRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ChaptersTable, List<Chapter>> _chaptersRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.chapters,
          aliasName: 'subjects__id__chapters__subject_id');

  $$ChaptersTableProcessedTableManager get chaptersRefs {
    final manager = $$ChaptersTableTableManager($_db, $_db.chapters)
        .filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_chaptersRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ExamsTable, List<Exam>> _examsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.exams,
          aliasName: 'subjects__id__exams__subject_id');

  $$ExamsTableProcessedTableManager get examsRefs {
    final manager = $$ExamsTableTableManager($_db, $_db.exams)
        .filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_examsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AttemptsTable, List<Attempt>> _attemptsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.attempts,
          aliasName: 'subjects__id__attempts__subject_id');

  $$AttemptsTableProcessedTableManager get attemptsRefs {
    final manager = $$AttemptsTableTableManager($_db, $_db.attempts)
        .filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_attemptsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$SubjectsTableFilterComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get slug => $composableBuilder(
      column: $table.slug, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  $$StreamsTableFilterComposer get streamId {
    final $$StreamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableFilterComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> contentPacksRefs(
      Expression<bool> Function($$ContentPacksTableFilterComposer f) f) {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> chaptersRefs(
      Expression<bool> Function($$ChaptersTableFilterComposer f) f) {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableFilterComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> examsRefs(
      Expression<bool> Function($$ExamsTableFilterComposer f) f) {
    final $$ExamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableFilterComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> attemptsRefs(
      Expression<bool> Function($$AttemptsTableFilterComposer f) f) {
    final $$AttemptsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableFilterComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SubjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get slug => $composableBuilder(
      column: $table.slug, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  $$StreamsTableOrderingComposer get streamId {
    final $$StreamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableOrderingComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SubjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get slug =>
      $composableBuilder(column: $table.slug, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  $$StreamsTableAnnotationComposer get streamId {
    final $$StreamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableAnnotationComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> contentPacksRefs<T extends Object>(
      Expression<T> Function($$ContentPacksTableAnnotationComposer a) f) {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> chaptersRefs<T extends Object>(
      Expression<T> Function($$ChaptersTableAnnotationComposer a) f) {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableAnnotationComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> examsRefs<T extends Object>(
      Expression<T> Function($$ExamsTableAnnotationComposer a) f) {
    final $$ExamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableAnnotationComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> attemptsRefs<T extends Object>(
      Expression<T> Function($$AttemptsTableAnnotationComposer a) f) {
    final $$AttemptsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.subjectId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableAnnotationComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SubjectsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SubjectsTable,
    Subject,
    $$SubjectsTableFilterComposer,
    $$SubjectsTableOrderingComposer,
    $$SubjectsTableAnnotationComposer,
    $$SubjectsTableCreateCompanionBuilder,
    $$SubjectsTableUpdateCompanionBuilder,
    (Subject, $$SubjectsTableReferences),
    Subject,
    PrefetchHooks Function(
        {bool streamId,
        bool contentPacksRefs,
        bool chaptersRefs,
        bool examsRefs,
        bool attemptsRefs})> {
  $$SubjectsTableTableManager(_$AppDatabase db, $SubjectsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> streamId = const Value.absent(),
            Value<String> slug = const Value.absent(),
            Value<String> title = const Value.absent(),
          }) =>
              SubjectsCompanion(
            id: id,
            streamId: streamId,
            slug: slug,
            title: title,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int streamId,
            required String slug,
            required String title,
          }) =>
              SubjectsCompanion.insert(
            id: id,
            streamId: streamId,
            slug: slug,
            title: title,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$SubjectsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {streamId = false,
              contentPacksRefs = false,
              chaptersRefs = false,
              examsRefs = false,
              attemptsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (contentPacksRefs) db.contentPacks,
                if (chaptersRefs) db.chapters,
                if (examsRefs) db.exams,
                if (attemptsRefs) db.attempts
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (streamId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.streamId,
                    referencedTable:
                        $$SubjectsTableReferences._streamIdTable(db),
                    referencedColumn:
                        $$SubjectsTableReferences._streamIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (contentPacksRefs)
                    await $_getPrefetchedData<Subject, $SubjectsTable,
                            ContentPack>(
                        currentTable: table,
                        referencedTable: $$SubjectsTableReferences
                            ._contentPacksRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SubjectsTableReferences(db, table, p0)
                                .contentPacksRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.subjectId == item.id),
                        typedResults: items),
                  if (chaptersRefs)
                    await $_getPrefetchedData<Subject, $SubjectsTable, Chapter>(
                        currentTable: table,
                        referencedTable:
                            $$SubjectsTableReferences._chaptersRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SubjectsTableReferences(db, table, p0)
                                .chaptersRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.subjectId == item.id),
                        typedResults: items),
                  if (examsRefs)
                    await $_getPrefetchedData<Subject, $SubjectsTable, Exam>(
                        currentTable: table,
                        referencedTable:
                            $$SubjectsTableReferences._examsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SubjectsTableReferences(db, table, p0).examsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.subjectId == item.id),
                        typedResults: items),
                  if (attemptsRefs)
                    await $_getPrefetchedData<Subject, $SubjectsTable, Attempt>(
                        currentTable: table,
                        referencedTable:
                            $$SubjectsTableReferences._attemptsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SubjectsTableReferences(db, table, p0)
                                .attemptsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.subjectId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$SubjectsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SubjectsTable,
    Subject,
    $$SubjectsTableFilterComposer,
    $$SubjectsTableOrderingComposer,
    $$SubjectsTableAnnotationComposer,
    $$SubjectsTableCreateCompanionBuilder,
    $$SubjectsTableUpdateCompanionBuilder,
    (Subject, $$SubjectsTableReferences),
    Subject,
    PrefetchHooks Function(
        {bool streamId,
        bool contentPacksRefs,
        bool chaptersRefs,
        bool examsRefs,
        bool attemptsRefs})>;
typedef $$ContentPacksTableCreateCompanionBuilder = ContentPacksCompanion
    Function({
  required String id,
  required String packKey,
  required int subjectId,
  required String packVersion,
  required String schemaVersion,
  required String generatedAt,
  required String checksum,
  required String minimumAppVersion,
  required String importedAt,
  Value<int> rowid,
});
typedef $$ContentPacksTableUpdateCompanionBuilder = ContentPacksCompanion
    Function({
  Value<String> id,
  Value<String> packKey,
  Value<int> subjectId,
  Value<String> packVersion,
  Value<String> schemaVersion,
  Value<String> generatedAt,
  Value<String> checksum,
  Value<String> minimumAppVersion,
  Value<String> importedAt,
  Value<int> rowid,
});

final class $$ContentPacksTableReferences
    extends BaseReferences<_$AppDatabase, $ContentPacksTable, ContentPack> {
  $$ContentPacksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('content_packs__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager get subjectId {
    final $_column = $_itemColumn<int>('subject_id')!;

    final manager = $$SubjectsTableTableManager($_db, $_db.subjects)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$ChaptersTable, List<Chapter>> _chaptersRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.chapters,
          aliasName: 'content_packs__id__chapters__source_pack_id');

  $$ChaptersTableProcessedTableManager get chaptersRefs {
    final manager = $$ChaptersTableTableManager($_db, $_db.chapters).filter(
        (f) => f.sourcePackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chaptersRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TopicsTable, List<Topic>> _topicsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.topics,
          aliasName: 'content_packs__id__topics__source_pack_id');

  $$TopicsTableProcessedTableManager get topicsRefs {
    final manager = $$TopicsTableTableManager($_db, $_db.topics).filter(
        (f) => f.sourcePackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_topicsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$QuestionsTable, List<Question>>
      _questionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.questions,
              aliasName: 'content_packs__id__questions__source_pack_id');

  $$QuestionsTableProcessedTableManager get questionsRefs {
    final manager = $$QuestionsTableTableManager($_db, $_db.questions).filter(
        (f) => f.sourcePackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_questionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ExamsTable, List<Exam>> _examsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.exams,
          aliasName: 'content_packs__id__exams__source_pack_id');

  $$ExamsTableProcessedTableManager get examsRefs {
    final manager = $$ExamsTableTableManager($_db, $_db.exams).filter(
        (f) => f.sourcePackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_examsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ResourcesTable, List<Resource>>
      _resourcesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.resources,
              aliasName: 'content_packs__id__resources__source_pack_id');

  $$ResourcesTableProcessedTableManager get resourcesRefs {
    final manager = $$ResourcesTableTableManager($_db, $_db.resources).filter(
        (f) => f.sourcePackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_resourcesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ContentPacksTableFilterComposer
    extends Composer<_$AppDatabase, $ContentPacksTable> {
  $$ContentPacksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packKey => $composableBuilder(
      column: $table.packKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packVersion => $composableBuilder(
      column: $table.packVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get schemaVersion => $composableBuilder(
      column: $table.schemaVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get generatedAt => $composableBuilder(
      column: $table.generatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get checksum => $composableBuilder(
      column: $table.checksum, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get minimumAppVersion => $composableBuilder(
      column: $table.minimumAppVersion,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => ColumnFilters(column));

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableFilterComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> chaptersRefs(
      Expression<bool> Function($$ChaptersTableFilterComposer f) f) {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableFilterComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> topicsRefs(
      Expression<bool> Function($$TopicsTableFilterComposer f) f) {
    final $$TopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableFilterComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> questionsRefs(
      Expression<bool> Function($$QuestionsTableFilterComposer f) f) {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> examsRefs(
      Expression<bool> Function($$ExamsTableFilterComposer f) f) {
    final $$ExamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableFilterComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> resourcesRefs(
      Expression<bool> Function($$ResourcesTableFilterComposer f) f) {
    final $$ResourcesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.resources,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ResourcesTableFilterComposer(
              $db: $db,
              $table: $db.resources,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ContentPacksTableOrderingComposer
    extends Composer<_$AppDatabase, $ContentPacksTable> {
  $$ContentPacksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packKey => $composableBuilder(
      column: $table.packKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packVersion => $composableBuilder(
      column: $table.packVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get schemaVersion => $composableBuilder(
      column: $table.schemaVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get generatedAt => $composableBuilder(
      column: $table.generatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get checksum => $composableBuilder(
      column: $table.checksum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get minimumAppVersion => $composableBuilder(
      column: $table.minimumAppVersion,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => ColumnOrderings(column));

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableOrderingComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ContentPacksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ContentPacksTable> {
  $$ContentPacksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packKey =>
      $composableBuilder(column: $table.packKey, builder: (column) => column);

  GeneratedColumn<String> get packVersion => $composableBuilder(
      column: $table.packVersion, builder: (column) => column);

  GeneratedColumn<String> get schemaVersion => $composableBuilder(
      column: $table.schemaVersion, builder: (column) => column);

  GeneratedColumn<String> get generatedAt => $composableBuilder(
      column: $table.generatedAt, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<String> get minimumAppVersion => $composableBuilder(
      column: $table.minimumAppVersion, builder: (column) => column);

  GeneratedColumn<String> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => column);

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableAnnotationComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> chaptersRefs<T extends Object>(
      Expression<T> Function($$ChaptersTableAnnotationComposer a) f) {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableAnnotationComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> topicsRefs<T extends Object>(
      Expression<T> Function($$TopicsTableAnnotationComposer a) f) {
    final $$TopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> questionsRefs<T extends Object>(
      Expression<T> Function($$QuestionsTableAnnotationComposer a) f) {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> examsRefs<T extends Object>(
      Expression<T> Function($$ExamsTableAnnotationComposer a) f) {
    final $$ExamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableAnnotationComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> resourcesRefs<T extends Object>(
      Expression<T> Function($$ResourcesTableAnnotationComposer a) f) {
    final $$ResourcesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.resources,
        getReferencedColumn: (t) => t.sourcePackId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ResourcesTableAnnotationComposer(
              $db: $db,
              $table: $db.resources,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ContentPacksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ContentPacksTable,
    ContentPack,
    $$ContentPacksTableFilterComposer,
    $$ContentPacksTableOrderingComposer,
    $$ContentPacksTableAnnotationComposer,
    $$ContentPacksTableCreateCompanionBuilder,
    $$ContentPacksTableUpdateCompanionBuilder,
    (ContentPack, $$ContentPacksTableReferences),
    ContentPack,
    PrefetchHooks Function(
        {bool subjectId,
        bool chaptersRefs,
        bool topicsRefs,
        bool questionsRefs,
        bool examsRefs,
        bool resourcesRefs})> {
  $$ContentPacksTableTableManager(_$AppDatabase db, $ContentPacksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ContentPacksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ContentPacksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ContentPacksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> packKey = const Value.absent(),
            Value<int> subjectId = const Value.absent(),
            Value<String> packVersion = const Value.absent(),
            Value<String> schemaVersion = const Value.absent(),
            Value<String> generatedAt = const Value.absent(),
            Value<String> checksum = const Value.absent(),
            Value<String> minimumAppVersion = const Value.absent(),
            Value<String> importedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ContentPacksCompanion(
            id: id,
            packKey: packKey,
            subjectId: subjectId,
            packVersion: packVersion,
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            checksum: checksum,
            minimumAppVersion: minimumAppVersion,
            importedAt: importedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String packKey,
            required int subjectId,
            required String packVersion,
            required String schemaVersion,
            required String generatedAt,
            required String checksum,
            required String minimumAppVersion,
            required String importedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              ContentPacksCompanion.insert(
            id: id,
            packKey: packKey,
            subjectId: subjectId,
            packVersion: packVersion,
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            checksum: checksum,
            minimumAppVersion: minimumAppVersion,
            importedAt: importedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$ContentPacksTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {subjectId = false,
              chaptersRefs = false,
              topicsRefs = false,
              questionsRefs = false,
              examsRefs = false,
              resourcesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (chaptersRefs) db.chapters,
                if (topicsRefs) db.topics,
                if (questionsRefs) db.questions,
                if (examsRefs) db.exams,
                if (resourcesRefs) db.resources
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (subjectId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.subjectId,
                    referencedTable:
                        $$ContentPacksTableReferences._subjectIdTable(db),
                    referencedColumn:
                        $$ContentPacksTableReferences._subjectIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (chaptersRefs)
                    await $_getPrefetchedData<ContentPack, $ContentPacksTable,
                            Chapter>(
                        currentTable: table,
                        referencedTable: $$ContentPacksTableReferences
                            ._chaptersRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ContentPacksTableReferences(db, table, p0)
                                .chaptersRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourcePackId == item.id),
                        typedResults: items),
                  if (topicsRefs)
                    await $_getPrefetchedData<ContentPack, $ContentPacksTable,
                            Topic>(
                        currentTable: table,
                        referencedTable:
                            $$ContentPacksTableReferences._topicsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ContentPacksTableReferences(db, table, p0)
                                .topicsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourcePackId == item.id),
                        typedResults: items),
                  if (questionsRefs)
                    await $_getPrefetchedData<ContentPack, $ContentPacksTable,
                            Question>(
                        currentTable: table,
                        referencedTable: $$ContentPacksTableReferences
                            ._questionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ContentPacksTableReferences(db, table, p0)
                                .questionsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourcePackId == item.id),
                        typedResults: items),
                  if (examsRefs)
                    await $_getPrefetchedData<ContentPack, $ContentPacksTable,
                            Exam>(
                        currentTable: table,
                        referencedTable:
                            $$ContentPacksTableReferences._examsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ContentPacksTableReferences(db, table, p0)
                                .examsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourcePackId == item.id),
                        typedResults: items),
                  if (resourcesRefs)
                    await $_getPrefetchedData<ContentPack, $ContentPacksTable,
                            Resource>(
                        currentTable: table,
                        referencedTable: $$ContentPacksTableReferences
                            ._resourcesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ContentPacksTableReferences(db, table, p0)
                                .resourcesRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourcePackId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$ContentPacksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ContentPacksTable,
    ContentPack,
    $$ContentPacksTableFilterComposer,
    $$ContentPacksTableOrderingComposer,
    $$ContentPacksTableAnnotationComposer,
    $$ContentPacksTableCreateCompanionBuilder,
    $$ContentPacksTableUpdateCompanionBuilder,
    (ContentPack, $$ContentPacksTableReferences),
    ContentPack,
    PrefetchHooks Function(
        {bool subjectId,
        bool chaptersRefs,
        bool topicsRefs,
        bool questionsRefs,
        bool examsRefs,
        bool resourcesRefs})>;
typedef $$ChaptersTableCreateCompanionBuilder = ChaptersCompanion Function({
  Value<int> id,
  required int subjectId,
  required int gradeId,
  required String sourcePackId,
  required String packLocalId,
  required String title,
  required int orderIndex,
});
typedef $$ChaptersTableUpdateCompanionBuilder = ChaptersCompanion Function({
  Value<int> id,
  Value<int> subjectId,
  Value<int> gradeId,
  Value<String> sourcePackId,
  Value<String> packLocalId,
  Value<String> title,
  Value<int> orderIndex,
});

final class $$ChaptersTableReferences
    extends BaseReferences<_$AppDatabase, $ChaptersTable, Chapter> {
  $$ChaptersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('chapters__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager get subjectId {
    final $_column = $_itemColumn<int>('subject_id')!;

    final manager = $$SubjectsTableTableManager($_db, $_db.subjects)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $GradesTable _gradeIdTable(_$AppDatabase db) =>
      db.grades.createAlias('chapters__grade_id__grades__id');

  $$GradesTableProcessedTableManager get gradeId {
    final $_column = $_itemColumn<int>('grade_id')!;

    final manager = $$GradesTableTableManager($_db, $_db.grades)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_gradeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $ContentPacksTable _sourcePackIdTable(_$AppDatabase db) =>
      db.contentPacks
          .createAlias('chapters__source_pack_id__content_packs__id');

  $$ContentPacksTableProcessedTableManager get sourcePackId {
    final $_column = $_itemColumn<String>('source_pack_id')!;

    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourcePackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$TopicsTable, List<Topic>> _topicsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.topics,
          aliasName: 'chapters__id__topics__chapter_id');

  $$TopicsTableProcessedTableManager get topicsRefs {
    final manager = $$TopicsTableTableManager($_db, $_db.topics)
        .filter((f) => f.chapterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_topicsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AttemptsTable, List<Attempt>> _attemptsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.attempts,
          aliasName: 'chapters__id__attempts__chapter_id');

  $$AttemptsTableProcessedTableManager get attemptsRefs {
    final manager = $$AttemptsTableTableManager($_db, $_db.attempts)
        .filter((f) => f.chapterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_attemptsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ChaptersTableFilterComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnFilters(column));

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableFilterComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$GradesTableFilterComposer get gradeId {
    final $$GradesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.gradeId,
        referencedTable: $db.grades,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GradesTableFilterComposer(
              $db: $db,
              $table: $db.grades,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableFilterComposer get sourcePackId {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> topicsRefs(
      Expression<bool> Function($$TopicsTableFilterComposer f) f) {
    final $$TopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.chapterId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableFilterComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> attemptsRefs(
      Expression<bool> Function($$AttemptsTableFilterComposer f) f) {
    final $$AttemptsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.chapterId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableFilterComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ChaptersTableOrderingComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnOrderings(column));

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableOrderingComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$GradesTableOrderingComposer get gradeId {
    final $$GradesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.gradeId,
        referencedTable: $db.grades,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GradesTableOrderingComposer(
              $db: $db,
              $table: $db.grades,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableOrderingComposer get sourcePackId {
    final $$ContentPacksTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableOrderingComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ChaptersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => column);

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableAnnotationComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$GradesTableAnnotationComposer get gradeId {
    final $$GradesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.gradeId,
        referencedTable: $db.grades,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GradesTableAnnotationComposer(
              $db: $db,
              $table: $db.grades,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableAnnotationComposer get sourcePackId {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> topicsRefs<T extends Object>(
      Expression<T> Function($$TopicsTableAnnotationComposer a) f) {
    final $$TopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.chapterId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> attemptsRefs<T extends Object>(
      Expression<T> Function($$AttemptsTableAnnotationComposer a) f) {
    final $$AttemptsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.chapterId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableAnnotationComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ChaptersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ChaptersTable,
    Chapter,
    $$ChaptersTableFilterComposer,
    $$ChaptersTableOrderingComposer,
    $$ChaptersTableAnnotationComposer,
    $$ChaptersTableCreateCompanionBuilder,
    $$ChaptersTableUpdateCompanionBuilder,
    (Chapter, $$ChaptersTableReferences),
    Chapter,
    PrefetchHooks Function(
        {bool subjectId,
        bool gradeId,
        bool sourcePackId,
        bool topicsRefs,
        bool attemptsRefs})> {
  $$ChaptersTableTableManager(_$AppDatabase db, $ChaptersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChaptersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChaptersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChaptersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> subjectId = const Value.absent(),
            Value<int> gradeId = const Value.absent(),
            Value<String> sourcePackId = const Value.absent(),
            Value<String> packLocalId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<int> orderIndex = const Value.absent(),
          }) =>
              ChaptersCompanion(
            id: id,
            subjectId: subjectId,
            gradeId: gradeId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            title: title,
            orderIndex: orderIndex,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int subjectId,
            required int gradeId,
            required String sourcePackId,
            required String packLocalId,
            required String title,
            required int orderIndex,
          }) =>
              ChaptersCompanion.insert(
            id: id,
            subjectId: subjectId,
            gradeId: gradeId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            title: title,
            orderIndex: orderIndex,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$ChaptersTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {subjectId = false,
              gradeId = false,
              sourcePackId = false,
              topicsRefs = false,
              attemptsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (topicsRefs) db.topics,
                if (attemptsRefs) db.attempts
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (subjectId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.subjectId,
                    referencedTable:
                        $$ChaptersTableReferences._subjectIdTable(db),
                    referencedColumn:
                        $$ChaptersTableReferences._subjectIdTable(db).id,
                  ) as T;
                }
                if (gradeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.gradeId,
                    referencedTable:
                        $$ChaptersTableReferences._gradeIdTable(db),
                    referencedColumn:
                        $$ChaptersTableReferences._gradeIdTable(db).id,
                  ) as T;
                }
                if (sourcePackId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePackId,
                    referencedTable:
                        $$ChaptersTableReferences._sourcePackIdTable(db),
                    referencedColumn:
                        $$ChaptersTableReferences._sourcePackIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (topicsRefs)
                    await $_getPrefetchedData<Chapter, $ChaptersTable, Topic>(
                        currentTable: table,
                        referencedTable:
                            $$ChaptersTableReferences._topicsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ChaptersTableReferences(db, table, p0).topicsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.chapterId == item.id),
                        typedResults: items),
                  if (attemptsRefs)
                    await $_getPrefetchedData<Chapter, $ChaptersTable, Attempt>(
                        currentTable: table,
                        referencedTable:
                            $$ChaptersTableReferences._attemptsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ChaptersTableReferences(db, table, p0)
                                .attemptsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.chapterId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$ChaptersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ChaptersTable,
    Chapter,
    $$ChaptersTableFilterComposer,
    $$ChaptersTableOrderingComposer,
    $$ChaptersTableAnnotationComposer,
    $$ChaptersTableCreateCompanionBuilder,
    $$ChaptersTableUpdateCompanionBuilder,
    (Chapter, $$ChaptersTableReferences),
    Chapter,
    PrefetchHooks Function(
        {bool subjectId,
        bool gradeId,
        bool sourcePackId,
        bool topicsRefs,
        bool attemptsRefs})>;
typedef $$TopicsTableCreateCompanionBuilder = TopicsCompanion Function({
  Value<int> id,
  required int chapterId,
  required String sourcePackId,
  required String packLocalId,
  required String title,
  required int orderIndex,
});
typedef $$TopicsTableUpdateCompanionBuilder = TopicsCompanion Function({
  Value<int> id,
  Value<int> chapterId,
  Value<String> sourcePackId,
  Value<String> packLocalId,
  Value<String> title,
  Value<int> orderIndex,
});

final class $$TopicsTableReferences
    extends BaseReferences<_$AppDatabase, $TopicsTable, Topic> {
  $$TopicsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChaptersTable _chapterIdTable(_$AppDatabase db) =>
      db.chapters.createAlias('topics__chapter_id__chapters__id');

  $$ChaptersTableProcessedTableManager get chapterId {
    final $_column = $_itemColumn<int>('chapter_id')!;

    final manager = $$ChaptersTableTableManager($_db, $_db.chapters)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chapterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $ContentPacksTable _sourcePackIdTable(_$AppDatabase db) =>
      db.contentPacks.createAlias('topics__source_pack_id__content_packs__id');

  $$ContentPacksTableProcessedTableManager get sourcePackId {
    final $_column = $_itemColumn<String>('source_pack_id')!;

    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourcePackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$QuestionTopicsTable, List<QuestionTopic>>
      _questionTopicsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.questionTopics,
              aliasName: 'topics__id__question_topics__topic_id');

  $$QuestionTopicsTableProcessedTableManager get questionTopicsRefs {
    final manager = $$QuestionTopicsTableTableManager($_db, $_db.questionTopics)
        .filter((f) => f.topicId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_questionTopicsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ResourcesTable, List<Resource>>
      _resourcesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.resources,
              aliasName: 'topics__id__resources__topic_id');

  $$ResourcesTableProcessedTableManager get resourcesRefs {
    final manager = $$ResourcesTableTableManager($_db, $_db.resources)
        .filter((f) => f.topicId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_resourcesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$TopicsTableFilterComposer
    extends Composer<_$AppDatabase, $TopicsTable> {
  $$TopicsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnFilters(column));

  $$ChaptersTableFilterComposer get chapterId {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableFilterComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableFilterComposer get sourcePackId {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> questionTopicsRefs(
      Expression<bool> Function($$QuestionTopicsTableFilterComposer f) f) {
    final $$QuestionTopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questionTopics,
        getReferencedColumn: (t) => t.topicId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionTopicsTableFilterComposer(
              $db: $db,
              $table: $db.questionTopics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> resourcesRefs(
      Expression<bool> Function($$ResourcesTableFilterComposer f) f) {
    final $$ResourcesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.resources,
        getReferencedColumn: (t) => t.topicId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ResourcesTableFilterComposer(
              $db: $db,
              $table: $db.resources,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TopicsTableOrderingComposer
    extends Composer<_$AppDatabase, $TopicsTable> {
  $$TopicsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnOrderings(column));

  $$ChaptersTableOrderingComposer get chapterId {
    final $$ChaptersTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableOrderingComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableOrderingComposer get sourcePackId {
    final $$ContentPacksTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableOrderingComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TopicsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TopicsTable> {
  $$TopicsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => column);

  $$ChaptersTableAnnotationComposer get chapterId {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableAnnotationComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableAnnotationComposer get sourcePackId {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> questionTopicsRefs<T extends Object>(
      Expression<T> Function($$QuestionTopicsTableAnnotationComposer a) f) {
    final $$QuestionTopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questionTopics,
        getReferencedColumn: (t) => t.topicId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionTopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.questionTopics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> resourcesRefs<T extends Object>(
      Expression<T> Function($$ResourcesTableAnnotationComposer a) f) {
    final $$ResourcesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.resources,
        getReferencedColumn: (t) => t.topicId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ResourcesTableAnnotationComposer(
              $db: $db,
              $table: $db.resources,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TopicsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TopicsTable,
    Topic,
    $$TopicsTableFilterComposer,
    $$TopicsTableOrderingComposer,
    $$TopicsTableAnnotationComposer,
    $$TopicsTableCreateCompanionBuilder,
    $$TopicsTableUpdateCompanionBuilder,
    (Topic, $$TopicsTableReferences),
    Topic,
    PrefetchHooks Function(
        {bool chapterId,
        bool sourcePackId,
        bool questionTopicsRefs,
        bool resourcesRefs})> {
  $$TopicsTableTableManager(_$AppDatabase db, $TopicsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TopicsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TopicsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TopicsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> chapterId = const Value.absent(),
            Value<String> sourcePackId = const Value.absent(),
            Value<String> packLocalId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<int> orderIndex = const Value.absent(),
          }) =>
              TopicsCompanion(
            id: id,
            chapterId: chapterId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            title: title,
            orderIndex: orderIndex,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int chapterId,
            required String sourcePackId,
            required String packLocalId,
            required String title,
            required int orderIndex,
          }) =>
              TopicsCompanion.insert(
            id: id,
            chapterId: chapterId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            title: title,
            orderIndex: orderIndex,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$TopicsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {chapterId = false,
              sourcePackId = false,
              questionTopicsRefs = false,
              resourcesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (questionTopicsRefs) db.questionTopics,
                if (resourcesRefs) db.resources
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (chapterId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.chapterId,
                    referencedTable:
                        $$TopicsTableReferences._chapterIdTable(db),
                    referencedColumn:
                        $$TopicsTableReferences._chapterIdTable(db).id,
                  ) as T;
                }
                if (sourcePackId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePackId,
                    referencedTable:
                        $$TopicsTableReferences._sourcePackIdTable(db),
                    referencedColumn:
                        $$TopicsTableReferences._sourcePackIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (questionTopicsRefs)
                    await $_getPrefetchedData<Topic, $TopicsTable,
                            QuestionTopic>(
                        currentTable: table,
                        referencedTable: $$TopicsTableReferences
                            ._questionTopicsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$TopicsTableReferences(db, table, p0)
                                .questionTopicsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.topicId == item.id),
                        typedResults: items),
                  if (resourcesRefs)
                    await $_getPrefetchedData<Topic, $TopicsTable, Resource>(
                        currentTable: table,
                        referencedTable:
                            $$TopicsTableReferences._resourcesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$TopicsTableReferences(db, table, p0)
                                .resourcesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.topicId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$TopicsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TopicsTable,
    Topic,
    $$TopicsTableFilterComposer,
    $$TopicsTableOrderingComposer,
    $$TopicsTableAnnotationComposer,
    $$TopicsTableCreateCompanionBuilder,
    $$TopicsTableUpdateCompanionBuilder,
    (Topic, $$TopicsTableReferences),
    Topic,
    PrefetchHooks Function(
        {bool chapterId,
        bool sourcePackId,
        bool questionTopicsRefs,
        bool resourcesRefs})>;
typedef $$QuestionsTableCreateCompanionBuilder = QuestionsCompanion Function({
  Value<int> id,
  required String sourcePackId,
  required String packLocalId,
  required String prompt,
  required String choicesJson,
  required int correctChoiceIndex,
  Value<String?> explanation,
  Value<String?> textbookReference,
  Value<int?> examYearEc,
  Value<String?> imageReference,
  Value<String?> graphReference,
  Value<String?> diagramReference,
  Value<String?> tableReference,
});
typedef $$QuestionsTableUpdateCompanionBuilder = QuestionsCompanion Function({
  Value<int> id,
  Value<String> sourcePackId,
  Value<String> packLocalId,
  Value<String> prompt,
  Value<String> choicesJson,
  Value<int> correctChoiceIndex,
  Value<String?> explanation,
  Value<String?> textbookReference,
  Value<int?> examYearEc,
  Value<String?> imageReference,
  Value<String?> graphReference,
  Value<String?> diagramReference,
  Value<String?> tableReference,
});

final class $$QuestionsTableReferences
    extends BaseReferences<_$AppDatabase, $QuestionsTable, Question> {
  $$QuestionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ContentPacksTable _sourcePackIdTable(_$AppDatabase db) =>
      db.contentPacks
          .createAlias('questions__source_pack_id__content_packs__id');

  $$ContentPacksTableProcessedTableManager get sourcePackId {
    final $_column = $_itemColumn<String>('source_pack_id')!;

    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourcePackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$QuestionTopicsTable, List<QuestionTopic>>
      _questionTopicsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.questionTopics,
              aliasName: 'questions__id__question_topics__question_id');

  $$QuestionTopicsTableProcessedTableManager get questionTopicsRefs {
    final manager = $$QuestionTopicsTableTableManager($_db, $_db.questionTopics)
        .filter((f) => f.questionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_questionTopicsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ExamQuestionsTable, List<ExamQuestion>>
      _examQuestionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.examQuestions,
              aliasName: 'questions__id__exam_questions__question_id');

  $$ExamQuestionsTableProcessedTableManager get examQuestionsRefs {
    final manager = $$ExamQuestionsTableTableManager($_db, $_db.examQuestions)
        .filter((f) => f.questionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_examQuestionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AttemptsTable, List<Attempt>> _attemptsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.attempts,
          aliasName: 'questions__id__attempts__question_id');

  $$AttemptsTableProcessedTableManager get attemptsRefs {
    final manager = $$AttemptsTableTableManager($_db, $_db.attempts)
        .filter((f) => f.questionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_attemptsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$QuestionsTableFilterComposer
    extends Composer<_$AppDatabase, $QuestionsTable> {
  $$QuestionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get prompt => $composableBuilder(
      column: $table.prompt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get explanation => $composableBuilder(
      column: $table.explanation, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get textbookReference => $composableBuilder(
      column: $table.textbookReference,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imageReference => $composableBuilder(
      column: $table.imageReference,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get graphReference => $composableBuilder(
      column: $table.graphReference,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get diagramReference => $composableBuilder(
      column: $table.diagramReference,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tableReference => $composableBuilder(
      column: $table.tableReference,
      builder: (column) => ColumnFilters(column));

  $$ContentPacksTableFilterComposer get sourcePackId {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> questionTopicsRefs(
      Expression<bool> Function($$QuestionTopicsTableFilterComposer f) f) {
    final $$QuestionTopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questionTopics,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionTopicsTableFilterComposer(
              $db: $db,
              $table: $db.questionTopics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> examQuestionsRefs(
      Expression<bool> Function($$ExamQuestionsTableFilterComposer f) f) {
    final $$ExamQuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examQuestions,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamQuestionsTableFilterComposer(
              $db: $db,
              $table: $db.examQuestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> attemptsRefs(
      Expression<bool> Function($$AttemptsTableFilterComposer f) f) {
    final $$AttemptsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableFilterComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$QuestionsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuestionsTable> {
  $$QuestionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get prompt => $composableBuilder(
      column: $table.prompt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get explanation => $composableBuilder(
      column: $table.explanation, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get textbookReference => $composableBuilder(
      column: $table.textbookReference,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imageReference => $composableBuilder(
      column: $table.imageReference,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get graphReference => $composableBuilder(
      column: $table.graphReference,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get diagramReference => $composableBuilder(
      column: $table.diagramReference,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tableReference => $composableBuilder(
      column: $table.tableReference,
      builder: (column) => ColumnOrderings(column));

  $$ContentPacksTableOrderingComposer get sourcePackId {
    final $$ContentPacksTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableOrderingComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuestionsTable> {
  $$QuestionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => column);

  GeneratedColumn<String> get prompt =>
      $composableBuilder(column: $table.prompt, builder: (column) => column);

  GeneratedColumn<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => column);

  GeneratedColumn<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex, builder: (column) => column);

  GeneratedColumn<String> get explanation => $composableBuilder(
      column: $table.explanation, builder: (column) => column);

  GeneratedColumn<String> get textbookReference => $composableBuilder(
      column: $table.textbookReference, builder: (column) => column);

  GeneratedColumn<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => column);

  GeneratedColumn<String> get imageReference => $composableBuilder(
      column: $table.imageReference, builder: (column) => column);

  GeneratedColumn<String> get graphReference => $composableBuilder(
      column: $table.graphReference, builder: (column) => column);

  GeneratedColumn<String> get diagramReference => $composableBuilder(
      column: $table.diagramReference, builder: (column) => column);

  GeneratedColumn<String> get tableReference => $composableBuilder(
      column: $table.tableReference, builder: (column) => column);

  $$ContentPacksTableAnnotationComposer get sourcePackId {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> questionTopicsRefs<T extends Object>(
      Expression<T> Function($$QuestionTopicsTableAnnotationComposer a) f) {
    final $$QuestionTopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.questionTopics,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionTopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.questionTopics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> examQuestionsRefs<T extends Object>(
      Expression<T> Function($$ExamQuestionsTableAnnotationComposer a) f) {
    final $$ExamQuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examQuestions,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamQuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.examQuestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> attemptsRefs<T extends Object>(
      Expression<T> Function($$AttemptsTableAnnotationComposer a) f) {
    final $$AttemptsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.questionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableAnnotationComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$QuestionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $QuestionsTable,
    Question,
    $$QuestionsTableFilterComposer,
    $$QuestionsTableOrderingComposer,
    $$QuestionsTableAnnotationComposer,
    $$QuestionsTableCreateCompanionBuilder,
    $$QuestionsTableUpdateCompanionBuilder,
    (Question, $$QuestionsTableReferences),
    Question,
    PrefetchHooks Function(
        {bool sourcePackId,
        bool questionTopicsRefs,
        bool examQuestionsRefs,
        bool attemptsRefs})> {
  $$QuestionsTableTableManager(_$AppDatabase db, $QuestionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> sourcePackId = const Value.absent(),
            Value<String> packLocalId = const Value.absent(),
            Value<String> prompt = const Value.absent(),
            Value<String> choicesJson = const Value.absent(),
            Value<int> correctChoiceIndex = const Value.absent(),
            Value<String?> explanation = const Value.absent(),
            Value<String?> textbookReference = const Value.absent(),
            Value<int?> examYearEc = const Value.absent(),
            Value<String?> imageReference = const Value.absent(),
            Value<String?> graphReference = const Value.absent(),
            Value<String?> diagramReference = const Value.absent(),
            Value<String?> tableReference = const Value.absent(),
          }) =>
              QuestionsCompanion(
            id: id,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            prompt: prompt,
            choicesJson: choicesJson,
            correctChoiceIndex: correctChoiceIndex,
            explanation: explanation,
            textbookReference: textbookReference,
            examYearEc: examYearEc,
            imageReference: imageReference,
            graphReference: graphReference,
            diagramReference: diagramReference,
            tableReference: tableReference,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String sourcePackId,
            required String packLocalId,
            required String prompt,
            required String choicesJson,
            required int correctChoiceIndex,
            Value<String?> explanation = const Value.absent(),
            Value<String?> textbookReference = const Value.absent(),
            Value<int?> examYearEc = const Value.absent(),
            Value<String?> imageReference = const Value.absent(),
            Value<String?> graphReference = const Value.absent(),
            Value<String?> diagramReference = const Value.absent(),
            Value<String?> tableReference = const Value.absent(),
          }) =>
              QuestionsCompanion.insert(
            id: id,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            prompt: prompt,
            choicesJson: choicesJson,
            correctChoiceIndex: correctChoiceIndex,
            explanation: explanation,
            textbookReference: textbookReference,
            examYearEc: examYearEc,
            imageReference: imageReference,
            graphReference: graphReference,
            diagramReference: diagramReference,
            tableReference: tableReference,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$QuestionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {sourcePackId = false,
              questionTopicsRefs = false,
              examQuestionsRefs = false,
              attemptsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (questionTopicsRefs) db.questionTopics,
                if (examQuestionsRefs) db.examQuestions,
                if (attemptsRefs) db.attempts
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (sourcePackId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePackId,
                    referencedTable:
                        $$QuestionsTableReferences._sourcePackIdTable(db),
                    referencedColumn:
                        $$QuestionsTableReferences._sourcePackIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (questionTopicsRefs)
                    await $_getPrefetchedData<Question, $QuestionsTable,
                            QuestionTopic>(
                        currentTable: table,
                        referencedTable: $$QuestionsTableReferences
                            ._questionTopicsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$QuestionsTableReferences(db, table, p0)
                                .questionTopicsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.questionId == item.id),
                        typedResults: items),
                  if (examQuestionsRefs)
                    await $_getPrefetchedData<Question, $QuestionsTable,
                            ExamQuestion>(
                        currentTable: table,
                        referencedTable: $$QuestionsTableReferences
                            ._examQuestionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$QuestionsTableReferences(db, table, p0)
                                .examQuestionsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.questionId == item.id),
                        typedResults: items),
                  if (attemptsRefs)
                    await $_getPrefetchedData<Question, $QuestionsTable,
                            Attempt>(
                        currentTable: table,
                        referencedTable:
                            $$QuestionsTableReferences._attemptsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$QuestionsTableReferences(db, table, p0)
                                .attemptsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.questionId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$QuestionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $QuestionsTable,
    Question,
    $$QuestionsTableFilterComposer,
    $$QuestionsTableOrderingComposer,
    $$QuestionsTableAnnotationComposer,
    $$QuestionsTableCreateCompanionBuilder,
    $$QuestionsTableUpdateCompanionBuilder,
    (Question, $$QuestionsTableReferences),
    Question,
    PrefetchHooks Function(
        {bool sourcePackId,
        bool questionTopicsRefs,
        bool examQuestionsRefs,
        bool attemptsRefs})>;
typedef $$QuestionTopicsTableCreateCompanionBuilder = QuestionTopicsCompanion
    Function({
  required int questionId,
  required int topicId,
  Value<int> rowid,
});
typedef $$QuestionTopicsTableUpdateCompanionBuilder = QuestionTopicsCompanion
    Function({
  Value<int> questionId,
  Value<int> topicId,
  Value<int> rowid,
});

final class $$QuestionTopicsTableReferences
    extends BaseReferences<_$AppDatabase, $QuestionTopicsTable, QuestionTopic> {
  $$QuestionTopicsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $QuestionsTable _questionIdTable(_$AppDatabase db) =>
      db.questions.createAlias('question_topics__question_id__questions__id');

  $$QuestionsTableProcessedTableManager get questionId {
    final $_column = $_itemColumn<int>('question_id')!;

    final manager = $$QuestionsTableTableManager($_db, $_db.questions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_questionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $TopicsTable _topicIdTable(_$AppDatabase db) =>
      db.topics.createAlias('question_topics__topic_id__topics__id');

  $$TopicsTableProcessedTableManager get topicId {
    final $_column = $_itemColumn<int>('topic_id')!;

    final manager = $$TopicsTableTableManager($_db, $_db.topics)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_topicIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$QuestionTopicsTableFilterComposer
    extends Composer<_$AppDatabase, $QuestionTopicsTable> {
  $$QuestionTopicsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$QuestionsTableFilterComposer get questionId {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$TopicsTableFilterComposer get topicId {
    final $$TopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableFilterComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionTopicsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuestionTopicsTable> {
  $$QuestionTopicsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$QuestionsTableOrderingComposer get questionId {
    final $$QuestionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableOrderingComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$TopicsTableOrderingComposer get topicId {
    final $$TopicsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableOrderingComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionTopicsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuestionTopicsTable> {
  $$QuestionTopicsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$QuestionsTableAnnotationComposer get questionId {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$TopicsTableAnnotationComposer get topicId {
    final $$TopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionTopicsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $QuestionTopicsTable,
    QuestionTopic,
    $$QuestionTopicsTableFilterComposer,
    $$QuestionTopicsTableOrderingComposer,
    $$QuestionTopicsTableAnnotationComposer,
    $$QuestionTopicsTableCreateCompanionBuilder,
    $$QuestionTopicsTableUpdateCompanionBuilder,
    (QuestionTopic, $$QuestionTopicsTableReferences),
    QuestionTopic,
    PrefetchHooks Function({bool questionId, bool topicId})> {
  $$QuestionTopicsTableTableManager(
      _$AppDatabase db, $QuestionTopicsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestionTopicsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestionTopicsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestionTopicsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> questionId = const Value.absent(),
            Value<int> topicId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              QuestionTopicsCompanion(
            questionId: questionId,
            topicId: topicId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required int questionId,
            required int topicId,
            Value<int> rowid = const Value.absent(),
          }) =>
              QuestionTopicsCompanion.insert(
            questionId: questionId,
            topicId: topicId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$QuestionTopicsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({questionId = false, topicId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (questionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.questionId,
                    referencedTable:
                        $$QuestionTopicsTableReferences._questionIdTable(db),
                    referencedColumn:
                        $$QuestionTopicsTableReferences._questionIdTable(db).id,
                  ) as T;
                }
                if (topicId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.topicId,
                    referencedTable:
                        $$QuestionTopicsTableReferences._topicIdTable(db),
                    referencedColumn:
                        $$QuestionTopicsTableReferences._topicIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$QuestionTopicsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $QuestionTopicsTable,
    QuestionTopic,
    $$QuestionTopicsTableFilterComposer,
    $$QuestionTopicsTableOrderingComposer,
    $$QuestionTopicsTableAnnotationComposer,
    $$QuestionTopicsTableCreateCompanionBuilder,
    $$QuestionTopicsTableUpdateCompanionBuilder,
    (QuestionTopic, $$QuestionTopicsTableReferences),
    QuestionTopic,
    PrefetchHooks Function({bool questionId, bool topicId})>;
typedef $$ExamsTableCreateCompanionBuilder = ExamsCompanion Function({
  Value<int> id,
  required String sourcePackId,
  required String packLocalId,
  required int subjectId,
  required int examYearEc,
  Value<String?> title,
  Value<int?> durationSeconds,
});
typedef $$ExamsTableUpdateCompanionBuilder = ExamsCompanion Function({
  Value<int> id,
  Value<String> sourcePackId,
  Value<String> packLocalId,
  Value<int> subjectId,
  Value<int> examYearEc,
  Value<String?> title,
  Value<int?> durationSeconds,
});

final class $$ExamsTableReferences
    extends BaseReferences<_$AppDatabase, $ExamsTable, Exam> {
  $$ExamsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ContentPacksTable _sourcePackIdTable(_$AppDatabase db) =>
      db.contentPacks.createAlias('exams__source_pack_id__content_packs__id');

  $$ContentPacksTableProcessedTableManager get sourcePackId {
    final $_column = $_itemColumn<String>('source_pack_id')!;

    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourcePackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('exams__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager get subjectId {
    final $_column = $_itemColumn<int>('subject_id')!;

    final manager = $$SubjectsTableTableManager($_db, $_db.subjects)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$ExamQuestionsTable, List<ExamQuestion>>
      _examQuestionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.examQuestions,
              aliasName: 'exams__id__exam_questions__exam_id');

  $$ExamQuestionsTableProcessedTableManager get examQuestionsRefs {
    final manager = $$ExamQuestionsTableTableManager($_db, $_db.examQuestions)
        .filter((f) => f.examId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_examQuestionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$AttemptsTable, List<Attempt>> _attemptsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.attempts,
          aliasName: 'exams__id__attempts__exam_id');

  $$AttemptsTableProcessedTableManager get attemptsRefs {
    final manager = $$AttemptsTableTableManager($_db, $_db.attempts)
        .filter((f) => f.examId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_attemptsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$ExamResultsTable, List<ExamResult>>
      _examResultsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.examResults,
              aliasName: 'exams__id__exam_results__exam_id');

  $$ExamResultsTableProcessedTableManager get examResultsRefs {
    final manager = $$ExamResultsTableTableManager($_db, $_db.examResults)
        .filter((f) => f.examId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_examResultsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ExamsTableFilterComposer extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnFilters(column));

  $$ContentPacksTableFilterComposer get sourcePackId {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableFilterComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> examQuestionsRefs(
      Expression<bool> Function($$ExamQuestionsTableFilterComposer f) f) {
    final $$ExamQuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examQuestions,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamQuestionsTableFilterComposer(
              $db: $db,
              $table: $db.examQuestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> attemptsRefs(
      Expression<bool> Function($$AttemptsTableFilterComposer f) f) {
    final $$AttemptsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableFilterComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> examResultsRefs(
      Expression<bool> Function($$ExamResultsTableFilterComposer f) f) {
    final $$ExamResultsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examResults,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamResultsTableFilterComposer(
              $db: $db,
              $table: $db.examResults,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ExamsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnOrderings(column));

  $$ContentPacksTableOrderingComposer get sourcePackId {
    final $$ContentPacksTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableOrderingComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableOrderingComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => column);

  GeneratedColumn<int> get examYearEc => $composableBuilder(
      column: $table.examYearEc, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds, builder: (column) => column);

  $$ContentPacksTableAnnotationComposer get sourcePackId {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableAnnotationComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> examQuestionsRefs<T extends Object>(
      Expression<T> Function($$ExamQuestionsTableAnnotationComposer a) f) {
    final $$ExamQuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examQuestions,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamQuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.examQuestions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> attemptsRefs<T extends Object>(
      Expression<T> Function($$AttemptsTableAnnotationComposer a) f) {
    final $$AttemptsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.attempts,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$AttemptsTableAnnotationComposer(
              $db: $db,
              $table: $db.attempts,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> examResultsRefs<T extends Object>(
      Expression<T> Function($$ExamResultsTableAnnotationComposer a) f) {
    final $$ExamResultsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.examResults,
        getReferencedColumn: (t) => t.examId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamResultsTableAnnotationComposer(
              $db: $db,
              $table: $db.examResults,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$ExamsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ExamsTable,
    Exam,
    $$ExamsTableFilterComposer,
    $$ExamsTableOrderingComposer,
    $$ExamsTableAnnotationComposer,
    $$ExamsTableCreateCompanionBuilder,
    $$ExamsTableUpdateCompanionBuilder,
    (Exam, $$ExamsTableReferences),
    Exam,
    PrefetchHooks Function(
        {bool sourcePackId,
        bool subjectId,
        bool examQuestionsRefs,
        bool attemptsRefs,
        bool examResultsRefs})> {
  $$ExamsTableTableManager(_$AppDatabase db, $ExamsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> sourcePackId = const Value.absent(),
            Value<String> packLocalId = const Value.absent(),
            Value<int> subjectId = const Value.absent(),
            Value<int> examYearEc = const Value.absent(),
            Value<String?> title = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
          }) =>
              ExamsCompanion(
            id: id,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            subjectId: subjectId,
            examYearEc: examYearEc,
            title: title,
            durationSeconds: durationSeconds,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String sourcePackId,
            required String packLocalId,
            required int subjectId,
            required int examYearEc,
            Value<String?> title = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
          }) =>
              ExamsCompanion.insert(
            id: id,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            subjectId: subjectId,
            examYearEc: examYearEc,
            title: title,
            durationSeconds: durationSeconds,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$ExamsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {sourcePackId = false,
              subjectId = false,
              examQuestionsRefs = false,
              attemptsRefs = false,
              examResultsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (examQuestionsRefs) db.examQuestions,
                if (attemptsRefs) db.attempts,
                if (examResultsRefs) db.examResults
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (sourcePackId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePackId,
                    referencedTable:
                        $$ExamsTableReferences._sourcePackIdTable(db),
                    referencedColumn:
                        $$ExamsTableReferences._sourcePackIdTable(db).id,
                  ) as T;
                }
                if (subjectId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.subjectId,
                    referencedTable: $$ExamsTableReferences._subjectIdTable(db),
                    referencedColumn:
                        $$ExamsTableReferences._subjectIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (examQuestionsRefs)
                    await $_getPrefetchedData<Exam, $ExamsTable, ExamQuestion>(
                        currentTable: table,
                        referencedTable:
                            $$ExamsTableReferences._examQuestionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ExamsTableReferences(db, table, p0)
                                .examQuestionsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.examId == item.id),
                        typedResults: items),
                  if (attemptsRefs)
                    await $_getPrefetchedData<Exam, $ExamsTable, Attempt>(
                        currentTable: table,
                        referencedTable:
                            $$ExamsTableReferences._attemptsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ExamsTableReferences(db, table, p0).attemptsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.examId == item.id),
                        typedResults: items),
                  if (examResultsRefs)
                    await $_getPrefetchedData<Exam, $ExamsTable, ExamResult>(
                        currentTable: table,
                        referencedTable:
                            $$ExamsTableReferences._examResultsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$ExamsTableReferences(db, table, p0)
                                .examResultsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.examId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$ExamsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ExamsTable,
    Exam,
    $$ExamsTableFilterComposer,
    $$ExamsTableOrderingComposer,
    $$ExamsTableAnnotationComposer,
    $$ExamsTableCreateCompanionBuilder,
    $$ExamsTableUpdateCompanionBuilder,
    (Exam, $$ExamsTableReferences),
    Exam,
    PrefetchHooks Function(
        {bool sourcePackId,
        bool subjectId,
        bool examQuestionsRefs,
        bool attemptsRefs,
        bool examResultsRefs})>;
typedef $$ExamQuestionsTableCreateCompanionBuilder = ExamQuestionsCompanion
    Function({
  required int examId,
  required int questionId,
  required int orderIndex,
  Value<int> rowid,
});
typedef $$ExamQuestionsTableUpdateCompanionBuilder = ExamQuestionsCompanion
    Function({
  Value<int> examId,
  Value<int> questionId,
  Value<int> orderIndex,
  Value<int> rowid,
});

final class $$ExamQuestionsTableReferences
    extends BaseReferences<_$AppDatabase, $ExamQuestionsTable, ExamQuestion> {
  $$ExamQuestionsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $ExamsTable _examIdTable(_$AppDatabase db) =>
      db.exams.createAlias('exam_questions__exam_id__exams__id');

  $$ExamsTableProcessedTableManager get examId {
    final $_column = $_itemColumn<int>('exam_id')!;

    final manager = $$ExamsTableTableManager($_db, $_db.exams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_examIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $QuestionsTable _questionIdTable(_$AppDatabase db) =>
      db.questions.createAlias('exam_questions__question_id__questions__id');

  $$QuestionsTableProcessedTableManager get questionId {
    final $_column = $_itemColumn<int>('question_id')!;

    final manager = $$QuestionsTableTableManager($_db, $_db.questions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_questionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$ExamQuestionsTableFilterComposer
    extends Composer<_$AppDatabase, $ExamQuestionsTable> {
  $$ExamQuestionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnFilters(column));

  $$ExamsTableFilterComposer get examId {
    final $$ExamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableFilterComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableFilterComposer get questionId {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamQuestionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamQuestionsTable> {
  $$ExamQuestionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnOrderings(column));

  $$ExamsTableOrderingComposer get examId {
    final $$ExamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableOrderingComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableOrderingComposer get questionId {
    final $$QuestionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableOrderingComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamQuestionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamQuestionsTable> {
  $$ExamQuestionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => column);

  $$ExamsTableAnnotationComposer get examId {
    final $$ExamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableAnnotationComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableAnnotationComposer get questionId {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamQuestionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ExamQuestionsTable,
    ExamQuestion,
    $$ExamQuestionsTableFilterComposer,
    $$ExamQuestionsTableOrderingComposer,
    $$ExamQuestionsTableAnnotationComposer,
    $$ExamQuestionsTableCreateCompanionBuilder,
    $$ExamQuestionsTableUpdateCompanionBuilder,
    (ExamQuestion, $$ExamQuestionsTableReferences),
    ExamQuestion,
    PrefetchHooks Function({bool examId, bool questionId})> {
  $$ExamQuestionsTableTableManager(_$AppDatabase db, $ExamQuestionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamQuestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamQuestionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamQuestionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> examId = const Value.absent(),
            Value<int> questionId = const Value.absent(),
            Value<int> orderIndex = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ExamQuestionsCompanion(
            examId: examId,
            questionId: questionId,
            orderIndex: orderIndex,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required int examId,
            required int questionId,
            required int orderIndex,
            Value<int> rowid = const Value.absent(),
          }) =>
              ExamQuestionsCompanion.insert(
            examId: examId,
            questionId: questionId,
            orderIndex: orderIndex,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$ExamQuestionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({examId = false, questionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (examId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.examId,
                    referencedTable:
                        $$ExamQuestionsTableReferences._examIdTable(db),
                    referencedColumn:
                        $$ExamQuestionsTableReferences._examIdTable(db).id,
                  ) as T;
                }
                if (questionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.questionId,
                    referencedTable:
                        $$ExamQuestionsTableReferences._questionIdTable(db),
                    referencedColumn:
                        $$ExamQuestionsTableReferences._questionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$ExamQuestionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ExamQuestionsTable,
    ExamQuestion,
    $$ExamQuestionsTableFilterComposer,
    $$ExamQuestionsTableOrderingComposer,
    $$ExamQuestionsTableAnnotationComposer,
    $$ExamQuestionsTableCreateCompanionBuilder,
    $$ExamQuestionsTableUpdateCompanionBuilder,
    (ExamQuestion, $$ExamQuestionsTableReferences),
    ExamQuestion,
    PrefetchHooks Function({bool examId, bool questionId})>;
typedef $$ResourcesTableCreateCompanionBuilder = ResourcesCompanion Function({
  Value<int> id,
  required int topicId,
  required String sourcePackId,
  required String packLocalId,
  required String type,
  Value<String?> title,
  required String content,
  required int orderIndex,
});
typedef $$ResourcesTableUpdateCompanionBuilder = ResourcesCompanion Function({
  Value<int> id,
  Value<int> topicId,
  Value<String> sourcePackId,
  Value<String> packLocalId,
  Value<String> type,
  Value<String?> title,
  Value<String> content,
  Value<int> orderIndex,
});

final class $$ResourcesTableReferences
    extends BaseReferences<_$AppDatabase, $ResourcesTable, Resource> {
  $$ResourcesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TopicsTable _topicIdTable(_$AppDatabase db) =>
      db.topics.createAlias('resources__topic_id__topics__id');

  $$TopicsTableProcessedTableManager get topicId {
    final $_column = $_itemColumn<int>('topic_id')!;

    final manager = $$TopicsTableTableManager($_db, $_db.topics)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_topicIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $ContentPacksTable _sourcePackIdTable(_$AppDatabase db) =>
      db.contentPacks
          .createAlias('resources__source_pack_id__content_packs__id');

  $$ContentPacksTableProcessedTableManager get sourcePackId {
    final $_column = $_itemColumn<String>('source_pack_id')!;

    final manager = $$ContentPacksTableTableManager($_db, $_db.contentPacks)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourcePackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$ResourcesTableFilterComposer
    extends Composer<_$AppDatabase, $ResourcesTable> {
  $$ResourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnFilters(column));

  $$TopicsTableFilterComposer get topicId {
    final $$TopicsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableFilterComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableFilterComposer get sourcePackId {
    final $$ContentPacksTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableFilterComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ResourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $ResourcesTable> {
  $$ResourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnOrderings(column));

  $$TopicsTableOrderingComposer get topicId {
    final $$TopicsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableOrderingComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableOrderingComposer get sourcePackId {
    final $$ContentPacksTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableOrderingComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ResourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ResourcesTable> {
  $$ResourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get packLocalId => $composableBuilder(
      column: $table.packLocalId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => column);

  $$TopicsTableAnnotationComposer get topicId {
    final $$TopicsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.topicId,
        referencedTable: $db.topics,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TopicsTableAnnotationComposer(
              $db: $db,
              $table: $db.topics,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ContentPacksTableAnnotationComposer get sourcePackId {
    final $$ContentPacksTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePackId,
        referencedTable: $db.contentPacks,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ContentPacksTableAnnotationComposer(
              $db: $db,
              $table: $db.contentPacks,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ResourcesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ResourcesTable,
    Resource,
    $$ResourcesTableFilterComposer,
    $$ResourcesTableOrderingComposer,
    $$ResourcesTableAnnotationComposer,
    $$ResourcesTableCreateCompanionBuilder,
    $$ResourcesTableUpdateCompanionBuilder,
    (Resource, $$ResourcesTableReferences),
    Resource,
    PrefetchHooks Function({bool topicId, bool sourcePackId})> {
  $$ResourcesTableTableManager(_$AppDatabase db, $ResourcesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ResourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ResourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ResourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> topicId = const Value.absent(),
            Value<String> sourcePackId = const Value.absent(),
            Value<String> packLocalId = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String?> title = const Value.absent(),
            Value<String> content = const Value.absent(),
            Value<int> orderIndex = const Value.absent(),
          }) =>
              ResourcesCompanion(
            id: id,
            topicId: topicId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            type: type,
            title: title,
            content: content,
            orderIndex: orderIndex,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int topicId,
            required String sourcePackId,
            required String packLocalId,
            required String type,
            Value<String?> title = const Value.absent(),
            required String content,
            required int orderIndex,
          }) =>
              ResourcesCompanion.insert(
            id: id,
            topicId: topicId,
            sourcePackId: sourcePackId,
            packLocalId: packLocalId,
            type: type,
            title: title,
            content: content,
            orderIndex: orderIndex,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$ResourcesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({topicId = false, sourcePackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (topicId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.topicId,
                    referencedTable:
                        $$ResourcesTableReferences._topicIdTable(db),
                    referencedColumn:
                        $$ResourcesTableReferences._topicIdTable(db).id,
                  ) as T;
                }
                if (sourcePackId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePackId,
                    referencedTable:
                        $$ResourcesTableReferences._sourcePackIdTable(db),
                    referencedColumn:
                        $$ResourcesTableReferences._sourcePackIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$ResourcesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ResourcesTable,
    Resource,
    $$ResourcesTableFilterComposer,
    $$ResourcesTableOrderingComposer,
    $$ResourcesTableAnnotationComposer,
    $$ResourcesTableCreateCompanionBuilder,
    $$ResourcesTableUpdateCompanionBuilder,
    (Resource, $$ResourcesTableReferences),
    Resource,
    PrefetchHooks Function({bool topicId, bool sourcePackId})>;
typedef $$AttemptsTableCreateCompanionBuilder = AttemptsCompanion Function({
  Value<int> id,
  required int questionId,
  required int selectedChoiceIndex,
  required int isCorrect,
  required String attemptedAt,
  Value<String?> mode,
  Value<int?> durationSeconds,
  Value<int?> subjectId,
  Value<int?> chapterId,
  Value<int?> examId,
});
typedef $$AttemptsTableUpdateCompanionBuilder = AttemptsCompanion Function({
  Value<int> id,
  Value<int> questionId,
  Value<int> selectedChoiceIndex,
  Value<int> isCorrect,
  Value<String> attemptedAt,
  Value<String?> mode,
  Value<int?> durationSeconds,
  Value<int?> subjectId,
  Value<int?> chapterId,
  Value<int?> examId,
});

final class $$AttemptsTableReferences
    extends BaseReferences<_$AppDatabase, $AttemptsTable, Attempt> {
  $$AttemptsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $QuestionsTable _questionIdTable(_$AppDatabase db) =>
      db.questions.createAlias('attempts__question_id__questions__id');

  $$QuestionsTableProcessedTableManager get questionId {
    final $_column = $_itemColumn<int>('question_id')!;

    final manager = $$QuestionsTableTableManager($_db, $_db.questions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_questionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('attempts__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager? get subjectId {
    final $_column = $_itemColumn<int>('subject_id');
    if ($_column == null) return null;
    final manager = $$SubjectsTableTableManager($_db, $_db.subjects)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $ChaptersTable _chapterIdTable(_$AppDatabase db) =>
      db.chapters.createAlias('attempts__chapter_id__chapters__id');

  $$ChaptersTableProcessedTableManager? get chapterId {
    final $_column = $_itemColumn<int>('chapter_id');
    if ($_column == null) return null;
    final manager = $$ChaptersTableTableManager($_db, $_db.chapters)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chapterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $ExamsTable _examIdTable(_$AppDatabase db) =>
      db.exams.createAlias('attempts__exam_id__exams__id');

  $$ExamsTableProcessedTableManager? get examId {
    final $_column = $_itemColumn<int>('exam_id');
    if ($_column == null) return null;
    final manager = $$ExamsTableTableManager($_db, $_db.exams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_examIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$AttemptsTableFilterComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get selectedChoiceIndex => $composableBuilder(
      column: $table.selectedChoiceIndex,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get isCorrect => $composableBuilder(
      column: $table.isCorrect, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get attemptedAt => $composableBuilder(
      column: $table.attemptedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnFilters(column));

  $$QuestionsTableFilterComposer get questionId {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableFilterComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ChaptersTableFilterComposer get chapterId {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableFilterComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ExamsTableFilterComposer get examId {
    final $$ExamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableFilterComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AttemptsTableOrderingComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get selectedChoiceIndex => $composableBuilder(
      column: $table.selectedChoiceIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get isCorrect => $composableBuilder(
      column: $table.isCorrect, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get attemptedAt => $composableBuilder(
      column: $table.attemptedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds,
      builder: (column) => ColumnOrderings(column));

  $$QuestionsTableOrderingComposer get questionId {
    final $$QuestionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableOrderingComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableOrderingComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ChaptersTableOrderingComposer get chapterId {
    final $$ChaptersTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableOrderingComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ExamsTableOrderingComposer get examId {
    final $$ExamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableOrderingComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AttemptsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttemptsTable> {
  $$AttemptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get selectedChoiceIndex => $composableBuilder(
      column: $table.selectedChoiceIndex, builder: (column) => column);

  GeneratedColumn<int> get isCorrect =>
      $composableBuilder(column: $table.isCorrect, builder: (column) => column);

  GeneratedColumn<String> get attemptedAt => $composableBuilder(
      column: $table.attemptedAt, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
      column: $table.durationSeconds, builder: (column) => column);

  $$QuestionsTableAnnotationComposer get questionId {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.questionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.subjectId,
        referencedTable: $db.subjects,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SubjectsTableAnnotationComposer(
              $db: $db,
              $table: $db.subjects,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ChaptersTableAnnotationComposer get chapterId {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.chapterId,
        referencedTable: $db.chapters,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ChaptersTableAnnotationComposer(
              $db: $db,
              $table: $db.chapters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$ExamsTableAnnotationComposer get examId {
    final $$ExamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableAnnotationComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$AttemptsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AttemptsTable,
    Attempt,
    $$AttemptsTableFilterComposer,
    $$AttemptsTableOrderingComposer,
    $$AttemptsTableAnnotationComposer,
    $$AttemptsTableCreateCompanionBuilder,
    $$AttemptsTableUpdateCompanionBuilder,
    (Attempt, $$AttemptsTableReferences),
    Attempt,
    PrefetchHooks Function(
        {bool questionId, bool subjectId, bool chapterId, bool examId})> {
  $$AttemptsTableTableManager(_$AppDatabase db, $AttemptsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttemptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttemptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttemptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> questionId = const Value.absent(),
            Value<int> selectedChoiceIndex = const Value.absent(),
            Value<int> isCorrect = const Value.absent(),
            Value<String> attemptedAt = const Value.absent(),
            Value<String?> mode = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
            Value<int?> subjectId = const Value.absent(),
            Value<int?> chapterId = const Value.absent(),
            Value<int?> examId = const Value.absent(),
          }) =>
              AttemptsCompanion(
            id: id,
            questionId: questionId,
            selectedChoiceIndex: selectedChoiceIndex,
            isCorrect: isCorrect,
            attemptedAt: attemptedAt,
            mode: mode,
            durationSeconds: durationSeconds,
            subjectId: subjectId,
            chapterId: chapterId,
            examId: examId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int questionId,
            required int selectedChoiceIndex,
            required int isCorrect,
            required String attemptedAt,
            Value<String?> mode = const Value.absent(),
            Value<int?> durationSeconds = const Value.absent(),
            Value<int?> subjectId = const Value.absent(),
            Value<int?> chapterId = const Value.absent(),
            Value<int?> examId = const Value.absent(),
          }) =>
              AttemptsCompanion.insert(
            id: id,
            questionId: questionId,
            selectedChoiceIndex: selectedChoiceIndex,
            isCorrect: isCorrect,
            attemptedAt: attemptedAt,
            mode: mode,
            durationSeconds: durationSeconds,
            subjectId: subjectId,
            chapterId: chapterId,
            examId: examId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$AttemptsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {questionId = false,
              subjectId = false,
              chapterId = false,
              examId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (questionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.questionId,
                    referencedTable:
                        $$AttemptsTableReferences._questionIdTable(db),
                    referencedColumn:
                        $$AttemptsTableReferences._questionIdTable(db).id,
                  ) as T;
                }
                if (subjectId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.subjectId,
                    referencedTable:
                        $$AttemptsTableReferences._subjectIdTable(db),
                    referencedColumn:
                        $$AttemptsTableReferences._subjectIdTable(db).id,
                  ) as T;
                }
                if (chapterId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.chapterId,
                    referencedTable:
                        $$AttemptsTableReferences._chapterIdTable(db),
                    referencedColumn:
                        $$AttemptsTableReferences._chapterIdTable(db).id,
                  ) as T;
                }
                if (examId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.examId,
                    referencedTable: $$AttemptsTableReferences._examIdTable(db),
                    referencedColumn:
                        $$AttemptsTableReferences._examIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$AttemptsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AttemptsTable,
    Attempt,
    $$AttemptsTableFilterComposer,
    $$AttemptsTableOrderingComposer,
    $$AttemptsTableAnnotationComposer,
    $$AttemptsTableCreateCompanionBuilder,
    $$AttemptsTableUpdateCompanionBuilder,
    (Attempt, $$AttemptsTableReferences),
    Attempt,
    PrefetchHooks Function(
        {bool questionId, bool subjectId, bool chapterId, bool examId})>;
typedef $$InstallIdentitiesTableCreateCompanionBuilder
    = InstallIdentitiesCompanion Function({
  Value<int> id,
  required String installId,
  required String createdAt,
});
typedef $$InstallIdentitiesTableUpdateCompanionBuilder
    = InstallIdentitiesCompanion Function({
  Value<int> id,
  Value<String> installId,
  Value<String> createdAt,
});

final class $$InstallIdentitiesTableReferences extends BaseReferences<
    _$AppDatabase, $InstallIdentitiesTable, InstallIdentity> {
  $$InstallIdentitiesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PaymentRequestsTable,
      List<PaymentRequest>> _paymentRequestsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.paymentRequests,
          aliasName:
              'install_identities__install_id__payment_requests__install_id');

  $$PaymentRequestsTableProcessedTableManager get paymentRequestsRefs {
    final manager =
        $$PaymentRequestsTableTableManager($_db, $_db.paymentRequests).filter(
            (f) => f.installId.installId
                .sqlEquals($_itemColumn<String>('install_id')!));

    final cache =
        $_typedResult.readTableOrNull(_paymentRequestsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$EntitlementsTable, List<Entitlement>>
      _entitlementsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.entitlements,
              aliasName:
                  'install_identities__install_id__entitlements__install_id');

  $$EntitlementsTableProcessedTableManager get entitlementsRefs {
    final manager = $$EntitlementsTableTableManager($_db, $_db.entitlements)
        .filter((f) => f.installId.installId
            .sqlEquals($_itemColumn<String>('install_id')!));

    final cache = $_typedResult.readTableOrNull(_entitlementsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$InstallIdentitiesTableFilterComposer
    extends Composer<_$AppDatabase, $InstallIdentitiesTable> {
  $$InstallIdentitiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get installId => $composableBuilder(
      column: $table.installId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  Expression<bool> paymentRequestsRefs(
      Expression<bool> Function($$PaymentRequestsTableFilterComposer f) f) {
    final $$PaymentRequestsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableFilterComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> entitlementsRefs(
      Expression<bool> Function($$EntitlementsTableFilterComposer f) f) {
    final $$EntitlementsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableFilterComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$InstallIdentitiesTableOrderingComposer
    extends Composer<_$AppDatabase, $InstallIdentitiesTable> {
  $$InstallIdentitiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get installId => $composableBuilder(
      column: $table.installId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$InstallIdentitiesTableAnnotationComposer
    extends Composer<_$AppDatabase, $InstallIdentitiesTable> {
  $$InstallIdentitiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get installId =>
      $composableBuilder(column: $table.installId, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> paymentRequestsRefs<T extends Object>(
      Expression<T> Function($$PaymentRequestsTableAnnotationComposer a) f) {
    final $$PaymentRequestsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableAnnotationComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> entitlementsRefs<T extends Object>(
      Expression<T> Function($$EntitlementsTableAnnotationComposer a) f) {
    final $$EntitlementsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableAnnotationComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$InstallIdentitiesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $InstallIdentitiesTable,
    InstallIdentity,
    $$InstallIdentitiesTableFilterComposer,
    $$InstallIdentitiesTableOrderingComposer,
    $$InstallIdentitiesTableAnnotationComposer,
    $$InstallIdentitiesTableCreateCompanionBuilder,
    $$InstallIdentitiesTableUpdateCompanionBuilder,
    (InstallIdentity, $$InstallIdentitiesTableReferences),
    InstallIdentity,
    PrefetchHooks Function({bool paymentRequestsRefs, bool entitlementsRefs})> {
  $$InstallIdentitiesTableTableManager(
      _$AppDatabase db, $InstallIdentitiesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InstallIdentitiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InstallIdentitiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InstallIdentitiesTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> installId = const Value.absent(),
            Value<String> createdAt = const Value.absent(),
          }) =>
              InstallIdentitiesCompanion(
            id: id,
            installId: installId,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String installId,
            required String createdAt,
          }) =>
              InstallIdentitiesCompanion.insert(
            id: id,
            installId: installId,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$InstallIdentitiesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {paymentRequestsRefs = false, entitlementsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (paymentRequestsRefs) db.paymentRequests,
                if (entitlementsRefs) db.entitlements
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (paymentRequestsRefs)
                    await $_getPrefetchedData<InstallIdentity,
                            $InstallIdentitiesTable, PaymentRequest>(
                        currentTable: table,
                        referencedTable: $$InstallIdentitiesTableReferences
                            ._paymentRequestsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$InstallIdentitiesTableReferences(db, table, p0)
                                .paymentRequestsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.installId == item.installId),
                        typedResults: items),
                  if (entitlementsRefs)
                    await $_getPrefetchedData<InstallIdentity,
                            $InstallIdentitiesTable, Entitlement>(
                        currentTable: table,
                        referencedTable: $$InstallIdentitiesTableReferences
                            ._entitlementsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$InstallIdentitiesTableReferences(db, table, p0)
                                .entitlementsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.installId == item.installId),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$InstallIdentitiesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $InstallIdentitiesTable,
    InstallIdentity,
    $$InstallIdentitiesTableFilterComposer,
    $$InstallIdentitiesTableOrderingComposer,
    $$InstallIdentitiesTableAnnotationComposer,
    $$InstallIdentitiesTableCreateCompanionBuilder,
    $$InstallIdentitiesTableUpdateCompanionBuilder,
    (InstallIdentity, $$InstallIdentitiesTableReferences),
    InstallIdentity,
    PrefetchHooks Function({bool paymentRequestsRefs, bool entitlementsRefs})>;
typedef $$PaymentRequestsTableCreateCompanionBuilder = PaymentRequestsCompanion
    Function({
  required String requestId,
  required String installId,
  required int streamId,
  required String proofType,
  required String proofValue,
  required String status,
  Value<String?> rejectionReason,
  required String submittedAt,
  Value<String?> verifiedAt,
  Value<int> rowid,
});
typedef $$PaymentRequestsTableUpdateCompanionBuilder = PaymentRequestsCompanion
    Function({
  Value<String> requestId,
  Value<String> installId,
  Value<int> streamId,
  Value<String> proofType,
  Value<String> proofValue,
  Value<String> status,
  Value<String?> rejectionReason,
  Value<String> submittedAt,
  Value<String?> verifiedAt,
  Value<int> rowid,
});

final class $$PaymentRequestsTableReferences extends BaseReferences<
    _$AppDatabase, $PaymentRequestsTable, PaymentRequest> {
  $$PaymentRequestsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $InstallIdentitiesTable _installIdTable(_$AppDatabase db) =>
      db.installIdentities.createAlias(
          'payment_requests__install_id__install_identities__install_id');

  $$InstallIdentitiesTableProcessedTableManager get installId {
    final $_column = $_itemColumn<String>('install_id')!;

    final manager =
        $$InstallIdentitiesTableTableManager($_db, $_db.installIdentities)
            .filter((f) => f.installId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_installIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $StreamsTable _streamIdTable(_$AppDatabase db) =>
      db.streams.createAlias('payment_requests__stream_id__streams__id');

  $$StreamsTableProcessedTableManager get streamId {
    final $_column = $_itemColumn<int>('stream_id')!;

    final manager = $$StreamsTableTableManager($_db, $_db.streams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_streamIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$EntitlementsTable, List<Entitlement>>
      _entitlementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.entitlements,
          aliasName:
              'payment_requests__request_id__entitlements__source_payment_request_id');

  $$EntitlementsTableProcessedTableManager get entitlementsRefs {
    final manager = $$EntitlementsTableTableManager($_db, $_db.entitlements)
        .filter((f) => f.sourcePaymentRequestId.requestId
            .sqlEquals($_itemColumn<String>('request_id')!));

    final cache = $_typedResult.readTableOrNull(_entitlementsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$PaymentRequestsTableFilterComposer
    extends Composer<_$AppDatabase, $PaymentRequestsTable> {
  $$PaymentRequestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get requestId => $composableBuilder(
      column: $table.requestId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get proofType => $composableBuilder(
      column: $table.proofType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get proofValue => $composableBuilder(
      column: $table.proofValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rejectionReason => $composableBuilder(
      column: $table.rejectionReason,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get submittedAt => $composableBuilder(
      column: $table.submittedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnFilters(column));

  $$InstallIdentitiesTableFilterComposer get installId {
    final $$InstallIdentitiesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.installIdentities,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InstallIdentitiesTableFilterComposer(
              $db: $db,
              $table: $db.installIdentities,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$StreamsTableFilterComposer get streamId {
    final $$StreamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableFilterComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> entitlementsRefs(
      Expression<bool> Function($$EntitlementsTableFilterComposer f) f) {
    final $$EntitlementsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.requestId,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.sourcePaymentRequestId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableFilterComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PaymentRequestsTableOrderingComposer
    extends Composer<_$AppDatabase, $PaymentRequestsTable> {
  $$PaymentRequestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get requestId => $composableBuilder(
      column: $table.requestId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get proofType => $composableBuilder(
      column: $table.proofType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get proofValue => $composableBuilder(
      column: $table.proofValue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rejectionReason => $composableBuilder(
      column: $table.rejectionReason,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get submittedAt => $composableBuilder(
      column: $table.submittedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => ColumnOrderings(column));

  $$InstallIdentitiesTableOrderingComposer get installId {
    final $$InstallIdentitiesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.installIdentities,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InstallIdentitiesTableOrderingComposer(
              $db: $db,
              $table: $db.installIdentities,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$StreamsTableOrderingComposer get streamId {
    final $$StreamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableOrderingComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PaymentRequestsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PaymentRequestsTable> {
  $$PaymentRequestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => column);

  GeneratedColumn<String> get proofType =>
      $composableBuilder(column: $table.proofType, builder: (column) => column);

  GeneratedColumn<String> get proofValue => $composableBuilder(
      column: $table.proofValue, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get rejectionReason => $composableBuilder(
      column: $table.rejectionReason, builder: (column) => column);

  GeneratedColumn<String> get submittedAt => $composableBuilder(
      column: $table.submittedAt, builder: (column) => column);

  GeneratedColumn<String> get verifiedAt => $composableBuilder(
      column: $table.verifiedAt, builder: (column) => column);

  $$InstallIdentitiesTableAnnotationComposer get installId {
    final $$InstallIdentitiesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.installId,
            referencedTable: $db.installIdentities,
            getReferencedColumn: (t) => t.installId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$InstallIdentitiesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.installIdentities,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }

  $$StreamsTableAnnotationComposer get streamId {
    final $$StreamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableAnnotationComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> entitlementsRefs<T extends Object>(
      Expression<T> Function($$EntitlementsTableAnnotationComposer a) f) {
    final $$EntitlementsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.requestId,
        referencedTable: $db.entitlements,
        getReferencedColumn: (t) => t.sourcePaymentRequestId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$EntitlementsTableAnnotationComposer(
              $db: $db,
              $table: $db.entitlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PaymentRequestsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PaymentRequestsTable,
    PaymentRequest,
    $$PaymentRequestsTableFilterComposer,
    $$PaymentRequestsTableOrderingComposer,
    $$PaymentRequestsTableAnnotationComposer,
    $$PaymentRequestsTableCreateCompanionBuilder,
    $$PaymentRequestsTableUpdateCompanionBuilder,
    (PaymentRequest, $$PaymentRequestsTableReferences),
    PaymentRequest,
    PrefetchHooks Function(
        {bool installId, bool streamId, bool entitlementsRefs})> {
  $$PaymentRequestsTableTableManager(
      _$AppDatabase db, $PaymentRequestsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PaymentRequestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PaymentRequestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PaymentRequestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> requestId = const Value.absent(),
            Value<String> installId = const Value.absent(),
            Value<int> streamId = const Value.absent(),
            Value<String> proofType = const Value.absent(),
            Value<String> proofValue = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> rejectionReason = const Value.absent(),
            Value<String> submittedAt = const Value.absent(),
            Value<String?> verifiedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PaymentRequestsCompanion(
            requestId: requestId,
            installId: installId,
            streamId: streamId,
            proofType: proofType,
            proofValue: proofValue,
            status: status,
            rejectionReason: rejectionReason,
            submittedAt: submittedAt,
            verifiedAt: verifiedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String requestId,
            required String installId,
            required int streamId,
            required String proofType,
            required String proofValue,
            required String status,
            Value<String?> rejectionReason = const Value.absent(),
            required String submittedAt,
            Value<String?> verifiedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PaymentRequestsCompanion.insert(
            requestId: requestId,
            installId: installId,
            streamId: streamId,
            proofType: proofType,
            proofValue: proofValue,
            status: status,
            rejectionReason: rejectionReason,
            submittedAt: submittedAt,
            verifiedAt: verifiedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$PaymentRequestsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {installId = false, streamId = false, entitlementsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (entitlementsRefs) db.entitlements],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (installId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.installId,
                    referencedTable:
                        $$PaymentRequestsTableReferences._installIdTable(db),
                    referencedColumn: $$PaymentRequestsTableReferences
                        ._installIdTable(db)
                        .installId,
                  ) as T;
                }
                if (streamId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.streamId,
                    referencedTable:
                        $$PaymentRequestsTableReferences._streamIdTable(db),
                    referencedColumn:
                        $$PaymentRequestsTableReferences._streamIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (entitlementsRefs)
                    await $_getPrefetchedData<PaymentRequest,
                            $PaymentRequestsTable, Entitlement>(
                        currentTable: table,
                        referencedTable: $$PaymentRequestsTableReferences
                            ._entitlementsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PaymentRequestsTableReferences(db, table, p0)
                                .entitlementsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems.where(
                                (e) =>
                                    e.sourcePaymentRequestId == item.requestId),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$PaymentRequestsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PaymentRequestsTable,
    PaymentRequest,
    $$PaymentRequestsTableFilterComposer,
    $$PaymentRequestsTableOrderingComposer,
    $$PaymentRequestsTableAnnotationComposer,
    $$PaymentRequestsTableCreateCompanionBuilder,
    $$PaymentRequestsTableUpdateCompanionBuilder,
    (PaymentRequest, $$PaymentRequestsTableReferences),
    PaymentRequest,
    PrefetchHooks Function(
        {bool installId, bool streamId, bool entitlementsRefs})>;
typedef $$EntitlementsTableCreateCompanionBuilder = EntitlementsCompanion
    Function({
  Value<int> id,
  required String installId,
  required int streamId,
  required String status,
  required String grantedAt,
  Value<String?> revokedAt,
  Value<String?> sourcePaymentRequestId,
});
typedef $$EntitlementsTableUpdateCompanionBuilder = EntitlementsCompanion
    Function({
  Value<int> id,
  Value<String> installId,
  Value<int> streamId,
  Value<String> status,
  Value<String> grantedAt,
  Value<String?> revokedAt,
  Value<String?> sourcePaymentRequestId,
});

final class $$EntitlementsTableReferences
    extends BaseReferences<_$AppDatabase, $EntitlementsTable, Entitlement> {
  $$EntitlementsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $InstallIdentitiesTable _installIdTable(_$AppDatabase db) => db
      .installIdentities
      .createAlias('entitlements__install_id__install_identities__install_id');

  $$InstallIdentitiesTableProcessedTableManager get installId {
    final $_column = $_itemColumn<String>('install_id')!;

    final manager =
        $$InstallIdentitiesTableTableManager($_db, $_db.installIdentities)
            .filter((f) => f.installId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_installIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $StreamsTable _streamIdTable(_$AppDatabase db) =>
      db.streams.createAlias('entitlements__stream_id__streams__id');

  $$StreamsTableProcessedTableManager get streamId {
    final $_column = $_itemColumn<int>('stream_id')!;

    final manager = $$StreamsTableTableManager($_db, $_db.streams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_streamIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $PaymentRequestsTable _sourcePaymentRequestIdTable(_$AppDatabase db) =>
      db.paymentRequests.createAlias(
          'entitlements__source_payment_request_id__payment_requests__request_id');

  $$PaymentRequestsTableProcessedTableManager? get sourcePaymentRequestId {
    final $_column = $_itemColumn<String>('source_payment_request_id');
    if ($_column == null) return null;
    final manager =
        $$PaymentRequestsTableTableManager($_db, $_db.paymentRequests)
            .filter((f) => f.requestId.sqlEquals($_column));
    final item =
        $_typedResult.readTableOrNull(_sourcePaymentRequestIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$EntitlementsTableFilterComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get grantedAt => $composableBuilder(
      column: $table.grantedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get revokedAt => $composableBuilder(
      column: $table.revokedAt, builder: (column) => ColumnFilters(column));

  $$InstallIdentitiesTableFilterComposer get installId {
    final $$InstallIdentitiesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.installIdentities,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InstallIdentitiesTableFilterComposer(
              $db: $db,
              $table: $db.installIdentities,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$StreamsTableFilterComposer get streamId {
    final $$StreamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableFilterComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PaymentRequestsTableFilterComposer get sourcePaymentRequestId {
    final $$PaymentRequestsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePaymentRequestId,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.requestId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableFilterComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EntitlementsTableOrderingComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get grantedAt => $composableBuilder(
      column: $table.grantedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get revokedAt => $composableBuilder(
      column: $table.revokedAt, builder: (column) => ColumnOrderings(column));

  $$InstallIdentitiesTableOrderingComposer get installId {
    final $$InstallIdentitiesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.installId,
        referencedTable: $db.installIdentities,
        getReferencedColumn: (t) => t.installId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InstallIdentitiesTableOrderingComposer(
              $db: $db,
              $table: $db.installIdentities,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$StreamsTableOrderingComposer get streamId {
    final $$StreamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableOrderingComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PaymentRequestsTableOrderingComposer get sourcePaymentRequestId {
    final $$PaymentRequestsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePaymentRequestId,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.requestId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableOrderingComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EntitlementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EntitlementsTable> {
  $$EntitlementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get grantedAt =>
      $composableBuilder(column: $table.grantedAt, builder: (column) => column);

  GeneratedColumn<String> get revokedAt =>
      $composableBuilder(column: $table.revokedAt, builder: (column) => column);

  $$InstallIdentitiesTableAnnotationComposer get installId {
    final $$InstallIdentitiesTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.installId,
            referencedTable: $db.installIdentities,
            getReferencedColumn: (t) => t.installId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$InstallIdentitiesTableAnnotationComposer(
                  $db: $db,
                  $table: $db.installIdentities,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }

  $$StreamsTableAnnotationComposer get streamId {
    final $$StreamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.streamId,
        referencedTable: $db.streams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$StreamsTableAnnotationComposer(
              $db: $db,
              $table: $db.streams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PaymentRequestsTableAnnotationComposer get sourcePaymentRequestId {
    final $$PaymentRequestsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourcePaymentRequestId,
        referencedTable: $db.paymentRequests,
        getReferencedColumn: (t) => t.requestId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentRequestsTableAnnotationComposer(
              $db: $db,
              $table: $db.paymentRequests,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$EntitlementsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $EntitlementsTable,
    Entitlement,
    $$EntitlementsTableFilterComposer,
    $$EntitlementsTableOrderingComposer,
    $$EntitlementsTableAnnotationComposer,
    $$EntitlementsTableCreateCompanionBuilder,
    $$EntitlementsTableUpdateCompanionBuilder,
    (Entitlement, $$EntitlementsTableReferences),
    Entitlement,
    PrefetchHooks Function(
        {bool installId, bool streamId, bool sourcePaymentRequestId})> {
  $$EntitlementsTableTableManager(_$AppDatabase db, $EntitlementsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntitlementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntitlementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntitlementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> installId = const Value.absent(),
            Value<int> streamId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> grantedAt = const Value.absent(),
            Value<String?> revokedAt = const Value.absent(),
            Value<String?> sourcePaymentRequestId = const Value.absent(),
          }) =>
              EntitlementsCompanion(
            id: id,
            installId: installId,
            streamId: streamId,
            status: status,
            grantedAt: grantedAt,
            revokedAt: revokedAt,
            sourcePaymentRequestId: sourcePaymentRequestId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String installId,
            required int streamId,
            required String status,
            required String grantedAt,
            Value<String?> revokedAt = const Value.absent(),
            Value<String?> sourcePaymentRequestId = const Value.absent(),
          }) =>
              EntitlementsCompanion.insert(
            id: id,
            installId: installId,
            streamId: streamId,
            status: status,
            grantedAt: grantedAt,
            revokedAt: revokedAt,
            sourcePaymentRequestId: sourcePaymentRequestId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$EntitlementsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {installId = false,
              streamId = false,
              sourcePaymentRequestId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (installId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.installId,
                    referencedTable:
                        $$EntitlementsTableReferences._installIdTable(db),
                    referencedColumn: $$EntitlementsTableReferences
                        ._installIdTable(db)
                        .installId,
                  ) as T;
                }
                if (streamId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.streamId,
                    referencedTable:
                        $$EntitlementsTableReferences._streamIdTable(db),
                    referencedColumn:
                        $$EntitlementsTableReferences._streamIdTable(db).id,
                  ) as T;
                }
                if (sourcePaymentRequestId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourcePaymentRequestId,
                    referencedTable: $$EntitlementsTableReferences
                        ._sourcePaymentRequestIdTable(db),
                    referencedColumn: $$EntitlementsTableReferences
                        ._sourcePaymentRequestIdTable(db)
                        .requestId,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$EntitlementsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $EntitlementsTable,
    Entitlement,
    $$EntitlementsTableFilterComposer,
    $$EntitlementsTableOrderingComposer,
    $$EntitlementsTableAnnotationComposer,
    $$EntitlementsTableCreateCompanionBuilder,
    $$EntitlementsTableUpdateCompanionBuilder,
    (Entitlement, $$EntitlementsTableReferences),
    Entitlement,
    PrefetchHooks Function(
        {bool installId, bool streamId, bool sourcePaymentRequestId})>;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SettingsTable,
    Setting,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
    Setting,
    PrefetchHooks Function()> {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion(
            key: key,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion.insert(
            key: key,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SettingsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SettingsTable,
    Setting,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
    Setting,
    PrefetchHooks Function()>;
typedef $$PackAccessTiersTableCreateCompanionBuilder = PackAccessTiersCompanion
    Function({
  required String packId,
  required String tier,
  required String recordedAt,
  Value<int> rowid,
});
typedef $$PackAccessTiersTableUpdateCompanionBuilder = PackAccessTiersCompanion
    Function({
  Value<String> packId,
  Value<String> tier,
  Value<String> recordedAt,
  Value<int> rowid,
});

class $$PackAccessTiersTableFilterComposer
    extends Composer<_$AppDatabase, $PackAccessTiersTable> {
  $$PackAccessTiersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get packId => $composableBuilder(
      column: $table.packId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tier => $composableBuilder(
      column: $table.tier, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordedAt => $composableBuilder(
      column: $table.recordedAt, builder: (column) => ColumnFilters(column));
}

class $$PackAccessTiersTableOrderingComposer
    extends Composer<_$AppDatabase, $PackAccessTiersTable> {
  $$PackAccessTiersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get packId => $composableBuilder(
      column: $table.packId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tier => $composableBuilder(
      column: $table.tier, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordedAt => $composableBuilder(
      column: $table.recordedAt, builder: (column) => ColumnOrderings(column));
}

class $$PackAccessTiersTableAnnotationComposer
    extends Composer<_$AppDatabase, $PackAccessTiersTable> {
  $$PackAccessTiersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get packId =>
      $composableBuilder(column: $table.packId, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  GeneratedColumn<String> get recordedAt => $composableBuilder(
      column: $table.recordedAt, builder: (column) => column);
}

class $$PackAccessTiersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PackAccessTiersTable,
    PackAccessTier,
    $$PackAccessTiersTableFilterComposer,
    $$PackAccessTiersTableOrderingComposer,
    $$PackAccessTiersTableAnnotationComposer,
    $$PackAccessTiersTableCreateCompanionBuilder,
    $$PackAccessTiersTableUpdateCompanionBuilder,
    (
      PackAccessTier,
      BaseReferences<_$AppDatabase, $PackAccessTiersTable, PackAccessTier>
    ),
    PackAccessTier,
    PrefetchHooks Function()> {
  $$PackAccessTiersTableTableManager(
      _$AppDatabase db, $PackAccessTiersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PackAccessTiersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PackAccessTiersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PackAccessTiersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> packId = const Value.absent(),
            Value<String> tier = const Value.absent(),
            Value<String> recordedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PackAccessTiersCompanion(
            packId: packId,
            tier: tier,
            recordedAt: recordedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String packId,
            required String tier,
            required String recordedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              PackAccessTiersCompanion.insert(
            packId: packId,
            tier: tier,
            recordedAt: recordedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$PackAccessTiersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PackAccessTiersTable,
    PackAccessTier,
    $$PackAccessTiersTableFilterComposer,
    $$PackAccessTiersTableOrderingComposer,
    $$PackAccessTiersTableAnnotationComposer,
    $$PackAccessTiersTableCreateCompanionBuilder,
    $$PackAccessTiersTableUpdateCompanionBuilder,
    (
      PackAccessTier,
      BaseReferences<_$AppDatabase, $PackAccessTiersTable, PackAccessTier>
    ),
    PackAccessTier,
    PrefetchHooks Function()>;
typedef $$AccountSessionsTableCreateCompanionBuilder = AccountSessionsCompanion
    Function({
  Value<int> id,
  required String userId,
  Value<String?> email,
  required String refreshToken,
  required String signedInAt,
});
typedef $$AccountSessionsTableUpdateCompanionBuilder = AccountSessionsCompanion
    Function({
  Value<int> id,
  Value<String> userId,
  Value<String?> email,
  Value<String> refreshToken,
  Value<String> signedInAt,
});

class $$AccountSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountSessionsTable> {
  $$AccountSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get email => $composableBuilder(
      column: $table.email, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get refreshToken => $composableBuilder(
      column: $table.refreshToken, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get signedInAt => $composableBuilder(
      column: $table.signedInAt, builder: (column) => ColumnFilters(column));
}

class $$AccountSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountSessionsTable> {
  $$AccountSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get email => $composableBuilder(
      column: $table.email, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get refreshToken => $composableBuilder(
      column: $table.refreshToken,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get signedInAt => $composableBuilder(
      column: $table.signedInAt, builder: (column) => ColumnOrderings(column));
}

class $$AccountSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountSessionsTable> {
  $$AccountSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get email =>
      $composableBuilder(column: $table.email, builder: (column) => column);

  GeneratedColumn<String> get refreshToken => $composableBuilder(
      column: $table.refreshToken, builder: (column) => column);

  GeneratedColumn<String> get signedInAt => $composableBuilder(
      column: $table.signedInAt, builder: (column) => column);
}

class $$AccountSessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AccountSessionsTable,
    AccountSession,
    $$AccountSessionsTableFilterComposer,
    $$AccountSessionsTableOrderingComposer,
    $$AccountSessionsTableAnnotationComposer,
    $$AccountSessionsTableCreateCompanionBuilder,
    $$AccountSessionsTableUpdateCompanionBuilder,
    (
      AccountSession,
      BaseReferences<_$AppDatabase, $AccountSessionsTable, AccountSession>
    ),
    AccountSession,
    PrefetchHooks Function()> {
  $$AccountSessionsTableTableManager(
      _$AppDatabase db, $AccountSessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> userId = const Value.absent(),
            Value<String?> email = const Value.absent(),
            Value<String> refreshToken = const Value.absent(),
            Value<String> signedInAt = const Value.absent(),
          }) =>
              AccountSessionsCompanion(
            id: id,
            userId: userId,
            email: email,
            refreshToken: refreshToken,
            signedInAt: signedInAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String userId,
            Value<String?> email = const Value.absent(),
            required String refreshToken,
            required String signedInAt,
          }) =>
              AccountSessionsCompanion.insert(
            id: id,
            userId: userId,
            email: email,
            refreshToken: refreshToken,
            signedInAt: signedInAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AccountSessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AccountSessionsTable,
    AccountSession,
    $$AccountSessionsTableFilterComposer,
    $$AccountSessionsTableOrderingComposer,
    $$AccountSessionsTableAnnotationComposer,
    $$AccountSessionsTableCreateCompanionBuilder,
    $$AccountSessionsTableUpdateCompanionBuilder,
    (
      AccountSession,
      BaseReferences<_$AppDatabase, $AccountSessionsTable, AccountSession>
    ),
    AccountSession,
    PrefetchHooks Function()>;
typedef $$AccountEntitlementsTableCreateCompanionBuilder
    = AccountEntitlementsCompanion Function({
  required String userId,
  required String productId,
  required String status,
  required String grantedAt,
  Value<String?> revokedAt,
  required String syncedAt,
  Value<int> rowid,
});
typedef $$AccountEntitlementsTableUpdateCompanionBuilder
    = AccountEntitlementsCompanion Function({
  Value<String> userId,
  Value<String> productId,
  Value<String> status,
  Value<String> grantedAt,
  Value<String?> revokedAt,
  Value<String> syncedAt,
  Value<int> rowid,
});

class $$AccountEntitlementsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountEntitlementsTable> {
  $$AccountEntitlementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get productId => $composableBuilder(
      column: $table.productId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get grantedAt => $composableBuilder(
      column: $table.grantedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get revokedAt => $composableBuilder(
      column: $table.revokedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));
}

class $$AccountEntitlementsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountEntitlementsTable> {
  $$AccountEntitlementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get productId => $composableBuilder(
      column: $table.productId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get grantedAt => $composableBuilder(
      column: $table.grantedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get revokedAt => $composableBuilder(
      column: $table.revokedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));
}

class $$AccountEntitlementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountEntitlementsTable> {
  $$AccountEntitlementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get productId =>
      $composableBuilder(column: $table.productId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get grantedAt =>
      $composableBuilder(column: $table.grantedAt, builder: (column) => column);

  GeneratedColumn<String> get revokedAt =>
      $composableBuilder(column: $table.revokedAt, builder: (column) => column);

  GeneratedColumn<String> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$AccountEntitlementsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $AccountEntitlementsTable,
    AccountEntitlement,
    $$AccountEntitlementsTableFilterComposer,
    $$AccountEntitlementsTableOrderingComposer,
    $$AccountEntitlementsTableAnnotationComposer,
    $$AccountEntitlementsTableCreateCompanionBuilder,
    $$AccountEntitlementsTableUpdateCompanionBuilder,
    (
      AccountEntitlement,
      BaseReferences<_$AppDatabase, $AccountEntitlementsTable,
          AccountEntitlement>
    ),
    AccountEntitlement,
    PrefetchHooks Function()> {
  $$AccountEntitlementsTableTableManager(
      _$AppDatabase db, $AccountEntitlementsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountEntitlementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountEntitlementsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountEntitlementsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> userId = const Value.absent(),
            Value<String> productId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> grantedAt = const Value.absent(),
            Value<String?> revokedAt = const Value.absent(),
            Value<String> syncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              AccountEntitlementsCompanion(
            userId: userId,
            productId: productId,
            status: status,
            grantedAt: grantedAt,
            revokedAt: revokedAt,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String userId,
            required String productId,
            required String status,
            required String grantedAt,
            Value<String?> revokedAt = const Value.absent(),
            required String syncedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              AccountEntitlementsCompanion.insert(
            userId: userId,
            productId: productId,
            status: status,
            grantedAt: grantedAt,
            revokedAt: revokedAt,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$AccountEntitlementsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $AccountEntitlementsTable,
    AccountEntitlement,
    $$AccountEntitlementsTableFilterComposer,
    $$AccountEntitlementsTableOrderingComposer,
    $$AccountEntitlementsTableAnnotationComposer,
    $$AccountEntitlementsTableCreateCompanionBuilder,
    $$AccountEntitlementsTableUpdateCompanionBuilder,
    (
      AccountEntitlement,
      BaseReferences<_$AppDatabase, $AccountEntitlementsTable,
          AccountEntitlement>
    ),
    AccountEntitlement,
    PrefetchHooks Function()>;
typedef $$DeviceKeysTableCreateCompanionBuilder = DeviceKeysCompanion Function({
  required String name,
  required String wrapped,
  required String createdAt,
  Value<int> rowid,
});
typedef $$DeviceKeysTableUpdateCompanionBuilder = DeviceKeysCompanion Function({
  Value<String> name,
  Value<String> wrapped,
  Value<String> createdAt,
  Value<int> rowid,
});

class $$DeviceKeysTableFilterComposer
    extends Composer<_$AppDatabase, $DeviceKeysTable> {
  $$DeviceKeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get wrapped => $composableBuilder(
      column: $table.wrapped, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$DeviceKeysTableOrderingComposer
    extends Composer<_$AppDatabase, $DeviceKeysTable> {
  $$DeviceKeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get wrapped => $composableBuilder(
      column: $table.wrapped, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$DeviceKeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $DeviceKeysTable> {
  $$DeviceKeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get wrapped =>
      $composableBuilder(column: $table.wrapped, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$DeviceKeysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $DeviceKeysTable,
    DeviceKey,
    $$DeviceKeysTableFilterComposer,
    $$DeviceKeysTableOrderingComposer,
    $$DeviceKeysTableAnnotationComposer,
    $$DeviceKeysTableCreateCompanionBuilder,
    $$DeviceKeysTableUpdateCompanionBuilder,
    (DeviceKey, BaseReferences<_$AppDatabase, $DeviceKeysTable, DeviceKey>),
    DeviceKey,
    PrefetchHooks Function()> {
  $$DeviceKeysTableTableManager(_$AppDatabase db, $DeviceKeysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeviceKeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeviceKeysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeviceKeysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> name = const Value.absent(),
            Value<String> wrapped = const Value.absent(),
            Value<String> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DeviceKeysCompanion(
            name: name,
            wrapped: wrapped,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String name,
            required String wrapped,
            required String createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              DeviceKeysCompanion.insert(
            name: name,
            wrapped: wrapped,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DeviceKeysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $DeviceKeysTable,
    DeviceKey,
    $$DeviceKeysTableFilterComposer,
    $$DeviceKeysTableOrderingComposer,
    $$DeviceKeysTableAnnotationComposer,
    $$DeviceKeysTableCreateCompanionBuilder,
    $$DeviceKeysTableUpdateCompanionBuilder,
    (DeviceKey, BaseReferences<_$AppDatabase, $DeviceKeysTable, DeviceKey>),
    DeviceKey,
    PrefetchHooks Function()>;
typedef $$ExamResultsTableCreateCompanionBuilder = ExamResultsCompanion
    Function({
  Value<int> id,
  required int examId,
  required String handedInAt,
  required String answersJson,
  required int correctCount,
  required int totalCount,
  required int secondsUsed,
});
typedef $$ExamResultsTableUpdateCompanionBuilder = ExamResultsCompanion
    Function({
  Value<int> id,
  Value<int> examId,
  Value<String> handedInAt,
  Value<String> answersJson,
  Value<int> correctCount,
  Value<int> totalCount,
  Value<int> secondsUsed,
});

final class $$ExamResultsTableReferences
    extends BaseReferences<_$AppDatabase, $ExamResultsTable, ExamResult> {
  $$ExamResultsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ExamsTable _examIdTable(_$AppDatabase db) =>
      db.exams.createAlias('exam_results__exam_id__exams__id');

  $$ExamsTableProcessedTableManager get examId {
    final $_column = $_itemColumn<int>('exam_id')!;

    final manager = $$ExamsTableTableManager($_db, $_db.exams)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_examIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$ExamResultsTableFilterComposer
    extends Composer<_$AppDatabase, $ExamResultsTable> {
  $$ExamResultsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get handedInAt => $composableBuilder(
      column: $table.handedInAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get answersJson => $composableBuilder(
      column: $table.answersJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get correctCount => $composableBuilder(
      column: $table.correctCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalCount => $composableBuilder(
      column: $table.totalCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get secondsUsed => $composableBuilder(
      column: $table.secondsUsed, builder: (column) => ColumnFilters(column));

  $$ExamsTableFilterComposer get examId {
    final $$ExamsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableFilterComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamResultsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamResultsTable> {
  $$ExamResultsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get handedInAt => $composableBuilder(
      column: $table.handedInAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get answersJson => $composableBuilder(
      column: $table.answersJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get correctCount => $composableBuilder(
      column: $table.correctCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalCount => $composableBuilder(
      column: $table.totalCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get secondsUsed => $composableBuilder(
      column: $table.secondsUsed, builder: (column) => ColumnOrderings(column));

  $$ExamsTableOrderingComposer get examId {
    final $$ExamsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableOrderingComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamResultsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamResultsTable> {
  $$ExamResultsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get handedInAt => $composableBuilder(
      column: $table.handedInAt, builder: (column) => column);

  GeneratedColumn<String> get answersJson => $composableBuilder(
      column: $table.answersJson, builder: (column) => column);

  GeneratedColumn<int> get correctCount => $composableBuilder(
      column: $table.correctCount, builder: (column) => column);

  GeneratedColumn<int> get totalCount => $composableBuilder(
      column: $table.totalCount, builder: (column) => column);

  GeneratedColumn<int> get secondsUsed => $composableBuilder(
      column: $table.secondsUsed, builder: (column) => column);

  $$ExamsTableAnnotationComposer get examId {
    final $$ExamsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.examId,
        referencedTable: $db.exams,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$ExamsTableAnnotationComposer(
              $db: $db,
              $table: $db.exams,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$ExamResultsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ExamResultsTable,
    ExamResult,
    $$ExamResultsTableFilterComposer,
    $$ExamResultsTableOrderingComposer,
    $$ExamResultsTableAnnotationComposer,
    $$ExamResultsTableCreateCompanionBuilder,
    $$ExamResultsTableUpdateCompanionBuilder,
    (ExamResult, $$ExamResultsTableReferences),
    ExamResult,
    PrefetchHooks Function({bool examId})> {
  $$ExamResultsTableTableManager(_$AppDatabase db, $ExamResultsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamResultsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamResultsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamResultsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> examId = const Value.absent(),
            Value<String> handedInAt = const Value.absent(),
            Value<String> answersJson = const Value.absent(),
            Value<int> correctCount = const Value.absent(),
            Value<int> totalCount = const Value.absent(),
            Value<int> secondsUsed = const Value.absent(),
          }) =>
              ExamResultsCompanion(
            id: id,
            examId: examId,
            handedInAt: handedInAt,
            answersJson: answersJson,
            correctCount: correctCount,
            totalCount: totalCount,
            secondsUsed: secondsUsed,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int examId,
            required String handedInAt,
            required String answersJson,
            required int correctCount,
            required int totalCount,
            required int secondsUsed,
          }) =>
              ExamResultsCompanion.insert(
            id: id,
            examId: examId,
            handedInAt: handedInAt,
            answersJson: answersJson,
            correctCount: correctCount,
            totalCount: totalCount,
            secondsUsed: secondsUsed,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$ExamResultsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({examId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (examId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.examId,
                    referencedTable:
                        $$ExamResultsTableReferences._examIdTable(db),
                    referencedColumn:
                        $$ExamResultsTableReferences._examIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$ExamResultsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ExamResultsTable,
    ExamResult,
    $$ExamResultsTableFilterComposer,
    $$ExamResultsTableOrderingComposer,
    $$ExamResultsTableAnnotationComposer,
    $$ExamResultsTableCreateCompanionBuilder,
    $$ExamResultsTableUpdateCompanionBuilder,
    (ExamResult, $$ExamResultsTableReferences),
    ExamResult,
    PrefetchHooks Function({bool examId})>;
typedef $$QuestionLinksTableCreateCompanionBuilder = QuestionLinksCompanion
    Function({
  Value<int> oldQuestionId,
  required int newQuestionId,
  Value<String?> choicesJson,
  required int correctChoiceIndex,
});
typedef $$QuestionLinksTableUpdateCompanionBuilder = QuestionLinksCompanion
    Function({
  Value<int> oldQuestionId,
  Value<int> newQuestionId,
  Value<String?> choicesJson,
  Value<int> correctChoiceIndex,
});

final class $$QuestionLinksTableReferences
    extends BaseReferences<_$AppDatabase, $QuestionLinksTable, QuestionLink> {
  $$QuestionLinksTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $QuestionsTable _oldQuestionIdTable(_$AppDatabase db) => db.questions
      .createAlias('question_links__old_question_id__questions__id');

  $$QuestionsTableProcessedTableManager get oldQuestionId {
    final $_column = $_itemColumn<int>('old_question_id')!;

    final manager = $$QuestionsTableTableManager($_db, $_db.questions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_oldQuestionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $QuestionsTable _newQuestionIdTable(_$AppDatabase db) => db.questions
      .createAlias('question_links__new_question_id__questions__id');

  $$QuestionsTableProcessedTableManager get newQuestionId {
    final $_column = $_itemColumn<int>('new_question_id')!;

    final manager = $$QuestionsTableTableManager($_db, $_db.questions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_newQuestionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$QuestionLinksTableFilterComposer
    extends Composer<_$AppDatabase, $QuestionLinksTable> {
  $$QuestionLinksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex,
      builder: (column) => ColumnFilters(column));

  $$QuestionsTableFilterComposer get oldQuestionId {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.oldQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableFilterComposer get newQuestionId {
    final $$QuestionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.newQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableFilterComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionLinksTableOrderingComposer
    extends Composer<_$AppDatabase, $QuestionLinksTable> {
  $$QuestionLinksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex,
      builder: (column) => ColumnOrderings(column));

  $$QuestionsTableOrderingComposer get oldQuestionId {
    final $$QuestionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.oldQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableOrderingComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableOrderingComposer get newQuestionId {
    final $$QuestionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.newQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableOrderingComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionLinksTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuestionLinksTable> {
  $$QuestionLinksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get choicesJson => $composableBuilder(
      column: $table.choicesJson, builder: (column) => column);

  GeneratedColumn<int> get correctChoiceIndex => $composableBuilder(
      column: $table.correctChoiceIndex, builder: (column) => column);

  $$QuestionsTableAnnotationComposer get oldQuestionId {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.oldQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$QuestionsTableAnnotationComposer get newQuestionId {
    final $$QuestionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.newQuestionId,
        referencedTable: $db.questions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$QuestionsTableAnnotationComposer(
              $db: $db,
              $table: $db.questions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$QuestionLinksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $QuestionLinksTable,
    QuestionLink,
    $$QuestionLinksTableFilterComposer,
    $$QuestionLinksTableOrderingComposer,
    $$QuestionLinksTableAnnotationComposer,
    $$QuestionLinksTableCreateCompanionBuilder,
    $$QuestionLinksTableUpdateCompanionBuilder,
    (QuestionLink, $$QuestionLinksTableReferences),
    QuestionLink,
    PrefetchHooks Function({bool oldQuestionId, bool newQuestionId})> {
  $$QuestionLinksTableTableManager(_$AppDatabase db, $QuestionLinksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestionLinksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestionLinksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestionLinksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> oldQuestionId = const Value.absent(),
            Value<int> newQuestionId = const Value.absent(),
            Value<String?> choicesJson = const Value.absent(),
            Value<int> correctChoiceIndex = const Value.absent(),
          }) =>
              QuestionLinksCompanion(
            oldQuestionId: oldQuestionId,
            newQuestionId: newQuestionId,
            choicesJson: choicesJson,
            correctChoiceIndex: correctChoiceIndex,
          ),
          createCompanionCallback: ({
            Value<int> oldQuestionId = const Value.absent(),
            required int newQuestionId,
            Value<String?> choicesJson = const Value.absent(),
            required int correctChoiceIndex,
          }) =>
              QuestionLinksCompanion.insert(
            oldQuestionId: oldQuestionId,
            newQuestionId: newQuestionId,
            choicesJson: choicesJson,
            correctChoiceIndex: correctChoiceIndex,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$QuestionLinksTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {oldQuestionId = false, newQuestionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (oldQuestionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.oldQuestionId,
                    referencedTable:
                        $$QuestionLinksTableReferences._oldQuestionIdTable(db),
                    referencedColumn: $$QuestionLinksTableReferences
                        ._oldQuestionIdTable(db)
                        .id,
                  ) as T;
                }
                if (newQuestionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.newQuestionId,
                    referencedTable:
                        $$QuestionLinksTableReferences._newQuestionIdTable(db),
                    referencedColumn: $$QuestionLinksTableReferences
                        ._newQuestionIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$QuestionLinksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $QuestionLinksTable,
    QuestionLink,
    $$QuestionLinksTableFilterComposer,
    $$QuestionLinksTableOrderingComposer,
    $$QuestionLinksTableAnnotationComposer,
    $$QuestionLinksTableCreateCompanionBuilder,
    $$QuestionLinksTableUpdateCompanionBuilder,
    (QuestionLink, $$QuestionLinksTableReferences),
    QuestionLink,
    PrefetchHooks Function({bool oldQuestionId, bool newQuestionId})>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$GradesTableTableManager get grades =>
      $$GradesTableTableManager(_db, _db.grades);
  $$StreamsTableTableManager get streams =>
      $$StreamsTableTableManager(_db, _db.streams);
  $$SubjectsTableTableManager get subjects =>
      $$SubjectsTableTableManager(_db, _db.subjects);
  $$ContentPacksTableTableManager get contentPacks =>
      $$ContentPacksTableTableManager(_db, _db.contentPacks);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db, _db.chapters);
  $$TopicsTableTableManager get topics =>
      $$TopicsTableTableManager(_db, _db.topics);
  $$QuestionsTableTableManager get questions =>
      $$QuestionsTableTableManager(_db, _db.questions);
  $$QuestionTopicsTableTableManager get questionTopics =>
      $$QuestionTopicsTableTableManager(_db, _db.questionTopics);
  $$ExamsTableTableManager get exams =>
      $$ExamsTableTableManager(_db, _db.exams);
  $$ExamQuestionsTableTableManager get examQuestions =>
      $$ExamQuestionsTableTableManager(_db, _db.examQuestions);
  $$ResourcesTableTableManager get resources =>
      $$ResourcesTableTableManager(_db, _db.resources);
  $$AttemptsTableTableManager get attempts =>
      $$AttemptsTableTableManager(_db, _db.attempts);
  $$InstallIdentitiesTableTableManager get installIdentities =>
      $$InstallIdentitiesTableTableManager(_db, _db.installIdentities);
  $$PaymentRequestsTableTableManager get paymentRequests =>
      $$PaymentRequestsTableTableManager(_db, _db.paymentRequests);
  $$EntitlementsTableTableManager get entitlements =>
      $$EntitlementsTableTableManager(_db, _db.entitlements);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$PackAccessTiersTableTableManager get packAccessTiers =>
      $$PackAccessTiersTableTableManager(_db, _db.packAccessTiers);
  $$AccountSessionsTableTableManager get accountSessions =>
      $$AccountSessionsTableTableManager(_db, _db.accountSessions);
  $$AccountEntitlementsTableTableManager get accountEntitlements =>
      $$AccountEntitlementsTableTableManager(_db, _db.accountEntitlements);
  $$DeviceKeysTableTableManager get deviceKeys =>
      $$DeviceKeysTableTableManager(_db, _db.deviceKeys);
  $$ExamResultsTableTableManager get examResults =>
      $$ExamResultsTableTableManager(_db, _db.examResults);
  $$QuestionLinksTableTableManager get questionLinks =>
      $$QuestionLinksTableTableManager(_db, _db.questionLinks);
}
