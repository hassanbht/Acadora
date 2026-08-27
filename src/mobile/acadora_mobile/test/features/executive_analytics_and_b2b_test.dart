import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/analytics/churn_prediction_radar_screen.dart';
import 'package:acadora_mobile/features/analytics/executive_bi_dashboard_screen.dart';
import 'package:acadora_mobile/features/b2b/corporate_enrollment_screen.dart';
import 'package:acadora_mobile/features/equipment/equipment_loan_manager_screen.dart';
import 'package:acadora_mobile/features/feedback/nps_analytics_report_screen.dart';

void main() {
  group('ExecutiveBiDashboardScreen Tests', () {
    testWidgets('Renders KPI cards and course profitability breakdown', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ExecutiveBiDashboardScreen(),
        ),
      );

      expect(find.text('داشبورد هوش تجاری و تحلیل مدیر'), findsOneWidget);
      expect(find.text('درآمد کل دوره'), findsOneWidget);
      expect(find.text('سود خالص عملیاتی'), findsOneWidget);
      expect(find.text('تصویرسازی دیجیتال پیشرفته'), findsOneWidget);
    });
  });

  group('ChurnPredictionRadarScreen Tests', () {
    testWidgets('Renders churn risk alerts and triggers intervention', (tester) async {
      String? actionStudentId;

      await tester.pumpWidget(
        MaterialApp(
          home: ChurnPredictionRadarScreen(
            onTriggerIntervention: (id, action) {
              actionStudentId = id;
            },
          ),
        ),
      );

      expect(find.text('پایش هوشمند سیگنال‌های ریزش هنرجو'), findsOneWidget);
      expect(find.text('کیان رضایی'), findsOneWidget);
      expect(find.text('ریسک بحرانی ریزش'), findsOneWidget);

      // Tap intervention
      final actionBtn = find.text('اقدام نگهداشت و تماس کارشناس').first;
      await tester.tap(actionBtn);
      await tester.pump();

      expect(actionStudentId, equals('st-risk-1'));
    });
  });

  group('CorporateEnrollmentScreen Tests', () {
    testWidgets('Adds employee and completes corporate bulk enrollment', (tester) async {
      int? submittedEmployeeCount;

      await tester.pumpWidget(
        MaterialApp(
          home: CorporateEnrollmentScreen(
            onCompleteEnrollment: (count, total) {
              submittedEmployeeCount = count;
            },
          ),
        ),
      );

      expect(find.text('ثبت‌نام سازمانی و قرارداد B2B2C'), findsOneWidget);
      expect(find.text('شرکت فناوران همراه پویا'), findsOneWidget);

      // Add a new employee
      await tester.enterText(find.byType(TextField), 'مهندس سهراب سپهری');
      await tester.tap(find.text('افزودن'));
      await tester.pump();

      expect(find.text('مهندس سهراب سپهری'), findsOneWidget);

      // Complete enrollment
      final submitBtn = find.text('تأیید ثبت‌نام سازمانی و صدور فاکتور B2B');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submittedEmployeeCount, equals(4)); // 3 original + 1 added
    });
  });

  group('EquipmentLoanManagerScreen Tests', () {
    testWidgets('Renders active loans and checkouts new equipment', (tester) async {
      String? checkedOutCode;

      await tester.pumpWidget(
        MaterialApp(
          home: EquipmentLoanManagerScreen(
            onCheckout: (code, borrower) {
              checkedOutCode = code;
            },
          ),
        ),
      );

      expect(find.text('مدیریت امانت تجهیزات و قلم‌های نوری'), findsOneWidget);
      expect(find.textContaining('EQ-WAC-01'), findsOneWidget);
      expect(find.text('دارای دیرکرد عودت'), findsOneWidget);

      // Open checkout dialog
      await tester.tap(find.text('امانت جدید'));
      await tester.pumpAndSettle();

      expect(find.text('ثبت امانت جدید تجهیزات کارگاهی'), findsOneWidget);

      await tester.tap(find.text('ثبت تحویل امانت'));
      await tester.pumpAndSettle();

      expect(checkedOutCode, equals('EQ-WAC-02'));
    });
  });

  group('NpsAnalyticsReportScreen Tests', () {
    testWidgets('Renders NPS gauge, percentages, and teacher rankings', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: NpsAnalyticsReportScreen(),
        ),
      );

      expect(find.text('شاخص خالص ترویج‌کنندگان (NPS)'), findsOneWidget);
      expect(find.text('+۶۸'), findsOneWidget);
      expect(find.text('سطح عالی 🌟'), findsOneWidget);
      expect(find.text('استاد علیرضا بهرامی'), findsOneWidget);
    });
  });
}
