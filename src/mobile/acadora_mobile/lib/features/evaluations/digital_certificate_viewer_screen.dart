import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/services/certificate_pdf_service.dart';
import '../../core/theme.dart';

class CertificateModel {
  final String certificateNumber;
  final String studentFullName;
  final String courseTitle;
  final String teacherName;
  final String grade;
  final double scorePercent;
  final DateTime issueDate;
  final String verificationUrl;

  CertificateModel({
    required this.certificateNumber,
    required this.studentFullName,
    required this.courseTitle,
    required this.teacherName,
    required this.grade,
    required this.scorePercent,
    required this.issueDate,
    required this.verificationUrl,
  });
}

class DigitalCertificateViewerScreen extends StatelessWidget {
  final CertificateModel sampleCertificate;
  final VoidCallback? onShare;

  const DigitalCertificateViewerScreen({
    super.key,
    required this.sampleCertificate,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final cert = sampleCertificate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('گواهی‌نامه رسمی پایان دوره'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'دریافت نسخه PDF گواهی‌نامه',
            onPressed: () {
              CertificatePdfService.showExportAndShareSheet(context, cert);
            },
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'اشتراک‌گذاری مدرک',
            onPressed: () {
              onShare?.call();
              CertificatePdfService.showExportAndShareSheet(context, cert);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Formal Certificate Border Frame
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AcadoraTheme.accent, width: 3),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  // Logo / Emblem
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.workspace_premium,
                          color: AcadoraTheme.accent, size: 36),
                      SizedBox(width: 8),
                      Text(
                        'آکادمی هنر و فناوری ',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AcadoraTheme.primaryDark),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 1.5,
                    width: 200,
                    color: AcadoraTheme.accent.withAlpha(120),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'گواهی‌نامه موفقیت و پایان دوره آموزشی',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AcadoraTheme.primary),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'بدین‌وسیله گواهی می‌شود که هنرجوی ارجمند',
                    style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    cert.studentFullName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: AcadoraTheme.primaryDark),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'با موفقیت سرفصل‌های تخصصی دوره',
                    style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '«${cert.courseTitle}»',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'با رتبه: ${cert.grade} (نمره: ${JalaliUtils.toPersianDigits(cert.scorePercent.toString())}٪)',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AcadoraTheme.successColor),
                      ),
                    ],
                  ),
                  const Divider(height: 28),

                  // Bottom signature & QR Code
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مدرس دوره: ${cert.teacherName}',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                              'تاریخ صدور: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(cert.issueDate))}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text('شماره مدرک: ${cert.certificateNumber}',
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                      // QR Code Seal
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          border: Border.all(
                              color: AcadoraTheme.primary, width: 1.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.qr_code_2,
                                size: 54, color: AcadoraTheme.primaryDark),
                            Text('استعلام اصالت',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: AcadoraTheme.primary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Verification Info Card
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified,
                    color: AcadoraTheme.successColor),
                title: const Text('اصالت‌سنجی برخط گواهینامه',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text(
                  'این گواهی دارای امضای دیجیتال و شناسه یکتا در سامانه سراسری  است.\nکد رهگیری: ${cert.certificateNumber}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
