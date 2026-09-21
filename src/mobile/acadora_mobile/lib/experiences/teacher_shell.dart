import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/auth/presentation/change_password_screen.dart';
import '../features/attendance/presentation/teacher_attendance_screen.dart';
import '../features/academic/presentation/weekly_schedule_report_screen.dart';
import '../features/requests/presentation/requests_approval_center_screen.dart';
import '../features/requests/presentation/teacher_leave_requests_screen.dart';
import '../features/requests/data/requests_repository.dart';
import '../features/evaluations/presentation/teacher_report_cards_management_screen.dart';
import '../features/assignments/presentation/teacher_assignments_screen.dart';
import '../features/staff/teacher_payslip_screen.dart';

final teacherNavIndexProvider = StateProvider.autoDispose<int>((ref) => 0);

class TeacherShell extends ConsumerStatefulWidget {
  const TeacherShell({super.key});

  @override
  ConsumerState<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends ConsumerState<TeacherShell> {
  @override
  Widget build(BuildContext context) {
    final selectedNavIndex = ref.watch(teacherNavIndexProvider);
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final teacherName = user?.fullName;

    return Scaffold(
      appBar: (selectedNavIndex == 2 ||
              selectedNavIndex == 3 ||
              selectedNavIndex == 4)
          ? null // Those screens have their own rich AppBars
          : AppBar(
              title: const Text('میز کار استاد '),
              actions: [
                IconButton(
                  icon: const Icon(Icons.assignment_outlined),
                  tooltip: 'تکالیف و تمرین‌ها',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const TeacherAssignmentsScreen()),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.workspace_premium_outlined),
                  tooltip: 'کارنامه توصیفی و نمرات',
                  onPressed: () {
                    ref.read(teacherNavIndexProvider.notifier).state = 2;
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.rule_folder_outlined),
                  tooltip: 'کارتابل مرخصی و جبرانی',
                  onPressed: () {
                    ref.read(teacherNavIndexProvider.notifier).state = 3;
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.event_busy_outlined),
                  tooltip: 'مرخصی‌های من',
                  onPressed: () {
                    ref.read(teacherNavIndexProvider.notifier).state = 4;
                  },
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: switch (selectedNavIndex) {
        0 => const TeacherAttendanceScreen(),
        1 => const WeeklyScheduleReportScreen(),
        2 => const TeacherReportCardsManagementScreen(),
        3 => RequestsApprovalCenterScreen(filterTeacherName: teacherName),
        4 => const TeacherLeaveRequestsScreen(),
        _ => _buildProfileView(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedNavIndex,
        onDestinationSelected: (index) =>
            ref.read(teacherNavIndexProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: 'حضور و غیاب',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'برنامه هفتگی',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            selectedIcon: Icon(Icons.workspace_premium),
            label: 'کارنامه توصیفی',
          ),
          NavigationDestination(
            icon: Icon(Icons.rule_folder_outlined),
            selectedIcon: Icon(Icons.rule_folder),
            label: 'مرخصی و جبرانی',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_busy_outlined),
            selectedIcon: Icon(Icons.event_busy),
            label: 'مرخصی‌های من',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'پروفایل و حقوق',
          ),
        ],
      ),
    );
  }

  Widget _buildProfileView() {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final teacherName = user?.fullName ?? '';
    final phoneNumber = user?.phoneNumber ?? '';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: const Color(0xFF0D9488).withOpacity(0.15),
            child: const Icon(Icons.school, size: 40, color: Color(0xFF0D9488)),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            teacherName,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        if (phoneNumber.isNotEmpty) ...[
          const SizedBox(height: 4),
          Center(
            child: Text(
              JalaliUtils.toPersianDigits(phoneNumber),
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.assignment_outlined,
                    color: Color(0xFF0D9488)),
                title: const Text('مدیریت و صدور تکالیف کلاسی'),
                subtitle: const Text(
                    'تعریف، ویرایش، حذف و نمره‌دهی تمرین‌های شاگردان'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TeacherAssignmentsScreen()),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined,
                    color: Color(0xFFD97706)),
                title: const Text('ثبت و صدور کارنامه توصیفی شاگردان'),
                subtitle: const Text(
                    'نمره‌دهی مهارت‌ها، سرفصل‌ها و بازخورد کیفی دوره'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  ref.read(teacherNavIndexProvider.notifier).state = 2;
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.rule_folder_outlined,
                    color: Color(0xFF0D9488)),
                title: const Text('کارتابل تایید مرخصی و جلسات جبرانی'),
                subtitle:
                    const Text('مشاهده غیبت‌ها و موافقت با درخواست‌های اولیا'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  ref.read(teacherNavIndexProvider.notifier).state = 3;
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading:
                    const Icon(Icons.receipt_long, color: Color(0xFF0F766E)),
                title: const Text('فیش‌های حقوقی و کارکرد ماهانه'),
                subtitle: const Text(
                    'محاسبه آنلاین حقوق، کسورات و ریز جلسات تاییدشده'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TeacherPayslipScreen()),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_reset),
                title: const Text('تنظیمات امنیت و ورود بیومتریک'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ChangePasswordScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
