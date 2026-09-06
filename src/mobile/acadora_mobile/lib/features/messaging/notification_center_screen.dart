import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class NotificationItemModel {
  final String id;
  final String title;
  final String body;
  final String category; // Financial, Academic, System
  final DateTime timestamp;
  bool isRead;

  NotificationItemModel({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timestamp,
    this.isRead = false,
  });
}

final notifSelectedTabProvider =
    StateProvider.autoDispose<String>((ref) => 'همه');
final notifReadIdsProvider =
    StateProvider.autoDispose<Set<String>>((ref) => {});

class NotificationCenterScreen extends ConsumerStatefulWidget {
  final List<NotificationItemModel>? sampleNotifications;
  final Function(String notifId)? onMarkRead;

  const NotificationCenterScreen({
    super.key,
    this.sampleNotifications,
    this.onMarkRead,
  });

  @override
  ConsumerState<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  late List<NotificationItemModel> _notifications;


  final List<String> _tabs = [
    'همه',
    'مالی و شهریه',
    'کلاس‌ها و آموزش',
    'سیستمی'
  ];

  @override
  void initState() {
    super.initState();
    _notifications = widget.sampleNotifications ??
        [
          NotificationItemModel(
            id: 'notif-1',
            title: 'تأیید پرداخت و صدور فاکتور',
            body:
                'پرداخت فاکتور ترم تابستان (مبلغ ۱,۵۰۰,۰۰۰ تومان) با موفقیت در درگاه بانکی تأیید شد.',
            category: 'مالی و شهریه',
            timestamp: DateTime.now().subtract(const Duration(minutes: 45)),
            isRead: false,
          ),
          NotificationItemModel(
            id: 'notif-2',
            title: 'یادآوری جلسه کارگاهی امروز',
            body:
                'کلاس تصویرسازی دیجیتال سطح پیشرفته امروز ساعت ۱۶:۰۰ در اتاق شماره ۱ برگزار می‌گردد.',
            category: 'کلاس‌ها و آموزش',
            timestamp: DateTime.now().subtract(const Duration(hours: 3)),
            isRead: false,
          ),
          NotificationItemModel(
            id: 'notif-3',
            title: 'صدور کارنامه و گواهی‌نامه دوره',
            body:
                'کارنامه پایان دوره طراحی کاراکتر برای آرتین بهتویی صادر گردید و در پنل قابل مشاهده است.',
            category: 'سیستمی',
            timestamp: DateTime.now().subtract(const Duration(days: 1)),
            isRead: true,
          ),
        ];
  }

  void _markAllRead() {
    final allIds = _notifications.map((n) => n.id).toSet();
    ref.read(notifReadIdsProvider.notifier).state = allIds;
    for (var n in _notifications) {
      n.isRead = true;
      widget.onMarkRead?.call(n.id);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تمامی اعلان‌ها به عنوان خوانده‌شده علامت‌گذاری شدند.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = ref.watch(notifSelectedTabProvider);
    final readIds = ref.watch(notifReadIdsProvider);
    final filtered = selectedTab == 'همه'
        ? _notifications
        : _notifications.where((n) => n.category == selectedTab).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('صندوق اعلان‌ها و پیام‌های سیستمی'),
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all),
            tooltip: 'خواندن همه',
            onPressed: _markAllRead,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: _tabs.map((tab) {
                final isSelected = selectedTab == tab;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: FilterChip(
                    label: Text(tab),
                    selected: isSelected,
                    selectedColor: AcadoraTheme.primary.withAlpha(40),
                    onSelected: (val) {
                      if (val) ref.read(notifSelectedTabProvider.notifier).state = tab;
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          // Notifications List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final notif = filtered[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: (notif.isRead || readIds.contains(notif.id))
                        ? BorderSide.none
                        : BorderSide(
                            color: AcadoraTheme.primary.withAlpha(90),
                            width: 1.5),
                  ),
                  child: InkWell(
                    onTap: () {
                      final current = ref.read(notifReadIdsProvider);
                      ref.read(notifReadIdsProvider.notifier).state = {...current, notif.id};
                      notif.isRead = true;
                      widget.onMarkRead?.call(notif.id);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: notif.category.contains('مالی')
                                ? AcadoraTheme.successColor.withAlpha(25)
                                : (notif.category.contains('کلاس')
                                    ? AcadoraTheme.primary.withAlpha(25)
                                    : AcadoraTheme.secondary.withAlpha(25)),
                            child: Icon(
                              notif.category.contains('مالی')
                                  ? Icons.receipt_long
                                  : (notif.category.contains('کلاس')
                                      ? Icons.school
                                      : Icons.notifications),
                              color: notif.category.contains('مالی')
                                  ? AcadoraTheme.successColor
                                  : (notif.category.contains('کلاس')
                                      ? AcadoraTheme.primary
                                      : AcadoraTheme.secondary),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        notif.title,
                                        style: TextStyle(
                                          fontWeight: notif.isRead
                                              ? FontWeight.w600
                                              : FontWeight.bold,
                                          fontSize: 13,
                                          color: notif.isRead
                                              ? Colors.grey[800]
                                              : Colors.black,
                                        ),
                                      ),
                                    ),
                                    if (!notif.isRead)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: AcadoraTheme.accent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  notif.body,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[700],
                                      height: 1.4),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  JalaliUtils.toPersianDigits(
                                      JalaliUtils.formatJalali(
                                          notif.timestamp)),
                                  style: const TextStyle(
                                      fontSize: 10, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
