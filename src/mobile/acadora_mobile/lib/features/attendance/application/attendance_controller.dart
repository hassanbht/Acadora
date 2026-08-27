import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/attendance_repository.dart';
import '../../../core/result.dart';

class AttendanceState {
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final List<ClassSessionModel> sessions;
  final ClassSessionModel? activeSession;
  final bool isConfirmedSuccess;

  const AttendanceState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.sessions = const [],
    this.activeSession,
    this.isConfirmedSuccess = false,
  });

  AttendanceState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    List<ClassSessionModel>? sessions,
    ClassSessionModel? activeSession,
    bool? isConfirmedSuccess,
  }) {
    return AttendanceState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      sessions: sessions ?? this.sessions,
      activeSession: activeSession ?? this.activeSession,
      isConfirmedSuccess: isConfirmedSuccess ?? this.isConfirmedSuccess,
    );
  }
}

final attendanceControllerProvider = StateNotifierProvider<AttendanceController, AttendanceState>((ref) {
  final repository = ref.watch(attendanceRepositoryProvider);
  return AttendanceController(repository);
});

class AttendanceController extends StateNotifier<AttendanceState> {
  final AttendanceRepository _repository;

  AttendanceController(this._repository)
      : super(AttendanceState(
          sessions: [_defaultInitialSession],
          activeSession: _defaultInitialSession,
        ));

  // ─── Default Session (Speed-First & Offline Fallback) ─────────────────────────
  static final ClassSessionModel _defaultInitialSession = ClassSessionModel(
    sessionId: 'session-live-001',
    courseTitle: 'تصویرسازی و نقاشی دیجیتال پیشرفته',
    roomName: 'کارگاه دیجیتال ۲ - آتلیه هنر',
    timeString: '۱۶:۰۰ - ۱۷:۳۰',
    sessionNumber: 4,
    totalSessions: 12,
    students: List.generate(
      20,
      (index) => StudentAttendanceItem(
        studentId: 'std-${index + 1}',
        studentName: _sampleNames[index % _sampleNames.length],
        status: StudentAttendanceStatus.present,
        lateMinutes: 0,
      ),
    ),
  );

  static const _sampleNames = [
    'سارا محمدی',
    'کیان علیزاده',
    'روژان بهرامی',
    'طاها موسوی',
    'هلیا کریمی',
    'باربد شایگان',
    'آوا صادقی',
    'ماهان حیدری',
    'نیکا باقری',
    'ایلیا رستمی',
    'پرنیا دهقان',
    'دانیال نجفی',
    'سوگل مرادی',
    'رادین رحیمی',
    'ملیکا میرزایی',
    'سامان پاشایی',
    'یاسمین خانی',
    'مانی یوسفی',
    'دلسا عباسی',
    'آرتین اکبری',
  ];

  // فراخوانی API سرور جهت همگام‌سازی لیست جلسات زنده
  Future<void> loadTodaySessions() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final result = await _repository.getTodaySessions();

    if (result.isSuccess && result.value.isNotEmpty) {
      final sessions = result.value;
      state = state.copyWith(
        isLoading: false,
        sessions: sessions,
        activeSession: sessions.first,
      );
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: result.isFailure ? result.error.message : null,
      );
    }
  }

  void updateStudentStatus(String studentId, StudentAttendanceStatus status, [int lateMinutes = 0]) {
    if (state.activeSession == null) return;

    final updatedStudents = state.activeSession!.students.map((student) {
      if (student.studentId == studentId) {
        return StudentAttendanceItem(
          studentId: student.studentId,
          studentName: student.studentName,
          status: status,
          lateMinutes: status == StudentAttendanceStatus.late ? lateMinutes : 0,
          isMakeupGuest: student.isMakeupGuest,
        );
      }
      return student;
    }).toList();

    final updatedSession = ClassSessionModel(
      sessionId: state.activeSession!.sessionId,
      courseTitle: state.activeSession!.courseTitle,
      roomName: state.activeSession!.roomName,
      timeString: state.activeSession!.timeString,
      sessionNumber: state.activeSession!.sessionNumber,
      totalSessions: state.activeSession!.totalSessions,
      isFinalized: state.activeSession!.isFinalized,
      isConfirmedByTeacher: state.activeSession!.isConfirmedByTeacher,
      students: updatedStudents,
    );

    state = state.copyWith(activeSession: updatedSession);
  }

  void markAllPresent() {
    if (state.activeSession == null) return;

    final updatedStudents = state.activeSession!.students.map((student) {
      return StudentAttendanceItem(
        studentId: student.studentId,
        studentName: student.studentName,
        status: StudentAttendanceStatus.present,
        lateMinutes: 0,
        isMakeupGuest: student.isMakeupGuest,
      );
    }).toList();

    final updatedSession = ClassSessionModel(
      sessionId: state.activeSession!.sessionId,
      courseTitle: state.activeSession!.courseTitle,
      roomName: state.activeSession!.roomName,
      timeString: state.activeSession!.timeString,
      sessionNumber: state.activeSession!.sessionNumber,
      totalSessions: state.activeSession!.totalSessions,
      isFinalized: state.activeSession!.isFinalized,
      isConfirmedByTeacher: state.activeSession!.isConfirmedByTeacher,
      students: updatedStudents,
    );

    state = state.copyWith(activeSession: updatedSession);
  }

  void addMakeupGuest(String studentName) {
    if (state.activeSession == null) return;

    final newGuest = StudentAttendanceItem(
      studentId: 'guest-${DateTime.now().millisecondsSinceEpoch}',
      studentName: studentName,
      status: StudentAttendanceStatus.present,
      isMakeupGuest: true,
    );

    final updatedStudents = List<StudentAttendanceItem>.from(state.activeSession!.students)..add(newGuest);

    final updatedSession = ClassSessionModel(
      sessionId: state.activeSession!.sessionId,
      courseTitle: state.activeSession!.courseTitle,
      roomName: state.activeSession!.roomName,
      timeString: state.activeSession!.timeString,
      sessionNumber: state.activeSession!.sessionNumber,
      totalSessions: state.activeSession!.totalSessions,
      students: updatedStudents,
    );

    state = state.copyWith(activeSession: updatedSession);
  }

  // اصلاح M2: ارسال به سرور و اعتبارسنجی نتیجه
  Future<Result<bool>> submitAttendanceAndConfirm(String topicsCovered, String homeworkAssigned) async {
    if (state.activeSession == null) {
      return Result.failure(AppError(code: 'no_active_session', message: 'جلسه‌ای انتخاب نشده است'));
    }

    state = state.copyWith(isSubmitting: true, errorMessage: null);

    // 1. Submit attendance
    final attendanceResult = await _repository.submitAttendance(
      state.activeSession!.sessionId,
      state.activeSession!.students,
    );

    if (attendanceResult.isFailure) {
      state = state.copyWith(
        isSubmitting: false,
        isConfirmedSuccess: false,
        errorMessage: attendanceResult.error.message,
      );
      return Result.failure(attendanceResult.error);
    }

    // 2. Confirm session with journal
    final confirmResult = await _repository.finalizeAndConfirmSession(
      state.activeSession!.sessionId,
      topicsCovered,
      homeworkAssigned,
    );

    if (confirmResult.isFailure) {
      state = state.copyWith(
        isSubmitting: false,
        isConfirmedSuccess: false,
        errorMessage: confirmResult.error.message,
      );
      return Result.failure(confirmResult.error);
    }

    state = state.copyWith(
      isSubmitting: false,
      isConfirmedSuccess: true,
      errorMessage: null,
    );

    return Result.success(true);
  }
}
