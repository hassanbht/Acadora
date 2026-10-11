import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../l10n/app_localizations.dart';
import '../features/registration/application/registration_wizard_controller.dart';
import '../features/registration/presentation/registration_wizard_screen.dart';
import '../features/registration/presentation/enrollment_detail_screen.dart';
import '../core/jalali_utils.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/parent/application/parent_controller.dart';
import '../features/parent/presentation/widgets/multi_child_selector_widget.dart';
import '../features/finance/presentation/invoices_and_wallet_screen.dart';

import '../features/forms/presentation/dynamic_form_screen.dart';
import '../features/evaluations/presentation/student_report_card_screen.dart';
import '../features/events/presentation/events_catalog_screen.dart';
import '../features/requests/presentation/parent_requests_screen.dart';

final parentNavIndexProvider = StateProvider.autoDispose<int>((ref) => 0);

class ParentShell extends ConsumerStatefulWidget {
  const ParentShell({super.key});

  @override
  ConsumerState<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends ConsumerState<ParentShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authState = ref.read(authControllerProvider);
      final user = authState.session?.user;
      if (user != null) {
        if (user.role.toLowerCase() == 'student') {
          // اگر کاربر با نقش هنرجو وارد شده است، فوراً به پرتال اختصاصی هنرجو هدایت شود
          ref.read(authControllerProvider.notifier).switchExperience('student');
          return;
        }

        // Phase 1: فرزندان را خود ParentController هنگام ساخت از /api/v1/parent/family-overview (هویت از توکن)
        // می‌خواند؛ اینجا فقط Provider فعال می‌شود — هیچ guardianId/نام/تلفن از کلاینت ارسال نمی‌شود.
        ref.read(parentControllerProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedNavIndex = ref.watch(parentNavIndexProvider);
    return Scaffold(
      appBar: selectedNavIndex == 2
          ? null // ParentRequestsScreen has its own rich AppBar with Tabs
          : AppBar(
              title: const Text('پرتال اولیا و خانواده '),
              actions: [
                IconButton(
                  icon: const Icon(Icons.event_seat_outlined),
                  tooltip: 'کارگاه‌ها و رویدادها',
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
      body: switch (selectedNavIndex) {
        0 => _buildHomeView(),
        1 => const InvoicesAndWalletScreen(autoFetch: true),
        2 => const ParentRequestsScreen(),
        _ => StudentReportCardScreen(
            studentId: ref.watch(parentControllerProvider).activeChild?.studentId,
          ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedNavIndex,
        onDestinationSelected: (index) =>
            ref.read(parentNavIndexProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'برنامه فرزندان',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'شهریه و کیف پول',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_edu_outlined),
            selectedIcon: Icon(Icons.history_edu),
            label: 'درخواست‌ها و جبرانی',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            selectedIcon: Icon(Icons.workspace_premium),
            label: 'کارنامه و مهارت',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeView() {
    final parentState = ref.watch(parentControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final userRole = authState.session?.user.role.toLowerCase() ?? '';
    final theme = Theme.of(context);
    final activeChild = parentState.activeChild;

    if (parentState.children.isEmpty) {
      // اگر کاربر هنرجو بود ولی به اشتباه به پرتال اولیا آمد
      if (userRole == 'student') {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.school_outlined,
                    size: 64, color: Colors.teal.shade300),
                const SizedBox(height: 16),
                const Text(
                  'شما به‌عنوان هنرجو وارد شده‌اید',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'برای مشاهده پرتال هنرجو، از منوی تغییر نقش استفاده کنید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.family_restroom_outlined,
                  size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text(
                'هنوز هنرجویی برای این حساب اولیا ثبت نشده است',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'پس از ثبت‌نام هنرجو و اتصال شماره موبایل اولیا توسط پذیرش، اطلاعات تحصیلی و کلاسی در این بخش نمایش داده می‌شود.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        // Multi-Child Selector
        const MultiChildSelectorWidget(),

        // Phase 3: guardian registration of a linked child (same server rules as reception).
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ListTile(
            leading: const Icon(Icons.app_registration),
            title: Text(AppLocalizations.of(context).reg_new_registration),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegistrationWizardScreen(mode: RegistrationMode.guardian)),
            ),
          ),
        ),

        // Phase 4 (P3): the selected child's current enrollments (course, class, teacher, schedule, attendance, and the
        // financial summary when this guardian has financial access) — from the server read model.
        if (activeChild != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StudentEnrollmentsSection(key: ValueKey('enr-${activeChild.studentId}'), studentId: activeChild.studentId),
          ),

        // Child Attendance Status Banner
        if (activeChild != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (activeChild.todayAttendanceStatus.contains('حاضر')
                            ? const Color(0xFF10B981)
                            : Colors.cyan)
                        .withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    activeChild.todayAttendanceStatus.contains('حاضر')
                        ? Icons.verified
                        : Icons.info_outline,
                    color: activeChild.todayAttendanceStatus.contains('حاضر')
                        ? const Color(0xFF10B981)
                        : Colors.cyanAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'وضعیت تردد امروز: ${activeChild.todayAttendanceStatus}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeChild.todayAttendanceDetail,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'اعتبار جبرانی: ${JalaliUtils.toPersianDigits(activeChild.makeupCreditsCount.toString())}',
                    style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'کلاس‌های ترم جاری',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),

        // Courses List
        ...parentState.activeChildSchedule.map((course) {
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          course.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'جلسه ${course.nextSessionNumber}',
                          style: const TextStyle(
                              color: Color(0xFF0D9488),
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.person_outline,
                          size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(course.teacherName,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.schedule, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(course.weeklyTime,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade700)),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
