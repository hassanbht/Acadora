import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/ai/academy_ai_copilot_screen.dart';
import 'package:acadora_mobile/features/ai/data/ai_copilot_repository.dart';
import 'package:acadora_mobile/features/finance/inter_branch_settlement_screen.dart';
import 'package:acadora_mobile/features/public/public_academy_showcase_screen.dart';
import 'package:acadora_mobile/features/scheduling/smart_schedule_optimizer_screen.dart';
import 'package:acadora_mobile/features/scheduling/data/smart_schedule_repository.dart';
import 'package:acadora_mobile/features/security/security_audit_vault_screen.dart';

/// جلوگیری از فراخوانی شبکه واقعی در تست‌های ویجت — پاسخ ساختگی مطابق قرارداد API واقعی
class _FakeAiCopilotRepository extends AiCopilotRepository {
  _FakeAiCopilotRepository() : super(ApiClient());

  @override
  Future<Result<CopilotQueryResultModel>> query(String query) async {
    if (query.contains('بدهکار') ||
        query.contains('شهریه') ||
        query.contains('مالی')) {
      return Result.success(CopilotQueryResultModel(
        query: query,
        category: 'Finance',
        response:
            'بر اساس داده واقعی سامانه، در حال حاضر ۱۷ میلیون تومان بدهی معوق ثبت شده است.',
        generatedAtUtc: DateTime.now().toUtc(),
      ));
    }
    return Result.success(CopilotQueryResultModel(
      query: query,
      category: 'General',
      response: 'پاسخ آزمایشی دستیار هوشمند.',
      generatedAtUtc: DateTime.now().toUtc(),
    ));
  }
}

class _FakeSmartScheduleRepository extends SmartScheduleRepository {
  _FakeSmartScheduleRepository() : super(ApiClient());

  @override
  Future<Result<ScheduleSuggestionResultModel>> suggestSlots({
    required String teacherPersonId,
    required String branchId,
    String? roomId,
    required int desiredDurationMinutes,
    int? maxResults,
  }) async {
    return Result.success(ScheduleSuggestionResultModel(
      teacherPersonId: teacherPersonId,
      roomId: roomId,
      suggestedSlots: [
        SuggestedScheduleSlotModel(
          dayOfWeek: 'Monday',
          startTime: '16:00',
          endTime: '18:00',
          conflictFree: true,
          score: 98.2,
        ),
      ],
      message:
          'اسلات‌های زمانی پیشنهادی بدون تداخل با برنامه واقعی استاد/اتاق محاسبه شد',
    ));
  }
}

void main() {
  group('AcademyAiCopilotScreen Tests', () {
    testWidgets('Renders quick prompt chips and sends query to copilot',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiCopilotRepositoryProvider
                .overrideWithValue(_FakeAiCopilotRepository()),
          ],
          child: const MaterialApp(
            home: AcademyAiCopilotScreen(),
          ),
        ),
      );

      expect(find.text('دستیار هوشمند و کوپایلوت مدیریت'), findsOneWidget);
      expect(find.text('وضعیت مطالبات و بدهکاران شهریه'), findsOneWidget);

      // Tap quick prompt
      await tester.tap(find.text('وضعیت مطالبات و بدهکاران شهریه'));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('۱۷ میلیون تومان بدهی'), findsOneWidget);
    });
  });

  group('SmartScheduleOptimizerScreen Tests', () {
    testWidgets('Renders optimizer score and applies conflict-free schedule',
        (tester) async {
      bool applied = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            smartScheduleRepositoryProvider
                .overrideWithValue(_FakeSmartScheduleRepository()),
          ],
          child: MaterialApp(
            home: SmartScheduleOptimizerScreen(
              onApplySchedule: () {
                applied = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('بهینه‌سازی هوشمند تقویم و زمان‌بندی'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'شناسه استاد (Teacher ID)'), 'tch-01');
      await tester.tap(find.text('دریافت پیشنهاد هوشمند اسلات'));
      await tester.pump();
      await tester.pump();

      expect(find.text('امتیاز بهینگی: ۹۸.۲٪'), findsOneWidget);

      final applyBtn = find.text('تأیید و اعمال زمان‌بندی بهینه در تقویم');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pump();

      expect(applied, isTrue);
    });
  });

  group('PublicAcademyShowcaseScreen Tests', () {
    testWidgets('Renders showcase banner and triggers direct registration',
        (tester) async {
      bool registered = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: PublicAcademyShowcaseScreen(
              onRegisterDirectly: () {
                registered = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('ویترین و پورتال عمومی آکادمی'), findsOneWidget);
      expect(find.text('آکادمی هنر و فناوری‌های نوین '), findsOneWidget);
      expect(find.text('دوره جامع کانسپت‌آرت و تصویرسازی دیجیتال'),
          findsOneWidget);

      final regBtn = find.text('ثبت‌نام آنلاین مستقیم هنرجوی جدید');
      await tester.ensureVisible(regBtn);
      await tester.pumpAndSettle();
      await tester.tap(regBtn);
      await tester.pump();

      expect(registered, isTrue);
    });
  });

  group('InterBranchSettlementScreen Tests', () {
    testWidgets('Renders inter-branch ledger and opens student transfer dialog',
        (tester) async {
      String? transferredStudent;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: InterBranchSettlementScreen(
              onTransferStudent: (name, from, to, credits) {
                transferredStudent = name;
              },
            ),
          ),
        ),
      );

      expect(find.text('تراز و تسویه حساب‌های بین‌شعبه‌ای'), findsOneWidget);
      expect(find.textContaining('سعادت‌آباد'), findsWidgets);

      // Open transfer dialog
      await tester.tap(find.text('انتقال هنرجو به شعبه دیگر'));
      await tester.pumpAndSettle();

      expect(find.text('انتقال پرونده هنرجو بین شعب'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'نام هنرجو'), 'دانش‌آموز آزمایشی');
      await tester.tap(find.text('تأیید انتقال و تسویه بین‌شعبه‌ای'));
      await tester.pumpAndSettle();

      expect(transferredStudent, equals('دانش‌آموز آزمایشی'));
    });
  });

  group('SecurityAuditVaultScreen Tests', () {
    testWidgets('Renders security alerts and resolves warning', (tester) async {
      String? resolvedAlertId;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: SecurityAuditVaultScreen(
              onResolveAlert: (id) {
                resolvedAlertId = id;
              },
            ),
          ),
        ),
      );

      expect(find.text('گاوصندوق ممیزی امنیتی و ضدتقلب'), findsOneWidget);
      expect(find.textContaining('Geofence Mismatch'), findsOneWidget);

      // Tap resolve
      final resolveBtn = find.text('تایید بررسی و بایگانی هشدار').first;
      await tester.tap(resolveBtn);
      await tester.pump();

      expect(resolvedAlertId, equals('sec-101'));
      expect(find.text('هشدار فعال'), findsNothing);
    });
  });
}
