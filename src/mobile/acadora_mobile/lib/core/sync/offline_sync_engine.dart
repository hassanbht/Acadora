import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/local_database.dart';
import '../device/device_identity.dart';
import '../network/api_client.dart';
import '../result.dart';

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
  Future<Result<OfflineSyncResult>> pushPendingCommands() async {
    final pendingCommands = await _database.getPendingCommands();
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
    final command = LocalSyncCommand(
      commandId: 'att-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'MarkAttendance',
      aggregateId: sessionId,
      payload: {'sessionId': sessionId, 'attendance': attendancePayload},
      createdAtUtc: DateTime.now().toUtc(),
    );
    await _database.enqueueCommand(command);
  }

  /// ثبت دستور تأیید ژورنال کلاسی در صف محلی (اصلاح تایپو UtcNow)
  Future<void> enqueueJournalConfirmationCommand(
      String sessionId, String topics, String homework) async {
    final command = LocalSyncCommand(
      commandId: 'cnf-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'ConfirmSessionJournal',
      aggregateId: sessionId,
      payload: {
        'sessionId': sessionId,
        'topicsCovered': topics,
        'homeworkAssigned': homework,
      },
      createdAtUtc: DateTime.now().toUtc(),
    );
    await _database.enqueueCommand(command);
  }
}
