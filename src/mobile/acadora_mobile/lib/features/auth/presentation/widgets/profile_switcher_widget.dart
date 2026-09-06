import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/auth_controller.dart';

class ProfileSwitcherWidget extends ConsumerWidget {
  const ProfileSwitcherWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    final role = authState.session?.user.role.toLowerCase() ?? '';
    final isStaffOrManager = authState.isAdmin ||
        role == 'staff' ||
        role == 'manager' ||
        role == 'admin' ||
        role == 'academyowner' ||
        role == 'owner';

    // دانش‌آموز، والد و استاد به هیچ وجه امکان تعویض پوسته ندارند
    if (!isStaffOrManager) {
      return const SizedBox.shrink();
    }

    final isCurrentlyKiosk = authState.activeExperience == 'kiosk';

    return IconButton(
      tooltip: isCurrentlyKiosk ? 'بازگشت به پنل مدیریت' : 'ورود به حالت کیوسک حضور و غیاب',
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isCurrentlyKiosk ? Icons.admin_panel_settings : Icons.tablet_mac,
          color: theme.colorScheme.primary,
          size: 20,
        ),
      ),
      onPressed: () {
        final targetExperience = isCurrentlyKiosk ? 'staff' : 'kiosk';
        final success = ref.read(authControllerProvider.notifier).switchExperience(targetExperience);
        if (!success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('شما مجوز ورود به این بخش را ندارید.')),
          );
        }
      },
    );
  }
}
