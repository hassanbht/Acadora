import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../jalali_utils.dart';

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

/// جدول کاربران محلی و اطلاعات احراز هویت (Drift SQLite)
@DataClassName('LocalUserData')
class LocalUsers extends Table {
  TextColumn get userId => text()();
  TextColumn get username => text()();
  TextColumn get password => text()();
  TextColumn get fullName => text()();
  TextColumn get phoneNumber => text()();
  TextColumn get role => text().withDefault(const Constant('student'))();
  TextColumn get capabilitiesJson => text().withDefault(const Constant('[]'))();
  BoolColumn get isInitialPassword => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAtUtc => dateTime()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column> get primaryKey => {userId};

  @override
  List<Set<Column>> get uniqueKeys => [{username}];
}

@DriftDatabase(tables: [LocalSyncOutbox, LocalClassSessions, LocalAttendanceRecords, LocalKeyValueCache, LocalUsers])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'acadora_local'));

  @override
  int get schemaVersion => 1;

  // ─── User Management & Authentication DAO ──────────────────────────────────
  Future<void> seedInitialUsersIfNeeded() async {
    final count = await select(localUsers).get();
    if (count.isNotEmpty) return;

    final now = DateTime.now().toUtc();

    final initialUsers = [
      LocalUsersCompanion.insert(
        userId: 'usr-admin-01',
        username: 'admin',
        password: 'admin',
        fullName: 'مدیر کل سامانه (Admin)',
        phoneNumber: '09120000000',
        role: const Value('admin'),
        capabilitiesJson: Value(jsonEncode([
          'academy.manage',
          'report.view',
          'finance.view',
          'finance.collect',
          'student.manage',
          'teacher.manage',
          'course.manage',
          'attendance.mark',
          'attendance.finalize',
          'kiosk.access',
          'kiosk.checkin',
        ])),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
      LocalUsersCompanion.insert(
        userId: 'usr-teacher-01',
        username: 'teacher',
        password: '123456',
        fullName: 'استاد علیرضا کاظمی',
        phoneNumber: '09121112233',
        role: const Value('teacher'),
        capabilitiesJson: Value(jsonEncode([
          'attendance.mark',
          'attendance.finalize',
          'course.manage',
        ])),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
      LocalUsersCompanion.insert(
        userId: 'usr-staff-01',
        username: 'staff',
        password: '123456',
        fullName: 'سارا رضایی (مسئول پذیرش)',
        phoneNumber: '09123334455',
        role: const Value('staff'),
        capabilitiesJson: Value(jsonEncode([
          'finance.collect',
          'student.manage',
          'finance.view',
        ])),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
      LocalUsersCompanion.insert(
        userId: 'usr-parent-01',
        username: 'parent',
        password: '123456',
        fullName: 'محسن کاظمی (ولی هنرجو)',
        phoneNumber: '09125556677',
        role: const Value('parent'),
        capabilitiesJson: Value(jsonEncode([])),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
      LocalUsersCompanion.insert(
        userId: 'usr-student-01',
        username: 'student',
        password: '123456',
        fullName: 'آوا کاظمی (هنرجوی نقاشی)',
        phoneNumber: '09127778899',
        role: const Value('student'),
        capabilitiesJson: Value(jsonEncode([])),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    ];

    for (final user in initialUsers) {
      await into(localUsers).insertOnConflictUpdate(user);
    }
  }

  Future<LocalUserData?> getUserByUsername(String username) async {
    await seedInitialUsersIfNeeded();
    final normalized = JalaliUtils.toEnglishDigits(username.trim().toLowerCase());
    return (select(localUsers)
          ..where((tbl) => tbl.username.equals(normalized) | tbl.phoneNumber.equals(normalized)))
        .getSingleOrNull();
  }

  Future<LocalUserData?> getUserById(String userId) async {
    return (select(localUsers)..where((tbl) => tbl.userId.equals(userId))).getSingleOrNull();
  }

  Future<List<LocalUserData>> getAllUsers({String? role}) async {
    await seedInitialUsersIfNeeded();
    if (role != null && role.isNotEmpty && role != 'all') {
      return (select(localUsers)
            ..where((tbl) => tbl.role.equals(role))
            ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAtUtc)]))
          .get();
    }
    return (select(localUsers)..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAtUtc)])).get();
  }

  Future<void> upsertUser(LocalUsersCompanion user) async {
    await into(localUsers).insertOnConflictUpdate(user);
  }

  Future<bool> updateUserPassword(String userId, String newPassword, {bool isInitial = false}) async {
    final rowsAffected = await (update(localUsers)..where((tbl) => tbl.userId.equals(userId))).write(
      LocalUsersCompanion(
        password: Value(newPassword),
        isInitialPassword: Value(isInitial),
        updatedAtUtc: Value(DateTime.now().toUtc()),
      ),
    );
    return rowsAffected > 0;
  }

  Future<bool> resetUserPassword(String userId, String newInitialPassword) async {
    return updateUserPassword(userId, newInitialPassword, isInitial: true);
  }

  Future<bool> updateUser({
    required String userId,
    required String fullName,
    required String phoneNumber,
    required String role,
    required String username,
    required String capabilitiesJson,
    required DateTime updatedAtUtc,
  }) async {
    final rowsAffected = await (update(localUsers)..where((tbl) => tbl.userId.equals(userId))).write(
      LocalUsersCompanion(
        fullName: Value(fullName),
        phoneNumber: Value(phoneNumber),
        role: Value(role),
        username: Value(username),
        capabilitiesJson: Value(capabilitiesJson),
        updatedAtUtc: Value(updatedAtUtc),
      ),
    );
    return rowsAffected > 0;
  }

  Future<bool> isUserInUse(String userId) async {
    // 1. Check attendance records for student
    final attendance = await (select(localAttendanceRecords)..where((tbl) => tbl.studentId.equals(userId))).get();
    if (attendance.isNotEmpty) return true;

    // 2. Protect initial system seed users
    if (userId == 'usr-admin-01' || userId == 'usr-teacher-01' || userId == 'usr-staff-01') {
      return true;
    }

    // 3. Check outbox commands referencing this user
    final outbox = await (select(localSyncOutbox)..where((tbl) => tbl.aggregateId.equals(userId))).get();
    if (outbox.isNotEmpty) return true;

    return false;
  }

  Future<bool> deleteUser(String userId) async {
    final rowsAffected = await (delete(localUsers)..where((tbl) => tbl.userId.equals(userId))).go();
    return rowsAffected > 0;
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
