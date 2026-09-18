import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/branches_repository.dart';
import '../../application/branches_controller.dart';
import '../../../../core/jalali_utils.dart';

class CreateEditBranchDialog extends ConsumerStatefulWidget {
  final BranchModel? branchToEdit;

  const CreateEditBranchDialog({
    super.key,
    this.branchToEdit,
  });

  @override
  ConsumerState<CreateEditBranchDialog> createState() =>
      _CreateEditBranchDialogState();
}

class _CreateEditBranchDialogState
    extends ConsumerState<CreateEditBranchDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _codeCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _phoneCtrl;
  late bool _isOnline;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final b = widget.branchToEdit;
    _nameCtrl = TextEditingController(text: b?.name ?? '');
    _codeCtrl = TextEditingController(text: b?.code ?? '');
    _addressCtrl = TextEditingController(text: b?.address ?? '');
    _phoneCtrl = TextEditingController(text: b?.phone ?? '');
    _isOnline = b?.isOnline ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.branchToEdit != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 520,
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
                      child: Icon(
                        isEditing
                            ? Icons.edit_location_alt
                            : Icons.add_business,
                        color: const Color(0xFF0D9488),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isEditing
                            ? 'ویرایش مشخصات شعبه'
                            : 'تعریف شعبه جدید آموزشگاه',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(height: 24),

                // نام شعبه
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'نام شعبه *',
                    hintText: 'مثال: شعبه مرکزی',
                    prefixIcon: const Icon(Icons.store_mall_directory_outlined,
                        size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'نام شعبه الزامی است'
                      : null,
                ),
                const SizedBox(height: 14),

                // کد شعبه (اختیاری)
                TextFormField(
                  controller: _codeCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'کد یکتای شعبه (اختیاری)',
                    hintText: 'مثال: BR-01',
                    prefixIcon: const Icon(Icons.confirmation_number_outlined,
                        size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 14),

                // نشانی شعبه
                TextFormField(
                  controller: _addressCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'نشانی دقیق شعبه *',
                    hintText: 'آدرس شعبه',
                    prefixIcon:
                        const Icon(Icons.location_on_outlined, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'نشانی شعبه الزامی است'
                      : null,
                ),
                const SizedBox(height: 14),

                // تلفن تماس
                TextFormField(
                  controller: _phoneCtrl,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    const IranDigitsOnlyFormatter(maxLength: 11),
                  ],
                  decoration: InputDecoration(
                    labelText: 'تلفن تماس شعبه *',
                    hintText: '۰۲۱۸۸۸۸۱۰۰۰',
                    prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => JalaliUtils.validateIranianLandline(v),
                ),
                const SizedBox(height: 14),

                // سوییچ آنلاین / فیزیکی
                Material(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: SwitchListTile(
                      value: _isOnline,
                      onChanged: (val) {
                        setState(() {
                          _isOnline = val;
                        });
                      },
                      title: const Text('شعبه آموزش مجازی و آنلاین',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: const Text(
                          'کلاس‌های این شعبه در بستر اتاق‌های آنلاین WebRTC تشکیل می‌شوند',
                          style: TextStyle(fontSize: 11, color: Colors.grey)),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Bottom buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed:
                          _isSubmitting ? null : () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _saveBranch,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(isEditing
                          ? 'ذخیره تغییرات شعبه'
                          : 'ثبت و تعریف شعبه جدید'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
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

  Future<void> _saveBranch() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    final controller = ref.read(branchesControllerProvider.notifier);
    final isEditing = widget.branchToEdit != null;

    if (isEditing) {
      final updated = widget.branchToEdit!.copyWith(
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().isNotEmpty
            ? _codeCtrl.text.trim()
            : widget.branchToEdit!.code,
        address: _addressCtrl.text.trim(),
        phone: JalaliUtils.toEnglishDigits(_phoneCtrl.text.trim()),
        isOnline: _isOnline,
      );
      final res = await controller.updateBranch(updated);
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        if (res.isSuccess) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('مشخصات شعبه با موفقیت به‌روزرسانی شد'),
              backgroundColor: Color(0xFF0D9488),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.error.message),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      final res = await controller.createBranch(
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().isNotEmpty ? _codeCtrl.text.trim() : null,
        address: _addressCtrl.text.trim(),
        phone: JalaliUtils.toEnglishDigits(_phoneCtrl.text.trim()),
        isOnline: _isOnline,
      );
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        if (res.isSuccess) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('شعبه جدید با موفقیت ایجاد گردید'),
              backgroundColor: Color(0xFF0D9488),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.error.message),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
