import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/ai/academy_ai_copilot_screen.dart';
import 'package:acadora_mobile/features/finance/inter_branch_settlement_screen.dart';
import 'package:acadora_mobile/features/public/public_academy_showcase_screen.dart';
import 'package:acadora_mobile/features/scheduling/smart_schedule_optimizer_screen.dart';
import 'package:acadora_mobile/features/security/security_audit_vault_screen.dart';

void main() {
  group('AcademyAiCopilotScreen Tests', () {
    testWidgets('Renders quick prompt chips and sends query to copilot', (tester) async {
      String? sentQuery;

      await tester.pumpWidget(
        MaterialApp(
          home: AcademyAiCopilotScreen(
            onSendQuery: (q) {
              sentQuery = q;
            },
          ),
        ),
      );

      expect(find.text('دستیار هوشمند و کوپایلوت مدیریت'), findsOneWidget);
      expect(find.text('وضعیت مطالبات و بدهکاران شهریه'), findsOneWidget);

      // Tap quick prompt
      await tester.tap(find.text('وضعیت مطالبات و بدهکاران شهریه'));
      await tester.pump();

      expect(sentQuery, equals('وضعیت مطالبات و بدهکاران شهریه'));
      expect(find.textContaining('۱۷ میلیون تومان بدهی'), findsOneWidget);
    });
  });

  group('SmartScheduleOptimizerScreen Tests', () {
    testWidgets('Renders optimizer score and applies conflict-free schedule', (tester) async {
      bool applied = false;

      await tester.pumpWidget(
        MaterialApp(
          home: SmartScheduleOptimizerScreen(
            onApplySchedule: () {
              applied = true;
            },
          ),
        ),
      );

      expect(find.text('بهینه‌سازی هوشمند تقویم و زمان‌بندی'), findsOneWidget);
      expect(find.text('امتیاز بهینگی: ۹۸.۲٪'), findsOneWidget);
      expect(find.text('آتلیه دیجیتال شماره ۱'), findsOneWidget);

      final applyBtn = find.text('تأیید و اعمال زمان‌بندی بهینه در تقویم');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pump();

      expect(applied, isTrue);
    });
  });

  group('PublicAcademyShowcaseScreen Tests', () {
    testWidgets('Renders showcase banner and triggers direct registration', (tester) async {
      bool registered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: PublicAcademyShowcaseScreen(
            onRegisterDirectly: () {
              registered = true;
            },
          ),
        ),
      );

      expect(find.text('ویترین و پورتال عمومی آکادمی'), findsOneWidget);
      expect(find.text('آکادمی هنر و فناوری‌های نوین آکادورا'), findsOneWidget);
      expect(find.text('دوره جامع کانسپت‌آرت و تصویرسازی دیجیتال'), findsOneWidget);

      final regBtn = find.text('ثبت‌نام آنلاین مستقیم هنرجوی جدید');
      await tester.ensureVisible(regBtn);
      await tester.pumpAndSettle();
      await tester.tap(regBtn);
      await tester.pump();

      expect(registered, isTrue);
    });
  });

  group('InterBranchSettlementScreen Tests', () {
    testWidgets('Renders inter-branch ledger and opens student transfer dialog', (tester) async {
      String? transferredStudent;

      await tester.pumpWidget(
        MaterialApp(
          home: InterBranchSettlementScreen(
            onTransferStudent: (name, from, to, credits) {
              transferredStudent = name;
            },
          ),
        ),
      );

      expect(find.text('تراز و تسویه حساب‌های بین‌شعبه‌ای'), findsOneWidget);
      expect(find.textContaining('سعادت‌آباد'), findsWidgets);

      // Open transfer dialog
      await tester.tap(find.text('انتقال هنرجو به شعبه دیگر'));
      await tester.pumpAndSettle();

      expect(find.text('انتقال پرونده هنرجو بین شعب'), findsOneWidget);

      await tester.tap(find.text('تأیید انتقال و تسویه بین‌شعبه‌ای'));
      await tester.pumpAndSettle();

      expect(transferredStudent, equals('آرتین بهتویی'));
    });
  });

  group('SecurityAuditVaultScreen Tests', () {
    testWidgets('Renders security alerts and resolves warning', (tester) async {
      String? resolvedAlertId;

      await tester.pumpWidget(
        MaterialApp(
          home: SecurityAuditVaultScreen(
            onResolveAlert: (id) {
              resolvedAlertId = id;
            },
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
