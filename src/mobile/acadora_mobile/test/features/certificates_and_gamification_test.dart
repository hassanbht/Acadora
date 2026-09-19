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
            certificate: CertificateDetailsModel(
              certificateCode: 'TEST-CERT-0001',
              studentName: 'دانش‌آموز آزمایشی',
              courseTitle: 'دوره آزمایشی',
              instructorName: 'مدرس آزمایشی',
              finalGrade: 90,
              issueDateJalali: '۱۴۰۳/۰۱/۰۱',
              qrVerificationUrl: 'https://acadora.ir/verify/TEST-CERT-0001',
            ),
            onDownloadPdf: () {
              downloaded = true;
            },
          ),
        ),
      )
      );

      expect(find.text('گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('دانش‌آموز آزمایشی'), findsOneWidget);
      expect(find.textContaining('مدرس آزمایشی'), findsOneWidget);

      final downloadBtn = find.text('دانلود فایل باکیفیت چاپ گواهی‌نامه (PDF)');
      await tester.ensureVisible(downloadBtn);
      await tester.pumpAndSettle();
      await tester.tap(downloadBtn);
      await tester.pumpAndSettle();

      expect(downloaded, isTrue);
      expect(find.text('اشتراک‌گذاری تصویر باکیفیت (PNG)'), findsOneWidget);
      expect(find.text('اشتراک‌گذاری فایل رسمی (PDF)'), findsOneWidget);
    });

    testWidgets('CertificateViewerScreen copies verification link to clipboard', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: CertificateViewerScreen(
              certificate: CertificateDetailsModel(
                certificateCode: 'TEST-CERT-0002',
                studentName: 'سارا احمدی',
                courseTitle: 'پویانمایی ۲ بعدی',
                instructorName: 'استاد رضایی',
                finalGrade: 95,
                issueDateJalali: '۱۴۰۳/۰۶/۳۱',
                qrVerificationUrl: 'https://acadora.ir/verify/TEST-CERT-0002',
              ),
            ),
          ),
        ),
      );

      // Tap the copy button in AppBar
      final copyIcon = find.byIcon(Icons.copy).first;
      await tester.tap(copyIcon);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('لینک استعلام برخط گواهی‌نامه کپی گردید.'), findsOneWidget);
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
          home: InstructorBenchmarkMatrixScreen(
            benchmarkList: [
              InstructorBenchmarkModel(
                teacherName: 'مدرس آزمایشی یک',
                specialty: 'تخصص آزمایشی',
                compositeScore: 95.0,
                npsRating: 9.0,
                retentionRatePercent: 90.0,
                onTimeRatePercent: 95.0,
                badge: 'استاد برتر ماه 🏆',
              ),
              InstructorBenchmarkModel(
                teacherName: 'مدرس آزمایشی دو',
                specialty: 'تخصص آزمایشی',
                compositeScore: 90.0,
                npsRating: 8.5,
                retentionRatePercent: 88.0,
                onTimeRatePercent: 92.0,
                badge: 'مربی خلاقیت 🎨',
              ),
            ],
          ),
        ),
      )
      );

      expect(find.text('ماتریس ارزیابی و بنچمارک اساتید'), findsOneWidget);
      expect(find.text('مدرس آزمایشی یک'), findsOneWidget);
      expect(find.text('استاد برتر ماه 🏆'), findsOneWidget);
      expect(find.text('مدرس آزمایشی دو'), findsOneWidget);
    });
  });
}