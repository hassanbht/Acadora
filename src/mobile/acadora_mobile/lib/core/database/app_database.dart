import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Phase 6: legacy table — no longer read or written (kept only to avoid a schema migration).
/// Rows from older builds (which held plaintext passwords) are purged on open.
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

/// جدول اموال و تجهیزات کارگاهی در دیتابیس محلی (Drift SQLite)
@DataClassName('LocalEquipmentAssetData')
class LocalEquipmentAssets extends Table {
  TextColumn get assetId => text()();
  TextColumn get assetName => text()();
  TextColumn get category => text()();
  TextColumn get serialNumber => text()();
  TextColumn get condition => text().withDefault(const Constant('عالی'))();
  TextColumn get location => text()();
  TextColumn get status => text().withDefault(const Constant('available'))();
  TextColumn get currentBorrowerName => text().nullable()();
  TextColumn get borrowedJalaliDate => text().nullable()();
  TextColumn get dueJalaliDate => text().nullable()();
  DateTimeColumn get createdAtUtc => dateTime()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column> get primaryKey => {assetId};
}

@DriftDatabase(tables: [LocalSyncOutbox, LocalClassSessions, LocalAttendanceRecords, LocalKeyValueCache, LocalUsers, LocalEquipmentAssets])
class AppDatabase extends _$AppDatabase {
  static AppDatabase? _instance;

  factory AppDatabase([QueryExecutor? executor]) {
    if (executor != null) {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      return AppDatabase._internal(executor);
    }
    return _instance ??= AppDatabase._internal(_openConnection());
  }

  AppDatabase._internal(super.executor);

  @visibleForTesting
  static void resetInstanceForTesting() {
    _instance = null;
  }

  @override
  Future<void> close() async {
    if (identical(this, _instance)) {
      _instance = null;
    }
    await super.close();
  }

  static QueryExecutor _openConnection() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return driftDatabase(
      name: 'acadora_local',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(localEquipmentAssets);
          }
        },
        beforeOpen: (details) async {
          final m = createMigrator();
          try {
            await m.createTable(localEquipmentAssets);
          } catch (_) {
            // Table already exists or created by migrator
          }
          // Phase 6 (security): wipe credentials that older builds stored in plaintext.
          try {
            await delete(localUsers).go();
          } catch (_) {
            // Table may not exist on a brand-new database; nothing to purge.
          }
        },
      );

  // ─── Equipment Assets DAO ──────────────────────────────────────────────────
  Future<void> seedInitialEquipmentIfNeeded() async {
    // Database starts clean; user defines all equipment assets initially.
  }

  Future<List<LocalEquipmentAssetData>> getAllEquipment() async {
    await seedInitialEquipmentIfNeeded();
    return (select(localEquipmentAssets)..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAtUtc)])).get();
  }

  Future<void> upsertEquipment(LocalEquipmentAssetsCompanion asset) async {
    await into(localEquipmentAssets).insertOnConflictUpdate(asset);
  }

  Future<bool> deleteEquipment(String assetId) async {
    final rowsAffected = await (delete(localEquipmentAssets)..where((tbl) => tbl.assetId.equals(assetId))).go();
    return rowsAffected > 0;
  }

  Future<bool> isEquipmentInUse(String assetId) async {
    final asset = await (select(localEquipmentAssets)..where((tbl) => tbl.assetId.equals(assetId))).getSingleOrNull();
    if (asset == null) return false;
    return asset.status == 'loaned';
  }

  // Phase 6 (security): the local user DAO (seeded admin/admin account, plaintext passwords, offline
  // login lookups) was removed. The LocalUsers table definition is kept only to avoid a schema migration;
  // it is never written to, and any rows left by older builds are purged in `beforeOpen`.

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

  /// Phase 2 (§30): everything cached for the signed-in user, but NOT the owner-tagged outbox.
  Future<void> clearUserScopedCache() async {
    await delete(localClassSessions).go();
    await delete(localAttendanceRecords).go();
    await delete(localKeyValueCache).go();
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});
