import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ExpenseItemModel {
  final String id;
  final String title;
  final String category;
  final int amountTomans;
  final DateTime expenseDate;
  final String? description;

  ExpenseItemModel({
    required this.id,
    required this.title,
    required this.category,
    required this.amountTomans,
    required this.expenseDate,
    this.description,
  });
}

class ExpenseManagementScreen extends StatefulWidget {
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
  State<ExpenseManagementScreen> createState() => _ExpenseManagementScreenState();
}

class _ExpenseManagementScreenState extends State<ExpenseManagementScreen> {
  late List<ExpenseItemModel> _expenses;
  String _selectedCategory = 'همه';

  final List<String> _categories = [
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
    _expenses = widget.sampleExpenses ?? [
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
  }

  void _showAddExpenseDialog() {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = 'ملزومات و ابزار';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('ثبت سند هزینه جدید'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان هزینه (مثلاً خرید قلم نوری)')),
                TextField(controller: amountCtrl, decoration: const InputDecoration(labelText: 'مبلغ (تومان)'), keyboardType: TextInputType.number),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'دسته‌بندی هزینه'),
                  items: _categories.where((c) => c != 'همه').map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => category = val);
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
                final amount = int.tryParse(amountCtrl.text) ?? 0;
                if (titleCtrl.text.isNotEmpty && amount > 0) {
                  final newExp = ExpenseItemModel(
                    id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
                    title: titleCtrl.text.trim(),
                    category: category,
                    amountTomans: amount,
                    expenseDate: DateTime.now(),
                    description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                  );
                  setState(() => _expenses.insert(0, newExp));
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredExpenses = _selectedCategory == 'همه'
        ? _expenses
        : _expenses.where((e) => e.category == _selectedCategory).toList();

    final totalExpenses = _expenses.fold<int>(0, (sum, e) => sum + e.amountTomans);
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
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: FilterChip(
                      label: Text(cat),
                      selected: isSelected,
                      selectedColor: AcadoraTheme.primary.withAlpha(40),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCategory = cat);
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
                  padding: EdgeInsets.all(32),
                  child: Text('هیچ سند هزینه‌ای در این دسته‌بندی یافت نشد.'),
                ),
              )
            else
              ...filteredExpenses.map((exp) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AcadoraTheme.errorColor,
                      child: Icon(Icons.arrow_downward, color: Colors.white, size: 18),
                    ),
                    title: Text(exp.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(
                      '${exp.category} | ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(exp.expenseDate))}${exp.description != null ? " - ${exp.description}" : ""}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Text(
                      '- ${JalaliUtils.toPersianDigits(exp.amountTomans.toString())} ت',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.errorColor, fontSize: 13),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 60), // FAB spacing
          ],
        ),
      ),
    );
  }

  Widget _buildCashflowColumn(String title, int amountTomans, Color color) {
    return Column(
      children: [
        Text(title, style: TextStyle(fontSize: 10, color: Colors.grey[700])),
        const SizedBox(height: 4),
        Text(
          '${JalaliUtils.toPersianDigits(amountTomans.toString())} ت',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
        ),
      ],
    );
  }
}
