import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/homework_submission_screen.dart';
import 'package:acadora_mobile/features/branches/room_resource_booking_screen.dart';
import 'package:acadora_mobile/features/crm/referral_and_loyalty_screen.dart';
import 'package:acadora_mobile/features/messaging/academy_noticeboard_screen.dart';
import 'package:acadora_mobile/features/parent/digital_student_id_card_screen.dart';

void main() {
  group('HomeworkSubmissionScreen Tests', () {
    testWidgets('Renders homework list and submits homework file',
        (tester) async {
      String? submittedHwId;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: HomeworkSubmissionScreen(
            onSubmit: (id, notes, file) {
              submittedHwId = id;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('تکالیف و پروژه‌های کلاسی'), findsOneWidget);
      expect(
          find.text('طراحی کاراکتر فانتزی با سایه‌زنی ملایم'), findsOneWidget);

      // Open submit dialog
      final uploadBtn = find.text('آپلود و ارسال فایل تمرین');
      await tester.ensureVisible(uploadBtn);
      await tester.pumpAndSettle();
      await tester.tap(uploadBtn);
      await tester.pumpAndSettle();

      expect(find.text('انتخاب فایل تمرین از دستگاه (PSD, PNG, PDF)'), findsOneWidget);

      // Submit
      await tester.tap(find.text('ارسال تمرین'));
      await tester.pumpAndSettle();

      expect(submittedHwId, equals('hw-1'));
    });
  });

  group('DigitalStudentIdCardScreen Tests', () {
    testWidgets('Renders student card details and barcode', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: DigitalStudentIdCardScreen(),
        ),
      
              ),
            );

      expect(find.text('کارت عضویت دیجیتال هنرجو'), findsOneWidget);
      expect(find.text('آرتین بهتویی'), findsOneWidget);
      expect(find.text('بارکد ورود به آموزشگاه و گیت تردد'), findsOneWidget);
      expect(find.text('عضو فعال'), findsOneWidget);
    });
  });

  group('ReferralAndLoyaltyScreen Tests', () {
    testWidgets('Renders referral code and redeems loyalty reward',
        (tester) async {
      LoyaltyRewardModel? redeemedReward;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ReferralAndLoyaltyScreen(
            onRedeem: (reward) {
              redeemedReward = reward;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('دعوت از دوستان و باشگاه وفاداری'), findsOneWidget);
      expect(find.text('ARTIN-2026'), findsOneWidget);
      expect(find.text('کد تخفیف ۵۰ هزار تومانی ثبت‌نام'), findsOneWidget);

      // Redeem affordable reward
      final redeemBtn = find.text('دریافت').first;
      await tester.tap(redeemBtn);
      await tester.pump();

      expect(redeemedReward, isNotNull);
      expect(redeemedReward!.id, equals('rew-1'));
    });
  });

  group('RoomResourceBookingScreen Tests', () {
    testWidgets('Renders room list and books resource', (tester) async {
      String? bookedRoomId;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: RoomResourceBookingScreen(
            sampleRooms: [
              RoomResourceModel(
                id: 'rm-101',
                name: 'اتاق طراحی و نقاشی کمال‌الملک',
                code: 'R-101',
                type: 'کارگاه نقاشی',
                capacity: 12,
              ),
            ],
            onBook: (roomId, title, purpose) {
              bookedRoomId = roomId;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('تقویم رزرو اتاق‌ها و کارگاه‌ها'), findsOneWidget);
      expect(find.text('اتاق طراحی و نقاشی کمال‌الملک'), findsOneWidget);

      // Book room
      final bookBtn = find.text('رزرو ساعت و تقویم این اتاق').first;
      await tester.tap(bookBtn);
      await tester.pumpAndSettle();

      expect(find.text('تأیید رزرو'), findsOneWidget);

      await tester.tap(find.text('تأیید رزرو'));
      await tester.pumpAndSettle();

      expect(bookedRoomId, equals('rm-101'));
    });
  });

  group('AcademyNoticeboardScreen Tests', () {
    testWidgets('Filters announcements and marks urgent notice as read',
        (tester) async {
      String? readAnnId;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: AcademyNoticeboardScreen(
            onMarkRead: (id) {
              readAnnId = id;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('برد اعلانات و اطلاعیه‌های آموزشگاه'), findsOneWidget);
      expect(find.text('تعطیلی اضطراری شیفت بعدازظهر به دلیل برودت هوا'),
          findsOneWidget);

      // Mark read
      final markReadBtn = find.text('خواندم و متوجه شدم');
      await tester.tap(markReadBtn);
      await tester.pumpAndSettle();

      expect(readAnnId, equals('ann-1'));
    });
  });
}