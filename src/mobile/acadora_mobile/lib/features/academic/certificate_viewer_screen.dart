import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class CertificateDetailsModel {
  final String certificateCode;
  final String studentName;
  final String courseTitle;
  final String instructorName;
  final int finalGrade;
  final String issueDateJalali;
  final String qrVerificationUrl;

  CertificateDetailsModel({
    required this.certificateCode,
    required this.studentName,
    required this.courseTitle,
    required this.instructorName,
    required this.finalGrade,
    required this.issueDateJalali,
    required this.qrVerificationUrl,
  });
}

class CertificateViewerScreen extends StatelessWidget {
  final CertificateDetailsModel certificate;
  final VoidCallback? onDownloadPdf;

  const CertificateViewerScreen({
    super.key,
    required this.certificate,
    this.onDownloadPdf,
  });

  @override
  Widget build(BuildContext context) {
    final cert = certificate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('گواهی‌نامه رسمی پایان دوره'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Luxury Golden Certificate Frame
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD4AF37), width: 3),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  const Icon(Icons.workspace_premium,
                      color: Color(0xFFD4AF37), size: 48),
                  const SizedBox(height: 8),
                  const Text('گواهی‌نامه رسمی پایان دوره آموزشی',
                      style: TextStyle(
                          color: Color(0xFF8C6D1F),
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                  const Text('ACADORA ACADEMY OF ART & ANIMATION',
                      style: TextStyle(
                          color: Colors.grey, fontSize: 9, letterSpacing: 1.5)),
                  const Divider(height: 24, color: Color(0xFFD4AF37)),

                  const Text('بدین‌وسیله گواهی می‌شود که هنرجوی گرامی:',
                      style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 6),
                  Text(cert.studentName,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: AcadoraTheme.primaryDark)),
                  const SizedBox(height: 10),

                  Text(
                      'با موفقیت «${cert.courseTitle}» را با هدایت و تدریس ${cert.instructorName} به پایان رسانده و موفق به اخذ نمره ${JalaliUtils.toPersianDigits(cert.finalGrade.toString())} از ۱۰۰ (سطح عالی) گردید.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, height: 1.6, color: Colors.black87)),
                  const SizedBox(height: 20),

                  // QR Code simulation box
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.qr_code_2,
                            size: 70, color: Colors.black87),
                        const SizedBox(height: 4),
                        Text('کد رهگیری: ${cert.certificateCode}',
                            style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.bold)),
                        const Text('اسکن جهت استعلام برخط اصالت مدرک',
                            style: TextStyle(fontSize: 9, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          'تاریخ صدور: ${JalaliUtils.toPersianDigits(cert.issueDateJalali)}',
                          style: const TextStyle(
                              fontSize: 10, color: Colors.grey)),
                      const Text('مهر و امضای الکترونیکی ',
                          style: TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () {
                onDownloadPdf?.call();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'فایل PDF با کیفیت چاپ گواهی‌نامه با موفقیت دانلود شد.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.download),
              label: const Text('دانلود فایل باکیفیت چاپ گواهی‌نامه (PDF)'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }
}
