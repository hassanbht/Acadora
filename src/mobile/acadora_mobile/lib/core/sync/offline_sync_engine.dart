import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/local_database.dart';
import '../device/device_identity.dart';
import '../network/api_client.dart';
import '../result.dart';
import 'sync_ownership.dart';

final offlineSyncEngineProvider = Provider<OfflineSyncEngine>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final database = ref.watch(localDatabaseProvider);
  return OfflineSyncEngine(apiClient, database);
});

class OfflineSyncResult {
  final int totalCommands;
  final int appliedCount;
  final int duplicateCount;
  final int conflictCount;
  final int rejectedCount;
  final bool isSuccess;

  const OfflineSyncResult({
    required this.totalCommands,
    required this.appliedCount,
    required this.duplicateCount,
    required this.conflictCount,
    required this.rejectedCount,
    required this.isSuccess,
  });
}

class ServerChangeItem {
  final int sequence;
  final String entityType;
  final String entityId;
  final String changeType;
  final Map<String, dynamic> data;

  ServerChangeItem({
    required this.sequence,
    required this.entityType,
    required this.entityId,
    required this.changeType,
    required this.data,
  });

  factory ServerChangeItem.fromJson(Map<String, dynamic> json) =>
      ServerChangeItem(
        sequence: json['sequence'] as int? ?? 0,
        entityType: json['entityType'] as String? ?? '',
        entityId: json['entityId'] as String? ?? '',
        changeType: json['changeType'] as String? ?? 'Upsert',
        data: json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : (json['data'] is String
                ? jsonDecode(json['data'] as String)
                : {}),
      );
}

class PullChangesResult {
  final int previousCursor;
  final int nextCursor;
  final int changesCount;
  final bool hasMore;
  final List<ServerChangeItem> changes;

  const PullChangesResult({
    required this.previousCursor,
    required this.nextCursor,
    required this.changesCount,
    required this.hasMore,
    required this.changes,
  });
}

class OfflineSyncEngine {
  final ApiClient _apiClient;
  final LocalAppDatabase _database;

  OfflineSyncEngine(this._apiClient, this._database);

  /// ارسال تمام دستورات معلق در صف Outbox محلی به سرور
  /// Phase 2: only commands recorded by the currently signed-in user are replayed (never another user's command
  /// under this user's token). Commands with a pre-Phase-2 id (not a GUID) were never accepted by the server and
  /// have no recorded owner; they are marked failed with an actionable message instead of blocking the queue.
  Future<Result<OfflineSyncResult>> pushPendingCommands() async {
    final allPending = await _database.getPendingCommands();
    for (final legacy in allPending.where((c) => !SyncOwnership.isGuid(c.commandId))) {
      await _database.markCommandFailed(legacy.commandId,
          'این رکورد با نسخه قدیمی برنامه ثبت شده و قابل ارسال نیست؛ لطفاً حضور و غیاب این جلسه را دوباره ثبت کنید');
    }
    final pendingCommands = allPending
        .where((c) => SyncOwnership.isGuid(c.commandId) && c.ownerUserId == SyncOwnership.currentUserId)
        .toList();
    if (pendingCommands.isEmpty) {
      return Result.success(const OfflineSyncResult(
        totalCommands: 0,
        appliedCount: 0,
        duplicateCount: 0,
        conflictCount: 0,
        rejectedCount: 0,
        isSuccess: true,
      ));
    }

    final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
    final payload = {
      'deviceId': deviceId,
      'commands':
          pendingCommands.map((c) => c.toServerEnvelope(deviceId)).toList(),
    };

    final result = await _apiClient.post<Map<String, dynamic>>(
      '/api/v1/sync/commands',
      data: payload,
      fromJson: (json) => json as Map<String, dynamic>,
    );

    if (result.isSuccess) {
      final data = result.value;
      final serverResults = (data['results'] as List<dynamic>?) ?? [];

      for (var r in serverResults) {
        final commandId = r['commandId'] as String?;
        final status = r['status'] as String?;
        final error = r['errorMessage'] as String?;

        if (commandId != null) {
          if (status == 'Applied' || status == 'Duplicate') {
            await _database.markCommandSynced(commandId);
          } else if (status == 'Conflict') {
            await _database.markCommandConflict(
                commandId, error ?? 'تعارض داده با سرور');
          } else {
            await _database.markCommandFailed(
                commandId, error ?? 'دستور توسط سرور رد شد');
          }
        }
      }

      return Result.success(OfflineSyncResult(
        totalCommands: data['totalCommands'] as int? ?? pendingCommands.length,
        appliedCount: data['appliedCount'] as int? ?? 0,
        duplicateCount: data['duplicateCount'] as int? ?? 0,
        conflictCount: data['conflictCount'] as int? ?? 0,
        rejectedCount: data['rejectedCount'] as int? ?? 0,
        isSuccess: true,
      ));
    } else {
      // در صورت قطعی اینترنت، دستورات در صف محلی باقی می‌مانند
      return Result.failure(result.error);
    }
  }

  /// Phase 2: sends ONE just-recorded command through the same idempotent /sync/commands path and returns the
  /// server's verdict (`Applied`, `Duplicate`, `Rejected`, `Conflict`), updating the local outbox row. A network
  /// failure is returned as a failure and the command stays queued for the next sync.
  Future<Result<({String status, String? message})>> pushCommand(LocalSyncCommand command) async {
    final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
    final result = await _apiClient.post<Map<String, dynamic>>(
      '/api/v1/sync/commands',
      data: {
        'deviceId': deviceId,
        'commands': [command.toServerEnvelope(deviceId)],
      },
      fromJson: (json) => json as Map<String, dynamic>,
    );
    if (result.isFailure) return Result.failure(result.error);

    final results = (result.value['results'] as List<dynamic>?) ?? const [];
    final match = results.cast<Map<String, dynamic>>().firstWhere(
          (r) => r['commandId'] == command.commandId,
          orElse: () => const {'status': 'Rejected', 'errorMessage': 'پاسخ سرور برای این دستور یافت نشد'},
        );
    final status = match['status'] as String? ?? 'Rejected';
    final message = match['errorMessage'] as String?;
    if (status == 'Applied' || status == 'Duplicate') {
      await _database.markCommandSynced(command.commandId);
    } else if (status == 'Conflict') {
      await _database.markCommandConflict(command.commandId, message ?? 'تعارض داده با سرور');
    } else {
      await _database.markCommandFailed(command.commandId, message ?? 'دستور توسط سرور رد شد');
    }
    return Result.success((status: status, message: message));
  }

  /// Builds an owner-tagged command with a GUID idempotency key (generated once, reused on every retry).
  static LocalSyncCommand newCommand(String commandType, String aggregateId, Map<String, dynamic> payload) =>
      LocalSyncCommand(
        commandId: SyncOwnership.newCommandId(),
        commandType: commandType,
        aggregateId: aggregateId,
        payload: {
          ...payload,
          if (SyncOwnership.currentUserId != null) SyncOwnership.ownerPayloadKey: SyncOwnership.currentUserId,
        },
        createdAtUtc: DateTime.now().toUtc(),
      );

  /// دریافت آخرین تغییرات ثبت‌شده روی سرور (Delta Sync with Cursor)
  Future<Result<PullChangesResult>> pullServerChanges(
      {int? cursor, int limit = 50}) async {
    final resumeCursor = cursor ?? await _database.getSyncCursor();
    final result = await _apiClient.get<Map<String, dynamic>>(
      '/api/v1/sync/pull',
      queryParameters: {
        if (resumeCursor != null) 'cursor': resumeCursor,
        'limit': limit,
      },
      fromJson: (json) => json as Map<String, dynamic>,
    );

    if (result.isSuccess) {
      final data = result.value;
      final rawChanges = (data['changes'] as List<dynamic>?) ?? [];
      final changes = rawChanges
          .map((e) => ServerChangeItem.fromJson(e as Map<String, dynamic>))
          .toList();

      for (var change in changes) {
        if (change.entityType == 'ClassSession') {
          await _database.cacheSessions(change.entityId, change.data);
        } else if (change.entityType == 'AttendanceRecord') {
          await _database.cacheAttendance(change.entityId, change.data);
        }
      }

      final nextCursor = data['nextCursor'] as int?;
      if (nextCursor != null) {
        await _database.setSyncCursor(nextCursor);
      }

      return Result.success(PullChangesResult(
        previousCursor: data['previousCursor'] as int? ?? 0,
        nextCursor: data['nextCursor'] as int? ?? 0,
        changesCount: data['changesCount'] as int? ?? changes.length,
        hasMore: data['hasMore'] as bool? ?? false,
        changes: changes,
      ));
    } else {
      return Result.failure(result.error);
    }
  }

  /// اجرای همگام‌سازی دوطرفه کامل (Push Outbox + Pull Delta)
  Future<Result<bool>> syncAll() async {
    final pushResult = await pushPendingCommands();
    final pullResult = await pullServerChanges();

    if (pushResult.isSuccess || pullResult.isSuccess) {
      return Result.success(true);
    }
    return Result.failure(pushResult.error);
  }

  /// ثبت دستور حضور و غیاب در صف محلی (اصلاح تایپو UtcNow)
  Future<void> enqueueAttendanceCommand(
      String sessionId, dynamic attendancePayload) async {
    final command = newCommand('MarkAttendance', sessionId,
        {'sessionId': sessionId, 'attendance': attendancePayload});
    await _database.enqueueCommand(command);
  }

  /// ثبت دستور تأیید ژورنال کلاسی در صف محلی (اصلاح تایپو UtcNow)
  Future<void> enqueueJournalConfirmationCommand(
      String sessionId, String topics, String homework) async {
    final command = newCommand('ConfirmSessionJournal', sessionId, {
      'sessionId': sessionId,
      'topicsCovered': topics,
      'homeworkAssigned': homework,
    });
    await _database.enqueueCommand(command);
  }
}
