import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/capabilities.dart';
import 'parent_shell.dart';
import 'shells.dart';
import 'teacher_shell.dart';

final activeExperienceProvider = StateProvider<UserExperience>((ref) => UserExperience.teacher);

class ShellRouter extends ConsumerWidget {
  const ShellRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final experience = ref.watch(activeExperienceProvider);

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
                  Text('Acadora • آکادورا', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('تغییر نقش و پوسته کاربری', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.school),
              title: const Text('پوسته استاد (Teacher Shell)'),
              selected: experience == UserExperience.teacher,
              onTap: () {
                ref.read(activeExperienceProvider.notifier).state = UserExperience.teacher;
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.family_restroom),
              title: const Text('پوسته والد (Parent Shell)'),
              selected: experience == UserExperience.parent,
              onTap: () {
                ref.read(activeExperienceProvider.notifier).state = UserExperience.parent;
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('پوسته هنرجو (Student Shell)'),
              selected: experience == UserExperience.student,
              onTap: () {
                ref.read(activeExperienceProvider.notifier).state = UserExperience.student;
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings),
              title: const Text('پوسته منشی/مدیر (Staff Shell)'),
              selected: experience == UserExperience.staff,
              onTap: () {
                ref.read(activeExperienceProvider.notifier).state = UserExperience.staff;
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.tablet),
              title: const Text('کیوسک حضوری (Kiosk Shell)'),
              selected: experience == UserExperience.kiosk,
              onTap: () {
                ref.read(activeExperienceProvider.notifier).state = UserExperience.kiosk;
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      body: switch (experience) {
        UserExperience.teacher => const TeacherShell(),
        UserExperience.parent => const ParentShell(),
        UserExperience.student => const StudentShell(),
        UserExperience.staff => const StaffShell(),
        UserExperience.kiosk => const KioskShell(),
      },
    );
  }
}
