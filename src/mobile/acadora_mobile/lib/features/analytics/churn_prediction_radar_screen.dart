import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ChurnRiskAlertModel {
  final String studentId;
  final String studentName;
  final String courseName;
  final String riskLevel; // Critical, High, Medium, Low
  final int consecutiveAbsences;
  final int attendanceRatePercent;
  final int overdueDays;
  final List<String> warningReasons;
  final String recommendedAction;

  ChurnRiskAlertModel({
    required this.studentId,
    required this.studentName,
    required this.courseName,
    required this.riskLevel,
    required this.consecutiveAbsences,
    required this.attendanceRatePercent,
    required this.overdueDays,
    required this.warningReasons,
    required this.recommendedAction,
  });
}

class ChurnPredictionRadarScreen extends StatefulWidget {
  final List<ChurnRiskAlertModel>? sampleAlerts;
  final Function(String studentId, String action)? onTriggerIntervention;

  const ChurnPredictionRadarScreen({
    super.key,
    this.sampleAlerts,
    this.onTriggerIntervention,
  });

  @override
  State<ChurnPredictionRadarScreen> createState() => _ChurnPredictionRadarScreenState();
}

class _ChurnPredictionRadarScreenState extends State<ChurnPredictionRadarScreen> {
  late List<ChurnRiskAlertModel> _alerts;

  @override
  void initState() {
    super.initState();
    _alerts = widget.sampleAlerts ?? [
      ChurnRiskAlertModel(
        studentId: 'st-risk-1',
        studentName: 'کیان رضایی',
        courseName: 'طراحی کاراکتر و کمیک',
        riskLevel: 'Critical',
        consecutiveAbsences: 3,
        attendanceRatePercent: 45,
        overdueDays: 14,
        warningReasons: ['۳ جلسه غیبت متوالی', '۱۴ روز تاخیر در پرداخت قسط', 'عدم تحویل پروژه ۲'],
        recommendedAction: 'تماس اضطراری کارشناس و پیشنهاد جلسه جبرانی اختصاصی',
      ),
      ChurnRiskAlertModel(
        studentId: 'st-risk-2',
        studentName: 'سارا محمدی',
        courseName: 'انیمیشن استاپ‌موشن',
        riskLevel: 'Medium',
        consecutiveAbsences: 1,
        attendanceRatePercent: 78,
        overdueDays: 0,
        warningReasons: ['افت نمره ارزیابی میان‌ترم'],
        recommendedAction: 'ارسال پیامک انگیزشی و هدیه تخفیف ورکشاپ تخصصی',
      ),
    ];
  }

  void _handleIntervention(ChurnRiskAlertModel alert) {
    widget.onTriggerIntervention?.call(alert.studentId, alert.recommendedAction);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('اقدام نگهداشت «${alert.recommendedAction}» برای ${alert.studentName} فعال و ثبت گردید.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پایش هوشمند سیگنال‌های ریزش هنرجو'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _alerts.length,
        itemBuilder: (context, index) {
          final alert = _alerts[index];
          final isCritical = alert.riskLevel == 'Critical';

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isCritical ? AcadoraTheme.errorColor : AcadoraTheme.accent,
                width: isCritical ? 2 : 1,
              ),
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
                            radius: 18,
                            backgroundColor: isCritical ? AcadoraTheme.errorColor.withAlpha(25) : AcadoraTheme.accent.withAlpha(25),
                            child: Icon(
                              isCritical ? Icons.warning_amber_rounded : Icons.info_outline,
                              color: isCritical ? AcadoraTheme.errorColor : AcadoraTheme.accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(alert.studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Text(alert.courseName, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isCritical ? AcadoraTheme.errorColor : AcadoraTheme.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isCritical ? 'ریسک بحرانی ریزش' : 'ریسک متوسط',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Risk indicators row
                  Row(
                    children: [
                      Text('درصد حضور: ${JalaliUtils.toPersianDigits(alert.attendanceRatePercent.toString())}٪', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 16),
                      Text('غیبت متوالی: ${JalaliUtils.toPersianDigits(alert.consecutiveAbsences.toString())} جلسه', style: TextStyle(fontSize: 11, color: alert.consecutiveAbsences >= 3 ? AcadoraTheme.errorColor : Colors.black)),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Warning factors chips
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: alert.warningReasons.map((r) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Text(r, style: const TextStyle(fontSize: 10, color: Colors.black87)),
                      );
                    }).toList(),
                  ),
                  const Divider(height: 20),

                  // Recommended action box
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AcadoraTheme.surfaceLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.psychology, size: 18, color: AcadoraTheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'پیشنهاد هوش مصنوعی: ${alert.recommendedAction}',
                            style: const TextStyle(fontSize: 11, color: AcadoraTheme.primaryDark, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  ElevatedButton.icon(
                    onPressed: () => _handleIntervention(alert),
                    icon: const Icon(Icons.phone_callback, size: 16),
                    label: const Text('اقدام نگهداشت و تماس کارشناس'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(40),
                      backgroundColor: isCritical ? AcadoraTheme.errorColor : AcadoraTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
