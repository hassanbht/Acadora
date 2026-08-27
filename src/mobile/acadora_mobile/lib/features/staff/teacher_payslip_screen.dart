import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class TeacherPayslipModel {
  final String id;
  final String periodMonthJalali;
  final int totalSessions;
  final int grossAmountTomans;
  final int bonusAmountTomans;
  final int deductionAmountTomans;
  final int netAmountTomans;
  final String status;
  final bool isApproved;

  TeacherPayslipModel({
    required this.id,
    required this.periodMonthJalali,
    required this.totalSessions,
    required this.grossAmountTomans,
    required this.bonusAmountTomans,
    required this.deductionAmountTomans,
    required this.netAmountTomans,
    this.status = 'Approved',
    this.isApproved = true,
  });
}

class TeacherPayslipScreen extends StatelessWidget {
  final TeacherPayslipModel? samplePayslip;
  final VoidCallback? onRequestPayout;

  const TeacherPayslipScreen({
    super.key,
    this.samplePayslip,
    this.onRequestPayout,
  });

  @override
  Widget build(BuildContext context) {
    final payslip = samplePayslip ??
        TeacherPayslipModel(
          id: 'pay-2026-08',
          periodMonthJalali: 'شهریور ۱۴۰۵',
          totalSessions: 16,
          grossAmountTomans: 5600000,
          bonusAmountTomans: 800000,
          deductionAmountTomans: 150000,
          netAmountTomans: 6250000,
          status: 'Approved',
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('فیش کارکرد و حقوق اساتید'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Payslip Summary Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F766E)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('فیش حقوقی دوره:', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          const SizedBox(height: 4),
                          Text(payslip.periodMonthJalali, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'تأیید شده جهت واریز',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24, color: Colors.white24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مبلغ خالص قابل دریافت:', style: TextStyle(color: Colors.white, fontSize: 13)),
                      Text(
                        '${JalaliUtils.toPersianDigits(payslip.netAmountTomans.toString())} تومان',
                        style: const TextStyle(color: AcadoraTheme.accent, fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Detailed Breakdown
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ریز محاسبات و آیتم‌های مالی دوره:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),
                    _buildRow('تعداد کل جلسات تشکیل‌شده:', '${JalaliUtils.toPersianDigits(payslip.totalSessions.toString())} جلسه'),
                    _buildRow('کارکرد ناخالص جلسات:', '${JalaliUtils.toPersianDigits(payslip.grossAmountTomans.toString())} تومان'),
                    _buildRow('پاداش و کارانه رضایت والدین:', '+ ${JalaliUtils.toPersianDigits(payslip.bonusAmountTomans.toString())} تومان', color: AcadoraTheme.successColor),
                    _buildRow('کسورات تنخواه / بیمه:', '- ${JalaliUtils.toPersianDigits(payslip.deductionAmountTomans.toString())} تومان', color: AcadoraTheme.errorColor),
                    const Divider(height: 20),
                    _buildRow(
                      'خالص واریزی به حساب استاد:',
                      '${JalaliUtils.toPersianDigits(payslip.netAmountTomans.toString())} تومان',
                      isBold: true,
                      color: AcadoraTheme.primaryDark,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () {
                onRequestPayout?.call();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('درخواست تسویه حساب به امور مالی ارسال گردید.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.account_balance_wallet),
              label: const Text('درخواست تسویه و انتقال به شماره شبا'),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[800])),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
