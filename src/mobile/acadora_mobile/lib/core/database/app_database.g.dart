// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalSyncOutboxTable extends LocalSyncOutbox
    with TableInfo<$LocalSyncOutboxTable, LocalSyncOutboxData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalSyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _commandIdMeta =
      const VerificationMeta('commandId');
  @override
  late final GeneratedColumn<String> commandId = GeneratedColumn<String>(
      'command_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _commandTypeMeta =
      const VerificationMeta('commandType');
  @override
  late final GeneratedColumn<String> commandType = GeneratedColumn<String>(
      'command_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _aggregateIdMeta =
      const VerificationMeta('aggregateId');
  @override
  late final GeneratedColumn<String> aggregateId = GeneratedColumn<String>(
      'aggregate_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _createdAtUtcMeta =
      const VerificationMeta('createdAtUtc');
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
      'created_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _attemptsCountMeta =
      const VerificationMeta('attemptsCount');
  @override
  late final GeneratedColumn<int> attemptsCount = GeneratedColumn<int>(
      'attempts_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _errorMessageMeta =
      const VerificationMeta('errorMessage');
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
      'error_message', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        commandId,
        commandType,
        aggregateId,
        payloadJson,
        createdAtUtc,
        status,
        attemptsCount,
        errorMessage
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_sync_outbox';
  @override
  VerificationContext validateIntegrity(
      Insertable<LocalSyncOutboxData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('command_id')) {
      context.handle(_commandIdMeta,
          commandId.isAcceptableOrUnknown(data['command_id']!, _commandIdMeta));
    } else if (isInserting) {
      context.missing(_commandIdMeta);
    }
    if (data.containsKey('command_type')) {
      context.handle(
          _commandTypeMeta,
          commandType.isAcceptableOrUnknown(
              data['command_type']!, _commandTypeMeta));
    } else if (isInserting) {
      context.missing(_commandTypeMeta);
    }
    if (data.containsKey('aggregate_id')) {
      context.handle(
          _aggregateIdMeta,
          aggregateId.isAcceptableOrUnknown(
              data['aggregate_id']!, _aggregateIdMeta));
    } else if (isInserting) {
      context.missing(_aggregateIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
          _createdAtUtcMeta,
          createdAtUtc.isAcceptableOrUnknown(
              data['created_at_utc']!, _createdAtUtcMeta));
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('attempts_count')) {
      context.handle(
          _attemptsCountMeta,
          attemptsCount.isAcceptableOrUnknown(
              data['attempts_count']!, _attemptsCountMeta));
    }
    if (data.containsKey('error_message')) {
      context.handle(
          _errorMessageMeta,
          errorMessage.isAcceptableOrUnknown(
              data['error_message']!, _errorMessageMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {commandId};
  @override
  LocalSyncOutboxData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalSyncOutboxData(
      commandId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}command_id'])!,
      commandType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}command_type'])!,
      aggregateId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}aggregate_id'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      createdAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}created_at_utc'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      attemptsCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}attempts_count'])!,
      errorMessage: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error_message']),
    );
  }

  @override
  $LocalSyncOutboxTable createAlias(String alias) {
    return $LocalSyncOutboxTable(attachedDatabase, alias);
  }
}

class LocalSyncOutboxData extends DataClass
    implements Insertable<LocalSyncOutboxData> {
  final String commandId;
  final String commandType;
  final String aggregateId;
  final String payloadJson;
  final DateTime createdAtUtc;
  final String status;
  final int attemptsCount;
  final String? errorMessage;
  const LocalSyncOutboxData(
      {required this.commandId,
      required this.commandType,
      required this.aggregateId,
      required this.payloadJson,
      required this.createdAtUtc,
      required this.status,
      required this.attemptsCount,
      this.errorMessage});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['command_id'] = Variable<String>(commandId);
    map['command_type'] = Variable<String>(commandType);
    map['aggregate_id'] = Variable<String>(aggregateId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['status'] = Variable<String>(status);
    map['attempts_count'] = Variable<int>(attemptsCount);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    return map;
  }

  LocalSyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return LocalSyncOutboxCompanion(
      commandId: Value(commandId),
      commandType: Value(commandType),
      aggregateId: Value(aggregateId),
      payloadJson: Value(payloadJson),
      createdAtUtc: Value(createdAtUtc),
      status: Value(status),
      attemptsCount: Value(attemptsCount),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
    );
  }

  factory LocalSyncOutboxData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalSyncOutboxData(
      commandId: serializer.fromJson<String>(json['commandId']),
      commandType: serializer.fromJson<String>(json['commandType']),
      aggregateId: serializer.fromJson<String>(json['aggregateId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      status: serializer.fromJson<String>(json['status']),
      attemptsCount: serializer.fromJson<int>(json['attemptsCount']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'commandId': serializer.toJson<String>(commandId),
      'commandType': serializer.toJson<String>(commandType),
      'aggregateId': serializer.toJson<String>(aggregateId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'status': serializer.toJson<String>(status),
      'attemptsCount': serializer.toJson<int>(attemptsCount),
      'errorMessage': serializer.toJson<String?>(errorMessage),
    };
  }

  LocalSyncOutboxData copyWith(
          {String? commandId,
          String? commandType,
          String? aggregateId,
          String? payloadJson,
          DateTime? createdAtUtc,
          String? status,
          int? attemptsCount,
          Value<String?> errorMessage = const Value.absent()}) =>
      LocalSyncOutboxData(
        commandId: commandId ?? this.commandId,
        commandType: commandType ?? this.commandType,
        aggregateId: aggregateId ?? this.aggregateId,
        payloadJson: payloadJson ?? this.payloadJson,
        createdAtUtc: createdAtUtc ?? this.createdAtUtc,
        status: status ?? this.status,
        attemptsCount: attemptsCount ?? this.attemptsCount,
        errorMessage:
            errorMessage.present ? errorMessage.value : this.errorMessage,
      );
  LocalSyncOutboxData copyWithCompanion(LocalSyncOutboxCompanion data) {
    return LocalSyncOutboxData(
      commandId: data.commandId.present ? data.commandId.value : this.commandId,
      commandType:
          data.commandType.present ? data.commandType.value : this.commandType,
      aggregateId:
          data.aggregateId.present ? data.aggregateId.value : this.aggregateId,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      status: data.status.present ? data.status.value : this.status,
      attemptsCount: data.attemptsCount.present
          ? data.attemptsCount.value
          : this.attemptsCount,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalSyncOutboxData(')
          ..write('commandId: $commandId, ')
          ..write('commandType: $commandType, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('status: $status, ')
          ..write('attemptsCount: $attemptsCount, ')
          ..write('errorMessage: $errorMessage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(commandId, commandType, aggregateId,
      payloadJson, createdAtUtc, status, attemptsCount, errorMessage);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalSyncOutboxData &&
          other.commandId == this.commandId &&
          other.commandType == this.commandType &&
          other.aggregateId == this.aggregateId &&
          other.payloadJson == this.payloadJson &&
          other.createdAtUtc == this.createdAtUtc &&
          other.status == this.status &&
          other.attemptsCount == this.attemptsCount &&
          other.errorMessage == this.errorMessage);
}

class LocalSyncOutboxCompanion extends UpdateCompanion<LocalSyncOutboxData> {
  final Value<String> commandId;
  final Value<String> commandType;
  final Value<String> aggregateId;
  final Value<String> payloadJson;
  final Value<DateTime> createdAtUtc;
  final Value<String> status;
  final Value<int> attemptsCount;
  final Value<String?> errorMessage;
  final Value<int> rowid;
  const LocalSyncOutboxCompanion({
    this.commandId = const Value.absent(),
    this.commandType = const Value.absent(),
    this.aggregateId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.status = const Value.absent(),
    this.attemptsCount = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalSyncOutboxCompanion.insert({
    required String commandId,
    required String commandType,
    required String aggregateId,
    required String payloadJson,
    required DateTime createdAtUtc,
    this.status = const Value.absent(),
    this.attemptsCount = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : commandId = Value(commandId),
        commandType = Value(commandType),
        aggregateId = Value(aggregateId),
        payloadJson = Value(payloadJson),
        createdAtUtc = Value(createdAtUtc);
  static Insertable<LocalSyncOutboxData> custom({
    Expression<String>? commandId,
    Expression<String>? commandType,
    Expression<String>? aggregateId,
    Expression<String>? payloadJson,
    Expression<DateTime>? createdAtUtc,
    Expression<String>? status,
    Expression<int>? attemptsCount,
    Expression<String>? errorMessage,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (commandId != null) 'command_id': commandId,
      if (commandType != null) 'command_type': commandType,
      if (aggregateId != null) 'aggregate_id': aggregateId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (status != null) 'status': status,
      if (attemptsCount != null) 'attempts_count': attemptsCount,
      if (errorMessage != null) 'error_message': errorMessage,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalSyncOutboxCompanion copyWith(
      {Value<String>? commandId,
      Value<String>? commandType,
      Value<String>? aggregateId,
      Value<String>? payloadJson,
      Value<DateTime>? createdAtUtc,
      Value<String>? status,
      Value<int>? attemptsCount,
      Value<String?>? errorMessage,
      Value<int>? rowid}) {
    return LocalSyncOutboxCompanion(
      commandId: commandId ?? this.commandId,
      commandType: commandType ?? this.commandType,
      aggregateId: aggregateId ?? this.aggregateId,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      status: status ?? this.status,
      attemptsCount: attemptsCount ?? this.attemptsCount,
      errorMessage: errorMessage ?? this.errorMessage,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (commandId.present) {
      map['command_id'] = Variable<String>(commandId.value);
    }
    if (commandType.present) {
      map['command_type'] = Variable<String>(commandType.value);
    }
    if (aggregateId.present) {
      map['aggregate_id'] = Variable<String>(aggregateId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attemptsCount.present) {
      map['attempts_count'] = Variable<int>(attemptsCount.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalSyncOutboxCompanion(')
          ..write('commandId: $commandId, ')
          ..write('commandType: $commandType, ')
          ..write('aggregateId: $aggregateId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('status: $status, ')
          ..write('attemptsCount: $attemptsCount, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalClassSessionsTable extends LocalClassSessions
    with TableInfo<$LocalClassSessionsTable, LocalClassSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalClassSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
      'session_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _courseTitleMeta =
      const VerificationMeta('courseTitle');
  @override
  late final GeneratedColumn<String> courseTitle = GeneratedColumn<String>(
      'course_title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _roomNameMeta =
      const VerificationMeta('roomName');
  @override
  late final GeneratedColumn<String> roomName = GeneratedColumn<String>(
      'room_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _timeStringMeta =
      const VerificationMeta('timeString');
  @override
  late final GeneratedColumn<String> timeString = GeneratedColumn<String>(
      'time_string', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sessionNumberMeta =
      const VerificationMeta('sessionNumber');
  @override
  late final GeneratedColumn<int> sessionNumber = GeneratedColumn<int>(
      'session_number', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _totalSessionsMeta =
      const VerificationMeta('totalSessions');
  @override
  late final GeneratedColumn<int> totalSessions = GeneratedColumn<int>(
      'total_sessions', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(10));
  static const VerificationMeta _isFinalizedMeta =
      const VerificationMeta('isFinalized');
  @override
  late final GeneratedColumn<bool> isFinalized = GeneratedColumn<bool>(
      'is_finalized', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_finalized" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _isConfirmedMeta =
      const VerificationMeta('isConfirmed');
  @override
  late final GeneratedColumn<bool> isConfirmed = GeneratedColumn<bool>(
      'is_confirmed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_confirmed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _rawDataJsonMeta =
      const VerificationMeta('rawDataJson');
  @override
  late final GeneratedColumn<String> rawDataJson = GeneratedColumn<String>(
      'raw_data_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        sessionId,
        courseTitle,
        roomName,
        timeString,
        sessionNumber,
        totalSessions,
        isFinalized,
        isConfirmed,
        rawDataJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_class_sessions';
  @override
  VerificationContext validateIntegrity(Insertable<LocalClassSession> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('course_title')) {
      context.handle(
          _courseTitleMeta,
          courseTitle.isAcceptableOrUnknown(
              data['course_title']!, _courseTitleMeta));
    } else if (isInserting) {
      context.missing(_courseTitleMeta);
    }
    if (data.containsKey('room_name')) {
      context.handle(_roomNameMeta,
          roomName.isAcceptableOrUnknown(data['room_name']!, _roomNameMeta));
    } else if (isInserting) {
      context.missing(_roomNameMeta);
    }
    if (data.containsKey('time_string')) {
      context.handle(
          _timeStringMeta,
          timeString.isAcceptableOrUnknown(
              data['time_string']!, _timeStringMeta));
    } else if (isInserting) {
      context.missing(_timeStringMeta);
    }
    if (data.containsKey('session_number')) {
      context.handle(
          _sessionNumberMeta,
          sessionNumber.isAcceptableOrUnknown(
              data['session_number']!, _sessionNumberMeta));
    }
    if (data.containsKey('total_sessions')) {
      context.handle(
          _totalSessionsMeta,
          totalSessions.isAcceptableOrUnknown(
              data['total_sessions']!, _totalSessionsMeta));
    }
    if (data.containsKey('is_finalized')) {
      context.handle(
          _isFinalizedMeta,
          isFinalized.isAcceptableOrUnknown(
              data['is_finalized']!, _isFinalizedMeta));
    }
    if (data.containsKey('is_confirmed')) {
      context.handle(
          _isConfirmedMeta,
          isConfirmed.isAcceptableOrUnknown(
              data['is_confirmed']!, _isConfirmedMeta));
    }
    if (data.containsKey('raw_data_json')) {
      context.handle(
          _rawDataJsonMeta,
          rawDataJson.isAcceptableOrUnknown(
              data['raw_data_json']!, _rawDataJsonMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  LocalClassSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalClassSession(
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session_id'])!,
      courseTitle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}course_title'])!,
      roomName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}room_name'])!,
      timeString: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}time_string'])!,
      sessionNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_number'])!,
      totalSessions: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_sessions'])!,
      isFinalized: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_finalized'])!,
      isConfirmed: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_confirmed'])!,
      rawDataJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}raw_data_json']),
    );
  }

  @override
  $LocalClassSessionsTable createAlias(String alias) {
    return $LocalClassSessionsTable(attachedDatabase, alias);
  }
}

class LocalClassSession extends DataClass
    implements Insertable<LocalClassSession> {
  final String sessionId;
  final String courseTitle;
  final String roomName;
  final String timeString;
  final int sessionNumber;
  final int totalSessions;
  final bool isFinalized;
  final bool isConfirmed;
  final String? rawDataJson;
  const LocalClassSession(
      {required this.sessionId,
      required this.courseTitle,
      required this.roomName,
      required this.timeString,
      required this.sessionNumber,
      required this.totalSessions,
      required this.isFinalized,
      required this.isConfirmed,
      this.rawDataJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['course_title'] = Variable<String>(courseTitle);
    map['room_name'] = Variable<String>(roomName);
    map['time_string'] = Variable<String>(timeString);
    map['session_number'] = Variable<int>(sessionNumber);
    map['total_sessions'] = Variable<int>(totalSessions);
    map['is_finalized'] = Variable<bool>(isFinalized);
    map['is_confirmed'] = Variable<bool>(isConfirmed);
    if (!nullToAbsent || rawDataJson != null) {
      map['raw_data_json'] = Variable<String>(rawDataJson);
    }
    return map;
  }

  LocalClassSessionsCompanion toCompanion(bool nullToAbsent) {
    return LocalClassSessionsCompanion(
      sessionId: Value(sessionId),
      courseTitle: Value(courseTitle),
      roomName: Value(roomName),
      timeString: Value(timeString),
      sessionNumber: Value(sessionNumber),
      totalSessions: Value(totalSessions),
      isFinalized: Value(isFinalized),
      isConfirmed: Value(isConfirmed),
      rawDataJson: rawDataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(rawDataJson),
    );
  }

  factory LocalClassSession.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalClassSession(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      courseTitle: serializer.fromJson<String>(json['courseTitle']),
      roomName: serializer.fromJson<String>(json['roomName']),
      timeString: serializer.fromJson<String>(json['timeString']),
      sessionNumber: serializer.fromJson<int>(json['sessionNumber']),
      totalSessions: serializer.fromJson<int>(json['totalSessions']),
      isFinalized: serializer.fromJson<bool>(json['isFinalized']),
      isConfirmed: serializer.fromJson<bool>(json['isConfirmed']),
      rawDataJson: serializer.fromJson<String?>(json['rawDataJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'courseTitle': serializer.toJson<String>(courseTitle),
      'roomName': serializer.toJson<String>(roomName),
      'timeString': serializer.toJson<String>(timeString),
      'sessionNumber': serializer.toJson<int>(sessionNumber),
      'totalSessions': serializer.toJson<int>(totalSessions),
      'isFinalized': serializer.toJson<bool>(isFinalized),
      'isConfirmed': serializer.toJson<bool>(isConfirmed),
      'rawDataJson': serializer.toJson<String?>(rawDataJson),
    };
  }

  LocalClassSession copyWith(
          {String? sessionId,
          String? courseTitle,
          String? roomName,
          String? timeString,
          int? sessionNumber,
          int? totalSessions,
          bool? isFinalized,
          bool? isConfirmed,
          Value<String?> rawDataJson = const Value.absent()}) =>
      LocalClassSession(
        sessionId: sessionId ?? this.sessionId,
        courseTitle: courseTitle ?? this.courseTitle,
        roomName: roomName ?? this.roomName,
        timeString: timeString ?? this.timeString,
        sessionNumber: sessionNumber ?? this.sessionNumber,
        totalSessions: totalSessions ?? this.totalSessions,
        isFinalized: isFinalized ?? this.isFinalized,
        isConfirmed: isConfirmed ?? this.isConfirmed,
        rawDataJson: rawDataJson.present ? rawDataJson.value : this.rawDataJson,
      );
  LocalClassSession copyWithCompanion(LocalClassSessionsCompanion data) {
    return LocalClassSession(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      courseTitle:
          data.courseTitle.present ? data.courseTitle.value : this.courseTitle,
      roomName: data.roomName.present ? data.roomName.value : this.roomName,
      timeString:
          data.timeString.present ? data.timeString.value : this.timeString,
      sessionNumber: data.sessionNumber.present
          ? data.sessionNumber.value
          : this.sessionNumber,
      totalSessions: data.totalSessions.present
          ? data.totalSessions.value
          : this.totalSessions,
      isFinalized:
          data.isFinalized.present ? data.isFinalized.value : this.isFinalized,
      isConfirmed:
          data.isConfirmed.present ? data.isConfirmed.value : this.isConfirmed,
      rawDataJson:
          data.rawDataJson.present ? data.rawDataJson.value : this.rawDataJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalClassSession(')
          ..write('sessionId: $sessionId, ')
          ..write('courseTitle: $courseTitle, ')
          ..write('roomName: $roomName, ')
          ..write('timeString: $timeString, ')
          ..write('sessionNumber: $sessionNumber, ')
          ..write('totalSessions: $totalSessions, ')
          ..write('isFinalized: $isFinalized, ')
          ..write('isConfirmed: $isConfirmed, ')
          ..write('rawDataJson: $rawDataJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sessionId, courseTitle, roomName, timeString,
      sessionNumber, totalSessions, isFinalized, isConfirmed, rawDataJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalClassSession &&
          other.sessionId == this.sessionId &&
          other.courseTitle == this.courseTitle &&
          other.roomName == this.roomName &&
          other.timeString == this.timeString &&
          other.sessionNumber == this.sessionNumber &&
          other.totalSessions == this.totalSessions &&
          other.isFinalized == this.isFinalized &&
          other.isConfirmed == this.isConfirmed &&
          other.rawDataJson == this.rawDataJson);
}

class LocalClassSessionsCompanion extends UpdateCompanion<LocalClassSession> {
  final Value<String> sessionId;
  final Value<String> courseTitle;
  final Value<String> roomName;
  final Value<String> timeString;
  final Value<int> sessionNumber;
  final Value<int> totalSessions;
  final Value<bool> isFinalized;
  final Value<bool> isConfirmed;
  final Value<String?> rawDataJson;
  final Value<int> rowid;
  const LocalClassSessionsCompanion({
    this.sessionId = const Value.absent(),
    this.courseTitle = const Value.absent(),
    this.roomName = const Value.absent(),
    this.timeString = const Value.absent(),
    this.sessionNumber = const Value.absent(),
    this.totalSessions = const Value.absent(),
    this.isFinalized = const Value.absent(),
    this.isConfirmed = const Value.absent(),
    this.rawDataJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalClassSessionsCompanion.insert({
    required String sessionId,
    required String courseTitle,
    required String roomName,
    required String timeString,
    this.sessionNumber = const Value.absent(),
    this.totalSessions = const Value.absent(),
    this.isFinalized = const Value.absent(),
    this.isConfirmed = const Value.absent(),
    this.rawDataJson = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : sessionId = Value(sessionId),
        courseTitle = Value(courseTitle),
        roomName = Value(roomName),
        timeString = Value(timeString);
  static Insertable<LocalClassSession> custom({
    Expression<String>? sessionId,
    Expression<String>? courseTitle,
    Expression<String>? roomName,
    Expression<String>? timeString,
    Expression<int>? sessionNumber,
    Expression<int>? totalSessions,
    Expression<bool>? isFinalized,
    Expression<bool>? isConfirmed,
    Expression<String>? rawDataJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (courseTitle != null) 'course_title': courseTitle,
      if (roomName != null) 'room_name': roomName,
      if (timeString != null) 'time_string': timeString,
      if (sessionNumber != null) 'session_number': sessionNumber,
      if (totalSessions != null) 'total_sessions': totalSessions,
      if (isFinalized != null) 'is_finalized': isFinalized,
      if (isConfirmed != null) 'is_confirmed': isConfirmed,
      if (rawDataJson != null) 'raw_data_json': rawDataJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalClassSessionsCompanion copyWith(
      {Value<String>? sessionId,
      Value<String>? courseTitle,
      Value<String>? roomName,
      Value<String>? timeString,
      Value<int>? sessionNumber,
      Value<int>? totalSessions,
      Value<bool>? isFinalized,
      Value<bool>? isConfirmed,
      Value<String?>? rawDataJson,
      Value<int>? rowid}) {
    return LocalClassSessionsCompanion(
      sessionId: sessionId ?? this.sessionId,
      courseTitle: courseTitle ?? this.courseTitle,
      roomName: roomName ?? this.roomName,
      timeString: timeString ?? this.timeString,
      sessionNumber: sessionNumber ?? this.sessionNumber,
      totalSessions: totalSessions ?? this.totalSessions,
      isFinalized: isFinalized ?? this.isFinalized,
      isConfirmed: isConfirmed ?? this.isConfirmed,
      rawDataJson: rawDataJson ?? this.rawDataJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (courseTitle.present) {
      map['course_title'] = Variable<String>(courseTitle.value);
    }
    if (roomName.present) {
      map['room_name'] = Variable<String>(roomName.value);
    }
    if (timeString.present) {
      map['time_string'] = Variable<String>(timeString.value);
    }
    if (sessionNumber.present) {
      map['session_number'] = Variable<int>(sessionNumber.value);
    }
    if (totalSessions.present) {
      map['total_sessions'] = Variable<int>(totalSessions.value);
    }
    if (isFinalized.present) {
      map['is_finalized'] = Variable<bool>(isFinalized.value);
    }
    if (isConfirmed.present) {
      map['is_confirmed'] = Variable<bool>(isConfirmed.value);
    }
    if (rawDataJson.present) {
      map['raw_data_json'] = Variable<String>(rawDataJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalClassSessionsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('courseTitle: $courseTitle, ')
          ..write('roomName: $roomName, ')
          ..write('timeString: $timeString, ')
          ..write('sessionNumber: $sessionNumber, ')
          ..write('totalSessions: $totalSessions, ')
          ..write('isFinalized: $isFinalized, ')
          ..write('isConfirmed: $isConfirmed, ')
          ..write('rawDataJson: $rawDataJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalAttendanceRecordsTable extends LocalAttendanceRecords
    with TableInfo<$LocalAttendanceRecordsTable, LocalAttendanceRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalAttendanceRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
      'session_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _studentIdMeta =
      const VerificationMeta('studentId');
  @override
  late final GeneratedColumn<String> studentId = GeneratedColumn<String>(
      'student_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _studentNameMeta =
      const VerificationMeta('studentName');
  @override
  late final GeneratedColumn<String> studentName = GeneratedColumn<String>(
      'student_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('present'));
  static const VerificationMeta _lateMinutesMeta =
      const VerificationMeta('lateMinutes');
  @override
  late final GeneratedColumn<int> lateMinutes = GeneratedColumn<int>(
      'late_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _isMakeupGuestMeta =
      const VerificationMeta('isMakeupGuest');
  @override
  late final GeneratedColumn<bool> isMakeupGuest = GeneratedColumn<bool>(
      'is_makeup_guest', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_makeup_guest" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _updatedAtUtcMeta =
      const VerificationMeta('updatedAtUtc');
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
      'updated_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sessionId,
        studentId,
        studentName,
        status,
        lateMinutes,
        isMakeupGuest,
        updatedAtUtc
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_attendance_records';
  @override
  VerificationContext validateIntegrity(
      Insertable<LocalAttendanceRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('student_id')) {
      context.handle(_studentIdMeta,
          studentId.isAcceptableOrUnknown(data['student_id']!, _studentIdMeta));
    } else if (isInserting) {
      context.missing(_studentIdMeta);
    }
    if (data.containsKey('student_name')) {
      context.handle(
          _studentNameMeta,
          studentName.isAcceptableOrUnknown(
              data['student_name']!, _studentNameMeta));
    } else if (isInserting) {
      context.missing(_studentNameMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('late_minutes')) {
      context.handle(
          _lateMinutesMeta,
          lateMinutes.isAcceptableOrUnknown(
              data['late_minutes']!, _lateMinutesMeta));
    }
    if (data.containsKey('is_makeup_guest')) {
      context.handle(
          _isMakeupGuestMeta,
          isMakeupGuest.isAcceptableOrUnknown(
              data['is_makeup_guest']!, _isMakeupGuestMeta));
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
          _updatedAtUtcMeta,
          updatedAtUtc.isAcceptableOrUnknown(
              data['updated_at_utc']!, _updatedAtUtcMeta));
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalAttendanceRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalAttendanceRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session_id'])!,
      studentId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}student_id'])!,
      studentName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}student_name'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      lateMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}late_minutes'])!,
      isMakeupGuest: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_makeup_guest'])!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}updated_at_utc'])!,
    );
  }

  @override
  $LocalAttendanceRecordsTable createAlias(String alias) {
    return $LocalAttendanceRecordsTable(attachedDatabase, alias);
  }
}

class LocalAttendanceRecord extends DataClass
    implements Insertable<LocalAttendanceRecord> {
  final String id;
  final String sessionId;
  final String studentId;
  final String studentName;
  final String status;
  final int lateMinutes;
  final bool isMakeupGuest;
  final DateTime updatedAtUtc;
  const LocalAttendanceRecord(
      {required this.id,
      required this.sessionId,
      required this.studentId,
      required this.studentName,
      required this.status,
      required this.lateMinutes,
      required this.isMakeupGuest,
      required this.updatedAtUtc});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['student_id'] = Variable<String>(studentId);
    map['student_name'] = Variable<String>(studentName);
    map['status'] = Variable<String>(status);
    map['late_minutes'] = Variable<int>(lateMinutes);
    map['is_makeup_guest'] = Variable<bool>(isMakeupGuest);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  LocalAttendanceRecordsCompanion toCompanion(bool nullToAbsent) {
    return LocalAttendanceRecordsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      studentId: Value(studentId),
      studentName: Value(studentName),
      status: Value(status),
      lateMinutes: Value(lateMinutes),
      isMakeupGuest: Value(isMakeupGuest),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory LocalAttendanceRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalAttendanceRecord(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      studentId: serializer.fromJson<String>(json['studentId']),
      studentName: serializer.fromJson<String>(json['studentName']),
      status: serializer.fromJson<String>(json['status']),
      lateMinutes: serializer.fromJson<int>(json['lateMinutes']),
      isMakeupGuest: serializer.fromJson<bool>(json['isMakeupGuest']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'studentId': serializer.toJson<String>(studentId),
      'studentName': serializer.toJson<String>(studentName),
      'status': serializer.toJson<String>(status),
      'lateMinutes': serializer.toJson<int>(lateMinutes),
      'isMakeupGuest': serializer.toJson<bool>(isMakeupGuest),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  LocalAttendanceRecord copyWith(
          {String? id,
          String? sessionId,
          String? studentId,
          String? studentName,
          String? status,
          int? lateMinutes,
          bool? isMakeupGuest,
          DateTime? updatedAtUtc}) =>
      LocalAttendanceRecord(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        studentId: studentId ?? this.studentId,
        studentName: studentName ?? this.studentName,
        status: status ?? this.status,
        lateMinutes: lateMinutes ?? this.lateMinutes,
        isMakeupGuest: isMakeupGuest ?? this.isMakeupGuest,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      );
  LocalAttendanceRecord copyWithCompanion(
      LocalAttendanceRecordsCompanion data) {
    return LocalAttendanceRecord(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      studentId: data.studentId.present ? data.studentId.value : this.studentId,
      studentName:
          data.studentName.present ? data.studentName.value : this.studentName,
      status: data.status.present ? data.status.value : this.status,
      lateMinutes:
          data.lateMinutes.present ? data.lateMinutes.value : this.lateMinutes,
      isMakeupGuest: data.isMakeupGuest.present
          ? data.isMakeupGuest.value
          : this.isMakeupGuest,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalAttendanceRecord(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('studentId: $studentId, ')
          ..write('studentName: $studentName, ')
          ..write('status: $status, ')
          ..write('lateMinutes: $lateMinutes, ')
          ..write('isMakeupGuest: $isMakeupGuest, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, sessionId, studentId, studentName, status,
      lateMinutes, isMakeupGuest, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalAttendanceRecord &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.studentId == this.studentId &&
          other.studentName == this.studentName &&
          other.status == this.status &&
          other.lateMinutes == this.lateMinutes &&
          other.isMakeupGuest == this.isMakeupGuest &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class LocalAttendanceRecordsCompanion
    extends UpdateCompanion<LocalAttendanceRecord> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<String> studentId;
  final Value<String> studentName;
  final Value<String> status;
  final Value<int> lateMinutes;
  final Value<bool> isMakeupGuest;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const LocalAttendanceRecordsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.studentId = const Value.absent(),
    this.studentName = const Value.absent(),
    this.status = const Value.absent(),
    this.lateMinutes = const Value.absent(),
    this.isMakeupGuest = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalAttendanceRecordsCompanion.insert({
    required String id,
    required String sessionId,
    required String studentId,
    required String studentName,
    this.status = const Value.absent(),
    this.lateMinutes = const Value.absent(),
    this.isMakeupGuest = const Value.absent(),
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        sessionId = Value(sessionId),
        studentId = Value(studentId),
        studentName = Value(studentName),
        updatedAtUtc = Value(updatedAtUtc);
  static Insertable<LocalAttendanceRecord> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? studentId,
    Expression<String>? studentName,
    Expression<String>? status,
    Expression<int>? lateMinutes,
    Expression<bool>? isMakeupGuest,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (studentId != null) 'student_id': studentId,
      if (studentName != null) 'student_name': studentName,
      if (status != null) 'status': status,
      if (lateMinutes != null) 'late_minutes': lateMinutes,
      if (isMakeupGuest != null) 'is_makeup_guest': isMakeupGuest,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalAttendanceRecordsCompanion copyWith(
      {Value<String>? id,
      Value<String>? sessionId,
      Value<String>? studentId,
      Value<String>? studentName,
      Value<String>? status,
      Value<int>? lateMinutes,
      Value<bool>? isMakeupGuest,
      Value<DateTime>? updatedAtUtc,
      Value<int>? rowid}) {
    return LocalAttendanceRecordsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      status: status ?? this.status,
      lateMinutes: lateMinutes ?? this.lateMinutes,
      isMakeupGuest: isMakeupGuest ?? this.isMakeupGuest,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (studentId.present) {
      map['student_id'] = Variable<String>(studentId.value);
    }
    if (studentName.present) {
      map['student_name'] = Variable<String>(studentName.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (lateMinutes.present) {
      map['late_minutes'] = Variable<int>(lateMinutes.value);
    }
    if (isMakeupGuest.present) {
      map['is_makeup_guest'] = Variable<bool>(isMakeupGuest.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalAttendanceRecordsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('studentId: $studentId, ')
          ..write('studentName: $studentName, ')
          ..write('status: $status, ')
          ..write('lateMinutes: $lateMinutes, ')
          ..write('isMakeupGuest: $isMakeupGuest, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalKeyValueCacheTable extends LocalKeyValueCache
    with TableInfo<$LocalKeyValueCacheTable, LocalKeyValueCacheData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalKeyValueCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta =
      const VerificationMeta('cacheKey');
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
      'cache_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueJsonMeta =
      const VerificationMeta('valueJson');
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
      'value_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtUtcMeta =
      const VerificationMeta('updatedAtUtc');
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
      'updated_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [cacheKey, valueJson, updatedAtUtc];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_key_value_cache';
  @override
  VerificationContext validateIntegrity(
      Insertable<LocalKeyValueCacheData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(_cacheKeyMeta,
          cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta));
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(_valueJsonMeta,
          valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta));
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
          _updatedAtUtcMeta,
          updatedAtUtc.isAcceptableOrUnknown(
              data['updated_at_utc']!, _updatedAtUtcMeta));
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  LocalKeyValueCacheData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalKeyValueCacheData(
      cacheKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cache_key'])!,
      valueJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value_json'])!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}updated_at_utc'])!,
    );
  }

  @override
  $LocalKeyValueCacheTable createAlias(String alias) {
    return $LocalKeyValueCacheTable(attachedDatabase, alias);
  }
}

class LocalKeyValueCacheData extends DataClass
    implements Insertable<LocalKeyValueCacheData> {
  final String cacheKey;
  final String valueJson;
  final DateTime updatedAtUtc;
  const LocalKeyValueCacheData(
      {required this.cacheKey,
      required this.valueJson,
      required this.updatedAtUtc});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['value_json'] = Variable<String>(valueJson);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  LocalKeyValueCacheCompanion toCompanion(bool nullToAbsent) {
    return LocalKeyValueCacheCompanion(
      cacheKey: Value(cacheKey),
      valueJson: Value(valueJson),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory LocalKeyValueCacheData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalKeyValueCacheData(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'valueJson': serializer.toJson<String>(valueJson),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  LocalKeyValueCacheData copyWith(
          {String? cacheKey, String? valueJson, DateTime? updatedAtUtc}) =>
      LocalKeyValueCacheData(
        cacheKey: cacheKey ?? this.cacheKey,
        valueJson: valueJson ?? this.valueJson,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      );
  LocalKeyValueCacheData copyWithCompanion(LocalKeyValueCacheCompanion data) {
    return LocalKeyValueCacheData(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalKeyValueCacheData(')
          ..write('cacheKey: $cacheKey, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(cacheKey, valueJson, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalKeyValueCacheData &&
          other.cacheKey == this.cacheKey &&
          other.valueJson == this.valueJson &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class LocalKeyValueCacheCompanion
    extends UpdateCompanion<LocalKeyValueCacheData> {
  final Value<String> cacheKey;
  final Value<String> valueJson;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const LocalKeyValueCacheCompanion({
    this.cacheKey = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalKeyValueCacheCompanion.insert({
    required String cacheKey,
    required String valueJson,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  })  : cacheKey = Value(cacheKey),
        valueJson = Value(valueJson),
        updatedAtUtc = Value(updatedAtUtc);
  static Insertable<LocalKeyValueCacheData> custom({
    Expression<String>? cacheKey,
    Expression<String>? valueJson,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (valueJson != null) 'value_json': valueJson,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalKeyValueCacheCompanion copyWith(
      {Value<String>? cacheKey,
      Value<String>? valueJson,
      Value<DateTime>? updatedAtUtc,
      Value<int>? rowid}) {
    return LocalKeyValueCacheCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      valueJson: valueJson ?? this.valueJson,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalKeyValueCacheCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalUsersTable extends LocalUsers
    with TableInfo<$LocalUsersTable, LocalUserData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalUsersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _usernameMeta =
      const VerificationMeta('username');
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
      'username', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _passwordMeta =
      const VerificationMeta('password');
  @override
  late final GeneratedColumn<String> password = GeneratedColumn<String>(
      'password', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _fullNameMeta =
      const VerificationMeta('fullName');
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
      'full_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneNumberMeta =
      const VerificationMeta('phoneNumber');
  @override
  late final GeneratedColumn<String> phoneNumber = GeneratedColumn<String>(
      'phone_number', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
      'role', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('student'));
  static const VerificationMeta _capabilitiesJsonMeta =
      const VerificationMeta('capabilitiesJson');
  @override
  late final GeneratedColumn<String> capabilitiesJson = GeneratedColumn<String>(
      'capabilities_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _isInitialPasswordMeta =
      const VerificationMeta('isInitialPassword');
  @override
  late final GeneratedColumn<bool> isInitialPassword = GeneratedColumn<bool>(
      'is_initial_password', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_initial_password" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _createdAtUtcMeta =
      const VerificationMeta('createdAtUtc');
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
      'created_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtUtcMeta =
      const VerificationMeta('updatedAtUtc');
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
      'updated_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        userId,
        username,
        password,
        fullName,
        phoneNumber,
        role,
        capabilitiesJson,
        isInitialPassword,
        createdAtUtc,
        updatedAtUtc
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_users';
  @override
  VerificationContext validateIntegrity(Insertable<LocalUserData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('username')) {
      context.handle(_usernameMeta,
          username.isAcceptableOrUnknown(data['username']!, _usernameMeta));
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('password')) {
      context.handle(_passwordMeta,
          password.isAcceptableOrUnknown(data['password']!, _passwordMeta));
    } else if (isInserting) {
      context.missing(_passwordMeta);
    }
    if (data.containsKey('full_name')) {
      context.handle(_fullNameMeta,
          fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta));
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('phone_number')) {
      context.handle(
          _phoneNumberMeta,
          phoneNumber.isAcceptableOrUnknown(
              data['phone_number']!, _phoneNumberMeta));
    } else if (isInserting) {
      context.missing(_phoneNumberMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
          _roleMeta, role.isAcceptableOrUnknown(data['role']!, _roleMeta));
    }
    if (data.containsKey('capabilities_json')) {
      context.handle(
          _capabilitiesJsonMeta,
          capabilitiesJson.isAcceptableOrUnknown(
              data['capabilities_json']!, _capabilitiesJsonMeta));
    }
    if (data.containsKey('is_initial_password')) {
      context.handle(
          _isInitialPasswordMeta,
          isInitialPassword.isAcceptableOrUnknown(
              data['is_initial_password']!, _isInitialPasswordMeta));
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
          _createdAtUtcMeta,
          createdAtUtc.isAcceptableOrUnknown(
              data['created_at_utc']!, _createdAtUtcMeta));
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
          _updatedAtUtcMeta,
          updatedAtUtc.isAcceptableOrUnknown(
              data['updated_at_utc']!, _updatedAtUtcMeta));
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {username},
      ];
  @override
  LocalUserData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalUserData(
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      username: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}username'])!,
      password: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}password'])!,
      fullName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}full_name'])!,
      phoneNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone_number'])!,
      role: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}role'])!,
      capabilitiesJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}capabilities_json'])!,
      isInitialPassword: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}is_initial_password'])!,
      createdAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}created_at_utc'])!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}updated_at_utc'])!,
    );
  }

  @override
  $LocalUsersTable createAlias(String alias) {
    return $LocalUsersTable(attachedDatabase, alias);
  }
}

class LocalUserData extends DataClass implements Insertable<LocalUserData> {
  final String userId;
  final String username;
  final String password;
  final String fullName;
  final String phoneNumber;
  final String role;
  final String capabilitiesJson;
  final bool isInitialPassword;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  const LocalUserData(
      {required this.userId,
      required this.username,
      required this.password,
      required this.fullName,
      required this.phoneNumber,
      required this.role,
      required this.capabilitiesJson,
      required this.isInitialPassword,
      required this.createdAtUtc,
      required this.updatedAtUtc});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['username'] = Variable<String>(username);
    map['password'] = Variable<String>(password);
    map['full_name'] = Variable<String>(fullName);
    map['phone_number'] = Variable<String>(phoneNumber);
    map['role'] = Variable<String>(role);
    map['capabilities_json'] = Variable<String>(capabilitiesJson);
    map['is_initial_password'] = Variable<bool>(isInitialPassword);
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  LocalUsersCompanion toCompanion(bool nullToAbsent) {
    return LocalUsersCompanion(
      userId: Value(userId),
      username: Value(username),
      password: Value(password),
      fullName: Value(fullName),
      phoneNumber: Value(phoneNumber),
      role: Value(role),
      capabilitiesJson: Value(capabilitiesJson),
      isInitialPassword: Value(isInitialPassword),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory LocalUserData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalUserData(
      userId: serializer.fromJson<String>(json['userId']),
      username: serializer.fromJson<String>(json['username']),
      password: serializer.fromJson<String>(json['password']),
      fullName: serializer.fromJson<String>(json['fullName']),
      phoneNumber: serializer.fromJson<String>(json['phoneNumber']),
      role: serializer.fromJson<String>(json['role']),
      capabilitiesJson: serializer.fromJson<String>(json['capabilitiesJson']),
      isInitialPassword: serializer.fromJson<bool>(json['isInitialPassword']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'username': serializer.toJson<String>(username),
      'password': serializer.toJson<String>(password),
      'fullName': serializer.toJson<String>(fullName),
      'phoneNumber': serializer.toJson<String>(phoneNumber),
      'role': serializer.toJson<String>(role),
      'capabilitiesJson': serializer.toJson<String>(capabilitiesJson),
      'isInitialPassword': serializer.toJson<bool>(isInitialPassword),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  LocalUserData copyWith(
          {String? userId,
          String? username,
          String? password,
          String? fullName,
          String? phoneNumber,
          String? role,
          String? capabilitiesJson,
          bool? isInitialPassword,
          DateTime? createdAtUtc,
          DateTime? updatedAtUtc}) =>
      LocalUserData(
        userId: userId ?? this.userId,
        username: username ?? this.username,
        password: password ?? this.password,
        fullName: fullName ?? this.fullName,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        role: role ?? this.role,
        capabilitiesJson: capabilitiesJson ?? this.capabilitiesJson,
        isInitialPassword: isInitialPassword ?? this.isInitialPassword,
        createdAtUtc: createdAtUtc ?? this.createdAtUtc,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      );
  LocalUserData copyWithCompanion(LocalUsersCompanion data) {
    return LocalUserData(
      userId: data.userId.present ? data.userId.value : this.userId,
      username: data.username.present ? data.username.value : this.username,
      password: data.password.present ? data.password.value : this.password,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      phoneNumber:
          data.phoneNumber.present ? data.phoneNumber.value : this.phoneNumber,
      role: data.role.present ? data.role.value : this.role,
      capabilitiesJson: data.capabilitiesJson.present
          ? data.capabilitiesJson.value
          : this.capabilitiesJson,
      isInitialPassword: data.isInitialPassword.present
          ? data.isInitialPassword.value
          : this.isInitialPassword,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalUserData(')
          ..write('userId: $userId, ')
          ..write('username: $username, ')
          ..write('password: $password, ')
          ..write('fullName: $fullName, ')
          ..write('phoneNumber: $phoneNumber, ')
          ..write('role: $role, ')
          ..write('capabilitiesJson: $capabilitiesJson, ')
          ..write('isInitialPassword: $isInitialPassword, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      userId,
      username,
      password,
      fullName,
      phoneNumber,
      role,
      capabilitiesJson,
      isInitialPassword,
      createdAtUtc,
      updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalUserData &&
          other.userId == this.userId &&
          other.username == this.username &&
          other.password == this.password &&
          other.fullName == this.fullName &&
          other.phoneNumber == this.phoneNumber &&
          other.role == this.role &&
          other.capabilitiesJson == this.capabilitiesJson &&
          other.isInitialPassword == this.isInitialPassword &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class LocalUsersCompanion extends UpdateCompanion<LocalUserData> {
  final Value<String> userId;
  final Value<String> username;
  final Value<String> password;
  final Value<String> fullName;
  final Value<String> phoneNumber;
  final Value<String> role;
  final Value<String> capabilitiesJson;
  final Value<bool> isInitialPassword;
  final Value<DateTime> createdAtUtc;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const LocalUsersCompanion({
    this.userId = const Value.absent(),
    this.username = const Value.absent(),
    this.password = const Value.absent(),
    this.fullName = const Value.absent(),
    this.phoneNumber = const Value.absent(),
    this.role = const Value.absent(),
    this.capabilitiesJson = const Value.absent(),
    this.isInitialPassword = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalUsersCompanion.insert({
    required String userId,
    required String username,
    required String password,
    required String fullName,
    required String phoneNumber,
    this.role = const Value.absent(),
    this.capabilitiesJson = const Value.absent(),
    this.isInitialPassword = const Value.absent(),
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  })  : userId = Value(userId),
        username = Value(username),
        password = Value(password),
        fullName = Value(fullName),
        phoneNumber = Value(phoneNumber),
        createdAtUtc = Value(createdAtUtc),
        updatedAtUtc = Value(updatedAtUtc);
  static Insertable<LocalUserData> custom({
    Expression<String>? userId,
    Expression<String>? username,
    Expression<String>? password,
    Expression<String>? fullName,
    Expression<String>? phoneNumber,
    Expression<String>? role,
    Expression<String>? capabilitiesJson,
    Expression<bool>? isInitialPassword,
    Expression<DateTime>? createdAtUtc,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (username != null) 'username': username,
      if (password != null) 'password': password,
      if (fullName != null) 'full_name': fullName,
      if (phoneNumber != null) 'phone_number': phoneNumber,
      if (role != null) 'role': role,
      if (capabilitiesJson != null) 'capabilities_json': capabilitiesJson,
      if (isInitialPassword != null) 'is_initial_password': isInitialPassword,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalUsersCompanion copyWith(
      {Value<String>? userId,
      Value<String>? username,
      Value<String>? password,
      Value<String>? fullName,
      Value<String>? phoneNumber,
      Value<String>? role,
      Value<String>? capabilitiesJson,
      Value<bool>? isInitialPassword,
      Value<DateTime>? createdAtUtc,
      Value<DateTime>? updatedAtUtc,
      Value<int>? rowid}) {
    return LocalUsersCompanion(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      password: password ?? this.password,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      capabilitiesJson: capabilitiesJson ?? this.capabilitiesJson,
      isInitialPassword: isInitialPassword ?? this.isInitialPassword,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (password.present) {
      map['password'] = Variable<String>(password.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (phoneNumber.present) {
      map['phone_number'] = Variable<String>(phoneNumber.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (capabilitiesJson.present) {
      map['capabilities_json'] = Variable<String>(capabilitiesJson.value);
    }
    if (isInitialPassword.present) {
      map['is_initial_password'] = Variable<bool>(isInitialPassword.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalUsersCompanion(')
          ..write('userId: $userId, ')
          ..write('username: $username, ')
          ..write('password: $password, ')
          ..write('fullName: $fullName, ')
          ..write('phoneNumber: $phoneNumber, ')
          ..write('role: $role, ')
          ..write('capabilitiesJson: $capabilitiesJson, ')
          ..write('isInitialPassword: $isInitialPassword, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalEquipmentAssetsTable extends LocalEquipmentAssets
    with TableInfo<$LocalEquipmentAssetsTable, LocalEquipmentAssetData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalEquipmentAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assetIdMeta =
      const VerificationMeta('assetId');
  @override
  late final GeneratedColumn<String> assetId = GeneratedColumn<String>(
      'asset_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _assetNameMeta =
      const VerificationMeta('assetName');
  @override
  late final GeneratedColumn<String> assetName = GeneratedColumn<String>(
      'asset_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _serialNumberMeta =
      const VerificationMeta('serialNumber');
  @override
  late final GeneratedColumn<String> serialNumber = GeneratedColumn<String>(
      'serial_number', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _conditionMeta =
      const VerificationMeta('condition');
  @override
  late final GeneratedColumn<String> condition = GeneratedColumn<String>(
      'condition', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('عالی'));
  static const VerificationMeta _locationMeta =
      const VerificationMeta('location');
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
      'location', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('available'));
  static const VerificationMeta _currentBorrowerNameMeta =
      const VerificationMeta('currentBorrowerName');
  @override
  late final GeneratedColumn<String> currentBorrowerName =
      GeneratedColumn<String>('current_borrower_name', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _borrowedJalaliDateMeta =
      const VerificationMeta('borrowedJalaliDate');
  @override
  late final GeneratedColumn<String> borrowedJalaliDate =
      GeneratedColumn<String>('borrowed_jalali_date', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _dueJalaliDateMeta =
      const VerificationMeta('dueJalaliDate');
  @override
  late final GeneratedColumn<String> dueJalaliDate = GeneratedColumn<String>(
      'due_jalali_date', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtUtcMeta =
      const VerificationMeta('createdAtUtc');
  @override
  late final GeneratedColumn<DateTime> createdAtUtc = GeneratedColumn<DateTime>(
      'created_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtUtcMeta =
      const VerificationMeta('updatedAtUtc');
  @override
  late final GeneratedColumn<DateTime> updatedAtUtc = GeneratedColumn<DateTime>(
      'updated_at_utc', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        assetId,
        assetName,
        category,
        serialNumber,
        condition,
        location,
        status,
        currentBorrowerName,
        borrowedJalaliDate,
        dueJalaliDate,
        createdAtUtc,
        updatedAtUtc
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_equipment_assets';
  @override
  VerificationContext validateIntegrity(
      Insertable<LocalEquipmentAssetData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('asset_id')) {
      context.handle(_assetIdMeta,
          assetId.isAcceptableOrUnknown(data['asset_id']!, _assetIdMeta));
    } else if (isInserting) {
      context.missing(_assetIdMeta);
    }
    if (data.containsKey('asset_name')) {
      context.handle(_assetNameMeta,
          assetName.isAcceptableOrUnknown(data['asset_name']!, _assetNameMeta));
    } else if (isInserting) {
      context.missing(_assetNameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('serial_number')) {
      context.handle(
          _serialNumberMeta,
          serialNumber.isAcceptableOrUnknown(
              data['serial_number']!, _serialNumberMeta));
    } else if (isInserting) {
      context.missing(_serialNumberMeta);
    }
    if (data.containsKey('condition')) {
      context.handle(_conditionMeta,
          condition.isAcceptableOrUnknown(data['condition']!, _conditionMeta));
    }
    if (data.containsKey('location')) {
      context.handle(_locationMeta,
          location.isAcceptableOrUnknown(data['location']!, _locationMeta));
    } else if (isInserting) {
      context.missing(_locationMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('current_borrower_name')) {
      context.handle(
          _currentBorrowerNameMeta,
          currentBorrowerName.isAcceptableOrUnknown(
              data['current_borrower_name']!, _currentBorrowerNameMeta));
    }
    if (data.containsKey('borrowed_jalali_date')) {
      context.handle(
          _borrowedJalaliDateMeta,
          borrowedJalaliDate.isAcceptableOrUnknown(
              data['borrowed_jalali_date']!, _borrowedJalaliDateMeta));
    }
    if (data.containsKey('due_jalali_date')) {
      context.handle(
          _dueJalaliDateMeta,
          dueJalaliDate.isAcceptableOrUnknown(
              data['due_jalali_date']!, _dueJalaliDateMeta));
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
          _createdAtUtcMeta,
          createdAtUtc.isAcceptableOrUnknown(
              data['created_at_utc']!, _createdAtUtcMeta));
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
          _updatedAtUtcMeta,
          updatedAtUtc.isAcceptableOrUnknown(
              data['updated_at_utc']!, _updatedAtUtcMeta));
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assetId};
  @override
  LocalEquipmentAssetData map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalEquipmentAssetData(
      assetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}asset_id'])!,
      assetName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}asset_name'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category'])!,
      serialNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}serial_number'])!,
      condition: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}condition'])!,
      location: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}location'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      currentBorrowerName: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}current_borrower_name']),
      borrowedJalaliDate: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}borrowed_jalali_date']),
      dueJalaliDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}due_jalali_date']),
      createdAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}created_at_utc'])!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}updated_at_utc'])!,
    );
  }

  @override
  $LocalEquipmentAssetsTable createAlias(String alias) {
    return $LocalEquipmentAssetsTable(attachedDatabase, alias);
  }
}

class LocalEquipmentAssetData extends DataClass
    implements Insertable<LocalEquipmentAssetData> {
  final String assetId;
  final String assetName;
  final String category;
  final String serialNumber;
  final String condition;
  final String location;
  final String status;
  final String? currentBorrowerName;
  final String? borrowedJalaliDate;
  final String? dueJalaliDate;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  const LocalEquipmentAssetData(
      {required this.assetId,
      required this.assetName,
      required this.category,
      required this.serialNumber,
      required this.condition,
      required this.location,
      required this.status,
      this.currentBorrowerName,
      this.borrowedJalaliDate,
      this.dueJalaliDate,
      required this.createdAtUtc,
      required this.updatedAtUtc});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['asset_id'] = Variable<String>(assetId);
    map['asset_name'] = Variable<String>(assetName);
    map['category'] = Variable<String>(category);
    map['serial_number'] = Variable<String>(serialNumber);
    map['condition'] = Variable<String>(condition);
    map['location'] = Variable<String>(location);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || currentBorrowerName != null) {
      map['current_borrower_name'] = Variable<String>(currentBorrowerName);
    }
    if (!nullToAbsent || borrowedJalaliDate != null) {
      map['borrowed_jalali_date'] = Variable<String>(borrowedJalaliDate);
    }
    if (!nullToAbsent || dueJalaliDate != null) {
      map['due_jalali_date'] = Variable<String>(dueJalaliDate);
    }
    map['created_at_utc'] = Variable<DateTime>(createdAtUtc);
    map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc);
    return map;
  }

  LocalEquipmentAssetsCompanion toCompanion(bool nullToAbsent) {
    return LocalEquipmentAssetsCompanion(
      assetId: Value(assetId),
      assetName: Value(assetName),
      category: Value(category),
      serialNumber: Value(serialNumber),
      condition: Value(condition),
      location: Value(location),
      status: Value(status),
      currentBorrowerName: currentBorrowerName == null && nullToAbsent
          ? const Value.absent()
          : Value(currentBorrowerName),
      borrowedJalaliDate: borrowedJalaliDate == null && nullToAbsent
          ? const Value.absent()
          : Value(borrowedJalaliDate),
      dueJalaliDate: dueJalaliDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueJalaliDate),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory LocalEquipmentAssetData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalEquipmentAssetData(
      assetId: serializer.fromJson<String>(json['assetId']),
      assetName: serializer.fromJson<String>(json['assetName']),
      category: serializer.fromJson<String>(json['category']),
      serialNumber: serializer.fromJson<String>(json['serialNumber']),
      condition: serializer.fromJson<String>(json['condition']),
      location: serializer.fromJson<String>(json['location']),
      status: serializer.fromJson<String>(json['status']),
      currentBorrowerName:
          serializer.fromJson<String?>(json['currentBorrowerName']),
      borrowedJalaliDate:
          serializer.fromJson<String?>(json['borrowedJalaliDate']),
      dueJalaliDate: serializer.fromJson<String?>(json['dueJalaliDate']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assetId': serializer.toJson<String>(assetId),
      'assetName': serializer.toJson<String>(assetName),
      'category': serializer.toJson<String>(category),
      'serialNumber': serializer.toJson<String>(serialNumber),
      'condition': serializer.toJson<String>(condition),
      'location': serializer.toJson<String>(location),
      'status': serializer.toJson<String>(status),
      'currentBorrowerName': serializer.toJson<String?>(currentBorrowerName),
      'borrowedJalaliDate': serializer.toJson<String?>(borrowedJalaliDate),
      'dueJalaliDate': serializer.toJson<String?>(dueJalaliDate),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
    };
  }

  LocalEquipmentAssetData copyWith(
          {String? assetId,
          String? assetName,
          String? category,
          String? serialNumber,
          String? condition,
          String? location,
          String? status,
          Value<String?> currentBorrowerName = const Value.absent(),
          Value<String?> borrowedJalaliDate = const Value.absent(),
          Value<String?> dueJalaliDate = const Value.absent(),
          DateTime? createdAtUtc,
          DateTime? updatedAtUtc}) =>
      LocalEquipmentAssetData(
        assetId: assetId ?? this.assetId,
        assetName: assetName ?? this.assetName,
        category: category ?? this.category,
        serialNumber: serialNumber ?? this.serialNumber,
        condition: condition ?? this.condition,
        location: location ?? this.location,
        status: status ?? this.status,
        currentBorrowerName: currentBorrowerName.present
            ? currentBorrowerName.value
            : this.currentBorrowerName,
        borrowedJalaliDate: borrowedJalaliDate.present
            ? borrowedJalaliDate.value
            : this.borrowedJalaliDate,
        dueJalaliDate:
            dueJalaliDate.present ? dueJalaliDate.value : this.dueJalaliDate,
        createdAtUtc: createdAtUtc ?? this.createdAtUtc,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      );
  LocalEquipmentAssetData copyWithCompanion(
      LocalEquipmentAssetsCompanion data) {
    return LocalEquipmentAssetData(
      assetId: data.assetId.present ? data.assetId.value : this.assetId,
      assetName: data.assetName.present ? data.assetName.value : this.assetName,
      category: data.category.present ? data.category.value : this.category,
      serialNumber: data.serialNumber.present
          ? data.serialNumber.value
          : this.serialNumber,
      condition: data.condition.present ? data.condition.value : this.condition,
      location: data.location.present ? data.location.value : this.location,
      status: data.status.present ? data.status.value : this.status,
      currentBorrowerName: data.currentBorrowerName.present
          ? data.currentBorrowerName.value
          : this.currentBorrowerName,
      borrowedJalaliDate: data.borrowedJalaliDate.present
          ? data.borrowedJalaliDate.value
          : this.borrowedJalaliDate,
      dueJalaliDate: data.dueJalaliDate.present
          ? data.dueJalaliDate.value
          : this.dueJalaliDate,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalEquipmentAssetData(')
          ..write('assetId: $assetId, ')
          ..write('assetName: $assetName, ')
          ..write('category: $category, ')
          ..write('serialNumber: $serialNumber, ')
          ..write('condition: $condition, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('currentBorrowerName: $currentBorrowerName, ')
          ..write('borrowedJalaliDate: $borrowedJalaliDate, ')
          ..write('dueJalaliDate: $dueJalaliDate, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      assetId,
      assetName,
      category,
      serialNumber,
      condition,
      location,
      status,
      currentBorrowerName,
      borrowedJalaliDate,
      dueJalaliDate,
      createdAtUtc,
      updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalEquipmentAssetData &&
          other.assetId == this.assetId &&
          other.assetName == this.assetName &&
          other.category == this.category &&
          other.serialNumber == this.serialNumber &&
          other.condition == this.condition &&
          other.location == this.location &&
          other.status == this.status &&
          other.currentBorrowerName == this.currentBorrowerName &&
          other.borrowedJalaliDate == this.borrowedJalaliDate &&
          other.dueJalaliDate == this.dueJalaliDate &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class LocalEquipmentAssetsCompanion
    extends UpdateCompanion<LocalEquipmentAssetData> {
  final Value<String> assetId;
  final Value<String> assetName;
  final Value<String> category;
  final Value<String> serialNumber;
  final Value<String> condition;
  final Value<String> location;
  final Value<String> status;
  final Value<String?> currentBorrowerName;
  final Value<String?> borrowedJalaliDate;
  final Value<String?> dueJalaliDate;
  final Value<DateTime> createdAtUtc;
  final Value<DateTime> updatedAtUtc;
  final Value<int> rowid;
  const LocalEquipmentAssetsCompanion({
    this.assetId = const Value.absent(),
    this.assetName = const Value.absent(),
    this.category = const Value.absent(),
    this.serialNumber = const Value.absent(),
    this.condition = const Value.absent(),
    this.location = const Value.absent(),
    this.status = const Value.absent(),
    this.currentBorrowerName = const Value.absent(),
    this.borrowedJalaliDate = const Value.absent(),
    this.dueJalaliDate = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalEquipmentAssetsCompanion.insert({
    required String assetId,
    required String assetName,
    required String category,
    required String serialNumber,
    this.condition = const Value.absent(),
    required String location,
    this.status = const Value.absent(),
    this.currentBorrowerName = const Value.absent(),
    this.borrowedJalaliDate = const Value.absent(),
    this.dueJalaliDate = const Value.absent(),
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
    this.rowid = const Value.absent(),
  })  : assetId = Value(assetId),
        assetName = Value(assetName),
        category = Value(category),
        serialNumber = Value(serialNumber),
        location = Value(location),
        createdAtUtc = Value(createdAtUtc),
        updatedAtUtc = Value(updatedAtUtc);
  static Insertable<LocalEquipmentAssetData> custom({
    Expression<String>? assetId,
    Expression<String>? assetName,
    Expression<String>? category,
    Expression<String>? serialNumber,
    Expression<String>? condition,
    Expression<String>? location,
    Expression<String>? status,
    Expression<String>? currentBorrowerName,
    Expression<String>? borrowedJalaliDate,
    Expression<String>? dueJalaliDate,
    Expression<DateTime>? createdAtUtc,
    Expression<DateTime>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assetId != null) 'asset_id': assetId,
      if (assetName != null) 'asset_name': assetName,
      if (category != null) 'category': category,
      if (serialNumber != null) 'serial_number': serialNumber,
      if (condition != null) 'condition': condition,
      if (location != null) 'location': location,
      if (status != null) 'status': status,
      if (currentBorrowerName != null)
        'current_borrower_name': currentBorrowerName,
      if (borrowedJalaliDate != null)
        'borrowed_jalali_date': borrowedJalaliDate,
      if (dueJalaliDate != null) 'due_jalali_date': dueJalaliDate,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalEquipmentAssetsCompanion copyWith(
      {Value<String>? assetId,
      Value<String>? assetName,
      Value<String>? category,
      Value<String>? serialNumber,
      Value<String>? condition,
      Value<String>? location,
      Value<String>? status,
      Value<String?>? currentBorrowerName,
      Value<String?>? borrowedJalaliDate,
      Value<String?>? dueJalaliDate,
      Value<DateTime>? createdAtUtc,
      Value<DateTime>? updatedAtUtc,
      Value<int>? rowid}) {
    return LocalEquipmentAssetsCompanion(
      assetId: assetId ?? this.assetId,
      assetName: assetName ?? this.assetName,
      category: category ?? this.category,
      serialNumber: serialNumber ?? this.serialNumber,
      condition: condition ?? this.condition,
      location: location ?? this.location,
      status: status ?? this.status,
      currentBorrowerName: currentBorrowerName ?? this.currentBorrowerName,
      borrowedJalaliDate: borrowedJalaliDate ?? this.borrowedJalaliDate,
      dueJalaliDate: dueJalaliDate ?? this.dueJalaliDate,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assetId.present) {
      map['asset_id'] = Variable<String>(assetId.value);
    }
    if (assetName.present) {
      map['asset_name'] = Variable<String>(assetName.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (serialNumber.present) {
      map['serial_number'] = Variable<String>(serialNumber.value);
    }
    if (condition.present) {
      map['condition'] = Variable<String>(condition.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (currentBorrowerName.present) {
      map['current_borrower_name'] =
          Variable<String>(currentBorrowerName.value);
    }
    if (borrowedJalaliDate.present) {
      map['borrowed_jalali_date'] = Variable<String>(borrowedJalaliDate.value);
    }
    if (dueJalaliDate.present) {
      map['due_jalali_date'] = Variable<String>(dueJalaliDate.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(createdAtUtc.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalEquipmentAssetsCompanion(')
          ..write('assetId: $assetId, ')
          ..write('assetName: $assetName, ')
          ..write('category: $category, ')
          ..write('serialNumber: $serialNumber, ')
          ..write('condition: $condition, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('currentBorrowerName: $currentBorrowerName, ')
          ..write('borrowedJalaliDate: $borrowedJalaliDate, ')
          ..write('dueJalaliDate: $dueJalaliDate, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalSyncOutboxTable localSyncOutbox =
      $LocalSyncOutboxTable(this);
  late final $LocalClassSessionsTable localClassSessions =
      $LocalClassSessionsTable(this);
  late final $LocalAttendanceRecordsTable localAttendanceRecords =
      $LocalAttendanceRecordsTable(this);
  late final $LocalKeyValueCacheTable localKeyValueCache =
      $LocalKeyValueCacheTable(this);
  late final $LocalUsersTable localUsers = $LocalUsersTable(this);
  late final $LocalEquipmentAssetsTable localEquipmentAssets =
      $LocalEquipmentAssetsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        localSyncOutbox,
        localClassSessions,
        localAttendanceRecords,
        localKeyValueCache,
        localUsers,
        localEquipmentAssets
      ];
}

typedef $$LocalSyncOutboxTableCreateCompanionBuilder = LocalSyncOutboxCompanion
    Function({
  required String commandId,
  required String commandType,
  required String aggregateId,
  required String payloadJson,
  required DateTime createdAtUtc,
  Value<String> status,
  Value<int> attemptsCount,
  Value<String?> errorMessage,
  Value<int> rowid,
});
typedef $$LocalSyncOutboxTableUpdateCompanionBuilder = LocalSyncOutboxCompanion
    Function({
  Value<String> commandId,
  Value<String> commandType,
  Value<String> aggregateId,
  Value<String> payloadJson,
  Value<DateTime> createdAtUtc,
  Value<String> status,
  Value<int> attemptsCount,
  Value<String?> errorMessage,
  Value<int> rowid,
});

class $$LocalSyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $LocalSyncOutboxTable> {
  $$LocalSyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get commandId => $composableBuilder(
      column: $table.commandId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get commandType => $composableBuilder(
      column: $table.commandType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aggregateId => $composableBuilder(
      column: $table.aggregateId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attemptsCount => $composableBuilder(
      column: $table.attemptsCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => ColumnFilters(column));
}

class $$LocalSyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalSyncOutboxTable> {
  $$LocalSyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get commandId => $composableBuilder(
      column: $table.commandId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get commandType => $composableBuilder(
      column: $table.commandType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aggregateId => $composableBuilder(
      column: $table.aggregateId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attemptsCount => $composableBuilder(
      column: $table.attemptsCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage,
      builder: (column) => ColumnOrderings(column));
}

class $$LocalSyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalSyncOutboxTable> {
  $$LocalSyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get commandId =>
      $composableBuilder(column: $table.commandId, builder: (column) => column);

  GeneratedColumn<String> get commandType => $composableBuilder(
      column: $table.commandType, builder: (column) => column);

  GeneratedColumn<String> get aggregateId => $composableBuilder(
      column: $table.aggregateId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attemptsCount => $composableBuilder(
      column: $table.attemptsCount, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
      column: $table.errorMessage, builder: (column) => column);
}

class $$LocalSyncOutboxTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalSyncOutboxTable,
    LocalSyncOutboxData,
    $$LocalSyncOutboxTableFilterComposer,
    $$LocalSyncOutboxTableOrderingComposer,
    $$LocalSyncOutboxTableAnnotationComposer,
    $$LocalSyncOutboxTableCreateCompanionBuilder,
    $$LocalSyncOutboxTableUpdateCompanionBuilder,
    (
      LocalSyncOutboxData,
      BaseReferences<_$AppDatabase, $LocalSyncOutboxTable, LocalSyncOutboxData>
    ),
    LocalSyncOutboxData,
    PrefetchHooks Function()> {
  $$LocalSyncOutboxTableTableManager(
      _$AppDatabase db, $LocalSyncOutboxTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalSyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalSyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalSyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> commandId = const Value.absent(),
            Value<String> commandType = const Value.absent(),
            Value<String> aggregateId = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<DateTime> createdAtUtc = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> attemptsCount = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalSyncOutboxCompanion(
            commandId: commandId,
            commandType: commandType,
            aggregateId: aggregateId,
            payloadJson: payloadJson,
            createdAtUtc: createdAtUtc,
            status: status,
            attemptsCount: attemptsCount,
            errorMessage: errorMessage,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String commandId,
            required String commandType,
            required String aggregateId,
            required String payloadJson,
            required DateTime createdAtUtc,
            Value<String> status = const Value.absent(),
            Value<int> attemptsCount = const Value.absent(),
            Value<String?> errorMessage = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalSyncOutboxCompanion.insert(
            commandId: commandId,
            commandType: commandType,
            aggregateId: aggregateId,
            payloadJson: payloadJson,
            createdAtUtc: createdAtUtc,
            status: status,
            attemptsCount: attemptsCount,
            errorMessage: errorMessage,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalSyncOutboxTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LocalSyncOutboxTable,
    LocalSyncOutboxData,
    $$LocalSyncOutboxTableFilterComposer,
    $$LocalSyncOutboxTableOrderingComposer,
    $$LocalSyncOutboxTableAnnotationComposer,
    $$LocalSyncOutboxTableCreateCompanionBuilder,
    $$LocalSyncOutboxTableUpdateCompanionBuilder,
    (
      LocalSyncOutboxData,
      BaseReferences<_$AppDatabase, $LocalSyncOutboxTable, LocalSyncOutboxData>
    ),
    LocalSyncOutboxData,
    PrefetchHooks Function()>;
typedef $$LocalClassSessionsTableCreateCompanionBuilder
    = LocalClassSessionsCompanion Function({
  required String sessionId,
  required String courseTitle,
  required String roomName,
  required String timeString,
  Value<int> sessionNumber,
  Value<int> totalSessions,
  Value<bool> isFinalized,
  Value<bool> isConfirmed,
  Value<String?> rawDataJson,
  Value<int> rowid,
});
typedef $$LocalClassSessionsTableUpdateCompanionBuilder
    = LocalClassSessionsCompanion Function({
  Value<String> sessionId,
  Value<String> courseTitle,
  Value<String> roomName,
  Value<String> timeString,
  Value<int> sessionNumber,
  Value<int> totalSessions,
  Value<bool> isFinalized,
  Value<bool> isConfirmed,
  Value<String?> rawDataJson,
  Value<int> rowid,
});

class $$LocalClassSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalClassSessionsTable> {
  $$LocalClassSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get courseTitle => $composableBuilder(
      column: $table.courseTitle, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get roomName => $composableBuilder(
      column: $table.roomName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get timeString => $composableBuilder(
      column: $table.timeString, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sessionNumber => $composableBuilder(
      column: $table.sessionNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalSessions => $composableBuilder(
      column: $table.totalSessions, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isFinalized => $composableBuilder(
      column: $table.isFinalized, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isConfirmed => $composableBuilder(
      column: $table.isConfirmed, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rawDataJson => $composableBuilder(
      column: $table.rawDataJson, builder: (column) => ColumnFilters(column));
}

class $$LocalClassSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalClassSessionsTable> {
  $$LocalClassSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get courseTitle => $composableBuilder(
      column: $table.courseTitle, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get roomName => $composableBuilder(
      column: $table.roomName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get timeString => $composableBuilder(
      column: $table.timeString, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sessionNumber => $composableBuilder(
      column: $table.sessionNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalSessions => $composableBuilder(
      column: $table.totalSessions,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isFinalized => $composableBuilder(
      column: $table.isFinalized, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isConfirmed => $composableBuilder(
      column: $table.isConfirmed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rawDataJson => $composableBuilder(
      column: $table.rawDataJson, builder: (column) => ColumnOrderings(column));
}

class $$LocalClassSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalClassSessionsTable> {
  $$LocalClassSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get courseTitle => $composableBuilder(
      column: $table.courseTitle, builder: (column) => column);

  GeneratedColumn<String> get roomName =>
      $composableBuilder(column: $table.roomName, builder: (column) => column);

  GeneratedColumn<String> get timeString => $composableBuilder(
      column: $table.timeString, builder: (column) => column);

  GeneratedColumn<int> get sessionNumber => $composableBuilder(
      column: $table.sessionNumber, builder: (column) => column);

  GeneratedColumn<int> get totalSessions => $composableBuilder(
      column: $table.totalSessions, builder: (column) => column);

  GeneratedColumn<bool> get isFinalized => $composableBuilder(
      column: $table.isFinalized, builder: (column) => column);

  GeneratedColumn<bool> get isConfirmed => $composableBuilder(
      column: $table.isConfirmed, builder: (column) => column);

  GeneratedColumn<String> get rawDataJson => $composableBuilder(
      column: $table.rawDataJson, builder: (column) => column);
}

class $$LocalClassSessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalClassSessionsTable,
    LocalClassSession,
    $$LocalClassSessionsTableFilterComposer,
    $$LocalClassSessionsTableOrderingComposer,
    $$LocalClassSessionsTableAnnotationComposer,
    $$LocalClassSessionsTableCreateCompanionBuilder,
    $$LocalClassSessionsTableUpdateCompanionBuilder,
    (
      LocalClassSession,
      BaseReferences<_$AppDatabase, $LocalClassSessionsTable, LocalClassSession>
    ),
    LocalClassSession,
    PrefetchHooks Function()> {
  $$LocalClassSessionsTableTableManager(
      _$AppDatabase db, $LocalClassSessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalClassSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalClassSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalClassSessionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> sessionId = const Value.absent(),
            Value<String> courseTitle = const Value.absent(),
            Value<String> roomName = const Value.absent(),
            Value<String> timeString = const Value.absent(),
            Value<int> sessionNumber = const Value.absent(),
            Value<int> totalSessions = const Value.absent(),
            Value<bool> isFinalized = const Value.absent(),
            Value<bool> isConfirmed = const Value.absent(),
            Value<String?> rawDataJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalClassSessionsCompanion(
            sessionId: sessionId,
            courseTitle: courseTitle,
            roomName: roomName,
            timeString: timeString,
            sessionNumber: sessionNumber,
            totalSessions: totalSessions,
            isFinalized: isFinalized,
            isConfirmed: isConfirmed,
            rawDataJson: rawDataJson,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String sessionId,
            required String courseTitle,
            required String roomName,
            required String timeString,
            Value<int> sessionNumber = const Value.absent(),
            Value<int> totalSessions = const Value.absent(),
            Value<bool> isFinalized = const Value.absent(),
            Value<bool> isConfirmed = const Value.absent(),
            Value<String?> rawDataJson = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalClassSessionsCompanion.insert(
            sessionId: sessionId,
            courseTitle: courseTitle,
            roomName: roomName,
            timeString: timeString,
            sessionNumber: sessionNumber,
            totalSessions: totalSessions,
            isFinalized: isFinalized,
            isConfirmed: isConfirmed,
            rawDataJson: rawDataJson,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalClassSessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LocalClassSessionsTable,
    LocalClassSession,
    $$LocalClassSessionsTableFilterComposer,
    $$LocalClassSessionsTableOrderingComposer,
    $$LocalClassSessionsTableAnnotationComposer,
    $$LocalClassSessionsTableCreateCompanionBuilder,
    $$LocalClassSessionsTableUpdateCompanionBuilder,
    (
      LocalClassSession,
      BaseReferences<_$AppDatabase, $LocalClassSessionsTable, LocalClassSession>
    ),
    LocalClassSession,
    PrefetchHooks Function()>;
typedef $$LocalAttendanceRecordsTableCreateCompanionBuilder
    = LocalAttendanceRecordsCompanion Function({
  required String id,
  required String sessionId,
  required String studentId,
  required String studentName,
  Value<String> status,
  Value<int> lateMinutes,
  Value<bool> isMakeupGuest,
  required DateTime updatedAtUtc,
  Value<int> rowid,
});
typedef $$LocalAttendanceRecordsTableUpdateCompanionBuilder
    = LocalAttendanceRecordsCompanion Function({
  Value<String> id,
  Value<String> sessionId,
  Value<String> studentId,
  Value<String> studentName,
  Value<String> status,
  Value<int> lateMinutes,
  Value<bool> isMakeupGuest,
  Value<DateTime> updatedAtUtc,
  Value<int> rowid,
});

class $$LocalAttendanceRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalAttendanceRecordsTable> {
  $$LocalAttendanceRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get studentId => $composableBuilder(
      column: $table.studentId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get studentName => $composableBuilder(
      column: $table.studentName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lateMinutes => $composableBuilder(
      column: $table.lateMinutes, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isMakeupGuest => $composableBuilder(
      column: $table.isMakeupGuest, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => ColumnFilters(column));
}

class $$LocalAttendanceRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalAttendanceRecordsTable> {
  $$LocalAttendanceRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get studentId => $composableBuilder(
      column: $table.studentId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get studentName => $composableBuilder(
      column: $table.studentName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lateMinutes => $composableBuilder(
      column: $table.lateMinutes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isMakeupGuest => $composableBuilder(
      column: $table.isMakeupGuest,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc,
      builder: (column) => ColumnOrderings(column));
}

class $$LocalAttendanceRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalAttendanceRecordsTable> {
  $$LocalAttendanceRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get studentId =>
      $composableBuilder(column: $table.studentId, builder: (column) => column);

  GeneratedColumn<String> get studentName => $composableBuilder(
      column: $table.studentName, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get lateMinutes => $composableBuilder(
      column: $table.lateMinutes, builder: (column) => column);

  GeneratedColumn<bool> get isMakeupGuest => $composableBuilder(
      column: $table.isMakeupGuest, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => column);
}

class $$LocalAttendanceRecordsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalAttendanceRecordsTable,
    LocalAttendanceRecord,
    $$LocalAttendanceRecordsTableFilterComposer,
    $$LocalAttendanceRecordsTableOrderingComposer,
    $$LocalAttendanceRecordsTableAnnotationComposer,
    $$LocalAttendanceRecordsTableCreateCompanionBuilder,
    $$LocalAttendanceRecordsTableUpdateCompanionBuilder,
    (
      LocalAttendanceRecord,
      BaseReferences<_$AppDatabase, $LocalAttendanceRecordsTable,
          LocalAttendanceRecord>
    ),
    LocalAttendanceRecord,
    PrefetchHooks Function()> {
  $$LocalAttendanceRecordsTableTableManager(
      _$AppDatabase db, $LocalAttendanceRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalAttendanceRecordsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalAttendanceRecordsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalAttendanceRecordsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> sessionId = const Value.absent(),
            Value<String> studentId = const Value.absent(),
            Value<String> studentName = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> lateMinutes = const Value.absent(),
            Value<bool> isMakeupGuest = const Value.absent(),
            Value<DateTime> updatedAtUtc = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalAttendanceRecordsCompanion(
            id: id,
            sessionId: sessionId,
            studentId: studentId,
            studentName: studentName,
            status: status,
            lateMinutes: lateMinutes,
            isMakeupGuest: isMakeupGuest,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String sessionId,
            required String studentId,
            required String studentName,
            Value<String> status = const Value.absent(),
            Value<int> lateMinutes = const Value.absent(),
            Value<bool> isMakeupGuest = const Value.absent(),
            required DateTime updatedAtUtc,
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalAttendanceRecordsCompanion.insert(
            id: id,
            sessionId: sessionId,
            studentId: studentId,
            studentName: studentName,
            status: status,
            lateMinutes: lateMinutes,
            isMakeupGuest: isMakeupGuest,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalAttendanceRecordsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $LocalAttendanceRecordsTable,
        LocalAttendanceRecord,
        $$LocalAttendanceRecordsTableFilterComposer,
        $$LocalAttendanceRecordsTableOrderingComposer,
        $$LocalAttendanceRecordsTableAnnotationComposer,
        $$LocalAttendanceRecordsTableCreateCompanionBuilder,
        $$LocalAttendanceRecordsTableUpdateCompanionBuilder,
        (
          LocalAttendanceRecord,
          BaseReferences<_$AppDatabase, $LocalAttendanceRecordsTable,
              LocalAttendanceRecord>
        ),
        LocalAttendanceRecord,
        PrefetchHooks Function()>;
typedef $$LocalKeyValueCacheTableCreateCompanionBuilder
    = LocalKeyValueCacheCompanion Function({
  required String cacheKey,
  required String valueJson,
  required DateTime updatedAtUtc,
  Value<int> rowid,
});
typedef $$LocalKeyValueCacheTableUpdateCompanionBuilder
    = LocalKeyValueCacheCompanion Function({
  Value<String> cacheKey,
  Value<String> valueJson,
  Value<DateTime> updatedAtUtc,
  Value<int> rowid,
});

class $$LocalKeyValueCacheTableFilterComposer
    extends Composer<_$AppDatabase, $LocalKeyValueCacheTable> {
  $$LocalKeyValueCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
      column: $table.cacheKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get valueJson => $composableBuilder(
      column: $table.valueJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => ColumnFilters(column));
}

class $$LocalKeyValueCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalKeyValueCacheTable> {
  $$LocalKeyValueCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
      column: $table.cacheKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get valueJson => $composableBuilder(
      column: $table.valueJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc,
      builder: (column) => ColumnOrderings(column));
}

class $$LocalKeyValueCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalKeyValueCacheTable> {
  $$LocalKeyValueCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => column);
}

class $$LocalKeyValueCacheTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalKeyValueCacheTable,
    LocalKeyValueCacheData,
    $$LocalKeyValueCacheTableFilterComposer,
    $$LocalKeyValueCacheTableOrderingComposer,
    $$LocalKeyValueCacheTableAnnotationComposer,
    $$LocalKeyValueCacheTableCreateCompanionBuilder,
    $$LocalKeyValueCacheTableUpdateCompanionBuilder,
    (
      LocalKeyValueCacheData,
      BaseReferences<_$AppDatabase, $LocalKeyValueCacheTable,
          LocalKeyValueCacheData>
    ),
    LocalKeyValueCacheData,
    PrefetchHooks Function()> {
  $$LocalKeyValueCacheTableTableManager(
      _$AppDatabase db, $LocalKeyValueCacheTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalKeyValueCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalKeyValueCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalKeyValueCacheTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> cacheKey = const Value.absent(),
            Value<String> valueJson = const Value.absent(),
            Value<DateTime> updatedAtUtc = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalKeyValueCacheCompanion(
            cacheKey: cacheKey,
            valueJson: valueJson,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String cacheKey,
            required String valueJson,
            required DateTime updatedAtUtc,
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalKeyValueCacheCompanion.insert(
            cacheKey: cacheKey,
            valueJson: valueJson,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalKeyValueCacheTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LocalKeyValueCacheTable,
    LocalKeyValueCacheData,
    $$LocalKeyValueCacheTableFilterComposer,
    $$LocalKeyValueCacheTableOrderingComposer,
    $$LocalKeyValueCacheTableAnnotationComposer,
    $$LocalKeyValueCacheTableCreateCompanionBuilder,
    $$LocalKeyValueCacheTableUpdateCompanionBuilder,
    (
      LocalKeyValueCacheData,
      BaseReferences<_$AppDatabase, $LocalKeyValueCacheTable,
          LocalKeyValueCacheData>
    ),
    LocalKeyValueCacheData,
    PrefetchHooks Function()>;
typedef $$LocalUsersTableCreateCompanionBuilder = LocalUsersCompanion Function({
  required String userId,
  required String username,
  required String password,
  required String fullName,
  required String phoneNumber,
  Value<String> role,
  Value<String> capabilitiesJson,
  Value<bool> isInitialPassword,
  required DateTime createdAtUtc,
  required DateTime updatedAtUtc,
  Value<int> rowid,
});
typedef $$LocalUsersTableUpdateCompanionBuilder = LocalUsersCompanion Function({
  Value<String> userId,
  Value<String> username,
  Value<String> password,
  Value<String> fullName,
  Value<String> phoneNumber,
  Value<String> role,
  Value<String> capabilitiesJson,
  Value<bool> isInitialPassword,
  Value<DateTime> createdAtUtc,
  Value<DateTime> updatedAtUtc,
  Value<int> rowid,
});

class $$LocalUsersTableFilterComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get username => $composableBuilder(
      column: $table.username, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get password => $composableBuilder(
      column: $table.password, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phoneNumber => $composableBuilder(
      column: $table.phoneNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get capabilitiesJson => $composableBuilder(
      column: $table.capabilitiesJson,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isInitialPassword => $composableBuilder(
      column: $table.isInitialPassword,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => ColumnFilters(column));
}

class $$LocalUsersTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get username => $composableBuilder(
      column: $table.username, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get password => $composableBuilder(
      column: $table.password, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phoneNumber => $composableBuilder(
      column: $table.phoneNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get capabilitiesJson => $composableBuilder(
      column: $table.capabilitiesJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isInitialPassword => $composableBuilder(
      column: $table.isInitialPassword,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc,
      builder: (column) => ColumnOrderings(column));
}

class $$LocalUsersTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get password =>
      $composableBuilder(column: $table.password, builder: (column) => column);

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get phoneNumber => $composableBuilder(
      column: $table.phoneNumber, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get capabilitiesJson => $composableBuilder(
      column: $table.capabilitiesJson, builder: (column) => column);

  GeneratedColumn<bool> get isInitialPassword => $composableBuilder(
      column: $table.isInitialPassword, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => column);
}

class $$LocalUsersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalUsersTable,
    LocalUserData,
    $$LocalUsersTableFilterComposer,
    $$LocalUsersTableOrderingComposer,
    $$LocalUsersTableAnnotationComposer,
    $$LocalUsersTableCreateCompanionBuilder,
    $$LocalUsersTableUpdateCompanionBuilder,
    (
      LocalUserData,
      BaseReferences<_$AppDatabase, $LocalUsersTable, LocalUserData>
    ),
    LocalUserData,
    PrefetchHooks Function()> {
  $$LocalUsersTableTableManager(_$AppDatabase db, $LocalUsersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalUsersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalUsersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalUsersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> userId = const Value.absent(),
            Value<String> username = const Value.absent(),
            Value<String> password = const Value.absent(),
            Value<String> fullName = const Value.absent(),
            Value<String> phoneNumber = const Value.absent(),
            Value<String> role = const Value.absent(),
            Value<String> capabilitiesJson = const Value.absent(),
            Value<bool> isInitialPassword = const Value.absent(),
            Value<DateTime> createdAtUtc = const Value.absent(),
            Value<DateTime> updatedAtUtc = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalUsersCompanion(
            userId: userId,
            username: username,
            password: password,
            fullName: fullName,
            phoneNumber: phoneNumber,
            role: role,
            capabilitiesJson: capabilitiesJson,
            isInitialPassword: isInitialPassword,
            createdAtUtc: createdAtUtc,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String userId,
            required String username,
            required String password,
            required String fullName,
            required String phoneNumber,
            Value<String> role = const Value.absent(),
            Value<String> capabilitiesJson = const Value.absent(),
            Value<bool> isInitialPassword = const Value.absent(),
            required DateTime createdAtUtc,
            required DateTime updatedAtUtc,
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalUsersCompanion.insert(
            userId: userId,
            username: username,
            password: password,
            fullName: fullName,
            phoneNumber: phoneNumber,
            role: role,
            capabilitiesJson: capabilitiesJson,
            isInitialPassword: isInitialPassword,
            createdAtUtc: createdAtUtc,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalUsersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $LocalUsersTable,
    LocalUserData,
    $$LocalUsersTableFilterComposer,
    $$LocalUsersTableOrderingComposer,
    $$LocalUsersTableAnnotationComposer,
    $$LocalUsersTableCreateCompanionBuilder,
    $$LocalUsersTableUpdateCompanionBuilder,
    (
      LocalUserData,
      BaseReferences<_$AppDatabase, $LocalUsersTable, LocalUserData>
    ),
    LocalUserData,
    PrefetchHooks Function()>;
typedef $$LocalEquipmentAssetsTableCreateCompanionBuilder
    = LocalEquipmentAssetsCompanion Function({
  required String assetId,
  required String assetName,
  required String category,
  required String serialNumber,
  Value<String> condition,
  required String location,
  Value<String> status,
  Value<String?> currentBorrowerName,
  Value<String?> borrowedJalaliDate,
  Value<String?> dueJalaliDate,
  required DateTime createdAtUtc,
  required DateTime updatedAtUtc,
  Value<int> rowid,
});
typedef $$LocalEquipmentAssetsTableUpdateCompanionBuilder
    = LocalEquipmentAssetsCompanion Function({
  Value<String> assetId,
  Value<String> assetName,
  Value<String> category,
  Value<String> serialNumber,
  Value<String> condition,
  Value<String> location,
  Value<String> status,
  Value<String?> currentBorrowerName,
  Value<String?> borrowedJalaliDate,
  Value<String?> dueJalaliDate,
  Value<DateTime> createdAtUtc,
  Value<DateTime> updatedAtUtc,
  Value<int> rowid,
});

class $$LocalEquipmentAssetsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalEquipmentAssetsTable> {
  $$LocalEquipmentAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assetId => $composableBuilder(
      column: $table.assetId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get assetName => $composableBuilder(
      column: $table.assetName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get serialNumber => $composableBuilder(
      column: $table.serialNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get condition => $composableBuilder(
      column: $table.condition, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get location => $composableBuilder(
      column: $table.location, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get currentBorrowerName => $composableBuilder(
      column: $table.currentBorrowerName,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get borrowedJalaliDate => $composableBuilder(
      column: $table.borrowedJalaliDate,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dueJalaliDate => $composableBuilder(
      column: $table.dueJalaliDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => ColumnFilters(column));
}

class $$LocalEquipmentAssetsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalEquipmentAssetsTable> {
  $$LocalEquipmentAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assetId => $composableBuilder(
      column: $table.assetId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get assetName => $composableBuilder(
      column: $table.assetName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get serialNumber => $composableBuilder(
      column: $table.serialNumber,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get condition => $composableBuilder(
      column: $table.condition, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get location => $composableBuilder(
      column: $table.location, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get currentBorrowerName => $composableBuilder(
      column: $table.currentBorrowerName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get borrowedJalaliDate => $composableBuilder(
      column: $table.borrowedJalaliDate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dueJalaliDate => $composableBuilder(
      column: $table.dueJalaliDate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc,
      builder: (column) => ColumnOrderings(column));
}

class $$LocalEquipmentAssetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalEquipmentAssetsTable> {
  $$LocalEquipmentAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assetId =>
      $composableBuilder(column: $table.assetId, builder: (column) => column);

  GeneratedColumn<String> get assetName =>
      $composableBuilder(column: $table.assetName, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get serialNumber => $composableBuilder(
      column: $table.serialNumber, builder: (column) => column);

  GeneratedColumn<String> get condition =>
      $composableBuilder(column: $table.condition, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get currentBorrowerName => $composableBuilder(
      column: $table.currentBorrowerName, builder: (column) => column);

  GeneratedColumn<String> get borrowedJalaliDate => $composableBuilder(
      column: $table.borrowedJalaliDate, builder: (column) => column);

  GeneratedColumn<String> get dueJalaliDate => $composableBuilder(
      column: $table.dueJalaliDate, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAtUtc => $composableBuilder(
      column: $table.createdAtUtc, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAtUtc => $composableBuilder(
      column: $table.updatedAtUtc, builder: (column) => column);
}

class $$LocalEquipmentAssetsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $LocalEquipmentAssetsTable,
    LocalEquipmentAssetData,
    $$LocalEquipmentAssetsTableFilterComposer,
    $$LocalEquipmentAssetsTableOrderingComposer,
    $$LocalEquipmentAssetsTableAnnotationComposer,
    $$LocalEquipmentAssetsTableCreateCompanionBuilder,
    $$LocalEquipmentAssetsTableUpdateCompanionBuilder,
    (
      LocalEquipmentAssetData,
      BaseReferences<_$AppDatabase, $LocalEquipmentAssetsTable,
          LocalEquipmentAssetData>
    ),
    LocalEquipmentAssetData,
    PrefetchHooks Function()> {
  $$LocalEquipmentAssetsTableTableManager(
      _$AppDatabase db, $LocalEquipmentAssetsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalEquipmentAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalEquipmentAssetsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalEquipmentAssetsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> assetId = const Value.absent(),
            Value<String> assetName = const Value.absent(),
            Value<String> category = const Value.absent(),
            Value<String> serialNumber = const Value.absent(),
            Value<String> condition = const Value.absent(),
            Value<String> location = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> currentBorrowerName = const Value.absent(),
            Value<String?> borrowedJalaliDate = const Value.absent(),
            Value<String?> dueJalaliDate = const Value.absent(),
            Value<DateTime> createdAtUtc = const Value.absent(),
            Value<DateTime> updatedAtUtc = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalEquipmentAssetsCompanion(
            assetId: assetId,
            assetName: assetName,
            category: category,
            serialNumber: serialNumber,
            condition: condition,
            location: location,
            status: status,
            currentBorrowerName: currentBorrowerName,
            borrowedJalaliDate: borrowedJalaliDate,
            dueJalaliDate: dueJalaliDate,
            createdAtUtc: createdAtUtc,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String assetId,
            required String assetName,
            required String category,
            required String serialNumber,
            Value<String> condition = const Value.absent(),
            required String location,
            Value<String> status = const Value.absent(),
            Value<String?> currentBorrowerName = const Value.absent(),
            Value<String?> borrowedJalaliDate = const Value.absent(),
            Value<String?> dueJalaliDate = const Value.absent(),
            required DateTime createdAtUtc,
            required DateTime updatedAtUtc,
            Value<int> rowid = const Value.absent(),
          }) =>
              LocalEquipmentAssetsCompanion.insert(
            assetId: assetId,
            assetName: assetName,
            category: category,
            serialNumber: serialNumber,
            condition: condition,
            location: location,
            status: status,
            currentBorrowerName: currentBorrowerName,
            borrowedJalaliDate: borrowedJalaliDate,
            dueJalaliDate: dueJalaliDate,
            createdAtUtc: createdAtUtc,
            updatedAtUtc: updatedAtUtc,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$LocalEquipmentAssetsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $LocalEquipmentAssetsTable,
        LocalEquipmentAssetData,
        $$LocalEquipmentAssetsTableFilterComposer,
        $$LocalEquipmentAssetsTableOrderingComposer,
        $$LocalEquipmentAssetsTableAnnotationComposer,
        $$LocalEquipmentAssetsTableCreateCompanionBuilder,
        $$LocalEquipmentAssetsTableUpdateCompanionBuilder,
        (
          LocalEquipmentAssetData,
          BaseReferences<_$AppDatabase, $LocalEquipmentAssetsTable,
              LocalEquipmentAssetData>
        ),
        LocalEquipmentAssetData,
        PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalSyncOutboxTableTableManager get localSyncOutbox =>
      $$LocalSyncOutboxTableTableManager(_db, _db.localSyncOutbox);
  $$LocalClassSessionsTableTableManager get localClassSessions =>
      $$LocalClassSessionsTableTableManager(_db, _db.localClassSessions);
  $$LocalAttendanceRecordsTableTableManager get localAttendanceRecords =>
      $$LocalAttendanceRecordsTableTableManager(
          _db, _db.localAttendanceRecords);
  $$LocalKeyValueCacheTableTableManager get localKeyValueCache =>
      $$LocalKeyValueCacheTableTableManager(_db, _db.localKeyValueCache);
  $$LocalUsersTableTableManager get localUsers =>
      $$LocalUsersTableTableManager(_db, _db.localUsers);
  $$LocalEquipmentAssetsTableTableManager get localEquipmentAssets =>
      $$LocalEquipmentAssetsTableTableManager(_db, _db.localEquipmentAssets);
}
