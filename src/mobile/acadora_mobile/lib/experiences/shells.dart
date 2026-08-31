import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';
import '../features/kiosk/presentation/kiosk_scanner_screen.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/academic/data/academic_repository.dart';

import '../features/online/presentation/online_classroom_screen.dart';
import '../features/online/presentation/assignment_submission_screen.dart';
import '../features/gamification/presentation/gamification_badges_screen.dart';
import '../features/portfolio/presentation/art_portfolio_screen.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/staff/presentation/widgets/omnisearch_dialog.dart';
import '../features/staff/presentation/widgets/quick_enrollment_wizard_dialog.dart';
import '../features/staff/presentation/screens/comprehensive_enrollment_screen.dart';
import '../features/crm/presentation/crm_kanban_board_screen.dart';
import '../features/events/presentation/events_catalog_screen.dart';
import '../features/events/presentation/events_management_screen.dart';
import '../features/manager/presentation/manager_dashboard_screen.dart';
import '../features/equipment/presentation/equipment_inventory_screen.dart';
import '../features/branches/presentation/branch_management_screen.dart';
import '../features/branches/presentation/widgets/branch_switcher_dropdown.dart';
import '../features/branding/presentation/academy_branding_screen.dart';
import '../features/finance/presentation/pos_terminal_management_screen.dart';
import '../features/finance/presentation/cashier_settlement_report_screen.dart';
import '../features/staff/presentation/teacher_dispatch_management_screen.dart';
import '../features/users/presentation/user_management_screen.dart';
import '../features/academic/presentation/course_management_screen.dart';
import '../features/forms/presentation/dynamic_form_screen.dart';

class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({super.key});

  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پرتال هنرجو — آکادورا'),
        actions: [
          IconButton(
            icon: const Icon(Icons.event_seat_outlined),
            tooltip: 'کارگاه‌ها و بلیت‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EventsCatalogScreen()),
              );
            },
          ),
          const ProfileSwitcherWidget(),
          const SizedBox(width: 8),
        ],
      ),
      body: switch (_selectedIndex) {
        0 => _buildHomeTab(context),
        1 => const OnlineClassroomScreen(),
        2 => const AssignmentSubmissionScreen(),
        3 => const GamificationBadgesScreen(),
        _ => const ArtPortfolioScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'دوره‌های من',
          ),
          NavigationDestination(
            icon: Icon(Icons.videocam_outlined),
            selectedIcon: Icon(Icons.videocam),
            label: 'کلاس آنلاین',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'تکالیف',
          ),
          NavigationDestination(
            icon: Icon(Icons.stars_outlined),
            selectedIcon: Icon(Icons.stars),
            label: 'باشگاه مهارت',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette),
            label: 'پورتفولیو',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final studentName = user?.fullName ?? 'هنرجوی گرامی';
    final academicRepo = ref.watch(academicRepositoryProvider);
    final classGroups = academicRepo.classGroups;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AcadoraTheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'خوش آمدید، $studentName',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'جلسات و کلاس‌های فعال شما در تقویم آموزشی ثبت شده است.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('دوره‌ها و کلاس‌های فعال من',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (classGroups.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('در حال حاضر در کلاسی عضو نیستید',
                  style: TextStyle(color: Colors.grey)),
            ),
          )
        else
          ...classGroups.take(4).map(
                (cls) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: const Icon(Icons.palette_outlined,
                        color: AcadoraTheme.primary),
                    title: Text(cls.title),
                    subtitle: Text(
                        'استاد: ${cls.teacherName} • روزهای ${cls.scheduleDaysFormatted} (${cls.scheduleTimeFormatted})'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  ),
                ),
              ),
      ],
    );
  }
}

class StaffShell extends ConsumerWidget {
  const StaffShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final caps = user?.capabilities ?? [];
    final role = user?.role ?? 'staff';

    // Granular Capability & Role Checks:
    // 1. Executive financial reports (مدیر و ادمین فقط دسترسی دارند؛ منشی دسترسی ندارد)
    final canViewFinancialReports = authState.isAdmin ||
        caps.contains('reports.finance') ||
        caps.contains('finance.report.executive') ||
        role == 'manager' ||
        role == 'owner';

    // 2. User and Role Management (فقط ادمین و مالک آموزشگاه)
    final canManageUsers =
        authState.isAdmin || caps.contains('users.manage') || role == 'owner';

    // 3. Visual Branding & Whitelabel (فقط ادمین و مدیر ارشد)
    final canManageBranding = authState.isAdmin ||
        caps.contains('branding.manage') ||
        caps.contains('academy.manage');

    // 4. Branch Management
    final canManageBranches = authState.isAdmin ||
        caps.contains('branches.manage') ||
        caps.contains('branch.manage') ||
        role == 'manager';

    // 5. Course Management
    final canManageCourses = authState.isAdmin ||
        caps.contains('course.manage') ||
        caps.contains('academic.manage') ||
        role == 'manager' ||
        role == 'staff';

    // 6. Events & Workshop Management (منشی و مدیر دسترسی دارند؛ معلم ندارد)
    final canManageEvents = authState.isAdmin ||
        caps.contains('events.manage') ||
        role == 'staff' ||
        role == 'manager';

    // 7. POS & Cashier Management
    final canManagePOS = authState.isAdmin ||
        caps.contains('finance.collect') ||
        caps.contains('finance.manage') ||
        role == 'staff';

    // 8. Dynamic Forms & Registration Fields (مدیریت و منشی)
    final canManageForms = authState.isAdmin ||
        caps.contains('forms.manage') ||
        caps.contains('academy.manage') ||
        role == 'staff' ||
        role == 'manager';

    final academicRepo = ref.watch(academicRepositoryProvider);
    final totalClassesCount = academicRepo.classGroups.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('کنسول منشی و پذیرش — آکادورا'),
        actions: [
          if (canManageForms)
            IconButton(
              icon: const Icon(Icons.dynamic_form_outlined),
              tooltip: 'فرم‌ها و تنظیمات فرم ثبت‌نام',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const DynamicFormScreen()),
                );
              },
            ),
          if (canManageEvents)
            IconButton(
              icon: const Icon(Icons.celebration_outlined),
              tooltip: 'مدیریت رویدادها و کارگاه‌ها',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const EventsManagementScreen()),
                );
              },
            ),
          if (canManageCourses)
            IconButton(
              icon: const Icon(Icons.school_outlined),
              tooltip: 'تعریف و مدیریت دوره‌ها',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const CourseManagementScreen()),
                );
              },
            ),
          if (canManageBranches)
            IconButton(
              icon: const Icon(Icons.domain_outlined),
              tooltip: 'مدیریت شعب و آتلیه‌ها',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const BranchManagementScreen()),
                );
              },
            ),
          if (canManagePOS)
            IconButton(
              icon: const Icon(Icons.point_of_sale_outlined),
              tooltip: 'تعریف و مدیریت کارتخوان (POS)',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const PosTerminalManagementScreen()),
                );
              },
            ),
          if (canManagePOS)
            IconButton(
              icon: const Icon(Icons.receipt_long_outlined),
              tooltip: 'گزارش و تسویه صندوق‌داران',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const CashierSettlementReportScreen()),
                );
              },
            ),
          if (authState.isAdmin || role == 'manager')
            IconButton(
              icon: const Icon(Icons.badge_outlined),
              tooltip: 'استقرار و اعزام اساتید',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const TeacherDispatchManagementScreen()),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'انبار اموال و تجهیزات',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EquipmentInventoryScreen()),
              );
            },
          ),
          // Financial Report / Executive Dashboard (مخفی برای منشی و فقط برای مدیر/ادمین)
          if (canViewFinancialReports)
            IconButton(
              icon: const Icon(Icons.analytics_outlined),
              tooltip: 'داشبورد مدیریتی و مالی',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const ManagerDashboardScreen()),
                );
              },
            ),
          if (canManageBranding)
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              tooltip: 'هویت بصری و وایت‌لیبل',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const AcademyBrandingScreen()),
                );
              },
            ),
          if (canManageUsers)
            IconButton(
              icon: const Icon(Icons.manage_accounts_outlined),
              tooltip: 'مدیریت کاربران و دسترسی‌ها',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const UserManagementScreen()),
                );
              },
            ),
          const ProfileSwitcherWidget(),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Omnisearch Trigger Bar (Ctrl+K)
          InkWell(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const OmnisearchDialog(),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF0D9488), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D9488).withOpacity(0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Color(0xFF0D9488)),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'جستجوی سریع پرونده ۳۶۰ هنرجو، ولی، استاد... (Ctrl+K)',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Text(
                      'Ctrl + K',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Text('عملیات سریع پذیرش (Quick Actions)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.15,
            children: [
              _buildActionCard(
                context,
                Icons.person_add,
                'ثبت‌نام  (تب‌ویو)',
                const Color(0xFF0D9488),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ComprehensiveEnrollmentScreen(
                          initialStudentName: 'هنرجوی جدید'),
                    ),
                  );
                },
              ),
              _buildActionCard(
                context,
                Icons.search,
                'پرونده ۳۶۰ درجه',
                Colors.indigo,
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => const OmnisearchDialog(),
                  );
                },
              ),
              _buildActionCard(
                context,
                Icons.receipt_long,
                'صدور فاکتور و POS',
                Colors.amber.shade800,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ComprehensiveEnrollmentScreen(
                          initialStudentName: 'پذیرش و صدور فاکتور'),
                    ),
                  );
                },
              ),
              _buildActionCard(
                context,
                Icons.view_kanban_outlined,
                'کانبان فروش CRM',
                Colors.teal,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const CrmKanbanBoardScreen()),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 24),
          const Text('داشبورد عملیاتی امروز',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildDashboardRow('کلاس‌های تعریف‌شده در سیستم',
                      '${JalaliUtils.toPersianDigits(totalClassesCount.toString())} کلاس فعال'),
                  const Divider(),
                  _buildDashboardRow(
                      'غیبت‌های نیازمند پیگیری تلفنی', 'ثبت‌شده در کارتابل',
                      isWarning: false),
                  const Divider(),
                  _buildDashboardRow('وضعیت صندوق و کارتخوان', 'متصل و فعال',
                      isWarning: false),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
      BuildContext context, IconData icon, String title, Color color,
      {required VoidCallback onTap}) {
    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const Spacer(),
              Text(
                title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardRow(String title, String value,
      {bool isWarning = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 13)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isWarning ? Colors.red.shade50 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isWarning ? Colors.red.shade800 : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class KioskShell extends StatelessWidget {
  const KioskShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const KioskScannerScreen();
  }
}
