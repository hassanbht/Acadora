import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/sync/offline_sync_engine.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:drift/native.dart';

class MockApiClient extends ApiClient {
  bool shouldFailNetwork = false;
  bool shouldReturnConflict = false;

  @override
  Future<Result<T>> post<T>(
    String path, {
    dynamic data,
    T Function(dynamic json)? fromJson,
    bool requiresAuth = true,
  }) async {
    if (shouldFailNetwork) {
      return Result.failure(const AppError(
        code: 'network.timeout',
        message: 'اتصال به اینترنت برقرار نیست',
      ));
    }

    if (path == '/api/v1/sync/commands') {
      final commands = (data['commands'] as List<dynamic>?) ?? [];
      final results = commands.map((c) {
        final cmdId = c['commandId'];
        if (shouldReturnConflict) {
          return {
            'commandId': cmdId,
            'status': 'Conflict',
            'errorMessage': 'تعارض نسخه: رکورد روی سرور تغییر یافته است',
          };
        }
        return {
          'commandId': cmdId,
          'status': 'Applied',
          'errorMessage': null,
        };
      }).toList();

      final mockResponse = {
        'totalCommands': commands.length,
        'appliedCount': shouldReturnConflict ? 0 : commands.length,
        'duplicateCount': 0,
        'conflictCount': shouldReturnConflict ? commands.length : 0,
        'rejectedCount': 0,
        'results': results,
      };

      return Result.success(fromJson != null ? fromJson(mockResponse) : mockResponse as T);
    }

    return Result.success(true as T);
  }

  @override
  Future<Result<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic json)? fromJson,
    bool requiresAuth = true,
  }) async {
    if (path == '/api/v1/sync/pull') {
      final mockPullResponse = {
        'previousCursor': 0,
        'nextCursor': 10,
        'changesCount': 1,
        'hasMore': false,
        'changes': [
          {
            'sequence': 1,
            'entityType': 'ClassSession',
            'entityId': 'sess-100',
            'changeType': 'Upsert',
            'data': {'courseTitle': 'طراحی دیجیتال', 'roomName': 'کارگاه ۱'}
          }
        ]
      };
      return Result.success(fromJson != null ? fromJson(mockPullResponse) : mockPullResponse as T);
    }

    return Result.success(true as T);
  }
}

void main() {
  group('Offline Sync Engine & Outbox Protocol Tests (P1-035–040)', () {
    late LocalAppDatabase database;
    late MockApiClient mockApi;
    late OfflineSyncEngine engine;

    setUp(() async {
      database = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      await database.clearAll();
      mockApi = MockApiClient();
      engine = OfflineSyncEngine(mockApi, database);
    });

    test('enqueueAttendanceCommand stores command in local outbox with pending status', () async {
      await engine.enqueueAttendanceCommand('session-1', {'studentId': 'std-1', 'status': 'Present'});

      final pending = await database.getPendingCommands();
      expect(pending.length, 1);
      expect(pending.first.commandType, 'MarkAttendance');
      expect(pending.first.aggregateId, 'session-1');
      expect(pending.first.status, LocalSyncStatus.pending);
    });

    test('pushPendingCommands sends queued commands and marks synced on success', () async {
      await engine.enqueueAttendanceCommand('session-1', {'studentId': 'std-1', 'status': 'Present'});

      final result = await engine.pushPendingCommands();
      expect(result.isSuccess, true);
      expect(result.value.appliedCount, 1);

      final pending = await database.getPendingCommands();
      expect(pending.isEmpty, true);
    });

    test('pushPendingCommands keeps commands in outbox on network failure (Rule #7)', () async {
      mockApi.shouldFailNetwork = true;
      await engine.enqueueAttendanceCommand('session-1', {'studentId': 'std-1', 'status': 'Present'});

      final result = await engine.pushPendingCommands();
      expect(result.isFailure, true);

      final pending = await database.getPendingCommands();
      expect(pending.length, 1);
      expect(pending.first.status, LocalSyncStatus.pending);
    });

    test('pushPendingCommands marks conflict when server returns Conflict status', () async {
      mockApi.shouldReturnConflict = true;
      await engine.enqueueAttendanceCommand('session-1', {'studentId': 'std-1', 'status': 'Present'});

      final result = await engine.pushPendingCommands();
      expect(result.isSuccess, true);
      expect(result.value.conflictCount, 1);

      final pending = await database.getPendingCommands();
      expect(pending.isEmpty, true); // No longer in pending
    });

    test('pullServerChanges fetches delta changes and caches into local database', () async {
      final pullResult = await engine.pullServerChanges(cursor: 0);
      expect(pullResult.isSuccess, true);
      expect(pullResult.value.changes.length, 1);
      expect(pullResult.value.changes.first.entityId, 'sess-100');

      final cachedSession = await database.getCachedSessions('sess-100');
      expect(cachedSession != null, true);
      expect(cachedSession['courseTitle'], 'طراحی دیجیتال');
    });
  });
}
