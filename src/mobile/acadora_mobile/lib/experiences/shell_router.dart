import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/capabilities.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/change_password_screen.dart';
import '../features/auth/presentation/otp_login_screen.dart';
import '../features/users/presentation/user_management_screen.dart';
import '../features/events/presentation/events_management_screen.dart';
import '../features/manager/presentation/manager_dashboard_screen.dart';
import 'parent_shell.dart';
import 'shells.dart';
import 'teacher_shell.dart';

final activeExperienceProvider = StateProvider<UserExperience>((ref) => UserExperience.teacher);

class ShellRouter extends ConsumerWidget {
  const ShellRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    if (!authState.isAuthenticated) {
      return OtpLoginScreen(
        onLoginSuccess: () {},
      );
    }

    final experienceKey = authState.activeExperience;
    final authController = ref.read(authControllerProvider.notifier);
    final allowedExperiences = authController.allowedExperiences;
    final user = authState.session?.user;

    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF0D9488)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text('Acadora • آکادورا',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  if (user != null) ...[
                    Text(
                      '${user.fullName} (${user.role})',
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                  if (authState.isInitialPassword)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'رمز اولیه (نیاز به تغییر)',
                        style: TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),

            if (allowedExperiences.contains('staff') || authState.isAdmin)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings),
                title: const Text('پوسته منشی و پذیرش (Staff Shell)'),
                selected: experienceKey == 'staff',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('staff');
                  Navigator.pop(context);
                },
              ),

            if (allowedExperiences.contains('teacher'))
              ListTile(
                leading: const Icon(Icons.school),
                title: const Text('پوسته استاد (Teacher Shell)'),
                selected: experienceKey == 'teacher',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('teacher');
                  Navigator.pop(context);
                },
              ),

            if (allowedExperiences.contains('parent'))
              ListTile(
                leading: const Icon(Icons.family_restroom),
                title: const Text('پوسته والد (Parent Shell)'),
                selected: experienceKey == 'parent',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('parent');
                  Navigator.pop(context);
                },
              ),

            if (allowedExperiences.contains('student'))
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('پوسته هنرجو (Student Shell)'),
                selected: experienceKey == 'student',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('student');
                  Navigator.pop(context);
                },
              ),

            if (allowedExperiences.contains('kiosk'))
              ListTile(
                leading: const Icon(Icons.tablet),
                title: const Text('کیوسک حضوری (Kiosk Shell)'),
                selected: experienceKey == 'kiosk',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('kiosk');
                  Navigator.pop(context);
                },
              ),

            // Executive Financial Reports Link (Managers / Admins only — Strictly hidden for Receptionist & Teacher)
            if (!(['staff', 'teacher'].contains(user?.role) || ['staff', 'teacher'].contains(authState.activeExperience)) &&
                (authState.isAdmin ||
                    user?.role == 'manager' ||
                    user?.role == 'admin' ||
                    user?.role == 'owner' ||
                    authState.activeExperience == 'manager'))
              ListTile(
                leading: const Icon(Icons.analytics, color: Color(0xFF0D9488)),
                title: const Text('داشبورد مدیریتی و گزارش مالی'),
                subtitle: const Text('سود و زیان، عملکرد شعب و تحلیل درآمدها', style: TextStyle(fontSize: 11)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ManagerDashboardScreen()),
                  );
                },
              ),

            // Admin User Management Link (Admin / Owner only)
            if (authState.isAdmin || (user?.capabilities.contains('users.manage') ?? false) || user?.role == 'owner')
              ListTile(
                leading: const Icon(Icons.manage_accounts, color: Color(0xFF0D9488)),
                title: const Text('مدیریت کاربران و نقش‌ها'),
                subtitle: const Text('تعریف کارمند، استاد، هنرجو با رمز اولیه', style: TextStyle(fontSize: 11)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const UserManagementScreen()),
                  );
                },
              ),

            // Events & Workshops Screen Link (Staff and Management only — Teacher does NOT have access)
            if (authState.isAdmin || (user?.capabilities.contains('events.manage') ?? false) || user?.role == 'staff' || user?.role == 'manager')
              ListTile(
                leading: const Icon(Icons.celebration, color: Color(0xFF0D9488)),
                title: const Text('مدیریت رویدادها و کارگاه‌ها'),
                subtitle: const Text('ورکشاپ، نمایشگاه آثار، مسابقات و سمینار', style: TextStyle(fontSize: 11)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const EventsManagementScreen()),
                  );
                },
              ),

            // Change Password Link for All Users
            ListTile(
              leading: const Icon(Icons.password, color: Colors.blueGrey),
              title: const Text('تغییر کلمه عبور'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
                );
              },
            ),

            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('خروج از حساب کاربری', style: TextStyle(color: Colors.red)),
              onTap: () {
                ref.read(authControllerProvider.notifier).logout();
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      body: switch (experienceKey) {
        'teacher' => const TeacherShell(),
        'parent' => const ParentShell(),
        'student' => const StudentShell(),
        'staff' => const StaffShell(),
        'manager' => const StaffShell(),
        'kiosk' => const KioskShell(),
        _ => const StaffShell(),
      },
    );
  }
}
