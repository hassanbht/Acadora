import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class TeacherContractModel {
  final String id;
  final String teacherName;
  final String payrollModel;
  final int baseSalaryTomans;
  final int perSessionRateTomans;
  final double revenueSharePercentage;
  final String iban;
  final bool isActive;
  final DateTime effectiveFrom;

  TeacherContractModel({
    required this.id,
    required this.teacherName,
    required this.payrollModel,
    required this.baseSalaryTomans,
    required this.perSessionRateTomans,
    required this.revenueSharePercentage,
    required this.iban,
    this.isActive = true,
    required this.effectiveFrom,
  });
}

class TeacherContractManagementScreen extends StatelessWidget {
  final TeacherContractModel? sampleContract;

  const TeacherContractManagementScreen({
    super.key,
    this.sampleContract,
  });

  @override
  Widget build(BuildContext context) {
    final contract = sampleContract ??
        TeacherContractModel(
          id: 'ctr-teacher-101',
          teacherName: 'استاد علیرضا بهرامی',
          payrollModel: 'ترکیبی (پایه ثابت + جلسه‌ای)',
          baseSalaryTomans: 8000000,
          perSessionRateTomans: 350000,
          revenueSharePercentage: 20.0,
          iban: 'IR980120000000008765432100',
          effectiveFrom: DateTime.now().subtract(const Duration(days: 90)),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('قرارداد مالی و مدل دستمزد مدرس'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Contract Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.primaryDark, Color(0xFF1E293B)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(25), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 22,
                            backgroundColor: Colors.white24,
                            child: Icon(Icons.badge, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(contract.teacherName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text('شناسه قرارداد: ${contract.id}', style: const TextStyle(color: Colors.white60, fontSize: 10, fontFamily: 'monospace')),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('قرارداد فعال', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Financial Parameters Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.account_balance, color: AcadoraTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text('مفاد مالی و فرمول محاسبه کارکرد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    const Divider(height: 20),
                    _buildContractRow('مدل محاسباتی قرارداد:', contract.payrollModel, isHighlight: true),
                    _buildContractRow('حقوق پایه ثابت ماهانه:', '${JalaliUtils.toPersianDigits(contract.baseSalaryTomans.toString())} تومان'),
                    _buildContractRow('نرخ دستمزد هر جلسه مصوب:', '${JalaliUtils.toPersianDigits(contract.perSessionRateTomans.toString())} تومان'),
                    _buildContractRow('درصد سهم از فروش دوره‌ها:', '${JalaliUtils.toPersianDigits(contract.revenueSharePercentage.toString())}٪'),
                    _buildContractRow('تاریخ شروع همکاری:', JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(contract.effectiveFrom))),
                    const Divider(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.credit_card, size: 18, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('شماره شبا جهت واریز تسویه:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              const SizedBox(height: 2),
                              Text(
                                contract.iban,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace', letterSpacing: 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Invariant Notice
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withAlpha(50)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user, color: AcadoraTheme.primary, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'محاسبه کارکرد مدرس صرفاً پس از Finalize شدن حضور و غیاب هر جلسه به صورت خودکار در فیش حقوقی لحاظ می‌گردد.',
                      style: TextStyle(fontSize: 11, height: 1.4, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContractRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[800])),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isHighlight ? AcadoraTheme.primary : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
