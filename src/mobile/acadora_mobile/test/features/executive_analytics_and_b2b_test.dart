import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/analytics/churn_prediction_radar_screen.dart';
import 'package:acadora_mobile/features/analytics/executive_bi_dashboard_screen.dart';
import 'package:acadora_mobile/features/b2b/corporate_enrollment_screen.dart';
import 'package:acadora_mobile/features/b2b/data/corporate_repository.dart';
import 'package:acadora_mobile/features/equipment/equipment_loan_manager_screen.dart';
import 'package:acadora_mobile/features/feedback/nps_analytics_report_screen.dart';

/// جلوگیری از فراخوانی شبکه واقعی در تست ویجت — پاسخ ساختگی مطابق قرارداد API واقعی
class _FakeCorporateRepository extends CorporateRepository {
  _FakeCorporateRepository() : super(ApiClient());

  @override
  Future<Result<CorporateOrganizationModel>> createOrganization({
    required String orgName,
    required String registrationNumber,
    required String contactPhone,
    String? email,
  }) async {
    return Result.success(CorporateOrganizationModel(id: 'org-fake-1', orgName: orgName));
  }

  @override
  Future<Result<CorporateContractModel>> calculateShares({
    required String organizationId,
    required String contractTitle,
    required double employerSharePercentage,
    required double employeeSharePercentage,
    required int maxStudentsQuota,
    required int totalTuitionTomans,
  }) async {
    return Result.success(CorporateContractModel(contractId: 'contract-fake-1'));
  }

  @override
  Future<Result<BulkEnrollResultModel>> bulkEnroll({
    required String corporateContractId,
    required String classGroupId,
    required List<String> employeeNames,
    required int totalAmountTomans,
  }) async {
    return Result.success(BulkEnrollResultModel(
      corporateContractId: corporateContractId,
      classGroupId: classGroupId,
      enrolledCount: employeeNames.length,
      totalSponsorshipTomans: totalAmountTomans,
      status: 'Enrolled',
      message: '${employeeNames.length} نفر با موفقیت ثبت‌نام شدند',
    ));
  }
}

void main() {
  group('ExecutiveBiDashboardScreen Tests', () {
    testWidgets('Renders KPI cards and course profitability breakdown', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ExecutiveBiDashboardScreen(),
        ),
      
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
        ProviderScope(
                child: MaterialApp(
          home: ChurnPredictionRadarScreen(
            sampleAlerts: [
              ChurnRiskAlertModel(
                studentId: 'st-risk-1',
                studentName: 'دانش‌آموز آزمایشی',
                courseName: 'دوره آزمایشی',
                riskLevel: 'Critical',
                consecutiveAbsences: 3,
                attendanceRatePercent: 45,
                overdueDays: 14,
                warningReasons: const ['دلیل آزمایشی'],
                recommendedAction: 'اقدام نگهداشت و تماس کارشناس',
              ),
            ],
            onTriggerIntervention: (id, action) {
              actionStudentId = id;
            },
          ),
        ),

              ),
            );

      expect(find.text('پایش هوشمند سیگنال‌های ریزش هنرجو'), findsOneWidget);
      expect(find.text('دانش‌آموز آزمایشی'), findsOneWidget);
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
        ProviderScope(
          overrides: [
            corporateRepositoryProvider.overrideWithValue(_FakeCorporateRepository()),
          ],
          child: MaterialApp(
            home: CorporateEnrollmentScreen(
              onCompleteEnrollment: (count, total) {
                submittedEmployeeCount = count;
              },
            ),
          ),
        ),
      );

      expect(find.text('ثبت‌نام سازمانی و قرارداد B2B2C'), findsOneWidget);
      expect(find.text('شرکت فناوران همراه پویا'), findsOneWidget);

      // Add a new employee
      await tester.enterText(find.widgetWithText(TextField, 'نام و نام خانوادگی کارمند / پرسنل'), 'مهندس سهراب سپهری');
      await tester.tap(find.text('افزودن'));
      await tester.pump();

      expect(find.text('مهندس سهراب سپهری'), findsOneWidget);

      // Provide class group id (required by real bulk-enroll API contract)
      await tester.enterText(find.widgetWithText(TextField, 'شناسه گروه کلاسی (Class Group ID)'), 'cg-fake-01');

      // Complete enrollment
      final submitBtn = find.text('تأیید ثبت‌نام سازمانی و صدور فاکتور B2B');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submittedEmployeeCount, equals(1)); // employees now start empty; only the one added
    });
  });

  group('EquipmentLoanManagerScreen Tests', () {
    testWidgets('Renders active loans and checkouts new equipment', (tester) async {
      String? checkedOutCode;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            equipmentLoanListProvider.overrideWith((ref) {
              final notifier = EquipmentLoanListNotifier();
              notifier.addLoan(EquipmentLoanItemModel(
                id: 'loan-test-1',
                assetName: 'قلم نوری آزمایشی',
                assetCode: 'EQ-WAC-01',
                borrowerName: 'دانش‌آموز آزمایشی',
                borrowedDate: DateTime.now().subtract(const Duration(days: 10)),
                dueDate: DateTime.now().subtract(const Duration(days: 3)),
                isOverdue: true,
              ));
              return notifier;
            }),
          ],
                child: MaterialApp(
          home: EquipmentLoanManagerScreen(
            onCheckout: (code, borrower) {
              checkedOutCode = code;
            },
          ),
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

      await tester.enterText(find.widgetWithText(TextField, 'کد بارکد / شناسه تجهیز'), 'EQ-WAC-02');
      await tester.enterText(find.widgetWithText(TextField, 'نام هنرجو / امانت‌گیرنده'), 'دانش‌آموز آزمایشی دو');
      await tester.tap(find.text('ثبت تحویل امانت'));
      await tester.pumpAndSettle();

      expect(checkedOutCode, equals('EQ-WAC-02'));
    });
  });

  group('NpsAnalyticsReportScreen Tests', () {
    testWidgets('Renders NPS gauge, percentages, and teacher rankings', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: NpsAnalyticsReportScreen(
            npsScore: 68,
            totalReviews: 142,
            promotersPercent: 76.1,
            passivesPercent: 18.3,
            detractorsPercent: 5.6,
            teacherRatings: [
              TeacherNpsRatingModel(teacherName: 'مدرس آزمایشی', averageRating: 9.4, reviewsCount: 52),
            ],
          ),
        ),

              ),
            );

      expect(find.text('شاخص خالص ترویج‌کنندگان (NPS)'), findsOneWidget);
      expect(find.text('+۶۸'), findsOneWidget);
      expect(find.text('سطح عالی 🌟'), findsOneWidget);
      expect(find.text('مدرس آزمایشی'), findsOneWidget);
    });
  });
}