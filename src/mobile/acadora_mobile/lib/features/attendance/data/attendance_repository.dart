import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/local_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../core/sync/offline_sync_engine.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final database = ref.watch(localDatabaseProvider);
  final syncEngine = ref.watch(offlineSyncEngineProvider);
  return AttendanceRepository(apiClient, database, syncEngine);
});

enum StudentAttendanceStatus {
  present,
  absent,
  late,
  excused,
  makeupGuest,
}

class StudentAttendanceItem {
  final String studentId;
  final String studentName;
  final String? profilePhotoUrl;
  StudentAttendanceStatus status;
  int lateMinutes;
  bool isMakeupGuest;

  StudentAttendanceItem({
    required this.studentId,
    required this.studentName,
    this.profilePhotoUrl,
    this.status = StudentAttendanceStatus.present,
    this.lateMinutes = 0,
    this.isMakeupGuest = false,
  });

  factory StudentAttendanceItem.fromJson(Map<String, dynamic> json) {
    return StudentAttendanceItem(
      studentId: json['studentId'] as String? ?? '',
      studentName: json['studentName'] as String? ?? '',
      profilePhotoUrl: json['profilePhotoUrl'] as String?,
      status: _parseStatus(json['status'] as String?),
      lateMinutes: json['lateMinutes'] as int? ?? 0,
      isMakeupGuest: json['isMakeupGuest'] as bool? ?? false,
    );
  }

  static StudentAttendanceStatus _parseStatus(String? status) {
    return switch (status?.toLowerCase()) {
      'absent' => StudentAttendanceStatus.absent,
      'late' => StudentAttendanceStatus.late,
      'excused' => StudentAttendanceStatus.excused,
      'makeupguest' => StudentAttendanceStatus.makeupGuest,
      _ => StudentAttendanceStatus.present,
    };
  }

  Map<String, dynamic> toJson() => {
        'studentId': studentId,
        'status': status.name,
        'lateMinutes': lateMinutes,
        'isMakeupGuest': isMakeupGuest,
      };
}

class ClassSessionModel {
  final String sessionId;
  final String? classId;
  final String courseTitle;
  final String roomName;
  final String timeString;
  final int sessionNumber;
  final int totalSessions;
  final bool isFinalized;
  final bool isConfirmedByTeacher;
  final List<StudentAttendanceItem> students;

  ClassSessionModel({
    required this.sessionId,
    this.classId,
    required this.courseTitle,
    required this.roomName,
    required this.timeString,
    required this.sessionNumber,
    required this.totalSessions,
    this.isFinalized = false,
    this.isConfirmedByTeacher = false,
    this.students = const [],
  });

  factory ClassSessionModel.fromJson(Map<String, dynamic> json) {
    return ClassSessionModel(
      sessionId: json['sessionId'] as String? ?? '',
      classId: json['classId'] as String?,
      courseTitle: json['courseTitle'] as String? ?? '',
      roomName: json['roomName'] as String? ?? '',
      timeString: json['timeString'] as String? ?? '',
      sessionNumber: json['sessionNumber'] as int? ?? 1,
      totalSessions: json['totalSessions'] as int? ?? 10,
      isFinalized: json['isFinalized'] as bool? ?? false,
      isConfirmedByTeacher: json['isConfirmedByTeacher'] as bool? ?? false,
      students: (json['students'] as List<dynamic>?)
              ?.map((e) =>
                  StudentAttendanceItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class AttendanceRepository {
  final ApiClient _apiClient;
  final LocalAppDatabase _database;
  final OfflineSyncEngine _syncEngine;

  AttendanceRepository(this._apiClient,
      [LocalAppDatabase? database, OfflineSyncEngine? syncEngine])
      : _database = database ?? LocalAppDatabase(),
        _syncEngine = syncEngine ??
            OfflineSyncEngine(_apiClient, database ?? LocalAppDatabase());

  Future<Result<List<ClassSessionModel>>> getTodaySessions() async {
    // همگام‌سازی دوطرفه Outbox قبل از دریافت داده جدید (P1-036 push + P1-038 pull)
    await _syncEngine.syncAll();

    final result = await _apiClient.get<List<ClassSessionModel>>(
      ApiEndpoints.todaySessions,
      fromJson: (json) {
        if (json is List) {
          return json
              .map((e) => ClassSessionModel.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        return [];
      },
    );

    if (result.isSuccess) {
      await _database.cacheSessions('today_sessions', result.value);
    }
    return result;
  }

  Future<Result<bool>> submitAttendance(
      String sessionId, List<StudentAttendanceItem> attendanceList) async {
    // 1. ذخیره محلی در کش
    await _database.cacheAttendance(
        sessionId, attendanceList.map((e) => e.toJson()).toList());

    // 2. درج در صف Outbox محلی
    final command = LocalSyncCommand(
      commandId: 'att-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'MarkAttendance',
      aggregateId: sessionId,
      payload: {'attendance': attendanceList.map((e) => e.toJson()).toList()},
      createdAtUtc: DateTime.now().toUtc(),
    );
    await _database.enqueueCommand(command);

    // 3. ارسال به سرور
    final result = await _apiClient.post<bool>(
      ApiEndpoints.sessionAttendance(sessionId),
      data: {'attendance': attendanceList.map((e) => e.toJson()).toList()},
      fromJson: (json) => true,
    );

    if (result.isSuccess) {
      await _database.markCommandSynced(command.commandId);
      return Result.success(true);
    } else {
      // فقط در صورتی که خطای بیزینس (مانند session.already_finalized) باشد، خطا را به کاربر نشان می‌دهیم
      if (result.error.code.startsWith('session.') ||
          result.error.code.startsWith('student.') ||
          result.error.code.startsWith('validation.')) {
        await _database.markCommandFailed(
            command.commandId, result.error.message);
        return Result.failure(result.error);
      }
      // در غیر این صورت (خطای شبکه، آفلاین، تایم‌اوت)، موفقیت محلی برگردانده شده و در Outbox می‌ماند
      return Result.success(true);
    }
  }

  Future<Result<bool>> finalizeAndConfirmSession(
    String sessionId,
    String topicsCovered,
    String homeworkAssigned,
  ) async {
    final command = LocalSyncCommand(
      commandId: 'cnf-${DateTime.now().millisecondsSinceEpoch}',
      commandType: 'ConfirmSessionJournal',
      aggregateId: sessionId,
      payload: {
        'topicsCovered': topicsCovered,
        'homeworkAssigned': homeworkAssigned,
      },
      createdAtUtc: DateTime.now().toUtc(),
    );
    await _database.enqueueCommand(command);

    final result = await _apiClient.post<bool>(
      ApiEndpoints.confirmSession(sessionId),
      data: {
        'topicsCovered': topicsCovered,
        'homeworkAssigned': homeworkAssigned,
        'confirmed': true,
      },
      fromJson: (json) => true,
    );

    if (result.isSuccess) {
      await _database.markCommandSynced(command.commandId);
      return Result.success(true);
    } else {
      if (result.error.code.startsWith('session.') ||
          result.error.code.startsWith('teacher.') ||
          result.error.code.startsWith('validation.')) {
        await _database.markCommandFailed(
            command.commandId, result.error.message);
        return Result.failure(result.error);
      }
      return Result.success(true);
    }
  }
}
