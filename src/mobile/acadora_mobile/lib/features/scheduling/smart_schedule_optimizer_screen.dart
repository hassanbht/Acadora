import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../branches/application/branches_controller.dart';
import 'application/smart_schedule_controller.dart';
import 'data/smart_schedule_repository.dart';

/// بهینه‌سازی هوشمند تقویم و زمان‌بندی — متصل به API واقعی
/// POST /api/v1/academic/scheduling/suggest-slots
class SmartScheduleOptimizerScreen extends ConsumerStatefulWidget {
  final VoidCallback? onApplySchedule;

  const SmartScheduleOptimizerScreen({
    super.key,
    this.onApplySchedule,
  });

  @override
  ConsumerState<SmartScheduleOptimizerScreen> createState() => _SmartScheduleOptimizerScreenState();
}

class _SmartScheduleOptimizerScreenState extends ConsumerState<SmartScheduleOptimizerScreen> {
  final _teacherIdController = TextEditingController();
  final _roomIdController = TextEditingController();
  final _durationController = TextEditingController(text: '90');

  @override
  void dispose() {
    _teacherIdController.dispose();
    _roomIdController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _findSlots() {
    final teacherId = _teacherIdController.text.trim();
    if (teacherId.isEmpty) return;

    final branchId = ref.read(branchesControllerProvider).currentBranch?.branchId ?? '';
    final duration = int.tryParse(_durationController.text.trim()) ?? 60;
    final roomId = _roomIdController.text.trim();

    ref.read(smartScheduleControllerProvider.notifier).suggestSlots(
          teacherPersonId: teacherId,
          branchId: branchId,
          roomId: roomId.isEmpty ? null : roomId,
          desiredDurationMinutes: duration,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(smartScheduleControllerProvider);
    final slots = state.result?.suggestedSlots ?? const <SuggestedScheduleSlotModel>[];
    final topScore = slots.isEmpty ? 0.0 : slots.map((s) => s.score).reduce((a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: const Text('بهینه‌سازی هوشمند تقویم و زمان‌بندی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Request form
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('یافتن اسلات زمانی بدون تداخل برای استاد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _teacherIdController,
                      decoration: const InputDecoration(
                        labelText: 'شناسه استاد (Teacher ID)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _roomIdController,
                      decoration: const InputDecoration(
                        labelText: 'شناسه اتاق (اختیاری)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _durationController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'مدت جلسه (دقیقه)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: state.isLoading ? null : _findSlots,
                      icon: state.isLoading
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.search),
                      label: Text(state.isLoading ? 'در حال محاسبه...' : 'دریافت پیشنهاد هوشمند اسلات'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (state.errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.errorMessage!, style: TextStyle(color: Colors.red.shade800, fontSize: 12))),
                  ],
                ),
              ),

            if (state.result != null) ...[
              // Optimizer Score Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [AcadoraTheme.primaryDark, Color(0xFF1E293B)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('شاخص بهره‌وری فضا و زمان', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        const SizedBox(height: 4),
                        Text(
                          'امتیاز بهینگی: ${JalaliUtils.toPersianDigits(topScore.toStringAsFixed(1))}٪',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: slots.every((s) => s.conflictFree) ? AcadoraTheme.successColor : Colors.orange,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        slots.every((s) => s.conflictFree) ? 'بدون تداخل زمانی ✅' : 'برخی موارد نیاز به بررسی دارند',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                slots.isEmpty ? state.result!.message : 'اسلات‌های زمانی پیشنهادی هوش مصنوعی:',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 10),

              ...slots.map((slot) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.event, color: AcadoraTheme.primary, size: 18),
                                  const SizedBox(width: 6),
                                  Text('${JalaliUtils.toPersianDayName(slot.dayOfWeek)} ساعت ${JalaliUtils.toPersianDigits(slot.startTime)} الی ${JalaliUtils.toPersianDigits(slot.endTime)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AcadoraTheme.successColor.withAlpha(25),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'امتیاز: ${JalaliUtils.toPersianDigits(slot.score.toStringAsFixed(1))}',
                                  style: const TextStyle(color: AcadoraTheme.successColor, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                slot.conflictFree ? Icons.check_circle : Icons.warning_amber,
                                size: 16,
                                color: slot.conflictFree ? AcadoraTheme.successColor : Colors.orange,
                              ),
                              const SizedBox(width: 4),
                              Text(slot.conflictFree ? 'بدون تداخل' : 'نیاز به بررسی', style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 16),

              if (slots.isNotEmpty)
                ElevatedButton.icon(
                  onPressed: () {
                    widget.onApplySchedule?.call();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('برنامه بهینه با موفقیت در تقویم آموزشی آموزشگاه اعمال گردید.'),
                        backgroundColor: AcadoraTheme.successColor,
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text('تأیید و اعمال زمان‌بندی بهینه در تقویم'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
