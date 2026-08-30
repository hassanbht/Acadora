import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import 'widgets/kpi_metric_card.dart';
import 'expense_logger_screen.dart';
import 'pos_cash_reconciliation_screen.dart';
import '../../academic/presentation/weekly_schedule_report_screen.dart';
import '../../../../core/jalali_utils.dart';

class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(managerControllerProvider);
    final theme = Theme.of(context);
    final summary = state.summary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('داشبورد عملیاتی و مالی مدیریت'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'برنامه هفتگی و مدیریت کلاس‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const WeeklyScheduleReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'ثبت هزینه‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ExpenseLoggerScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.point_of_sale_outlined),
            tooltip: 'تسویه کارت‌خوان و صندوق',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const PosCashReconciliationScreen()),
              );
            },
          ),
        ],
      ),
      body: summary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref.read(managerControllerProvider.notifier).loadAllData(),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Financial Quick Highlights Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('وصولی امروز آموزشگاه', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(_formatNumber(summary.todayRevenueTomans))} تومان',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text('درآمد ماه جاری', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(_formatNumber(summary.monthlyRevenueTomans))} تومان',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    const Text('شاخص‌های عملیاتی امروز', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 12),

                    // Grid of 4 Key Operational Metrics
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.35,
                      children: [
                        KpiMetricCard(
                          title: 'کلاس‌های امروز',
                          value: '${JalaliUtils.toPersianDigits(summary.todayClassesCount.toString())} کلاس',
                          subtitle: '۱۲ استاد فعال',
                          icon: Icons.school_outlined,
                          color: const Color(0xFF0D9488),
                        ),
                        KpiMetricCard(
                          title: 'هنرجویان حاضر',
                          value: '${JalaliUtils.toPersianDigits(summary.todayActiveStudentsCount.toString())} نفر',
                          subtitle: 'تردد زنده',
                          icon: Icons.people_outline,
                          color: Colors.indigo,
                        ),
                        KpiMetricCard(
                          title: 'غیبت‌های پیگیری‌نشده',
                          value: '${JalaliUtils.toPersianDigits(summary.todayAbsencesCount.toString())} مورد',
                          subtitle: 'نیاز به تماس منشی',
                          icon: Icons.person_off_outlined,
                          color: Colors.redAccent,
                          isWarning: true,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('انتقال به لیست غایبان امروز')),
                            );
                          },
                        ),
                        KpiMetricCard(
                          title: 'اقساط معوقه سررسید',
                          value: '${JalaliUtils.toPersianDigits(summary.overdueInstallmentsCount.toString())} فقره',
                          subtitle: 'ارسال پیامک یادآوری',
                          icon: Icons.access_alarms,
                          color: Colors.amber.shade800,
                          isWarning: true,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('انتقال به لیست اقساط معوقه')),
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    const Text('بهره‌وری فضا و آتلیه‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 10),

                    // Room & Systems Utilization Card
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('ضریب اشغال آتلیه‌ها و سیستم‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text(
                                  '${JalaliUtils.toPersianDigits(summary.roomUtilizationRatePercent.toString())}٪',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0D9488)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: summary.roomUtilizationRatePercent / 100,
                                minHeight: 8,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0D9488)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),
                    const Text('عملیات مالی و صندوق', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 10),

                    // Action buttons row
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const ExpenseLoggerScreen()),
                              );
                            },
                            icon: const Icon(Icons.add_shopping_cart, size: 16),
                            label: const Text('ثبت هزینه جدید', style: TextStyle(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const PosCashReconciliationScreen()),
                              );
                            },
                            icon: const Icon(Icons.receipt_long, size: 16),
                            label: const Text('تسویه پوز و صندوق', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
