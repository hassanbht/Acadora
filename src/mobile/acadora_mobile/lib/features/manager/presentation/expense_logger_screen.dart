import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';
import '../../../../core/network/file_storage_repository.dart';
import '../../../../core/network/api_endpoints.dart';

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

  PlatformFile? _pickedFile;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _uploadedReceiptUrl;
  String? _uploadError;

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

  Future<void> _pickAndUploadReceipt() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      if (file.bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('خطا در خواندن بایت‌های فایل انتخاب شده')),
          );
        }
        return;
      }

      setState(() {
        _pickedFile = file;
        _isUploading = true;
        _uploadProgress = 0.05;
        _uploadError = null;
      });

      final storageRepo = ref.read(fileStorageRepositoryProvider);
      final uploadRes = await storageRepo.uploadBytes(
        bytes: file.bytes!,
        fileName: file.name,
        category: 'receipts',
        onProgress: (sent, total) {
          if (total > 0 && mounted) {
            setState(() {
              _uploadProgress = sent / total;
            });
          }
        },
      );

      if (!mounted) return;

      if (uploadRes.isSuccess) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 1.0;
          _uploadedReceiptUrl = uploadRes.value.downloadUrl;
        });
        ref.read(expenseHasReceiptAttachmentProvider.notifier).state = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF10B981),
            content: Text('تصویر فاکتور با موفقیت در سرور آپلود شد'),
          ),
        );
      } else {
        setState(() {
          _isUploading = false;
          _uploadError = uploadRes.error.message;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(_uploadError!),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadError = 'خطا در پردازش فایل: $e';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text('خطا: $e'),
          ),
        );
      }
    }
  }

  void _removeReceipt() {
    setState(() {
      _pickedFile = null;
      _uploadedReceiptUrl = null;
      _uploadProgress = 0.0;
      _uploadError = null;
    });
    ref.read(expenseHasReceiptAttachmentProvider.notifier).state = false;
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
                        const Icon(Icons.receipt_long,
                            color: Color(0xFF0D9488)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title ?? 'مشاهده تصویر فاکتور / رسید',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.bold),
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
                                  const Icon(Icons.picture_as_pdf,
                                      size: 64, color: Colors.red),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'فایل فاکتور بصورت PDF پیوست شده است',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 10),
                                  SelectableText(
                                    fullUrl,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.blue.shade700),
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
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value: loadingProgress
                                                  .expectedTotalBytes !=
                                              null
                                          ? loadingProgress
                                                  .cumulativeBytesLoaded /
                                              loadingProgress
                                                  .expectedTotalBytes!
                                          : null,
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) =>
                                    Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                            Icons.broken_image_outlined,
                                            size: 48,
                                            color: Colors.redAccent),
                                        const SizedBox(height: 8),
                                        const Text(
                                            'خطا در بارگذاری تصویر فاکتور'),
                                        const SizedBox(height: 6),
                                        Text(
                                          fullUrl,
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey),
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
                    backgroundColor: const Color(0xFF0D9488),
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

                      // Real Receipt File Upload Section
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _uploadedReceiptUrl != null
                              ? const Color(0xFFF0FDF4)
                              : (_isUploading
                                  ? const Color(0xFFF0FDF9)
                                  : Colors.grey.shade50),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _uploadedReceiptUrl != null
                                ? const Color(0xFF86EFAC)
                                : (_isUploading
                                    ? const Color(0xFF0D9488)
                                    : Colors.grey.shade300),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isUploading) ...[
                              Row(
                                children: [
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          Color(0xFF0D9488)),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'در حال آپلود فاکتور به سرور... (${(_uploadProgress * 100).toInt()}٪)',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D9488),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: _uploadProgress,
                                  backgroundColor: Colors.teal.shade50,
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                      Color(0xFF0D9488)),
                                  minHeight: 6,
                                ),
                              ),
                            ] else if (_uploadedReceiptUrl != null) ...[
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check,
                                      size: 16,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'عکس فاکتور با موفقیت ضمیمه شد',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF15803D),
                                          ),
                                        ),
                                        if (_pickedFile != null)
                                          Text(
                                            _pickedFile!.name,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF0D9488),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => _showReceiptDialog(
                                      _uploadedReceiptUrl!,
                                      title: 'فاکتور ضمیمه‌شده',
                                    ),
                                    icon: const Icon(Icons.visibility_outlined,
                                        size: 16),
                                    label: const Text('پیش‌نمایش',
                                        style: TextStyle(fontSize: 12)),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: Colors.red),
                                    tooltip: 'حذف تصویر ضمیمه',
                                    onPressed: _removeReceipt,
                                  ),
                                ],
                              ),
                            ] else ...[
                              InkWell(
                                onTap: _pickAndUploadReceipt,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFCCFBF1),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.cloud_upload_outlined,
                                          color: Color(0xFF0D9488),
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'ضمیمه عکس فاکتور / رسید خرید',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF0F766E),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'فرمت‌های مجاز: PNG, JPG, WEBP, PDF (ذخیره مستقیم در سرور)',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        color: Color(0xFF0D9488),
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            if (_uploadError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _uploadError!,
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.red),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isUploading
                              ? null
                              : () async {
                                  if (_formKey.currentState!.validate()) {
                                    final amount =
                                        ThousandsSeparatorInputFormatter.toInt(
                                            _amountController.text);

                                    final res = await ref
                                        .read(
                                            managerControllerProvider.notifier)
                                        .logExpense(
                                          category: selectedCategory,
                                          amountTomans: amount,
                                          description:
                                              _descController.text.trim(),
                                          receiptAttachmentPath:
                                              _uploadedReceiptUrl,
                                        );

                                    if (res.isSuccess && mounted) {
                                      _amountController.clear();
                                      _descController.clear();
                                      _removeReceipt();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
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
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${exp.category} • ${exp.jalaliDate}',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600)),
                        if (exp.receiptAttachmentPath != null &&
                            exp.receiptAttachmentPath!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _showReceiptDialog(
                              exp.receiptAttachmentPath!,
                              title: 'فاکتور: ${exp.description}',
                            ),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(6),
                                border:
                                    Border.all(color: const Color(0xFFBBF7D0)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.attachment,
                                      size: 13, color: Color(0xFF16A34A)),
                                  SizedBox(width: 4),
                                  Text(
                                    'مشاهده فاکتور ضمیمه',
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
