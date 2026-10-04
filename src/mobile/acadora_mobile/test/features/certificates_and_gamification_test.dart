import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/certificate_viewer_screen.dart';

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

}