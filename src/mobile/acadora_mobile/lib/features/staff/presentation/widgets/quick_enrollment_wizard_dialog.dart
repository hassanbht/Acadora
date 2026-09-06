import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/staff_controller.dart';
import '../../data/staff_repository.dart';
import '../../../../core/jalali_utils.dart';

class QuickEnrollmentWizardDialog extends ConsumerStatefulWidget {
  final String studentName;

  const QuickEnrollmentWizardDialog({
    super.key,
    required this.studentName,
  });

  @override
  ConsumerState<QuickEnrollmentWizardDialog> createState() => _QuickEnrollmentWizardDialogState();
}

class _QuickEnrollmentWizardDialogState extends ConsumerState<QuickEnrollmentWizardDialog> {
  int _currentStep = 0;
  AvailableClassModel? _selectedClass;
  int _discountTomans = 200000;
  String _paymentMethod = 'pos'; // 'pos', 'cash'

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(staffControllerProvider);
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 550,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wizard Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.flash_on, color: theme.colorScheme.primary, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ثبت‌نام سریع هنرجو: ${widget.studentName}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Text(
                        'مرحله ${_currentStep + 1} از ۳',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),

            const Divider(height: 24),

            if (_currentStep == 0) ...[
              // Step 1: Select Class
              const Text('انتخاب کلاس و دوره آموزشی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              if (state.availableClasses.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade200),
                  ),
                  child: const Center(
                    child: Text(
                      'هنوز کلاسی در سیستم تعریف نشده است. لطفاً ابتدا از بخش برنامه آموزشی، کلاس جدید ثبت نمایید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.brown),
                    ),
                  ),
                )
              else
                ...state.availableClasses.map((c) {
                final isSelected = _selectedClass?.classId == c.classId;

                return InkWell(
                  onTap: () => setState(() => _selectedClass = c),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected ? theme.colorScheme.primary.withOpacity(0.08) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? theme.colorScheme.primary : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: isSelected ? theme.colorScheme.primary : Colors.grey,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.courseTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              const SizedBox(height: 2),
                              Text('${c.teacherName} • ${c.scheduleTime}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                        Text(
                          '${JalaliUtils.toPersianDigits(_formatNumber(c.tuitionFeeTomans))} تومان',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: theme.colorScheme.primary),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ] else if (_currentStep == 1) ...[
              // Step 2: Discount & Pricing
              const Text('تخفیف و محاسبات مالی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 12),
              ListTile(
                tileColor: Colors.grey.shade50,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('شهریه مصوب دوره'),
                trailing: Text('${JalaliUtils.toPersianDigits(_formatNumber(_selectedClass?.tuitionFeeTomans ?? 0))} تومان'),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: Colors.amber.shade50,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('تخفیف وفاداری / معرف'),
                trailing: Text('${JalaliUtils.toPersianDigits(_formatNumber(_discountTomans))} تومان -'),
              ),
              const SizedBox(height: 8),
              ListTile(
                tileColor: Colors.green.shade50,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('مبلغ نهایی قابل پرداخت', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text(
                  '${JalaliUtils.toPersianDigits(_formatNumber((_selectedClass?.tuitionFeeTomans ?? 0) - _discountTomans))} تومان',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green.shade900),
                ),
              ),
            ] else ...[
              // Step 3: Payment Method
              const Text('شیوه دریافت شهریه در پذیرش:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 12),
              RadioListTile<String>(
                value: 'pos',
                groupValue: _paymentMethod,
                onChanged: (val) => setState(() => _paymentMethod = val!),
                title: const Text('دستگاه کارت‌خوان POS حضوری'),
                subtitle: const Text('اتصال مستقیم و ارسال رقم به پایانه فروشگاهی'),
                secondary: const Icon(Icons.point_of_sale, color: Color(0xFF0D9488)),
              ),
              RadioListTile<String>(
                value: 'cash',
                groupValue: _paymentMethod,
                onChanged: (val) => setState(() => _paymentMethod = val!),
                title: const Text('دریافت وجه نقد / صندوق پذیرش'),
                subtitle: const Text('ثبت در دفتر روزنامه و صدور رسید چاپی'),
                secondary: const Icon(Icons.payments, color: Colors.indigo),
              ),
            ],

            const SizedBox(height: 24),

            // Navigation buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentStep > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _currentStep--),
                    child: const Text('مرحله قبل'),
                  )
                else
                  const SizedBox.shrink(),
                ElevatedButton(
                  onPressed: () async {
                    if (_currentStep < 2) {
                      if (_currentStep == 0 && _selectedClass == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('لطفاً یک کلاس را انتخاب فرمایید')),
                        );
                        return;
                      }
                      setState(() => _currentStep++);
                    } else {
                      final res = await ref.read(staffControllerProvider.notifier).quickEnroll(
                            studentId: 'std-101',
                            classId: _selectedClass?.classId ?? 'cls-1',
                            discountTomans: _discountTomans,
                            paymentMethod: _paymentMethod,
                          );

                      if (res.isSuccess && context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFF10B981),
                            content: Text('ثبت‌نام با موفقیت قطعی شد و فاکتور تسویه‌شده صادر گردید.'),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(_currentStep < 2 ? 'مرحله بعد' : 'تایید نهایی و صدور فاکتور'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
