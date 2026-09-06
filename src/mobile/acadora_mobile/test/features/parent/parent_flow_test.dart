import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/parent/presentation/widgets/multi_child_selector_widget.dart';
import 'package:acadora_mobile/features/parent/application/parent_controller.dart';
import 'package:acadora_mobile/features/parent/data/parent_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/invoices_and_wallet_screen.dart';
import 'package:acadora_mobile/features/finance/data/payment_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 4 — Parent Shell, Multi-Child & Wallet Tests', () {
    setUp(() {
      ParentRepository.seedForTesting(
        children: [
          ChildProfileModel(
            studentId: 'std-01',
            fullName: 'آوا کاظمی',
            avatarUrl: 'https://cdn.acadora.ir/avatars/ava.png',
            levelTitle: 'دوره پیشرفته تصویرسازی دیجیتال',
            makeupCreditsCount: 2,
            attendanceRatePercent: 96,
            todayAttendanceStatus: 'حاضر در آکادمی',
            todayAttendanceDetail: 'کلاس آنلاین و وایت‌برد',
            remainingDebtTomans: 450000,
          ),
          ChildProfileModel(
            studentId: 'std-02',
            fullName: 'امیرعلی کاظمی',
            avatarUrl: 'https://cdn.acadora.ir/avatars/amirali.png',
            levelTitle: 'طراحی پایه و مقدماتی',
            makeupCreditsCount: 1,
            attendanceRatePercent: 92,
            todayAttendanceStatus: 'بدون کلاس برای امروز',
            todayAttendanceDetail: 'جلسه بعد: چهارشنبه ۱۶:۰۰',
            remainingDebtTomans: 0,
          ),
        ],
        schedules: {
          'std-01': [
            ChildCourseScheduleModel(
              courseId: 'c1',
              title: 'تصویرسازی دیجیتال پیشرفته',
              teacherName: 'استاد علیرضا کاظمی',
              weeklyTime: 'دوشنبه‌ها • ۱۶:۰۰ الی ۱۸:۰۰',
              roomName: 'سایت انیمیشن و کامپیوتر',
              nextSessionNumber: 4,
              nextSessionDate: '۱۴۰۵/۰۵/۲۶',
            ),
            ChildCourseScheduleModel(
              courseId: 'c2',
              title: 'کارگاه طراحی کاراکتر',
              teacherName: 'استاد مریم شریفی',
              weeklyTime: 'چهارشنبه‌ها • ۱۶:۰۰ الی ۱۸:۰۰',
              roomName: 'اتاق هنر ۲',
              nextSessionNumber: 3,
              nextSessionDate: '۱۴۰۵/۰۵/۲۸',
            ),
          ],
          'std-02': [
            ChildCourseScheduleModel(
              courseId: 'c3',
              title: 'طراحی پایه نوجوانان',
              teacherName: 'استاد سحر علیزاده',
              weeklyTime: 'یکشنبه‌ها • ۱۵:۰۰ الی ۱۷:۰۰',
              roomName: 'اتاق ۱',
              nextSessionNumber: 2,
              nextSessionDate: '۱۴۰۵/۰۵/۲۵',
            ),
          ],
        },
      );

      PaymentRepository.seedForTesting(
        invoices: [
          InvoiceModel(
            id: 'inv-1',
            title: 'قسط دوم شهریه ترم تابستان — آوا',
            invoiceNumber: 'INV-1403-08',
            totalAmountTomans: 1200000,
            paidAmountTomans: 750000,
            remainingAmountTomans: 450000,
            status: 'Pending',
            dueDate: '۱۴۰۳/۰۵/۱۵',
          ),
        ],
      );
    });

    tearDown(() {
      ParentRepository.resetForTesting();
      PaymentRepository.resetForTesting();
    });

    testWidgets(
        'MultiChildSelectorWidget renders children names and switches selection',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MultiChildSelectorWidget(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);

      // Tap on second child
      await tester.tap(find.text('امیرعلی کاظمی'));
      await tester.pumpAndSettle();
    });

    testWidgets('InvoicesAndWalletScreen renders wallet card and invoice list',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: InvoicesAndWalletScreen(),
        ),
      
              ),
            );

      expect(find.text('صورتحساب‌ها و کیف پول'), findsOneWidget);
      expect(find.text('موجودی کیف پول اختصاصی'), findsOneWidget);
      expect(find.text('افزایش موجودی کیف پول'), findsOneWidget);
      expect(find.text('قسط دوم شهریه ترم تابستان — آوا'), findsOneWidget);
      expect(find.text('در انتظار پرداخت'), findsOneWidget);
    });

    test('ParentController loads children and handles makeup booking',
        () async {
      final client = ApiClient();
      final repository = ParentRepository(client);
      final controller = ParentController(repository);

      await controller.loadChildren();

      expect(controller.state.children.length, 2);
      expect(controller.state.activeChild?.fullName, 'آوا کاظمی');
      expect(controller.state.activeChildSchedule.length, 2);

      // Switch to second child
      await controller.selectChild(1);
      expect(controller.state.activeChild?.fullName, 'امیرعلی کاظمی');
      expect(controller.state.activeChildSchedule.length, 1);

      // Book makeup session
      final bookResult = await controller.bookMakeupSession('c2', '1405/05/28');
      expect(bookResult.isSuccess, true);
      expect(controller.state.makeupBookedSuccess, true);
    });
  });
}