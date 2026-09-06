import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/certificate_viewer_screen.dart';
import 'package:acadora_mobile/features/academic/excursion_consent_screen.dart';
import 'package:acadora_mobile/features/gamification/reward_raffle_wheel_screen.dart';
import 'package:acadora_mobile/features/staff/instructor_benchmark_matrix_screen.dart';
import 'package:acadora_mobile/features/system/sms_gateway_monitor_screen.dart';

void main() {
  group('CertificateViewerScreen Tests', () {
    testWidgets('Renders certificate frame and triggers PDF download', (tester) async {
      bool downloaded = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
          home: CertificateViewerScreen(
            onDownloadPdf: () {
              downloaded = true;
            },
          ),
        ),
      )
      );

      expect(find.text('گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('آرتین بهتویی'), findsOneWidget);
      expect(find.textContaining('استاد علیرضا بهرامی'), findsOneWidget);

      final downloadBtn = find.text('دانلود فایل باکیفیت چاپ گواهی‌نامه (PDF)');
      await tester.ensureVisible(downloadBtn);
      await tester.pumpAndSettle();
      await tester.tap(downloadBtn);
      await tester.pump();

      expect(downloaded, isTrue);
    });
  });

  group('RewardRaffleWheelScreen Tests', () {
    testWidgets('Spins wheel and wins prize', (tester) async {
      String? wonPrizeName;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
          home: RewardRaffleWheelScreen(
            initialCoins: 120,
            onWinPrize: (p, c) {
              wonPrizeName = p;
            },
          ),
        ),
      )
      );

      expect(find.text('گردونه شانس و جوایز پایان ترم'), findsOneWidget);
      expect(find.textContaining('۱۲۰ سکه'), findsOneWidget);

      // Tap spin
      final spinBtn = find.text('چرخاندن گردونه (کسر ۵۰ سکه)');
      await tester.ensureVisible(spinBtn);
      await tester.pumpAndSettle();
      await tester.tap(spinBtn);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('🎉 تبریک! جایزه برنده شدید!'), findsOneWidget);
      expect(wonPrizeName, equals('ست ماژیک حرفه‌ای تاچ ۲۴ رنگ'));
    });
  });

  group('SmsGatewayMonitorScreen Tests', () {
    testWidgets('Renders gateway list and switches primary', (tester) async {
      String? newPrimary;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
          home: SmsGatewayMonitorScreen(
            onSwitchPrimary: (name) {
              newPrimary = name;
            },
          ),
        ),
      )
      );

      expect(find.text('پایش و روتینگ درگاه‌های پیامک'), findsOneWidget);
      expect(find.text('کاوه‌نگار (Kavenegar)'), findsOneWidget);

      // Switch to FarazSMS
      await tester.tap(find.text('تنظیم به عنوان درگاه اصلی').first);
      await tester.pump();

      expect(newPrimary, equals('فراز اس‌ام‌اس (FarazSMS)'));
    });
  });

  group('ExcursionConsentScreen Tests', () {
    testWidgets('Renders excursion details and submits digital consent', (tester) async {
      String? signedGuardian;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
          home: ExcursionConsentScreen(
            onSubmitConsent: (g, p) {
              signedGuardian = g;
            },
          ),
        ),
      )
      );

      expect(find.text('رضایت‌نامه دیجیتال اردوی آموزشی'), findsOneWidget);
      expect(find.textContaining('استودیو پویانمایی صبا'), findsWidgets);

      final submitBtn = find.text('امضای دیجیتال و تایید نهایی رضایت‌نامه');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pump();

      expect(signedGuardian, equals('حسن بهتویی'));
    });
  });

  group('InstructorBenchmarkMatrixScreen Tests', () {
    testWidgets('Renders top teachers leaderboard cards and badges', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
          home: InstructorBenchmarkMatrixScreen(),
        ),
      )
      );

      expect(find.text('ماتریس ارزیابی و بنچمارک اساتید'), findsOneWidget);
      expect(find.text('استاد علیرضا بهرامی'), findsOneWidget);
      expect(find.text('استاد برتر ماه 🏆'), findsOneWidget);
      expect(find.text('سرکار خانم شریفی'), findsOneWidget);
    });
  });
}