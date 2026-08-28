import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// جدول کش عمومی کلید-مقدار برای جلسات/حضور دریافتی از سرور (کش ۷ روز آینده / ۳۰ روز گذشته - P1-035)
class LocalKeyValueCache extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get valueJson => text()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

/// جدول دستورات صف Outbox محلی بر پایه SQLite (Drift)
class LocalSyncOutbox extends Table {
  TextColumn get commandId => text()();
  TextColumn get commandType => text()();
  TextColumn get aggregateId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAtUtc => dateTime()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get attemptsCount => integer().withDefault(const Constant(0))();
  TextColumn get errorMessage => text().nullable()();

  @override
  Set<Column> get primaryKey => {commandId};
}

/// جدول کش جلسات کلاسی بر پایه SQLite (Drift)
class LocalClassSessions extends Table {
  TextColumn get sessionId => text()();
  TextColumn get courseTitle => text()();
  TextColumn get roomName => text()();
  TextColumn get timeString => text()();
  IntColumn get sessionNumber => integer().withDefault(const Constant(1))();
  IntColumn get totalSessions => integer().withDefault(const Constant(10))();
  BoolColumn get isFinalized => boolean().withDefault(const Constant(false))();
  BoolColumn get isConfirmed => boolean().withDefault(const Constant(false))();
  TextColumn get rawDataJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {sessionId};
}

/// جدول رکوردهای حضور و غیاب محلی بر پایه SQLite (Drift)
class LocalAttendanceRecords extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  TextColumn get studentId => text()();
  TextColumn get studentName => text()();
  TextColumn get status => text().withDefault(const Constant('present'))();
  IntColumn get lateMinutes => integer().withDefault(const Constant(0))();
  BoolColumn get isMakeupGuest => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [LocalSyncOutbox, LocalClassSessions, LocalAttendanceRecords, LocalKeyValueCache])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  // پایگاه‌داده روی دیسک ذخیره می‌شود تا صف Outbox و کش محلی پس از بسته شدن اپ باقی بمانند (P0-049)
  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'acadora_local.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }

  // ─── Outbox Operations ───────────────────────────────────────────────────
  Future<void> enqueueOutboxCommand({
    required String commandId,
    required String commandType,
    required String aggregateId,
    required Map<String, dynamic> payload,
    required DateTime createdAtUtc,
  }) async {
    await into(localSyncOutbox).insertOnConflictUpdate(
      LocalSyncOutboxCompanion.insert(
        commandId: commandId,
        commandType: commandType,
        aggregateId: aggregateId,
        payloadJson: jsonEncode(payload),
        createdAtUtc: createdAtUtc,
        status: const Value('pending'),
        attemptsCount: const Value(0),
      ),
    );
  }

  Future<List<LocalSyncOutboxData>> getPendingCommands() async {
    return (select(localSyncOutbox)..where((tbl) => tbl.status.equals('pending'))).get();
  }

  Future<void> markCommandSynced(String commandId) async {
    await (update(localSyncOutbox)..where((tbl) => tbl.commandId.equals(commandId))).write(
      const LocalSyncOutboxCompanion(
        status: Value('synced'),
      ),
    );
  }

  Future<void> markCommandConflict(String commandId, String error) async {
    await (update(localSyncOutbox)..where((tbl) => tbl.commandId.equals(commandId))).write(
      LocalSyncOutboxCompanion(
        status: const Value('conflict'),
        errorMessage: Value(error),
      ),
    );
  }

  Future<void> markCommandFailed(String commandId, String error) async {
    final cmd = await (select(localSyncOutbox)..where((tbl) => tbl.commandId.equals(commandId))).getSingleOrNull();
    final newAttempts = (cmd?.attemptsCount ?? 0) + 1;

    await (update(localSyncOutbox)..where((tbl) => tbl.commandId.equals(commandId))).write(
      LocalSyncOutboxCompanion(
        status: const Value('failed'),
        attemptsCount: Value(newAttempts),
        errorMessage: Value(error),
      ),
    );
  }

  // ─── Session Cache Operations ────────────────────────────────────────────
  Future<void> cacheSession(LocalClassSessionsCompanion session) async {
    await into(localClassSessions).insertOnConflictUpdate(session);
  }

  Future<LocalClassSession?> getCachedSession(String sessionId) async {
    return (select(localClassSessions)..where((tbl) => tbl.sessionId.equals(sessionId))).getSingleOrNull();
  }

  Future<List<LocalClassSession>> getAllCachedSessions() async {
    return select(localClassSessions).get();
  }

  // ─── Attendance Cache Operations ─────────────────────────────────────────
  Future<void> cacheAttendanceRecord(LocalAttendanceRecordsCompanion record) async {
    await into(localAttendanceRecords).insertOnConflictUpdate(record);
  }

  Future<List<LocalAttendanceRecord>> getAttendanceForSession(String sessionId) async {
    return (select(localAttendanceRecords)..where((tbl) => tbl.sessionId.equals(sessionId))).get();
  }

  // ─── Generic Key-Value Cache (today's sessions, per-entity sync-pull data) ──
  Future<void> setCacheValue(String key, String valueJson, DateTime updatedAtUtc) async {
    await into(localKeyValueCache).insertOnConflictUpdate(
      LocalKeyValueCacheCompanion.insert(
        cacheKey: key,
        valueJson: valueJson,
        updatedAtUtc: updatedAtUtc,
      ),
    );
  }

  Future<String?> getCacheValue(String key) async {
    final row = await (select(localKeyValueCache)..where((tbl) => tbl.cacheKey.equals(key))).getSingleOrNull();
    return row?.valueJson;
  }

  Future<void> clearAll() async {
    await delete(localSyncOutbox).go();
    await delete(localClassSessions).go();
    await delete(localAttendanceRecords).go();
    await delete(localKeyValueCache).go();
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});
