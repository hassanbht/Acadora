import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../../core/widgets/thousands_separator_input_formatter.dart';
import '../../core/network/api_endpoints.dart';

List<ExpenseItemModel> get _defaultExpenses => [
  ExpenseItemModel(
    id: 'exp-1',
    title: 'خرید کاغذ طراحی و رنگ اکریلیک',
    category: 'ملزومات و ابزار',
    amountTomans: 850000,
    expenseDate: DateTime.now().subtract(const Duration(days: 2)),
    description: 'فاکتور شماره ۱۲۴۵ از شهر کتاب',
  ),
  ExpenseItemModel(
    id: 'exp-2',
    title: 'تمدید اشتراک اینترنت پرسرعت و فیبر نوری',
    category: 'قبوض و انرژی',
    amountTomans: 420000,
    expenseDate: DateTime.now().subtract(const Duration(days: 5)),
  ),
  ExpenseItemModel(
    id: 'exp-3',
    title: 'تنخواه پذیرایی و چای اساتید',
    category: 'دستمزد و تنخواه',
    amountTomans: 280000,
    expenseDate: DateTime.now().subtract(const Duration(days: 7)),
  ),
];

final expenseListProvider = StateProvider.autoDispose<List<ExpenseItemModel>>((ref) => _defaultExpenses);
final expenseCategoryFilterProvider = StateProvider.autoDispose<String>((ref) => 'همه');
final expenseDialogCategoryProvider = StateProvider.autoDispose<String>((ref) => 'ملزومات و ابزار');

class ExpenseItemModel {
  final String id;
  final String title;
  final String category;
  final int amountTomans;
  final DateTime expenseDate;
  final String? description;
  final String? receiptAttachmentPath;

  ExpenseItemModel({
    required this.id,
    required this.title,
    required this.category,
    required this.amountTomans,
    required this.expenseDate,
    this.description,
    this.receiptAttachmentPath,
  });
}

class ExpenseManagementScreen extends ConsumerStatefulWidget {
  final List<ExpenseItemModel>? sampleExpenses;
  final int totalRevenueTomans;
  final Function(ExpenseItemModel expense)? onAddExpense;

  const ExpenseManagementScreen({
    super.key,
    this.sampleExpenses,
    this.totalRevenueTomans = 18500000,
    this.onAddExpense,
  });

  @override
  ConsumerState<ExpenseManagementScreen> createState() => _ExpenseManagementScreenState();
}

class _ExpenseManagementScreenState extends ConsumerState<ExpenseManagementScreen> {
  static const List<String> _categories = [
    'همه',
    'ملزومات و ابزار',
    'اجاره و مکان',
    'قبوض و انرژی',
    'دستمزد و تنخواه',
    'تبلیغات و مارکتینگ',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.sampleExpenses != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(expenseListProvider.notifier).state = widget.sampleExpenses!;
      });
    }
  }

  void _showReceiptDialog(String receiptUrl, {String? title}) {
    final fullUrl = ApiEndpoints.resolveUrl(receiptUrl);
    final isPdf = receiptUrl.toLowerCase().contains('.pdf');

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 550, maxHeight: 650),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.receipt_long, color: AcadoraTheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title ?? 'مشاهده تصویر فاکتور / رسید',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: Colors.grey.shade100,
                    child: isPdf
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.picture_as_pdf, size: 64, color: Colors.red),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'فایل فاکتور بصورت PDF پیوست شده است',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 10),
                                  SelectableText(
                                    fullUrl,
                                    style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : InteractiveViewer(
                            panEnabled: true,
                            boundaryMargin: const EdgeInsets.all(20),
                            minScale: 0.5,
                            maxScale: 4.0,
                            child: Center(
                              child: Image.network(
                                fullUrl,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value: loadingProgress.expectedTotalBytes != null
                                          ? loadingProgress.cumulativeBytesLoaded /
                                              loadingProgress.expectedTotalBytes!
                                          : null,
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) => Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.broken_image_outlined,
                                            size: 48, color: Colors.redAccent),
                                        const SizedBox(height: 8),
                                        const Text('خطا در بارگذاری تصویر فاکتور'),
                                        const SizedBox(height: 6),
                                        Text(
                                          fullUrl,
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AcadoraTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('بستن'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddExpenseDialog() {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    ref.read(expenseDialogCategoryProvider.notifier).state = 'ملزومات و ابزار';

    showDialog(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final category = ref.watch(expenseDialogCategoryProvider);

          return AlertDialog(
            title: const Text('ثبت سند هزینه جدید'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان هزینه (مثلاً خرید قلم نوری)')),
                  TextField(
                    controller: amountCtrl,
                    decoration: const InputDecoration(labelText: 'مبلغ (تومان)'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [ThousandsSeparatorInputFormatter()],
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final validCategories = _categories.where((c) => c != 'همه').toList();
                      final effectiveCategory = validCategories.contains(category) ? category : validCategories.first;

                      return DropdownButtonFormField<String>(
                        value: effectiveCategory,
                        decoration: const InputDecoration(labelText: 'دسته‌بندی هزینه'),
                        items: validCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            ref.read(expenseDialogCategoryProvider.notifier).state = val;
                          }
                        },
                      );
                    },
                  ),
                  TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'توضیحات و شماره فاکتور (اختیاری)')),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
              ElevatedButton(
                onPressed: () {
                  final amount = ThousandsSeparatorInputFormatter.toInt(amountCtrl.text);
                  if (titleCtrl.text.isNotEmpty && amount > 0) {
                    final newExp = ExpenseItemModel(
                      id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
                      title: titleCtrl.text.trim(),
                      category: category,
                      amountTomans: amount,
                      expenseDate: DateTime.now(),
                      description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                    );
                    final list = List<ExpenseItemModel>.from(ref.read(expenseListProvider));
                    list.insert(0, newExp);
                    ref.read(expenseListProvider.notifier).state = list;

                    widget.onAddExpense?.call(newExp);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('سند هزینه «${newExp.title}» با موفقیت ثبت شد.'),
                        backgroundColor: AcadoraTheme.successColor,
                      ),
                    );
                  }
                },
                child: const Text('ثبت هزینه'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenses = ref.watch(expenseListProvider);
    final selectedCategory = ref.watch(expenseCategoryFilterProvider);

    final filteredExpenses = selectedCategory == 'همه'
        ? expenses
        : expenses.where((e) => e.category == selectedCategory).toList();

    final totalExpenses = expenses.fold<int>(0, (sum, e) => sum + e.amountTomans);
    final netProfit = widget.totalRevenueTomans - totalExpenses;
    final profitMargin = widget.totalRevenueTomans > 0 ? ((netProfit / widget.totalRevenueTomans) * 100).round() : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت هزینه‌ها و تراز نقدینگی'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddExpenseDialog,
        backgroundColor: AcadoraTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('ثبت هزینه', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cashflow Overview Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withAlpha(50)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 8, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تراز مالی و سود خالص ماهانه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'حاشیه سود: ${JalaliUtils.toPersianDigits(profitMargin.toString())}٪',
                          style: const TextStyle(color: AcadoraTheme.successColor, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildCashflowColumn('درآمد کل فاکتورها', widget.totalRevenueTomans, AcadoraTheme.successColor),
                      Container(height: 36, width: 1, color: Colors.grey[300]),
                      _buildCashflowColumn('مجموع هزینه‌ها', totalExpenses, AcadoraTheme.errorColor),
                      Container(height: 36, width: 1, color: Colors.grey[300]),
                      _buildCashflowColumn('سود خالص', netProfit, AcadoraTheme.primary),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Category Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: FilterChip(
                      label: Text(cat),
                      selected: isSelected,
                      selectedColor: AcadoraTheme.primary.withAlpha(40),
                      onSelected: (val) {
                        if (val) {
                          ref.read(expenseCategoryFilterProvider.notifier).state = cat;
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            // Expenses List
            if (filteredExpenses.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Text('در این دسته‌بندی هنوز هزینه‌ای ثبت نشده است.'),
                ),
              )
            else
              ...filteredExpenses.map((exp) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AcadoraTheme.errorColor.withAlpha(25),
                      child: const Icon(Icons.receipt_long, color: AcadoraTheme.errorColor),
                    ),
                    title: Text(exp.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          'دسته‌بندی: ${exp.category} | تاریخ: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(exp.expenseDate))}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        if (exp.description != null) ...[
                          const SizedBox(height: 2),
                          Text(exp.description!, style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        ],
                        if (exp.receiptAttachmentPath != null && exp.receiptAttachmentPath!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _showReceiptDialog(exp.receiptAttachmentPath!, title: 'فاکتور: ${exp.title}'),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFBBF7D0)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.attachment, size: 13, color: Color(0xFF16A34A)),
                                  SizedBox(width: 4),
                                  Text(
                                    'مشاهده عکس فاکتور',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF15803D),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: Text(
                      '- ${JalaliUtils.formatPrice(exp.amountTomans, unit: 'تومان')}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.errorColor, fontSize: 13),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildCashflowColumn(String title, int amountTomans, Color color) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          JalaliUtils.formatPrice(amountTomans, unit: 'تومان'),
          style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13),
        ),
      ],
    );
  }
}
