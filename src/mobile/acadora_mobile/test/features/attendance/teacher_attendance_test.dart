import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/attendance/presentation/teacher_attendance_screen.dart';
import 'package:acadora_mobile/features/attendance/application/attendance_controller.dart';
import 'package:acadora_mobile/features/attendance/data/attendance_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/features/attendance/data/safety_alert_repository.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:drift/native.dart';

/// جلوگیری از فراخوانی شبکه واقعی هشدارهای ایمنی در تست‌های ویجت
class _NoopSafetyAlertController extends SafetyAlertController {
  _NoopSafetyAlertController() : super(SafetyAlertRepository(ApiClient()));

  @override
  Future<void> loadActiveAlerts() async {}
}

class _MockTeacherMaryamAuthController extends AuthController {
  _MockTeacherMaryamAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'teacher',
      session: AuthSessionResult(
        accessToken: 'tok-123',
        refreshToken: 'ref-123',
        tenant: TenantContextModel(
          tenantId: 'ten-default',
          brandName: 'آموزشگاه هنرهای تجسمی سیب',
        ),
        user: SessionUserModel(
          userId: 'tch-02',
          fullName: 'استاد مریم شریفی',
          phoneNumber: '09122223344',
          role: 'teacher',
          capabilities: ['attendance.mark', 'attendance.finalize'],
        ),
      ),
    );
  }
}

class _MockTeacherAlirezaAuthController extends AuthController {
  _MockTeacherAlirezaAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'teacher',
      session: AuthSessionResult(
        accessToken: 'tok-123',
        refreshToken: 'ref-123',
        tenant: TenantContextModel(
          tenantId: 'ten-default',
          brandName: 'آموزشگاه هنرهای تجسمی سیب',
        ),
        user: SessionUserModel(
          userId: 'tch-01',
          fullName: 'استاد علیرضا کاظمی',
          phoneNumber: '09121110001',
          role: 'teacher',
          capabilities: ['attendance.mark', 'attendance.finalize'],
        ),
      ),
    );
  }
}

void main() {
  group('App Phase 3 — Teacher Shell & Attendance Tests', () {
    final academicRepo = AcademicRepository.instance;

    setUp(() {
      academicRepo.resetForTesting();
      final course1 = academicRepo.addCourse(
        title: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        code: 'CRS-01',
        description: '',
        syllabus: '',
      );
      final teacher1 = academicRepo.addTeacher(
        fullName: 'استاد علیرضا کاظمی',
        mobile: '09121110001',
      );
      academicRepo.addClassGroup(
        courseId: course1.id,
        teacherId: teacher1.id,
        teacherName: teacher1.fullName,
        title: 'کلاس تصویرسازی دیجیتال گروه ۱',
        code: 'CLS-101',
        capacity: 15,
        startDateJalali: '۱۴۰۵/۰۱/۱۵',
        durationHours: 36,
        roomName: 'اتاق ۱ (دیجیتال)',
        syllabus: '',
        schedulePatterns: [],
      );

      final teacherMaryam = academicRepo.addTeacher(
        fullName: 'استاد مریم شریفی',
        mobile: '09122223344',
      );
      final maryamCourse = academicRepo.addCourse(
        title: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
        code: 'CRS-02',
        description: '',
        syllabus: '',
      );
      academicRepo.addClassGroup(
        courseId: maryamCourse.id,
        teacherId: teacherMaryam.id,
        teacherName: teacherMaryam.fullName,
        title: 'کلاس انیمیشن مریم شریفی',
        code: 'CLS-102',
        capacity: 15,
        startDateJalali: '۱۴۰۵/۰۱/۱۵',
        durationHours: 36,
        roomName: 'اتاق انیمیشن',
        syllabus: '',
        schedulePatterns: [],
      );
    });

    testWidgets(
        'TeacherAttendanceScreen renders class and mark-all-present button',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockTeacherAlirezaAuthController(),
            ),
            attendanceControllerProvider.overrideWith(
              (ref) => AttendanceController(AttendanceRepository(ApiClient(),
                  LocalAppDatabase(AppDatabase(NativeDatabase.memory())))),
            ),
            safetyAlertControllerProvider.overrideWith(
              (ref) => _NoopSafetyAlertController(),
            ),
          ],
          child: const MaterialApp(
            home: TeacherAttendanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('تصویرسازی'), findsWidgets);
      expect(find.text('حاضر برای همه'), findsOneWidget);
      expect(find.text('مهمان جبرانی'), findsOneWidget);
      expect(find.text('ثبت ژورنال و تایید نهایی'), findsOneWidget);
    });

    testWidgets(
        'TeacherAttendanceScreen dynamically loads active class and students for logged-in teacher Maryam Sharifi',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            attendanceControllerProvider.overrideWith(
              (ref) => AttendanceController(AttendanceRepository(ApiClient(),
                  LocalAppDatabase(AppDatabase(NativeDatabase.memory())))),
            ),
            authControllerProvider.overrideWith(
              (ref) => _MockTeacherMaryamAuthController(),
            ),
            safetyAlertControllerProvider.overrideWith(
              (ref) => _NoopSafetyAlertController(),
            ),
          ],
          child: const MaterialApp(
            home: TeacherAttendanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify teacher context header
      expect(find.textContaining('مریم شریفی'), findsWidgets);
      // Verify her active course
      expect(find.textContaining('کارگاه ساخت انیمیشن دوبعدی کودکان'),
          findsWidgets);
      // Verify enrolled student specific to Maryam's animation class
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);
      expect(find.text('سوگل مرادی'), findsOneWidget);
    });

    testWidgets(
        'TeacherAttendanceScreen filters students list using search bar',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockTeacherAlirezaAuthController(),
            ),
            attendanceControllerProvider.overrideWith(
              (ref) => AttendanceController(AttendanceRepository(ApiClient(),
                  LocalAppDatabase(AppDatabase(NativeDatabase.memory())))),
            ),
            safetyAlertControllerProvider.overrideWith(
              (ref) => _NoopSafetyAlertController(),
            ),
          ],
          child: const MaterialApp(
            home: TeacherAttendanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سارا محمدی'), findsOneWidget);
      expect(find.text('کیان علیزاده'), findsOneWidget);

      // Search for specific student
      await tester.enterText(find.byType(TextField), 'روژان');
      await tester.pumpAndSettle();

      expect(find.text('روژان بهرامی'), findsOneWidget);
      expect(find.text('سارا محمدی'), findsNothing);
    });

    test('AttendanceController updates individual status and adds makeup guest',
        () {
      final client = ApiClient();
      final repository = AttendanceRepository(
          client, LocalAppDatabase(AppDatabase(NativeDatabase.memory())));
      final controller = AttendanceController(repository);

      expect(controller.state.activeSession, isNotNull);
      expect(controller.state.activeSession!.students.length, 20);

      // Change first student to Absent
      controller.updateStudentStatus('std-1', StudentAttendanceStatus.absent);
      expect(controller.state.activeSession!.students.first.status,
          StudentAttendanceStatus.absent);

      // Add a makeup guest student
      controller.addMakeupGuest('آرمین رضایی');
      expect(controller.state.activeSession!.students.length, 21);
      expect(controller.state.activeSession!.students.last.isMakeupGuest, true);

      // Mark all present
      controller.markAllPresent();
      expect(controller.state.activeSession!.students.first.status,
          StudentAttendanceStatus.present);
    });

    test('AttendanceController submits and confirms session with journal',
        () async {
      final client = ApiClient();
      final repository = AttendanceRepository(
          client, LocalAppDatabase(AppDatabase(NativeDatabase.memory())));
      final controller = AttendanceController(repository);

      final result = await controller.submitAttendanceAndConfirm(
        'مبحث رنگ‌شناسی دیجیتال',
        'رنگ‌آمیزی طرح اولیه کاراکتر',
      );

      expect(result.isSuccess, true);
      expect(controller.state.isConfirmedSuccess, true);
    });
  });
}
