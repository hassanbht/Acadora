import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class FamilyChildModel {
  final String id;
  final String name;
  final String currentClassTitle;
  final String teacherName;
  final String attendanceToday;
  final int outstandingDebtTomans;
  final int artworksCount;

  FamilyChildModel({
    required this.id,
    required this.name,
    required this.currentClassTitle,
    required this.teacherName,
    required this.attendanceToday,
    required this.outstandingDebtTomans,
    required this.artworksCount,
  });
}

final parentDashboardChildIndexProvider =
    StateProvider.autoDispose<int>((ref) => 0);

class ParentFamilyDashboardScreen extends ConsumerStatefulWidget {
  final List<FamilyChildModel>? sampleChildren;
  final Function(FamilyChildModel child)? onChildSelected;

  const ParentFamilyDashboardScreen({
    super.key,
    this.sampleChildren,
    this.onChildSelected,
  });

  @override
  ConsumerState<ParentFamilyDashboardScreen> createState() => _ParentFamilyDashboardScreenState();
}

class _ParentFamilyDashboardScreenState extends ConsumerState<ParentFamilyDashboardScreen> {
  late List<FamilyChildModel> _children;


  @override
  void initState() {
    super.initState();
    _children = widget.sampleChildren ?? [
      FamilyChildModel(
        id: 'c-1',
        name: 'آرتین بهتویی',
        currentClassTitle: 'کارگاه طراحی کاراکتر و انیمیشن دوبعدی',
        teacherName: 'استاد محمدی',
        attendanceToday: 'حاضر در کلاس',
        outstandingDebtTomans: 600000,
        artworksCount: 12,
      ),
      FamilyChildModel(
        id: 'c-2',
        name: 'رونیکا بهتویی',
        currentClassTitle: 'نقاشی خلاق و تصویرسازی کودک سطح ۱',
        teacherName: 'استاد رضایی',
        attendanceToday: 'کلاس فردا ۱۶:۰۰',
        outstandingDebtTomans: 0,
        artworksCount: 8,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final selectedChildIndex = ref.watch(parentDashboardChildIndexProvider);
    final currentChild = _children.isNotEmpty ? _children[selectedChildIndex] : null;
    final totalFamilyDebt = _children.fold<int>(0, (sum, c) => sum + c.outstandingDebtTomans);

    return Scaffold(
      appBar: AppBar(
        title: const Text('داشبورد تجمیعی خانواده و فرزندان'),
      ),
      body: currentChild == null
          ? const Center(child: Text('فرزندی ثبت نشده است'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Family Total Debt Card
                  Card(
                    color: AcadoraTheme.primaryDark,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('خانواده بهتویی گرامی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                              const SizedBox(height: 4),
                              Text('تعداد فرزندان فعال: ${JalaliUtils.toPersianDigits(_children.length.toString())} نفر', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('مجموع شهریه معوقه:', style: TextStyle(color: Colors.white70, fontSize: 11)),
                              Text(
                                '${JalaliUtils.toPersianDigits(totalFamilyDebt.toString())} تومان',
                                style: const TextStyle(color: AcadoraTheme.accent, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Child Selector Bar
                  const Text('انتخاب فرزند:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(_children.length, (index) {
                        final child = _children[index];
                        final isSelected = selectedChildIndex == index;
                        return Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: InkWell(
                            onTap: () {
                              ref.read(parentDashboardChildIndexProvider.notifier).state = index;
                              widget.onChildSelected?.call(child);
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? AcadoraTheme.primary : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected ? AcadoraTheme.primary : Colors.grey.withAlpha(80),
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 12,
                                    backgroundColor: isSelected ? Colors.white : AcadoraTheme.primary.withAlpha(40),
                                    child: Text(
                                      child.name[0],
                                      style: TextStyle(
                                        color: isSelected ? AcadoraTheme.primary : AcadoraTheme.primaryDark,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    child.name,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Active Child Details Card
                  Card(
                    elevation: 3,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                currentChild.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AcadoraTheme.primaryDark),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AcadoraTheme.successColor.withAlpha(25),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle, size: 14, color: AcadoraTheme.successColor),
                                    const SizedBox(width: 4),
                                    Text(
                                      currentChild.attendanceToday,
                                      style: const TextStyle(color: AcadoraTheme.successColor, fontWeight: FontWeight.bold, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          _buildDetailRow(Icons.school, 'کلاس جاری:', currentChild.currentClassTitle),
                          const SizedBox(height: 8),
                          _buildDetailRow(Icons.person_outline, 'مدرس:', currentChild.teacherName),
                          const SizedBox(height: 8),
                          _buildDetailRow(Icons.palette_outlined, 'آثار ثبت‌شده در گالری:', '${JalaliUtils.toPersianDigits(currentChild.artworksCount.toString())} اثر هنری'),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            Icons.receipt_long_outlined,
                            'مانده شهریه این فرزند:',
                            currentChild.outstandingDebtTomans == 0
                                ? 'تسویه شده'
                                : '${JalaliUtils.toPersianDigits(currentChild.outstandingDebtTomans.toString())} تومان',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Quick Action Buttons
                  const Text('دسترسی‌های سریع این فرزند:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('انتقال به گالری آثار «${currentChild.name}»')),
                            );
                          },
                          icon: const Icon(Icons.photo_library, size: 16),
                          label: const Text('گالری آثار'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('انتقال به وضعیت تحویل کودک «${currentChild.name}»')),
                            );
                          },
                          icon: const Icon(Icons.shield_outlined, size: 16),
                          label: const Text('تحویل و نگهبانی'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
