import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ShowcaseCourseModel {
  final String title;
  final String ageGroup;
  final int tuitionTomans;

  ShowcaseCourseModel({
    required this.title,
    required this.ageGroup,
    required this.tuitionTomans,
  });
}

class PublicAcademyShowcaseScreen extends StatelessWidget {
  final String academyName;
  final String tagline;
  final int branchesCount;
  final int totalStudents;
  final List<ShowcaseCourseModel>? courses;
  final VoidCallback? onRegisterDirectly;

  const PublicAcademyShowcaseScreen({
    super.key,
    this.academyName = 'آکادمی هنر و فناوری‌های نوین ',
    this.tagline = 'پرورش خلاقیت، مهارت‌های دیجیتال و هنر معاصر برای نسل آینده',
    this.branchesCount = 3,
    this.totalStudents = 450,
    this.courses,
    this.onRegisterDirectly,
  });

  @override
  Widget build(BuildContext context) {
    final list = courses ??
        [
          ShowcaseCourseModel(
              title: 'دوره جامع کانسپت‌آرت و تصویرسازی دیجیتال',
              ageGroup: '۹ تا ۱۶ سال',
              tuitionTomans: 1800000),
          ShowcaseCourseModel(
              title: 'کارگاه تخصصی انیمیشن استاپ‌موشن و عروسک‌سازی',
              ageGroup: '۷ تا ۱۴ سال',
              tuitionTomans: 1500000),
          ShowcaseCourseModel(
              title: 'ورکشاپ طراحی کاراکتر و کمیک‌استریپ برداری',
              ageGroup: '۱۰ تا ۱۸ سال',
              tuitionTomans: 1400000),
        ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ویترین و پورتال عمومی آکادمی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Banner
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.primaryDark, Color(0xFF0F766E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(academyName,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(tagline,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildPill(
                          '${JalaliUtils.formatNumber(branchesCount)} شعبه فعال در تهران'),
                      const SizedBox(width: 8),
                      _buildPill(
                          '${JalaliUtils.formatNumber(totalStudents)}+ هنرجوی فعال'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text('دوره‌های آموزشی در حال ثبت‌نام:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            ...list.map((c) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('رده سنی: ${c.ageGroup}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey)),
                            Text(
                              JalaliUtils.formatPrice(c.tuitionTomans,
                                  unit: 'تومان'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AcadoraTheme.primaryDark,
                                  fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: () {
                onRegisterDirectly?.call();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content:
                        Text('فرم ثبت‌نام آنلاین مستقیم با موفقیت باز شد.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.how_to_reg),
              label: const Text('ثبت‌نام آنلاین مستقیم هنرجوی جدید'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPill(String txt) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(txt,
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}
