import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/widgets/profile_switcher_widget.dart';
import '../features/attendance/presentation/teacher_attendance_screen.dart';
import '../features/academic/presentation/weekly_schedule_report_screen.dart';

class TeacherShell extends ConsumerStatefulWidget {
  const TeacherShell({super.key});

  @override
  ConsumerState<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends ConsumerState<TeacherShell> {
  int _selectedNavIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('میز کار استاد — آکادورا'),
        actions: const [
          ProfileSwitcherWidget(),
          SizedBox(width: 8),
        ],
      ),
      body: switch (_selectedNavIndex) {
        0 => const TeacherAttendanceScreen(),
        1 => const WeeklyScheduleReportScreen(),
        _ => _buildProfileView(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedNavIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: 'حضور و غیاب سریع',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'برنامه هفتگی',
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
    final teacherName = user?.fullName ?? 'استاد گرامی';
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
            children: const [
              ListTile(
                leading: Icon(Icons.receipt_long),
                title: Text('فیش‌های حقوقی و کارکرد ماهانه'),
                trailing: Icon(Icons.chevron_left),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.lock_reset),
                title: Text('تنظیمات امنیت و ورود بیومتریک'),
                trailing: Icon(Icons.chevron_left),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
