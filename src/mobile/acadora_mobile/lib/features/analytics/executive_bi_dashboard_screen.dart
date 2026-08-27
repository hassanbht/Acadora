import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class CourseProfitabilityModel {
  final String courseName;
  final int revenueTomans;
  final int studentCount;
  final int profitMarginPercent;

  CourseProfitabilityModel({
    required this.courseName,
    required this.revenueTomans,
    required this.studentCount,
    required this.profitMarginPercent,
  });
}

class ExecutiveBiDashboardScreen extends StatelessWidget {
  final int totalRevenueTomans;
  final int netProfitTomans;
  final double grossMarginPercent;
  final int activeStudentsCount;
  final double retentionRatePercent;
  final List<CourseProfitabilityModel>? courseProfitability;

  const ExecutiveBiDashboardScreen({
    super.key,
    this.totalRevenueTomans = 145000000,
    this.netProfitTomans = 83000000,
    this.grossMarginPercent = 57.2,
    this.activeStudentsCount = 185,
    this.retentionRatePercent = 88.5,
    this.courseProfitability,
  });

  @override
  Widget build(BuildContext context) {
    final courses = courseProfitability ?? [
      CourseProfitabilityModel(courseName: 'تصویرسازی دیجیتال پیشرفته', revenueTomans: 58000000, studentCount: 48, profitMarginPercent: 64),
      CourseProfitabilityModel(courseName: 'انیمیشن دوبعدی استاپ‌موشن', revenueTomans: 42000000, studentCount: 35, profitMarginPercent: 58),
      CourseProfitabilityModel(courseName: 'طراحی کاراکتر و کمیک', revenueTomans: 45000000, studentCount: 40, profitMarginPercent: 52),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('داشبورد هوش تجاری و تحلیل مدیر'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Revenue & Net Profit Cards Row
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'درآمد کل دوره',
                    value: '${JalaliUtils.toPersianDigits(totalRevenueTomans.toString())} تومان',
                    icon: Icons.account_balance_wallet,
                    color: AcadoraTheme.primaryDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'سود خالص عملیاتی',
                    value: '${JalaliUtils.toPersianDigits(netProfitTomans.toString())} تومان',
                    subtitle: 'حاشیه سود: ${JalaliUtils.toPersianDigits(grossMarginPercent.toString())}٪',
                    icon: Icons.trending_up,
                    color: AcadoraTheme.successColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Students & Retention Row
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'هنرجویان فعال',
                    value: '${JalaliUtils.toPersianDigits(activeStudentsCount.toString())} نفر',
                    icon: Icons.people,
                    color: AcadoraTheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'نرخ ماندگاری (Retention)',
                    value: '${JalaliUtils.toPersianDigits(retentionRatePercent.toString())}٪',
                    icon: Icons.loyalty,
                    color: AcadoraTheme.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Revenue Trend Simulation Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('روند رشد درآمد ماهانه (فصل تابستان):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('واحد: میلیون تومان', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildBarRow('تیر ماه ۱۴۰۵', 110, 150),
                  _buildBarRow('مرداد ماه ۱۴۰۵', 132, 150),
                  _buildBarRow('شهریور ماه ۱۴۰۵', 145, 150, isHighlight: true),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Course Profitability Breakdown Table
            const Text('سودآوری تفکیکی دپارتمان‌ها و دوره‌ها:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            ...courses.map((c) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(c.courseName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AcadoraTheme.successColor.withAlpha(25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'حاشیه سود: ${JalaliUtils.toPersianDigits(c.profitMarginPercent.toString())}٪',
                                style: const TextStyle(color: AcadoraTheme.successColor, fontWeight: FontWeight.bold, fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('درآمد: ${JalaliUtils.toPersianDigits(c.revenueTomans.toString())} تومان', style: TextStyle(fontSize: 12, color: Colors.grey[800])),
                            Text('تعداد هنرجو: ${JalaliUtils.toPersianDigits(c.studentCount.toString())} نفر', style: const TextStyle(fontSize: 11, color: Colors.grey)),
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

  Widget _buildMetricCard({required String title, required String value, String? subtitle, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(60)),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(8), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ],
      ),
    );
  }

  Widget _buildBarRow(String label, int val, int maxVal, {bool isHighlight = false}) {
    final ratio = val / maxVal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(fontSize: 11, fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal)),
              Text('${JalaliUtils.toPersianDigits(val.toString())} م.ت', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(isHighlight ? AcadoraTheme.primary : AcadoraTheme.accent),
            ),
          ),
        ],
      ),
    );
  }
}
