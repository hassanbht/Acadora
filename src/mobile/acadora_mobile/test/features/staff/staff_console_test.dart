import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/experiences/shells.dart';
import 'package:acadora_mobile/features/staff/presentation/widgets/omnisearch_dialog.dart';
import 'package:acadora_mobile/features/staff/presentation/widgets/quick_enrollment_wizard_dialog.dart';
import 'package:acadora_mobile/features/staff/application/staff_controller.dart';
import 'package:acadora_mobile/features/staff/data/staff_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 9 — Staff Console, Omnisearch & Quick Enrollment Tests', () {
    testWidgets('StaffShell renders omnisearch bar and quick action cards', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: StaffShell(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کنسول منشی و پذیرش — آکادورا'), findsOneWidget);
      expect(find.text('Ctrl + K'), findsOneWidget);
      expect(find.text('ثبت‌نام سریع هنرجو'), findsOneWidget);
      expect(find.text('پرونده ۳۶۰ درجه'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.text('داشبورد عملیاتی امروز'), findsOneWidget);
    });

    testWidgets('OmnisearchDialog searches items and filters by keyword', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: OmnisearchDialog(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);
      expect(find.text('مهندس علیرضا کاظمی'), findsOneWidget);

      // Search for specific student
      await tester.enterText(find.byType(TextField), 'آوا');
      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
    });

    test('StaffController loads 360 profile and executes quick enrollment', () async {
      final client = ApiClient();
      final repository = StaffRepository(client);
      final controller = StaffController(repository);

      await controller.loadStudent360('std-101');

      expect(controller.state.selectedStudent360, isNotNull);
      expect(controller.state.selectedStudent360!.fullName, 'آوا کاظمی');
      expect(controller.state.selectedStudent360!.nationalCode, '۰۰۱۲۳۴۵۶۷۸');
      expect(controller.state.selectedStudent360!.financialBalanceTomans, -1200000);

      // Execute quick enrollment
      final enrollResult = await controller.quickEnroll(
        studentId: 'std-101',
        classId: 'cls-1',
        discountTomans: 200000,
        paymentMethod: 'pos',
      );

      expect(enrollResult.isSuccess, true);
      expect(controller.state.isEnrollmentSuccess, true);
    });
  });
}
