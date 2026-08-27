import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class TeacherNpsRatingModel {
  final String teacherName;
  final double averageRating;
  final int reviewsCount;

  TeacherNpsRatingModel({
    required this.teacherName,
    required this.averageRating,
    required this.reviewsCount,
  });
}

class NpsAnalyticsReportScreen extends StatelessWidget {
  final int npsScore;
  final int totalReviews;
  final double promotersPercent;
  final double passivesPercent;
  final double detractorsPercent;
  final List<TeacherNpsRatingModel>? teacherRatings;

  const NpsAnalyticsReportScreen({
    super.key,
    this.npsScore = 68,
    this.totalReviews = 142,
    this.promotersPercent = 76.1,
    this.passivesPercent = 18.3,
    this.detractorsPercent = 5.6,
    this.teacherRatings,
  });

  @override
  Widget build(BuildContext context) {
    final ratings = teacherRatings ?? [
      TeacherNpsRatingModel(teacherName: 'استاد علیرضا بهرامی', averageRating: 9.4, reviewsCount: 52),
      TeacherNpsRatingModel(teacherName: 'سرکار خانم شریفی', averageRating: 9.1, reviewsCount: 46),
      TeacherNpsRatingModel(teacherName: 'استاد مهدی رضایی', averageRating: 8.8, reviewsCount: 44),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('شاخص خالص ترویج‌کنندگان (NPS)'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // NPS Gauge Summary Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.primaryDark, Color(0xFF064E3B)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  const Text('شاخص کلی رضایت و وفاداری والدین (NPS)', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '+${JalaliUtils.toPersianDigits(npsScore.toString())}',
                        style: const TextStyle(color: AcadoraTheme.accent, fontWeight: FontWeight.bold, fontSize: 36),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('سطح عالی 🌟', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('مبتنی بر نظرسنجی از ${JalaliUtils.toPersianDigits(totalReviews.toString())} ولی هنرجو در پایان ترم', style: const TextStyle(color: Colors.white60, fontSize: 10)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Breakdown Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('تفکیک گروه‌های سه‌گانه پاسخ‌دهندگان:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),
                    _buildGroupRow('مروجان وفادار (امتیاز ۹ و ۱۰):', '${JalaliUtils.toPersianDigits(promotersPercent.toString())}٪', AcadoraTheme.successColor),
                    _buildGroupRow('خنثی و منفعل (امتیاز ۷ و ۸):', '${JalaliUtils.toPersianDigits(passivesPercent.toString())}٪', AcadoraTheme.accent),
                    _buildGroupRow('منتقدان و ناراضی (امتیاز ۰ تا ۶):', '${JalaliUtils.toPersianDigits(detractorsPercent.toString())}٪', AcadoraTheme.errorColor),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Teacher Ratings Table
            const Text('رتبه‌بندی رضایت از اساتید و مربیان:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            ...ratings.map((t) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.school, color: AcadoraTheme.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(t.teacherName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.star, color: Colors.amber, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${JalaliUtils.toPersianDigits(t.averageRating.toString())} از ۱۰',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AcadoraTheme.primaryDark),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupRow(String label, String val, Color col) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[800])),
            ],
          ),
          Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: col)),
        ],
      ),
    );
  }
}
