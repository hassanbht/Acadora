import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class MissedSessionModel {
  final String sessionId;
  final String courseTitle;
  final DateTime date;
  final String reason;

  MissedSessionModel({
    required this.sessionId,
    required this.courseTitle,
    required this.date,
    required this.reason,
  });
}

class AvailableMakeupClassModel {
  final String classId;
  final String title;
  final String teacherName;
  final String scheduleTime;
  final int remainingCapacity;

  AvailableMakeupClassModel({
    required this.classId,
    required this.title,
    required this.teacherName,
    required this.scheduleTime,
    required this.remainingCapacity,
  });
}

final makeupSelectedSessionIdProvider =
    StateProvider.autoDispose<String?>((ref) => 'sess-1');

class MakeupBookingScreen extends ConsumerStatefulWidget {
  final List<MissedSessionModel>? sampleMissedSessions;
  final List<AvailableMakeupClassModel>? sampleAvailableClasses;
  final Function(String missedSessionId, String targetClassId)? onBook;

  const MakeupBookingScreen({
    super.key,
    this.sampleMissedSessions,
    this.sampleAvailableClasses,
    this.onBook,
  });

  @override
  ConsumerState<MakeupBookingScreen> createState() => _MakeupBookingScreenState();
}

class _MakeupBookingScreenState extends ConsumerState<MakeupBookingScreen> {
  late List<MissedSessionModel> _missedSessions;
  late List<AvailableMakeupClassModel> _availableClasses;


  @override
  void initState() {
    super.initState();
    _missedSessions = widget.sampleMissedSessions ?? [
      MissedSessionModel(
        sessionId: 'sess-1',
        courseTitle: 'کارگاه تصویرسازی دیجیتال سطح ۲',
        date: DateTime.now().subtract(const Duration(days: 4)),
        reason: 'غیبت موجه با گواهی پزشکی',
      ),
    ];

    _availableClasses = widget.sampleAvailableClasses ?? [
      AvailableMakeupClassModel(
        classId: 'cls-101',
        title: 'کلاس تصویرسازی دیجیتال (گروه B)',
        teacherName: 'استاد رضایی',
        scheduleTime: 'پنج‌شنبه‌ها ۱۶:۰۰ الی ۱۷:۳۰',
        remainingCapacity: 3,
      ),
      AvailableMakeupClassModel(
        classId: 'cls-102',
        title: 'کلاس تصویرسازی دیجیتال (گروه C)',
        teacherName: 'استاد کریمی',
        scheduleTime: 'جمعه‌ها ۱۰:۰۰ الی ۱۱:۳۰',
        remainingCapacity: 1,
      ),
    ];

    if (_missedSessions.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(makeupSelectedSessionIdProvider.notifier).state = _missedSessions.first.sessionId;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedMissedSessionId = ref.watch(makeupSelectedSessionIdProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('رزرو جلسه جبرانی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AcadoraTheme.secondary.withAlpha(25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AcadoraTheme.secondary.withAlpha(80)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: AcadoraTheme.secondary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'طبق قوانین آکادمی، غیبت‌های موجه تا ۳۰ روز پس از تاریخ جلسه قابل رزرو در کلاس‌های موازی هستند.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Missed Session Selection
            const Text('جلسه غیبت مورد نظر:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            if (_missedSessions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('هیچ جلسه غیبت موجه ثبت‌شده‌ای برای شما یافت نشد.'),
                ),
              )
            else
              ..._missedSessions.map((ms) {
                final isSelected = selectedMissedSessionId == ms.sessionId;
                return Card(
                  elevation: isSelected ? 3 : 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isSelected ? AcadoraTheme.primary : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AcadoraTheme.errorColor,
                      child: Icon(Icons.event_busy, color: Colors.white, size: 18),
                    ),
                    title: Text(ms.courseTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(ms.date))} | ${ms.reason}', style: const TextStyle(fontSize: 11)),
                    trailing: isSelected ? const Icon(Icons.check_circle, color: AcadoraTheme.primary) : null,
                    onTap: () {
                      ref.read(makeupSelectedSessionIdProvider.notifier).state = ms.sessionId;
                    },
                  ),
                );
              }),

            const SizedBox(height: 24),
            const Text('کلاس‌های موازی دارای ظرفیت میزبانی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),

            // Available Parallel Classes List
            ..._availableClasses.map((ac) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(ac.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AcadoraTheme.successColor.withAlpha(25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${JalaliUtils.toPersianDigits(ac.remainingCapacity.toString())} صندلی خالی',
                              style: const TextStyle(color: AcadoraTheme.successColor, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(ac.teacherName, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                          const SizedBox(width: 16),
                          const Icon(Icons.schedule, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(ac.scheduleTime, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: selectedMissedSessionId == null
                            ? null
                            : () {
                                widget.onBook?.call(selectedMissedSessionId, ac.classId);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('درخواست شرکت در کلاس جبرانی «${ac.title}» ثبت شد.'),
                                    backgroundColor: AcadoraTheme.successColor,
                                  ),
                                );
                              },
                        style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(36)),
                        child: const Text('ثبت درخواست و رزرو صندلی'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
