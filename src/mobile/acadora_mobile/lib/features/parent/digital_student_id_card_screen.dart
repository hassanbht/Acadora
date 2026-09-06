import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class StudentIdCardModel {
  final String studentName;
  final String nationalCode;
  final String cardNumber;
  final String courseTitle;
  final String academicStatus;
  final DateTime validUntil;
  final String? photoUrl;

  StudentIdCardModel({
    required this.studentName,
    required this.nationalCode,
    required this.cardNumber,
    required this.courseTitle,
    required this.academicStatus,
    required this.validUntil,
    this.photoUrl,
  });
}

class DigitalStudentIdCardScreen extends StatelessWidget {
  final StudentIdCardModel? sampleCard;

  const DigitalStudentIdCardScreen({
    super.key,
    this.sampleCard,
  });

  @override
  Widget build(BuildContext context) {
    final card = sampleCard ??
        StudentIdCardModel(
          studentName: 'آرتین بهتویی',
          nationalCode: '0012345678',
          cardNumber: 'CARD-2026-9823',
          courseTitle: 'تصویرسازی دیجیتال و انیمیشن دوبعدی',
          academicStatus: 'ثبت‌نام قطعی (ترم جاری)',
          validUntil: DateTime.now().add(const Duration(days: 120)),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('کارت عضویت دیجیتال هنرجو'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تصویر کارت عضویت برای اشتراک‌گذاری آماده شد.'),
                  backgroundColor: AcadoraTheme.successColor,
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Realistic Card Container
            Container(
              height: 230,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF0F766E), // Teal 700
                    Color(0xFF1E293B), // Slate 800
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(50),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Watermark Logo
                  Positioned(
                    left: -20,
                    bottom: -20,
                    child: Icon(Icons.palette_outlined,
                        size: 140, color: Colors.white.withAlpha(15)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Card Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.school,
                                    color: AcadoraTheme.accent, size: 22),
                                SizedBox(width: 8),
                                Text(
                                  'آکادمی هنر و فناوری آکادورا',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AcadoraTheme.successColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'عضو فعال',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),

                        // Card Body (Photo & Student Details)
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.white24,
                              child: Text(
                                card.studentName[0],
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    card.studentName,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'کد ملی: ${JalaliUtils.toPersianDigits(card.nationalCode)}',
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                  Text(
                                    card.courseTitle,
                                    style: const TextStyle(
                                        color: AcadoraTheme.accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Card Footer
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'شناسه کارت: ${card.cardNumber}',
                              style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 10,
                                  fontFamily: 'monospace'),
                            ),
                            Text(
                              'اعتبار: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(card.validUntil))}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Barcode & Gate Entry Container
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withAlpha(50)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(10),
                      blurRadius: 6,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.qr_code_scanner,
                          color: AcadoraTheme.primary, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'بارکد ورود به آموزشگاه و گیت تردد',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AcadoraTheme.primaryDark),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Barcode graphic
                  Container(
                    height: 50,
                    width: 260,
                    color: Colors.black,
                    child: Center(
                      child: Text(
                        '||| | |||| | ||| |||| | || ||||',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            letterSpacing: 4,
                            fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    JalaliUtils.toPersianDigits('9823410582'),
                    style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'این بارکد برای تردد در گیت ورودی و امانت کتاب و تجهیزات اتاق معتبر است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[700], fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
