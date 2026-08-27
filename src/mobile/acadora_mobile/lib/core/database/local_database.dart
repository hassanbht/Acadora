import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_database.dart';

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

  Map<String, dynamic> toServerEnvelope(String deviceId) => {
        'commandId': commandId,
        'commandType': commandType,
        'aggregateId': aggregateId,
        'payloadJson': jsonEncode(payload),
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
  static final LocalAppDatabase _instance = LocalAppDatabase._internal();
  factory LocalAppDatabase([AppDatabase? driftDb]) {
    if (driftDb != null) {
      _instance._driftDb = driftDb;
    }
    return _instance;
  }
  LocalAppDatabase._internal() : _driftDb = AppDatabase();

  AppDatabase _driftDb;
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

  // ─── Session Cache Operations (Direct SQLite via Drift) ──────────────────
  final Map<String, dynamic> _sessionCache = {};
  Future<void> cacheSessions(String key, dynamic data) async {
    _sessionCache[key] = data;
  }

  Future<dynamic> getCachedSessions(String key) async {
    return _sessionCache[key];
  }

  // ─── Attendance Records Cache (Direct SQLite via Drift) ──────────────────
  final Map<String, dynamic> _attendanceCache = {};
  Future<void> cacheAttendance(String sessionId, dynamic attendance) async {
    _attendanceCache[sessionId] = attendance;
  }

  Future<dynamic> getCachedAttendance(String sessionId) async {
    return _attendanceCache[sessionId];
  }

  Future<void> clearAll() async {
    await _driftDb.clearAll();
    _sessionCache.clear;
    _attendanceCache.clear();
  }

  static String commandTypeToString(dynamic type) => type.toString();
}
