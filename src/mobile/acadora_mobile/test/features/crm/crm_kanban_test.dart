import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/crm/presentation/crm_kanban_board_screen.dart';
import 'package:acadora_mobile/features/crm/presentation/widgets/quick_create_lead_dialog.dart';
import 'package:acadora_mobile/features/crm/application/crm_controller.dart';
import 'package:acadora_mobile/features/crm/data/crm_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';

void main() {
  group('App Phase 11 — Visual CRM Sales Kanban Board & Lead Tests', () {
    setUp(() {
      AcademicRepository.instance.resetForTesting();
      AcademicRepository.instance.addCourse(
        title: 'دوره تصویرسازی دیجیتال',
        code: 'CRS-101',
      );
    });
    testWidgets('CrmKanbanBoardScreen renders pipeline stages and lead cards', (tester) async {
      final repo = CrmRepository(ApiClient(), [
        LeadModel(
          leadId: 'lead-01',
          fullName: 'خانم شیدا مرادی',
          phoneNumber: '۰۹۱۲۱۱۱۴۴۵۵',
          source: LeadSource.instagram,
          interestedCourseTitle: 'دوره تصویرسازی دیجیتال',
          assignedStaffName: 'خانم اکبری',
          stage: 'new',
          nextFollowupJalali: 'امروز ۱۶:۰۰',
          notes: 'علاقه‌مند به ثبت‌نام ترم بهار',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            crmRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: CrmKanbanBoardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('پایپ‌لاین فروش و CRM سرنخ‌ها'), findsOneWidget);
      expect(find.text('ثبت لید جدید'), findsOneWidget);
      expect(find.text('سرنخ جدید'), findsWidgets);
      expect(find.text('خانم شیدا مرادی'), findsOneWidget);
      expect(find.text('اینستاگرام'), findsOneWidget);
    });

    testWidgets('QuickCreateLeadDialog validates and captures lead details', (tester) async {
      String? capturedName;
      String? capturedPhone;
      LeadSource? capturedSource;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: QuickCreateLeadDialog(
              onSubmit: ({
                required fullName,
                required phoneNumber,
                required source,
                required interestedCourseTitle,
                required assignedStaffName,
                required nextFollowupJalali,
                notes,
              }) {
                capturedName = fullName;
                capturedPhone = phoneNumber;
                capturedSource = source;
              },
            ),
          ),
        ),
      
              ),
            );

      await tester.pumpAndSettle();

      expect(find.text('ثبت سریع مشتری بالقوه (Lead Capture)'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'سارا نیک‌زاد');
      await tester.enterText(find.byType(TextFormField).at(1), '۰۹۱۲۷۷۷۶۶۵۵');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      expect(capturedName, 'سارا نیک‌زاد');
      expect(capturedPhone, '۰۹۱۲۷۷۷۶۶۵۵');
      expect(capturedSource, LeadSource.instagram);
    });

    test('CrmController moves lead across stages and creates new lead', () async {
      final client = ApiClient();
      final repository = CrmRepository(client, [
        LeadModel(
          leadId: 'lead-01',
          fullName: 'خانم شیدا مرادی',
          phoneNumber: '۰۹۱۲۱۱۱۴۴۵۵',
          source: LeadSource.instagram,
          interestedCourseTitle: 'دوره تصویرسازی دیجیتال',
          assignedStaffName: 'خانم اکبری',
          stage: 'new',
          nextFollowupJalali: 'امروز ۱۶:۰۰',
        ),
      ]);
      final controller = CrmController(repository);

      await controller.loadPipeline();

      expect(controller.state.stages.length, 7);
      expect(controller.state.leads.isNotEmpty, true);

      // Move lead-01 to 'registered'
      final moveResult = await controller.moveLead(
        leadId: 'lead-01',
        newStage: 'registered',
      );

      expect(moveResult.isSuccess, true);
      final updatedLead = controller.state.leads.firstWhere((l) => l.leadId == 'lead-01');
      expect(updatedLead.stage, 'registered');

      // Create new lead
      final createResult = await controller.createLead(
        fullName: 'نیما ارجمند',
        phoneNumber: '۰۹۳۰۱۱۱۲۲۳۳',
        source: LeadSource.referral,
        interestedCourseTitle: 'عکاسی مقدماتی',
        assignedStaffName: 'خانم رضایی',
        nextFollowupJalali: 'شنبه ۱۴:۰۰',
      );

      expect(createResult.isSuccess, true);
      expect(controller.state.leads.any((l) => l.fullName == 'نیما ارجمند'), true);
    });
  });
}