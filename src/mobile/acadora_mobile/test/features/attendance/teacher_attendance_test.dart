import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/attendance/presentation/teacher_attendance_screen.dart';
import 'package:acadora_mobile/features/attendance/application/attendance_controller.dart';
import 'package:acadora_mobile/features/attendance/data/attendance_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  group('App Phase 3 — Teacher Shell & Attendance Tests', () {
    testWidgets('TeacherAttendanceScreen renders class and mark-all-present button', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: TeacherAttendanceScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تصویرسازی و نقاشی دیجیتال پیشرفته'), findsOneWidget);
      expect(find.text('حاضر برای همه'), findsOneWidget);
      expect(find.text('مهمان جبرانی'), findsOneWidget);
      expect(find.text('ثبت ژورنال و تایید نهایی'), findsOneWidget);
    });

    test('AttendanceController updates individual status and adds makeup guest', () {
      final client = ApiClient();
      final repository = AttendanceRepository(client, LocalAppDatabase(AppDatabase(NativeDatabase.memory())));
      final controller = AttendanceController(repository);

      expect(controller.state.activeSession, isNotNull);
      expect(controller.state.activeSession!.students.length, 20);

      // Change first student to Absent
      controller.updateStudentStatus('std-1', StudentAttendanceStatus.absent);
      expect(controller.state.activeSession!.students.first.status, StudentAttendanceStatus.absent);

      // Add a makeup guest student
      controller.addMakeupGuest('آرمین رضایی');
      expect(controller.state.activeSession!.students.length, 21);
      expect(controller.state.activeSession!.students.last.isMakeupGuest, true);

      // Mark all present
      controller.markAllPresent();
      expect(controller.state.activeSession!.students.first.status, StudentAttendanceStatus.present);
    });

    test('AttendanceController submits and confirms session with journal', () async {
      final client = ApiClient();
      final repository = AttendanceRepository(client, LocalAppDatabase(AppDatabase(NativeDatabase.memory())));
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
