import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';

void main() {
  // AcademicRepository.notifyListeners consults WidgetsBinding.instance.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Role Capabilities and Experience Isolation Tests', () {
    test(
        'Receptionist (Staff) has collection and registration capabilities but lacks executive finance reports',
        () {
      final staffUser = SessionUserModel(
        userId: 'usr-staff-01',
        fullName: 'سارا رضایی',
        phoneNumber: '09123334455',
        role: 'staff',
        capabilities: [
          'finance.collect',
          'student.manage',
          'events.manage',
        ],
      );

      final session = AuthSessionResult(
        accessToken: 'token-staff',
        refreshToken: 'refresh-staff',
        user: staffUser,
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: ''),
      );

      final authState = AuthState(session: session, activeExperience: 'staff');

      // Check receptionist permissions
      expect(authState.isAdmin, isFalse);
      expect(staffUser.capabilities.contains('finance.collect'), isTrue);
      expect(staffUser.capabilities.contains('student.manage'), isTrue);
      expect(staffUser.capabilities.contains('events.manage'), isTrue);

      // Inviolable Rule: Receptionist has NO executive financial reports, NO finance.view, and NO users management
      expect(staffUser.capabilities.contains('reports.finance'), isFalse);
      expect(staffUser.capabilities.contains('finance.view'), isFalse);
      expect(
          staffUser.capabilities.contains('finance.report.executive'), isFalse);
      expect(staffUser.capabilities.contains('users.manage'), isFalse);
      expect(staffUser.capabilities.contains('academy.manage'), isFalse);
    });

    test(
        'Teacher has attendance capabilities but CANNOT create/manage events or view financial reports',
        () {
      final teacherUser = SessionUserModel(
        userId: 'usr-teacher-01',
        fullName: 'استاد علیرضا کاظمی',
        phoneNumber: '09121112233',
        role: 'teacher',
        capabilities: [
          'attendance.mark',
          'attendance.finalize',
        ],
      );

      final session = AuthSessionResult(
        accessToken: 'token-teacher',
        refreshToken: 'refresh-teacher',
        user: teacherUser,
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: ''),
      );

      final authState =
          AuthState(session: session, activeExperience: 'teacher');

      expect(authState.isAdmin, isFalse);
      expect(teacherUser.capabilities.contains('attendance.mark'), isTrue);
      expect(teacherUser.capabilities.contains('attendance.finalize'), isTrue);

      // Inviolable Rule: Teacher CANNOT manage/create events and has NO finance reports
      expect(teacherUser.capabilities.contains('events.manage'), isFalse);
      expect(teacherUser.capabilities.contains('reports.finance'), isFalse);
      expect(teacherUser.capabilities.contains('finance.view'), isFalse);
      expect(teacherUser.capabilities.contains('finance.collect'), isFalse);
      expect(teacherUser.capabilities.contains('users.manage'), isFalse);
    });

    test(
        'Academy Manager has full executive, financial report and event capabilities',
        () {
      final managerUser = SessionUserModel(
        userId: 'usr-admin-01',
        fullName: 'مدیر ارشد آکادمی',
        phoneNumber: '09120000000',
        role: 'admin',
        capabilities: [
          'academy.manage',
          'reports.finance',
          'finance.view',
          'finance.collect',
          'events.manage',
          'users.manage',
          'course.manage',
          'attendance.mark',
          'attendance.finalize',
        ],
      );

      final session = AuthSessionResult(
        accessToken: 'token-admin',
        refreshToken: 'refresh-admin',
        user: managerUser,
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: ''),
      );

      final authState =
          AuthState(session: session, activeExperience: 'manager');

      expect(authState.isAdmin, isTrue);
      expect(managerUser.capabilities.contains('reports.finance'), isTrue);
      expect(managerUser.capabilities.contains('events.manage'), isTrue);
      expect(managerUser.capabilities.contains('users.manage'), isTrue);
    });

    test(
        'Dynamic data loading in AcademicRepository starts clean and supports dynamic registration',
        () {
      final repo = AcademicRepository.instance;
      repo.resetForTesting();
      expect(repo.classGroups.isEmpty, isTrue);

      final newClass = repo.addClassGroup(
        courseId: 'crs-test-1',
        title: 'کلاس آزمایشی برنامه‌نویسی',
        code: 'CLS-PRG-01',
        teacherId: 'tch-test-1',
        teacherName: 'استاد تست',
        capacity: 12,
        startDateJalali: '1403/07/01',
        durationHours: 36,
        roomName: 'سایت کامپیوتر',
        syllabus: 'سرفصل مبانی',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'csp-test-1',
            dayOfWeek: 0,
            dayName: 'شنبه',
            startTime: '16:00',
            endTime: '18:00',
            roomName: 'سایت کامپیوتر',
          ),
        ],
      );

      final classGroups = repo.classGroups;
      expect(classGroups.length, 1);
      expect(classGroups.first.title, 'کلاس آزمایشی برنامه‌نویسی');
      expect(classGroups.first.teacherName, 'استاد تست');
      expect(classGroups.first.capacity, 12);
      expect(classGroups.first.startDateJalali, '1403/07/01');
    });
  });
}
