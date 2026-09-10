import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class RoomResourceModel {
  final String id;
  final String name;
  final String code;
  final String type;
  final int capacity;
  final bool isOccupied;
  final String currentClassTitle;

  RoomResourceModel({
    required this.id,
    required this.name,
    required this.code,
    required this.type,
    required this.capacity,
    this.isOccupied = false,
    this.currentClassTitle = 'آزاد جهت رزرو',
  });
}

final roomBookingSelectedBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'شعبه مرکزی');

class RoomResourceBookingScreen extends ConsumerStatefulWidget {
  final List<RoomResourceModel>? sampleRooms;
  final Function(String roomId, String title, String purpose)? onBook;

  const RoomResourceBookingScreen({
    super.key,
    this.sampleRooms,
    this.onBook,
  });

  @override
  ConsumerState<RoomResourceBookingScreen> createState() =>
      _RoomResourceBookingScreenState();
}

class _RoomResourceBookingScreenState extends ConsumerState<RoomResourceBookingScreen> {
  late List<RoomResourceModel> _rooms;


  @override
  void initState() {
    super.initState();
    _rooms = widget.sampleRooms ??
        [
          RoomResourceModel(
            id: 'rm-101',
            name: 'اتاق طراحی و نقاشی کمال‌الملک',
            code: 'A-101',
            type: 'اتاق هنری',
            capacity: 15,
            isOccupied: true,
            currentClassTitle: 'کلاس نقاشی خلاق کودک (۱۶:۰۰ الی ۱۷:۳۰)',
          ),
          RoomResourceModel(
            id: 'rm-102',
            name: 'لابراتوار انیمیشن و کامپیوتر تورینگ',
            code: 'LAB-2',
            type: 'کارگاه کامپیوتر',
            capacity: 12,
            isOccupied: false,
          ),
          RoomResourceModel(
            id: 'rm-103',
            name: 'استودیو صداگذاری و تدوین پیکسار',
            code: 'ST-3',
            type: 'استودیو تخصصی',
            capacity: 6,
            isOccupied: false,
          ),
        ];
  }

  void _showBookingDialog(RoomResourceModel room) {
    final titleCtrl = TextEditingController(text: 'ورکشاپ آزاد کاراکترسازی');
    String purpose = 'کارگاه ورکشاپ';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('رزرو ${room.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                        labelText: 'عنوان رویداد / جلسه')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: const [
                    'کارگاه ورکشاپ',
                    'کلاس فوق‌العاده',
                    'تمرین و پروژه شخصی استاد',
                    'جلسه آزمون عملی',
                  ].contains(purpose)
                      ? purpose
                      : 'کارگاه ورکشاپ',
                  decoration: const InputDecoration(labelText: 'هدف از رزرو'),
                  items: const [
                    DropdownMenuItem(
                        value: 'کارگاه ورکشاپ', child: Text('کارگاه ورکشاپ')),
                    DropdownMenuItem(
                        value: 'کلاس فوق‌العاده',
                        child: Text('کلاس فوق‌العاده')),
                    DropdownMenuItem(
                        value: 'تمرین و پروژه شخصی استاد',
                        child: Text('تمرین و پروژه شخصی استاد')),
                    DropdownMenuItem(
                        value: 'جلسه آزمون عملی',
                        child: Text('جلسه آزمون عملی')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => purpose = val);
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'زمان پیشنهادی: امروز ۱۸:۰۰ الی ۲۰:۰۰ (ظرفیت: ${JalaliUtils.toPersianDigits(room.capacity.toString())} نفر)',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () {
                widget.onBook?.call(room.id, titleCtrl.text.trim(), purpose);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('رزرو «${room.name}» با موفقیت تأیید گردید.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              child: const Text('تأیید رزرو'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedBranch = ref.watch(roomBookingSelectedBranchProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('تقویم رزرو اتاق‌ها و کارگاه‌ها'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Branch selector
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['شعبه مرکزی', 'شعبه غرب', 'شعبه شمیرانات'].map((b) {
                  final isSelected = selectedBranch == b;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(b),
                      selected: isSelected,
                      selectedColor: AcadoraTheme.primary.withAlpha(40),
                      onSelected: (val) {
                        if (val) ref.read(roomBookingSelectedBranchProvider.notifier).state = b;
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            // Rooms List
            ..._rooms.map((room) {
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
                          Row(
                            children: [
                              Icon(
                                room.type.contains('کامپیوتر')
                                    ? Icons.computer
                                    : (room.type.contains('استودیو')
                                        ? Icons.mic
                                        : Icons.palette),
                                color: AcadoraTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(room.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: room.isOccupied
                                  ? AcadoraTheme.errorColor.withAlpha(25)
                                  : AcadoraTheme.successColor.withAlpha(25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              room.isOccupied
                                  ? 'در حال برگزاری کلاس'
                                  : 'آماده رزرو',
                              style: TextStyle(
                                color: room.isOccupied
                                    ? AcadoraTheme.errorColor
                                    : AcadoraTheme.successColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text('کد: ${room.code}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                          const SizedBox(width: 16),
                          Text('نوع: ${room.type}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                          const SizedBox(width: 16),
                          Text(
                              'ظرفیت: ${JalaliUtils.toPersianDigits(room.capacity.toString())} نفر',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'وضعیت کنونی: ${room.currentClassTitle}',
                        style: TextStyle(
                            fontSize: 12,
                            color: room.isOccupied
                                ? Colors.grey[800]
                                : AcadoraTheme.successColor),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => _showBookingDialog(room),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(36)),
                        child: const Text('رزرو ساعت و تقویم این اتاق'),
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
