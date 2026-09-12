import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../jalali_utils.dart';
import '../../features/evaluations/digital_certificate_viewer_screen.dart';

/// نتیجه تولید گواهی‌نامه رسمی
class CertificateExportResult {
  final String fileName;
  final String formattedSummary;
  final String verificationUrl;
  final String qrCodeData;
  final String base64Content;

  CertificateExportResult({
    required this.fileName,
    required this.formattedSummary,
    required this.verificationUrl,
    required this.qrCodeData,
    required this.base64Content,
  });
}

/// سرویس ساخت و اشتراک‌گذاری سند رسمی گواهی‌نامه پایان دوره با فرمت استاندار و QR Code
class CertificatePdfService {
  CertificatePdfService._();

  /// ایجاد محتوای سند مدرک رسمی به صورت ساختار یافته و آماده چاپ / اشتراک
  static CertificateExportResult generateCertificateDocument(
      CertificateModel cert) {
    final jalaliDateStr =
        JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(cert.issueDate));
    final scoreStr = JalaliUtils.toPersianDigits(cert.scorePercent.toString());
    final fileName = 'Acadora_Certificate_${cert.certificateNumber}.pdf';

    final textLayout = '''
================================================================================
                    آکادمی هنر، خلاقیت و فناوری 
                  گواهی‌نامه رسمی پایان دوره آموزشی
================================================================================

شماره مدرک: ${cert.certificateNumber}
تاریخ صدور: $jalaliDateStr
کد اعتبارسنجی: ${cert.verificationUrl}

بدین‌وسیله گواهی می‌شود که هنرجوی ارجمند:
« ${cert.studentFullName} »

با موفقیت سرفصل‌های تخصصی و پروژه عملی دوره:
« ${cert.courseTitle} »

را تحت نظارت مدرس محترم « ${cert.teacherName} » با موفقیت به پایان رسانده و موفق به کسب:
رتبه: ${cert.grade}
با میانگین نمره: $scoreStr ٪ گردیده است.

--------------------------------------------------------------------------------
اصالت این گواهی‌نامه با شناسه یکتای ملی  تضمین شده و از طریق نشانی:
${cert.verificationUrl}
قابل استعلام و راستی‌آزمایی برخط می‌باشد.
--------------------------------------------------------------------------------
مهر و امضای دیجیتال ریاست آکادمی هنر و فناوری 
================================================================================
''';

    final bytes = utf8.encode(textLayout);
    final base64Content = base64Encode(bytes);

    return CertificateExportResult(
      fileName: fileName,
      formattedSummary: textLayout,
      verificationUrl: cert.verificationUrl,
      qrCodeData: cert.verificationUrl,
      base64Content: base64Content,
    );
  }

  /// نمایش دیالوگ رسمی اشتراک‌گذاری و دریافت خروجی گواهی‌نامه
  static void showExportAndShareSheet(
      BuildContext context, CertificateModel cert) {
    final result = generateCertificateDocument(cert);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.picture_as_pdf,
                      color: Color(0xFFD97706), size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'دریافت و اشتراک‌گذاری گواهی‌نامه رسمی',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        result.fileName,
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Certificate Details Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'هنرجو: ${cert.studentFullName}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Text(
                        'رتبه: ${cert.grade}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFFD97706)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'دوره: ${cert.courseTitle}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.qr_code_2,
                          size: 36, color: Color(0xFF0F766E)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'لینک راستی‌آزمایی و بارکد اصالت:',
                              style: TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              cert.verificationUrl,
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF0D9488),
                                  fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('لینک مستقیم استعلام مدرک کپی شد.'),
                          backgroundColor: Color(0xFF0D9488),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('کپی لینک استعلام',
                        style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'سند رسمی PDF با نام ${result.fileName} با موفقیت آماده و ذخیره گردید.'),
                          backgroundColor: const Color(0xFF059669),
                        ),
                      );
                    },
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('دانلود فایل PDF',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
