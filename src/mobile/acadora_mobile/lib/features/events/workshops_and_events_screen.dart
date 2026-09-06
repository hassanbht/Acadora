import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class WorkshopEventModel {
  final String id;
  final String title;
  final String description;
  final String instructorNames;
  final DateTime eventDate;
  final int capacity;
  final int registeredCount;
  final int ticketPriceTomans;
  final String location;

  WorkshopEventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.instructorNames,
    required this.eventDate,
    required this.capacity,
    required this.registeredCount,
    required this.ticketPriceTomans,
    required this.location,
  });

  int get remainingCapacity =>
      capacity > registeredCount ? capacity - registeredCount : 0;
}

class WorkshopsAndEventsScreen extends StatefulWidget {
  final List<WorkshopEventModel>? sampleEvents;
  final Function(String eventId)? onRegister;

  const WorkshopsAndEventsScreen({
    super.key,
    this.sampleEvents,
    this.onRegister,
  });

  @override
  State<WorkshopsAndEventsScreen> createState() =>
      _WorkshopsAndEventsScreenState();
}

class _WorkshopsAndEventsScreenState extends State<WorkshopsAndEventsScreen> {
  late List<WorkshopEventModel> _events;

  @override
  void initState() {
    super.initState();
    _events = widget.sampleEvents ??
        [
          WorkshopEventModel(
            id: 'ws-1',
            title: 'مسترکلاس طراحی کاراکتر و کانسپت‌آرت دیجیتال',
            description:
                'کارگاه فشرده ۴ ساعته آموزش اصول فرم‌شناسی، پرسپکتیو پویا و رندر با قلم نوری همراه با تمرین عملی.',
            instructorNames: 'استاد علیرضا بهرامی (انیماتور استودیو صبا)',
            eventDate: DateTime.now().add(const Duration(days: 6)),
            capacity: 15,
            registeredCount: 11,
            ticketPriceTomans: 450000,
            location: 'اتاق دیجیتال - شعبه مرکزی',
          ),
          WorkshopEventModel(
            id: 'ws-2',
            title: 'ورکشاپ مجسمه‌سازی و ساخت عروسک خمیری استاپ‌موشن',
            description:
                'آموزش ساخت کاراکترهای منعطف خمیری و آماده‌سازی برای عکاسی فریم به فریم انیمیشن.',
            instructorNames: 'سرکار خانم شریفی',
            eventDate: DateTime.now().add(const Duration(days: 12)),
            capacity: 10,
            registeredCount: 4,
            ticketPriceTomans: 380000,
            location: 'کارگاه خلاقیت - شعبه غرب',
          ),
        ];
  }

  void _showRegisterDialog(WorkshopEventModel ev) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ثبت‌نام در ورکشاپ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ev.title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            Text('مدرس: ${ev.instructorNames}',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            Text(
                'زمان: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(ev.eventDate))}',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            Text(
              'شهریه قابل پرداخت: ${JalaliUtils.toPersianDigits(ev.ticketPriceTomans.toString())} تومان',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: AcadoraTheme.primaryDark),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              widget.onRegister?.call(ev.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      'ثبت‌نام شما در «${ev.title}» با موفقیت تأیید و بلیت صادر شد.'),
                  backgroundColor: AcadoraTheme.successColor,
                ),
              );
            },
            child: const Text('تأیید و پرداخت'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ورکشاپ‌ها و رویدادهای تخصصی'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _events.length,
        itemBuilder: (context, index) {
          final ev = _events[index];
          final isAlmostFull =
              ev.remainingCapacity <= 4 && ev.remainingCapacity > 0;

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          ev.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isAlmostFull
                              ? AcadoraTheme.errorColor.withAlpha(25)
                              : AcadoraTheme.accent.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'ظرفیت باقی‌مانده: ${JalaliUtils.toPersianDigits(ev.remainingCapacity.toString())} نفر',
                          style: TextStyle(
                            color: isAlmostFull
                                ? AcadoraTheme.errorColor
                                : AcadoraTheme.accent,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(ev.description,
                      style: TextStyle(
                          color: Colors.grey[800], fontSize: 13, height: 1.4)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.person_pin,
                          size: 16, color: AcadoraTheme.primary),
                      const SizedBox(width: 6),
                      Text(ev.instructorNames,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.event, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        'تاریخ برگزاری: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(ev.eventDate))}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      const SizedBox(width: 16),
                      const Icon(Icons.place, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(ev.location,
                          style:
                              TextStyle(fontSize: 11, color: Colors.grey[700])),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${JalaliUtils.toPersianDigits(ev.ticketPriceTomans.toString())} تومان',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AcadoraTheme.primaryDark),
                      ),
                      ElevatedButton.icon(
                        onPressed: ev.remainingCapacity > 0
                            ? () => _showRegisterDialog(ev)
                            : null,
                        icon: const Icon(Icons.confirmation_num, size: 16),
                        label: Text(ev.remainingCapacity > 0
                            ? 'ثبت‌نام آنلاین'
                            : 'تکمیل ظرفیت'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
