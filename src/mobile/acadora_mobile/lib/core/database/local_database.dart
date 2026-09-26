import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_database.dart';
import '../sync/sync_ownership.dart';

final localDatabaseProvider = Provider<LocalAppDatabase>((ref) {
  final appDb = ref.watch(appDatabaseProvider);
  return LocalAppDatabase(appDb);
});

/// وضعیت همگام‌سازی دستورات آفلاین محلی (Drift / SQLite Model)
enum LocalSyncStatus {
  pending,
  synced,
  conflict,
  failed,
}

/// مدل داده محلی برای دستورات همگام‌سازی Outbox (Local Sync Command)
class LocalSyncCommand {
  final String commandId;
  final String commandType;
  final String aggregateId;
  final Map<String, dynamic> payload;
  final DateTime createdAtUtc;
  LocalSyncStatus status;
  int attemptsCount;
  String? errorMessage;

  LocalSyncCommand({
    required this.commandId,
    required this.commandType,
    required this.aggregateId,
    required this.payload,
    required this.createdAtUtc,
    this.status = LocalSyncStatus.pending,
    this.attemptsCount = 0,
    this.errorMessage,
  });

  /// Phase 2: user who recorded the command (local bookkeeping only — never sent as authority).
  String? get ownerUserId => payload[SyncOwnership.ownerPayloadKey] as String?;

  Map<String, dynamic> toServerEnvelope(String deviceId) => {
        'commandId': commandId,
        'commandType': commandType,
        'aggregateId': aggregateId,
        'payloadJson': jsonEncode(Map<String, dynamic>.from(payload)
          ..remove(SyncOwnership.ownerPayloadKey)),
        'clientCreatedAtUtc': createdAtUtc.toIso8601String(),
        'deviceId': deviceId,
        'baseVersion': 1,
        'attemptsCount': attemptsCount,
      };

  Map<String, dynamic> toJson() => {
        'commandId': commandId,
        'commandType': commandType,
        'aggregateId': aggregateId,
        'payload': payload,
        'createdAtUtc': createdAtUtc.toIso8601String(),
        'status': status.name,
        'attemptsCount': attemptsCount,
        'errorMessage': errorMessage,
      };

  factory LocalSyncCommand.fromJson(Map<String, dynamic> json) => LocalSyncCommand(
        commandId: json['commandId'] as String,
        commandType: json['commandType'] as String,
        aggregateId: json['aggregateId'] as String,
        payload: json['payload'] is Map<String, dynamic>
            ? json['payload'] as Map<String, dynamic>
            : (json['payload'] is String ? jsonDecode(json['payload'] as String) : {}),
        createdAtUtc: DateTime.parse(json['createdAtUtc'] as String),
        status: LocalSyncStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => LocalSyncStatus.pending,
        ),
        attemptsCount: json['attemptsCount'] as int? ?? 0,
        errorMessage: json['errorMessage'] as String?,
      );
}

/// دیتابیس محلی مبتنی بر Drift SQLite برای ذخیره‌سازی ماندگار،
/// صف Outbox و کش جلسات کلاسی و حضور و غیاب.
class LocalAppDatabase {
  static LocalAppDatabase? _instance;
  factory LocalAppDatabase([AppDatabase? driftDb]) {
    if (driftDb != null) {
      _instance = LocalAppDatabase._internal(driftDb);
      return _instance!;
    }
    return _instance ??= LocalAppDatabase._internal(AppDatabase());
  }
  LocalAppDatabase._internal(this._driftDb);

  @visibleForTesting
  static void resetInstanceForTesting() {
    _instance = null;
  }

  final AppDatabase _driftDb;
  AppDatabase get driftDb => _driftDb;

  // ─── Outbox Operations (Direct SQLite via Drift) ─────────────────────────
  Future<void> enqueueCommand(LocalSyncCommand command) async {
    await _driftDb.enqueueOutboxCommand(
      commandId: command.commandId,
      commandType: commandTypeToString(command.commandType),
      aggregateId: command.aggregateId,
      payload: command.payload,
      createdAtUtc: command.createdAtUtc,
    );
    debugPrint('Drift SQLite: Enqueued command ${command.commandType} (${command.commandId})');
  }

  Future<List<LocalSyncCommand>> getPendingCommands() async {
    final rows = await _driftDb.getPendingCommands();
    return rows.map((r) => LocalSyncCommand(
          commandId: r.commandId,
          commandType: r.commandType,
          aggregateId: r.aggregateId,
          payload: jsonDecode(r.payloadJson) as Map<String, dynamic>,
          createdAtUtc: r.createdAtUtc,
          status: LocalSyncStatus.values.firstWhere(
            (e) => e.name == r.status,
            orElse: () => LocalSyncStatus.pending,
          ),
          attemptsCount: r.attemptsCount,
          errorMessage: r.errorMessage,
        )).toList();
  }

  Future<void> markCommandSynced(String commandId) async {
    await _driftDb.markCommandSynced(commandId);
  }

  Future<void> markCommandConflict(String commandId, String error) async {
    await _driftDb.markCommandConflict(commandId, error);
  }

  Future<void> markCommandFailed(String commandId, String error) async {
    await _driftDb.markCommandFailed(commandId, error);
  }

  // ─── Session Cache Operations (persisted via Drift SQLite key-value table) ─
  Future<void> cacheSessions(String key, dynamic data) async {
    await _driftDb.setCacheValue('session:$key', jsonEncode(data), DateTime.now().toUtc());
  }

  Future<dynamic> getCachedSessions(String key) async {
    final json = await _driftDb.getCacheValue('session:$key');
    return json == null ? null : jsonDecode(json);
  }

  // ─── Attendance Records Cache (persisted via Drift SQLite key-value table) ─
  Future<void> cacheAttendance(String sessionId, dynamic attendance) async {
    await _driftDb.setCacheValue('attendance:$sessionId', jsonEncode(attendance), DateTime.now().toUtc());
  }

  Future<dynamic> getCachedAttendance(String sessionId) async {
    final json = await _driftDb.getCacheValue('attendance:$sessionId');
    return json == null ? null : jsonDecode(json);
  }

  Future<void> clearAll() async {
    await _driftDb.clearAll();
  }

  /// Phase 2 (§30): per-user caches (today's sessions, attendance drafts, sync-pull data and cursor) are cleared
  /// when the signed-in user changes. The outbox is kept: its commands are owner-tagged and only replayed for
  /// their owner (see OfflineSyncEngine.pushPendingCommands).
  Future<void> clearUserScopedCache() async {
    await _driftDb.clearUserScopedCache();
  }

  // ─── Sync Cursor (persisted so pull resumes from the last delta, not from zero) ─
  Future<int?> getSyncCursor() async {
    final json = await _driftDb.getCacheValue('sync_cursor');
    return json == null ? null : int.tryParse(json);
  }

  Future<void> setSyncCursor(int cursor) async {
    await _driftDb.setCacheValue('sync_cursor', cursor.toString(), DateTime.now().toUtc());
  }

  // ─── User Authentication & Management Operations ────────────────────────
  Future<void> seedInitialUsersIfNeeded() async {
    await _driftDb.seedInitialUsersIfNeeded();
  }

  Future<LocalUserData?> getUserByUsername(String username) async {
    return _driftDb.getUserByUsername(username);
  }

  Future<LocalUserData?> getUserById(String userId) async {
    return _driftDb.getUserById(userId);
  }

  Future<List<LocalUserData>> getAllUsers({String? role}) async {
    return _driftDb.getAllUsers(role: role);
  }

  Future<void> upsertUser(LocalUsersCompanion user) async {
    await _driftDb.upsertUser(user);
  }

  Future<bool> updateUserPassword(String userId, String newPassword, {bool isInitial = false}) async {
    return _driftDb.updateUserPassword(userId, newPassword, isInitial: isInitial);
  }

  Future<bool> resetUserPassword(String userId, String newInitialPassword) async {
    return _driftDb.resetUserPassword(userId, newInitialPassword);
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
    return _driftDb.updateUser(
      userId: userId,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
      username: username,
      capabilitiesJson: capabilitiesJson,
      updatedAtUtc: updatedAtUtc,
    );
  }

  Future<bool> isUserInUse(String userId) async {
    return _driftDb.isUserInUse(userId);
  }

  Future<bool> deleteUser(String userId) async {
    return _driftDb.deleteUser(userId);
  }

  // ─── Equipment Operations ────────────────────────────────────────────────
  Future<List<LocalEquipmentAssetData>> getAllEquipment() async {
    return _driftDb.getAllEquipment();
  }

  Future<void> upsertEquipment(LocalEquipmentAssetsCompanion asset) async {
    await _driftDb.upsertEquipment(asset);
  }

  Future<bool> deleteEquipment(String assetId) async {
    return _driftDb.deleteEquipment(assetId);
  }

  Future<bool> isEquipmentInUse(String assetId) async {
    return _driftDb.isEquipmentInUse(assetId);
  }

  static String commandTypeToString(dynamic type) => type.toString();
}
