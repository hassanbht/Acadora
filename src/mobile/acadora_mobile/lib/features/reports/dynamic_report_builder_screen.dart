import 'package:flutter/material.dart';
import '../../core/theme.dart';

class DynamicReportBuilderScreen extends StatefulWidget {
  final Function(String title, String format)? onExportReport;

  const DynamicReportBuilderScreen({
    super.key,
    this.onExportReport,
  });

  @override
  State<DynamicReportBuilderScreen> createState() => _DynamicReportBuilderScreenState();
}

class _DynamicReportBuilderScreenState extends State<DynamicReportBuilderScreen> {
  String _selectedCategory = 'گزارش مالی و تراز بدهکاران';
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
    widget.onExportReport?.call(_selectedCategory, format);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('فایل خروجی $format برای «$_selectedCategory» با موفقیت آماده دانلود گردید.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      value: _selectedCategory,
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
                        if (val != null) setState(() => _selectedCategory = val);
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
                    ..._columns.keys.map((k) {
                      return CheckboxListTile(
                        title: Text(k, style: const TextStyle(fontSize: 12)),
                        value: _columns[k],
                        dense: true,
                        activeColor: AcadoraTheme.primary,
                        onChanged: (val) {
                          setState(() => _columns[k] = val ?? false);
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
