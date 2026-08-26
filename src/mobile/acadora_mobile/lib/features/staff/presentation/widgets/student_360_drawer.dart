import 'package:flutter/material.dart';
import '../../data/staff_repository.dart';
import '../../../../core/jalali_utils.dart';

class Student360Drawer extends StatelessWidget {
  final Student360ProfileModel profile;
  final VoidCallback onQuickEnroll;

  const Student360Drawer({
    super.key,
    required this.profile,
    required this.onQuickEnroll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDebt = profile.financialBalanceTomans < 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
                child: Icon(Icons.person, color: theme.colorScheme.primary, size: 32),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'پرونده ۳۶۰ درجه: ${profile.fullName}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'کد ملی: ${profile.nationalCode} • تماس: ${profile.phoneNumber}',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    Text(
                      'ولی: ${profile.guardianName} (${profile.guardianPhone})',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ],
          ),

          const Divider(height: 28),

          // Quick Summary Cards Row
          Row(
            children: [
              // Attendance
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('حضور و غیاب', style: TextStyle(fontSize: 11, color: Colors.green)),
                      const SizedBox(height: 4),
                      Text(
                        '${JalaliUtils.toPersianDigits(profile.attendanceRatePercent.toString())}٪ حضور',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green.shade900),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Financial Status
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: hasDebt ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: hasDebt ? Colors.red.shade200 : Colors.green.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('وضعیت مالی', style: TextStyle(fontSize: 11, color: hasDebt ? Colors.red : Colors.green)),
                      const SizedBox(height: 4),
                      Text(
                        hasDebt
                            ? '${JalaliUtils.toPersianDigits((-profile.financialBalanceTomans).toString())} تومان بدهی'
                            : 'تراز تسویه شده',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: hasDebt ? Colors.red.shade900 : Colors.green.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Enrolled Courses
          const Text('دوره‌های فعال و در حال گذراندن:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          ...profile.enrolledCourses.map(
            (c) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, size: 16, color: Color(0xFF0D9488)),
                  const SizedBox(width: 8),
                  Text(c, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Invoices
          const Text('فاکتورها و سوابق مالی اخیر:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          ...profile.recentInvoices.map(
            (inv) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const Icon(Icons.receipt_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(child: Text(inv, style: const TextStyle(fontSize: 12))),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onQuickEnroll,
                  icon: const Icon(Icons.add_shopping_cart, size: 18),
                  label: const Text('ثبت‌نام سریع در دوره جدید'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
