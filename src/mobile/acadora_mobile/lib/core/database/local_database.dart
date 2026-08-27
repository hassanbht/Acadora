import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final localDatabaseProvider = Provider<LocalAppDatabase>((ref) {
  return LocalAppDatabase();
});

/// وضعیت همگام‌سازی دستورات آفلاین محلی (Drift / Local DB Model)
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
        payload: json['payload'] as Map<String, dynamic>,
        createdAtUtc: DateTime.parse(json['createdAtUtc'] as String),
        status: LocalSyncStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => LocalSyncStatus.pending,
        ),
        attemptsCount: json['attemptsCount'] as int? ?? 0,
        errorMessage: json['errorMessage'] as String?,
      );
}

/// دیتابیس محلی سبک و امن بر پایه اصول Drift برای ذخیره‌سازی آفلاین،
/// صف Outbox و کش جلسات کلاسی و حضور و غیاب.
class LocalAppDatabase {
  static final LocalAppDatabase _instance = LocalAppDatabase._internal();
  factory LocalAppDatabase() => _instance;
  LocalAppDatabase._internal();

  final List<LocalSyncCommand> _outboxCommands = [];
  final Map<String, dynamic> _sessionStore = {};
  final Map<String, dynamic> _attendanceStore = {};

  // ─── Outbox Operations ───────────────────────────────────────────────────
  Future<void> enqueueCommand(LocalSyncCommand command) async {
    _outboxCommands.removeWhere((c) => c.commandId == command.commandId);
    _outboxCommands.add(command);
    debugPrint('LocalDatabase: Enqueued command ${command.commandType} (${command.commandId})');
  }

  Future<List<LocalSyncCommand>> getPendingCommands() async {
    return _outboxCommands.where((c) => c.status == LocalSyncStatus.pending).toList();
  }

  Future<void> markCommandSynced(String commandId) async {
    final cmd = _outboxCommands.firstWhere((c) => c.commandId == commandId);
    cmd.status = LocalSyncStatus.synced;
  }

  Future<void> markCommandConflict(String commandId, String error) async {
    final cmd = _outboxCommands.firstWhere((c) => c.commandId == commandId);
    cmd.status = LocalSyncStatus.conflict;
    cmd.errorMessage = error;
  }

  Future<void> markCommandFailed(String commandId, String error) async {
    final cmd = _outboxCommands.firstWhere((c) => c.commandId == commandId);
    cmd.status = LocalSyncStatus.failed;
    cmd.attemptsCount++;
    cmd.errorMessage = error;
  }

  // ─── Session Cache Operations ────────────────────────────────────────────
  Future<void> cacheSessions(String key, dynamic data) async {
    _sessionStore[key] = data;
  }

  Future<dynamic> getCachedSessions(String key) async {
    return _sessionStore[key];
  }

  // ─── Attendance Records Cache ────────────────────────────────────────────
  Future<void> cacheAttendance(String sessionId, dynamic attendance) async {
    _attendanceStore[sessionId] = attendance;
  }

  Future<dynamic> getCachedAttendance(String sessionId) async {
    return _attendanceStore[sessionId];
  }

  Future<void> clearAll() async {
    _outboxCommands.clear();
    _sessionStore.clear();
    _attendanceStore.clear();
  }
}
