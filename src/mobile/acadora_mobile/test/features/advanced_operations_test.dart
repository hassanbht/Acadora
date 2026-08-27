import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/evaluations/student_skill_matrix_widget.dart';
import 'package:acadora_mobile/features/events/workshops_and_events_screen.dart';
import 'package:acadora_mobile/features/messaging/sms_campaign_manager_screen.dart';
import 'package:acadora_mobile/features/portfolio/art_exhibition_gallery_screen.dart';
import 'package:acadora_mobile/features/staff/teacher_payslip_screen.dart';

void main() {
  group('WorkshopsAndEventsScreen Tests', () {
    testWidgets('Renders workshop list and opens registration dialog', (tester) async {
      String? registeredEventId;

      await tester.pumpWidget(
        MaterialApp(
          home: WorkshopsAndEventsScreen(
            onRegister: (id) {
              registeredEventId = id;
            },
          ),
        ),
      );

      expect(find.text('ورکشاپ‌ها و رویدادهای تخصصی'), findsOneWidget);
      expect(find.text('مسترکلاس طراحی کاراکتر و کانسپت‌آرت دیجیتال'), findsOneWidget);

      // Open registration dialog
      final regBtn = find.text('ثبت‌نام آنلاین').first;
      await tester.tap(regBtn);
      await tester.pumpAndSettle();

      expect(find.text('تأیید و پرداخت'), findsOneWidget);

      await tester.tap(find.text('تأیید و پرداخت'));
      await tester.pumpAndSettle();

      expect(registeredEventId, equals('ws-1'));
    });
  });

  group('SmsCampaignManagerScreen Tests', () {
    testWidgets('Selects audience and triggers bulk SMS send', (tester) async {
      String? sentTitle;

      await tester.pumpWidget(
        MaterialApp(
          home: SmsCampaignManagerScreen(
            onSendCampaign: (title, audience, rec, cost) {
              sentTitle = title;
            },
          ),
        ),
      );

      expect(find.text('مدیریت کمپین‌های پیامک هوشمند'), findsOneWidget);
      expect(find.text('ارسال آنی کمپین پیامکی'), findsOneWidget);

      final sendBtn = find.text('ارسال آنی کمپین پیامکی');
      await tester.ensureVisible(sendBtn);
      await tester.pumpAndSettle();
      await tester.tap(sendBtn);
      await tester.pumpAndSettle();

      expect(sentTitle, isNotNull);
      expect(sentTitle, equals('یادآوری تسویه مانده شهریه'));
    });
  });

  group('StudentSkillMatrixWidget Tests', () {
    testWidgets('Renders skill progression bars and narrative summary', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentSkillMatrixWidget(),
        ),
      );

      expect(find.text('ماتریس رشد مهارتی هنرجو'), findsOneWidget);
      expect(find.text('آرتین بهتویی'), findsOneWidget);
      expect(find.text('خلاقیت و ایده‌پردازی'), findsOneWidget);
      expect(find.text('تحلیل جامع مربی و پایش پیشرفت:'), findsOneWidget);
    });
  });

  group('ArtExhibitionGalleryScreen Tests', () {
    testWidgets('Renders artwork cards and toggles like count', (tester) async {
      String? likedArtId;

      await tester.pumpWidget(
        MaterialApp(
          home: ArtExhibitionGalleryScreen(
            onLike: (id) {
              likedArtId = id;
            },
          ),
        ),
      );

      expect(find.text('گالری و مسابقه آثار برتر ماه'), findsOneWidget);
      expect(find.text('گربه جادویی در جنگل شیشه‌ای'), findsOneWidget);
      expect(find.text('اثر برگزیده ماه 🏆'), findsOneWidget);

      // Tap like on first artwork
      final heartBtn = find.byIcon(Icons.favorite_border).first;
      await tester.tap(heartBtn);
      await tester.pump();

      expect(likedArtId, equals('art-1'));
    });
  });

  group('TeacherPayslipScreen Tests', () {
    testWidgets('Renders teacher payslip and requests payout', (tester) async {
      bool requested = false;

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherPayslipScreen(
            onRequestPayout: () {
              requested = true;
            },
          ),
        ),
      );

      expect(find.text('فیش کارکرد و حقوق اساتید'), findsOneWidget);
      expect(find.text('تأیید شده جهت واریز'), findsOneWidget);
      expect(find.text('درخواست تسویه و انتقال به شماره شبا'), findsOneWidget);

      final payoutBtn = find.text('درخواست تسویه و انتقال به شماره شبا');
      await tester.ensureVisible(payoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(payoutBtn);
      await tester.pump();

      expect(requested, isTrue);
    });
  });
}
