import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import 'widgets/kpi_metric_card.dart';
import 'expense_logger_screen.dart';
import 'pos_cash_reconciliation_screen.dart';
import '../../academic/presentation/weekly_schedule_report_screen.dart';
import '../../../../core/jalali_utils.dart';
import '../../academic/data/academic_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../requests/presentation/requests_approval_center_screen.dart';
import '../../requests/data/requests_repository.dart';
import '../../certificates/presentation/course_certificates_management_screen.dart';

class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(managerControllerProvider);
    final summary = state.summary;
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final role = user?.role;
    final caps = user?.capabilities ?? const [];

    // Financial Privacy:
    // گزارش‌های مالی، وصولی امروز و درآمد کل آموزشگاه فقط توسط مدیریت و ادمین قابل مشاهده است و از دسترسی منشی (staff) سلب شده است.
    final isStaff = authState.activeExperience == 'staff' || role == 'staff';
    final isManagerOrAdmin = authState.isAdmin ||
        authState.activeExperience == 'manager' ||
        role == 'manager' ||
        role == 'admin' ||
        role == 'owner';

    final canViewRevenue = !isStaff && isManagerOrAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Text(isStaff
            ? 'میز کار و داشبورد پذیرش'
            : 'داشبورد عملیاتی و مالی مدیریت'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'برنامه هفتگی و مدیریت کلاس‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const WeeklyScheduleReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'ثبت هزینه‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const ExpenseLoggerScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.point_of_sale_outlined),
            tooltip: 'تسویه کارت‌خوان و صندوق',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const PosCashReconciliationScreen()),
              );
            },
          ),
        ],
      ),
      body: summary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(managerControllerProvider.notifier).loadAllData(),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Financial & Date Quick Highlights Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0D9488).withOpacity(0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Row: Date & Shift Status Badge
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.today,
                                      color: Colors.white70, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'امروز ${summary.todayDayName} ${summary.todayJalaliFormatted}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                        radius: 3.5,
                                        backgroundColor: Color(0xFF10B981)),
                                    SizedBox(width: 5),
                                    Text('صندوق فعال • شیفت منشی',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),
                          const Divider(color: Colors.white24, height: 1),
                          const SizedBox(height: 14),

                          if (canViewRevenue) ...[
                            // Financial Highlights Columns (مخصوص مدیریت و ادمین)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('وصولی امروز آموزشگاه',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${JalaliUtils.toPersianDigits(_formatNumber(summary.todayRevenueTomans))} تومان',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text('درآمد ماه جاری (شهریه)',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${JalaliUtils.toPersianDigits(_formatNumber(summary.monthlyRevenueTomans))} تومان',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ] else ...[
                            // Operational Shift Highlights for Staff / Secretary (بدون نمایش مبالغ مالی کل آموزشگاه)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('کلاس‌های فعال نوبت امروز',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${JalaliUtils.toPersianDigits(summary.todayClassesCount.toString())} کلاس فعال',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const Text('اساتید حاضر در شیفت',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${JalaliUtils.toPersianDigits(summary.activeTeachersTodayCount.toString())} استاد',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.lock_outline,
                                      size: 13, color: Colors.white70),
                                  SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'گزارشات وصولی و درآمد مالی کل آموزشگاه در دسترسی مدیریت قرار دارد',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 10),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    const Text('شاخص‌های عملیاتی زنده امروز',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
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
                          title: 'کلاس‌های فعال امروز',
                          value:
                              '${JalaliUtils.toPersianDigits(summary.todayClassesCount.toString())} کلاس',
                          subtitle:
                              '${JalaliUtils.toPersianDigits(summary.activeTeachersTodayCount.toString())} استاد در حال تدریس',
                          icon: Icons.school_outlined,
                          color: const Color(0xFF0D9488),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const WeeklyScheduleReportScreen()),
                            );
                          },
                        ),
                        KpiMetricCard(
                          title: 'هنرجویان حاضر و فعال',
                          value:
                              '${JalaliUtils.toPersianDigits(summary.todayActiveStudentsCount.toString())} نفر',
                          subtitle: 'تردد زنده اتاق‌ها',
                          icon: Icons.people_outline,
                          color: Colors.indigo,
                        ),
                        KpiMetricCard(
                          title: 'غیبت‌های پیگیری‌نشده',
                          value:
                              '${JalaliUtils.toPersianDigits(summary.todayAbsencesCount.toString())} مورد',
                          subtitle: 'نیاز به تماس منشی',
                          icon: Icons.person_off_outlined,
                          color: Colors.redAccent,
                          isWarning: true,
                          onTap: () => _showAbsencesModal(context),
                        ),
                        KpiMetricCard(
                          title: 'اقساط معوقه سررسید',
                          value:
                              '${JalaliUtils.toPersianDigits(summary.overdueInstallmentsCount.toString())} فقره',
                          subtitle: 'ارسال پیامک یادآوری',
                          icon: Icons.access_alarms,
                          color: Colors.amber.shade800,
                          isWarning: true,
                          onTap: () => _showOverdueInstallmentsModal(context),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Card: کارتابل تایید درخواست‌های مرخصی و جلسات جبرانی اولیا
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                            color: const Color(0xFF0D9488).withOpacity(0.3)),
                      ),
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const RequestsApprovalCenterScreen(),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF0D9488).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.rule_folder_outlined,
                                    color: Color(0xFF0D9488), size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'کارتابل درخواست‌های مرخصی و جبرانی اولیا',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'بررسی، موافقت با مرخصی‌ها و تایید سانس‌های جبرانی',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade700),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${JalaliUtils.toPersianDigits(RequestsRepository.instance.leaveRequests.where((r) => r.status == RequestStatus.pending).length.toString())} معوق',
                                  style: TextStyle(
                                      color: Colors.amber.shade900,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_left,
                                  color: Colors.grey),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Card: صدور و مدیریت گواهی‌نامه‌های پایان دوره
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                            color: const Color(0xFFD97706).withOpacity(0.35)),
                      ),
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const CourseCertificatesManagementScreen(),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFFD97706).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.workspace_premium,
                                    color: Color(0xFFD97706), size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'صدور و استعلام گواهی‌نامه‌های پایان دوره',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'ثبت مدرک رسمی، مهر اصالت دیجیتال و چاپ نسخه PDF با QR کد',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade700),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_left,
                                  color: Colors.grey),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Live Today Classes Schedule Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.access_time_filled,
                                color: Color(0xFF0D9488), size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'برنامه کلاس‌ها و اتاق‌های امروز (${summary.todayDayName})',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const WeeklyScheduleReportScreen()),
                            );
                          },
                          child: const Text('مشاهده کامل',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (summary.todayClassesList.isEmpty)
                      Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: Text(
                                'امروز کلاسی برای برگزاری ثبت نشده است.',
                                style: TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                          ),
                        ),
                      )
                    else
                      ...summary.todayClassesList
                          .map((cls) => _buildTodayClassCard(context, cls)),

                    const SizedBox(height: 20),
                    const Text('بهره‌وری فضا و اتاق‌ها',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 10),

                    // Room & Systems Utilization Card
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('ضریب اشغال اتاق‌ها و صندلی‌ها',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13)),
                                Text(
                                  '${JalaliUtils.toPersianDigits(summary.roomUtilizationRatePercent.toString())}٪',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Color(0xFF0D9488)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: summary.roomUtilizationRatePercent / 100,
                                minHeight: 8,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF0D9488)),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${JalaliUtils.toPersianDigits(summary.totalEnrolledStudentsCount.toString())} هنرجوی ثبت‌نام‌شده از مجموع ظرفیت ${JalaliUtils.toPersianDigits(summary.totalCapacity.toString())} صندلی فعال آموزشگاه',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Recent Expenses Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('هزینه‌های ثبت‌شده اخیر آموزشگاه',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const ExpenseLoggerScreen()),
                            );
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('ثبت هزینه',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    ...state.expenses.take(3).map((exp) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.receipt_outlined,
                                color: Colors.amber.shade800, size: 20),
                          ),
                          title: Text(exp.category,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: Text(exp.description,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${JalaliUtils.toPersianDigits(_formatNumber(exp.amountTomans))} ت',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.redAccent),
                              ),
                              Text(
                                JalaliUtils.toPersianDigits(exp.jalaliDate),
                                style: const TextStyle(
                                    fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 20),
                    const Text('عملیات مالی و صندوق',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 10),

                    // Action buttons row
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        const ExpenseLoggerScreen()),
                              );
                            },
                            icon: const Icon(Icons.add_shopping_cart, size: 16),
                            label: const Text('ثبت هزینه جدید',
                                style: TextStyle(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        const PosCashReconciliationScreen()),
                              );
                            },
                            icon: const Icon(Icons.receipt_long, size: 16),
                            label: const Text('تسویه پوز و صندوق',
                                style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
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

  Widget _buildTodayClassCard(BuildContext context, ClassGroupItem cls) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    cls.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.meeting_room_outlined,
                          size: 12, color: Color(0xFF0D9488)),
                      const SizedBox(width: 4),
                      Text(
                        cls.roomName,
                        style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF0D9488),
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    cls.teacherName,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${JalaliUtils.toPersianDigits(cls.enrolledCount.toString())} از ${JalaliUtils.toPersianDigits(cls.capacity.toString())} هنرجو',
                    style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.schedule, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    cls.scheduleTimeFormatted,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAbsencesModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.person_off_outlined, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('لیست غیبت‌های نیازمند پیگیری امروز',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFE4E6),
                  child: Icon(Icons.person, color: Colors.red)),
              title: const Text('امیرعلی کاظمی',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: const Text('کلاس تصویرسازی دیجیتال • غیبت غیرموجه'),
              trailing: IconButton(
                icon:
                    const Icon(Icons.phone_outlined, color: Color(0xFF0D9488)),
                tooltip: 'تماس با اولیا',
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('تماس با ولی هنرجو برقرار شد')),
                  );
                },
              ),
            ),
            ListTile(
              leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFE4E6),
                  child: Icon(Icons.person, color: Colors.red)),
              title: const Text('سارا رستمی',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: const Text('کارگاه ساخت انیمیشن • عدم ثبت ورود'),
              trailing: IconButton(
                icon:
                    const Icon(Icons.phone_outlined, color: Color(0xFF0D9488)),
                tooltip: 'تماس با اولیا',
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('تماس با ولی هنرجو برقرار شد')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showOverdueInstallmentsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.access_alarms, color: Colors.amber),
                SizedBox(width: 8),
                Text('لیست اقساط معوقه سررسید‌شده',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFEF3C7),
                  child: Icon(Icons.receipt_long, color: Colors.amber)),
              title: const Text('قسط دوم شهریه — آوا کاظمی',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle:
                  const Text('مبلغ: ۱،۴۵۰،۰۰۰ تومان • سررسید: ۵ روز گذشته'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'پیامک یادآوری پرداخت قسط با موفقیت ارسال شد')),
                  );
                },
                child:
                    const Text('ارسال پیامک', style: TextStyle(fontSize: 11)),
              ),
            ),
          ],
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
