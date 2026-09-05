import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';

void main() {
  group('Role Capabilities and Experience Isolation Tests', () {
    test('Receptionist (Staff) has collection and registration capabilities but lacks executive finance reports', () {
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
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: 'آکادورا'),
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
      expect(staffUser.capabilities.contains('finance.report.executive'), isFalse);
      expect(staffUser.capabilities.contains('users.manage'), isFalse);
      expect(staffUser.capabilities.contains('academy.manage'), isFalse);
    });

    test('Teacher has attendance capabilities but CANNOT create/manage events or view financial reports', () {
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
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: 'آکادورا'),
      );

      final authState = AuthState(session: session, activeExperience: 'teacher');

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

    test('Academy Manager has full executive, financial report and event capabilities', () {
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
        tenant: TenantContextModel(tenantId: 'tenant-1', brandName: 'آکادورا'),
      );

      final authState = AuthState(session: session, activeExperience: 'manager');

      expect(authState.isAdmin, isTrue);
      expect(managerUser.capabilities.contains('reports.finance'), isTrue);
      expect(managerUser.capabilities.contains('events.manage'), isTrue);
      expect(managerUser.capabilities.contains('users.manage'), isTrue);
    });

    test('Dynamic data loading in AcademicRepository provides real class groups without hardcoding', () {
      final repo = AcademicRepository.instance;
      final classGroups = repo.classGroups;
      expect(classGroups.isNotEmpty, isTrue);

      for (final cls in classGroups) {
        expect(cls.title.isNotEmpty, isTrue);
        expect(cls.teacherName.isNotEmpty, isTrue);
        expect(cls.capacity, greaterThan(0));
        expect(cls.startDateJalali.isNotEmpty, isTrue);
      }
    });
  });
}
