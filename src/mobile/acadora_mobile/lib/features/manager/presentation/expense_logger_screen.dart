import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';

final customExpenseCategoriesProvider =
    StateProvider.autoDispose<List<String>>((ref) => []);
final selectedExpenseCategoryProvider =
    StateProvider.autoDispose<String>((ref) => 'ملزومات هنری');
final expenseHasReceiptAttachmentProvider =
    StateProvider.autoDispose<bool>((ref) => false);

List<String> _getAllCategories(List<String> custom) {
  return {
    'ملزومات هنری',
    'تجهیزات و ابزار',
    'حقوق و دستمزد',
    'اجاره اتاق',
    'قبوض و نگهداری',
    'بازاریابی و تبلیغات',
    ...custom,
  }.toList();
}

class ExpenseLoggerScreen extends ConsumerStatefulWidget {
  const ExpenseLoggerScreen({super.key});

  @override
  ConsumerState<ExpenseLoggerScreen> createState() =>
      _ExpenseLoggerScreenState();
}

class _ExpenseLoggerScreenState extends ConsumerState<ExpenseLoggerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _showManageCategoriesDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final custom = ref.watch(customExpenseCategoriesProvider);
          final cats = _getAllCategories(custom);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.category_outlined, color: Color(0xFF0D9488)),
                SizedBox(width: 8),
                Text('مدیریت سرفصل‌های هزینه',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final newCat = await _promptName(
                            'تعریف سرفصل هزینه جدید',
                            'نام سرفصل هزینه را وارد کنید');
                        if (newCat != null && newCat.isNotEmpty) {
                          if (!cats.contains(newCat)) {
                            final list = List<String>.from(
                                ref.read(customExpenseCategoriesProvider));
                            list.add(newCat);
                            ref
                                .read(customExpenseCategoriesProvider.notifier)
                                .state = list;
                          }
                        }
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('تعریف سرفصل جدید'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      itemCount: cats.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final cat = cats[idx];
                        return ListTile(
                          dense: true,
                          title: Text(cat,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    size: 18, color: Colors.blueGrey),
                                onPressed: () async {
                                  final edited = await _promptName(
                                      'ویرایش سرفصل هزینه',
                                      'نام جدید سرفصل را وارد کنید',
                                      initialValue: cat);
                                  if (edited != null &&
                                      edited.isNotEmpty &&
                                      edited != cat) {
                                    final list = List<String>.from(ref
                                        .read(customExpenseCategoriesProvider));
                                    final index = list.indexOf(cat);
                                    if (index != -1) {
                                      list[index] = edited;
                                    } else {
                                      list.add(edited);
                                    }
                                    ref
                                        .read(customExpenseCategoriesProvider
                                            .notifier)
                                        .state = list;
                                    if (ref.read(
                                            selectedExpenseCategoryProvider) ==
                                        cat) {
                                      ref
                                          .read(selectedExpenseCategoryProvider
                                              .notifier)
                                          .state = edited;
                                    }
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: Colors.red),
                                onPressed: () {
                                  final list = List<String>.from(ref
                                      .read(customExpenseCategoriesProvider));
                                  list.remove(cat);
                                  ref
                                      .read(customExpenseCategoriesProvider
                                          .notifier)
                                      .state = list;
                                  final all = _getAllCategories(list);
                                  if (ref.read(
                                              selectedExpenseCategoryProvider) ==
                                          cat &&
                                      all.isNotEmpty) {
                                    ref
                                        .read(selectedExpenseCategoryProvider
                                            .notifier)
                                        .state = all.first;
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('بستن')),
            ],
          );
        },
      ),
    );
  }

  Future<String?> _promptName(String title, String hint,
      {String initialValue = ''}) async {
    final controller = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(managerControllerProvider);
    final customCats = ref.watch(customExpenseCategoriesProvider);
    final allCategories = _getAllCategories(customCats);
    var selectedCategory = ref.watch(selectedExpenseCategoryProvider);
    final hasReceiptAttachment = ref.watch(expenseHasReceiptAttachmentProvider);
    final categories = allCategories;

    if (!categories.contains(selectedCategory) && categories.isNotEmpty) {
      selectedCategory = categories.first;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت هزینه‌های آموزشگاه و فاکتورها'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'مدیریت سرفصل‌های هزینه',
            onPressed: () => _showManageCategoriesDialog(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Expense Registration Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'ثبت سند هزینه جدید',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Color(0xFF0D9488)),
                          ),
                          InkWell(
                            onTap: () => _showManageCategoriesDialog(),
                            child: const Text('مدیریت سرفصل‌ها',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF0D9488),
                                    fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      DropdownButtonFormField<String>(
                        value: categories.contains(selectedCategory)
                            ? selectedCategory
                            : null,
                        decoration: InputDecoration(
                          labelText: 'سرفصل هزینه *',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        items: [
                          ...categories.where((c) => c != '__ADD_NEW_EXPENSE_CAT__').map((c) =>
                              DropdownMenuItem(value: c, child: Text(c))),
                          const DropdownMenuItem(
                            value: '__ADD_NEW_EXPENSE_CAT__',
                            child: Text('+ تعریف سرفصل هزینه جدید...',
                                style: TextStyle(
                                    color: Color(0xFF0D9488),
                                    fontWeight: FontWeight.bold)),
                          ),
                        ],
                        onChanged: (val) async {
                          if (val == '__ADD_NEW_EXPENSE_CAT__') {
                            final newCat = await _promptName(
                                'تعریف سرفصل هزینه جدید',
                                'نام سرفصل هزینه جدید را وارد کنید');
                            if (newCat != null && newCat.isNotEmpty) {
                              final list = List<String>.from(
                                  ref.read(customExpenseCategoriesProvider));
                              if (!list.contains(newCat)) {
                                list.add(newCat);
                                ref
                                    .read(customExpenseCategoriesProvider
                                        .notifier)
                                    .state = list;
                              }
                              ref
                                  .read(
                                      selectedExpenseCategoryProvider.notifier)
                                  .state = newCat;
                            }
                          } else if (val != null) {
                            ref
                                .read(selectedExpenseCategoryProvider.notifier)
                                .state = val;
                          }
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ThousandsSeparatorInputFormatter()],
                        decoration: InputDecoration(
                          labelText: 'مبلغ هزینه (تومان) *',
                          hintText: 'مثال: ۵۰۰،۰۰۰',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'مبلغ الزامی است'
                            : null,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _descController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'شرح هزینه و نام فروشگاه/تامین‌کننده *',
                          hintText: 'توضیحات فاکتور و علت پرداخت...',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'شرح الزامی است'
                            : null,
                      ),

                      const SizedBox(height: 14),

                      // Receipt Attachment Simulator
                      InkWell(
                        onTap: () {
                          final newVal = !hasReceiptAttachment;
                          ref
                              .read(
                                  expenseHasReceiptAttachmentProvider.notifier)
                              .state = newVal;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(newVal
                                  ? 'تصویر فاکتور ضمیمه شد'
                                  : 'تصویر حذف شد'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: hasReceiptAttachment
                                ? Colors.green.shade50
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasReceiptAttachment
                                  ? Colors.green.shade400
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                hasReceiptAttachment
                                    ? Icons.check_circle
                                    : Icons.camera_alt_outlined,
                                size: 18,
                                color: hasReceiptAttachment
                                    ? Colors.green
                                    : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                hasReceiptAttachment
                                    ? 'عکس فاکتور ضمیمه است'
                                    : 'ضمیمه عکس فاکتور / رسید خرید',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: hasReceiptAttachment
                                      ? Colors.green.shade800
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (_formKey.currentState!.validate()) {
                              final amount =
                                  ThousandsSeparatorInputFormatter.toInt(
                                      _amountController.text);

                              final res = await ref
                                  .read(managerControllerProvider.notifier)
                                  .logExpense(
                                    category: selectedCategory,
                                    amountTomans: amount,
                                    description: _descController.text.trim(),
                                  );

                              if (res.isSuccess && mounted) {
                                _amountController.clear();
                                _descController.clear();
                                ref
                                    .read(expenseHasReceiptAttachmentProvider
                                        .notifier)
                                    .state = false;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF10B981),
                                    content: Text(
                                        'سند هزینه با موفقیت در سیستم ثبت گردید.'),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('ثبت و تایید سند هزینه'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D9488),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
            const Text('سوابق هزینه‌های ثبت‌شده اخیر',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            // Recent Expenses List
            if (state.expenses.isEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Center(
                  child: Text(
                    'هنوز هیچ سندی برای هزینه‌ها ثبت نشده است.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
              )
            else
              ...state.expenses.map(
                (exp) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2FE),
                      child: Icon(Icons.receipt_outlined,
                          color: Color(0xFF0284C7), size: 20),
                    ),
                    title: Text(exp.description,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('${exp.category} • ${exp.jalaliDate}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade600)),
                    trailing: Text(
                      '${JalaliUtils.toPersianDigits(_formatNumber(exp.amountTomans))} تومان',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.redAccent),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
