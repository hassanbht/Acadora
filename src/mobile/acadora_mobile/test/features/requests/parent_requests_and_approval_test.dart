import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/requests/data/requests_repository.dart';
import 'package:acadora_mobile/features/requests/presentation/parent_requests_screen.dart';
import 'package:acadora_mobile/features/requests/presentation/requests_approval_center_screen.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/features/parent/data/parent_repository.dart';

class _MockManagerAuthController extends AuthController {
  _MockManagerAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'manager',
      session: AuthSessionResult(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
        tenant: TenantContextModel(
          tenantId: 'tenant-1',
          brandName: 'آکادمی هنر ',
        ),
        user: SessionUserModel(
          userId: 'usr-mgr',
          fullName: 'دکتر علیرضا مدیریت',
          phoneNumber: '09120000000',
          role: 'manager',
          capabilities: ['requests.approve', 'reports.finance'],
        ),
      ),
    );
  }
}

class _MockTeacherAuthController extends AuthController {
  _MockTeacherAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'teacher',
      session: AuthSessionResult(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
        tenant: TenantContextModel(
          tenantId: 'tenant-1',
          brandName: 'آکادمی هنر ',
        ),
        user: SessionUserModel(
          userId: 'tch-01',
          fullName: 'استاد علیرضا کاظمی',
          phoneNumber: '09121112233',
          role: 'teacher',
          capabilities: ['attendance.mark', 'requests.approve'],
        ),
      ),
    );
  }
}

void main() {
  group('ParentRequestsScreen Widget Tests', () {
    setUp(() async {
      ParentRepository.seedForTesting(
        children: [
          ChildProfileModel(
            studentId: 'child-1',
            fullName: 'آراد کاظمی',
            avatarUrl: '',
            levelTitle: 'تصویرسازی دیجیتال',
            makeupCreditsCount: 2,
            attendanceRatePercent: 95,
          ),
        ],
      );

      await RequestsRepository.instance.createLeaveRequest(
        LeaveRequestModel(
          id: 'req-test-01',
          studentId: 'child-1',
          studentName: 'آراد کاظمی',
          parentId: 'p-01',
          parentName: 'محسن کاظمی',
          classId: 'cls-101',
          courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
          teacherName: 'استاد علیرضا کاظمی',
          sessionDateJalali: '۱۴۰۵/۰۶/۲۵',
          sessionTime: '۱۶:۰۰ الی ۱۸:۰۰',
          sessionNumber: 4,
          reasonCategory: 'سفر خانوادگی و مسافرت',
          description: 'مسافرت کاری به همراه خانواده',
          status: RequestStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    });

    tearDown(() {
      ParentRepository.resetForTesting();
      RequestsRepository.instance.resetForTesting();
    });

    testWidgets(
        'Renders parent requests tabs, active child header and leave list',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await RequestsRepository.instance.createLeaveRequest(
        LeaveRequestModel(
          id: 'req-test-01',
          studentId: 'child-1',
          studentName: 'آراد کاظمی',
          parentId: 'p-01',
          parentName: 'محسن کاظمی',
          classId: 'cls-101',
          courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
          teacherName: 'استاد علیرضا کاظمی',
          sessionDateJalali: '۱۴۰۵/۰۶/۲۵',
          sessionTime: '۱۶:۰۰ الی ۱۸:۰۰',
          sessionNumber: 4,
          reasonCategory: 'سفر خانوادگی و مسافرت',
          description: 'مسافرت کاری به همراه خانواده',
          status: RequestStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ParentRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Screen Title & Tabs
      expect(
          find.text('پرتال درخواست‌های اولیا و رزرو جبرانی'), findsOneWidget);
      expect(find.text('درخواست‌های مرخصی'), findsOneWidget);
      expect(find.text('رزرو جلسات جبرانی'), findsOneWidget);

      // Verify Child Header
      expect(find.textContaining('اعتبار جبرانی:'), findsOneWidget);

      // Verify Leave requests are listed
      expect(find.text('ثبت درخواست مرخصی جدید'), findsOneWidget);
      expect(find.text('دوره جامع تصویرسازی دیجیتال و نقاشی'), findsWidgets);
    });

    testWidgets(
        'Opens create leave dialog, fills details and submits new leave request',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ParentRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap + ثبت درخواست مرخصی جدید
      final newLeaveFab =
          find.widgetWithText(FloatingActionButton, 'ثبت درخواست مرخصی جدید');
      await tester.tap(newLeaveFab);
      await tester.pumpAndSettle();

      // Verify Modal Content
      expect(find.text('ثبت درخواست مرخصی / غیبت موجه'), findsOneWidget);
      final submitLeaveBtn = find.text('ارسال درخواست مرخصی');
      expect(submitLeaveBtn, findsOneWidget);

      // Submit
      await tester.ensureVisible(submitLeaveBtn);
      await tester.tap(submitLeaveBtn);
      await tester.pumpAndSettle();

      // Verify success snackbar
      expect(find.textContaining('درخواست مرخصی با موفقیت ثبت شد'),
          findsOneWidget);
    });

    testWidgets('Edits an existing pending leave request before approval',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ParentRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find "ویرایش درخواست" on pending leave
      final editBtn = find.text('ویرایش درخواست').first;
      expect(editBtn, findsOneWidget);

      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Modal should say "ویرایش درخواست مرخصی"
      expect(find.text('ویرایش درخواست مرخصی'), findsOneWidget);
      final saveLeaveBtn = find.text('ذخیره تغییرات مرخصی');
      expect(saveLeaveBtn, findsOneWidget);

      // Save changes
      await tester.ensureVisible(saveLeaveBtn);
      await tester.tap(saveLeaveBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('درخواست مرخصی با موفقیت ویرایش گردید'),
          findsOneWidget);
    });

    testWidgets(
        'Switches to Makeup tab, opens create makeup dialog and submits booking',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ParentRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Makeup tab
      await tester.tap(find.text('رزرو جلسات جبرانی'));
      await tester.pumpAndSettle();

      // Verify makeup tab content
      expect(find.text('رزرو سانس جبرانی جدید'), findsOneWidget);

      // Tap + رزرو سانس جبرانی جدید
      await tester.tap(find.text('رزرو سانس جبرانی جدید'));
      await tester.pumpAndSettle();

      // Verify Dialog
      expect(find.text('رزرو جلسه جبرانی (Makeup Session)'), findsOneWidget);
      final submitMakeupBtn = find.text('تایید و ثبت نهایی رزرو جبرانی');
      expect(submitMakeupBtn, findsOneWidget);

      // Submit
      await tester.ensureVisible(submitMakeupBtn);
      await tester.tap(submitMakeupBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('رزرو جلسه جبرانی با موفقیت ثبت شد'),
          findsOneWidget);
    });

    testWidgets('Edits an existing pending makeup booking before approval',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await RequestsRepository.instance.createMakeupBooking(
        MakeupBookingModel(
          id: 'mb-test-01',
          studentId: 'child-1',
          studentName: 'آراد کاظمی',
          parentId: 'p-01',
          parentName: 'محسن کاظمی',
          parentPhone: '09121112233',
          sourceLeaveId: 'req-test-01',
          sourceCourseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
          sourceMissedDateJalali: '۱۴۰۵/۰۶/۲۵',
          targetClassId: 'cls-102',
          targetCourseTitle: 'تصویرسازی دیجیتال (سانس دوشنبه)',
          targetTeacherName: 'استاد علیرضا کاظمی',
          targetRoomName: 'سایت کامپیوتر',
          targetDateJalali: '۱۴۰۵/۰۶/۲۸',
          targetTime: '۱۶:۰۰ الی ۱۸:۰۰',
          notes: 'هماهنگی با مدرس برای جبرانی',
          status: RequestStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ParentRequestsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Makeup tab
      await tester.tap(find.text('رزرو جلسات جبرانی'));
      await tester.pumpAndSettle();

      // Find "ویرایش سانس جبرانی"
      final editMakeupBtn = find.text('ویرایش سانس جبرانی').first;
      expect(editMakeupBtn, findsOneWidget);

      await tester.ensureVisible(editMakeupBtn);
      await tester.tap(editMakeupBtn);
      await tester.pumpAndSettle();

      // Modal should say "ویرایش سانس جلسه جبرانی"
      expect(find.text('ویرایش سانس جلسه جبرانی'), findsOneWidget);
      final saveMakeupBtn = find.text('ذخیره تغییرات سانس');
      expect(saveMakeupBtn, findsOneWidget);

      // Save
      await tester.ensureVisible(saveMakeupBtn);
      await tester.tap(saveMakeupBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('سانس جلسه جبرانی با موفقیت به‌روزرسانی شد'),
          findsOneWidget);
    });
  });

  group('RequestsApprovalCenterScreen Tests (Manager, Staff & Teacher)', () {
    setUp(() async {
      await RequestsRepository.instance.createLeaveRequest(
        LeaveRequestModel(
          id: 'req-test-01',
          studentId: 'child-1',
          studentName: 'آراد کاظمی',
          parentId: 'p-01',
          parentName: 'محسن کاظمی',
          classId: 'cls-101',
          courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
          teacherName: 'استاد علیرضا کاظمی',
          sessionDateJalali: '۱۴۰۵/۰۶/۲۵',
          sessionTime: '۱۶:۰۰ الی ۱۸:۰۰',
          sessionNumber: 4,
          reasonCategory: 'سفر خانوادگی و مسافرت',
          description: 'مسافرت کاری به همراه خانواده',
          status: RequestStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await RequestsRepository.instance.createMakeupBooking(
        MakeupBookingModel(
          id: 'mb-test-01',
          studentId: 'child-1',
          studentName: 'آراد کاظمی',
          parentId: 'p-01',
          parentName: 'محسن کاظمی',
          parentPhone: '09121112233',
          sourceLeaveId: 'req-test-01',
          sourceCourseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
          sourceMissedDateJalali: '۱۴۰۵/۰۶/۲۵',
          targetClassId: 'cls-102',
          targetCourseTitle: 'تصویرسازی دیجیتال (سانس دوشنبه)',
          targetTeacherName: 'استاد علیرضا کاظمی',
          targetRoomName: 'سایت کامپیوتر',
          targetDateJalali: '۱۴۰۵/۰۶/۲۸',
          targetTime: '۱۶:۰۰ الی ۱۸:۰۰',
          notes: 'هماهنگی با مدرس برای جبرانی',
          status: RequestStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    });

    tearDown(() {
      RequestsRepository.instance.resetForTesting();
    });

    testWidgets(
        'Renders approval center for manager and allows approving a pending leave',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockManagerAuthController()),
          ],
          child: const MaterialApp(
            home: RequestsApprovalCenterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Title
      expect(find.text('کارتابل مدیریت و تایید درخواست‌های اولیا'),
          findsOneWidget);
      expect(find.text('مرخصی‌ها'), findsOneWidget);
      expect(find.text('رزروهای جبرانی'), findsOneWidget);

      // Find pending leave approve button
      final approveBtn = find.text('موافقت و تایید مرخصی').first;
      expect(approveBtn, findsOneWidget);

      await tester.ensureVisible(approveBtn);
      await tester.tap(approveBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت تایید گردید'), findsOneWidget);
    });

    testWidgets('Allows rejecting a pending leave with custom reason',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Create a pending leave first
      await RequestsRepository.instance.createLeaveRequest(
        LeaveRequestModel(
          id: 'leave-test-reject',
          studentId: 'child-1',
          studentName: 'آوا کاظمی',
          parentId: 'p-1',
          parentName: 'علیرضا کاظمی',
          classId: 'cls-101',
          courseTitle: 'دوره جامع تصویرسازی دیجیتال',
          teacherName: 'استاد علیرضا کاظمی',
          sessionDateJalali: '۱۴۰۵/۰۷/۱۰',
          sessionTime: '۱۶:۰۰',
          sessionNumber: 8,
          reasonCategory: 'سایر',
          description: 'عدم امکان حضور',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockManagerAuthController()),
          ],
          child: const MaterialApp(
            home: RequestsApprovalCenterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rejectBtn = find.text('رد درخواست').first;
      await tester.ensureVisible(rejectBtn);
      await tester.tap(rejectBtn);
      await tester.pumpAndSettle();

      // Modal prompt
      expect(find.text('تایید رد درخواست'), findsOneWidget);
      await tester.tap(find.text('تایید رد درخواست'));
      await tester.pumpAndSettle();

      expect(find.textContaining('درخواست مرخصی رد شد'), findsOneWidget);
    });

    testWidgets(
        'Renders approval center for teacher and approves a makeup booking',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
          ],
          child: const MaterialApp(
            home: RequestsApprovalCenterScreen(
              filterTeacherName: 'استاد علیرضا کاظمی',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Makeups tab
      await tester.tap(find.text('رزروهای جبرانی'));
      await tester.pumpAndSettle();

      // Find approve button on makeup booking
      final approveMakeupBtn = find.text('تایید و ثبت در لیست کلاس').first;
      expect(approveMakeupBtn, findsOneWidget);

      await tester.ensureVisible(approveMakeupBtn);
      await tester.tap(approveMakeupBtn);
      await tester.pumpAndSettle();

      expect(
          find.textContaining('تایید و به لیست کلاس اضافه شد'), findsOneWidget);
    });
  });
}
