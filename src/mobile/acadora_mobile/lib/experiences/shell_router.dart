import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/capabilities.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/otp_login_screen.dart';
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
    // اصلاح M7: گرفتن لیست شل‌های مجاز از controller
    final authController = ref.read(authControllerProvider.notifier);
    final allowedExperiences = authController.allowedExperiences;

    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Color(0xFF0D9488)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Acadora • آکادورا',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('تغییر نقش و پوسته کاربری',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),

            // اصلاح M7: فقط شل‌هایی که کاربر capability دارد نمایش داده می‌شوند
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

            if (allowedExperiences.contains('staff'))
              ListTile(
                leading: const Icon(Icons.admin_panel_settings),
                title: const Text('پوسته منشی (Staff Shell)'),
                selected: experienceKey == 'staff',
                onTap: () {
                  ref.read(authControllerProvider.notifier).switchExperience('staff');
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
        'kiosk' => const KioskShell(),
        _ => const TeacherShell(),
      },
    );
  }
}
