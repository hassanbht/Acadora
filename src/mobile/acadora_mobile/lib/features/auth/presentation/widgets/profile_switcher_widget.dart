import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/auth_controller.dart';

class ProfileSwitcherWidget extends ConsumerWidget {
  const ProfileSwitcherWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    final List<({String key, String title, String subtitle, IconData icon})> allExperiences = [
      (
        key: 'teacher',
        title: 'پوسته مربی / استاد',
        subtitle: 'ثبت حضور و غیاب، ژورنال کلاسی و تکالیف',
        icon: Icons.school,
      ),
      (
        key: 'parent',
        title: 'پوسته اولیا و خانواده',
        subtitle: 'برنامه فرزندان، تردد، فاکتورها و پرداخت',
        icon: Icons.family_restroom,
      ),
      (
        key: 'student',
        title: 'پوسته هنرجو / زبان‌آموز',
        subtitle: 'تکالیف، آزمون‌ها، گیمیفیکیشن و جوایز',
        icon: Icons.person,
      ),
      (
        key: 'staff',
        title: 'پوسته منشی و اداری',
        subtitle: 'ثبت‌نام سریع، جستجوی همه‌جانبه و صندوق',
        icon: Icons.admin_panel_settings,
      ),
      (
        key: 'manager',
        title: 'داشبورد مدیر آموزشگاه',
        subtitle: 'گزارشات مالی، شاخص‌های KPI و لاگ مغایرت‌ها',
        icon: Icons.bar_chart,
      ),
      (
        key: 'kiosk',
        title: 'کیوسک حضور و ترخیص',
        subtitle: 'اسکن بارکد و ترخیص امن کودکان',
        icon: Icons.qr_code_scanner,
      ),
    ];

    // فیلتر پوسته‌های مجاز بر اساس دسترسی‌های کاربر (Capability Gating)
    final allowedList = allExperiences.where((exp) {
      return authState.allowedExperiences.contains(exp.key);
    }).toList();

    return IconButton(
      tooltip: 'سوییچ پروفایل و نقش',
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.switch_account,
          color: theme.colorScheme.primary,
          size: 20,
        ),
      ),
      onPressed: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (context) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'انتخاب نقش و پوسته کاربری',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'شما می‌توانید بدون خروج از حساب، بین نقش‌های مجاز خود سوییچ کنید.',
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 20),
                      if (allowedList.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Text('پوسته دیگری برای حساب کاربری شما تعریف نشده است.'),
                        )
                      else
                        ...allowedList.map((exp) => _buildProfileOption(
                              context: context,
                              ref: ref,
                              title: exp.title,
                              subtitle: exp.subtitle,
                              icon: exp.icon,
                              experienceKey: exp.key,
                              isSelected: authState.activeExperience == exp.key,
                            )),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProfileOption({
    required BuildContext context,
    required WidgetRef ref,
    required String title,
    required String subtitle,
    required IconData icon,
    required String experienceKey,
    required bool isSelected,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: () {
        final success = ref.read(authControllerProvider.notifier).switchExperience(experienceKey);
        Navigator.pop(context);
        if (!success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('شما دسترسی لازم برای ورود به این پوسته را ندارید.')),
          );
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? theme.colorScheme.primary.withOpacity(0.08) : Colors.transparent,
          border: Border.all(
            color: isSelected ? theme.colorScheme.primary : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? theme.colorScheme.primary : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isSelected ? theme.colorScheme.primary : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
