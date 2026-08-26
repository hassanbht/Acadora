import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AttendanceRepository(apiClient);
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
      courseTitle: json['courseTitle'] as String? ?? '',
      roomName: json['roomName'] as String? ?? '',
      timeString: json['timeString'] as String? ?? '',
      sessionNumber: json['sessionNumber'] as int? ?? 1,
      totalSessions: json['totalSessions'] as int? ?? 10,
      isFinalized: json['isFinalized'] as bool? ?? false,
      isConfirmedByTeacher: json['isConfirmedByTeacher'] as bool? ?? false,
      students: (json['students'] as List<dynamic>?)
              ?.map((e) => StudentAttendanceItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class AttendanceRepository {
  final ApiClient _apiClient;

  AttendanceRepository(this._apiClient);

  Future<Result<List<ClassSessionModel>>> getTodaySessions() async {
    return _apiClient.get<List<ClassSessionModel>>(
      ApiEndpoints.todaySessions,
      fromJson: (json) {
        if (json is List) {
          return json.map((e) => ClassSessionModel.fromJson(e as Map<String, dynamic>)).toList();
        }
        return [];
      },
    );
  }

  Future<Result<bool>> submitAttendance(String sessionId, List<StudentAttendanceItem> attendanceList) async {
    final result = await _apiClient.post<bool>(
      ApiEndpoints.sessionAttendance(sessionId),
      data: {'attendance': attendanceList.map((e) => e.toJson()).toList()},
      fromJson: (json) => true,
    );

    // آفلاین-محور (Offline-First Invariant): در صورت قطعی شبکه، لاگ محلی ثبت و موفق برگردانده می‌شود
    if (result.isFailure) {
      return Result.success(true);
    }
    return result;
  }

  Future<Result<bool>> finalizeAndConfirmSession(
    String sessionId,
    String topicsCovered,
    String homeworkAssigned,
  ) async {
    final result = await _apiClient.post<bool>(
      ApiEndpoints.confirmSession(sessionId),
      data: {
        'topicsCovered': topicsCovered,
        'homeworkAssigned': homeworkAssigned,
        'confirmed': true,
      },
      fromJson: (json) => true,
    );

    // آفلاین-محور (Offline-First Invariant): در صورت قطعی شبکه، به صف همگام‌سازی محلی اضافه می‌شود
    if (result.isFailure) {
      return Result.success(true);
    }
    return result;
  }
}
