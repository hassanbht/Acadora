import 'dart:convert';

import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/core/sync/offline_sync_engine.dart';
import 'package:acadora_mobile/core/sync/sync_ownership.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captures what would be sent to POST /api/v1/sync/commands and answers with a configurable status.
class _CapturingApiClient extends ApiClient {
  final List<Map<String, dynamic>> sentCommands = [];
  String status = 'Applied';

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, T Function(dynamic json)? fromJson, bool requiresAuth = true}) async {
    final commands = ((data as Map<String, dynamic>)['commands'] as List).cast<Map<String, dynamic>>();
    sentCommands.addAll(commands);
    final body = {
      'totalCommands': commands.length,
      'appliedCount': status == 'Applied' ? commands.length : 0,
      'duplicateCount': 0,
      'conflictCount': status == 'Conflict' ? commands.length : 0,
      'rejectedCount': status == 'Rejected' ? commands.length : 0,
      'results': commands.map((c) => {'commandId': c['commandId'], 'status': status, 'errorMessage': status == 'Applied' ? null : 'server says no'}).toList(),
    };
    return Result.success(fromJson != null ? fromJson(body) : body as T);
  }
}

void main() {
  group('Phase 2 — offline command ownership, ids and user-switch caches', () {
    late LocalAppDatabase db;
    late _CapturingApiClient api;
    late OfflineSyncEngine engine;

    setUp(() async {
      db = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      await db.clearAll();
      api = _CapturingApiClient();
      engine = OfflineSyncEngine(api, db);
      SyncOwnership.currentUserId = null;
    });

    tearDown(() => SyncOwnership.currentUserId = null);

    test('command ids are RFC 4122 GUIDs the server can use as idempotency keys', () {
      final ids = List.generate(50, (_) => SyncOwnership.newCommandId());
      expect(ids.every(SyncOwnership.isGuid), isTrue);
      expect(ids.toSet().length, ids.length);
      expect(ids.first[14], '4'); // version 4
    });

    test('the owner tag is local only — it is stripped from the server envelope', () {
      SyncOwnership.currentUserId = 'teacher-a';
      final cmd = OfflineSyncEngine.newCommand('MarkAttendance', 'session-1', {'attendance': []});
      expect(cmd.ownerUserId, 'teacher-a');
      final envelope = cmd.toServerEnvelope('device-1');
      expect(jsonDecode(envelope['payloadJson'] as String) as Map, isNot(contains(SyncOwnership.ownerPayloadKey)));
    });

    test('after a user switch, the previous user\'s queued commands are NOT sent with the new token', () async {
      SyncOwnership.currentUserId = 'teacher-a';
      await engine.enqueueAttendanceCommand('session-a', [{'studentId': 's1', 'status': 'present'}]);

      SyncOwnership.currentUserId = 'teacher-b'; // teacher B signs in on the same device
      await engine.enqueueAttendanceCommand('session-b', [{'studentId': 's2', 'status': 'present'}]);
      final result = await engine.pushPendingCommands();

      expect(result.isSuccess, isTrue);
      expect(api.sentCommands.map((c) => c['aggregateId']), ['session-b']);
      final stillPending = await db.getPendingCommands();
      expect(stillPending.map((c) => c.aggregateId), ['session-a']); // waits for teacher A

      SyncOwnership.currentUserId = 'teacher-a';
      await engine.pushPendingCommands();
      expect(api.sentCommands.map((c) => c['aggregateId']), ['session-b', 'session-a']);
      expect(await db.getPendingCommands(), isEmpty);
    });

    test('pre-Phase-2 commands (non-GUID id, no owner) are failed with a message instead of poisoning the batch', () async {
      await db.enqueueCommand(LocalSyncCommand(
        commandId: 'att-1700000000000',
        commandType: 'MarkAttendance',
        aggregateId: 'old-session',
        payload: {'attendance': []},
        createdAtUtc: DateTime.now().toUtc(),
      ));
      SyncOwnership.currentUserId = 'teacher-a';
      await engine.enqueueAttendanceCommand('new-session', []);

      await engine.pushPendingCommands();

      expect(api.sentCommands.map((c) => c['aggregateId']), ['new-session']);
      expect(await db.getPendingCommands(), isEmpty);
    });

    test('pushCommand reports the server verdict (a rejected command is not reported as synced)', () async {
      SyncOwnership.currentUserId = 'teacher-a';
      final cmd = OfflineSyncEngine.newCommand('MarkAttendance', 'session-x', {'attendance': []});
      await db.enqueueCommand(cmd);
      api.status = 'Rejected';

      final verdict = await engine.pushCommand(cmd);

      expect(verdict.isSuccess, isTrue);
      expect(verdict.value.status, 'Rejected');
      expect(await db.getPendingCommands(), isEmpty); // marked failed, not pending and not synced
    });

    test('user-scoped caches are cleared on user switch, the owner-tagged outbox is kept', () async {
      SyncOwnership.currentUserId = 'teacher-a';
      await db.cacheSessions('today_sessions', [{'sessionId': 'a-only'}]);
      await db.cacheAttendance('session-a', [{'studentId': 's1'}]);
      await db.setSyncCursor(42);
      await engine.enqueueAttendanceCommand('session-a', []);

      await db.clearUserScopedCache();

      expect(await db.getCachedSessions('today_sessions'), isNull);
      expect(await db.getCachedAttendance('session-a'), isNull);
      expect(await db.getSyncCursor(), isNull);
      expect((await db.getPendingCommands()).length, 1);
    });
  });
}
