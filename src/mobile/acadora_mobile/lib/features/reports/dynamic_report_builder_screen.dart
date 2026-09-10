import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';

final reportBuilderCategoryProvider =
    StateProvider.autoDispose<String>((ref) => 'گزارش مالی و تراز بدهکاران');
final reportBuilderColumnsProvider =
    StateProvider.autoDispose<Map<String, bool>>((ref) => {
          'نام و نام خانوادگی هنرجو': true,
          'عنوان دوره و کلاس': true,
          'مبلغ شهریه کل': true,
          'بدهی معوق (بستانکاری)': true,
          'تعداد جلسات باقیمانده': true,
          'نمره ارزشیابی توصیفی': false,
          'شماره تلفن والد': false,
        });

class DynamicReportBuilderScreen extends ConsumerStatefulWidget {
  final Function(String title, String format)? onExportReport;

  const DynamicReportBuilderScreen({
    super.key,
    this.onExportReport,
  });

  @override
  ConsumerState<DynamicReportBuilderScreen> createState() => _DynamicReportBuilderScreenState();
}

class _DynamicReportBuilderScreenState extends ConsumerState<DynamicReportBuilderScreen> {

  final Map<String, bool> _columns = {
    'نام و نام خانوادگی هنرجو': true,
    'عنوان دوره آموزشی': true,
    'شهریه مصوب دوره': true,
    'مبلغ پرداختی تاکنون': true,
    'مانده بدهی معوقه': true,
    'تعداد جلسات حضور': false,
    'تعداد غیبت غیرموجه': false,
  };

  void _export(String format) {
    final cat = ref.read(reportBuilderCategoryProvider);
    widget.onExportReport?.call(cat, format);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('فایل خروجی $format برای «$cat» با موفقیت آماده دانلود گردید.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = ref.watch(reportBuilderCategoryProvider);
    final columns = ref.watch(reportBuilderColumnsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('موتور گزارش‌ساز پویا و خروجی رسمی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Category Dropdown Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('نوع گزارش مورد نظر:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: const [
                        'گزارش مالی و تراز بدهکاران',
                        'گزارش ارزیابی و پیشرفت تحصیلی',
                        'گزارش تراز و تسویه شعب',
                      ].contains(selectedCategory)
                          ? selectedCategory
                          : 'گزارش مالی و تراز بدهکاران',
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'گزارش مالی و تراز بدهکاران', child: Text('گزارش مالی و تراز بدهکاران')),
                        DropdownMenuItem(value: 'گزارش ارزیابی و پیشرفت تحصیلی', child: Text('گزارش ارزیابی و پیشرفت تحصیلی')),
                        DropdownMenuItem(value: 'گزارش تراز و تسویه شعب', child: Text('گزارش تراز و تسویه شعب')),
                      ],
                      onChanged: (val) {
                        if (val != null) ref.read(reportBuilderCategoryProvider.notifier).state = val;
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Select Columns
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ستون‌ها و شاخص‌های انتخابی خروجی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 10),
                    ...columns.keys.map((k) {
                      return CheckboxListTile(
                        title: Text(k, style: const TextStyle(fontSize: 12)),
                        value: columns[k],
                        dense: true,
                        activeColor: AcadoraTheme.primary,
                        onChanged: (val) {
                          final updated = Map<String, bool>.from(columns);
                          updated[k] = val ?? false;
                          ref.read(reportBuilderColumnsProvider.notifier).state = updated;
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Export Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _export('PDF'),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('خروجی PDF رسمی'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AcadoraTheme.primary,
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _export('Excel'),
                    icon: const Icon(Icons.table_chart),
                    label: const Text('خروجی اکسل (XLSX)'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
