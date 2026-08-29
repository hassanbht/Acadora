import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/parent/application/parent_controller.dart';
import '../features/parent/presentation/widgets/multi_child_selector_widget.dart';
import '../features/finance/presentation/invoices_and_wallet_screen.dart';

import '../features/forms/presentation/dynamic_form_screen.dart';
import '../features/evaluations/presentation/student_report_card_screen.dart';
import '../features/events/presentation/events_catalog_screen.dart';

class ParentShell extends ConsumerStatefulWidget {
  const ParentShell({super.key});

  @override
  ConsumerState<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends ConsumerState<ParentShell> {
  int _selectedNavIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پرتال اولیا و خانواده — آکادورا'),
        actions: [
          IconButton(
            icon: const Icon(Icons.event_seat_outlined),
            tooltip: 'کارگاه‌ها و رویدادها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const EventsCatalogScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.workspace_premium_outlined),
            tooltip: 'کارنامه و رشد مهارتی',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const StudentReportCardScreen()),
              );
            },
          ),
          const ProfileSwitcherWidget(),
          const SizedBox(width: 8),
        ],
      ),
      body: switch (_selectedNavIndex) {
        0 => _buildHomeView(),
        1 => const InvoicesAndWalletScreen(),
        2 => _buildRequestsView(),
        _ => const DynamicFormScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (index) => setState(() => _selectedNavIndex = index),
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
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'فرم‌ها و رضایت‌نامه‌ها',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeView() {
    final parentState = ref.watch(parentControllerProvider);
    final theme = Theme.of(context);
    final activeChild = parentState.activeChild;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        // Multi-Child Selector
        const MultiChildSelectorWidget(),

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
                    color: const Color(0xFF10B981).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.verified, color: Color(0xFF10B981), size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'وضعیت تردد امروز: حاضر در آکادمی',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ورود با کارت هوشمند: ساعت ۱۵:۴۵ (آتلیه هنر ۲)',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'اعتبار جبرانی: ${JalaliUtils.toPersianDigits(activeChild.makeupCreditsCount.toString())}',
                    style: const TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold),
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
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),

        // Courses List
        ...parentState.activeChildSchedule.map((course) {
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'جلسه ${course.nextSessionNumber}',
                          style: const TextStyle(color: Color(0xFF0D9488), fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(course.teacherName, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.schedule, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(course.weeklyTime, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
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

  Widget _buildRequestsView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const Icon(Icons.event_busy, color: Colors.amber),
            title: const Text('ثبت درخواست مرخصی / غیبت موجه'),
            subtitle: const Text('اطلاع‌رسانی به استاد و بررسی تعلق اعتبار جبرانی'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('درخواست مرخصی ثبت شد و به اطلاع مربی دوره رسید')),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const Icon(Icons.bookmark_added, color: Color(0xFF0D9488)),
            title: const Text('رزرو جلسه جبرانی با اعتبار Makeup Credit'),
            subtitle: const Text('انتخاب از بین کلاس‌های هم‌سطح موازی'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () {
              ref.read(parentControllerProvider.notifier).bookMakeupSession('c1', '1405/05/28');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('جلسه جبرانی با موفقیت رزرو گردید')),
              );
            },
          ),
        ),
      ],
    );
  }
}
