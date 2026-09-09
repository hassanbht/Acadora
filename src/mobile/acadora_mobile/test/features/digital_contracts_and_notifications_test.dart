import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/digital_enrollment_contract_screen.dart';
import 'package:acadora_mobile/features/b2c/student_self_service_requests_screen.dart';
import 'package:acadora_mobile/features/evaluations/holistic_progress_report_screen.dart';
import 'package:acadora_mobile/features/messaging/notification_center_screen.dart';
import 'package:acadora_mobile/features/staff/teacher_contract_management_screen.dart';

void main() {
  group('TeacherContractManagementScreen Tests', () {
    testWidgets('Renders teacher contract details and payroll model', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: TeacherContractManagementScreen(
            sampleContract: TeacherContractModel(
              id: 'ctr-test-1',
              teacherName: 'مدرس آزمایشی',
              payrollModel: 'ترکیبی (پایه ثابت + جلسه‌ای)',
              baseSalaryTomans: 1000000,
              perSessionRateTomans: 100000,
              revenueSharePercentage: 10.0,
              iban: 'IR000000000000000000000000',
              effectiveFrom: DateTime(2025, 1, 1),
            ),
          ),
        ),

              ),
            );

      expect(find.text('قرارداد مالی و مدل دستمزد مدرس'), findsOneWidget);
      expect(find.text('مدرس آزمایشی'), findsOneWidget);
      expect(find.text('ترکیبی (پایه ثابت + جلسه‌ای)'), findsOneWidget);
      expect(find.text('قرارداد فعال'), findsOneWidget);
    });
  });

  group('NotificationCenterScreen Tests', () {
    testWidgets('Renders notifications and marks all as read', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: NotificationCenterScreen(),
        ),
      
              ),
            );

      expect(find.text('صندوق اعلان‌ها و پیام‌های سیستمی'), findsOneWidget);
      expect(find.text('تأیید پرداخت و صدور فاکتور'), findsOneWidget);

      // Tap read all
      await tester.tap(find.byIcon(Icons.done_all));
      await tester.pump();

      expect(find.text('تمامی اعلان‌ها به عنوان خوانده‌شده علامت‌گذاری شدند.'), findsOneWidget);
    });
  });

  group('StudentSelfServiceRequestsScreen Tests', () {
    testWidgets('Renders requests list and submits new request', (tester) async {
      String? submittedType;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: StudentSelfServiceRequestsScreen(
            onSubmitRequest: (type, reason) {
              submittedType = type;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('درخواست‌های سلف‌سرویس والدین و هنرجو'), findsOneWidget);
      expect(find.text('مرخصی و غیبت موجه'), findsWidgets);

      // Open create dialog
      await tester.tap(find.text('ثبت درخواست جدید'));
      await tester.pumpAndSettle();

      expect(find.text('ثبت درخواست اداری / آموزشی جدید'), findsOneWidget);

      // Enter reason and submit
      await tester.enterText(find.byType(TextField).first, 'علت غیبت موجه بیماری');
      await tester.tap(find.text('ارسال درخواست'));
      await tester.pumpAndSettle();

      expect(submittedType, equals('مرخصی و غیبت موجه'));
    });
  });

  group('DigitalEnrollmentContractScreen Tests', () {
    testWidgets('Renders terms, accepts checkbox and signs contract', (tester) async {
      String? signedNationalCode;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: DigitalEnrollmentContractScreen(
            onSignContract: (code) {
              signedNationalCode = code;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('قرارداد الکترونیکی و تعهدنامه ثبت‌نام'), findsOneWidget);
      expect(find.textContaining('CTR-1405-9B2A41'), findsOneWidget);

      // Check checkbox
      final checkbox = find.byType(Checkbox);
      await tester.ensureVisible(checkbox);
      await tester.pumpAndSettle();
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      // Tap sign
      final signBtn = find.text('ثبت امضای دیجیتال و تایید قرارداد');
      await tester.ensureVisible(signBtn);
      await tester.pumpAndSettle();
      await tester.tap(signBtn);
      await tester.pumpAndSettle();

      expect(signedNationalCode, equals('0010345671'));
      expect(find.text('این سند با موفقیت به صورت الکترونیکی امضا شد'), findsOneWidget);
    });
  });

  group('HolisticProgressReportScreen Tests', () {
    testWidgets('Renders student progress report card and downloads PDF', (tester) async {
      bool downloaded = false;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: HolisticProgressReportScreen(
            sampleReport: HolisticReportCardModel(
              studentName: 'دانش‌آموز آزمایشی',
              termTitle: 'ترم آزمایشی',
              courseTitle: 'دوره آزمایشی',
              instructorName: 'مدرس آزمایشی',
              attendedHours: 10,
              absenceCount: 0,
              completedProjects: 1,
              overallGrade: 'خیلی خوب (الف)',
              gpa: 90,
              subjects: [
                SubjectGradeModel(subject: 'خلاقیت و کانسپت‌آرت کاراکتر', score: 90),
              ],
              teacherNarrative: 'یادداشت آزمایشی مدرس.',
            ),
            onDownloadPdf: () {
              downloaded = true;
            },
          ),
        ),

              ),
            );

      expect(find.text('کارنامه جامع ارزیابی پایان‌ترم'), findsOneWidget);
      expect(find.textContaining('دانش‌آموز آزمایشی'), findsWidgets);
      expect(find.text('خیلی خوب (الف)'), findsOneWidget);
      expect(find.text('خلاقیت و کانسپت‌آرت کاراکتر'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.picture_as_pdf));
      await tester.pump();

      expect(downloaded, isTrue);
    });
  });
}