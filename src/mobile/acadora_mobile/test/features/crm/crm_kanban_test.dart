import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/crm/presentation/crm_kanban_board_screen.dart';
import 'package:acadora_mobile/features/crm/presentation/widgets/quick_create_lead_dialog.dart';
import 'package:acadora_mobile/features/crm/application/crm_controller.dart';
import 'package:acadora_mobile/features/crm/data/crm_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import '../finance/fake_api_client.dart';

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
                teacherName,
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
      expect(capturedPhone, anyOf('۰۹۱۲۷۷۷۶۶۵۵', '09127776655'));
      expect(capturedSource, LeadSource.instagram);
    });

    testWidgets('QuickCreateLeadDialog allows selecting teacher from defined and API list', (tester) async {
      AcademicRepository.instance.addTeacher(
        fullName: 'استاد علیرضا کاظمی',
        mobile: '09123334455',
        skills: 'انیمیشن ۲D',
      );

      String? capturedTeacher;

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
                  teacherName,
                  notes,
                }) {
                  capturedTeacher = teacherName;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('استاد مدنظر'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'نوید شمس');
      await tester.enterText(find.byType(TextFormField).at(1), '۰۹۱۲۹۹۹۸۸۷۷');
      await tester.pumpAndSettle();

      // Open teacher dropdown
      final teacherDropdown = find.byType(DropdownButtonFormField<String?>).first;
      await tester.tap(teacherDropdown);
      await tester.pumpAndSettle();

      // Select the defined teacher
      expect(find.textContaining('استاد علیرضا کاظمی').last, findsOneWidget);
      await tester.tap(find.textContaining('استاد علیرضا کاظمی').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      expect(capturedTeacher, 'استاد علیرضا کاظمی');
    });

    test('CrmController moves lead across stages and creates new lead', () async {
      final client = FakeApiClient((method, path, data) {
        if (method == 'GET') {
          return [
            {
              'id': 'lead-01',
              'fullName': 'خانم شیدا مرادی',
              'mobile': '۰۹۱۲۱۱۱۴۴۵۵',
              'stage': 'New',
              'source': 1,
              'interestedCourseTitle': 'دوره تصویرسازی دیجیتال',
              'assignedStaffName': 'خانم اکبری',
            }
          ];
        }
        if (method == 'POST') {
          return {
            'id': 'lead-srv-99',
            'fullName': data['fullName'],
            'mobile': data['mobile'],
            'stage': 'New',
            'source': data['source'],
            'interestedCourseTitle': data['interestedCourseTitle'],
            'assignedStaffName': data['assignedStaffName'],
          };
        }
        if (method == 'PUT') return {'status': 'ok'};
        if (method == 'DELETE') return {'status': 'ok'};
        return fakeServerRejection;
      });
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

      // Update lead
      final updateResult = await controller.updateLead(
        leadId: 'lead-01',
        fullName: 'خانم شیدا مرادی (ویرایش‌شده)',
        phoneNumber: '۰۹۱۲۱۱۱۴۴۵۵',
        source: LeadSource.website,
        interestedCourseTitle: 'دوره تصویرسازی دیجیتال',
        assignedStaffName: 'خانم کاظمی',
        nextFollowupJalali: 'فردا ۱۰:۰۰',
        teacherName: 'استاد کاظمی',
        notes: 'یادداشت جدید',
      );

      expect(updateResult.isSuccess, true);
      final editedLead = controller.state.leads.firstWhere((l) => l.leadId == 'lead-01');
      expect(editedLead.fullName, 'خانم شیدا مرادی (ویرایش‌شده)');
      expect(editedLead.source, LeadSource.website);
      expect(editedLead.teacherName, 'استاد کاظمی');

      // Delete lead
      final deleteResult = await controller.deleteLead('lead-01');
      expect(deleteResult.isSuccess, true);
      expect(controller.state.leads.any((l) => l.leadId == 'lead-01'), false);
    });

    testWidgets('QuickCreateLeadDialog in edit mode pre-fills lead details and allows editing', (tester) async {
      final existingLead = LeadModel(
        leadId: 'lead-99',
        fullName: 'پیمان معادی',
        phoneNumber: '۰۹۱۲۵۵۵۴۴۳۳',
        source: LeadSource.walkin,
        interestedCourseTitle: 'دوره تصویرسازی دیجیتال',
        assignedStaffName: 'مسئول ثبت‌نام',
        stage: 'contacted',
        nextFollowupJalali: 'دوشنبه ۱۲:۰۰',
        teacherName: 'استاد علیرضا کاظمی',
        notes: 'مراجعه حضوری با والد',
      );

      String? updatedName;
      String? updatedPhone;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: QuickCreateLeadDialog(
                leadToEdit: existingLead,
                onSubmit: ({
                  required fullName,
                  required phoneNumber,
                  required source,
                  required interestedCourseTitle,
                  required assignedStaffName,
                  required nextFollowupJalali,
                  teacherName,
                  notes,
                }) {
                  updatedName = fullName;
                  updatedPhone = phoneNumber;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('ویرایش مشتری بالقوه (سرنخ)'), findsOneWidget);
      expect(find.text('ذخیره تغییرات'), findsOneWidget);
      expect(find.text('پیمان معادی'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'پیمان معادی بزرگسال');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ذخیره تغییرات'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ذخیره تغییرات'));
      await tester.pumpAndSettle();

      expect(updatedName, 'پیمان معادی بزرگسال');
      expect(updatedPhone, anyOf('۰۹۱۲۵۵۵۴۴۳۳', '09125554433'));
    });

    testWidgets('QuickCreateLeadDialog allows selecting current logged-in user as assignee', (tester) async {
      String? capturedStaff;

      final dummySession = AuthSessionResult(
        accessToken: 'dummy-token',
        refreshToken: 'dummy-refresh',
        tenant: TenantContextModel(
          tenantId: 't-1',
          brandName: 'آکادمی هنر',
        ),
        user: SessionUserModel(
          userId: 'usr-1',
          fullName: 'علی کارشناس',
          phoneNumber: '09121234567',
          role: 'staff',
          capabilities: ['crm.leads.manage'],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) {
              return AuthController(
                ref.watch(authRepositoryProvider),
                AuthState(session: dummySession),
              );
            }),
          ],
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
                  teacherName,
                  notes,
                }) {
                  capturedStaff = assignedStaffName;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Should display the quick action chip for current user
      expect(find.textContaining('من (علی کارشناس)'), findsWidgets);

      await tester.enterText(find.byType(TextFormField).at(0), 'زهرا راد');
      await tester.enterText(find.byType(TextFormField).at(1), '۰۹۱۲۸۸۸۳۳۲۲');
      await tester.pumpAndSettle();

      // Tap on the quick chip to assign to current logged-in user
      await tester.tap(find.textContaining('من (علی کارشناس)').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ذخیره و ورود به پایپ‌لاین'));
      await tester.pumpAndSettle();

      expect(capturedStaff, 'علی کارشناس');
    });
  });
}