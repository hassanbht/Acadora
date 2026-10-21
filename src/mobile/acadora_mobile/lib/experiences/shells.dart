import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';
import '../features/kiosk/presentation/kiosk_scanner_screen.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/academic/data/academic_repository.dart';
import '../features/me/data/me_repository.dart';

import '../features/online/presentation/online_classroom_screen.dart';
import '../features/online/presentation/assignment_submission_screen.dart';
import '../features/gamification/presentation/gamification_badges_screen.dart';
import '../features/portfolio/presentation/art_portfolio_screen.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/staff/presentation/widgets/omnisearch_dialog.dart';
import '../features/registration/application/registration_wizard_controller.dart';
import '../features/registration/presentation/registration_wizard_screen.dart';
import '../features/registration/presentation/enrollment_detail_screen.dart';
import '../features/staff/presentation/screens/registered_enrollments_screen.dart';
import '../features/people/presentation/person_directory_screen.dart';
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
import '../features/finance/presentation/card_to_card_verification_screen.dart';
import '../features/staff/presentation/teacher_dispatch_management_screen.dart';
import '../features/users/presentation/user_management_screen.dart';
import '../features/academic/presentation/course_management_screen.dart';
import '../features/forms/presentation/dynamic_form_screen.dart';
import '../features/requests/presentation/requests_approval_center_screen.dart';
import '../features/requests/presentation/teacher_leave_approval_screen.dart';
import '../features/requests/data/requests_repository.dart';
import '../features/evaluations/presentation/teacher_report_cards_management_screen.dart';
import '../features/evaluations/presentation/student_report_card_screen.dart';
import '../features/assignments/presentation/teacher_assignments_screen.dart';
import '../features/certificates/presentation/course_certificates_management_screen.dart';
import '../features/attendance/data/safety_alert_repository.dart';
import '../features/finance/presentation/academy_payment_settings_screen.dart';
import '../features/finance/presentation/discount_management_screen.dart';
import '../features/online/presentation/online_classroom_settings_screen.dart';
import '../features/debug/presentation/debug_log_viewer_screen.dart';

final studentNavIndexProvider = StateProvider.autoDispose<int>((ref) => 0);
final staffNavIndexProvider = StateProvider.autoDispose<int>((ref) => 0);

// =========================================================================
// 1. STUDENT SHELL (پرتال هنرجو)
// =========================================================================
class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({super.key});

  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(studentNavIndexProvider);
    final isLargeScreen = MediaQuery.of(context).size.width >= 800;

    final destinations = const [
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
    ];

    final bodyWidget = switch (selectedIndex) {
      0 => _buildHomeTab(context),
      1 => const OnlineClassroomScreen(),
      2 => const AssignmentSubmissionScreen(),
      3 => const GamificationBadgesScreen(),
      _ => const ArtPortfolioScreen(),
    };

    if (isLargeScreen) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) =>
                  ref.read(studentNavIndexProvider.notifier).state = index,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: CircleAvatar(
                  backgroundColor: AcadoraTheme.primary,
                  child: Icon(Icons.palette, color: Colors.white, size: 20),
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: Text('دوره‌های من')),
                NavigationRailDestination(
                    icon: Icon(Icons.videocam_outlined),
                    selectedIcon: Icon(Icons.videocam),
                    label: Text('کلاس آنلاین')),
                NavigationRailDestination(
                    icon: Icon(Icons.assignment_outlined),
                    selectedIcon: Icon(Icons.assignment),
                    label: Text('تکالیف')),
                NavigationRailDestination(
                    icon: Icon(Icons.stars_outlined),
                    selectedIcon: Icon(Icons.stars),
                    label: Text('باشگاه مهارت')),
                NavigationRailDestination(
                    icon: Icon(Icons.palette_outlined),
                    selectedIcon: Icon(Icons.palette),
                    label: Text('پورتفولیو')),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(
              child: Scaffold(
                appBar: AppBar(
                  title: const Text('پرتال هنرجو '),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.event_seat_outlined),
                      tooltip: 'کارگاه‌ها و بلیت‌ها',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) =>
                                  const EventsCatalogScreen()),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: bodyWidget,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('پرتال هنرجو '),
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
          const SizedBox(width: 8),
        ],
      ),
      body: bodyWidget,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) =>
            ref.read(studentNavIndexProvider.notifier).state = index,
        destinations: destinations,
      ),
    );
  }

  Widget _buildHomeTab(BuildContext context) {
    // Phase 1: فقط ثبت‌نام‌های خود هنرجو از سرور (قبلاً همه کلاس‌های آموزشگاه نمایش داده می‌شد).
    final enrollmentsAsync = ref.watch(myStudentEnrollmentsProvider);
    final enrollmentsResult = enrollmentsAsync.valueOrNull;
    final myEnrollments =
        enrollmentsResult != null && enrollmentsResult.isSuccess
            ? enrollmentsResult.value.where((e) => e.isActive).toList()
            : const <MyEnrollmentModel>[];
    final enrollmentsError =
        enrollmentsResult != null && !enrollmentsResult.isSuccess
            ? enrollmentsResult.error.message
            : null;
    final authState = ref.watch(authControllerProvider);
    final studentName = authState.session?.user.fullName ?? '';
    final activeCourseTitle =
        myEnrollments.isNotEmpty ? myEnrollments.first.classTitle : '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AcadoraTheme.primary, Color(0xFF0F766E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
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
              Text(
                'هنرجوی فعال • $activeCourseTitle',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: const Color(0xFF0D9488).withOpacity(0.3)),
          ),
          color: const Color(0xFF0D9488).withOpacity(0.04),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF0D9488).withOpacity(0.12),
              child: const Icon(Icons.assignment_ind_outlined,
                  color: Color(0xFF0D9488)),
            ),
            title: const Text('فرم و پرونده ثبت‌نام سال تحصیلی',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: const Text(
                'ثبت مشخصات فردی، تعهدنامه، انتخاب کلاس و تسویه شهریه',
                style: TextStyle(fontSize: 11)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RegistrationWizardScreen(
                      mode: RegistrationMode.student),
                ),
              );
            },
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: const Color(0xFFD97706).withOpacity(0.3)),
          ),
          color: const Color(0xFFD97706).withOpacity(0.04),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFD97706).withOpacity(0.12),
              child: const Icon(Icons.workspace_premium_outlined,
                  color: Color(0xFFD97706)),
            ),
            title: const Text('کارنامه توصیفی و رشد مهارتی هنرجو',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: const Text(
                'مشاهده نمرات شایستگی، بازخورد اساتید و گواهی رسمی سطح',
                style: TextStyle(fontSize: 11)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => StudentReportCardScreen(
                    studentId: authState.session?.user.personId.toString(),
                  ),
                ),
              );
            },
          ),
        ),
        const Text('دوره‌ها و کلاس‌های فعال من',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (enrollmentsAsync.isLoading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (enrollmentsError != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(enrollmentsError,
                  style: const TextStyle(color: Colors.redAccent)),
            ),
          )
        else if (myEnrollments.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: Text('در حال حاضر در کلاسی عضو نیستید',
                  style: TextStyle(color: Colors.grey)),
            ),
          )
        else
          ...myEnrollments.map(
            (enrollment) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.palette_outlined,
                    color: AcadoraTheme.primary),
                title: Text(enrollment.classTitle),
                subtitle: Text(enrollment.classStartDateUtc == null
                    ? enrollment.classStatus
                    : 'شروع: ${JalaliUtils.formatJalali(enrollment.classStartDateUtc!.toLocal())}'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                // Phase 4 (P2/P3): full server view (level, teacher, branch, schedule, attendance, financial state).
                onTap: () => EnrollmentDetailScreen.open(
                    context, enrollment.enrollmentId),
              ),
            ),
          ),
      ],
    );
  }
}

// =========================================================================
// 2. STAFF SHELL (کنسول منشی، پذیرش و مدیریت — با ناوبری واکنش‌گرا و مدرن)
// =========================================================================
class StaffShell extends ConsumerStatefulWidget {
  const StaffShell({super.key});

  @override
  ConsumerState<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends ConsumerState<StaffShell> {
  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(staffNavIndexProvider);
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final caps = user?.capabilities ?? [];
    final role = user?.role ?? 'staff';

    // Granular Capability & Role Checks
    // کارمند اداری (staff) به اکثر ماژول‌ها دسترسی دارد بجز تایید مدیر مالی
    final isStaff = role == 'staff' || authState.activeExperience == 'staff';
    final isManagerOrAdmin = authState.isAdmin ||
        role == 'manager' ||
        role == 'admin' ||
        role == 'owner' ||
        authState.activeExperience == 'manager';

    // گزارش‌های مالی اجرایی (سود/زیان) برای مدیر/مالی و کارمند اداری
    // کارمند اداری می‌تواند گزارش‌ها را مشاهده کند اما نمی‌تواند تایید کند
    final canViewFinancialReports = isManagerOrAdmin ||
        role == 'staff' ||
        caps.contains('reports.finance') ||
        caps.contains('finance.report.executive');

    // تایید مالی صندوق — فقط مدیر/مالی مجاز است (کارمند اداری نمی‌تواند تایید کند)
    final canApproveFinancial = isManagerOrAdmin;

    // مدیریت کاربران: مدیر، owner و admin (کارمند اداری هم با capability)
    final canManageUsers = authState.isAdmin ||
        caps.contains('users.manage') ||
        role == 'owner' ||
        role == 'staff'; // کارمند اداری می‌تواند کاربران را مشاهده/ایجاد کند
    final canManageBranding = authState.isAdmin ||
        caps.contains('branding.manage') ||
        caps.contains('academy.manage') ||
        role == 'staff'; // کارمند اداری می‌تواند برندینگ را ویرایش کند
    final canManageBranches = authState.isAdmin ||
        caps.contains('branches.manage') ||
        caps.contains('branch.manage') ||
        role == 'manager' ||
        role == 'staff'; // کارمند اداری می‌تواند شعب را مدیریت کند
    final canManageCourses = authState.isAdmin ||
        caps.contains('course.manage') ||
        caps.contains('academic.manage') ||
        role == 'manager' ||
        role == 'staff';
    final canManageEvents = authState.isAdmin ||
        caps.contains('events.manage') ||
        role == 'staff' ||
        role == 'manager';
    final canManagePOS = authState.isAdmin ||
        caps.contains('finance.collect') ||
        caps.contains('finance.manage') ||
        role == 'staff';
    final canManageForms = authState.isAdmin ||
        caps.contains('forms.manage') ||
        caps.contains('academy.manage') ||
        role == 'staff' ||
        role == 'manager';
    final canDispatchTeachers = authState.isAdmin ||
        role == 'manager' ||
        role == 'staff'; // کارمند اداری هم می‌تواند اعزام اساتید را مدیریت کند
    final canManageOnlineClassroom = authState.isAdmin ||
        role == 'manager' ||
        role == 'staff' ||
        caps.contains('online_class.manage');

    final academicRepo = ref.watch(academicRepositoryProvider);
    final totalClassesCount = academicRepo.classGroups.length;

    final isLargeScreen = MediaQuery.of(context).size.width >= 850;

    // Body content by active tab
    final Widget currentBody = switch (selectedIndex) {
      0 => _buildConsoleDashboardTab(context, totalClassesCount),
      1 => const RegistrationWizardScreen(mode: RegistrationMode.staff),
      2 => const CrmKanbanBoardScreen(),
      _ => _buildModulesHubView(
          context,
          canManageForms: canManageForms,
          canManageEvents: canManageEvents,
          canManageCourses: canManageCourses,
          canManageBranches: canManageBranches,
          canManagePOS: canManagePOS,
          canViewFinancialReports: canViewFinancialReports,
          canManageBranding: canManageBranding,
          canManageUsers: canManageUsers,
          canDispatchTeachers: canDispatchTeachers,
          canManageOnlineClassroom: canManageOnlineClassroom,
        ),
    };

    // -------------------------------------------------------------
    // LARGE SCREENS (Desktop & Tablet): Side Navigation Panel
    // -------------------------------------------------------------
    if (isLargeScreen) {
      return Scaffold(
        body: Row(
          children: [
            // Modern Desktop Sidebar
            Container(
              width: 270,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(left: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Column(
                children: [
                  // Sidebar Header with Brand & Branch
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withOpacity(0.04),
                      border: Border(
                          bottom: BorderSide(color: Colors.grey.shade200)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.school,
                                  color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('آکادورا',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Color(0xFF0F766E))),
                                  Text('کنسول پذیرش و مدیریت',
                                      style: TextStyle(
                                          fontSize: 11, color: Colors.grey),
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const BranchSwitcherDropdown(),
                      ],
                    ),
                  ),

                  // Sidebar Nav Links
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 8),
                      children: [
                        _buildSidebarNavItem(
                          index: 0,
                          icon: Icons.dashboard_outlined,
                          activeIcon: Icons.dashboard,
                          title: 'میز کار و پذیرش',
                        ),
                        _buildSidebarNavItem(
                          index: 1,
                          icon: Icons.person_add_outlined,
                          activeIcon: Icons.person_add,
                          title: 'ثبت‌نام جامع هنرجو',
                        ),
                        _buildSidebarNavItem(
                          index: 2,
                          icon: Icons.view_kanban_outlined,
                          activeIcon: Icons.view_kanban,
                          title: 'کانبان فروش CRM',
                        ),
                        _buildSidebarNavItem(
                          index: 3,
                          icon: Icons.grid_view_outlined,
                          activeIcon: Icons.grid_view_rounded,
                          title: 'ماژول‌ها و ابزارها',
                        ),
                        const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Divider(),
                        ),
                        const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          child: Text('دسترسی‌های سریع',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey)),
                        ),
                        // ۱. اطلاعات پایه و زیرساختی (پیش‌نیاز سایر تعاریف)
                        if (canManageBranches)
                          _buildSidebarDirectLink(
                            icon: Icons.domain_outlined,
                            title: 'مدیریت شعب و اتاق‌ها',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const BranchManagementScreen())),
                          ),
                        if (canManageUsers)
                          _buildSidebarDirectLink(
                            icon: Icons.manage_accounts_outlined,
                            title: 'مدیریت کاربران و دسترسی',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const UserManagementScreen())),
                          ),
                        if (canManageCourses)
                          _buildSidebarDirectLink(
                            icon: Icons.school_outlined,
                            title: 'دوره‌ها و کلاس‌ها',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const CourseManagementScreen())),
                          ),
                        if (canManageForms)
                          _buildSidebarDirectLink(
                            icon: Icons.dynamic_form_outlined,
                            title: 'فرم‌های ثبت‌نام دیجیتال',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const DynamicFormScreen())),
                          ),
                        _buildSidebarDirectLink(
                          icon: Icons.discount_outlined,
                          title: 'مدیریت کدهای تخفیف',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const DiscountManagementScreen())),
                        ),
                        if (canManagePOS)
                          _buildSidebarDirectLink(
                            icon: Icons.point_of_sale_outlined,
                            title: 'کارت‌خوان و پایانه‌های POS',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const PosTerminalManagementScreen())),
                          ),
                        if (canManageOnlineClassroom)
                          _buildSidebarDirectLink(
                            icon: Icons.video_camera_front_outlined,
                            title: 'تنظیمات کلاس آنلاین (Jitsi)',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const OnlineClassroomSettingsScreen())),
                          ),
                        if (canManageBranding)
                          _buildSidebarDirectLink(
                            icon: Icons.palette_outlined,
                            title: 'هویت بصری و وایت‌لیبل',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const AcademyBrandingScreen())),
                          ),

                        // ۲. امور آموزشی و فرآیندهای کلاسی
                        _buildSidebarDirectLink(
                          icon: Icons.rule_folder_outlined,
                          title: 'کارتابل مرخصی و جبرانی (اولیا)',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const RequestsApprovalCenterScreen())),
                        ),
                        _buildSidebarDirectLink(
                          icon: Icons.badge_outlined,
                          title: 'بررسی مرخصی اساتید',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const TeacherLeaveApprovalScreen())),
                        ),
                        _buildSidebarDirectLink(
                          icon: Icons.assignment_outlined,
                          title: 'تکالیف و تمرین‌های کلاسی',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const TeacherAssignmentsScreen())),
                        ),
                        _buildSidebarDirectLink(
                          icon: Icons.workspace_premium_outlined,
                          title: 'کارنامه توصیفی و نمرات',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const TeacherReportCardsManagementScreen())),
                        ),
                        _buildSidebarDirectLink(
                          icon: Icons.workspace_premium,
                          title: 'گواهی‌نامه‌های پایان دوره',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const CourseCertificatesManagementScreen())),
                        ),
                        if (canManageEvents)
                          _buildSidebarDirectLink(
                            icon: Icons.celebration_outlined,
                            title: 'رویدادها و کارگاه‌ها',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const EventsManagementScreen())),
                          ),

                        // ۳. امور مالی و گزارش‌های مدیریتی
                        if (canManagePOS)
                          _buildSidebarDirectLink(
                            icon: Icons.receipt_long_outlined,
                            title: 'تسویه شیفت صندوق',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const CashierSettlementReportScreen())),
                          ),
                        if (canViewFinancialReports)
                          _buildSidebarDirectLink(
                            icon: Icons.analytics_outlined,
                            title: 'داشبورد مدیریتی و مالی',
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const ManagerDashboardScreen())),
                          ),
                      ],
                    ),
                  ),

                  // Bottom Profile Area
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border:
                          Border(top: BorderSide(color: Colors.grey.shade200)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(0xFF0D9488),
                              child: Icon(Icons.person,
                                  color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(user?.fullName ?? 'کاربر فعال',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12)),
                                Text(user?.role ?? 'پرتال سازمانی',
                                    style: const TextStyle(
                                        fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                          ],
                        ),
                        const ProfileSwitcherWidget(),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Main View Area
            Expanded(
              child: Scaffold(
                appBar: AppBar(
                  title: Text(_getTabTitle(selectedIndex)),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: 'جستجوی سریع پرونده ۳۶۰ (Ctrl+K)',
                      onPressed: () => showDialog(
                          context: context,
                          builder: (_) => const OmnisearchDialog()),
                    ),
                    IconButton(
                      icon: const Icon(Icons.grid_view_rounded),
                      tooltip: 'منوی ماژول‌ها و ابزارها',
                      onPressed: () =>
                          ref.read(staffNavIndexProvider.notifier).state = 3,
                    ),
                    IconButton(
                      icon: const Icon(Icons.bug_report_outlined),
                      tooltip: 'کنسول لاگ و دیباگ',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DebugLogViewerScreen()),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: currentBody,
              ),
            ),
          ],
        ),
      );
    }

    // -------------------------------------------------------------
    // MOBILE SCREENS (< 850px): Clean AppBar + Modern Navigation Bar
    // -------------------------------------------------------------
    return Scaffold(
      appBar: AppBar(
        title: const Text('کنسول منشی و پذیرش '),
        actions: [
          // 1. Omnisearch Trigger
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'جستجوی سریع (Ctrl+K)',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const OmnisearchDialog(),
              );
            },
          ),

          // 2. Modern Quick Modules Hub Drawer/Sheet Trigger
          IconButton(
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: 'ماژول‌ها و ابزارها',
            onPressed: () => _showQuickModulesModal(
              context,
              canManageForms: canManageForms,
              canManageEvents: canManageEvents,
              canManageCourses: canManageCourses,
              canManageBranches: canManageBranches,
              canManagePOS: canManagePOS,
              canViewFinancialReports: canViewFinancialReports,
              canManageBranding: canManageBranding,
              canManageUsers: canManageUsers,
              canDispatchTeachers: canDispatchTeachers,
              canManageOnlineClassroom: canManageOnlineClassroom,
            ),
          ),

          // 3. Debug Log Console Trigger
          IconButton(
            icon: const Icon(Icons.bug_report_outlined),
            tooltip: 'کنسول لاگ و دیباگ',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DebugLogViewerScreen()),
            ),
          ),

          // 4. Profile Switcher (Kiosk mode toggle for staff/manager)
          const ProfileSwitcherWidget(),
          const SizedBox(width: 8),
        ],
      ),
      body: currentBody,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) =>
            ref.read(staffNavIndexProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'میز کار',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_add_outlined),
            selectedIcon: Icon(Icons.person_add),
            label: 'ثبت‌نام',
          ),
          NavigationDestination(
            icon: Icon(Icons.view_kanban_outlined),
            selectedIcon: Icon(Icons.view_kanban),
            label: 'کانبان CRM',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'ماژول‌ها',
          ),
        ],
      ),
    );
  }

  String _getTabTitle(int index) {
    switch (index) {
      case 0:
        return 'کنسول منشی و پذیرش ';
      case 1:
        return 'ثبت‌نام جامع هنرجو و پذیرش';
      case 2:
        return 'کانبان فروش و فرصت‌های CRM';
      default:
        return 'ماژول‌ها و ابزارهای سیستم ';
    }
  }

  Widget _buildSidebarNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String title,
  }) {
    final selectedIndex = ref.watch(staffNavIndexProvider);
    final isSelected = selectedIndex == index;
    return InkWell(
      onTap: () => ref.read(staffNavIndexProvider.notifier).state = index,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF0D9488).withOpacity(0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color:
                  isSelected ? const Color(0xFF0D9488) : Colors.grey.shade700,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? const Color(0xFF0D9488) : Colors.black87,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarDirectLink({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: Colors.grey.shade700, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 12, color: Colors.black87),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.chevron_left, size: 14, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 0: CONSOLE DASHBOARD VIEW
  // -------------------------------------------------------------
  Widget _buildConsoleDashboardTab(
      BuildContext context, int totalClassesCount) {
    final alertState = ref.watch(safetyAlertControllerProvider);
    final activeAlertsCount = alertState.activeCount;

    // مرخصی‌های معوق اساتید — live از سرور
    final pendingTeacherLeavesAsync =
        ref.watch(allTeacherLeaveRequestsProvider);
    final pendingTeacherLeavesCount = pendingTeacherLeavesAsync.when(
      data: (leaves) =>
          leaves.where((l) => l.status == RequestStatus.pending).length,
      loading: () => null,
      error: (_, __) => null,
    );

    return ListView(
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
              'ثبت‌نام جامع (تب‌ویو)',
              const Color(0xFF0D9488),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegistrationWizardScreen(
                        mode: RegistrationMode.staff),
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
                    builder: (context) => const RegistrationWizardScreen(
                        mode: RegistrationMode.staff),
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
            _buildActionCard(
              context,
              Icons.folder_shared_outlined,
              'لیست و ویرایش ثبت‌نام‌ها',
              Colors.deepOrange.shade700,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegisteredEnrollmentsScreen(),
                  ),
                );
              },
            ),
            _buildActionCard(
              context,
              Icons.people_alt_outlined,
              'بانک اشخاص (Person)',
              Colors.teal.shade700,
              onTap: () {
                PersonDirectoryScreen.open(context);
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
                  'غیبت‌ها و هشدارهای نیازمند پیگیری',
                  activeAlertsCount > 0
                      ? '${JalaliUtils.toPersianDigits(activeAlertsCount.toString())} هشدار ایمنی فعال'
                      : 'کلیه هشدارها رسیدگی شده است',
                  isWarning: activeAlertsCount > 0,
                ),
                const Divider(),
                _buildDashboardRow('وضعیت صندوق و کارتخوان', 'متصل و فعال',
                    isWarning: false),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ─── کارت معوقات مرخصی اساتید ────────────────────────────────────────
        InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const TeacherLeaveApprovalScreen()),
          ),
          borderRadius: BorderRadius.circular(16),
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: pendingTeacherLeavesCount != null &&
                        pendingTeacherLeavesCount > 0
                    ? const Color(0xFF7C3AED).withOpacity(0.35)
                    : Colors.grey.shade200,
              ),
            ),
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: pendingTeacherLeavesCount != null &&
                              pendingTeacherLeavesCount > 0
                          ? const Color(0xFF7C3AED).withOpacity(0.12)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.how_to_reg_outlined,
                      color: pendingTeacherLeavesCount != null &&
                              pendingTeacherLeavesCount > 0
                          ? const Color(0xFF7C3AED)
                          : Colors.grey.shade500,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'مرخصی‌های معوق اساتید',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          pendingTeacherLeavesCount == null
                              ? 'در حال بارگذاری...'
                              : pendingTeacherLeavesCount == 0
                                  ? 'هیچ درخواست معوقی وجود ندارد'
                                  : '${JalaliUtils.toPersianDigits(pendingTeacherLeavesCount.toString())} درخواست نیازمند بررسی',
                          style: TextStyle(
                            fontSize: 11,
                            color: pendingTeacherLeavesCount != null &&
                                    pendingTeacherLeavesCount > 0
                                ? const Color(0xFF7C3AED)
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pendingTeacherLeavesCount != null &&
                      pendingTeacherLeavesCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        JalaliUtils.toPersianDigits(
                            pendingTeacherLeavesCount.toString()),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Icon(Icons.arrow_forward_ios,
                      size: 14, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 3: SYSTEM MODULES & TOOLS HUB VIEW
  // -------------------------------------------------------------
  Widget _buildModulesHubView(
    BuildContext context, {
    ScrollController? controller,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    required bool canManageForms,
    required bool canManageEvents,
    required bool canManageCourses,
    required bool canManageBranches,
    required bool canManagePOS,
    required bool canViewFinancialReports,
    required bool canManageBranding,
    required bool canManageUsers,
    required bool canDispatchTeachers,
    required bool canManageOnlineClassroom,
  }) {
    return ListView(
      controller: controller,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      children: [
        // Section 1: Base Infrastructure & Definitions (پیش‌نیازهای اولیه سیستم)
        _buildSectionTitle(
            'اطلاعات پایه، شعب و زیرساخت', Icons.settings_outlined),
        const SizedBox(height: 8),
        _buildModuleGrid(context, [
          if (canManageBranches)
            _ModuleItem(
              title: 'مدیریت شعب و اتاق‌ها',
              subtitle: 'تعریف شعب، اتاق‌ها و ظرفیت‌ها',
              icon: Icons.domain_outlined,
              color: Colors.teal.shade800,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const BranchManagementScreen())),
            ),
          if (canManageUsers)
            _ModuleItem(
              title: 'مدیریت کاربران و دسترسی',
              subtitle: 'نقش‌ها، منشی‌ها، اساتید و اولیا',
              icon: Icons.manage_accounts_outlined,
              color: Colors.indigo.shade800,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const UserManagementScreen())),
            ),
          if (canManageCourses)
            _ModuleItem(
              title: 'دوره‌ها و کلاس‌ها',
              subtitle: 'تعریف دروس، ظرفیت و برنامه کلاسی',
              icon: Icons.auto_stories_outlined,
              color: const Color(0xFF0D9488),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CourseManagementScreen())),
            ),
          if (canManageForms)
            _ModuleItem(
              title: 'فرم‌های ثبت‌نام دیجیتال',
              subtitle: 'طراحی فرم، فیلدها و کارتابل امضا',
              icon: Icons.dynamic_form_outlined,
              color: Colors.blue.shade700,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DynamicFormScreen())),
            ),
          if (canManageBranding)
            _ModuleItem(
              title: 'هویت بصری و برندینگ',
              subtitle: 'وایت‌لیبل، لوگو و پالت رنگی آموزشگاه',
              icon: Icons.palette_outlined,
              color: Colors.pink.shade700,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AcademyBrandingScreen())),
            ),
          _ModuleItem(
            title: 'تنظیمات کارت و حساب آموزشگاه',
            subtitle: 'شماره کارت و شبای واریز شهریه',
            icon: Icons.credit_card_outlined,
            color: Colors.teal.shade700,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AcademyPaymentSettingsScreen())),
          ),
          if (canManageOnlineClassroom)
            _ModuleItem(
              title: 'تنظیمات کلاس آنلاین (Jitsi)',
              subtitle: 'سرور، توکن JWT و کلاس زنده',
              icon: Icons.video_camera_front_outlined,
              color: Colors.teal.shade800,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const OnlineClassroomSettingsScreen())),
            ),
        ]),

        const SizedBox(height: 20),

        // Section 2: Academic & Operations
        _buildSectionTitle('آموزش، کلاس‌ها و کارگاه‌ها', Icons.school),
        const SizedBox(height: 8),
        _buildModuleGrid(context, [
          _ModuleItem(
            title: 'پرونده‌ها و فرم‌های ثبت‌نام',
            subtitle: 'مشاهده، ویرایش و حذف ثبت‌نام‌های هنرجویان',
            icon: Icons.folder_shared_outlined,
            color: Colors.deepOrange.shade800,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RegisteredEnrollmentsScreen(),
              ),
            ),
          ),
          _ModuleItem(
            title: 'بانک اطلاعات اشخاص (Person)',
            subtitle: 'مشاهده و ویرایش پرونده اشخاص، هنرجویان، اولیا و اساتید',
            icon: Icons.people_alt_outlined,
            color: Colors.teal.shade800,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PersonDirectoryScreen(),
              ),
            ),
          ),
          if (canDispatchTeachers)
            _ModuleItem(
              title: 'استقرار و اعزام اساتید',
              subtitle: 'تقسیم کار و اعزام به شعب',
              icon: Icons.badge_outlined,
              color: Colors.indigo,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const TeacherDispatchManagementScreen())),
            ),
          _ModuleItem(
            title: 'کارتابل مرخصی و جبرانی',
            subtitle: 'بررسی و تایید درخواست‌های اولیا',
            icon: Icons.rule_folder_outlined,
            color: const Color(0xFF0F766E),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const RequestsApprovalCenterScreen())),
          ),
          _ModuleItem(
            title: 'بررسی مرخصی اساتید',
            subtitle: 'تائید یا رد درخواست‌های مرخصی اساتید',
            icon: Icons.how_to_reg_outlined,
            color: const Color(0xFF7C3AED),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const TeacherLeaveApprovalScreen())),
          ),
          _ModuleItem(
            title: 'تکالیف و تمرین‌های کلاسی',
            subtitle: 'تعریف تمرین، مهلت و ثبت بازخورد',
            icon: Icons.assignment_outlined,
            color: const Color(0xFF0D9488),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const TeacherAssignmentsScreen())),
          ),
          _ModuleItem(
            title: 'کارنامه توصیفی و نمرات',
            subtitle: 'نمره‌دهی مهارت‌ها و صدور کارنامه',
            icon: Icons.workspace_premium_outlined,
            color: const Color(0xFFD97706),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const TeacherReportCardsManagementScreen())),
          ),
          _ModuleItem(
            title: 'گواهی‌نامه‌های پایان دوره',
            subtitle: 'صدور، مهر اصالت و استعلام مدرک',
            icon: Icons.workspace_premium,
            color: const Color(0xFFB45309),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const CourseCertificatesManagementScreen())),
          ),
          if (canManageEvents)
            _ModuleItem(
              title: 'رویدادها و کارگاه‌ها',
              subtitle: 'مسترکلاس‌ها، وبینارها و بلیت‌فروشی',
              icon: Icons.celebration_outlined,
              color: Colors.purple,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const EventsManagementScreen())),
            ),
        ]),

        const SizedBox(height: 20),

        // Section 3: Finance, Inventory & Reports
        _buildSectionTitle(
            'مالی، صندوق و گزارش‌ها', Icons.account_balance_wallet_outlined),
        const SizedBox(height: 8),
        _buildModuleGrid(context, [
          if (canManagePOS)
            _ModuleItem(
              title: 'کارت‌خوان و POS',
              subtitle: 'پیکربندی پایانه‌ها و دستگاه‌ها',
              icon: Icons.point_of_sale_outlined,
              color: Colors.green.shade700,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PosTerminalManagementScreen())),
            ),
          _ModuleItem(
            title: 'تخفیف‌ها و جشنواره‌ها',
            subtitle: 'تعریف، ویرایش و حذف کوپن تخفیف',
            icon: Icons.discount_outlined,
            color: Colors.purple.shade700,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const DiscountManagementScreen())),
          ),
          if (canManagePOS)
            _ModuleItem(
              title: 'تسویه شیفت صندوق',
              subtitle: 'گزارش پایان شیفت و بستن صندوق',
              icon: Icons.receipt_long_outlined,
              color: Colors.amber.shade800,
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CashierSettlementReportScreen())),
            ),
          _ModuleItem(
            title: 'تایید واریزی‌های کارت‌به‌کارت',
            subtitle: 'بررسی شماره پیگیری و تایید مالی فیش‌ها',
            icon: Icons.fact_check_outlined,
            color: Colors.teal.shade800,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CardToCardVerificationScreen())),
          ),
          _ModuleItem(
            title: 'انبار اموال و تجهیزات',
            subtitle: 'اموال اتاق‌ها، تجهیزات و استهلاک',
            icon: Icons.inventory_2_outlined,
            color: Colors.blueGrey,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const EquipmentInventoryScreen())),
          ),
          if (canViewFinancialReports)
            _ModuleItem(
              title: 'داشبورد مدیریتی و مالی',
              subtitle: 'شاخص‌های کلیدی، درآمد و وصولی',
              icon: Icons.analytics_outlined,
              color: const Color(0xFF0F766E),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const ManagerDashboardScreen())),
            ),
          _ModuleItem(
            title: 'کنسول لاگ و دیباگ سیستم',
            subtitle: 'بررسی لاگ‌های سیستمی و خطاهای API',
            icon: Icons.bug_report_outlined,
            color: Colors.deepOrange.shade700,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const DebugLogViewerScreen())),
          ),
        ]),
      ],
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF0D9488)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        ),
      ],
    );
  }

  Widget _buildModuleGrid(BuildContext context, List<_ModuleItem> items) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final crossAxisCount = MediaQuery.of(context).size.width >= 600 ? 3 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.25,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          elevation: 1.5,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: item.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, color: item.color, size: 22),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        style: TextStyle(
                            fontSize: 10, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showQuickModulesModal(
    BuildContext context, {
    required bool canManageForms,
    required bool canManageEvents,
    required bool canManageCourses,
    required bool canManageBranches,
    required bool canManagePOS,
    required bool canViewFinancialReports,
    required bool canManageBranding,
    required bool canManageUsers,
    required bool canDispatchTeachers,
    required bool canManageOnlineClassroom,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (_, controller) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.grid_view_rounded,
                              color: Color(0xFF0D9488)),
                          SizedBox(width: 8),
                          Text('ماژول‌ها و ابزارهای سیستم',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _buildModulesHubView(
                    ctx,
                    controller: controller,
                    canManageForms: canManageForms,
                    canManageEvents: canManageEvents,
                    canManageCourses: canManageCourses,
                    canManageBranches: canManageBranches,
                    canManagePOS: canManagePOS,
                    canViewFinancialReports: canViewFinancialReports,
                    canManageBranding: canManageBranding,
                    canManageUsers: canManageUsers,
                    canDispatchTeachers: canDispatchTeachers,
                    canManageOnlineClassroom: canManageOnlineClassroom,
                  ),
                ),
              ],
            );
          },
        );
      },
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
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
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

class _ModuleItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

// =========================================================================
// 3. KIOSK SHELL
// =========================================================================
class KioskShell extends StatelessWidget {
  const KioskShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const KioskScannerScreen();
  }
}
