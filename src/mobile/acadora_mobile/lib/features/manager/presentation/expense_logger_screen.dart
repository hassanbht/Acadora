import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import '../../../../core/jalali_utils.dart';

class ExpenseLoggerScreen extends ConsumerStatefulWidget {
  const ExpenseLoggerScreen({super.key});

  @override
  ConsumerState<ExpenseLoggerScreen> createState() => _ExpenseLoggerScreenState();
}

class _ExpenseLoggerScreenState extends ConsumerState<ExpenseLoggerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();
  String _selectedCategory = 'ملزومات هنری';
  bool _hasReceiptAttachment = false;

  final List<String> _categories = [
    'ملزومات هنری',
    'تجهیزات و ابزار',
    'حقوق و دستمزد',
    'اجاره آتلیه',
    'قبوض و نگهداری',
    'بازاریابی و تبلیغات',
  ];

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(managerControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت هزینه‌های آموزشگاه و فاکتورها'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Expense Registration Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ثبت سند هزینه جدید',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0D9488)),
                      ),
                      const SizedBox(height: 14),

                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        decoration: InputDecoration(
                          labelText: 'سرفصل هزینه',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedCategory = val);
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'مبلغ هزینه (تومان) *',
                          hintText: 'مثال: ۵۰۰،۰۰۰',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'مبلغ الزامی است' : null,
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _descController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'شرح هزینه و نام فروشگاه/تامین‌کننده *',
                          hintText: 'توضیحات فاکتور و علت پرداخت...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'شرح الزامی است' : null,
                      ),

                      const SizedBox(height: 14),

                      // Receipt Attachment Simulator
                      InkWell(
                        onTap: () {
                          setState(() => _hasReceiptAttachment = !_hasReceiptAttachment);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_hasReceiptAttachment ? 'تصویر فاکتور ضمیمه شد' : 'تصویر حذف شد'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: _hasReceiptAttachment ? Colors.green.shade50 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _hasReceiptAttachment ? Colors.green.shade400 : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _hasReceiptAttachment ? Icons.check_circle : Icons.camera_alt_outlined,
                                size: 18,
                                color: _hasReceiptAttachment ? Colors.green : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _hasReceiptAttachment ? 'عکس فاکتور ضمیمه است' : 'ضمیمه عکس فاکتور / رسید خرید',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _hasReceiptAttachment ? Colors.green.shade800 : Colors.grey.shade700,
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
                              final raw = _amountController.text.replaceAll('،', '').replaceAll(',', '').trim();
                              final amount = int.tryParse(raw) ?? 0;

                              final res = await ref.read(managerControllerProvider.notifier).logExpense(
                                    category: _selectedCategory,
                                    amountTomans: amount,
                                    description: _descController.text.trim(),
                                  );

                              if (res.isSuccess && mounted) {
                                _amountController.clear();
                                _descController.clear();
                                setState(() => _hasReceiptAttachment = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF10B981),
                                    content: Text('سند هزینه با موفقیت در سیستم ثبت گردید.'),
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),
            const Text('سوابق هزینه‌های ثبت‌شده اخیر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            // Recent Expenses List
            ...state.expenses.map(
              (exp) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE0F2FE),
                    child: Icon(Icons.receipt_outlined, color: Color(0xFF0284C7), size: 20),
                  ),
                  title: Text(exp.description, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text('${exp.category} • ${exp.jalaliDate}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  trailing: Text(
                    '${JalaliUtils.toPersianDigits(_formatNumber(exp.amountTomans))} تومان',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.redAccent),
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
