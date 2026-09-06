import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import '../../data/equipment_repository.dart';

final quickLoanBorrowerTypeProvider = StateProvider.autoDispose<String>((ref) => 'هنرجو');

class QuickLoanDialog extends ConsumerStatefulWidget {
  final AssetModel asset;
  final Function({
    required String borrowerName,
    required String borrowerType,
    required String dueDateJalali,
    String? depositNotes,
  }) onSubmit;

  const QuickLoanDialog({
    super.key,
    required this.asset,
    required this.onSubmit,
  });

  @override
  ConsumerState<QuickLoanDialog> createState() => _QuickLoanDialogState();
}

class _QuickLoanDialogState extends ConsumerState<QuickLoanDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dueDateController = TextEditingController(text: '۱۴۰۳/۰۶/۲۵');
  final _depositController =
      TextEditingController(text: 'کارت ملی / سفته امانت');
  

  @override
  void dispose() {
    _nameController.dispose();
    _dueDateController.dispose();
    _depositController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final borrowerType = ref.watch(quickLoanBorrowerTypeProvider);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.handshake_outlined,
                          color: Color(0xFF0D9488), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ثبت امانت کالا و تجهیزات',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14)),
                          Text(widget.asset.assetName,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700)),
                        ],
                      ),
                    ),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close)),
                  ],
                ),

                const Divider(height: 20),

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'نام و نام‌خانوادگی تحویل‌گیرنده *',
                    hintText: '',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'نام الزامی است' : null,
                ),

                const SizedBox(height: 10),

                DropdownButtonFormField<String>(
                  value: borrowerType,
                  decoration: InputDecoration(
                    labelText: 'سمت تحویل‌گیرنده',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'هنرجو', child: Text('هنرجوی آموزشگاه')),
                    DropdownMenuItem(
                        value: 'استاد', child: Text('استاد / مربی کارگاه')),
                  ],
                  onChanged: (val) {
                    if (val != null) ref.read(quickLoanBorrowerTypeProvider.notifier).state = val;
                  },
                ),

                const SizedBox(height: 10),

                TextFormField(
                  controller: _dueDateController,
                  decoration: InputDecoration(
                    labelText: 'تاریخ سررسید بازگشت (جلالی) *',
                    hintText: '۱۴۰۳/۰۶/۲۵',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'تاریخ بازگشت الزامی است'
                      : null,
                ),

                const SizedBox(height: 10),

                TextFormField(
                  controller: _depositController,
                  decoration: InputDecoration(
                    labelText: 'توضیحات ضمانت / ودیعه امانت',
                    hintText: 'رسید کارت، چک یا سفته ضمانت...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        if (_formKey.currentState!.validate()) {
                          widget.onSubmit(
                            borrowerName: _nameController.text.trim(),
                            borrowerType: ref.read(quickLoanBorrowerTypeProvider),
                            dueDateJalali: _dueDateController.text.trim(),
                            depositNotes: _depositController.text.trim(),
                          );
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('ثبت و صدور رسید امانت',
                          style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
