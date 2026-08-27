import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class InstructorBenchmarkModel {
  final String teacherName;
  final String specialty;
  final double compositeScore;
  final double npsRating;
  final double retentionRatePercent;
  final double onTimeRatePercent;
  final String badge;

  InstructorBenchmarkModel({
    required this.teacherName,
    required this.specialty,
    required this.compositeScore,
    required this.npsRating,
    required this.retentionRatePercent,
    required this.onTimeRatePercent,
    required this.badge,
  });
}

class InstructorBenchmarkMatrixScreen extends StatelessWidget {
  final List<InstructorBenchmarkModel>? benchmarkList;

  const InstructorBenchmarkMatrixScreen({
    super.key,
    this.benchmarkList,
  });

  @override
  Widget build(BuildContext context) {
    final list = benchmarkList ?? [
      InstructorBenchmarkModel(
        teacherName: 'استاد علیرضا بهرامی',
        specialty: 'تصویرسازی دیجیتال و کانسپت‌آرت',
        compositeScore: 96.5,
        npsRating: 9.4,
        retentionRatePercent: 94.2,
        onTimeRatePercent: 98.5,
        badge: 'استاد برتر ماه 🏆',
      ),
      InstructorBenchmarkModel(
        teacherName: 'سرکار خانم شریفی',
        specialty: 'انیمیشن استاپ‌موشن و عروسک‌سازی',
        compositeScore: 93.8,
        npsRating: 9.1,
        retentionRatePercent: 91.0,
        onTimeRatePercent: 96.0,
        badge: 'مربی خلاقیت 🎨',
      ),
      InstructorBenchmarkModel(
        teacherName: 'استاد مهدی رضایی',
        specialty: 'طراحی کمیک و فیگوراتیو',
        compositeScore: 89.2,
        npsRating: 8.8,
        retentionRatePercent: 88.5,
        onTimeRatePercent: 94.0,
        badge: 'مربی برگزیده 🌟',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ماتریس ارزیابی و بنچمارک اساتید'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final item = list[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: index == 0 ? const BorderSide(color: Color(0xFFD4AF37), width: 2) : BorderSide.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AcadoraTheme.primary.withAlpha(20),
                            child: const Icon(Icons.school, color: AcadoraTheme.primary),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.teacherName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              Text(item.specialty, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Text(item.badge, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  // Metrics Grid Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMetricItem('امتیاز کل عملکرد:', '${JalaliUtils.toPersianDigits(item.compositeScore.toString())} از ۱۰۰', AcadoraTheme.primaryDark),
                      _buildMetricItem('رضایت اولیا (NPS):', '${JalaliUtils.toPersianDigits(item.npsRating.toString())} از ۱۰', AcadoraTheme.successColor),
                      _buildMetricItem('نرخ تمدید هنرجو:', '${JalaliUtils.toPersianDigits(item.retentionRatePercent.toString())}٪', AcadoraTheme.accent),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricItem(String label, String val, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
      ],
    );
  }
}
