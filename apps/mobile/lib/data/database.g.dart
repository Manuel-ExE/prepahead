// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $QuestionsTable extends Questions
    with TableInfo<$QuestionsTable, Question> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _examMeta = const VerificationMeta('exam');
  @override
  late final GeneratedColumn<String> exam = GeneratedColumn<String>(
    'exam',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('JAMB_UTME'),
  );
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<String> subjectId = GeneratedColumn<String>(
    'subject_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _topicMeta = const VerificationMeta('topic');
  @override
  late final GeneratedColumn<String> topic = GeneratedColumn<String>(
    'topic',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _topicIdMeta = const VerificationMeta(
    'topicId',
  );
  @override
  late final GeneratedColumn<String> topicId = GeneratedColumn<String>(
    'topic_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mappingStatusMeta = const VerificationMeta(
    'mappingStatus',
  );
  @override
  late final GeneratedColumn<String> mappingStatus = GeneratedColumn<String>(
    'mapping_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('legacy'),
  );
  static const VerificationMeta _mappingConfidenceMeta = const VerificationMeta(
    'mappingConfidence',
  );
  @override
  late final GeneratedColumn<double> mappingConfidence =
      GeneratedColumn<double>(
        'mapping_confidence',
        aliasedName,
        false,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
        defaultValue: const Constant(0.0),
      );
  static const VerificationMeta _sourceStatusMeta = const VerificationMeta(
    'sourceStatus',
  );
  @override
  late final GeneratedColumn<String> sourceStatus = GeneratedColumn<String>(
    'source_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('unverified'),
  );
  static const VerificationMeta _promptMeta = const VerificationMeta('prompt');
  @override
  late final GeneratedColumn<String> prompt = GeneratedColumn<String>(
    'prompt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _optionsJsonMeta = const VerificationMeta(
    'optionsJson',
  );
  @override
  late final GeneratedColumn<String> optionsJson = GeneratedColumn<String>(
    'options_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _correctOptionIdMeta = const VerificationMeta(
    'correctOptionId',
  );
  @override
  late final GeneratedColumn<String> correctOptionId = GeneratedColumn<String>(
    'correct_option_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _explanationMeta = const VerificationMeta(
    'explanation',
  );
  @override
  late final GeneratedColumn<String> explanation = GeneratedColumn<String>(
    'explanation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceLabelMeta = const VerificationMeta(
    'sourceLabel',
  );
  @override
  late final GeneratedColumn<String> sourceLabel = GeneratedColumn<String>(
    'source_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _schemaVersionMeta = const VerificationMeta(
    'schemaVersion',
  );
  @override
  late final GeneratedColumn<int> schemaVersion = GeneratedColumn<int>(
    'schema_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    exam,
    subjectId,
    topic,
    topicId,
    mappingStatus,
    mappingConfidence,
    sourceStatus,
    prompt,
    optionsJson,
    correctOptionId,
    explanation,
    sourceLabel,
    schemaVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'questions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Question> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('exam')) {
      context.handle(
        _examMeta,
        exam.isAcceptableOrUnknown(data['exam']!, _examMeta),
      );
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('topic')) {
      context.handle(
        _topicMeta,
        topic.isAcceptableOrUnknown(data['topic']!, _topicMeta),
      );
    } else if (isInserting) {
      context.missing(_topicMeta);
    }
    if (data.containsKey('topic_id')) {
      context.handle(
        _topicIdMeta,
        topicId.isAcceptableOrUnknown(data['topic_id']!, _topicIdMeta),
      );
    }
    if (data.containsKey('mapping_status')) {
      context.handle(
        _mappingStatusMeta,
        mappingStatus.isAcceptableOrUnknown(
          data['mapping_status']!,
          _mappingStatusMeta,
        ),
      );
    }
    if (data.containsKey('mapping_confidence')) {
      context.handle(
        _mappingConfidenceMeta,
        mappingConfidence.isAcceptableOrUnknown(
          data['mapping_confidence']!,
          _mappingConfidenceMeta,
        ),
      );
    }
    if (data.containsKey('source_status')) {
      context.handle(
        _sourceStatusMeta,
        sourceStatus.isAcceptableOrUnknown(
          data['source_status']!,
          _sourceStatusMeta,
        ),
      );
    }
    if (data.containsKey('prompt')) {
      context.handle(
        _promptMeta,
        prompt.isAcceptableOrUnknown(data['prompt']!, _promptMeta),
      );
    } else if (isInserting) {
      context.missing(_promptMeta);
    }
    if (data.containsKey('options_json')) {
      context.handle(
        _optionsJsonMeta,
        optionsJson.isAcceptableOrUnknown(
          data['options_json']!,
          _optionsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_optionsJsonMeta);
    }
    if (data.containsKey('correct_option_id')) {
      context.handle(
        _correctOptionIdMeta,
        correctOptionId.isAcceptableOrUnknown(
          data['correct_option_id']!,
          _correctOptionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_correctOptionIdMeta);
    }
    if (data.containsKey('explanation')) {
      context.handle(
        _explanationMeta,
        explanation.isAcceptableOrUnknown(
          data['explanation']!,
          _explanationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_explanationMeta);
    }
    if (data.containsKey('source_label')) {
      context.handle(
        _sourceLabelMeta,
        sourceLabel.isAcceptableOrUnknown(
          data['source_label']!,
          _sourceLabelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sourceLabelMeta);
    }
    if (data.containsKey('schema_version')) {
      context.handle(
        _schemaVersionMeta,
        schemaVersion.isAcceptableOrUnknown(
          data['schema_version']!,
          _schemaVersionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Question map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Question(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      exam:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}exam'],
          )!,
      subjectId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}subject_id'],
          )!,
      topic:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}topic'],
          )!,
      topicId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}topic_id'],
      ),
      mappingStatus:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}mapping_status'],
          )!,
      mappingConfidence:
          attachedDatabase.typeMapping.read(
            DriftSqlType.double,
            data['${effectivePrefix}mapping_confidence'],
          )!,
      sourceStatus:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}source_status'],
          )!,
      prompt:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}prompt'],
          )!,
      optionsJson:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}options_json'],
          )!,
      correctOptionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}correct_option_id'],
          )!,
      explanation:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}explanation'],
          )!,
      sourceLabel:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}source_label'],
          )!,
      schemaVersion:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}schema_version'],
          )!,
    );
  }

  @override
  $QuestionsTable createAlias(String alias) {
    return $QuestionsTable(attachedDatabase, alias);
  }
}

class Question extends DataClass implements Insertable<Question> {
  final String id;
  final String exam;
  final String subjectId;
  final String topic;

  /// Legacy display topic retained for saved-attempt and pack compatibility.
  final String? topicId;
  final String mappingStatus;
  final double mappingConfidence;
  final String sourceStatus;
  final String prompt;
  final String optionsJson;
  final String correctOptionId;
  final String explanation;
  final String sourceLabel;
  final int schemaVersion;
  const Question({
    required this.id,
    required this.exam,
    required this.subjectId,
    required this.topic,
    this.topicId,
    required this.mappingStatus,
    required this.mappingConfidence,
    required this.sourceStatus,
    required this.prompt,
    required this.optionsJson,
    required this.correctOptionId,
    required this.explanation,
    required this.sourceLabel,
    required this.schemaVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['exam'] = Variable<String>(exam);
    map['subject_id'] = Variable<String>(subjectId);
    map['topic'] = Variable<String>(topic);
    if (!nullToAbsent || topicId != null) {
      map['topic_id'] = Variable<String>(topicId);
    }
    map['mapping_status'] = Variable<String>(mappingStatus);
    map['mapping_confidence'] = Variable<double>(mappingConfidence);
    map['source_status'] = Variable<String>(sourceStatus);
    map['prompt'] = Variable<String>(prompt);
    map['options_json'] = Variable<String>(optionsJson);
    map['correct_option_id'] = Variable<String>(correctOptionId);
    map['explanation'] = Variable<String>(explanation);
    map['source_label'] = Variable<String>(sourceLabel);
    map['schema_version'] = Variable<int>(schemaVersion);
    return map;
  }

  QuestionsCompanion toCompanion(bool nullToAbsent) {
    return QuestionsCompanion(
      id: Value(id),
      exam: Value(exam),
      subjectId: Value(subjectId),
      topic: Value(topic),
      topicId:
          topicId == null && nullToAbsent
              ? const Value.absent()
              : Value(topicId),
      mappingStatus: Value(mappingStatus),
      mappingConfidence: Value(mappingConfidence),
      sourceStatus: Value(sourceStatus),
      prompt: Value(prompt),
      optionsJson: Value(optionsJson),
      correctOptionId: Value(correctOptionId),
      explanation: Value(explanation),
      sourceLabel: Value(sourceLabel),
      schemaVersion: Value(schemaVersion),
    );
  }

  factory Question.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Question(
      id: serializer.fromJson<String>(json['id']),
      exam: serializer.fromJson<String>(json['exam']),
      subjectId: serializer.fromJson<String>(json['subjectId']),
      topic: serializer.fromJson<String>(json['topic']),
      topicId: serializer.fromJson<String?>(json['topicId']),
      mappingStatus: serializer.fromJson<String>(json['mappingStatus']),
      mappingConfidence: serializer.fromJson<double>(json['mappingConfidence']),
      sourceStatus: serializer.fromJson<String>(json['sourceStatus']),
      prompt: serializer.fromJson<String>(json['prompt']),
      optionsJson: serializer.fromJson<String>(json['optionsJson']),
      correctOptionId: serializer.fromJson<String>(json['correctOptionId']),
      explanation: serializer.fromJson<String>(json['explanation']),
      sourceLabel: serializer.fromJson<String>(json['sourceLabel']),
      schemaVersion: serializer.fromJson<int>(json['schemaVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'exam': serializer.toJson<String>(exam),
      'subjectId': serializer.toJson<String>(subjectId),
      'topic': serializer.toJson<String>(topic),
      'topicId': serializer.toJson<String?>(topicId),
      'mappingStatus': serializer.toJson<String>(mappingStatus),
      'mappingConfidence': serializer.toJson<double>(mappingConfidence),
      'sourceStatus': serializer.toJson<String>(sourceStatus),
      'prompt': serializer.toJson<String>(prompt),
      'optionsJson': serializer.toJson<String>(optionsJson),
      'correctOptionId': serializer.toJson<String>(correctOptionId),
      'explanation': serializer.toJson<String>(explanation),
      'sourceLabel': serializer.toJson<String>(sourceLabel),
      'schemaVersion': serializer.toJson<int>(schemaVersion),
    };
  }

  Question copyWith({
    String? id,
    String? exam,
    String? subjectId,
    String? topic,
    Value<String?> topicId = const Value.absent(),
    String? mappingStatus,
    double? mappingConfidence,
    String? sourceStatus,
    String? prompt,
    String? optionsJson,
    String? correctOptionId,
    String? explanation,
    String? sourceLabel,
    int? schemaVersion,
  }) => Question(
    id: id ?? this.id,
    exam: exam ?? this.exam,
    subjectId: subjectId ?? this.subjectId,
    topic: topic ?? this.topic,
    topicId: topicId.present ? topicId.value : this.topicId,
    mappingStatus: mappingStatus ?? this.mappingStatus,
    mappingConfidence: mappingConfidence ?? this.mappingConfidence,
    sourceStatus: sourceStatus ?? this.sourceStatus,
    prompt: prompt ?? this.prompt,
    optionsJson: optionsJson ?? this.optionsJson,
    correctOptionId: correctOptionId ?? this.correctOptionId,
    explanation: explanation ?? this.explanation,
    sourceLabel: sourceLabel ?? this.sourceLabel,
    schemaVersion: schemaVersion ?? this.schemaVersion,
  );
  Question copyWithCompanion(QuestionsCompanion data) {
    return Question(
      id: data.id.present ? data.id.value : this.id,
      exam: data.exam.present ? data.exam.value : this.exam,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      topic: data.topic.present ? data.topic.value : this.topic,
      topicId: data.topicId.present ? data.topicId.value : this.topicId,
      mappingStatus:
          data.mappingStatus.present
              ? data.mappingStatus.value
              : this.mappingStatus,
      mappingConfidence:
          data.mappingConfidence.present
              ? data.mappingConfidence.value
              : this.mappingConfidence,
      sourceStatus:
          data.sourceStatus.present
              ? data.sourceStatus.value
              : this.sourceStatus,
      prompt: data.prompt.present ? data.prompt.value : this.prompt,
      optionsJson:
          data.optionsJson.present ? data.optionsJson.value : this.optionsJson,
      correctOptionId:
          data.correctOptionId.present
              ? data.correctOptionId.value
              : this.correctOptionId,
      explanation:
          data.explanation.present ? data.explanation.value : this.explanation,
      sourceLabel:
          data.sourceLabel.present ? data.sourceLabel.value : this.sourceLabel,
      schemaVersion:
          data.schemaVersion.present
              ? data.schemaVersion.value
              : this.schemaVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Question(')
          ..write('id: $id, ')
          ..write('exam: $exam, ')
          ..write('subjectId: $subjectId, ')
          ..write('topic: $topic, ')
          ..write('topicId: $topicId, ')
          ..write('mappingStatus: $mappingStatus, ')
          ..write('mappingConfidence: $mappingConfidence, ')
          ..write('sourceStatus: $sourceStatus, ')
          ..write('prompt: $prompt, ')
          ..write('optionsJson: $optionsJson, ')
          ..write('correctOptionId: $correctOptionId, ')
          ..write('explanation: $explanation, ')
          ..write('sourceLabel: $sourceLabel, ')
          ..write('schemaVersion: $schemaVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    exam,
    subjectId,
    topic,
    topicId,
    mappingStatus,
    mappingConfidence,
    sourceStatus,
    prompt,
    optionsJson,
    correctOptionId,
    explanation,
    sourceLabel,
    schemaVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Question &&
          other.id == this.id &&
          other.exam == this.exam &&
          other.subjectId == this.subjectId &&
          other.topic == this.topic &&
          other.topicId == this.topicId &&
          other.mappingStatus == this.mappingStatus &&
          other.mappingConfidence == this.mappingConfidence &&
          other.sourceStatus == this.sourceStatus &&
          other.prompt == this.prompt &&
          other.optionsJson == this.optionsJson &&
          other.correctOptionId == this.correctOptionId &&
          other.explanation == this.explanation &&
          other.sourceLabel == this.sourceLabel &&
          other.schemaVersion == this.schemaVersion);
}

class QuestionsCompanion extends UpdateCompanion<Question> {
  final Value<String> id;
  final Value<String> exam;
  final Value<String> subjectId;
  final Value<String> topic;
  final Value<String?> topicId;
  final Value<String> mappingStatus;
  final Value<double> mappingConfidence;
  final Value<String> sourceStatus;
  final Value<String> prompt;
  final Value<String> optionsJson;
  final Value<String> correctOptionId;
  final Value<String> explanation;
  final Value<String> sourceLabel;
  final Value<int> schemaVersion;
  final Value<int> rowid;
  const QuestionsCompanion({
    this.id = const Value.absent(),
    this.exam = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.topic = const Value.absent(),
    this.topicId = const Value.absent(),
    this.mappingStatus = const Value.absent(),
    this.mappingConfidence = const Value.absent(),
    this.sourceStatus = const Value.absent(),
    this.prompt = const Value.absent(),
    this.optionsJson = const Value.absent(),
    this.correctOptionId = const Value.absent(),
    this.explanation = const Value.absent(),
    this.sourceLabel = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuestionsCompanion.insert({
    required String id,
    this.exam = const Value.absent(),
    required String subjectId,
    required String topic,
    this.topicId = const Value.absent(),
    this.mappingStatus = const Value.absent(),
    this.mappingConfidence = const Value.absent(),
    this.sourceStatus = const Value.absent(),
    required String prompt,
    required String optionsJson,
    required String correctOptionId,
    required String explanation,
    required String sourceLabel,
    this.schemaVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       subjectId = Value(subjectId),
       topic = Value(topic),
       prompt = Value(prompt),
       optionsJson = Value(optionsJson),
       correctOptionId = Value(correctOptionId),
       explanation = Value(explanation),
       sourceLabel = Value(sourceLabel);
  static Insertable<Question> custom({
    Expression<String>? id,
    Expression<String>? exam,
    Expression<String>? subjectId,
    Expression<String>? topic,
    Expression<String>? topicId,
    Expression<String>? mappingStatus,
    Expression<double>? mappingConfidence,
    Expression<String>? sourceStatus,
    Expression<String>? prompt,
    Expression<String>? optionsJson,
    Expression<String>? correctOptionId,
    Expression<String>? explanation,
    Expression<String>? sourceLabel,
    Expression<int>? schemaVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (exam != null) 'exam': exam,
      if (subjectId != null) 'subject_id': subjectId,
      if (topic != null) 'topic': topic,
      if (topicId != null) 'topic_id': topicId,
      if (mappingStatus != null) 'mapping_status': mappingStatus,
      if (mappingConfidence != null) 'mapping_confidence': mappingConfidence,
      if (sourceStatus != null) 'source_status': sourceStatus,
      if (prompt != null) 'prompt': prompt,
      if (optionsJson != null) 'options_json': optionsJson,
      if (correctOptionId != null) 'correct_option_id': correctOptionId,
      if (explanation != null) 'explanation': explanation,
      if (sourceLabel != null) 'source_label': sourceLabel,
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuestionsCompanion copyWith({
    Value<String>? id,
    Value<String>? exam,
    Value<String>? subjectId,
    Value<String>? topic,
    Value<String?>? topicId,
    Value<String>? mappingStatus,
    Value<double>? mappingConfidence,
    Value<String>? sourceStatus,
    Value<String>? prompt,
    Value<String>? optionsJson,
    Value<String>? correctOptionId,
    Value<String>? explanation,
    Value<String>? sourceLabel,
    Value<int>? schemaVersion,
    Value<int>? rowid,
  }) {
    return QuestionsCompanion(
      id: id ?? this.id,
      exam: exam ?? this.exam,
      subjectId: subjectId ?? this.subjectId,
      topic: topic ?? this.topic,
      topicId: topicId ?? this.topicId,
      mappingStatus: mappingStatus ?? this.mappingStatus,
      mappingConfidence: mappingConfidence ?? this.mappingConfidence,
      sourceStatus: sourceStatus ?? this.sourceStatus,
      prompt: prompt ?? this.prompt,
      optionsJson: optionsJson ?? this.optionsJson,
      correctOptionId: correctOptionId ?? this.correctOptionId,
      explanation: explanation ?? this.explanation,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (exam.present) {
      map['exam'] = Variable<String>(exam.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<String>(subjectId.value);
    }
    if (topic.present) {
      map['topic'] = Variable<String>(topic.value);
    }
    if (topicId.present) {
      map['topic_id'] = Variable<String>(topicId.value);
    }
    if (mappingStatus.present) {
      map['mapping_status'] = Variable<String>(mappingStatus.value);
    }
    if (mappingConfidence.present) {
      map['mapping_confidence'] = Variable<double>(mappingConfidence.value);
    }
    if (sourceStatus.present) {
      map['source_status'] = Variable<String>(sourceStatus.value);
    }
    if (prompt.present) {
      map['prompt'] = Variable<String>(prompt.value);
    }
    if (optionsJson.present) {
      map['options_json'] = Variable<String>(optionsJson.value);
    }
    if (correctOptionId.present) {
      map['correct_option_id'] = Variable<String>(correctOptionId.value);
    }
    if (explanation.present) {
      map['explanation'] = Variable<String>(explanation.value);
    }
    if (sourceLabel.present) {
      map['source_label'] = Variable<String>(sourceLabel.value);
    }
    if (schemaVersion.present) {
      map['schema_version'] = Variable<int>(schemaVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionsCompanion(')
          ..write('id: $id, ')
          ..write('exam: $exam, ')
          ..write('subjectId: $subjectId, ')
          ..write('topic: $topic, ')
          ..write('topicId: $topicId, ')
          ..write('mappingStatus: $mappingStatus, ')
          ..write('mappingConfidence: $mappingConfidence, ')
          ..write('sourceStatus: $sourceStatus, ')
          ..write('prompt: $prompt, ')
          ..write('optionsJson: $optionsJson, ')
          ..write('correctOptionId: $correctOptionId, ')
          ..write('explanation: $explanation, ')
          ..write('sourceLabel: $sourceLabel, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StudySessionsTable extends StudySessions
    with TableInfo<$StudySessionsTable, StudySession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StudySessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta(
    'startedAtMs',
  );
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentIndexMeta = const VerificationMeta(
    'currentIndex',
  );
  @override
  late final GeneratedColumn<int> currentIndex = GeneratedColumn<int>(
    'current_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('in_progress'),
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('practice'),
  );
  static const VerificationMeta _deadlineAtMsMeta = const VerificationMeta(
    'deadlineAtMs',
  );
  @override
  late final GeneratedColumn<int> deadlineAtMs = GeneratedColumn<int>(
    'deadline_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pomodoroFocusSecondsMeta =
      const VerificationMeta('pomodoroFocusSeconds');
  @override
  late final GeneratedColumn<int> pomodoroFocusSeconds = GeneratedColumn<int>(
    'pomodoro_focus_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pomodoroBreakSecondsMeta =
      const VerificationMeta('pomodoroBreakSeconds');
  @override
  late final GeneratedColumn<int> pomodoroBreakSeconds = GeneratedColumn<int>(
    'pomodoro_break_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pomodoroPhaseMeta = const VerificationMeta(
    'pomodoroPhase',
  );
  @override
  late final GeneratedColumn<String> pomodoroPhase = GeneratedColumn<String>(
    'pomodoro_phase',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pomodoroCyclesCompletedMeta =
      const VerificationMeta('pomodoroCyclesCompleted');
  @override
  late final GeneratedColumn<int> pomodoroCyclesCompleted =
      GeneratedColumn<int>(
        'pomodoro_cycles_completed',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        defaultValue: const Constant(0),
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAtMs,
    updatedAtMs,
    currentIndex,
    status,
    mode,
    deadlineAtMs,
    pomodoroFocusSeconds,
    pomodoroBreakSeconds,
    pomodoroPhase,
    pomodoroCyclesCompleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'study_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<StudySession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(
          data['started_at_ms']!,
          _startedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('current_index')) {
      context.handle(
        _currentIndexMeta,
        currentIndex.isAcceptableOrUnknown(
          data['current_index']!,
          _currentIndexMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    }
    if (data.containsKey('deadline_at_ms')) {
      context.handle(
        _deadlineAtMsMeta,
        deadlineAtMs.isAcceptableOrUnknown(
          data['deadline_at_ms']!,
          _deadlineAtMsMeta,
        ),
      );
    }
    if (data.containsKey('pomodoro_focus_seconds')) {
      context.handle(
        _pomodoroFocusSecondsMeta,
        pomodoroFocusSeconds.isAcceptableOrUnknown(
          data['pomodoro_focus_seconds']!,
          _pomodoroFocusSecondsMeta,
        ),
      );
    }
    if (data.containsKey('pomodoro_break_seconds')) {
      context.handle(
        _pomodoroBreakSecondsMeta,
        pomodoroBreakSeconds.isAcceptableOrUnknown(
          data['pomodoro_break_seconds']!,
          _pomodoroBreakSecondsMeta,
        ),
      );
    }
    if (data.containsKey('pomodoro_phase')) {
      context.handle(
        _pomodoroPhaseMeta,
        pomodoroPhase.isAcceptableOrUnknown(
          data['pomodoro_phase']!,
          _pomodoroPhaseMeta,
        ),
      );
    }
    if (data.containsKey('pomodoro_cycles_completed')) {
      context.handle(
        _pomodoroCyclesCompletedMeta,
        pomodoroCyclesCompleted.isAcceptableOrUnknown(
          data['pomodoro_cycles_completed']!,
          _pomodoroCyclesCompletedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StudySession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StudySession(
      id:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}id'],
          )!,
      startedAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}started_at_ms'],
          )!,
      updatedAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}updated_at_ms'],
          )!,
      currentIndex:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}current_index'],
          )!,
      status:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}status'],
          )!,
      mode:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}mode'],
          )!,
      deadlineAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deadline_at_ms'],
      ),
      pomodoroFocusSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pomodoro_focus_seconds'],
      ),
      pomodoroBreakSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pomodoro_break_seconds'],
      ),
      pomodoroPhase: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pomodoro_phase'],
      ),
      pomodoroCyclesCompleted:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}pomodoro_cycles_completed'],
          )!,
    );
  }

  @override
  $StudySessionsTable createAlias(String alias) {
    return $StudySessionsTable(attachedDatabase, alias);
  }
}

class StudySession extends DataClass implements Insertable<StudySession> {
  final String id;
  final int startedAtMs;
  final int updatedAtMs;
  final int currentIndex;
  final String status;
  final String mode;
  final int? deadlineAtMs;
  final int? pomodoroFocusSeconds;
  final int? pomodoroBreakSeconds;
  final String? pomodoroPhase;
  final int pomodoroCyclesCompleted;
  const StudySession({
    required this.id,
    required this.startedAtMs,
    required this.updatedAtMs,
    required this.currentIndex,
    required this.status,
    required this.mode,
    this.deadlineAtMs,
    this.pomodoroFocusSeconds,
    this.pomodoroBreakSeconds,
    this.pomodoroPhase,
    required this.pomodoroCyclesCompleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['current_index'] = Variable<int>(currentIndex);
    map['status'] = Variable<String>(status);
    map['mode'] = Variable<String>(mode);
    if (!nullToAbsent || deadlineAtMs != null) {
      map['deadline_at_ms'] = Variable<int>(deadlineAtMs);
    }
    if (!nullToAbsent || pomodoroFocusSeconds != null) {
      map['pomodoro_focus_seconds'] = Variable<int>(pomodoroFocusSeconds);
    }
    if (!nullToAbsent || pomodoroBreakSeconds != null) {
      map['pomodoro_break_seconds'] = Variable<int>(pomodoroBreakSeconds);
    }
    if (!nullToAbsent || pomodoroPhase != null) {
      map['pomodoro_phase'] = Variable<String>(pomodoroPhase);
    }
    map['pomodoro_cycles_completed'] = Variable<int>(pomodoroCyclesCompleted);
    return map;
  }

  StudySessionsCompanion toCompanion(bool nullToAbsent) {
    return StudySessionsCompanion(
      id: Value(id),
      startedAtMs: Value(startedAtMs),
      updatedAtMs: Value(updatedAtMs),
      currentIndex: Value(currentIndex),
      status: Value(status),
      mode: Value(mode),
      deadlineAtMs:
          deadlineAtMs == null && nullToAbsent
              ? const Value.absent()
              : Value(deadlineAtMs),
      pomodoroFocusSeconds:
          pomodoroFocusSeconds == null && nullToAbsent
              ? const Value.absent()
              : Value(pomodoroFocusSeconds),
      pomodoroBreakSeconds:
          pomodoroBreakSeconds == null && nullToAbsent
              ? const Value.absent()
              : Value(pomodoroBreakSeconds),
      pomodoroPhase:
          pomodoroPhase == null && nullToAbsent
              ? const Value.absent()
              : Value(pomodoroPhase),
      pomodoroCyclesCompleted: Value(pomodoroCyclesCompleted),
    );
  }

  factory StudySession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StudySession(
      id: serializer.fromJson<String>(json['id']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      currentIndex: serializer.fromJson<int>(json['currentIndex']),
      status: serializer.fromJson<String>(json['status']),
      mode: serializer.fromJson<String>(json['mode']),
      deadlineAtMs: serializer.fromJson<int?>(json['deadlineAtMs']),
      pomodoroFocusSeconds: serializer.fromJson<int?>(
        json['pomodoroFocusSeconds'],
      ),
      pomodoroBreakSeconds: serializer.fromJson<int?>(
        json['pomodoroBreakSeconds'],
      ),
      pomodoroPhase: serializer.fromJson<String?>(json['pomodoroPhase']),
      pomodoroCyclesCompleted: serializer.fromJson<int>(
        json['pomodoroCyclesCompleted'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'currentIndex': serializer.toJson<int>(currentIndex),
      'status': serializer.toJson<String>(status),
      'mode': serializer.toJson<String>(mode),
      'deadlineAtMs': serializer.toJson<int?>(deadlineAtMs),
      'pomodoroFocusSeconds': serializer.toJson<int?>(pomodoroFocusSeconds),
      'pomodoroBreakSeconds': serializer.toJson<int?>(pomodoroBreakSeconds),
      'pomodoroPhase': serializer.toJson<String?>(pomodoroPhase),
      'pomodoroCyclesCompleted': serializer.toJson<int>(
        pomodoroCyclesCompleted,
      ),
    };
  }

  StudySession copyWith({
    String? id,
    int? startedAtMs,
    int? updatedAtMs,
    int? currentIndex,
    String? status,
    String? mode,
    Value<int?> deadlineAtMs = const Value.absent(),
    Value<int?> pomodoroFocusSeconds = const Value.absent(),
    Value<int?> pomodoroBreakSeconds = const Value.absent(),
    Value<String?> pomodoroPhase = const Value.absent(),
    int? pomodoroCyclesCompleted,
  }) => StudySession(
    id: id ?? this.id,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    currentIndex: currentIndex ?? this.currentIndex,
    status: status ?? this.status,
    mode: mode ?? this.mode,
    deadlineAtMs: deadlineAtMs.present ? deadlineAtMs.value : this.deadlineAtMs,
    pomodoroFocusSeconds:
        pomodoroFocusSeconds.present
            ? pomodoroFocusSeconds.value
            : this.pomodoroFocusSeconds,
    pomodoroBreakSeconds:
        pomodoroBreakSeconds.present
            ? pomodoroBreakSeconds.value
            : this.pomodoroBreakSeconds,
    pomodoroPhase:
        pomodoroPhase.present ? pomodoroPhase.value : this.pomodoroPhase,
    pomodoroCyclesCompleted:
        pomodoroCyclesCompleted ?? this.pomodoroCyclesCompleted,
  );
  StudySession copyWithCompanion(StudySessionsCompanion data) {
    return StudySession(
      id: data.id.present ? data.id.value : this.id,
      startedAtMs:
          data.startedAtMs.present ? data.startedAtMs.value : this.startedAtMs,
      updatedAtMs:
          data.updatedAtMs.present ? data.updatedAtMs.value : this.updatedAtMs,
      currentIndex:
          data.currentIndex.present
              ? data.currentIndex.value
              : this.currentIndex,
      status: data.status.present ? data.status.value : this.status,
      mode: data.mode.present ? data.mode.value : this.mode,
      deadlineAtMs:
          data.deadlineAtMs.present
              ? data.deadlineAtMs.value
              : this.deadlineAtMs,
      pomodoroFocusSeconds:
          data.pomodoroFocusSeconds.present
              ? data.pomodoroFocusSeconds.value
              : this.pomodoroFocusSeconds,
      pomodoroBreakSeconds:
          data.pomodoroBreakSeconds.present
              ? data.pomodoroBreakSeconds.value
              : this.pomodoroBreakSeconds,
      pomodoroPhase:
          data.pomodoroPhase.present
              ? data.pomodoroPhase.value
              : this.pomodoroPhase,
      pomodoroCyclesCompleted:
          data.pomodoroCyclesCompleted.present
              ? data.pomodoroCyclesCompleted.value
              : this.pomodoroCyclesCompleted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StudySession(')
          ..write('id: $id, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('currentIndex: $currentIndex, ')
          ..write('status: $status, ')
          ..write('mode: $mode, ')
          ..write('deadlineAtMs: $deadlineAtMs, ')
          ..write('pomodoroFocusSeconds: $pomodoroFocusSeconds, ')
          ..write('pomodoroBreakSeconds: $pomodoroBreakSeconds, ')
          ..write('pomodoroPhase: $pomodoroPhase, ')
          ..write('pomodoroCyclesCompleted: $pomodoroCyclesCompleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    startedAtMs,
    updatedAtMs,
    currentIndex,
    status,
    mode,
    deadlineAtMs,
    pomodoroFocusSeconds,
    pomodoroBreakSeconds,
    pomodoroPhase,
    pomodoroCyclesCompleted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudySession &&
          other.id == this.id &&
          other.startedAtMs == this.startedAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.currentIndex == this.currentIndex &&
          other.status == this.status &&
          other.mode == this.mode &&
          other.deadlineAtMs == this.deadlineAtMs &&
          other.pomodoroFocusSeconds == this.pomodoroFocusSeconds &&
          other.pomodoroBreakSeconds == this.pomodoroBreakSeconds &&
          other.pomodoroPhase == this.pomodoroPhase &&
          other.pomodoroCyclesCompleted == this.pomodoroCyclesCompleted);
}

class StudySessionsCompanion extends UpdateCompanion<StudySession> {
  final Value<String> id;
  final Value<int> startedAtMs;
  final Value<int> updatedAtMs;
  final Value<int> currentIndex;
  final Value<String> status;
  final Value<String> mode;
  final Value<int?> deadlineAtMs;
  final Value<int?> pomodoroFocusSeconds;
  final Value<int?> pomodoroBreakSeconds;
  final Value<String?> pomodoroPhase;
  final Value<int> pomodoroCyclesCompleted;
  final Value<int> rowid;
  const StudySessionsCompanion({
    this.id = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.currentIndex = const Value.absent(),
    this.status = const Value.absent(),
    this.mode = const Value.absent(),
    this.deadlineAtMs = const Value.absent(),
    this.pomodoroFocusSeconds = const Value.absent(),
    this.pomodoroBreakSeconds = const Value.absent(),
    this.pomodoroPhase = const Value.absent(),
    this.pomodoroCyclesCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StudySessionsCompanion.insert({
    required String id,
    required int startedAtMs,
    required int updatedAtMs,
    this.currentIndex = const Value.absent(),
    this.status = const Value.absent(),
    this.mode = const Value.absent(),
    this.deadlineAtMs = const Value.absent(),
    this.pomodoroFocusSeconds = const Value.absent(),
    this.pomodoroBreakSeconds = const Value.absent(),
    this.pomodoroPhase = const Value.absent(),
    this.pomodoroCyclesCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startedAtMs = Value(startedAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<StudySession> custom({
    Expression<String>? id,
    Expression<int>? startedAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? currentIndex,
    Expression<String>? status,
    Expression<String>? mode,
    Expression<int>? deadlineAtMs,
    Expression<int>? pomodoroFocusSeconds,
    Expression<int>? pomodoroBreakSeconds,
    Expression<String>? pomodoroPhase,
    Expression<int>? pomodoroCyclesCompleted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (currentIndex != null) 'current_index': currentIndex,
      if (status != null) 'status': status,
      if (mode != null) 'mode': mode,
      if (deadlineAtMs != null) 'deadline_at_ms': deadlineAtMs,
      if (pomodoroFocusSeconds != null)
        'pomodoro_focus_seconds': pomodoroFocusSeconds,
      if (pomodoroBreakSeconds != null)
        'pomodoro_break_seconds': pomodoroBreakSeconds,
      if (pomodoroPhase != null) 'pomodoro_phase': pomodoroPhase,
      if (pomodoroCyclesCompleted != null)
        'pomodoro_cycles_completed': pomodoroCyclesCompleted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StudySessionsCompanion copyWith({
    Value<String>? id,
    Value<int>? startedAtMs,
    Value<int>? updatedAtMs,
    Value<int>? currentIndex,
    Value<String>? status,
    Value<String>? mode,
    Value<int?>? deadlineAtMs,
    Value<int?>? pomodoroFocusSeconds,
    Value<int?>? pomodoroBreakSeconds,
    Value<String?>? pomodoroPhase,
    Value<int>? pomodoroCyclesCompleted,
    Value<int>? rowid,
  }) {
    return StudySessionsCompanion(
      id: id ?? this.id,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      currentIndex: currentIndex ?? this.currentIndex,
      status: status ?? this.status,
      mode: mode ?? this.mode,
      deadlineAtMs: deadlineAtMs ?? this.deadlineAtMs,
      pomodoroFocusSeconds: pomodoroFocusSeconds ?? this.pomodoroFocusSeconds,
      pomodoroBreakSeconds: pomodoroBreakSeconds ?? this.pomodoroBreakSeconds,
      pomodoroPhase: pomodoroPhase ?? this.pomodoroPhase,
      pomodoroCyclesCompleted:
          pomodoroCyclesCompleted ?? this.pomodoroCyclesCompleted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (currentIndex.present) {
      map['current_index'] = Variable<int>(currentIndex.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (deadlineAtMs.present) {
      map['deadline_at_ms'] = Variable<int>(deadlineAtMs.value);
    }
    if (pomodoroFocusSeconds.present) {
      map['pomodoro_focus_seconds'] = Variable<int>(pomodoroFocusSeconds.value);
    }
    if (pomodoroBreakSeconds.present) {
      map['pomodoro_break_seconds'] = Variable<int>(pomodoroBreakSeconds.value);
    }
    if (pomodoroPhase.present) {
      map['pomodoro_phase'] = Variable<String>(pomodoroPhase.value);
    }
    if (pomodoroCyclesCompleted.present) {
      map['pomodoro_cycles_completed'] = Variable<int>(
        pomodoroCyclesCompleted.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StudySessionsCompanion(')
          ..write('id: $id, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('currentIndex: $currentIndex, ')
          ..write('status: $status, ')
          ..write('mode: $mode, ')
          ..write('deadlineAtMs: $deadlineAtMs, ')
          ..write('pomodoroFocusSeconds: $pomodoroFocusSeconds, ')
          ..write('pomodoroBreakSeconds: $pomodoroBreakSeconds, ')
          ..write('pomodoroPhase: $pomodoroPhase, ')
          ..write('pomodoroCyclesCompleted: $pomodoroCyclesCompleted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionQuestionsTable extends SessionQuestions
    with TableInfo<$SessionQuestionsTable, SessionQuestion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionQuestionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [sessionId, questionId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_questions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionQuestion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId, questionId};
  @override
  SessionQuestion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionQuestion(
      sessionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}session_id'],
          )!,
      questionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}question_id'],
          )!,
      position:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}position'],
          )!,
    );
  }

  @override
  $SessionQuestionsTable createAlias(String alias) {
    return $SessionQuestionsTable(attachedDatabase, alias);
  }
}

class SessionQuestion extends DataClass implements Insertable<SessionQuestion> {
  final String sessionId;
  final String questionId;
  final int position;
  const SessionQuestion({
    required this.sessionId,
    required this.questionId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['question_id'] = Variable<String>(questionId);
    map['position'] = Variable<int>(position);
    return map;
  }

  SessionQuestionsCompanion toCompanion(bool nullToAbsent) {
    return SessionQuestionsCompanion(
      sessionId: Value(sessionId),
      questionId: Value(questionId),
      position: Value(position),
    );
  }

  factory SessionQuestion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionQuestion(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      questionId: serializer.fromJson<String>(json['questionId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'questionId': serializer.toJson<String>(questionId),
      'position': serializer.toJson<int>(position),
    };
  }

  SessionQuestion copyWith({
    String? sessionId,
    String? questionId,
    int? position,
  }) => SessionQuestion(
    sessionId: sessionId ?? this.sessionId,
    questionId: questionId ?? this.questionId,
    position: position ?? this.position,
  );
  SessionQuestion copyWithCompanion(SessionQuestionsCompanion data) {
    return SessionQuestion(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionQuestion(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sessionId, questionId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionQuestion &&
          other.sessionId == this.sessionId &&
          other.questionId == this.questionId &&
          other.position == this.position);
}

class SessionQuestionsCompanion extends UpdateCompanion<SessionQuestion> {
  final Value<String> sessionId;
  final Value<String> questionId;
  final Value<int> position;
  final Value<int> rowid;
  const SessionQuestionsCompanion({
    this.sessionId = const Value.absent(),
    this.questionId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionQuestionsCompanion.insert({
    required String sessionId,
    required String questionId,
    required int position,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       questionId = Value(questionId),
       position = Value(position);
  static Insertable<SessionQuestion> custom({
    Expression<String>? sessionId,
    Expression<String>? questionId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (questionId != null) 'question_id': questionId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionQuestionsCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? questionId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return SessionQuestionsCompanion(
      sessionId: sessionId ?? this.sessionId,
      questionId: questionId ?? this.questionId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionQuestionsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionAnswersTable extends SessionAnswers
    with TableInfo<$SessionAnswersTable, SessionAnswer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionAnswersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _selectedOptionIdMeta = const VerificationMeta(
    'selectedOptionId',
  );
  @override
  late final GeneratedColumn<String> selectedOptionId = GeneratedColumn<String>(
    'selected_option_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    questionId,
    selectedOptionId,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_answers';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionAnswer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('selected_option_id')) {
      context.handle(
        _selectedOptionIdMeta,
        selectedOptionId.isAcceptableOrUnknown(
          data['selected_option_id']!,
          _selectedOptionIdMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId, questionId};
  @override
  SessionAnswer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionAnswer(
      sessionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}session_id'],
          )!,
      questionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}question_id'],
          )!,
      selectedOptionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}selected_option_id'],
      ),
      updatedAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}updated_at_ms'],
          )!,
    );
  }

  @override
  $SessionAnswersTable createAlias(String alias) {
    return $SessionAnswersTable(attachedDatabase, alias);
  }
}

class SessionAnswer extends DataClass implements Insertable<SessionAnswer> {
  final String sessionId;
  final String questionId;
  final String? selectedOptionId;
  final int updatedAtMs;
  const SessionAnswer({
    required this.sessionId,
    required this.questionId,
    this.selectedOptionId,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['question_id'] = Variable<String>(questionId);
    if (!nullToAbsent || selectedOptionId != null) {
      map['selected_option_id'] = Variable<String>(selectedOptionId);
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  SessionAnswersCompanion toCompanion(bool nullToAbsent) {
    return SessionAnswersCompanion(
      sessionId: Value(sessionId),
      questionId: Value(questionId),
      selectedOptionId:
          selectedOptionId == null && nullToAbsent
              ? const Value.absent()
              : Value(selectedOptionId),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory SessionAnswer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionAnswer(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      questionId: serializer.fromJson<String>(json['questionId']),
      selectedOptionId: serializer.fromJson<String?>(json['selectedOptionId']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'questionId': serializer.toJson<String>(questionId),
      'selectedOptionId': serializer.toJson<String?>(selectedOptionId),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  SessionAnswer copyWith({
    String? sessionId,
    String? questionId,
    Value<String?> selectedOptionId = const Value.absent(),
    int? updatedAtMs,
  }) => SessionAnswer(
    sessionId: sessionId ?? this.sessionId,
    questionId: questionId ?? this.questionId,
    selectedOptionId:
        selectedOptionId.present
            ? selectedOptionId.value
            : this.selectedOptionId,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  SessionAnswer copyWithCompanion(SessionAnswersCompanion data) {
    return SessionAnswer(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      selectedOptionId:
          data.selectedOptionId.present
              ? data.selectedOptionId.value
              : this.selectedOptionId,
      updatedAtMs:
          data.updatedAtMs.present ? data.updatedAtMs.value : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionAnswer(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('selectedOptionId: $selectedOptionId, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sessionId, questionId, selectedOptionId, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionAnswer &&
          other.sessionId == this.sessionId &&
          other.questionId == this.questionId &&
          other.selectedOptionId == this.selectedOptionId &&
          other.updatedAtMs == this.updatedAtMs);
}

class SessionAnswersCompanion extends UpdateCompanion<SessionAnswer> {
  final Value<String> sessionId;
  final Value<String> questionId;
  final Value<String?> selectedOptionId;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const SessionAnswersCompanion({
    this.sessionId = const Value.absent(),
    this.questionId = const Value.absent(),
    this.selectedOptionId = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionAnswersCompanion.insert({
    required String sessionId,
    required String questionId,
    this.selectedOptionId = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       questionId = Value(questionId),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<SessionAnswer> custom({
    Expression<String>? sessionId,
    Expression<String>? questionId,
    Expression<String>? selectedOptionId,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (questionId != null) 'question_id': questionId,
      if (selectedOptionId != null) 'selected_option_id': selectedOptionId,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionAnswersCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? questionId,
    Value<String?>? selectedOptionId,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return SessionAnswersCompanion(
      sessionId: sessionId ?? this.sessionId,
      questionId: questionId ?? this.questionId,
      selectedOptionId: selectedOptionId ?? this.selectedOptionId,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (selectedOptionId.present) {
      map['selected_option_id'] = Variable<String>(selectedOptionId.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionAnswersCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('selectedOptionId: $selectedOptionId, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionFlagsTable extends SessionFlags
    with TableInfo<$SessionFlagsTable, SessionFlag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionFlagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [sessionId, questionId, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_flags';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionFlag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId, questionId};
  @override
  SessionFlag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionFlag(
      sessionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}session_id'],
          )!,
      questionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}question_id'],
          )!,
      updatedAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}updated_at_ms'],
          )!,
    );
  }

  @override
  $SessionFlagsTable createAlias(String alias) {
    return $SessionFlagsTable(attachedDatabase, alias);
  }
}

class SessionFlag extends DataClass implements Insertable<SessionFlag> {
  final String sessionId;
  final String questionId;
  final int updatedAtMs;
  const SessionFlag({
    required this.sessionId,
    required this.questionId,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['question_id'] = Variable<String>(questionId);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  SessionFlagsCompanion toCompanion(bool nullToAbsent) {
    return SessionFlagsCompanion(
      sessionId: Value(sessionId),
      questionId: Value(questionId),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory SessionFlag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionFlag(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      questionId: serializer.fromJson<String>(json['questionId']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'questionId': serializer.toJson<String>(questionId),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  SessionFlag copyWith({
    String? sessionId,
    String? questionId,
    int? updatedAtMs,
  }) => SessionFlag(
    sessionId: sessionId ?? this.sessionId,
    questionId: questionId ?? this.questionId,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  SessionFlag copyWithCompanion(SessionFlagsCompanion data) {
    return SessionFlag(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      updatedAtMs:
          data.updatedAtMs.present ? data.updatedAtMs.value : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionFlag(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sessionId, questionId, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionFlag &&
          other.sessionId == this.sessionId &&
          other.questionId == this.questionId &&
          other.updatedAtMs == this.updatedAtMs);
}

class SessionFlagsCompanion extends UpdateCompanion<SessionFlag> {
  final Value<String> sessionId;
  final Value<String> questionId;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const SessionFlagsCompanion({
    this.sessionId = const Value.absent(),
    this.questionId = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionFlagsCompanion.insert({
    required String sessionId,
    required String questionId,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       questionId = Value(questionId),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<SessionFlag> custom({
    Expression<String>? sessionId,
    Expression<String>? questionId,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (questionId != null) 'question_id': questionId,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionFlagsCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? questionId,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return SessionFlagsCompanion(
      sessionId: sessionId ?? this.sessionId,
      questionId: questionId ?? this.questionId,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionFlagsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('questionId: $questionId, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuestionBookmarksTable extends QuestionBookmarks
    with TableInfo<$QuestionBookmarksTable, QuestionBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionBookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _questionIdMeta = const VerificationMeta(
    'questionId',
  );
  @override
  late final GeneratedColumn<String> questionId = GeneratedColumn<String>(
    'question_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [questionId, createdAtMs, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'question_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuestionBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('question_id')) {
      context.handle(
        _questionIdMeta,
        questionId.isAcceptableOrUnknown(data['question_id']!, _questionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_questionIdMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {questionId};
  @override
  QuestionBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuestionBookmark(
      questionId:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}question_id'],
          )!,
      createdAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}created_at_ms'],
          )!,
      updatedAtMs:
          attachedDatabase.typeMapping.read(
            DriftSqlType.int,
            data['${effectivePrefix}updated_at_ms'],
          )!,
    );
  }

  @override
  $QuestionBookmarksTable createAlias(String alias) {
    return $QuestionBookmarksTable(attachedDatabase, alias);
  }
}

class QuestionBookmark extends DataClass
    implements Insertable<QuestionBookmark> {
  /// Logical question reference without a foreign key so pack refreshes can
  /// retain bookmarks for questions that are temporarily absent.
  final String questionId;
  final int createdAtMs;
  final int updatedAtMs;
  const QuestionBookmark({
    required this.questionId,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['question_id'] = Variable<String>(questionId);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  QuestionBookmarksCompanion toCompanion(bool nullToAbsent) {
    return QuestionBookmarksCompanion(
      questionId: Value(questionId),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory QuestionBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuestionBookmark(
      questionId: serializer.fromJson<String>(json['questionId']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'questionId': serializer.toJson<String>(questionId),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  QuestionBookmark copyWith({
    String? questionId,
    int? createdAtMs,
    int? updatedAtMs,
  }) => QuestionBookmark(
    questionId: questionId ?? this.questionId,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  QuestionBookmark copyWithCompanion(QuestionBookmarksCompanion data) {
    return QuestionBookmark(
      questionId:
          data.questionId.present ? data.questionId.value : this.questionId,
      createdAtMs:
          data.createdAtMs.present ? data.createdAtMs.value : this.createdAtMs,
      updatedAtMs:
          data.updatedAtMs.present ? data.updatedAtMs.value : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuestionBookmark(')
          ..write('questionId: $questionId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(questionId, createdAtMs, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionBookmark &&
          other.questionId == this.questionId &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class QuestionBookmarksCompanion extends UpdateCompanion<QuestionBookmark> {
  final Value<String> questionId;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const QuestionBookmarksCompanion({
    this.questionId = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuestionBookmarksCompanion.insert({
    required String questionId,
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : questionId = Value(questionId),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<QuestionBookmark> custom({
    Expression<String>? questionId,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (questionId != null) 'question_id': questionId,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuestionBookmarksCompanion copyWith({
    Value<String>? questionId,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return QuestionBookmarksCompanion(
      questionId: questionId ?? this.questionId,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (questionId.present) {
      map['question_id'] = Variable<String>(questionId.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionBookmarksCompanion(')
          ..write('questionId: $questionId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      key:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}key'],
          )!,
      value:
          attachedDatabase.typeMapping.read(
            DriftSqlType.string,
            data['${effectivePrefix}value'],
          )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String value;
  const AppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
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

  AppSetting copyWith({String? key, String? value}) =>
      AppSetting(key: key ?? this.key, value: value ?? this.value);
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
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
      (other is AppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSetting> custom({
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

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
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
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $QuestionsTable questions = $QuestionsTable(this);
  late final $StudySessionsTable studySessions = $StudySessionsTable(this);
  late final $SessionQuestionsTable sessionQuestions = $SessionQuestionsTable(
    this,
  );
  late final $SessionAnswersTable sessionAnswers = $SessionAnswersTable(this);
  late final $SessionFlagsTable sessionFlags = $SessionFlagsTable(this);
  late final $QuestionBookmarksTable questionBookmarks =
      $QuestionBookmarksTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    questions,
    studySessions,
    sessionQuestions,
    sessionAnswers,
    sessionFlags,
    questionBookmarks,
    appSettings,
  ];
}

typedef $$QuestionsTableCreateCompanionBuilder =
    QuestionsCompanion Function({
      required String id,
      Value<String> exam,
      required String subjectId,
      required String topic,
      Value<String?> topicId,
      Value<String> mappingStatus,
      Value<double> mappingConfidence,
      Value<String> sourceStatus,
      required String prompt,
      required String optionsJson,
      required String correctOptionId,
      required String explanation,
      required String sourceLabel,
      Value<int> schemaVersion,
      Value<int> rowid,
    });
typedef $$QuestionsTableUpdateCompanionBuilder =
    QuestionsCompanion Function({
      Value<String> id,
      Value<String> exam,
      Value<String> subjectId,
      Value<String> topic,
      Value<String?> topicId,
      Value<String> mappingStatus,
      Value<double> mappingConfidence,
      Value<String> sourceStatus,
      Value<String> prompt,
      Value<String> optionsJson,
      Value<String> correctOptionId,
      Value<String> explanation,
      Value<String> sourceLabel,
      Value<int> schemaVersion,
      Value<int> rowid,
    });

class $$QuestionsTableFilterComposer
    extends Composer<_$AppDatabase, $QuestionsTable> {
  $$QuestionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exam => $composableBuilder(
    column: $table.exam,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topic => $composableBuilder(
    column: $table.topic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mappingStatus => $composableBuilder(
    column: $table.mappingStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get mappingConfidence => $composableBuilder(
    column: $table.mappingConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceStatus => $composableBuilder(
    column: $table.sourceStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get correctOptionId => $composableBuilder(
    column: $table.correctOptionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceLabel => $composableBuilder(
    column: $table.sourceLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnFilters(column),
  );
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
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exam => $composableBuilder(
    column: $table.exam,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topic => $composableBuilder(
    column: $table.topic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mappingStatus => $composableBuilder(
    column: $table.mappingStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get mappingConfidence => $composableBuilder(
    column: $table.mappingConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceStatus => $composableBuilder(
    column: $table.sourceStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get correctOptionId => $composableBuilder(
    column: $table.correctOptionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceLabel => $composableBuilder(
    column: $table.sourceLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnOrderings(column),
  );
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
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get exam =>
      $composableBuilder(column: $table.exam, builder: (column) => column);

  GeneratedColumn<String> get subjectId =>
      $composableBuilder(column: $table.subjectId, builder: (column) => column);

  GeneratedColumn<String> get topic =>
      $composableBuilder(column: $table.topic, builder: (column) => column);

  GeneratedColumn<String> get topicId =>
      $composableBuilder(column: $table.topicId, builder: (column) => column);

  GeneratedColumn<String> get mappingStatus => $composableBuilder(
    column: $table.mappingStatus,
    builder: (column) => column,
  );

  GeneratedColumn<double> get mappingConfidence => $composableBuilder(
    column: $table.mappingConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceStatus => $composableBuilder(
    column: $table.sourceStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get prompt =>
      $composableBuilder(column: $table.prompt, builder: (column) => column);

  GeneratedColumn<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get correctOptionId => $composableBuilder(
    column: $table.correctOptionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceLabel => $composableBuilder(
    column: $table.sourceLabel,
    builder: (column) => column,
  );

  GeneratedColumn<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => column,
  );
}

class $$QuestionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuestionsTable,
          Question,
          $$QuestionsTableFilterComposer,
          $$QuestionsTableOrderingComposer,
          $$QuestionsTableAnnotationComposer,
          $$QuestionsTableCreateCompanionBuilder,
          $$QuestionsTableUpdateCompanionBuilder,
          (Question, BaseReferences<_$AppDatabase, $QuestionsTable, Question>),
          Question,
          PrefetchHooks Function()
        > {
  $$QuestionsTableTableManager(_$AppDatabase db, $QuestionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$QuestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$QuestionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$QuestionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> exam = const Value.absent(),
                Value<String> subjectId = const Value.absent(),
                Value<String> topic = const Value.absent(),
                Value<String?> topicId = const Value.absent(),
                Value<String> mappingStatus = const Value.absent(),
                Value<double> mappingConfidence = const Value.absent(),
                Value<String> sourceStatus = const Value.absent(),
                Value<String> prompt = const Value.absent(),
                Value<String> optionsJson = const Value.absent(),
                Value<String> correctOptionId = const Value.absent(),
                Value<String> explanation = const Value.absent(),
                Value<String> sourceLabel = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuestionsCompanion(
                id: id,
                exam: exam,
                subjectId: subjectId,
                topic: topic,
                topicId: topicId,
                mappingStatus: mappingStatus,
                mappingConfidence: mappingConfidence,
                sourceStatus: sourceStatus,
                prompt: prompt,
                optionsJson: optionsJson,
                correctOptionId: correctOptionId,
                explanation: explanation,
                sourceLabel: sourceLabel,
                schemaVersion: schemaVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> exam = const Value.absent(),
                required String subjectId,
                required String topic,
                Value<String?> topicId = const Value.absent(),
                Value<String> mappingStatus = const Value.absent(),
                Value<double> mappingConfidence = const Value.absent(),
                Value<String> sourceStatus = const Value.absent(),
                required String prompt,
                required String optionsJson,
                required String correctOptionId,
                required String explanation,
                required String sourceLabel,
                Value<int> schemaVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuestionsCompanion.insert(
                id: id,
                exam: exam,
                subjectId: subjectId,
                topic: topic,
                topicId: topicId,
                mappingStatus: mappingStatus,
                mappingConfidence: mappingConfidence,
                sourceStatus: sourceStatus,
                prompt: prompt,
                optionsJson: optionsJson,
                correctOptionId: correctOptionId,
                explanation: explanation,
                sourceLabel: sourceLabel,
                schemaVersion: schemaVersion,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuestionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuestionsTable,
      Question,
      $$QuestionsTableFilterComposer,
      $$QuestionsTableOrderingComposer,
      $$QuestionsTableAnnotationComposer,
      $$QuestionsTableCreateCompanionBuilder,
      $$QuestionsTableUpdateCompanionBuilder,
      (Question, BaseReferences<_$AppDatabase, $QuestionsTable, Question>),
      Question,
      PrefetchHooks Function()
    >;
typedef $$StudySessionsTableCreateCompanionBuilder =
    StudySessionsCompanion Function({
      required String id,
      required int startedAtMs,
      required int updatedAtMs,
      Value<int> currentIndex,
      Value<String> status,
      Value<String> mode,
      Value<int?> deadlineAtMs,
      Value<int?> pomodoroFocusSeconds,
      Value<int?> pomodoroBreakSeconds,
      Value<String?> pomodoroPhase,
      Value<int> pomodoroCyclesCompleted,
      Value<int> rowid,
    });
typedef $$StudySessionsTableUpdateCompanionBuilder =
    StudySessionsCompanion Function({
      Value<String> id,
      Value<int> startedAtMs,
      Value<int> updatedAtMs,
      Value<int> currentIndex,
      Value<String> status,
      Value<String> mode,
      Value<int?> deadlineAtMs,
      Value<int?> pomodoroFocusSeconds,
      Value<int?> pomodoroBreakSeconds,
      Value<String?> pomodoroPhase,
      Value<int> pomodoroCyclesCompleted,
      Value<int> rowid,
    });

class $$StudySessionsTableFilterComposer
    extends Composer<_$AppDatabase, $StudySessionsTable> {
  $$StudySessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentIndex => $composableBuilder(
    column: $table.currentIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deadlineAtMs => $composableBuilder(
    column: $table.deadlineAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pomodoroFocusSeconds => $composableBuilder(
    column: $table.pomodoroFocusSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pomodoroBreakSeconds => $composableBuilder(
    column: $table.pomodoroBreakSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pomodoroPhase => $composableBuilder(
    column: $table.pomodoroPhase,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pomodoroCyclesCompleted => $composableBuilder(
    column: $table.pomodoroCyclesCompleted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StudySessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $StudySessionsTable> {
  $$StudySessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentIndex => $composableBuilder(
    column: $table.currentIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deadlineAtMs => $composableBuilder(
    column: $table.deadlineAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pomodoroFocusSeconds => $composableBuilder(
    column: $table.pomodoroFocusSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pomodoroBreakSeconds => $composableBuilder(
    column: $table.pomodoroBreakSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pomodoroPhase => $composableBuilder(
    column: $table.pomodoroPhase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pomodoroCyclesCompleted => $composableBuilder(
    column: $table.pomodoroCyclesCompleted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StudySessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StudySessionsTable> {
  $$StudySessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentIndex => $composableBuilder(
    column: $table.currentIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get deadlineAtMs => $composableBuilder(
    column: $table.deadlineAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pomodoroFocusSeconds => $composableBuilder(
    column: $table.pomodoroFocusSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pomodoroBreakSeconds => $composableBuilder(
    column: $table.pomodoroBreakSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pomodoroPhase => $composableBuilder(
    column: $table.pomodoroPhase,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pomodoroCyclesCompleted => $composableBuilder(
    column: $table.pomodoroCyclesCompleted,
    builder: (column) => column,
  );
}

class $$StudySessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StudySessionsTable,
          StudySession,
          $$StudySessionsTableFilterComposer,
          $$StudySessionsTableOrderingComposer,
          $$StudySessionsTableAnnotationComposer,
          $$StudySessionsTableCreateCompanionBuilder,
          $$StudySessionsTableUpdateCompanionBuilder,
          (
            StudySession,
            BaseReferences<_$AppDatabase, $StudySessionsTable, StudySession>,
          ),
          StudySession,
          PrefetchHooks Function()
        > {
  $$StudySessionsTableTableManager(_$AppDatabase db, $StudySessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$StudySessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () =>
                  $$StudySessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$StudySessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> currentIndex = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int?> deadlineAtMs = const Value.absent(),
                Value<int?> pomodoroFocusSeconds = const Value.absent(),
                Value<int?> pomodoroBreakSeconds = const Value.absent(),
                Value<String?> pomodoroPhase = const Value.absent(),
                Value<int> pomodoroCyclesCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StudySessionsCompanion(
                id: id,
                startedAtMs: startedAtMs,
                updatedAtMs: updatedAtMs,
                currentIndex: currentIndex,
                status: status,
                mode: mode,
                deadlineAtMs: deadlineAtMs,
                pomodoroFocusSeconds: pomodoroFocusSeconds,
                pomodoroBreakSeconds: pomodoroBreakSeconds,
                pomodoroPhase: pomodoroPhase,
                pomodoroCyclesCompleted: pomodoroCyclesCompleted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int startedAtMs,
                required int updatedAtMs,
                Value<int> currentIndex = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int?> deadlineAtMs = const Value.absent(),
                Value<int?> pomodoroFocusSeconds = const Value.absent(),
                Value<int?> pomodoroBreakSeconds = const Value.absent(),
                Value<String?> pomodoroPhase = const Value.absent(),
                Value<int> pomodoroCyclesCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StudySessionsCompanion.insert(
                id: id,
                startedAtMs: startedAtMs,
                updatedAtMs: updatedAtMs,
                currentIndex: currentIndex,
                status: status,
                mode: mode,
                deadlineAtMs: deadlineAtMs,
                pomodoroFocusSeconds: pomodoroFocusSeconds,
                pomodoroBreakSeconds: pomodoroBreakSeconds,
                pomodoroPhase: pomodoroPhase,
                pomodoroCyclesCompleted: pomodoroCyclesCompleted,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StudySessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StudySessionsTable,
      StudySession,
      $$StudySessionsTableFilterComposer,
      $$StudySessionsTableOrderingComposer,
      $$StudySessionsTableAnnotationComposer,
      $$StudySessionsTableCreateCompanionBuilder,
      $$StudySessionsTableUpdateCompanionBuilder,
      (
        StudySession,
        BaseReferences<_$AppDatabase, $StudySessionsTable, StudySession>,
      ),
      StudySession,
      PrefetchHooks Function()
    >;
typedef $$SessionQuestionsTableCreateCompanionBuilder =
    SessionQuestionsCompanion Function({
      required String sessionId,
      required String questionId,
      required int position,
      Value<int> rowid,
    });
typedef $$SessionQuestionsTableUpdateCompanionBuilder =
    SessionQuestionsCompanion Function({
      Value<String> sessionId,
      Value<String> questionId,
      Value<int> position,
      Value<int> rowid,
    });

class $$SessionQuestionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionQuestionsTable> {
  $$SessionQuestionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionQuestionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionQuestionsTable> {
  $$SessionQuestionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionQuestionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionQuestionsTable> {
  $$SessionQuestionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$SessionQuestionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionQuestionsTable,
          SessionQuestion,
          $$SessionQuestionsTableFilterComposer,
          $$SessionQuestionsTableOrderingComposer,
          $$SessionQuestionsTableAnnotationComposer,
          $$SessionQuestionsTableCreateCompanionBuilder,
          $$SessionQuestionsTableUpdateCompanionBuilder,
          (
            SessionQuestion,
            BaseReferences<
              _$AppDatabase,
              $SessionQuestionsTable,
              SessionQuestion
            >,
          ),
          SessionQuestion,
          PrefetchHooks Function()
        > {
  $$SessionQuestionsTableTableManager(
    _$AppDatabase db,
    $SessionQuestionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () =>
                  $$SessionQuestionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$SessionQuestionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$SessionQuestionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> questionId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionQuestionsCompanion(
                sessionId: sessionId,
                questionId: questionId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String questionId,
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => SessionQuestionsCompanion.insert(
                sessionId: sessionId,
                questionId: questionId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionQuestionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionQuestionsTable,
      SessionQuestion,
      $$SessionQuestionsTableFilterComposer,
      $$SessionQuestionsTableOrderingComposer,
      $$SessionQuestionsTableAnnotationComposer,
      $$SessionQuestionsTableCreateCompanionBuilder,
      $$SessionQuestionsTableUpdateCompanionBuilder,
      (
        SessionQuestion,
        BaseReferences<_$AppDatabase, $SessionQuestionsTable, SessionQuestion>,
      ),
      SessionQuestion,
      PrefetchHooks Function()
    >;
typedef $$SessionAnswersTableCreateCompanionBuilder =
    SessionAnswersCompanion Function({
      required String sessionId,
      required String questionId,
      Value<String?> selectedOptionId,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$SessionAnswersTableUpdateCompanionBuilder =
    SessionAnswersCompanion Function({
      Value<String> sessionId,
      Value<String> questionId,
      Value<String?> selectedOptionId,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$SessionAnswersTableFilterComposer
    extends Composer<_$AppDatabase, $SessionAnswersTable> {
  $$SessionAnswersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get selectedOptionId => $composableBuilder(
    column: $table.selectedOptionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionAnswersTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionAnswersTable> {
  $$SessionAnswersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get selectedOptionId => $composableBuilder(
    column: $table.selectedOptionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionAnswersTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionAnswersTable> {
  $$SessionAnswersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get selectedOptionId => $composableBuilder(
    column: $table.selectedOptionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$SessionAnswersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionAnswersTable,
          SessionAnswer,
          $$SessionAnswersTableFilterComposer,
          $$SessionAnswersTableOrderingComposer,
          $$SessionAnswersTableAnnotationComposer,
          $$SessionAnswersTableCreateCompanionBuilder,
          $$SessionAnswersTableUpdateCompanionBuilder,
          (
            SessionAnswer,
            BaseReferences<_$AppDatabase, $SessionAnswersTable, SessionAnswer>,
          ),
          SessionAnswer,
          PrefetchHooks Function()
        > {
  $$SessionAnswersTableTableManager(
    _$AppDatabase db,
    $SessionAnswersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$SessionAnswersTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () =>
                  $$SessionAnswersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () => $$SessionAnswersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> questionId = const Value.absent(),
                Value<String?> selectedOptionId = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionAnswersCompanion(
                sessionId: sessionId,
                questionId: questionId,
                selectedOptionId: selectedOptionId,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String questionId,
                Value<String?> selectedOptionId = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => SessionAnswersCompanion.insert(
                sessionId: sessionId,
                questionId: questionId,
                selectedOptionId: selectedOptionId,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionAnswersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionAnswersTable,
      SessionAnswer,
      $$SessionAnswersTableFilterComposer,
      $$SessionAnswersTableOrderingComposer,
      $$SessionAnswersTableAnnotationComposer,
      $$SessionAnswersTableCreateCompanionBuilder,
      $$SessionAnswersTableUpdateCompanionBuilder,
      (
        SessionAnswer,
        BaseReferences<_$AppDatabase, $SessionAnswersTable, SessionAnswer>,
      ),
      SessionAnswer,
      PrefetchHooks Function()
    >;
typedef $$SessionFlagsTableCreateCompanionBuilder =
    SessionFlagsCompanion Function({
      required String sessionId,
      required String questionId,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$SessionFlagsTableUpdateCompanionBuilder =
    SessionFlagsCompanion Function({
      Value<String> sessionId,
      Value<String> questionId,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$SessionFlagsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionFlagsTable> {
  $$SessionFlagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionFlagsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionFlagsTable> {
  $$SessionFlagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionFlagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionFlagsTable> {
  $$SessionFlagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$SessionFlagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionFlagsTable,
          SessionFlag,
          $$SessionFlagsTableFilterComposer,
          $$SessionFlagsTableOrderingComposer,
          $$SessionFlagsTableAnnotationComposer,
          $$SessionFlagsTableCreateCompanionBuilder,
          $$SessionFlagsTableUpdateCompanionBuilder,
          (
            SessionFlag,
            BaseReferences<_$AppDatabase, $SessionFlagsTable, SessionFlag>,
          ),
          SessionFlag,
          PrefetchHooks Function()
        > {
  $$SessionFlagsTableTableManager(_$AppDatabase db, $SessionFlagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$SessionFlagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$SessionFlagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () =>
                  $$SessionFlagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> questionId = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionFlagsCompanion(
                sessionId: sessionId,
                questionId: questionId,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String questionId,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => SessionFlagsCompanion.insert(
                sessionId: sessionId,
                questionId: questionId,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionFlagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionFlagsTable,
      SessionFlag,
      $$SessionFlagsTableFilterComposer,
      $$SessionFlagsTableOrderingComposer,
      $$SessionFlagsTableAnnotationComposer,
      $$SessionFlagsTableCreateCompanionBuilder,
      $$SessionFlagsTableUpdateCompanionBuilder,
      (
        SessionFlag,
        BaseReferences<_$AppDatabase, $SessionFlagsTable, SessionFlag>,
      ),
      SessionFlag,
      PrefetchHooks Function()
    >;
typedef $$QuestionBookmarksTableCreateCompanionBuilder =
    QuestionBookmarksCompanion Function({
      required String questionId,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$QuestionBookmarksTableUpdateCompanionBuilder =
    QuestionBookmarksCompanion Function({
      Value<String> questionId,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$QuestionBookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $QuestionBookmarksTable> {
  $$QuestionBookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuestionBookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $QuestionBookmarksTable> {
  $$QuestionBookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuestionBookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuestionBookmarksTable> {
  $$QuestionBookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get questionId => $composableBuilder(
    column: $table.questionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$QuestionBookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuestionBookmarksTable,
          QuestionBookmark,
          $$QuestionBookmarksTableFilterComposer,
          $$QuestionBookmarksTableOrderingComposer,
          $$QuestionBookmarksTableAnnotationComposer,
          $$QuestionBookmarksTableCreateCompanionBuilder,
          $$QuestionBookmarksTableUpdateCompanionBuilder,
          (
            QuestionBookmark,
            BaseReferences<
              _$AppDatabase,
              $QuestionBookmarksTable,
              QuestionBookmark
            >,
          ),
          QuestionBookmark,
          PrefetchHooks Function()
        > {
  $$QuestionBookmarksTableTableManager(
    _$AppDatabase db,
    $QuestionBookmarksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$QuestionBookmarksTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer:
              () => $$QuestionBookmarksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer:
              () => $$QuestionBookmarksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> questionId = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuestionBookmarksCompanion(
                questionId: questionId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String questionId,
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => QuestionBookmarksCompanion.insert(
                questionId: questionId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuestionBookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuestionBookmarksTable,
      QuestionBookmark,
      $$QuestionBookmarksTableFilterComposer,
      $$QuestionBookmarksTableOrderingComposer,
      $$QuestionBookmarksTableAnnotationComposer,
      $$QuestionBookmarksTableCreateCompanionBuilder,
      $$QuestionBookmarksTableUpdateCompanionBuilder,
      (
        QuestionBookmark,
        BaseReferences<
          _$AppDatabase,
          $QuestionBookmarksTable,
          QuestionBookmark
        >,
      ),
      QuestionBookmark,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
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

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer:
              () => $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer:
              () => $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer:
              () =>
                  $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper:
              (p0) =>
                  p0
                      .map(
                        (e) => (
                          e.readTable(table),
                          BaseReferences(db, table, e),
                        ),
                      )
                      .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$QuestionsTableTableManager get questions =>
      $$QuestionsTableTableManager(_db, _db.questions);
  $$StudySessionsTableTableManager get studySessions =>
      $$StudySessionsTableTableManager(_db, _db.studySessions);
  $$SessionQuestionsTableTableManager get sessionQuestions =>
      $$SessionQuestionsTableTableManager(_db, _db.sessionQuestions);
  $$SessionAnswersTableTableManager get sessionAnswers =>
      $$SessionAnswersTableTableManager(_db, _db.sessionAnswers);
  $$SessionFlagsTableTableManager get sessionFlags =>
      $$SessionFlagsTableTableManager(_db, _db.sessionFlags);
  $$QuestionBookmarksTableTableManager get questionBookmarks =>
      $$QuestionBookmarksTableTableManager(_db, _db.questionBookmarks);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
