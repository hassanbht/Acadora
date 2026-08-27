import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ProposedScheduleSlotModel {
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String roomName;
  final String teacherName;
  final int capacityUtilizationPercent;
  final bool hasConflict;

  ProposedScheduleSlotModel({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.roomName,
    required this.teacherName,
    required this.capacityUtilizationPercent,
    this.hasConflict = false,
  });
}

class SmartScheduleOptimizerScreen extends StatelessWidget {
  final double optimizationScore;
  final List<ProposedScheduleSlotModel>? proposedSlots;
  final VoidCallback? onApplySchedule;

  const SmartScheduleOptimizerScreen({
    super.key,
    this.optimizationScore = 98.2,
    this.proposedSlots,
    this.onApplySchedule,
  });

  @override
  Widget build(BuildContext context) {
    final slots = proposedSlots ?? [
      ProposedScheduleSlotModel(
        dayOfWeek: 'دوشنبه‌ها',
        startTime: '16:00',
        endTime: '18:00',
        roomName: 'آتلیه دیجیتال شماره ۱',
        teacherName: 'استاد علیرضا بهرامی',
        capacityUtilizationPercent: 90,
      ),
      ProposedScheduleSlotModel(
        dayOfWeek: 'چهارشنبه‌ها',
        startTime: '17:30',
        endTime: '19:30',
        roomName: 'کارگاه خلاقیت و انیمیشن',
        teacherName: 'سرکار خانم شریفی',
        capacityUtilizationPercent: 85,
      ),
      ProposedScheduleSlotModel(
        dayOfWeek: 'پنج‌شنبه‌ها',
        startTime: '10:00',
        endTime: '12:30',
        roomName: 'آتلیه طراحی و نقاشی غرب',
        teacherName: 'استاد مهدی رضایی',
        capacityUtilizationPercent: 95,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('بهینه‌سازی هوشمند تقویم و زمان‌بندی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                        'امتیاز بهینگی: ${JalaliUtils.toPersianDigits(optimizationScore.toString())}٪',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AcadoraTheme.successColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('بدون تداخل زمانی ✅', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text('اسلات‌های زمانی پیشنهادی هوش مصنوعی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                                Text('${slot.dayOfWeek} ساعت ${slot.startTime} الی ${slot.endTime}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AcadoraTheme.successColor.withAlpha(25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'بهره‌وری: ${JalaliUtils.toPersianDigits(slot.capacityUtilizationPercent.toString())}٪',
                                style: const TextStyle(color: AcadoraTheme.successColor, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.meeting_room, size: 16, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(slot.roomName, style: const TextStyle(fontSize: 12)),
                            const SizedBox(width: 16),
                            const Icon(Icons.person, size: 16, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(slot.teacherName, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: () {
                onApplySchedule?.call();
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
        ),
      ),
    );
  }
}
