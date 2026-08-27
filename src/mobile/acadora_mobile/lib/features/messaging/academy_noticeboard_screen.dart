import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class AnnouncementModel {
  final String id;
  final String title;
  final String content;
  final String category;
  final bool isUrgent;
  final DateTime publishedDate;
  final bool isRead;

  AnnouncementModel({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    this.isUrgent = false,
    required this.publishedDate,
    this.isRead = false,
  });
}

class AcademyNoticeboardScreen extends StatefulWidget {
  final List<AnnouncementModel>? sampleAnnouncements;
  final Function(String announcementId)? onMarkRead;

  const AcademyNoticeboardScreen({
    super.key,
    this.sampleAnnouncements,
    this.onMarkRead,
  });

  @override
  State<AcademyNoticeboardScreen> createState() => _AcademyNoticeboardScreenState();
}

class _AcademyNoticeboardScreenState extends State<AcademyNoticeboardScreen> {
  late List<AnnouncementModel> _announcements;
  String _selectedCategory = 'همه';

  final List<String> _categories = ['همه', 'فوری', 'رویداد و نمایشگاه', 'تعطیلات', 'آموزشی'];

  @override
  void initState() {
    super.initState();
    _announcements = widget.sampleAnnouncements ?? [
      AnnouncementModel(
        id: 'ann-1',
        title: 'تعطیلی اضطراری شیفت بعدازظهر به دلیل برودت هوا',
        content: 'با توجه به اطلاعیه مدیریت بحران و بارش سنگین برف، تمامی کلاس‌های حضوری شیفت بعدازظهر امروز تعطیل و جلسه جبرانی در انتهای ترم برگزار خواهد شد.',
        category: 'فوری',
        isUrgent: true,
        publishedDate: DateTime.now().subtract(const Duration(hours: 2)),
        isRead: false,
      ),
      AnnouncementModel(
        id: 'ann-2',
        title: 'برگزاری جشنواره و نمایشگاه تابستانه آثار هنرجویان',
        content: 'نمایشگاه حضوری آثار برگزیده نقاشی و انیمیشن کودکان و نوجوانان در تاریخ ۲۵ شهریور در سالن آمفی‌تئاتر شعبه مرکزی برگزار می‌شود.',
        category: 'رویداد و نمایشگاه',
        publishedDate: DateTime.now().subtract(const Duration(days: 2)),
        isRead: true,
      ),
      AnnouncementModel(
        id: 'ann-3',
        title: 'شروع پیش‌ثبت‌نام ترم پاییز با تخفیف تمدید زودهنگام',
        content: 'هنرجویان ترم جاری می‌توانند تا ۱۵ شهریور با ثبت درخواست در پنل، از ۱۵٪ تخفیف وفاداری بهره‌مند شوند.',
        category: 'آموزشی',
        publishedDate: DateTime.now().subtract(const Duration(days: 4)),
        isRead: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == 'همه'
        ? _announcements
        : (_selectedCategory == 'فوری'
            ? _announcements.where((a) => a.isUrgent).toList()
            : _announcements.where((a) => a.category == _selectedCategory).toList());

    return Scaffold(
      appBar: AppBar(
        title: const Text('برد اعلانات و اطلاعیه‌های آموزشگاه'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Category Filter
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: FilterChip(
                      label: Text(cat),
                      selected: isSelected,
                      selectedColor: cat == 'فوری' ? AcadoraTheme.errorColor.withAlpha(40) : AcadoraTheme.primary.withAlpha(40),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCategory = cat);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            // Announcements Feed
            ...filtered.map((ann) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: ann.isUrgent ? AcadoraTheme.errorColor : (ann.isRead ? Colors.grey.withAlpha(60) : AcadoraTheme.primary.withAlpha(90)),
                    width: ann.isUrgent ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: ann.isUrgent ? AcadoraTheme.errorColor.withAlpha(30) : AcadoraTheme.primary.withAlpha(30),
                            child: Icon(
                              ann.isUrgent ? Icons.notification_important : Icons.campaign,
                              color: ann.isUrgent ? AcadoraTheme.errorColor : AcadoraTheme.primary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ann.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: ann.isUrgent ? AcadoraTheme.errorColor : Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(ann.publishedDate))} | ${ann.category}',
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        ann.content,
                        style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: ann.isRead ? Colors.grey.withAlpha(30) : AcadoraTheme.successColor.withAlpha(25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ann.isRead ? 'مشاهده شده' : 'جدید / خوانده‌نشده',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: ann.isRead ? Colors.grey[700] : AcadoraTheme.successColor,
                              ),
                            ),
                          ),
                          if (!ann.isRead)
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  final idx = _announcements.indexWhere((a) => a.id == ann.id);
                                  if (idx >= 0) {
                                    _announcements[idx] = AnnouncementModel(
                                      id: ann.id,
                                      title: ann.title,
                                      content: ann.content,
                                      category: ann.category,
                                      isUrgent: ann.isUrgent,
                                      publishedDate: ann.publishedDate,
                                      isRead: true,
                                    );
                                  }
                                });
                                widget.onMarkRead?.call(ann.id);
                              },
                              icon: const Icon(Icons.check, size: 16),
                              label: const Text('خواندم و متوجه شدم', style: TextStyle(fontSize: 11)),
                            ),
                        ],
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
