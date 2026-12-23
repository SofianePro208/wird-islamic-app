// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SurahsTable extends Surahs with TableInfo<$SurahsTable, Surah> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SurahsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameTranslitMeta = const VerificationMeta(
    'nameTranslit',
  );
  @override
  late final GeneratedColumn<String> nameTranslit = GeneratedColumn<String>(
    'name_translit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revelationTypeMeta = const VerificationMeta(
    'revelationType',
  );
  @override
  late final GeneratedColumn<String> revelationType = GeneratedColumn<String>(
    'revelation_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ayahCountMeta = const VerificationMeta(
    'ayahCount',
  );
  @override
  late final GeneratedColumn<int> ayahCount = GeneratedColumn<int>(
    'ayah_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startPageMeta = const VerificationMeta(
    'startPage',
  );
  @override
  late final GeneratedColumn<int> startPage = GeneratedColumn<int>(
    'start_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nameAr,
    nameTranslit,
    revelationType,
    ayahCount,
    startPage,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'surahs';
  @override
  VerificationContext validateIntegrity(
    Insertable<Surah> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    } else if (isInserting) {
      context.missing(_nameArMeta);
    }
    if (data.containsKey('name_translit')) {
      context.handle(
        _nameTranslitMeta,
        nameTranslit.isAcceptableOrUnknown(
          data['name_translit']!,
          _nameTranslitMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nameTranslitMeta);
    }
    if (data.containsKey('revelation_type')) {
      context.handle(
        _revelationTypeMeta,
        revelationType.isAcceptableOrUnknown(
          data['revelation_type']!,
          _revelationTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_revelationTypeMeta);
    }
    if (data.containsKey('ayah_count')) {
      context.handle(
        _ayahCountMeta,
        ayahCount.isAcceptableOrUnknown(data['ayah_count']!, _ayahCountMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahCountMeta);
    }
    if (data.containsKey('start_page')) {
      context.handle(
        _startPageMeta,
        startPage.isAcceptableOrUnknown(data['start_page']!, _startPageMeta),
      );
    } else if (isInserting) {
      context.missing(_startPageMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Surah map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Surah(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      )!,
      nameTranslit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_translit'],
      )!,
      revelationType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}revelation_type'],
      )!,
      ayahCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah_count'],
      )!,
      startPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_page'],
      )!,
    );
  }

  @override
  $SurahsTable createAlias(String alias) {
    return $SurahsTable(attachedDatabase, alias);
  }
}

class Surah extends DataClass implements Insertable<Surah> {
  final int id;
  final String nameAr;
  final String nameTranslit;
  final String revelationType;
  final int ayahCount;
  final int startPage;
  const Surah({
    required this.id,
    required this.nameAr,
    required this.nameTranslit,
    required this.revelationType,
    required this.ayahCount,
    required this.startPage,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name_ar'] = Variable<String>(nameAr);
    map['name_translit'] = Variable<String>(nameTranslit);
    map['revelation_type'] = Variable<String>(revelationType);
    map['ayah_count'] = Variable<int>(ayahCount);
    map['start_page'] = Variable<int>(startPage);
    return map;
  }

  SurahsCompanion toCompanion(bool nullToAbsent) {
    return SurahsCompanion(
      id: Value(id),
      nameAr: Value(nameAr),
      nameTranslit: Value(nameTranslit),
      revelationType: Value(revelationType),
      ayahCount: Value(ayahCount),
      startPage: Value(startPage),
    );
  }

  factory Surah.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Surah(
      id: serializer.fromJson<int>(json['id']),
      nameAr: serializer.fromJson<String>(json['nameAr']),
      nameTranslit: serializer.fromJson<String>(json['nameTranslit']),
      revelationType: serializer.fromJson<String>(json['revelationType']),
      ayahCount: serializer.fromJson<int>(json['ayahCount']),
      startPage: serializer.fromJson<int>(json['startPage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nameAr': serializer.toJson<String>(nameAr),
      'nameTranslit': serializer.toJson<String>(nameTranslit),
      'revelationType': serializer.toJson<String>(revelationType),
      'ayahCount': serializer.toJson<int>(ayahCount),
      'startPage': serializer.toJson<int>(startPage),
    };
  }

  Surah copyWith({
    int? id,
    String? nameAr,
    String? nameTranslit,
    String? revelationType,
    int? ayahCount,
    int? startPage,
  }) => Surah(
    id: id ?? this.id,
    nameAr: nameAr ?? this.nameAr,
    nameTranslit: nameTranslit ?? this.nameTranslit,
    revelationType: revelationType ?? this.revelationType,
    ayahCount: ayahCount ?? this.ayahCount,
    startPage: startPage ?? this.startPage,
  );
  Surah copyWithCompanion(SurahsCompanion data) {
    return Surah(
      id: data.id.present ? data.id.value : this.id,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      nameTranslit: data.nameTranslit.present
          ? data.nameTranslit.value
          : this.nameTranslit,
      revelationType: data.revelationType.present
          ? data.revelationType.value
          : this.revelationType,
      ayahCount: data.ayahCount.present ? data.ayahCount.value : this.ayahCount,
      startPage: data.startPage.present ? data.startPage.value : this.startPage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Surah(')
          ..write('id: $id, ')
          ..write('nameAr: $nameAr, ')
          ..write('nameTranslit: $nameTranslit, ')
          ..write('revelationType: $revelationType, ')
          ..write('ayahCount: $ayahCount, ')
          ..write('startPage: $startPage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nameAr,
    nameTranslit,
    revelationType,
    ayahCount,
    startPage,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Surah &&
          other.id == this.id &&
          other.nameAr == this.nameAr &&
          other.nameTranslit == this.nameTranslit &&
          other.revelationType == this.revelationType &&
          other.ayahCount == this.ayahCount &&
          other.startPage == this.startPage);
}

class SurahsCompanion extends UpdateCompanion<Surah> {
  final Value<int> id;
  final Value<String> nameAr;
  final Value<String> nameTranslit;
  final Value<String> revelationType;
  final Value<int> ayahCount;
  final Value<int> startPage;
  const SurahsCompanion({
    this.id = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.nameTranslit = const Value.absent(),
    this.revelationType = const Value.absent(),
    this.ayahCount = const Value.absent(),
    this.startPage = const Value.absent(),
  });
  SurahsCompanion.insert({
    this.id = const Value.absent(),
    required String nameAr,
    required String nameTranslit,
    required String revelationType,
    required int ayahCount,
    required int startPage,
  }) : nameAr = Value(nameAr),
       nameTranslit = Value(nameTranslit),
       revelationType = Value(revelationType),
       ayahCount = Value(ayahCount),
       startPage = Value(startPage);
  static Insertable<Surah> custom({
    Expression<int>? id,
    Expression<String>? nameAr,
    Expression<String>? nameTranslit,
    Expression<String>? revelationType,
    Expression<int>? ayahCount,
    Expression<int>? startPage,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nameAr != null) 'name_ar': nameAr,
      if (nameTranslit != null) 'name_translit': nameTranslit,
      if (revelationType != null) 'revelation_type': revelationType,
      if (ayahCount != null) 'ayah_count': ayahCount,
      if (startPage != null) 'start_page': startPage,
    });
  }

  SurahsCompanion copyWith({
    Value<int>? id,
    Value<String>? nameAr,
    Value<String>? nameTranslit,
    Value<String>? revelationType,
    Value<int>? ayahCount,
    Value<int>? startPage,
  }) {
    return SurahsCompanion(
      id: id ?? this.id,
      nameAr: nameAr ?? this.nameAr,
      nameTranslit: nameTranslit ?? this.nameTranslit,
      revelationType: revelationType ?? this.revelationType,
      ayahCount: ayahCount ?? this.ayahCount,
      startPage: startPage ?? this.startPage,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (nameTranslit.present) {
      map['name_translit'] = Variable<String>(nameTranslit.value);
    }
    if (revelationType.present) {
      map['revelation_type'] = Variable<String>(revelationType.value);
    }
    if (ayahCount.present) {
      map['ayah_count'] = Variable<int>(ayahCount.value);
    }
    if (startPage.present) {
      map['start_page'] = Variable<int>(startPage.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SurahsCompanion(')
          ..write('id: $id, ')
          ..write('nameAr: $nameAr, ')
          ..write('nameTranslit: $nameTranslit, ')
          ..write('revelationType: $revelationType, ')
          ..write('ayahCount: $ayahCount, ')
          ..write('startPage: $startPage')
          ..write(')'))
        .toString();
  }
}

class $AyahsTable extends Ayahs with TableInfo<$AyahsTable, Ayah> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AyahsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _surahIdMeta = const VerificationMeta(
    'surahId',
  );
  @override
  late final GeneratedColumn<int> surahId = GeneratedColumn<int>(
    'surah_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES surahs (id)',
    ),
  );
  static const VerificationMeta _ayahNumberMeta = const VerificationMeta(
    'ayahNumber',
  );
  @override
  late final GeneratedColumn<int> ayahNumber = GeneratedColumn<int>(
    'ayah_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageNumberMeta = const VerificationMeta(
    'pageNumber',
  );
  @override
  late final GeneratedColumn<int> pageNumber = GeneratedColumn<int>(
    'page_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _juzNumberMeta = const VerificationMeta(
    'juzNumber',
  );
  @override
  late final GeneratedColumn<int> juzNumber = GeneratedColumn<int>(
    'juz_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hizbQuarterMeta = const VerificationMeta(
    'hizbQuarter',
  );
  @override
  late final GeneratedColumn<int> hizbQuarter = GeneratedColumn<int>(
    'hizb_quarter',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSajdahMeta = const VerificationMeta(
    'isSajdah',
  );
  @override
  late final GeneratedColumn<bool> isSajdah = GeneratedColumn<bool>(
    'is_sajdah',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_sajdah" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _textUthmaniMeta = const VerificationMeta(
    'textUthmani',
  );
  @override
  late final GeneratedColumn<String> textUthmani = GeneratedColumn<String>(
    'text_uthmani',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _textSimpleCleanMeta = const VerificationMeta(
    'textSimpleClean',
  );
  @override
  late final GeneratedColumn<String> textSimpleClean = GeneratedColumn<String>(
    'text_simple_clean',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _textNormalizedMeta = const VerificationMeta(
    'textNormalized',
  );
  @override
  late final GeneratedColumn<String> textNormalized = GeneratedColumn<String>(
    'text_normalized',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    surahId,
    ayahNumber,
    pageNumber,
    juzNumber,
    hizbQuarter,
    isSajdah,
    textUthmani,
    textSimpleClean,
    textNormalized,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ayahs';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ayah> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('surah_id')) {
      context.handle(
        _surahIdMeta,
        surahId.isAcceptableOrUnknown(data['surah_id']!, _surahIdMeta),
      );
    } else if (isInserting) {
      context.missing(_surahIdMeta);
    }
    if (data.containsKey('ayah_number')) {
      context.handle(
        _ayahNumberMeta,
        ayahNumber.isAcceptableOrUnknown(data['ayah_number']!, _ayahNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahNumberMeta);
    }
    if (data.containsKey('page_number')) {
      context.handle(
        _pageNumberMeta,
        pageNumber.isAcceptableOrUnknown(data['page_number']!, _pageNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_pageNumberMeta);
    }
    if (data.containsKey('juz_number')) {
      context.handle(
        _juzNumberMeta,
        juzNumber.isAcceptableOrUnknown(data['juz_number']!, _juzNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_juzNumberMeta);
    }
    if (data.containsKey('hizb_quarter')) {
      context.handle(
        _hizbQuarterMeta,
        hizbQuarter.isAcceptableOrUnknown(
          data['hizb_quarter']!,
          _hizbQuarterMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hizbQuarterMeta);
    }
    if (data.containsKey('is_sajdah')) {
      context.handle(
        _isSajdahMeta,
        isSajdah.isAcceptableOrUnknown(data['is_sajdah']!, _isSajdahMeta),
      );
    }
    if (data.containsKey('text_uthmani')) {
      context.handle(
        _textUthmaniMeta,
        textUthmani.isAcceptableOrUnknown(
          data['text_uthmani']!,
          _textUthmaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_textUthmaniMeta);
    }
    if (data.containsKey('text_simple_clean')) {
      context.handle(
        _textSimpleCleanMeta,
        textSimpleClean.isAcceptableOrUnknown(
          data['text_simple_clean']!,
          _textSimpleCleanMeta,
        ),
      );
    }
    if (data.containsKey('text_normalized')) {
      context.handle(
        _textNormalizedMeta,
        textNormalized.isAcceptableOrUnknown(
          data['text_normalized']!,
          _textNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_textNormalizedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {surahId, ayahNumber},
  ];
  @override
  Ayah map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ayah(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      surahId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_id'],
      )!,
      ayahNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah_number'],
      )!,
      pageNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_number'],
      )!,
      juzNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}juz_number'],
      )!,
      hizbQuarter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hizb_quarter'],
      )!,
      isSajdah: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_sajdah'],
      )!,
      textUthmani: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_uthmani'],
      )!,
      textSimpleClean: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_simple_clean'],
      )!,
      textNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_normalized'],
      )!,
    );
  }

  @override
  $AyahsTable createAlias(String alias) {
    return $AyahsTable(attachedDatabase, alias);
  }
}

class Ayah extends DataClass implements Insertable<Ayah> {
  final int id;
  final int surahId;
  final int ayahNumber;
  final int pageNumber;
  final int juzNumber;
  final int hizbQuarter;
  final bool isSajdah;
  final String textUthmani;
  final String textSimpleClean;
  final String textNormalized;
  const Ayah({
    required this.id,
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbQuarter,
    required this.isSajdah,
    required this.textUthmani,
    required this.textSimpleClean,
    required this.textNormalized,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['surah_id'] = Variable<int>(surahId);
    map['ayah_number'] = Variable<int>(ayahNumber);
    map['page_number'] = Variable<int>(pageNumber);
    map['juz_number'] = Variable<int>(juzNumber);
    map['hizb_quarter'] = Variable<int>(hizbQuarter);
    map['is_sajdah'] = Variable<bool>(isSajdah);
    map['text_uthmani'] = Variable<String>(textUthmani);
    map['text_simple_clean'] = Variable<String>(textSimpleClean);
    map['text_normalized'] = Variable<String>(textNormalized);
    return map;
  }

  AyahsCompanion toCompanion(bool nullToAbsent) {
    return AyahsCompanion(
      id: Value(id),
      surahId: Value(surahId),
      ayahNumber: Value(ayahNumber),
      pageNumber: Value(pageNumber),
      juzNumber: Value(juzNumber),
      hizbQuarter: Value(hizbQuarter),
      isSajdah: Value(isSajdah),
      textUthmani: Value(textUthmani),
      textSimpleClean: Value(textSimpleClean),
      textNormalized: Value(textNormalized),
    );
  }

  factory Ayah.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ayah(
      id: serializer.fromJson<int>(json['id']),
      surahId: serializer.fromJson<int>(json['surahId']),
      ayahNumber: serializer.fromJson<int>(json['ayahNumber']),
      pageNumber: serializer.fromJson<int>(json['pageNumber']),
      juzNumber: serializer.fromJson<int>(json['juzNumber']),
      hizbQuarter: serializer.fromJson<int>(json['hizbQuarter']),
      isSajdah: serializer.fromJson<bool>(json['isSajdah']),
      textUthmani: serializer.fromJson<String>(json['textUthmani']),
      textSimpleClean: serializer.fromJson<String>(json['textSimpleClean']),
      textNormalized: serializer.fromJson<String>(json['textNormalized']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'surahId': serializer.toJson<int>(surahId),
      'ayahNumber': serializer.toJson<int>(ayahNumber),
      'pageNumber': serializer.toJson<int>(pageNumber),
      'juzNumber': serializer.toJson<int>(juzNumber),
      'hizbQuarter': serializer.toJson<int>(hizbQuarter),
      'isSajdah': serializer.toJson<bool>(isSajdah),
      'textUthmani': serializer.toJson<String>(textUthmani),
      'textSimpleClean': serializer.toJson<String>(textSimpleClean),
      'textNormalized': serializer.toJson<String>(textNormalized),
    };
  }

  Ayah copyWith({
    int? id,
    int? surahId,
    int? ayahNumber,
    int? pageNumber,
    int? juzNumber,
    int? hizbQuarter,
    bool? isSajdah,
    String? textUthmani,
    String? textSimpleClean,
    String? textNormalized,
  }) => Ayah(
    id: id ?? this.id,
    surahId: surahId ?? this.surahId,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    pageNumber: pageNumber ?? this.pageNumber,
    juzNumber: juzNumber ?? this.juzNumber,
    hizbQuarter: hizbQuarter ?? this.hizbQuarter,
    isSajdah: isSajdah ?? this.isSajdah,
    textUthmani: textUthmani ?? this.textUthmani,
    textSimpleClean: textSimpleClean ?? this.textSimpleClean,
    textNormalized: textNormalized ?? this.textNormalized,
  );
  Ayah copyWithCompanion(AyahsCompanion data) {
    return Ayah(
      id: data.id.present ? data.id.value : this.id,
      surahId: data.surahId.present ? data.surahId.value : this.surahId,
      ayahNumber: data.ayahNumber.present
          ? data.ayahNumber.value
          : this.ayahNumber,
      pageNumber: data.pageNumber.present
          ? data.pageNumber.value
          : this.pageNumber,
      juzNumber: data.juzNumber.present ? data.juzNumber.value : this.juzNumber,
      hizbQuarter: data.hizbQuarter.present
          ? data.hizbQuarter.value
          : this.hizbQuarter,
      isSajdah: data.isSajdah.present ? data.isSajdah.value : this.isSajdah,
      textUthmani: data.textUthmani.present
          ? data.textUthmani.value
          : this.textUthmani,
      textSimpleClean: data.textSimpleClean.present
          ? data.textSimpleClean.value
          : this.textSimpleClean,
      textNormalized: data.textNormalized.present
          ? data.textNormalized.value
          : this.textNormalized,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ayah(')
          ..write('id: $id, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('juzNumber: $juzNumber, ')
          ..write('hizbQuarter: $hizbQuarter, ')
          ..write('isSajdah: $isSajdah, ')
          ..write('textUthmani: $textUthmani, ')
          ..write('textSimpleClean: $textSimpleClean, ')
          ..write('textNormalized: $textNormalized')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    surahId,
    ayahNumber,
    pageNumber,
    juzNumber,
    hizbQuarter,
    isSajdah,
    textUthmani,
    textSimpleClean,
    textNormalized,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ayah &&
          other.id == this.id &&
          other.surahId == this.surahId &&
          other.ayahNumber == this.ayahNumber &&
          other.pageNumber == this.pageNumber &&
          other.juzNumber == this.juzNumber &&
          other.hizbQuarter == this.hizbQuarter &&
          other.isSajdah == this.isSajdah &&
          other.textUthmani == this.textUthmani &&
          other.textSimpleClean == this.textSimpleClean &&
          other.textNormalized == this.textNormalized);
}

class AyahsCompanion extends UpdateCompanion<Ayah> {
  final Value<int> id;
  final Value<int> surahId;
  final Value<int> ayahNumber;
  final Value<int> pageNumber;
  final Value<int> juzNumber;
  final Value<int> hizbQuarter;
  final Value<bool> isSajdah;
  final Value<String> textUthmani;
  final Value<String> textSimpleClean;
  final Value<String> textNormalized;
  const AyahsCompanion({
    this.id = const Value.absent(),
    this.surahId = const Value.absent(),
    this.ayahNumber = const Value.absent(),
    this.pageNumber = const Value.absent(),
    this.juzNumber = const Value.absent(),
    this.hizbQuarter = const Value.absent(),
    this.isSajdah = const Value.absent(),
    this.textUthmani = const Value.absent(),
    this.textSimpleClean = const Value.absent(),
    this.textNormalized = const Value.absent(),
  });
  AyahsCompanion.insert({
    this.id = const Value.absent(),
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int juzNumber,
    required int hizbQuarter,
    this.isSajdah = const Value.absent(),
    required String textUthmani,
    this.textSimpleClean = const Value.absent(),
    required String textNormalized,
  }) : surahId = Value(surahId),
       ayahNumber = Value(ayahNumber),
       pageNumber = Value(pageNumber),
       juzNumber = Value(juzNumber),
       hizbQuarter = Value(hizbQuarter),
       textUthmani = Value(textUthmani),
       textNormalized = Value(textNormalized);
  static Insertable<Ayah> custom({
    Expression<int>? id,
    Expression<int>? surahId,
    Expression<int>? ayahNumber,
    Expression<int>? pageNumber,
    Expression<int>? juzNumber,
    Expression<int>? hizbQuarter,
    Expression<bool>? isSajdah,
    Expression<String>? textUthmani,
    Expression<String>? textSimpleClean,
    Expression<String>? textNormalized,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (surahId != null) 'surah_id': surahId,
      if (ayahNumber != null) 'ayah_number': ayahNumber,
      if (pageNumber != null) 'page_number': pageNumber,
      if (juzNumber != null) 'juz_number': juzNumber,
      if (hizbQuarter != null) 'hizb_quarter': hizbQuarter,
      if (isSajdah != null) 'is_sajdah': isSajdah,
      if (textUthmani != null) 'text_uthmani': textUthmani,
      if (textSimpleClean != null) 'text_simple_clean': textSimpleClean,
      if (textNormalized != null) 'text_normalized': textNormalized,
    });
  }

  AyahsCompanion copyWith({
    Value<int>? id,
    Value<int>? surahId,
    Value<int>? ayahNumber,
    Value<int>? pageNumber,
    Value<int>? juzNumber,
    Value<int>? hizbQuarter,
    Value<bool>? isSajdah,
    Value<String>? textUthmani,
    Value<String>? textSimpleClean,
    Value<String>? textNormalized,
  }) {
    return AyahsCompanion(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      juzNumber: juzNumber ?? this.juzNumber,
      hizbQuarter: hizbQuarter ?? this.hizbQuarter,
      isSajdah: isSajdah ?? this.isSajdah,
      textUthmani: textUthmani ?? this.textUthmani,
      textSimpleClean: textSimpleClean ?? this.textSimpleClean,
      textNormalized: textNormalized ?? this.textNormalized,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (surahId.present) {
      map['surah_id'] = Variable<int>(surahId.value);
    }
    if (ayahNumber.present) {
      map['ayah_number'] = Variable<int>(ayahNumber.value);
    }
    if (pageNumber.present) {
      map['page_number'] = Variable<int>(pageNumber.value);
    }
    if (juzNumber.present) {
      map['juz_number'] = Variable<int>(juzNumber.value);
    }
    if (hizbQuarter.present) {
      map['hizb_quarter'] = Variable<int>(hizbQuarter.value);
    }
    if (isSajdah.present) {
      map['is_sajdah'] = Variable<bool>(isSajdah.value);
    }
    if (textUthmani.present) {
      map['text_uthmani'] = Variable<String>(textUthmani.value);
    }
    if (textSimpleClean.present) {
      map['text_simple_clean'] = Variable<String>(textSimpleClean.value);
    }
    if (textNormalized.present) {
      map['text_normalized'] = Variable<String>(textNormalized.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AyahsCompanion(')
          ..write('id: $id, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('juzNumber: $juzNumber, ')
          ..write('hizbQuarter: $hizbQuarter, ')
          ..write('isSajdah: $isSajdah, ')
          ..write('textUthmani: $textUthmani, ')
          ..write('textSimpleClean: $textSimpleClean, ')
          ..write('textNormalized: $textNormalized')
          ..write(')'))
        .toString();
  }
}

class $WarshAyahsTable extends WarshAyahs
    with TableInfo<$WarshAyahsTable, WarshAyah> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WarshAyahsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _surahIdMeta = const VerificationMeta(
    'surahId',
  );
  @override
  late final GeneratedColumn<int> surahId = GeneratedColumn<int>(
    'surah_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES surahs (id)',
    ),
  );
  static const VerificationMeta _ayahNumberMeta = const VerificationMeta(
    'ayahNumber',
  );
  @override
  late final GeneratedColumn<int> ayahNumber = GeneratedColumn<int>(
    'ayah_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageNumberMeta = const VerificationMeta(
    'pageNumber',
  );
  @override
  late final GeneratedColumn<int> pageNumber = GeneratedColumn<int>(
    'page_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _juzNumberMeta = const VerificationMeta(
    'juzNumber',
  );
  @override
  late final GeneratedColumn<int> juzNumber = GeneratedColumn<int>(
    'juz_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hizbQuarterMeta = const VerificationMeta(
    'hizbQuarter',
  );
  @override
  late final GeneratedColumn<int> hizbQuarter = GeneratedColumn<int>(
    'hizb_quarter',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSajdahMeta = const VerificationMeta(
    'isSajdah',
  );
  @override
  late final GeneratedColumn<bool> isSajdah = GeneratedColumn<bool>(
    'is_sajdah',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_sajdah" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _textUthmaniMeta = const VerificationMeta(
    'textUthmani',
  );
  @override
  late final GeneratedColumn<String> textUthmani = GeneratedColumn<String>(
    'text_uthmani',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _textSimpleCleanMeta = const VerificationMeta(
    'textSimpleClean',
  );
  @override
  late final GeneratedColumn<String> textSimpleClean = GeneratedColumn<String>(
    'text_simple_clean',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _textNormalizedMeta = const VerificationMeta(
    'textNormalized',
  );
  @override
  late final GeneratedColumn<String> textNormalized = GeneratedColumn<String>(
    'text_normalized',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hafsRefJsonMeta = const VerificationMeta(
    'hafsRefJson',
  );
  @override
  late final GeneratedColumn<String> hafsRefJson = GeneratedColumn<String>(
    'hafs_ref_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    surahId,
    ayahNumber,
    pageNumber,
    juzNumber,
    hizbQuarter,
    isSajdah,
    textUthmani,
    textSimpleClean,
    textNormalized,
    hafsRefJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'warsh_ayahs';
  @override
  VerificationContext validateIntegrity(
    Insertable<WarshAyah> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('surah_id')) {
      context.handle(
        _surahIdMeta,
        surahId.isAcceptableOrUnknown(data['surah_id']!, _surahIdMeta),
      );
    } else if (isInserting) {
      context.missing(_surahIdMeta);
    }
    if (data.containsKey('ayah_number')) {
      context.handle(
        _ayahNumberMeta,
        ayahNumber.isAcceptableOrUnknown(data['ayah_number']!, _ayahNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahNumberMeta);
    }
    if (data.containsKey('page_number')) {
      context.handle(
        _pageNumberMeta,
        pageNumber.isAcceptableOrUnknown(data['page_number']!, _pageNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_pageNumberMeta);
    }
    if (data.containsKey('juz_number')) {
      context.handle(
        _juzNumberMeta,
        juzNumber.isAcceptableOrUnknown(data['juz_number']!, _juzNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_juzNumberMeta);
    }
    if (data.containsKey('hizb_quarter')) {
      context.handle(
        _hizbQuarterMeta,
        hizbQuarter.isAcceptableOrUnknown(
          data['hizb_quarter']!,
          _hizbQuarterMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hizbQuarterMeta);
    }
    if (data.containsKey('is_sajdah')) {
      context.handle(
        _isSajdahMeta,
        isSajdah.isAcceptableOrUnknown(data['is_sajdah']!, _isSajdahMeta),
      );
    }
    if (data.containsKey('text_uthmani')) {
      context.handle(
        _textUthmaniMeta,
        textUthmani.isAcceptableOrUnknown(
          data['text_uthmani']!,
          _textUthmaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_textUthmaniMeta);
    }
    if (data.containsKey('text_simple_clean')) {
      context.handle(
        _textSimpleCleanMeta,
        textSimpleClean.isAcceptableOrUnknown(
          data['text_simple_clean']!,
          _textSimpleCleanMeta,
        ),
      );
    }
    if (data.containsKey('text_normalized')) {
      context.handle(
        _textNormalizedMeta,
        textNormalized.isAcceptableOrUnknown(
          data['text_normalized']!,
          _textNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_textNormalizedMeta);
    }
    if (data.containsKey('hafs_ref_json')) {
      context.handle(
        _hafsRefJsonMeta,
        hafsRefJson.isAcceptableOrUnknown(
          data['hafs_ref_json']!,
          _hafsRefJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {surahId, ayahNumber},
  ];
  @override
  WarshAyah map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WarshAyah(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      surahId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_id'],
      )!,
      ayahNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah_number'],
      )!,
      pageNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_number'],
      )!,
      juzNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}juz_number'],
      )!,
      hizbQuarter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hizb_quarter'],
      )!,
      isSajdah: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_sajdah'],
      )!,
      textUthmani: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_uthmani'],
      )!,
      textSimpleClean: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_simple_clean'],
      )!,
      textNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text_normalized'],
      )!,
      hafsRefJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hafs_ref_json'],
      )!,
    );
  }

  @override
  $WarshAyahsTable createAlias(String alias) {
    return $WarshAyahsTable(attachedDatabase, alias);
  }
}

class WarshAyah extends DataClass implements Insertable<WarshAyah> {
  final int id;
  final int surahId;
  final int ayahNumber;
  final int pageNumber;
  final int juzNumber;
  final int hizbQuarter;
  final bool isSajdah;
  final String textUthmani;
  final String textSimpleClean;
  final String textNormalized;
  final String hafsRefJson;
  const WarshAyah({
    required this.id,
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbQuarter,
    required this.isSajdah,
    required this.textUthmani,
    required this.textSimpleClean,
    required this.textNormalized,
    required this.hafsRefJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['surah_id'] = Variable<int>(surahId);
    map['ayah_number'] = Variable<int>(ayahNumber);
    map['page_number'] = Variable<int>(pageNumber);
    map['juz_number'] = Variable<int>(juzNumber);
    map['hizb_quarter'] = Variable<int>(hizbQuarter);
    map['is_sajdah'] = Variable<bool>(isSajdah);
    map['text_uthmani'] = Variable<String>(textUthmani);
    map['text_simple_clean'] = Variable<String>(textSimpleClean);
    map['text_normalized'] = Variable<String>(textNormalized);
    map['hafs_ref_json'] = Variable<String>(hafsRefJson);
    return map;
  }

  WarshAyahsCompanion toCompanion(bool nullToAbsent) {
    return WarshAyahsCompanion(
      id: Value(id),
      surahId: Value(surahId),
      ayahNumber: Value(ayahNumber),
      pageNumber: Value(pageNumber),
      juzNumber: Value(juzNumber),
      hizbQuarter: Value(hizbQuarter),
      isSajdah: Value(isSajdah),
      textUthmani: Value(textUthmani),
      textSimpleClean: Value(textSimpleClean),
      textNormalized: Value(textNormalized),
      hafsRefJson: Value(hafsRefJson),
    );
  }

  factory WarshAyah.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WarshAyah(
      id: serializer.fromJson<int>(json['id']),
      surahId: serializer.fromJson<int>(json['surahId']),
      ayahNumber: serializer.fromJson<int>(json['ayahNumber']),
      pageNumber: serializer.fromJson<int>(json['pageNumber']),
      juzNumber: serializer.fromJson<int>(json['juzNumber']),
      hizbQuarter: serializer.fromJson<int>(json['hizbQuarter']),
      isSajdah: serializer.fromJson<bool>(json['isSajdah']),
      textUthmani: serializer.fromJson<String>(json['textUthmani']),
      textSimpleClean: serializer.fromJson<String>(json['textSimpleClean']),
      textNormalized: serializer.fromJson<String>(json['textNormalized']),
      hafsRefJson: serializer.fromJson<String>(json['hafsRefJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'surahId': serializer.toJson<int>(surahId),
      'ayahNumber': serializer.toJson<int>(ayahNumber),
      'pageNumber': serializer.toJson<int>(pageNumber),
      'juzNumber': serializer.toJson<int>(juzNumber),
      'hizbQuarter': serializer.toJson<int>(hizbQuarter),
      'isSajdah': serializer.toJson<bool>(isSajdah),
      'textUthmani': serializer.toJson<String>(textUthmani),
      'textSimpleClean': serializer.toJson<String>(textSimpleClean),
      'textNormalized': serializer.toJson<String>(textNormalized),
      'hafsRefJson': serializer.toJson<String>(hafsRefJson),
    };
  }

  WarshAyah copyWith({
    int? id,
    int? surahId,
    int? ayahNumber,
    int? pageNumber,
    int? juzNumber,
    int? hizbQuarter,
    bool? isSajdah,
    String? textUthmani,
    String? textSimpleClean,
    String? textNormalized,
    String? hafsRefJson,
  }) => WarshAyah(
    id: id ?? this.id,
    surahId: surahId ?? this.surahId,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    pageNumber: pageNumber ?? this.pageNumber,
    juzNumber: juzNumber ?? this.juzNumber,
    hizbQuarter: hizbQuarter ?? this.hizbQuarter,
    isSajdah: isSajdah ?? this.isSajdah,
    textUthmani: textUthmani ?? this.textUthmani,
    textSimpleClean: textSimpleClean ?? this.textSimpleClean,
    textNormalized: textNormalized ?? this.textNormalized,
    hafsRefJson: hafsRefJson ?? this.hafsRefJson,
  );
  WarshAyah copyWithCompanion(WarshAyahsCompanion data) {
    return WarshAyah(
      id: data.id.present ? data.id.value : this.id,
      surahId: data.surahId.present ? data.surahId.value : this.surahId,
      ayahNumber: data.ayahNumber.present
          ? data.ayahNumber.value
          : this.ayahNumber,
      pageNumber: data.pageNumber.present
          ? data.pageNumber.value
          : this.pageNumber,
      juzNumber: data.juzNumber.present ? data.juzNumber.value : this.juzNumber,
      hizbQuarter: data.hizbQuarter.present
          ? data.hizbQuarter.value
          : this.hizbQuarter,
      isSajdah: data.isSajdah.present ? data.isSajdah.value : this.isSajdah,
      textUthmani: data.textUthmani.present
          ? data.textUthmani.value
          : this.textUthmani,
      textSimpleClean: data.textSimpleClean.present
          ? data.textSimpleClean.value
          : this.textSimpleClean,
      textNormalized: data.textNormalized.present
          ? data.textNormalized.value
          : this.textNormalized,
      hafsRefJson: data.hafsRefJson.present
          ? data.hafsRefJson.value
          : this.hafsRefJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WarshAyah(')
          ..write('id: $id, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('juzNumber: $juzNumber, ')
          ..write('hizbQuarter: $hizbQuarter, ')
          ..write('isSajdah: $isSajdah, ')
          ..write('textUthmani: $textUthmani, ')
          ..write('textSimpleClean: $textSimpleClean, ')
          ..write('textNormalized: $textNormalized, ')
          ..write('hafsRefJson: $hafsRefJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    surahId,
    ayahNumber,
    pageNumber,
    juzNumber,
    hizbQuarter,
    isSajdah,
    textUthmani,
    textSimpleClean,
    textNormalized,
    hafsRefJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WarshAyah &&
          other.id == this.id &&
          other.surahId == this.surahId &&
          other.ayahNumber == this.ayahNumber &&
          other.pageNumber == this.pageNumber &&
          other.juzNumber == this.juzNumber &&
          other.hizbQuarter == this.hizbQuarter &&
          other.isSajdah == this.isSajdah &&
          other.textUthmani == this.textUthmani &&
          other.textSimpleClean == this.textSimpleClean &&
          other.textNormalized == this.textNormalized &&
          other.hafsRefJson == this.hafsRefJson);
}

class WarshAyahsCompanion extends UpdateCompanion<WarshAyah> {
  final Value<int> id;
  final Value<int> surahId;
  final Value<int> ayahNumber;
  final Value<int> pageNumber;
  final Value<int> juzNumber;
  final Value<int> hizbQuarter;
  final Value<bool> isSajdah;
  final Value<String> textUthmani;
  final Value<String> textSimpleClean;
  final Value<String> textNormalized;
  final Value<String> hafsRefJson;
  const WarshAyahsCompanion({
    this.id = const Value.absent(),
    this.surahId = const Value.absent(),
    this.ayahNumber = const Value.absent(),
    this.pageNumber = const Value.absent(),
    this.juzNumber = const Value.absent(),
    this.hizbQuarter = const Value.absent(),
    this.isSajdah = const Value.absent(),
    this.textUthmani = const Value.absent(),
    this.textSimpleClean = const Value.absent(),
    this.textNormalized = const Value.absent(),
    this.hafsRefJson = const Value.absent(),
  });
  WarshAyahsCompanion.insert({
    this.id = const Value.absent(),
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int juzNumber,
    required int hizbQuarter,
    this.isSajdah = const Value.absent(),
    required String textUthmani,
    this.textSimpleClean = const Value.absent(),
    required String textNormalized,
    this.hafsRefJson = const Value.absent(),
  }) : surahId = Value(surahId),
       ayahNumber = Value(ayahNumber),
       pageNumber = Value(pageNumber),
       juzNumber = Value(juzNumber),
       hizbQuarter = Value(hizbQuarter),
       textUthmani = Value(textUthmani),
       textNormalized = Value(textNormalized);
  static Insertable<WarshAyah> custom({
    Expression<int>? id,
    Expression<int>? surahId,
    Expression<int>? ayahNumber,
    Expression<int>? pageNumber,
    Expression<int>? juzNumber,
    Expression<int>? hizbQuarter,
    Expression<bool>? isSajdah,
    Expression<String>? textUthmani,
    Expression<String>? textSimpleClean,
    Expression<String>? textNormalized,
    Expression<String>? hafsRefJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (surahId != null) 'surah_id': surahId,
      if (ayahNumber != null) 'ayah_number': ayahNumber,
      if (pageNumber != null) 'page_number': pageNumber,
      if (juzNumber != null) 'juz_number': juzNumber,
      if (hizbQuarter != null) 'hizb_quarter': hizbQuarter,
      if (isSajdah != null) 'is_sajdah': isSajdah,
      if (textUthmani != null) 'text_uthmani': textUthmani,
      if (textSimpleClean != null) 'text_simple_clean': textSimpleClean,
      if (textNormalized != null) 'text_normalized': textNormalized,
      if (hafsRefJson != null) 'hafs_ref_json': hafsRefJson,
    });
  }

  WarshAyahsCompanion copyWith({
    Value<int>? id,
    Value<int>? surahId,
    Value<int>? ayahNumber,
    Value<int>? pageNumber,
    Value<int>? juzNumber,
    Value<int>? hizbQuarter,
    Value<bool>? isSajdah,
    Value<String>? textUthmani,
    Value<String>? textSimpleClean,
    Value<String>? textNormalized,
    Value<String>? hafsRefJson,
  }) {
    return WarshAyahsCompanion(
      id: id ?? this.id,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      juzNumber: juzNumber ?? this.juzNumber,
      hizbQuarter: hizbQuarter ?? this.hizbQuarter,
      isSajdah: isSajdah ?? this.isSajdah,
      textUthmani: textUthmani ?? this.textUthmani,
      textSimpleClean: textSimpleClean ?? this.textSimpleClean,
      textNormalized: textNormalized ?? this.textNormalized,
      hafsRefJson: hafsRefJson ?? this.hafsRefJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (surahId.present) {
      map['surah_id'] = Variable<int>(surahId.value);
    }
    if (ayahNumber.present) {
      map['ayah_number'] = Variable<int>(ayahNumber.value);
    }
    if (pageNumber.present) {
      map['page_number'] = Variable<int>(pageNumber.value);
    }
    if (juzNumber.present) {
      map['juz_number'] = Variable<int>(juzNumber.value);
    }
    if (hizbQuarter.present) {
      map['hizb_quarter'] = Variable<int>(hizbQuarter.value);
    }
    if (isSajdah.present) {
      map['is_sajdah'] = Variable<bool>(isSajdah.value);
    }
    if (textUthmani.present) {
      map['text_uthmani'] = Variable<String>(textUthmani.value);
    }
    if (textSimpleClean.present) {
      map['text_simple_clean'] = Variable<String>(textSimpleClean.value);
    }
    if (textNormalized.present) {
      map['text_normalized'] = Variable<String>(textNormalized.value);
    }
    if (hafsRefJson.present) {
      map['hafs_ref_json'] = Variable<String>(hafsRefJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WarshAyahsCompanion(')
          ..write('id: $id, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('juzNumber: $juzNumber, ')
          ..write('hizbQuarter: $hizbQuarter, ')
          ..write('isSajdah: $isSajdah, ')
          ..write('textUthmani: $textUthmani, ')
          ..write('textSimpleClean: $textSimpleClean, ')
          ..write('textNormalized: $textNormalized, ')
          ..write('hafsRefJson: $hafsRefJson')
          ..write(')'))
        .toString();
  }
}

class $AyahBookmarksTable extends AyahBookmarks
    with TableInfo<$AyahBookmarksTable, AyahBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AyahBookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _riwayahMeta = const VerificationMeta(
    'riwayah',
  );
  @override
  late final GeneratedColumn<String> riwayah = GeneratedColumn<String>(
    'riwayah',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('hafs'),
  );
  static const VerificationMeta _surahIdMeta = const VerificationMeta(
    'surahId',
  );
  @override
  late final GeneratedColumn<int> surahId = GeneratedColumn<int>(
    'surah_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES surahs (id)',
    ),
  );
  static const VerificationMeta _ayahNumberMeta = const VerificationMeta(
    'ayahNumber',
  );
  @override
  late final GeneratedColumn<int> ayahNumber = GeneratedColumn<int>(
    'ayah_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageNumberMeta = const VerificationMeta(
    'pageNumber',
  );
  @override
  late final GeneratedColumn<int> pageNumber = GeneratedColumn<int>(
    'page_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorHexMeta = const VerificationMeta(
    'colorHex',
  );
  @override
  late final GeneratedColumn<int> colorHex = GeneratedColumn<int>(
    'color_hex',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0xFF0F5C4D),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    riwayah,
    surahId,
    ayahNumber,
    pageNumber,
    colorHex,
    note,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ayah_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<AyahBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('riwayah')) {
      context.handle(
        _riwayahMeta,
        riwayah.isAcceptableOrUnknown(data['riwayah']!, _riwayahMeta),
      );
    }
    if (data.containsKey('surah_id')) {
      context.handle(
        _surahIdMeta,
        surahId.isAcceptableOrUnknown(data['surah_id']!, _surahIdMeta),
      );
    } else if (isInserting) {
      context.missing(_surahIdMeta);
    }
    if (data.containsKey('ayah_number')) {
      context.handle(
        _ayahNumberMeta,
        ayahNumber.isAcceptableOrUnknown(data['ayah_number']!, _ayahNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahNumberMeta);
    }
    if (data.containsKey('page_number')) {
      context.handle(
        _pageNumberMeta,
        pageNumber.isAcceptableOrUnknown(data['page_number']!, _pageNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_pageNumberMeta);
    }
    if (data.containsKey('color_hex')) {
      context.handle(
        _colorHexMeta,
        colorHex.isAcceptableOrUnknown(data['color_hex']!, _colorHexMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {riwayah, surahId, ayahNumber},
  ];
  @override
  AyahBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AyahBookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      riwayah: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}riwayah'],
      )!,
      surahId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_id'],
      )!,
      ayahNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah_number'],
      )!,
      pageNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_number'],
      )!,
      colorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_hex'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AyahBookmarksTable createAlias(String alias) {
    return $AyahBookmarksTable(attachedDatabase, alias);
  }
}

class AyahBookmark extends DataClass implements Insertable<AyahBookmark> {
  final int id;
  final String riwayah;
  final int surahId;
  final int ayahNumber;
  final int pageNumber;
  final int colorHex;
  final String note;
  final DateTime createdAt;
  const AyahBookmark({
    required this.id,
    required this.riwayah,
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.colorHex,
    required this.note,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['riwayah'] = Variable<String>(riwayah);
    map['surah_id'] = Variable<int>(surahId);
    map['ayah_number'] = Variable<int>(ayahNumber);
    map['page_number'] = Variable<int>(pageNumber);
    map['color_hex'] = Variable<int>(colorHex);
    map['note'] = Variable<String>(note);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  AyahBookmarksCompanion toCompanion(bool nullToAbsent) {
    return AyahBookmarksCompanion(
      id: Value(id),
      riwayah: Value(riwayah),
      surahId: Value(surahId),
      ayahNumber: Value(ayahNumber),
      pageNumber: Value(pageNumber),
      colorHex: Value(colorHex),
      note: Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory AyahBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AyahBookmark(
      id: serializer.fromJson<int>(json['id']),
      riwayah: serializer.fromJson<String>(json['riwayah']),
      surahId: serializer.fromJson<int>(json['surahId']),
      ayahNumber: serializer.fromJson<int>(json['ayahNumber']),
      pageNumber: serializer.fromJson<int>(json['pageNumber']),
      colorHex: serializer.fromJson<int>(json['colorHex']),
      note: serializer.fromJson<String>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'riwayah': serializer.toJson<String>(riwayah),
      'surahId': serializer.toJson<int>(surahId),
      'ayahNumber': serializer.toJson<int>(ayahNumber),
      'pageNumber': serializer.toJson<int>(pageNumber),
      'colorHex': serializer.toJson<int>(colorHex),
      'note': serializer.toJson<String>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AyahBookmark copyWith({
    int? id,
    String? riwayah,
    int? surahId,
    int? ayahNumber,
    int? pageNumber,
    int? colorHex,
    String? note,
    DateTime? createdAt,
  }) => AyahBookmark(
    id: id ?? this.id,
    riwayah: riwayah ?? this.riwayah,
    surahId: surahId ?? this.surahId,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    pageNumber: pageNumber ?? this.pageNumber,
    colorHex: colorHex ?? this.colorHex,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
  );
  AyahBookmark copyWithCompanion(AyahBookmarksCompanion data) {
    return AyahBookmark(
      id: data.id.present ? data.id.value : this.id,
      riwayah: data.riwayah.present ? data.riwayah.value : this.riwayah,
      surahId: data.surahId.present ? data.surahId.value : this.surahId,
      ayahNumber: data.ayahNumber.present
          ? data.ayahNumber.value
          : this.ayahNumber,
      pageNumber: data.pageNumber.present
          ? data.pageNumber.value
          : this.pageNumber,
      colorHex: data.colorHex.present ? data.colorHex.value : this.colorHex,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AyahBookmark(')
          ..write('id: $id, ')
          ..write('riwayah: $riwayah, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('colorHex: $colorHex, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    riwayah,
    surahId,
    ayahNumber,
    pageNumber,
    colorHex,
    note,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AyahBookmark &&
          other.id == this.id &&
          other.riwayah == this.riwayah &&
          other.surahId == this.surahId &&
          other.ayahNumber == this.ayahNumber &&
          other.pageNumber == this.pageNumber &&
          other.colorHex == this.colorHex &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class AyahBookmarksCompanion extends UpdateCompanion<AyahBookmark> {
  final Value<int> id;
  final Value<String> riwayah;
  final Value<int> surahId;
  final Value<int> ayahNumber;
  final Value<int> pageNumber;
  final Value<int> colorHex;
  final Value<String> note;
  final Value<DateTime> createdAt;
  const AyahBookmarksCompanion({
    this.id = const Value.absent(),
    this.riwayah = const Value.absent(),
    this.surahId = const Value.absent(),
    this.ayahNumber = const Value.absent(),
    this.pageNumber = const Value.absent(),
    this.colorHex = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  AyahBookmarksCompanion.insert({
    this.id = const Value.absent(),
    this.riwayah = const Value.absent(),
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    this.colorHex = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : surahId = Value(surahId),
       ayahNumber = Value(ayahNumber),
       pageNumber = Value(pageNumber);
  static Insertable<AyahBookmark> custom({
    Expression<int>? id,
    Expression<String>? riwayah,
    Expression<int>? surahId,
    Expression<int>? ayahNumber,
    Expression<int>? pageNumber,
    Expression<int>? colorHex,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (riwayah != null) 'riwayah': riwayah,
      if (surahId != null) 'surah_id': surahId,
      if (ayahNumber != null) 'ayah_number': ayahNumber,
      if (pageNumber != null) 'page_number': pageNumber,
      if (colorHex != null) 'color_hex': colorHex,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  AyahBookmarksCompanion copyWith({
    Value<int>? id,
    Value<String>? riwayah,
    Value<int>? surahId,
    Value<int>? ayahNumber,
    Value<int>? pageNumber,
    Value<int>? colorHex,
    Value<String>? note,
    Value<DateTime>? createdAt,
  }) {
    return AyahBookmarksCompanion(
      id: id ?? this.id,
      riwayah: riwayah ?? this.riwayah,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      colorHex: colorHex ?? this.colorHex,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (riwayah.present) {
      map['riwayah'] = Variable<String>(riwayah.value);
    }
    if (surahId.present) {
      map['surah_id'] = Variable<int>(surahId.value);
    }
    if (ayahNumber.present) {
      map['ayah_number'] = Variable<int>(ayahNumber.value);
    }
    if (pageNumber.present) {
      map['page_number'] = Variable<int>(pageNumber.value);
    }
    if (colorHex.present) {
      map['color_hex'] = Variable<int>(colorHex.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AyahBookmarksCompanion(')
          ..write('id: $id, ')
          ..write('riwayah: $riwayah, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('pageNumber: $pageNumber, ')
          ..write('colorHex: $colorHex, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $TafsirEntriesTable extends TafsirEntries
    with TableInfo<$TafsirEntriesTable, TafsirEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TafsirEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _editionSlugMeta = const VerificationMeta(
    'editionSlug',
  );
  @override
  late final GeneratedColumn<String> editionSlug = GeneratedColumn<String>(
    'edition_slug',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _surahIdMeta = const VerificationMeta(
    'surahId',
  );
  @override
  late final GeneratedColumn<int> surahId = GeneratedColumn<int>(
    'surah_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES surahs (id)',
    ),
  );
  static const VerificationMeta _ayahNumberMeta = const VerificationMeta(
    'ayahNumber',
  );
  @override
  late final GeneratedColumn<int> ayahNumber = GeneratedColumn<int>(
    'ayah_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cachedAtMeta = const VerificationMeta(
    'cachedAt',
  );
  @override
  late final GeneratedColumn<DateTime> cachedAt = GeneratedColumn<DateTime>(
    'cached_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    editionSlug,
    surahId,
    ayahNumber,
    content,
    cachedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tafsir_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<TafsirEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('edition_slug')) {
      context.handle(
        _editionSlugMeta,
        editionSlug.isAcceptableOrUnknown(
          data['edition_slug']!,
          _editionSlugMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_editionSlugMeta);
    }
    if (data.containsKey('surah_id')) {
      context.handle(
        _surahIdMeta,
        surahId.isAcceptableOrUnknown(data['surah_id']!, _surahIdMeta),
      );
    } else if (isInserting) {
      context.missing(_surahIdMeta);
    }
    if (data.containsKey('ayah_number')) {
      context.handle(
        _ayahNumberMeta,
        ayahNumber.isAcceptableOrUnknown(data['ayah_number']!, _ayahNumberMeta),
      );
    } else if (isInserting) {
      context.missing(_ayahNumberMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(
        _cachedAtMeta,
        cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {editionSlug, surahId, ayahNumber},
  ];
  @override
  TafsirEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TafsirEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      editionSlug: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edition_slug'],
      )!,
      surahId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_id'],
      )!,
      ayahNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayah_number'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      cachedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cached_at'],
      )!,
    );
  }

  @override
  $TafsirEntriesTable createAlias(String alias) {
    return $TafsirEntriesTable(attachedDatabase, alias);
  }
}

class TafsirEntry extends DataClass implements Insertable<TafsirEntry> {
  final int id;
  final String editionSlug;
  final int surahId;
  final int ayahNumber;
  final String content;
  final DateTime cachedAt;
  const TafsirEntry({
    required this.id,
    required this.editionSlug,
    required this.surahId,
    required this.ayahNumber,
    required this.content,
    required this.cachedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['edition_slug'] = Variable<String>(editionSlug);
    map['surah_id'] = Variable<int>(surahId);
    map['ayah_number'] = Variable<int>(ayahNumber);
    map['content'] = Variable<String>(content);
    map['cached_at'] = Variable<DateTime>(cachedAt);
    return map;
  }

  TafsirEntriesCompanion toCompanion(bool nullToAbsent) {
    return TafsirEntriesCompanion(
      id: Value(id),
      editionSlug: Value(editionSlug),
      surahId: Value(surahId),
      ayahNumber: Value(ayahNumber),
      content: Value(content),
      cachedAt: Value(cachedAt),
    );
  }

  factory TafsirEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TafsirEntry(
      id: serializer.fromJson<int>(json['id']),
      editionSlug: serializer.fromJson<String>(json['editionSlug']),
      surahId: serializer.fromJson<int>(json['surahId']),
      ayahNumber: serializer.fromJson<int>(json['ayahNumber']),
      content: serializer.fromJson<String>(json['content']),
      cachedAt: serializer.fromJson<DateTime>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'editionSlug': serializer.toJson<String>(editionSlug),
      'surahId': serializer.toJson<int>(surahId),
      'ayahNumber': serializer.toJson<int>(ayahNumber),
      'content': serializer.toJson<String>(content),
      'cachedAt': serializer.toJson<DateTime>(cachedAt),
    };
  }

  TafsirEntry copyWith({
    int? id,
    String? editionSlug,
    int? surahId,
    int? ayahNumber,
    String? content,
    DateTime? cachedAt,
  }) => TafsirEntry(
    id: id ?? this.id,
    editionSlug: editionSlug ?? this.editionSlug,
    surahId: surahId ?? this.surahId,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    content: content ?? this.content,
    cachedAt: cachedAt ?? this.cachedAt,
  );
  TafsirEntry copyWithCompanion(TafsirEntriesCompanion data) {
    return TafsirEntry(
      id: data.id.present ? data.id.value : this.id,
      editionSlug: data.editionSlug.present
          ? data.editionSlug.value
          : this.editionSlug,
      surahId: data.surahId.present ? data.surahId.value : this.surahId,
      ayahNumber: data.ayahNumber.present
          ? data.ayahNumber.value
          : this.ayahNumber,
      content: data.content.present ? data.content.value : this.content,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TafsirEntry(')
          ..write('id: $id, ')
          ..write('editionSlug: $editionSlug, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('content: $content, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, editionSlug, surahId, ayahNumber, content, cachedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TafsirEntry &&
          other.id == this.id &&
          other.editionSlug == this.editionSlug &&
          other.surahId == this.surahId &&
          other.ayahNumber == this.ayahNumber &&
          other.content == this.content &&
          other.cachedAt == this.cachedAt);
}

class TafsirEntriesCompanion extends UpdateCompanion<TafsirEntry> {
  final Value<int> id;
  final Value<String> editionSlug;
  final Value<int> surahId;
  final Value<int> ayahNumber;
  final Value<String> content;
  final Value<DateTime> cachedAt;
  const TafsirEntriesCompanion({
    this.id = const Value.absent(),
    this.editionSlug = const Value.absent(),
    this.surahId = const Value.absent(),
    this.ayahNumber = const Value.absent(),
    this.content = const Value.absent(),
    this.cachedAt = const Value.absent(),
  });
  TafsirEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String editionSlug,
    required int surahId,
    required int ayahNumber,
    required String content,
    this.cachedAt = const Value.absent(),
  }) : editionSlug = Value(editionSlug),
       surahId = Value(surahId),
       ayahNumber = Value(ayahNumber),
       content = Value(content);
  static Insertable<TafsirEntry> custom({
    Expression<int>? id,
    Expression<String>? editionSlug,
    Expression<int>? surahId,
    Expression<int>? ayahNumber,
    Expression<String>? content,
    Expression<DateTime>? cachedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (editionSlug != null) 'edition_slug': editionSlug,
      if (surahId != null) 'surah_id': surahId,
      if (ayahNumber != null) 'ayah_number': ayahNumber,
      if (content != null) 'content': content,
      if (cachedAt != null) 'cached_at': cachedAt,
    });
  }

  TafsirEntriesCompanion copyWith({
    Value<int>? id,
    Value<String>? editionSlug,
    Value<int>? surahId,
    Value<int>? ayahNumber,
    Value<String>? content,
    Value<DateTime>? cachedAt,
  }) {
    return TafsirEntriesCompanion(
      id: id ?? this.id,
      editionSlug: editionSlug ?? this.editionSlug,
      surahId: surahId ?? this.surahId,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      content: content ?? this.content,
      cachedAt: cachedAt ?? this.cachedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (editionSlug.present) {
      map['edition_slug'] = Variable<String>(editionSlug.value);
    }
    if (surahId.present) {
      map['surah_id'] = Variable<int>(surahId.value);
    }
    if (ayahNumber.present) {
      map['ayah_number'] = Variable<int>(ayahNumber.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<DateTime>(cachedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TafsirEntriesCompanion(')
          ..write('id: $id, ')
          ..write('editionSlug: $editionSlug, ')
          ..write('surahId: $surahId, ')
          ..write('ayahNumber: $ayahNumber, ')
          ..write('content: $content, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }
}

class $AdhkarCategoriesTable extends AdhkarCategories
    with TableInfo<$AdhkarCategoriesTable, AdhkarCategory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdhkarCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleArMeta = const VerificationMeta(
    'titleAr',
  );
  @override
  late final GeneratedColumn<String> titleAr = GeneratedColumn<String>(
    'title_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, titleAr, iconKey, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'adhkar_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<AdhkarCategory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title_ar')) {
      context.handle(
        _titleArMeta,
        titleAr.isAcceptableOrUnknown(data['title_ar']!, _titleArMeta),
      );
    } else if (isInserting) {
      context.missing(_titleArMeta);
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_iconKeyMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AdhkarCategory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AdhkarCategory(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      titleAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_ar'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $AdhkarCategoriesTable createAlias(String alias) {
    return $AdhkarCategoriesTable(attachedDatabase, alias);
  }
}

class AdhkarCategory extends DataClass implements Insertable<AdhkarCategory> {
  final int id;
  final String titleAr;
  final String iconKey;
  final int sortOrder;
  const AdhkarCategory({
    required this.id,
    required this.titleAr,
    required this.iconKey,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title_ar'] = Variable<String>(titleAr);
    map['icon_key'] = Variable<String>(iconKey);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  AdhkarCategoriesCompanion toCompanion(bool nullToAbsent) {
    return AdhkarCategoriesCompanion(
      id: Value(id),
      titleAr: Value(titleAr),
      iconKey: Value(iconKey),
      sortOrder: Value(sortOrder),
    );
  }

  factory AdhkarCategory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AdhkarCategory(
      id: serializer.fromJson<int>(json['id']),
      titleAr: serializer.fromJson<String>(json['titleAr']),
      iconKey: serializer.fromJson<String>(json['iconKey']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'titleAr': serializer.toJson<String>(titleAr),
      'iconKey': serializer.toJson<String>(iconKey),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  AdhkarCategory copyWith({
    int? id,
    String? titleAr,
    String? iconKey,
    int? sortOrder,
  }) => AdhkarCategory(
    id: id ?? this.id,
    titleAr: titleAr ?? this.titleAr,
    iconKey: iconKey ?? this.iconKey,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  AdhkarCategory copyWithCompanion(AdhkarCategoriesCompanion data) {
    return AdhkarCategory(
      id: data.id.present ? data.id.value : this.id,
      titleAr: data.titleAr.present ? data.titleAr.value : this.titleAr,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarCategory(')
          ..write('id: $id, ')
          ..write('titleAr: $titleAr, ')
          ..write('iconKey: $iconKey, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, titleAr, iconKey, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AdhkarCategory &&
          other.id == this.id &&
          other.titleAr == this.titleAr &&
          other.iconKey == this.iconKey &&
          other.sortOrder == this.sortOrder);
}

class AdhkarCategoriesCompanion extends UpdateCompanion<AdhkarCategory> {
  final Value<int> id;
  final Value<String> titleAr;
  final Value<String> iconKey;
  final Value<int> sortOrder;
  const AdhkarCategoriesCompanion({
    this.id = const Value.absent(),
    this.titleAr = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  AdhkarCategoriesCompanion.insert({
    this.id = const Value.absent(),
    required String titleAr,
    required String iconKey,
    required int sortOrder,
  }) : titleAr = Value(titleAr),
       iconKey = Value(iconKey),
       sortOrder = Value(sortOrder);
  static Insertable<AdhkarCategory> custom({
    Expression<int>? id,
    Expression<String>? titleAr,
    Expression<String>? iconKey,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (titleAr != null) 'title_ar': titleAr,
      if (iconKey != null) 'icon_key': iconKey,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  AdhkarCategoriesCompanion copyWith({
    Value<int>? id,
    Value<String>? titleAr,
    Value<String>? iconKey,
    Value<int>? sortOrder,
  }) {
    return AdhkarCategoriesCompanion(
      id: id ?? this.id,
      titleAr: titleAr ?? this.titleAr,
      iconKey: iconKey ?? this.iconKey,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (titleAr.present) {
      map['title_ar'] = Variable<String>(titleAr.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('titleAr: $titleAr, ')
          ..write('iconKey: $iconKey, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $AdhkarItemsTable extends AdhkarItems
    with TableInfo<$AdhkarItemsTable, AdhkarItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdhkarItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES adhkar_categories (id)',
    ),
  );
  static const VerificationMeta _contentArMeta = const VerificationMeta(
    'contentAr',
  );
  @override
  late final GeneratedColumn<String> contentAr = GeneratedColumn<String>(
    'content_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _referenceArMeta = const VerificationMeta(
    'referenceAr',
  );
  @override
  late final GeneratedColumn<String> referenceAr = GeneratedColumn<String>(
    'reference_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _virtueArMeta = const VerificationMeta(
    'virtueAr',
  );
  @override
  late final GeneratedColumn<String> virtueAr = GeneratedColumn<String>(
    'virtue_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _targetCountMeta = const VerificationMeta(
    'targetCount',
  );
  @override
  late final GeneratedColumn<int> targetCount = GeneratedColumn<int>(
    'target_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _currentCountMeta = const VerificationMeta(
    'currentCount',
  );
  @override
  late final GeneratedColumn<int> currentCount = GeneratedColumn<int>(
    'current_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastUpdatedDateMeta = const VerificationMeta(
    'lastUpdatedDate',
  );
  @override
  late final GeneratedColumn<String> lastUpdatedDate = GeneratedColumn<String>(
    'last_updated_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    categoryId,
    contentAr,
    referenceAr,
    virtueAr,
    targetCount,
    currentCount,
    lastUpdatedDate,
    isFavorite,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'adhkar_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<AdhkarItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('content_ar')) {
      context.handle(
        _contentArMeta,
        contentAr.isAcceptableOrUnknown(data['content_ar']!, _contentArMeta),
      );
    } else if (isInserting) {
      context.missing(_contentArMeta);
    }
    if (data.containsKey('reference_ar')) {
      context.handle(
        _referenceArMeta,
        referenceAr.isAcceptableOrUnknown(
          data['reference_ar']!,
          _referenceArMeta,
        ),
      );
    }
    if (data.containsKey('virtue_ar')) {
      context.handle(
        _virtueArMeta,
        virtueAr.isAcceptableOrUnknown(data['virtue_ar']!, _virtueArMeta),
      );
    }
    if (data.containsKey('target_count')) {
      context.handle(
        _targetCountMeta,
        targetCount.isAcceptableOrUnknown(
          data['target_count']!,
          _targetCountMeta,
        ),
      );
    }
    if (data.containsKey('current_count')) {
      context.handle(
        _currentCountMeta,
        currentCount.isAcceptableOrUnknown(
          data['current_count']!,
          _currentCountMeta,
        ),
      );
    }
    if (data.containsKey('last_updated_date')) {
      context.handle(
        _lastUpdatedDateMeta,
        lastUpdatedDate.isAcceptableOrUnknown(
          data['last_updated_date']!,
          _lastUpdatedDateMeta,
        ),
      );
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AdhkarItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AdhkarItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}category_id'],
      )!,
      contentAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_ar'],
      )!,
      referenceAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference_ar'],
      )!,
      virtueAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}virtue_ar'],
      )!,
      targetCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_count'],
      )!,
      currentCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_count'],
      )!,
      lastUpdatedDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_updated_date'],
      ),
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $AdhkarItemsTable createAlias(String alias) {
    return $AdhkarItemsTable(attachedDatabase, alias);
  }
}

class AdhkarItem extends DataClass implements Insertable<AdhkarItem> {
  final int id;
  final int categoryId;
  final String contentAr;
  final String referenceAr;
  final String virtueAr;
  final int targetCount;
  final int currentCount;
  final String? lastUpdatedDate;
  final bool isFavorite;
  final int sortOrder;
  const AdhkarItem({
    required this.id,
    required this.categoryId,
    required this.contentAr,
    required this.referenceAr,
    required this.virtueAr,
    required this.targetCount,
    required this.currentCount,
    this.lastUpdatedDate,
    required this.isFavorite,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['category_id'] = Variable<int>(categoryId);
    map['content_ar'] = Variable<String>(contentAr);
    map['reference_ar'] = Variable<String>(referenceAr);
    map['virtue_ar'] = Variable<String>(virtueAr);
    map['target_count'] = Variable<int>(targetCount);
    map['current_count'] = Variable<int>(currentCount);
    if (!nullToAbsent || lastUpdatedDate != null) {
      map['last_updated_date'] = Variable<String>(lastUpdatedDate);
    }
    map['is_favorite'] = Variable<bool>(isFavorite);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  AdhkarItemsCompanion toCompanion(bool nullToAbsent) {
    return AdhkarItemsCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      contentAr: Value(contentAr),
      referenceAr: Value(referenceAr),
      virtueAr: Value(virtueAr),
      targetCount: Value(targetCount),
      currentCount: Value(currentCount),
      lastUpdatedDate: lastUpdatedDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastUpdatedDate),
      isFavorite: Value(isFavorite),
      sortOrder: Value(sortOrder),
    );
  }

  factory AdhkarItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AdhkarItem(
      id: serializer.fromJson<int>(json['id']),
      categoryId: serializer.fromJson<int>(json['categoryId']),
      contentAr: serializer.fromJson<String>(json['contentAr']),
      referenceAr: serializer.fromJson<String>(json['referenceAr']),
      virtueAr: serializer.fromJson<String>(json['virtueAr']),
      targetCount: serializer.fromJson<int>(json['targetCount']),
      currentCount: serializer.fromJson<int>(json['currentCount']),
      lastUpdatedDate: serializer.fromJson<String?>(json['lastUpdatedDate']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'categoryId': serializer.toJson<int>(categoryId),
      'contentAr': serializer.toJson<String>(contentAr),
      'referenceAr': serializer.toJson<String>(referenceAr),
      'virtueAr': serializer.toJson<String>(virtueAr),
      'targetCount': serializer.toJson<int>(targetCount),
      'currentCount': serializer.toJson<int>(currentCount),
      'lastUpdatedDate': serializer.toJson<String?>(lastUpdatedDate),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  AdhkarItem copyWith({
    int? id,
    int? categoryId,
    String? contentAr,
    String? referenceAr,
    String? virtueAr,
    int? targetCount,
    int? currentCount,
    Value<String?> lastUpdatedDate = const Value.absent(),
    bool? isFavorite,
    int? sortOrder,
  }) => AdhkarItem(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    contentAr: contentAr ?? this.contentAr,
    referenceAr: referenceAr ?? this.referenceAr,
    virtueAr: virtueAr ?? this.virtueAr,
    targetCount: targetCount ?? this.targetCount,
    currentCount: currentCount ?? this.currentCount,
    lastUpdatedDate: lastUpdatedDate.present
        ? lastUpdatedDate.value
        : this.lastUpdatedDate,
    isFavorite: isFavorite ?? this.isFavorite,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  AdhkarItem copyWithCompanion(AdhkarItemsCompanion data) {
    return AdhkarItem(
      id: data.id.present ? data.id.value : this.id,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      contentAr: data.contentAr.present ? data.contentAr.value : this.contentAr,
      referenceAr: data.referenceAr.present
          ? data.referenceAr.value
          : this.referenceAr,
      virtueAr: data.virtueAr.present ? data.virtueAr.value : this.virtueAr,
      targetCount: data.targetCount.present
          ? data.targetCount.value
          : this.targetCount,
      currentCount: data.currentCount.present
          ? data.currentCount.value
          : this.currentCount,
      lastUpdatedDate: data.lastUpdatedDate.present
          ? data.lastUpdatedDate.value
          : this.lastUpdatedDate,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarItem(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('contentAr: $contentAr, ')
          ..write('referenceAr: $referenceAr, ')
          ..write('virtueAr: $virtueAr, ')
          ..write('targetCount: $targetCount, ')
          ..write('currentCount: $currentCount, ')
          ..write('lastUpdatedDate: $lastUpdatedDate, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    contentAr,
    referenceAr,
    virtueAr,
    targetCount,
    currentCount,
    lastUpdatedDate,
    isFavorite,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AdhkarItem &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.contentAr == this.contentAr &&
          other.referenceAr == this.referenceAr &&
          other.virtueAr == this.virtueAr &&
          other.targetCount == this.targetCount &&
          other.currentCount == this.currentCount &&
          other.lastUpdatedDate == this.lastUpdatedDate &&
          other.isFavorite == this.isFavorite &&
          other.sortOrder == this.sortOrder);
}

class AdhkarItemsCompanion extends UpdateCompanion<AdhkarItem> {
  final Value<int> id;
  final Value<int> categoryId;
  final Value<String> contentAr;
  final Value<String> referenceAr;
  final Value<String> virtueAr;
  final Value<int> targetCount;
  final Value<int> currentCount;
  final Value<String?> lastUpdatedDate;
  final Value<bool> isFavorite;
  final Value<int> sortOrder;
  const AdhkarItemsCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.contentAr = const Value.absent(),
    this.referenceAr = const Value.absent(),
    this.virtueAr = const Value.absent(),
    this.targetCount = const Value.absent(),
    this.currentCount = const Value.absent(),
    this.lastUpdatedDate = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  AdhkarItemsCompanion.insert({
    this.id = const Value.absent(),
    required int categoryId,
    required String contentAr,
    this.referenceAr = const Value.absent(),
    this.virtueAr = const Value.absent(),
    this.targetCount = const Value.absent(),
    this.currentCount = const Value.absent(),
    this.lastUpdatedDate = const Value.absent(),
    this.isFavorite = const Value.absent(),
    required int sortOrder,
  }) : categoryId = Value(categoryId),
       contentAr = Value(contentAr),
       sortOrder = Value(sortOrder);
  static Insertable<AdhkarItem> custom({
    Expression<int>? id,
    Expression<int>? categoryId,
    Expression<String>? contentAr,
    Expression<String>? referenceAr,
    Expression<String>? virtueAr,
    Expression<int>? targetCount,
    Expression<int>? currentCount,
    Expression<String>? lastUpdatedDate,
    Expression<bool>? isFavorite,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (contentAr != null) 'content_ar': contentAr,
      if (referenceAr != null) 'reference_ar': referenceAr,
      if (virtueAr != null) 'virtue_ar': virtueAr,
      if (targetCount != null) 'target_count': targetCount,
      if (currentCount != null) 'current_count': currentCount,
      if (lastUpdatedDate != null) 'last_updated_date': lastUpdatedDate,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  AdhkarItemsCompanion copyWith({
    Value<int>? id,
    Value<int>? categoryId,
    Value<String>? contentAr,
    Value<String>? referenceAr,
    Value<String>? virtueAr,
    Value<int>? targetCount,
    Value<int>? currentCount,
    Value<String?>? lastUpdatedDate,
    Value<bool>? isFavorite,
    Value<int>? sortOrder,
  }) {
    return AdhkarItemsCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      contentAr: contentAr ?? this.contentAr,
      referenceAr: referenceAr ?? this.referenceAr,
      virtueAr: virtueAr ?? this.virtueAr,
      targetCount: targetCount ?? this.targetCount,
      currentCount: currentCount ?? this.currentCount,
      lastUpdatedDate: lastUpdatedDate ?? this.lastUpdatedDate,
      isFavorite: isFavorite ?? this.isFavorite,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (contentAr.present) {
      map['content_ar'] = Variable<String>(contentAr.value);
    }
    if (referenceAr.present) {
      map['reference_ar'] = Variable<String>(referenceAr.value);
    }
    if (virtueAr.present) {
      map['virtue_ar'] = Variable<String>(virtueAr.value);
    }
    if (targetCount.present) {
      map['target_count'] = Variable<int>(targetCount.value);
    }
    if (currentCount.present) {
      map['current_count'] = Variable<int>(currentCount.value);
    }
    if (lastUpdatedDate.present) {
      map['last_updated_date'] = Variable<String>(lastUpdatedDate.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdhkarItemsCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('contentAr: $contentAr, ')
          ..write('referenceAr: $referenceAr, ')
          ..write('virtueAr: $virtueAr, ')
          ..write('targetCount: $targetCount, ')
          ..write('currentCount: $currentCount, ')
          ..write('lastUpdatedDate: $lastUpdatedDate, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $TasbihCountersTable extends TasbihCounters
    with TableInfo<$TasbihCountersTable, TasbihCounter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasbihCountersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _titleArMeta = const VerificationMeta(
    'titleAr',
  );
  @override
  late final GeneratedColumn<String> titleAr = GeneratedColumn<String>(
    'title_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<int> target = GeneratedColumn<int>(
    'target',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(33),
  );
  static const VerificationMeta _currentCountMeta = const VerificationMeta(
    'currentCount',
  );
  @override
  late final GeneratedColumn<int> currentCount = GeneratedColumn<int>(
    'current_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lapsMeta = const VerificationMeta('laps');
  @override
  late final GeneratedColumn<int> laps = GeneratedColumn<int>(
    'laps',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _todayCountMeta = const VerificationMeta(
    'todayCount',
  );
  @override
  late final GeneratedColumn<int> todayCount = GeneratedColumn<int>(
    'today_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalCountMeta = const VerificationMeta(
    'totalCount',
  );
  @override
  late final GeneratedColumn<int> totalCount = GeneratedColumn<int>(
    'total_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastUpdatedDateMeta = const VerificationMeta(
    'lastUpdatedDate',
  );
  @override
  late final GeneratedColumn<String> lastUpdatedDate = GeneratedColumn<String>(
    'last_updated_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPresetMeta = const VerificationMeta(
    'isPreset',
  );
  @override
  late final GeneratedColumn<bool> isPreset = GeneratedColumn<bool>(
    'is_preset',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_preset" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    titleAr,
    target,
    currentCount,
    laps,
    todayCount,
    totalCount,
    lastUpdatedDate,
    isPreset,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasbih_counters';
  @override
  VerificationContext validateIntegrity(
    Insertable<TasbihCounter> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title_ar')) {
      context.handle(
        _titleArMeta,
        titleAr.isAcceptableOrUnknown(data['title_ar']!, _titleArMeta),
      );
    } else if (isInserting) {
      context.missing(_titleArMeta);
    }
    if (data.containsKey('target')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['target']!, _targetMeta),
      );
    }
    if (data.containsKey('current_count')) {
      context.handle(
        _currentCountMeta,
        currentCount.isAcceptableOrUnknown(
          data['current_count']!,
          _currentCountMeta,
        ),
      );
    }
    if (data.containsKey('laps')) {
      context.handle(
        _lapsMeta,
        laps.isAcceptableOrUnknown(data['laps']!, _lapsMeta),
      );
    }
    if (data.containsKey('today_count')) {
      context.handle(
        _todayCountMeta,
        todayCount.isAcceptableOrUnknown(data['today_count']!, _todayCountMeta),
      );
    }
    if (data.containsKey('total_count')) {
      context.handle(
        _totalCountMeta,
        totalCount.isAcceptableOrUnknown(data['total_count']!, _totalCountMeta),
      );
    }
    if (data.containsKey('last_updated_date')) {
      context.handle(
        _lastUpdatedDateMeta,
        lastUpdatedDate.isAcceptableOrUnknown(
          data['last_updated_date']!,
          _lastUpdatedDateMeta,
        ),
      );
    }
    if (data.containsKey('is_preset')) {
      context.handle(
        _isPresetMeta,
        isPreset.isAcceptableOrUnknown(data['is_preset']!, _isPresetMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TasbihCounter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TasbihCounter(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      titleAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_ar'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target'],
      )!,
      currentCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_count'],
      )!,
      laps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}laps'],
      )!,
      todayCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}today_count'],
      )!,
      totalCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_count'],
      )!,
      lastUpdatedDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_updated_date'],
      ),
      isPreset: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_preset'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $TasbihCountersTable createAlias(String alias) {
    return $TasbihCountersTable(attachedDatabase, alias);
  }
}

class TasbihCounter extends DataClass implements Insertable<TasbihCounter> {
  final int id;
  final String titleAr;
  final int target;
  final int currentCount;
  final int laps;
  final int todayCount;
  final int totalCount;
  final String? lastUpdatedDate;
  final bool isPreset;
  final int sortOrder;
  const TasbihCounter({
    required this.id,
    required this.titleAr,
    required this.target,
    required this.currentCount,
    required this.laps,
    required this.todayCount,
    required this.totalCount,
    this.lastUpdatedDate,
    required this.isPreset,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title_ar'] = Variable<String>(titleAr);
    map['target'] = Variable<int>(target);
    map['current_count'] = Variable<int>(currentCount);
    map['laps'] = Variable<int>(laps);
    map['today_count'] = Variable<int>(todayCount);
    map['total_count'] = Variable<int>(totalCount);
    if (!nullToAbsent || lastUpdatedDate != null) {
      map['last_updated_date'] = Variable<String>(lastUpdatedDate);
    }
    map['is_preset'] = Variable<bool>(isPreset);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  TasbihCountersCompanion toCompanion(bool nullToAbsent) {
    return TasbihCountersCompanion(
      id: Value(id),
      titleAr: Value(titleAr),
      target: Value(target),
      currentCount: Value(currentCount),
      laps: Value(laps),
      todayCount: Value(todayCount),
      totalCount: Value(totalCount),
      lastUpdatedDate: lastUpdatedDate == null && nullToAbsent
          ? const Value.absent()
          : Value(lastUpdatedDate),
      isPreset: Value(isPreset),
      sortOrder: Value(sortOrder),
    );
  }

  factory TasbihCounter.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TasbihCounter(
      id: serializer.fromJson<int>(json['id']),
      titleAr: serializer.fromJson<String>(json['titleAr']),
      target: serializer.fromJson<int>(json['target']),
      currentCount: serializer.fromJson<int>(json['currentCount']),
      laps: serializer.fromJson<int>(json['laps']),
      todayCount: serializer.fromJson<int>(json['todayCount']),
      totalCount: serializer.fromJson<int>(json['totalCount']),
      lastUpdatedDate: serializer.fromJson<String?>(json['lastUpdatedDate']),
      isPreset: serializer.fromJson<bool>(json['isPreset']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'titleAr': serializer.toJson<String>(titleAr),
      'target': serializer.toJson<int>(target),
      'currentCount': serializer.toJson<int>(currentCount),
      'laps': serializer.toJson<int>(laps),
      'todayCount': serializer.toJson<int>(todayCount),
      'totalCount': serializer.toJson<int>(totalCount),
      'lastUpdatedDate': serializer.toJson<String?>(lastUpdatedDate),
      'isPreset': serializer.toJson<bool>(isPreset),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  TasbihCounter copyWith({
    int? id,
    String? titleAr,
    int? target,
    int? currentCount,
    int? laps,
    int? todayCount,
    int? totalCount,
    Value<String?> lastUpdatedDate = const Value.absent(),
    bool? isPreset,
    int? sortOrder,
  }) => TasbihCounter(
    id: id ?? this.id,
    titleAr: titleAr ?? this.titleAr,
    target: target ?? this.target,
    currentCount: currentCount ?? this.currentCount,
    laps: laps ?? this.laps,
    todayCount: todayCount ?? this.todayCount,
    totalCount: totalCount ?? this.totalCount,
    lastUpdatedDate: lastUpdatedDate.present
        ? lastUpdatedDate.value
        : this.lastUpdatedDate,
    isPreset: isPreset ?? this.isPreset,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  TasbihCounter copyWithCompanion(TasbihCountersCompanion data) {
    return TasbihCounter(
      id: data.id.present ? data.id.value : this.id,
      titleAr: data.titleAr.present ? data.titleAr.value : this.titleAr,
      target: data.target.present ? data.target.value : this.target,
      currentCount: data.currentCount.present
          ? data.currentCount.value
          : this.currentCount,
      laps: data.laps.present ? data.laps.value : this.laps,
      todayCount: data.todayCount.present
          ? data.todayCount.value
          : this.todayCount,
      totalCount: data.totalCount.present
          ? data.totalCount.value
          : this.totalCount,
      lastUpdatedDate: data.lastUpdatedDate.present
          ? data.lastUpdatedDate.value
          : this.lastUpdatedDate,
      isPreset: data.isPreset.present ? data.isPreset.value : this.isPreset,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TasbihCounter(')
          ..write('id: $id, ')
          ..write('titleAr: $titleAr, ')
          ..write('target: $target, ')
          ..write('currentCount: $currentCount, ')
          ..write('laps: $laps, ')
          ..write('todayCount: $todayCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('lastUpdatedDate: $lastUpdatedDate, ')
          ..write('isPreset: $isPreset, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    titleAr,
    target,
    currentCount,
    laps,
    todayCount,
    totalCount,
    lastUpdatedDate,
    isPreset,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TasbihCounter &&
          other.id == this.id &&
          other.titleAr == this.titleAr &&
          other.target == this.target &&
          other.currentCount == this.currentCount &&
          other.laps == this.laps &&
          other.todayCount == this.todayCount &&
          other.totalCount == this.totalCount &&
          other.lastUpdatedDate == this.lastUpdatedDate &&
          other.isPreset == this.isPreset &&
          other.sortOrder == this.sortOrder);
}

class TasbihCountersCompanion extends UpdateCompanion<TasbihCounter> {
  final Value<int> id;
  final Value<String> titleAr;
  final Value<int> target;
  final Value<int> currentCount;
  final Value<int> laps;
  final Value<int> todayCount;
  final Value<int> totalCount;
  final Value<String?> lastUpdatedDate;
  final Value<bool> isPreset;
  final Value<int> sortOrder;
  const TasbihCountersCompanion({
    this.id = const Value.absent(),
    this.titleAr = const Value.absent(),
    this.target = const Value.absent(),
    this.currentCount = const Value.absent(),
    this.laps = const Value.absent(),
    this.todayCount = const Value.absent(),
    this.totalCount = const Value.absent(),
    this.lastUpdatedDate = const Value.absent(),
    this.isPreset = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  TasbihCountersCompanion.insert({
    this.id = const Value.absent(),
    required String titleAr,
    this.target = const Value.absent(),
    this.currentCount = const Value.absent(),
    this.laps = const Value.absent(),
    this.todayCount = const Value.absent(),
    this.totalCount = const Value.absent(),
    this.lastUpdatedDate = const Value.absent(),
    this.isPreset = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : titleAr = Value(titleAr);
  static Insertable<TasbihCounter> custom({
    Expression<int>? id,
    Expression<String>? titleAr,
    Expression<int>? target,
    Expression<int>? currentCount,
    Expression<int>? laps,
    Expression<int>? todayCount,
    Expression<int>? totalCount,
    Expression<String>? lastUpdatedDate,
    Expression<bool>? isPreset,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (titleAr != null) 'title_ar': titleAr,
      if (target != null) 'target': target,
      if (currentCount != null) 'current_count': currentCount,
      if (laps != null) 'laps': laps,
      if (todayCount != null) 'today_count': todayCount,
      if (totalCount != null) 'total_count': totalCount,
      if (lastUpdatedDate != null) 'last_updated_date': lastUpdatedDate,
      if (isPreset != null) 'is_preset': isPreset,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  TasbihCountersCompanion copyWith({
    Value<int>? id,
    Value<String>? titleAr,
    Value<int>? target,
    Value<int>? currentCount,
    Value<int>? laps,
    Value<int>? todayCount,
    Value<int>? totalCount,
    Value<String?>? lastUpdatedDate,
    Value<bool>? isPreset,
    Value<int>? sortOrder,
  }) {
    return TasbihCountersCompanion(
      id: id ?? this.id,
      titleAr: titleAr ?? this.titleAr,
      target: target ?? this.target,
      currentCount: currentCount ?? this.currentCount,
      laps: laps ?? this.laps,
      todayCount: todayCount ?? this.todayCount,
      totalCount: totalCount ?? this.totalCount,
      lastUpdatedDate: lastUpdatedDate ?? this.lastUpdatedDate,
      isPreset: isPreset ?? this.isPreset,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (titleAr.present) {
      map['title_ar'] = Variable<String>(titleAr.value);
    }
    if (target.present) {
      map['target'] = Variable<int>(target.value);
    }
    if (currentCount.present) {
      map['current_count'] = Variable<int>(currentCount.value);
    }
    if (laps.present) {
      map['laps'] = Variable<int>(laps.value);
    }
    if (todayCount.present) {
      map['today_count'] = Variable<int>(todayCount.value);
    }
    if (totalCount.present) {
      map['total_count'] = Variable<int>(totalCount.value);
    }
    if (lastUpdatedDate.present) {
      map['last_updated_date'] = Variable<String>(lastUpdatedDate.value);
    }
    if (isPreset.present) {
      map['is_preset'] = Variable<bool>(isPreset.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasbihCountersCompanion(')
          ..write('id: $id, ')
          ..write('titleAr: $titleAr, ')
          ..write('target: $target, ')
          ..write('currentCount: $currentCount, ')
          ..write('laps: $laps, ')
          ..write('todayCount: $todayCount, ')
          ..write('totalCount: $totalCount, ')
          ..write('lastUpdatedDate: $lastUpdatedDate, ')
          ..write('isPreset: $isPreset, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $IslamicEventRemindersTable extends IslamicEventReminders
    with TableInfo<$IslamicEventRemindersTable, IslamicEventReminder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IslamicEventRemindersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventKeyMeta = const VerificationMeta(
    'eventKey',
  );
  @override
  late final GeneratedColumn<String> eventKey = GeneratedColumn<String>(
    'event_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _notifyDaysBeforeMeta = const VerificationMeta(
    'notifyDaysBefore',
  );
  @override
  late final GeneratedColumn<int> notifyDaysBefore = GeneratedColumn<int>(
    'notify_days_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [eventKey, isEnabled, notifyDaysBefore];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'islamic_event_reminders';
  @override
  VerificationContext validateIntegrity(
    Insertable<IslamicEventReminder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_key')) {
      context.handle(
        _eventKeyMeta,
        eventKey.isAcceptableOrUnknown(data['event_key']!, _eventKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_eventKeyMeta);
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('notify_days_before')) {
      context.handle(
        _notifyDaysBeforeMeta,
        notifyDaysBefore.isAcceptableOrUnknown(
          data['notify_days_before']!,
          _notifyDaysBeforeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventKey};
  @override
  IslamicEventReminder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IslamicEventReminder(
      eventKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_key'],
      )!,
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      notifyDaysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}notify_days_before'],
      )!,
    );
  }

  @override
  $IslamicEventRemindersTable createAlias(String alias) {
    return $IslamicEventRemindersTable(attachedDatabase, alias);
  }
}

class IslamicEventReminder extends DataClass
    implements Insertable<IslamicEventReminder> {
  final String eventKey;
  final bool isEnabled;
  final int notifyDaysBefore;
  const IslamicEventReminder({
    required this.eventKey,
    required this.isEnabled,
    required this.notifyDaysBefore,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_key'] = Variable<String>(eventKey);
    map['is_enabled'] = Variable<bool>(isEnabled);
    map['notify_days_before'] = Variable<int>(notifyDaysBefore);
    return map;
  }

  IslamicEventRemindersCompanion toCompanion(bool nullToAbsent) {
    return IslamicEventRemindersCompanion(
      eventKey: Value(eventKey),
      isEnabled: Value(isEnabled),
      notifyDaysBefore: Value(notifyDaysBefore),
    );
  }

  factory IslamicEventReminder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IslamicEventReminder(
      eventKey: serializer.fromJson<String>(json['eventKey']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      notifyDaysBefore: serializer.fromJson<int>(json['notifyDaysBefore']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventKey': serializer.toJson<String>(eventKey),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'notifyDaysBefore': serializer.toJson<int>(notifyDaysBefore),
    };
  }

  IslamicEventReminder copyWith({
    String? eventKey,
    bool? isEnabled,
    int? notifyDaysBefore,
  }) => IslamicEventReminder(
    eventKey: eventKey ?? this.eventKey,
    isEnabled: isEnabled ?? this.isEnabled,
    notifyDaysBefore: notifyDaysBefore ?? this.notifyDaysBefore,
  );
  IslamicEventReminder copyWithCompanion(IslamicEventRemindersCompanion data) {
    return IslamicEventReminder(
      eventKey: data.eventKey.present ? data.eventKey.value : this.eventKey,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      notifyDaysBefore: data.notifyDaysBefore.present
          ? data.notifyDaysBefore.value
          : this.notifyDaysBefore,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IslamicEventReminder(')
          ..write('eventKey: $eventKey, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('notifyDaysBefore: $notifyDaysBefore')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(eventKey, isEnabled, notifyDaysBefore);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IslamicEventReminder &&
          other.eventKey == this.eventKey &&
          other.isEnabled == this.isEnabled &&
          other.notifyDaysBefore == this.notifyDaysBefore);
}

class IslamicEventRemindersCompanion
    extends UpdateCompanion<IslamicEventReminder> {
  final Value<String> eventKey;
  final Value<bool> isEnabled;
  final Value<int> notifyDaysBefore;
  final Value<int> rowid;
  const IslamicEventRemindersCompanion({
    this.eventKey = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.notifyDaysBefore = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IslamicEventRemindersCompanion.insert({
    required String eventKey,
    this.isEnabled = const Value.absent(),
    this.notifyDaysBefore = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : eventKey = Value(eventKey);
  static Insertable<IslamicEventReminder> custom({
    Expression<String>? eventKey,
    Expression<bool>? isEnabled,
    Expression<int>? notifyDaysBefore,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventKey != null) 'event_key': eventKey,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (notifyDaysBefore != null) 'notify_days_before': notifyDaysBefore,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IslamicEventRemindersCompanion copyWith({
    Value<String>? eventKey,
    Value<bool>? isEnabled,
    Value<int>? notifyDaysBefore,
    Value<int>? rowid,
  }) {
    return IslamicEventRemindersCompanion(
      eventKey: eventKey ?? this.eventKey,
      isEnabled: isEnabled ?? this.isEnabled,
      notifyDaysBefore: notifyDaysBefore ?? this.notifyDaysBefore,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventKey.present) {
      map['event_key'] = Variable<String>(eventKey.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (notifyDaysBefore.present) {
      map['notify_days_before'] = Variable<int>(notifyDaysBefore.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IslamicEventRemindersCompanion(')
          ..write('eventKey: $eventKey, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('notifyDaysBefore: $notifyDaysBefore, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SurahsTable surahs = $SurahsTable(this);
  late final $AyahsTable ayahs = $AyahsTable(this);
  late final $WarshAyahsTable warshAyahs = $WarshAyahsTable(this);
  late final $AyahBookmarksTable ayahBookmarks = $AyahBookmarksTable(this);
  late final $TafsirEntriesTable tafsirEntries = $TafsirEntriesTable(this);
  late final $AdhkarCategoriesTable adhkarCategories = $AdhkarCategoriesTable(
    this,
  );
  late final $AdhkarItemsTable adhkarItems = $AdhkarItemsTable(this);
  late final $TasbihCountersTable tasbihCounters = $TasbihCountersTable(this);
  late final $IslamicEventRemindersTable islamicEventReminders =
      $IslamicEventRemindersTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    surahs,
    ayahs,
    warshAyahs,
    ayahBookmarks,
    tafsirEntries,
    adhkarCategories,
    adhkarItems,
    tasbihCounters,
    islamicEventReminders,
  ];
}

typedef $$SurahsTableCreateCompanionBuilder = SurahsCompanion Function({
  Value<int> id,
  required String nameAr,
  required String nameTranslit,
  required String revelationType,
  required int ayahCount,
  required int startPage,
});
typedef $$SurahsTableUpdateCompanionBuilder = SurahsCompanion Function({
  Value<int> id,
  Value<String> nameAr,
  Value<String> nameTranslit,
  Value<String> revelationType,
  Value<int> ayahCount,
  Value<int> startPage,
});

final class $$SurahsTableReferences
    extends BaseReferences<_$AppDatabase, $SurahsTable, Surah> {
  $$SurahsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AyahsTable, List<Ayah>> _ayahsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.ayahs,
    aliasName: 'surahs__id__ayahs__surah_id',
  );

  $$AyahsTableProcessedTableManager get ayahsRefs {
    final manager = $$AyahsTableTableManager(
      $_db,
      $_db.ayahs,
    ).filter((f) => f.surahId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_ayahsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WarshAyahsTable, List<WarshAyah>>
  _warshAyahsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.warshAyahs,
    aliasName: 'surahs__id__warsh_ayahs__surah_id',
  );

  $$WarshAyahsTableProcessedTableManager get warshAyahsRefs {
    final manager = $$WarshAyahsTableTableManager(
      $_db,
      $_db.warshAyahs,
    ).filter((f) => f.surahId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_warshAyahsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$AyahBookmarksTable, List<AyahBookmark>>
  _ayahBookmarksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.ayahBookmarks,
    aliasName: 'surahs__id__ayah_bookmarks__surah_id',
  );

  $$AyahBookmarksTableProcessedTableManager get ayahBookmarksRefs {
    final manager = $$AyahBookmarksTableTableManager(
      $_db,
      $_db.ayahBookmarks,
    ).filter((f) => f.surahId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_ayahBookmarksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TafsirEntriesTable, List<TafsirEntry>>
  _tafsirEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.tafsirEntries,
    aliasName: 'surahs__id__tafsir_entries__surah_id',
  );

  $$TafsirEntriesTableProcessedTableManager get tafsirEntriesRefs {
    final manager = $$TafsirEntriesTableTableManager(
      $_db,
      $_db.tafsirEntries,
    ).filter((f) => f.surahId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_tafsirEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SurahsTableFilterComposer
    extends Composer<_$AppDatabase, $SurahsTable> {
  $$SurahsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameTranslit => $composableBuilder(
    column: $table.nameTranslit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revelationType => $composableBuilder(
    column: $table.revelationType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayahCount => $composableBuilder(
    column: $table.ayahCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startPage => $composableBuilder(
    column: $table.startPage,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> ayahsRefs(
    Expression<bool> Function($$AyahsTableFilterComposer f) f,
  ) {
    final $$AyahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ayahs,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AyahsTableFilterComposer(
            $db: $db,
            $table: $db.ayahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> warshAyahsRefs(
    Expression<bool> Function($$WarshAyahsTableFilterComposer f) f,
  ) {
    final $$WarshAyahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.warshAyahs,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WarshAyahsTableFilterComposer(
            $db: $db,
            $table: $db.warshAyahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ayahBookmarksRefs(
    Expression<bool> Function($$AyahBookmarksTableFilterComposer f) f,
  ) {
    final $$AyahBookmarksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ayahBookmarks,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AyahBookmarksTableFilterComposer(
            $db: $db,
            $table: $db.ayahBookmarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> tafsirEntriesRefs(
    Expression<bool> Function($$TafsirEntriesTableFilterComposer f) f,
  ) {
    final $$TafsirEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.tafsirEntries,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TafsirEntriesTableFilterComposer(
            $db: $db,
            $table: $db.tafsirEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SurahsTableOrderingComposer
    extends Composer<_$AppDatabase, $SurahsTable> {
  $$SurahsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameTranslit => $composableBuilder(
    column: $table.nameTranslit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revelationType => $composableBuilder(
    column: $table.revelationType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayahCount => $composableBuilder(
    column: $table.ayahCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startPage => $composableBuilder(
    column: $table.startPage,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SurahsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SurahsTable> {
  $$SurahsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get nameTranslit => $composableBuilder(
    column: $table.nameTranslit,
    builder: (column) => column,
  );

  GeneratedColumn<String> get revelationType => $composableBuilder(
    column: $table.revelationType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ayahCount =>
      $composableBuilder(column: $table.ayahCount, builder: (column) => column);

  GeneratedColumn<int> get startPage =>
      $composableBuilder(column: $table.startPage, builder: (column) => column);

  Expression<T> ayahsRefs<T extends Object>(
    Expression<T> Function($$AyahsTableAnnotationComposer a) f,
  ) {
    final $$AyahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ayahs,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AyahsTableAnnotationComposer(
            $db: $db,
            $table: $db.ayahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> warshAyahsRefs<T extends Object>(
    Expression<T> Function($$WarshAyahsTableAnnotationComposer a) f,
  ) {
    final $$WarshAyahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.warshAyahs,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WarshAyahsTableAnnotationComposer(
            $db: $db,
            $table: $db.warshAyahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> ayahBookmarksRefs<T extends Object>(
    Expression<T> Function($$AyahBookmarksTableAnnotationComposer a) f,
  ) {
    final $$AyahBookmarksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ayahBookmarks,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AyahBookmarksTableAnnotationComposer(
            $db: $db,
            $table: $db.ayahBookmarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> tafsirEntriesRefs<T extends Object>(
    Expression<T> Function($$TafsirEntriesTableAnnotationComposer a) f,
  ) {
    final $$TafsirEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.tafsirEntries,
      getReferencedColumn: (t) => t.surahId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TafsirEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.tafsirEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SurahsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SurahsTable,
          Surah,
          $$SurahsTableFilterComposer,
          $$SurahsTableOrderingComposer,
          $$SurahsTableAnnotationComposer,
          $$SurahsTableCreateCompanionBuilder,
          $$SurahsTableUpdateCompanionBuilder,
          (Surah, $$SurahsTableReferences),
          Surah,
          PrefetchHooks Function({
            bool ayahsRefs,
            bool warshAyahsRefs,
            bool ayahBookmarksRefs,
            bool tafsirEntriesRefs,
          })
        > {
  $$SurahsTableTableManager(_$AppDatabase db, $SurahsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SurahsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SurahsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SurahsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nameAr = const Value.absent(),
                Value<String> nameTranslit = const Value.absent(),
                Value<String> revelationType = const Value.absent(),
                Value<int> ayahCount = const Value.absent(),
                Value<int> startPage = const Value.absent(),
              }) => SurahsCompanion(
                id: id,
                nameAr: nameAr,
                nameTranslit: nameTranslit,
                revelationType: revelationType,
                ayahCount: ayahCount,
                startPage: startPage,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nameAr,
                required String nameTranslit,
                required String revelationType,
                required int ayahCount,
                required int startPage,
              }) => SurahsCompanion.insert(
                id: id,
                nameAr: nameAr,
                nameTranslit: nameTranslit,
                revelationType: revelationType,
                ayahCount: ayahCount,
                startPage: startPage,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SurahsTable, Surah>(table),
                  $$SurahsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                ayahsRefs = false,
                warshAyahsRefs = false,
                ayahBookmarksRefs = false,
                tafsirEntriesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (ayahsRefs) db.ayahs,
                    if (warshAyahsRefs) db.warshAyahs,
                    if (ayahBookmarksRefs) db.ayahBookmarks,
                    if (tafsirEntriesRefs) db.tafsirEntries,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (ayahsRefs)
                        await $_getPrefetchedDataByColumns<
                          Surah,
                          $SurahsTable,
                          Ayah,
                          $AyahsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SurahsTableReferences
                              ._ayahsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SurahsTableReferences(db, table, p0).ayahsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'surah_id',
                          typedResults: items,
                        ),
                      if (warshAyahsRefs)
                        await $_getPrefetchedDataByColumns<
                          Surah,
                          $SurahsTable,
                          WarshAyah,
                          $WarshAyahsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SurahsTableReferences
                              ._warshAyahsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SurahsTableReferences(
                                db,
                                table,
                                p0,
                              ).warshAyahsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'surah_id',
                          typedResults: items,
                        ),
                      if (ayahBookmarksRefs)
                        await $_getPrefetchedDataByColumns<
                          Surah,
                          $SurahsTable,
                          AyahBookmark,
                          $AyahBookmarksTable
                        >(
                          currentTable: table,
                          referencedTable: $$SurahsTableReferences
                              ._ayahBookmarksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SurahsTableReferences(
                                db,
                                table,
                                p0,
                              ).ayahBookmarksRefs,
                          currentColumn: 'id',
                          referencedColumn: 'surah_id',
                          typedResults: items,
                        ),
                      if (tafsirEntriesRefs)
                        await $_getPrefetchedDataByColumns<
                          Surah,
                          $SurahsTable,
                          TafsirEntry,
                          $TafsirEntriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$SurahsTableReferences
                              ._tafsirEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SurahsTableReferences(
                                db,
                                table,
                                p0,
                              ).tafsirEntriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'surah_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SurahsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SurahsTable,
      Surah,
      $$SurahsTableFilterComposer,
      $$SurahsTableOrderingComposer,
      $$SurahsTableAnnotationComposer,
      $$SurahsTableCreateCompanionBuilder,
      $$SurahsTableUpdateCompanionBuilder,
      (Surah, $$SurahsTableReferences),
      Surah,
      PrefetchHooks Function({
        bool ayahsRefs,
        bool warshAyahsRefs,
        bool ayahBookmarksRefs,
        bool tafsirEntriesRefs,
      })
    >;
typedef $$AyahsTableCreateCompanionBuilder = AyahsCompanion Function({
  Value<int> id,
  required int surahId,
  required int ayahNumber,
  required int pageNumber,
  required int juzNumber,
  required int hizbQuarter,
  Value<bool> isSajdah,
  required String textUthmani,
  Value<String> textSimpleClean,
  required String textNormalized,
});
typedef $$AyahsTableUpdateCompanionBuilder = AyahsCompanion Function({
  Value<int> id,
  Value<int> surahId,
  Value<int> ayahNumber,
  Value<int> pageNumber,
  Value<int> juzNumber,
  Value<int> hizbQuarter,
  Value<bool> isSajdah,
  Value<String> textUthmani,
  Value<String> textSimpleClean,
  Value<String> textNormalized,
});

final class $$AyahsTableReferences
    extends BaseReferences<_$AppDatabase, $AyahsTable, Ayah> {
  $$AyahsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SurahsTable _surahIdTable(_$AppDatabase db) =>
      db.surahs.createAlias('ayahs__surah_id__surahs__id');

  $$SurahsTableProcessedTableManager get surahId {
    final $_column = $_itemColumn<int>('surah_id')!;

    final manager = $$SurahsTableTableManager(
      $_db,
      $_db.surahs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_surahIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AyahsTableFilterComposer extends Composer<_$AppDatabase, $AyahsTable> {
  $$AyahsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get juzNumber => $composableBuilder(
    column: $table.juzNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSajdah => $composableBuilder(
    column: $table.isSajdah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => ColumnFilters(column),
  );

  $$SurahsTableFilterComposer get surahId {
    final $$SurahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableFilterComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahsTableOrderingComposer
    extends Composer<_$AppDatabase, $AyahsTable> {
  $$AyahsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get juzNumber => $composableBuilder(
    column: $table.juzNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSajdah => $composableBuilder(
    column: $table.isSajdah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  $$SurahsTableOrderingComposer get surahId {
    final $$SurahsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableOrderingComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AyahsTable> {
  $$AyahsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get juzNumber =>
      $composableBuilder(column: $table.juzNumber, builder: (column) => column);

  GeneratedColumn<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSajdah =>
      $composableBuilder(column: $table.isSajdah, builder: (column) => column);

  GeneratedColumn<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => column,
  );

  GeneratedColumn<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => column,
  );

  GeneratedColumn<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => column,
  );

  $$SurahsTableAnnotationComposer get surahId {
    final $$SurahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableAnnotationComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AyahsTable,
          Ayah,
          $$AyahsTableFilterComposer,
          $$AyahsTableOrderingComposer,
          $$AyahsTableAnnotationComposer,
          $$AyahsTableCreateCompanionBuilder,
          $$AyahsTableUpdateCompanionBuilder,
          (Ayah, $$AyahsTableReferences),
          Ayah,
          PrefetchHooks Function({bool surahId})
        > {
  $$AyahsTableTableManager(_$AppDatabase db, $AyahsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AyahsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AyahsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AyahsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> surahId = const Value.absent(),
                Value<int> ayahNumber = const Value.absent(),
                Value<int> pageNumber = const Value.absent(),
                Value<int> juzNumber = const Value.absent(),
                Value<int> hizbQuarter = const Value.absent(),
                Value<bool> isSajdah = const Value.absent(),
                Value<String> textUthmani = const Value.absent(),
                Value<String> textSimpleClean = const Value.absent(),
                Value<String> textNormalized = const Value.absent(),
              }) => AyahsCompanion(
                id: id,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                juzNumber: juzNumber,
                hizbQuarter: hizbQuarter,
                isSajdah: isSajdah,
                textUthmani: textUthmani,
                textSimpleClean: textSimpleClean,
                textNormalized: textNormalized,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int surahId,
                required int ayahNumber,
                required int pageNumber,
                required int juzNumber,
                required int hizbQuarter,
                Value<bool> isSajdah = const Value.absent(),
                required String textUthmani,
                Value<String> textSimpleClean = const Value.absent(),
                required String textNormalized,
              }) => AyahsCompanion.insert(
                id: id,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                juzNumber: juzNumber,
                hizbQuarter: hizbQuarter,
                isSajdah: isSajdah,
                textUthmani: textUthmani,
                textSimpleClean: textSimpleClean,
                textNormalized: textNormalized,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AyahsTable, Ayah>(table),
                  $$AyahsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({surahId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (surahId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.surahId,
                        referencedTable: $$AyahsTableReferences._surahIdTable(
                          db,
                        ),
                        referencedColumn: $$AyahsTableReferences
                            ._surahIdTable(db)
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
        ),
      );
}

typedef $$AyahsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AyahsTable,
      Ayah,
      $$AyahsTableFilterComposer,
      $$AyahsTableOrderingComposer,
      $$AyahsTableAnnotationComposer,
      $$AyahsTableCreateCompanionBuilder,
      $$AyahsTableUpdateCompanionBuilder,
      (Ayah, $$AyahsTableReferences),
      Ayah,
      PrefetchHooks Function({bool surahId})
    >;
typedef $$WarshAyahsTableCreateCompanionBuilder = WarshAyahsCompanion Function({
  Value<int> id,
  required int surahId,
  required int ayahNumber,
  required int pageNumber,
  required int juzNumber,
  required int hizbQuarter,
  Value<bool> isSajdah,
  required String textUthmani,
  Value<String> textSimpleClean,
  required String textNormalized,
  Value<String> hafsRefJson,
});
typedef $$WarshAyahsTableUpdateCompanionBuilder = WarshAyahsCompanion Function({
  Value<int> id,
  Value<int> surahId,
  Value<int> ayahNumber,
  Value<int> pageNumber,
  Value<int> juzNumber,
  Value<int> hizbQuarter,
  Value<bool> isSajdah,
  Value<String> textUthmani,
  Value<String> textSimpleClean,
  Value<String> textNormalized,
  Value<String> hafsRefJson,
});

final class $$WarshAyahsTableReferences
    extends BaseReferences<_$AppDatabase, $WarshAyahsTable, WarshAyah> {
  $$WarshAyahsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SurahsTable _surahIdTable(_$AppDatabase db) =>
      db.surahs.createAlias('warsh_ayahs__surah_id__surahs__id');

  $$SurahsTableProcessedTableManager get surahId {
    final $_column = $_itemColumn<int>('surah_id')!;

    final manager = $$SurahsTableTableManager(
      $_db,
      $_db.surahs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_surahIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WarshAyahsTableFilterComposer
    extends Composer<_$AppDatabase, $WarshAyahsTable> {
  $$WarshAyahsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get juzNumber => $composableBuilder(
    column: $table.juzNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSajdah => $composableBuilder(
    column: $table.isSajdah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hafsRefJson => $composableBuilder(
    column: $table.hafsRefJson,
    builder: (column) => ColumnFilters(column),
  );

  $$SurahsTableFilterComposer get surahId {
    final $$SurahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableFilterComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WarshAyahsTableOrderingComposer
    extends Composer<_$AppDatabase, $WarshAyahsTable> {
  $$WarshAyahsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get juzNumber => $composableBuilder(
    column: $table.juzNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSajdah => $composableBuilder(
    column: $table.isSajdah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hafsRefJson => $composableBuilder(
    column: $table.hafsRefJson,
    builder: (column) => ColumnOrderings(column),
  );

  $$SurahsTableOrderingComposer get surahId {
    final $$SurahsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableOrderingComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WarshAyahsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WarshAyahsTable> {
  $$WarshAyahsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get juzNumber =>
      $composableBuilder(column: $table.juzNumber, builder: (column) => column);

  GeneratedColumn<int> get hizbQuarter => $composableBuilder(
    column: $table.hizbQuarter,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSajdah =>
      $composableBuilder(column: $table.isSajdah, builder: (column) => column);

  GeneratedColumn<String> get textUthmani => $composableBuilder(
    column: $table.textUthmani,
    builder: (column) => column,
  );

  GeneratedColumn<String> get textSimpleClean => $composableBuilder(
    column: $table.textSimpleClean,
    builder: (column) => column,
  );

  GeneratedColumn<String> get textNormalized => $composableBuilder(
    column: $table.textNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hafsRefJson => $composableBuilder(
    column: $table.hafsRefJson,
    builder: (column) => column,
  );

  $$SurahsTableAnnotationComposer get surahId {
    final $$SurahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableAnnotationComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WarshAyahsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WarshAyahsTable,
          WarshAyah,
          $$WarshAyahsTableFilterComposer,
          $$WarshAyahsTableOrderingComposer,
          $$WarshAyahsTableAnnotationComposer,
          $$WarshAyahsTableCreateCompanionBuilder,
          $$WarshAyahsTableUpdateCompanionBuilder,
          (WarshAyah, $$WarshAyahsTableReferences),
          WarshAyah,
          PrefetchHooks Function({bool surahId})
        > {
  $$WarshAyahsTableTableManager(_$AppDatabase db, $WarshAyahsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WarshAyahsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WarshAyahsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WarshAyahsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> surahId = const Value.absent(),
                Value<int> ayahNumber = const Value.absent(),
                Value<int> pageNumber = const Value.absent(),
                Value<int> juzNumber = const Value.absent(),
                Value<int> hizbQuarter = const Value.absent(),
                Value<bool> isSajdah = const Value.absent(),
                Value<String> textUthmani = const Value.absent(),
                Value<String> textSimpleClean = const Value.absent(),
                Value<String> textNormalized = const Value.absent(),
                Value<String> hafsRefJson = const Value.absent(),
              }) => WarshAyahsCompanion(
                id: id,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                juzNumber: juzNumber,
                hizbQuarter: hizbQuarter,
                isSajdah: isSajdah,
                textUthmani: textUthmani,
                textSimpleClean: textSimpleClean,
                textNormalized: textNormalized,
                hafsRefJson: hafsRefJson,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int surahId,
                required int ayahNumber,
                required int pageNumber,
                required int juzNumber,
                required int hizbQuarter,
                Value<bool> isSajdah = const Value.absent(),
                required String textUthmani,
                Value<String> textSimpleClean = const Value.absent(),
                required String textNormalized,
                Value<String> hafsRefJson = const Value.absent(),
              }) => WarshAyahsCompanion.insert(
                id: id,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                juzNumber: juzNumber,
                hizbQuarter: hizbQuarter,
                isSajdah: isSajdah,
                textUthmani: textUthmani,
                textSimpleClean: textSimpleClean,
                textNormalized: textNormalized,
                hafsRefJson: hafsRefJson,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WarshAyahsTable, WarshAyah>(table),
                  $$WarshAyahsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({surahId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (surahId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.surahId,
                        referencedTable: $$WarshAyahsTableReferences
                            ._surahIdTable(db),
                        referencedColumn: $$WarshAyahsTableReferences
                            ._surahIdTable(db)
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
        ),
      );
}

typedef $$WarshAyahsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WarshAyahsTable,
      WarshAyah,
      $$WarshAyahsTableFilterComposer,
      $$WarshAyahsTableOrderingComposer,
      $$WarshAyahsTableAnnotationComposer,
      $$WarshAyahsTableCreateCompanionBuilder,
      $$WarshAyahsTableUpdateCompanionBuilder,
      (WarshAyah, $$WarshAyahsTableReferences),
      WarshAyah,
      PrefetchHooks Function({bool surahId})
    >;
typedef $$AyahBookmarksTableCreateCompanionBuilder =
    AyahBookmarksCompanion Function({
      Value<int> id,
      Value<String> riwayah,
      required int surahId,
      required int ayahNumber,
      required int pageNumber,
      Value<int> colorHex,
      Value<String> note,
      Value<DateTime> createdAt,
    });
typedef $$AyahBookmarksTableUpdateCompanionBuilder =
    AyahBookmarksCompanion Function({
      Value<int> id,
      Value<String> riwayah,
      Value<int> surahId,
      Value<int> ayahNumber,
      Value<int> pageNumber,
      Value<int> colorHex,
      Value<String> note,
      Value<DateTime> createdAt,
    });

final class $$AyahBookmarksTableReferences
    extends BaseReferences<_$AppDatabase, $AyahBookmarksTable, AyahBookmark> {
  $$AyahBookmarksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SurahsTable _surahIdTable(_$AppDatabase db) =>
      db.surahs.createAlias('ayah_bookmarks__surah_id__surahs__id');

  $$SurahsTableProcessedTableManager get surahId {
    final $_column = $_itemColumn<int>('surah_id')!;

    final manager = $$SurahsTableTableManager(
      $_db,
      $_db.surahs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_surahIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AyahBookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $AyahBookmarksTable> {
  $$AyahBookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get riwayah => $composableBuilder(
    column: $table.riwayah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SurahsTableFilterComposer get surahId {
    final $$SurahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableFilterComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahBookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $AyahBookmarksTable> {
  $$AyahBookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get riwayah => $composableBuilder(
    column: $table.riwayah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SurahsTableOrderingComposer get surahId {
    final $$SurahsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableOrderingComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahBookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $AyahBookmarksTable> {
  $$AyahBookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get riwayah =>
      $composableBuilder(column: $table.riwayah, builder: (column) => column);

  GeneratedColumn<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageNumber => $composableBuilder(
    column: $table.pageNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get colorHex =>
      $composableBuilder(column: $table.colorHex, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$SurahsTableAnnotationComposer get surahId {
    final $$SurahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableAnnotationComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AyahBookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AyahBookmarksTable,
          AyahBookmark,
          $$AyahBookmarksTableFilterComposer,
          $$AyahBookmarksTableOrderingComposer,
          $$AyahBookmarksTableAnnotationComposer,
          $$AyahBookmarksTableCreateCompanionBuilder,
          $$AyahBookmarksTableUpdateCompanionBuilder,
          (AyahBookmark, $$AyahBookmarksTableReferences),
          AyahBookmark,
          PrefetchHooks Function({bool surahId})
        > {
  $$AyahBookmarksTableTableManager(_$AppDatabase db, $AyahBookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AyahBookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AyahBookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AyahBookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> riwayah = const Value.absent(),
                Value<int> surahId = const Value.absent(),
                Value<int> ayahNumber = const Value.absent(),
                Value<int> pageNumber = const Value.absent(),
                Value<int> colorHex = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => AyahBookmarksCompanion(
                id: id,
                riwayah: riwayah,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                colorHex: colorHex,
                note: note,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> riwayah = const Value.absent(),
                required int surahId,
                required int ayahNumber,
                required int pageNumber,
                Value<int> colorHex = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => AyahBookmarksCompanion.insert(
                id: id,
                riwayah: riwayah,
                surahId: surahId,
                ayahNumber: ayahNumber,
                pageNumber: pageNumber,
                colorHex: colorHex,
                note: note,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AyahBookmarksTable, AyahBookmark>(table),
                  $$AyahBookmarksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({surahId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (surahId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.surahId,
                        referencedTable: $$AyahBookmarksTableReferences
                            ._surahIdTable(db),
                        referencedColumn: $$AyahBookmarksTableReferences
                            ._surahIdTable(db)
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
        ),
      );
}

typedef $$AyahBookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AyahBookmarksTable,
      AyahBookmark,
      $$AyahBookmarksTableFilterComposer,
      $$AyahBookmarksTableOrderingComposer,
      $$AyahBookmarksTableAnnotationComposer,
      $$AyahBookmarksTableCreateCompanionBuilder,
      $$AyahBookmarksTableUpdateCompanionBuilder,
      (AyahBookmark, $$AyahBookmarksTableReferences),
      AyahBookmark,
      PrefetchHooks Function({bool surahId})
    >;
typedef $$TafsirEntriesTableCreateCompanionBuilder =
    TafsirEntriesCompanion Function({
      Value<int> id,
      required String editionSlug,
      required int surahId,
      required int ayahNumber,
      required String content,
      Value<DateTime> cachedAt,
    });
typedef $$TafsirEntriesTableUpdateCompanionBuilder =
    TafsirEntriesCompanion Function({
      Value<int> id,
      Value<String> editionSlug,
      Value<int> surahId,
      Value<int> ayahNumber,
      Value<String> content,
      Value<DateTime> cachedAt,
    });

final class $$TafsirEntriesTableReferences
    extends BaseReferences<_$AppDatabase, $TafsirEntriesTable, TafsirEntry> {
  $$TafsirEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SurahsTable _surahIdTable(_$AppDatabase db) =>
      db.surahs.createAlias('tafsir_entries__surah_id__surahs__id');

  $$SurahsTableProcessedTableManager get surahId {
    final $_column = $_itemColumn<int>('surah_id')!;

    final manager = $$SurahsTableTableManager(
      $_db,
      $_db.surahs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_surahIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TafsirEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $TafsirEntriesTable> {
  $$TafsirEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editionSlug => $composableBuilder(
    column: $table.editionSlug,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SurahsTableFilterComposer get surahId {
    final $$SurahsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableFilterComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TafsirEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $TafsirEntriesTable> {
  $$TafsirEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editionSlug => $composableBuilder(
    column: $table.editionSlug,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SurahsTableOrderingComposer get surahId {
    final $$SurahsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableOrderingComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TafsirEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TafsirEntriesTable> {
  $$TafsirEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get editionSlug => $composableBuilder(
    column: $table.editionSlug,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ayahNumber => $composableBuilder(
    column: $table.ayahNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<DateTime> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);

  $$SurahsTableAnnotationComposer get surahId {
    final $$SurahsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.surahId,
      referencedTable: $db.surahs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurahsTableAnnotationComposer(
            $db: $db,
            $table: $db.surahs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TafsirEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TafsirEntriesTable,
          TafsirEntry,
          $$TafsirEntriesTableFilterComposer,
          $$TafsirEntriesTableOrderingComposer,
          $$TafsirEntriesTableAnnotationComposer,
          $$TafsirEntriesTableCreateCompanionBuilder,
          $$TafsirEntriesTableUpdateCompanionBuilder,
          (TafsirEntry, $$TafsirEntriesTableReferences),
          TafsirEntry,
          PrefetchHooks Function({bool surahId})
        > {
  $$TafsirEntriesTableTableManager(_$AppDatabase db, $TafsirEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TafsirEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TafsirEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TafsirEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> editionSlug = const Value.absent(),
                Value<int> surahId = const Value.absent(),
                Value<int> ayahNumber = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<DateTime> cachedAt = const Value.absent(),
              }) => TafsirEntriesCompanion(
                id: id,
                editionSlug: editionSlug,
                surahId: surahId,
                ayahNumber: ayahNumber,
                content: content,
                cachedAt: cachedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String editionSlug,
                required int surahId,
                required int ayahNumber,
                required String content,
                Value<DateTime> cachedAt = const Value.absent(),
              }) => TafsirEntriesCompanion.insert(
                id: id,
                editionSlug: editionSlug,
                surahId: surahId,
                ayahNumber: ayahNumber,
                content: content,
                cachedAt: cachedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TafsirEntriesTable, TafsirEntry>(table),
                  $$TafsirEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({surahId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (surahId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.surahId,
                        referencedTable: $$TafsirEntriesTableReferences
                            ._surahIdTable(db),
                        referencedColumn: $$TafsirEntriesTableReferences
                            ._surahIdTable(db)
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
        ),
      );
}

typedef $$TafsirEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TafsirEntriesTable,
      TafsirEntry,
      $$TafsirEntriesTableFilterComposer,
      $$TafsirEntriesTableOrderingComposer,
      $$TafsirEntriesTableAnnotationComposer,
      $$TafsirEntriesTableCreateCompanionBuilder,
      $$TafsirEntriesTableUpdateCompanionBuilder,
      (TafsirEntry, $$TafsirEntriesTableReferences),
      TafsirEntry,
      PrefetchHooks Function({bool surahId})
    >;
typedef $$AdhkarCategoriesTableCreateCompanionBuilder =
    AdhkarCategoriesCompanion Function({
      Value<int> id,
      required String titleAr,
      required String iconKey,
      required int sortOrder,
    });
typedef $$AdhkarCategoriesTableUpdateCompanionBuilder =
    AdhkarCategoriesCompanion Function({
      Value<int> id,
      Value<String> titleAr,
      Value<String> iconKey,
      Value<int> sortOrder,
    });

final class $$AdhkarCategoriesTableReferences
    extends
        BaseReferences<_$AppDatabase, $AdhkarCategoriesTable, AdhkarCategory> {
  $$AdhkarCategoriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$AdhkarItemsTable, List<AdhkarItem>>
  _adhkarItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.adhkarItems,
    aliasName: 'adhkar_categories__id__adhkar_items__category_id',
  );

  $$AdhkarItemsTableProcessedTableManager get adhkarItemsRefs {
    final manager = $$AdhkarItemsTableTableManager(
      $_db,
      $_db.adhkarItems,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_adhkarItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AdhkarCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $AdhkarCategoriesTable> {
  $$AdhkarCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleAr => $composableBuilder(
    column: $table.titleAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> adhkarItemsRefs(
    Expression<bool> Function($$AdhkarItemsTableFilterComposer f) f,
  ) {
    final $$AdhkarItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhkarItems,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhkarItemsTableFilterComposer(
            $db: $db,
            $table: $db.adhkarItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AdhkarCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $AdhkarCategoriesTable> {
  $$AdhkarCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleAr => $composableBuilder(
    column: $table.titleAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AdhkarCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdhkarCategoriesTable> {
  $$AdhkarCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get titleAr =>
      $composableBuilder(column: $table.titleAr, builder: (column) => column);

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> adhkarItemsRefs<T extends Object>(
    Expression<T> Function($$AdhkarItemsTableAnnotationComposer a) f,
  ) {
    final $$AdhkarItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhkarItems,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhkarItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.adhkarItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AdhkarCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdhkarCategoriesTable,
          AdhkarCategory,
          $$AdhkarCategoriesTableFilterComposer,
          $$AdhkarCategoriesTableOrderingComposer,
          $$AdhkarCategoriesTableAnnotationComposer,
          $$AdhkarCategoriesTableCreateCompanionBuilder,
          $$AdhkarCategoriesTableUpdateCompanionBuilder,
          (AdhkarCategory, $$AdhkarCategoriesTableReferences),
          AdhkarCategory,
          PrefetchHooks Function({bool adhkarItemsRefs})
        > {
  $$AdhkarCategoriesTableTableManager(
    _$AppDatabase db,
    $AdhkarCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdhkarCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdhkarCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AdhkarCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> titleAr = const Value.absent(),
                Value<String> iconKey = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => AdhkarCategoriesCompanion(
                id: id,
                titleAr: titleAr,
                iconKey: iconKey,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String titleAr,
                required String iconKey,
                required int sortOrder,
              }) => AdhkarCategoriesCompanion.insert(
                id: id,
                titleAr: titleAr,
                iconKey: iconKey,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AdhkarCategoriesTable, AdhkarCategory>(table),
                  $$AdhkarCategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({adhkarItemsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (adhkarItemsRefs) db.adhkarItems],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (adhkarItemsRefs)
                    await $_getPrefetchedDataByColumns<
                      AdhkarCategory,
                      $AdhkarCategoriesTable,
                      AdhkarItem,
                      $AdhkarItemsTable
                    >(
                      currentTable: table,
                      referencedTable: $$AdhkarCategoriesTableReferences
                          ._adhkarItemsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$AdhkarCategoriesTableReferences(
                            db,
                            table,
                            p0,
                          ).adhkarItemsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$AdhkarCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdhkarCategoriesTable,
      AdhkarCategory,
      $$AdhkarCategoriesTableFilterComposer,
      $$AdhkarCategoriesTableOrderingComposer,
      $$AdhkarCategoriesTableAnnotationComposer,
      $$AdhkarCategoriesTableCreateCompanionBuilder,
      $$AdhkarCategoriesTableUpdateCompanionBuilder,
      (AdhkarCategory, $$AdhkarCategoriesTableReferences),
      AdhkarCategory,
      PrefetchHooks Function({bool adhkarItemsRefs})
    >;
typedef $$AdhkarItemsTableCreateCompanionBuilder =
    AdhkarItemsCompanion Function({
      Value<int> id,
      required int categoryId,
      required String contentAr,
      Value<String> referenceAr,
      Value<String> virtueAr,
      Value<int> targetCount,
      Value<int> currentCount,
      Value<String?> lastUpdatedDate,
      Value<bool> isFavorite,
      required int sortOrder,
    });
typedef $$AdhkarItemsTableUpdateCompanionBuilder =
    AdhkarItemsCompanion Function({
      Value<int> id,
      Value<int> categoryId,
      Value<String> contentAr,
      Value<String> referenceAr,
      Value<String> virtueAr,
      Value<int> targetCount,
      Value<int> currentCount,
      Value<String?> lastUpdatedDate,
      Value<bool> isFavorite,
      Value<int> sortOrder,
    });

final class $$AdhkarItemsTableReferences
    extends BaseReferences<_$AppDatabase, $AdhkarItemsTable, AdhkarItem> {
  $$AdhkarItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $AdhkarCategoriesTable _categoryIdTable(_$AppDatabase db) => db
      .adhkarCategories
      .createAlias('adhkar_items__category_id__adhkar_categories__id');

  $$AdhkarCategoriesTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<int>('category_id')!;

    final manager = $$AdhkarCategoriesTableTableManager(
      $_db,
      $_db.adhkarCategories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AdhkarItemsTableFilterComposer
    extends Composer<_$AppDatabase, $AdhkarItemsTable> {
  $$AdhkarItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentAr => $composableBuilder(
    column: $table.contentAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get referenceAr => $composableBuilder(
    column: $table.referenceAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get virtueAr => $composableBuilder(
    column: $table.virtueAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$AdhkarCategoriesTableFilterComposer get categoryId {
    final $$AdhkarCategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.adhkarCategories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhkarCategoriesTableFilterComposer(
            $db: $db,
            $table: $db.adhkarCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhkarItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $AdhkarItemsTable> {
  $$AdhkarItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentAr => $composableBuilder(
    column: $table.contentAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get referenceAr => $composableBuilder(
    column: $table.referenceAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get virtueAr => $composableBuilder(
    column: $table.virtueAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$AdhkarCategoriesTableOrderingComposer get categoryId {
    final $$AdhkarCategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.adhkarCategories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhkarCategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.adhkarCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhkarItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdhkarItemsTable> {
  $$AdhkarItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contentAr =>
      $composableBuilder(column: $table.contentAr, builder: (column) => column);

  GeneratedColumn<String> get referenceAr => $composableBuilder(
    column: $table.referenceAr,
    builder: (column) => column,
  );

  GeneratedColumn<String> get virtueAr =>
      $composableBuilder(column: $table.virtueAr, builder: (column) => column);

  GeneratedColumn<int> get targetCount => $composableBuilder(
    column: $table.targetCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$AdhkarCategoriesTableAnnotationComposer get categoryId {
    final $$AdhkarCategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.adhkarCategories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhkarCategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.adhkarCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhkarItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdhkarItemsTable,
          AdhkarItem,
          $$AdhkarItemsTableFilterComposer,
          $$AdhkarItemsTableOrderingComposer,
          $$AdhkarItemsTableAnnotationComposer,
          $$AdhkarItemsTableCreateCompanionBuilder,
          $$AdhkarItemsTableUpdateCompanionBuilder,
          (AdhkarItem, $$AdhkarItemsTableReferences),
          AdhkarItem,
          PrefetchHooks Function({bool categoryId})
        > {
  $$AdhkarItemsTableTableManager(_$AppDatabase db, $AdhkarItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdhkarItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdhkarItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AdhkarItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> categoryId = const Value.absent(),
                Value<String> contentAr = const Value.absent(),
                Value<String> referenceAr = const Value.absent(),
                Value<String> virtueAr = const Value.absent(),
                Value<int> targetCount = const Value.absent(),
                Value<int> currentCount = const Value.absent(),
                Value<String?> lastUpdatedDate = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => AdhkarItemsCompanion(
                id: id,
                categoryId: categoryId,
                contentAr: contentAr,
                referenceAr: referenceAr,
                virtueAr: virtueAr,
                targetCount: targetCount,
                currentCount: currentCount,
                lastUpdatedDate: lastUpdatedDate,
                isFavorite: isFavorite,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int categoryId,
                required String contentAr,
                Value<String> referenceAr = const Value.absent(),
                Value<String> virtueAr = const Value.absent(),
                Value<int> targetCount = const Value.absent(),
                Value<int> currentCount = const Value.absent(),
                Value<String?> lastUpdatedDate = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                required int sortOrder,
              }) => AdhkarItemsCompanion.insert(
                id: id,
                categoryId: categoryId,
                contentAr: contentAr,
                referenceAr: referenceAr,
                virtueAr: virtueAr,
                targetCount: targetCount,
                currentCount: currentCount,
                lastUpdatedDate: lastUpdatedDate,
                isFavorite: isFavorite,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AdhkarItemsTable, AdhkarItem>(table),
                  $$AdhkarItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categoryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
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
                      dynamic
                    >
                  >(state) {
                    if (categoryId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.categoryId,
                        referencedTable: $$AdhkarItemsTableReferences
                            ._categoryIdTable(db),
                        referencedColumn: $$AdhkarItemsTableReferences
                            ._categoryIdTable(db)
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
        ),
      );
}

typedef $$AdhkarItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdhkarItemsTable,
      AdhkarItem,
      $$AdhkarItemsTableFilterComposer,
      $$AdhkarItemsTableOrderingComposer,
      $$AdhkarItemsTableAnnotationComposer,
      $$AdhkarItemsTableCreateCompanionBuilder,
      $$AdhkarItemsTableUpdateCompanionBuilder,
      (AdhkarItem, $$AdhkarItemsTableReferences),
      AdhkarItem,
      PrefetchHooks Function({bool categoryId})
    >;
typedef $$TasbihCountersTableCreateCompanionBuilder =
    TasbihCountersCompanion Function({
      Value<int> id,
      required String titleAr,
      Value<int> target,
      Value<int> currentCount,
      Value<int> laps,
      Value<int> todayCount,
      Value<int> totalCount,
      Value<String?> lastUpdatedDate,
      Value<bool> isPreset,
      Value<int> sortOrder,
    });
typedef $$TasbihCountersTableUpdateCompanionBuilder =
    TasbihCountersCompanion Function({
      Value<int> id,
      Value<String> titleAr,
      Value<int> target,
      Value<int> currentCount,
      Value<int> laps,
      Value<int> todayCount,
      Value<int> totalCount,
      Value<String?> lastUpdatedDate,
      Value<bool> isPreset,
      Value<int> sortOrder,
    });

class $$TasbihCountersTableFilterComposer
    extends Composer<_$AppDatabase, $TasbihCountersTable> {
  $$TasbihCountersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleAr => $composableBuilder(
    column: $table.titleAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get laps => $composableBuilder(
    column: $table.laps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get todayCount => $composableBuilder(
    column: $table.todayCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPreset => $composableBuilder(
    column: $table.isPreset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasbihCountersTableOrderingComposer
    extends Composer<_$AppDatabase, $TasbihCountersTable> {
  $$TasbihCountersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleAr => $composableBuilder(
    column: $table.titleAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get laps => $composableBuilder(
    column: $table.laps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get todayCount => $composableBuilder(
    column: $table.todayCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPreset => $composableBuilder(
    column: $table.isPreset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasbihCountersTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasbihCountersTable> {
  $$TasbihCountersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get titleAr =>
      $composableBuilder(column: $table.titleAr, builder: (column) => column);

  GeneratedColumn<int> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<int> get currentCount => $composableBuilder(
    column: $table.currentCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get laps =>
      $composableBuilder(column: $table.laps, builder: (column) => column);

  GeneratedColumn<int> get todayCount => $composableBuilder(
    column: $table.todayCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalCount => $composableBuilder(
    column: $table.totalCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastUpdatedDate => $composableBuilder(
    column: $table.lastUpdatedDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isPreset =>
      $composableBuilder(column: $table.isPreset, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$TasbihCountersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasbihCountersTable,
          TasbihCounter,
          $$TasbihCountersTableFilterComposer,
          $$TasbihCountersTableOrderingComposer,
          $$TasbihCountersTableAnnotationComposer,
          $$TasbihCountersTableCreateCompanionBuilder,
          $$TasbihCountersTableUpdateCompanionBuilder,
          (
            TasbihCounter,
            BaseReferences<_$AppDatabase, $TasbihCountersTable, TasbihCounter>,
          ),
          TasbihCounter,
          PrefetchHooks Function()
        > {
  $$TasbihCountersTableTableManager(
    _$AppDatabase db,
    $TasbihCountersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasbihCountersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasbihCountersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasbihCountersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> titleAr = const Value.absent(),
                Value<int> target = const Value.absent(),
                Value<int> currentCount = const Value.absent(),
                Value<int> laps = const Value.absent(),
                Value<int> todayCount = const Value.absent(),
                Value<int> totalCount = const Value.absent(),
                Value<String?> lastUpdatedDate = const Value.absent(),
                Value<bool> isPreset = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TasbihCountersCompanion(
                id: id,
                titleAr: titleAr,
                target: target,
                currentCount: currentCount,
                laps: laps,
                todayCount: todayCount,
                totalCount: totalCount,
                lastUpdatedDate: lastUpdatedDate,
                isPreset: isPreset,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String titleAr,
                Value<int> target = const Value.absent(),
                Value<int> currentCount = const Value.absent(),
                Value<int> laps = const Value.absent(),
                Value<int> todayCount = const Value.absent(),
                Value<int> totalCount = const Value.absent(),
                Value<String?> lastUpdatedDate = const Value.absent(),
                Value<bool> isPreset = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TasbihCountersCompanion.insert(
                id: id,
                titleAr: titleAr,
                target: target,
                currentCount: currentCount,
                laps: laps,
                todayCount: todayCount,
                totalCount: totalCount,
                lastUpdatedDate: lastUpdatedDate,
                isPreset: isPreset,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasbihCountersTable, TasbihCounter>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TasbihCountersTable,
                    TasbihCounter
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasbihCountersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasbihCountersTable,
      TasbihCounter,
      $$TasbihCountersTableFilterComposer,
      $$TasbihCountersTableOrderingComposer,
      $$TasbihCountersTableAnnotationComposer,
      $$TasbihCountersTableCreateCompanionBuilder,
      $$TasbihCountersTableUpdateCompanionBuilder,
      (
        TasbihCounter,
        BaseReferences<_$AppDatabase, $TasbihCountersTable, TasbihCounter>,
      ),
      TasbihCounter,
      PrefetchHooks Function()
    >;
typedef $$IslamicEventRemindersTableCreateCompanionBuilder =
    IslamicEventRemindersCompanion Function({
      required String eventKey,
      Value<bool> isEnabled,
      Value<int> notifyDaysBefore,
      Value<int> rowid,
    });
typedef $$IslamicEventRemindersTableUpdateCompanionBuilder =
    IslamicEventRemindersCompanion Function({
      Value<String> eventKey,
      Value<bool> isEnabled,
      Value<int> notifyDaysBefore,
      Value<int> rowid,
    });

class $$IslamicEventRemindersTableFilterComposer
    extends Composer<_$AppDatabase, $IslamicEventRemindersTable> {
  $$IslamicEventRemindersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventKey => $composableBuilder(
    column: $table.eventKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get notifyDaysBefore => $composableBuilder(
    column: $table.notifyDaysBefore,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IslamicEventRemindersTableOrderingComposer
    extends Composer<_$AppDatabase, $IslamicEventRemindersTable> {
  $$IslamicEventRemindersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventKey => $composableBuilder(
    column: $table.eventKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get notifyDaysBefore => $composableBuilder(
    column: $table.notifyDaysBefore,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IslamicEventRemindersTableAnnotationComposer
    extends Composer<_$AppDatabase, $IslamicEventRemindersTable> {
  $$IslamicEventRemindersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventKey =>
      $composableBuilder(column: $table.eventKey, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<int> get notifyDaysBefore => $composableBuilder(
    column: $table.notifyDaysBefore,
    builder: (column) => column,
  );
}

class $$IslamicEventRemindersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $IslamicEventRemindersTable,
          IslamicEventReminder,
          $$IslamicEventRemindersTableFilterComposer,
          $$IslamicEventRemindersTableOrderingComposer,
          $$IslamicEventRemindersTableAnnotationComposer,
          $$IslamicEventRemindersTableCreateCompanionBuilder,
          $$IslamicEventRemindersTableUpdateCompanionBuilder,
          (
            IslamicEventReminder,
            BaseReferences<
              _$AppDatabase,
              $IslamicEventRemindersTable,
              IslamicEventReminder
            >,
          ),
          IslamicEventReminder,
          PrefetchHooks Function()
        > {
  $$IslamicEventRemindersTableTableManager(
    _$AppDatabase db,
    $IslamicEventRemindersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IslamicEventRemindersTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$IslamicEventRemindersTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$IslamicEventRemindersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> eventKey = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<int> notifyDaysBefore = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IslamicEventRemindersCompanion(
                eventKey: eventKey,
                isEnabled: isEnabled,
                notifyDaysBefore: notifyDaysBefore,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventKey,
                Value<bool> isEnabled = const Value.absent(),
                Value<int> notifyDaysBefore = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => IslamicEventRemindersCompanion.insert(
                eventKey: eventKey,
                isEnabled: isEnabled,
                notifyDaysBefore: notifyDaysBefore,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $IslamicEventRemindersTable,
                    IslamicEventReminder
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $IslamicEventRemindersTable,
                    IslamicEventReminder
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IslamicEventRemindersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $IslamicEventRemindersTable,
      IslamicEventReminder,
      $$IslamicEventRemindersTableFilterComposer,
      $$IslamicEventRemindersTableOrderingComposer,
      $$IslamicEventRemindersTableAnnotationComposer,
      $$IslamicEventRemindersTableCreateCompanionBuilder,
      $$IslamicEventRemindersTableUpdateCompanionBuilder,
      (
        IslamicEventReminder,
        BaseReferences<
          _$AppDatabase,
          $IslamicEventRemindersTable,
          IslamicEventReminder
        >,
      ),
      IslamicEventReminder,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SurahsTableTableManager get surahs =>
      $$SurahsTableTableManager(_db, _db.surahs);
  $$AyahsTableTableManager get ayahs =>
      $$AyahsTableTableManager(_db, _db.ayahs);
  $$WarshAyahsTableTableManager get warshAyahs =>
      $$WarshAyahsTableTableManager(_db, _db.warshAyahs);
  $$AyahBookmarksTableTableManager get ayahBookmarks =>
      $$AyahBookmarksTableTableManager(_db, _db.ayahBookmarks);
  $$TafsirEntriesTableTableManager get tafsirEntries =>
      $$TafsirEntriesTableTableManager(_db, _db.tafsirEntries);
  $$AdhkarCategoriesTableTableManager get adhkarCategories =>
      $$AdhkarCategoriesTableTableManager(_db, _db.adhkarCategories);
  $$AdhkarItemsTableTableManager get adhkarItems =>
      $$AdhkarItemsTableTableManager(_db, _db.adhkarItems);
  $$TasbihCountersTableTableManager get tasbihCounters =>
      $$TasbihCountersTableTableManager(_db, _db.tasbihCounters);
  $$IslamicEventRemindersTableTableManager get islamicEventReminders =>
      $$IslamicEventRemindersTableTableManager(_db, _db.islamicEventReminders);
}
