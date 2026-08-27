import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/local_database.dart';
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

class OfflineSyncEngine {
  final ApiClient _apiClient;
  final LocalAppDatabase _database;
  final String _deviceId = 'device-flutter-${DateTime.now().millisecondsSinceEpoch}';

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

    final payload = {
      'deviceId': _deviceId,
      'commands': pendingCommands.map((c) => c.toServerEnvelope(_deviceId)).toList(),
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
            await _database.markCommandConflict(commandId, error ?? 'تعارض داده با سرور');
          } else {
            await _database.markCommandFailed(commandId, error ?? 'دستور توسط سرور رد شد');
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
      return Result.failure(result.error!);
    }
  }

  /// ثبت دستور حضور و غیاب در صف محلی
  Future<void> enqueueAttendanceCommand(String sessionId, dynamic attendancePayload) async {
    final command = LocalSyncCommand(
      commandId: 'att-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'MarkAttendance',
      aggregateId: sessionId,
      payload: {'sessionId': sessionId, 'attendance': attendancePayload},
      createdAtUtc: DateTime.UtcNow,
    );
    await _database.enqueueCommand(command);
  }

  /// ثبت دستور تأیید ژورنال کلاسی در صف محلی
  Future<void> enqueueJournalConfirmationCommand(String sessionId, String topics, String homework) async {
    final command = LocalSyncCommand(
      commandId: 'cnf-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'ConfirmSessionJournal',
      aggregateId: sessionId,
      payload: {
        'sessionId': sessionId,
        'topicsCovered': topics,
        'homeworkAssigned': homework,
      },
      createdAtUtc: DateTime.UtcNow,
    );
    await _database.enqueueCommand(command);
  }
}
