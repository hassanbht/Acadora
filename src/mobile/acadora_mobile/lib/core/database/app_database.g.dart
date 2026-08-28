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
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        localSyncOutbox,
        localClassSessions,
        localAttendanceRecords,
        localKeyValueCache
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
}
