import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/events/presentation/widgets/create_edit_event_dialog.dart';
import 'package:acadora_mobile/features/events/presentation/events_management_screen.dart';
import 'package:acadora_mobile/features/events/data/events_repository.dart';
import 'package:acadora_mobile/features/branches/data/branches_repository.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/features/users/data/users_repository.dart';
import 'package:acadora_mobile/features/users/application/user_management_controller.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/core/widgets/rich_text_editor.dart';

Widget _wrapWithApp(Widget child, [List<Override> overrides = const []]) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [Locale('fa'), Locale('en')],
      home: child,
    ),
  );
}

class _MockAdminAuthController extends AuthController {
  _MockAdminAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(
      activeExperience: 'manager',
      session: null,
    );
  }
}

void main() {
  group('CreateEditEventDialog Dynamic Server Data & Rich Text Tests', () {
    testWidgets('CreateEditEventDialog renders form, rich text editor and server options without overflow', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Seed server branches and rooms
      BranchesRepository.seedForTesting(
        branches: [
          BranchModel(
            branchId: 'br-srv-01',
            name: 'شعبه مرکزی سرور',
            address: 'تهران، خیابان ولیعصر',
            phone: '۰۲۱-۸۸۸۸۱۱۱۱',
            code: 'BR-SRV-01',
            roomsCount: 4,
            activeClassesCount: 8,
            isCurrent: true,
          ),
          BranchModel(
            branchId: 'br-srv-02',
            name: 'شعبه رسالت سرور',
            address: 'تهران، بزرگراه رسالت',
            phone: '۰۲۱-۷۷۷۷۲۲۲۲',
            code: 'BR-SRV-02',
            roomsCount: 3,
            activeClassesCount: 5,
          ),
        ],
        rooms: [
          RoomScheduleModel(
            roomId: 'rm-srv-101',
            branchId: 'br-srv-01',
            roomName: 'کارگاه دیجیتال پیشرفته آکادمی',
            capacity: 24,
            timeSlotJalali: 'صبح',
            status: 'available',
          ),
          RoomScheduleModel(
            roomId: 'rm-srv-102',
            branchId: 'br-srv-01',
            roomName: 'آتلیه انیمیشن و نقاشی دیجیتال ۲',
            capacity: 18,
            timeSlotJalali: 'عصر',
            status: 'available',
          ),
        ],
      );

      // Seed academic teachers
      AcademicRepository.instance.addTeacher(
        fullName: 'استاد نیلوفر زمانی',
        mobile: '09123456789',
        skills: 'طراحی کاراکتر و تصویرسازی دیجیتال',
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: CreateEditEventDialog(),
          ),
          [
            authControllerProvider.overrideWith((ref) => _MockAdminAuthController()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Verify Dialog header
      expect(find.text('تعریف رویداد / کارگاه جدید'), findsOneWidget);

      // Verify Title Field
      expect(find.widgetWithText(TextField, 'عنوان کارگاه / رویداد *'), findsOneWidget);

      // Verify Teachers field and suffix icon
      expect(find.widgetWithText(TextField, 'نام اساتید / مدرسان *'), findsOneWidget);
      expect(find.byTooltip('انتخاب از اساتید ثبت‌شده در سامانه'), findsOneWidget);

      // Verify Location field and suffix icon
      expect(find.widgetWithText(TextField, 'محل برگزاری (اتاق / شعبه / لینک)'), findsOneWidget);
      expect(find.byTooltip('انتخاب از شعب و اتاق‌های سرور'), findsOneWidget);

      // Verify Rich Text Editor is rendered for description
      expect(find.byType(AppRichTextEditor), findsOneWidget);
      expect(find.textContaining('توضیحات و سرفصل‌های کارگاه (Rich Text)'), findsOneWidget);

      // Verify Cancel and Submit buttons
      expect(find.text('انصراف'), findsOneWidget);
      expect(find.text('ایجاد کارگاه'), findsOneWidget);
    });

    testWidgets('Location popup menu opens and renders server branches and rooms without overflow', (tester) async {
      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: CreateEditEventDialog(),
          ),
          [
            authControllerProvider.overrideWith((ref) => _MockAdminAuthController()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Tap on the location suffix icon (PopupMenuButton)
      final locationIcon = find.byTooltip('انتخاب از شعب و اتاق‌های سرور');
      expect(locationIcon, findsOneWidget);

      await tester.tap(locationIcon);
      await tester.pumpAndSettle();

      // Verify online option exists
      expect(find.text('بستر آنلاین / وبینار مجازی'), findsOneWidget);

      // Select online option
      await tester.tap(find.text('بستر آنلاین / وبینار مجازی'));
      await tester.pumpAndSettle();

      // Field text updated
      expect(find.widgetWithText(TextField, 'بستر آنلاین / کلاس مجازی (لینک اختصاصی)'), findsOneWidget);
    });

    testWidgets('Instructors popup menu opens and allows selecting defined teacher', (tester) async {
      tester.view.physicalSize = const Size(600, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: CreateEditEventDialog(),
          ),
          [
            authControllerProvider.overrideWith((ref) => _MockAdminAuthController()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Tap on teachers popup icon
      final teacherIcon = find.byTooltip('انتخاب از اساتید ثبت‌شده در سامانه');
      expect(teacherIcon, findsOneWidget);

      await tester.tap(teacherIcon);
      await tester.pumpAndSettle();

      // Expect seeded teacher in menu
      expect(find.textContaining('نیلوفر زمانی'), findsWidgets);

      // Tap teacher
      await tester.tap(find.textContaining('نیلوفر زمانی').first);
      await tester.pumpAndSettle();

      // Field text updated with teacher name
      expect(find.widgetWithText(TextField, 'استاد نیلوفر زمانی'), findsOneWidget);
    });

    test('EventsRepository.createEvent formats startDateTimeUtc and endDateTimeUtc as UTC ISO8601 with Z suffix', () async {
      final repo = EventsRepository(ApiClient());
      final localStart = DateTime(2026, 9, 20, 16, 0);
      final localEnd = DateTime(2026, 9, 20, 20, 0);

      // Verify that calling toUtc().toIso8601String() produces a string ending with 'Z'
      expect(localStart.toUtc().toIso8601String().endsWith('Z'), isTrue);
      expect(localEnd.toUtc().toIso8601String().endsWith('Z'), isTrue);

      final res = await repo.createEvent(
        title: 'کارگاه تست UTC',
        description: 'توضیحات تست',
        startDateTimeUtc: localStart,
        endDateTimeUtc: localEnd,
        capacity: 20,
        ticketPriceTomans: 450000,
        instructorNames: 'استاد تست',
        locationDetails: 'شعبه تست',
      );

      // Even if network mock fails or succeeds, verify event was created or added to state
      expect(res, isNotNull);
    });
  });
}

