import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../core/jalali_utils.dart';
import '../data/discounts_repository.dart';
import '../application/discounts_controller.dart';
import '../../../core/result.dart';
import '../../../l10n/app_localizations.dart';

AppLocalizations _l10n(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    lookupAppLocalizations(const Locale('fa'));

/// Phase 6: user-facing text for a failed server call (never a fake success).
String _failureText(BuildContext context, AppError error) {
  final l = _l10n(context);
  return error.code == 'feature.unavailable'
      ? l.common_feature_unavailable
      : l.common_not_saved_server;
}

void _showFailure(BuildContext context, AppError error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(_failureText(context, error)),
      backgroundColor: Colors.red.shade700,
    ),
  );
}

final discountSearchQueryProvider = StateProvider.autoDispose<String>((ref) => '');
final discountDialogTypeProvider = StateProvider.autoDispose<String>((ref) => 'percentage');
final discountDialogIsActiveProvider = StateProvider.autoDispose<bool>((ref) => true);

class DiscountManagementScreen extends ConsumerStatefulWidget {
  const DiscountManagementScreen({super.key});

  @override
  ConsumerState<DiscountManagementScreen> createState() =>
      _DiscountManagementScreenState();
}

class _DiscountManagementScreenState
    extends ConsumerState<DiscountManagementScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(discountsControllerProvider);
    final allDiscounts = state.discounts;
    final searchQuery = ref.watch(discountSearchQueryProvider);

    final filtered = allDiscounts.where((d) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase();
      return d.code.toLowerCase().contains(q) ||
          d.title.toLowerCase().contains(q) ||
          (d.description?.toLowerCase().contains(q) ?? false);
    }).toList();

    final activeCount = allDiscounts.where((d) => d.isActive).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت کدهای تخفیف و جشنواره‌ها'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'راهنمای تخفیف‌ها',
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateEditDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('تعریف کد تخفیف جدید'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: Column(
        children: [
          // 1. Stats Banner
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D9488).withOpacity(0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.local_offer, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'سامانه مدیریت جشنواره‌ها و تخفیف‌ها',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${JalaliUtils.toPersianDigits(allDiscounts.length.toString())} کد تخفیف تعریف‌شده • ${JalaliUtils.toPersianDigits(activeCount.toString())} مورد فعال',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2. Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (val) => ref.read(discountSearchQueryProvider.notifier).state = val.trim(),
              decoration: InputDecoration(
                hintText: 'جستجو با کد تخفیف، عنوان یا مناسبت...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Phase 6: a failed server read is visible instead of an empty/stale list posing as data.
          if (state.loadError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _l10n(context).error_server,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: () =>
                        ref.read(discountsRepositoryProvider).fetchDiscounts(),
                  ),
                ],
              ),
            ),

          // 3. Discount List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.discount_outlined,
                            size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'کد تخفیفی یافت نشد',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => _openCreateEditDialog(context),
                          icon: const Icon(Icons.add),
                          label: const Text('تعریف اولین کد تخفیف'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final discount = filtered[index];
                      return _buildDiscountCard(context, discount);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountCard(BuildContext context, DiscountCouponModel discount) {
    final isPercentage = discount.discountType == 'percentage';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: discount.isActive
              ? const Color(0xFF0D9488).withOpacity(0.3)
              : Colors.grey.shade200,
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Code Badge, Value Pill, and Active Switch
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: discount.isActive
                        ? const Color(0xFF0D9488).withOpacity(0.12)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: discount.isActive
                          ? const Color(0xFF0D9488).withOpacity(0.4)
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.confirmation_number_outlined,
                        size: 15,
                        color: discount.isActive
                            ? const Color(0xFF0F766E)
                            : Colors.grey,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        discount.code,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 1,
                          color: discount.isActive
                              ? const Color(0xFF0F766E)
                              : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Value Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPercentage
                        ? Colors.purple.shade50
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    discount.formattedValue,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: isPercentage
                          ? Colors.purple.shade800
                          : Colors.blue.shade800,
                    ),
                  ),
                ),

                const Spacer(),

                // Active / Inactive Switch
                Switch(
                  value: discount.isActive,
                  activeColor: const Color(0xFF0D9488),
                  onChanged: (_) async {
                    final res = await ref
                        .read(discountsControllerProvider.notifier)
                        .toggleStatus(discount.id);
                    if (res.isFailure && context.mounted) {
                      _showFailure(context, res.error);
                    }
                  },
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Title & Description
            Text(
              discount.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            if (discount.description != null && discount.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                discount.description!,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],

            const SizedBox(height: 8),

            // Metadata Row: Expiration & Max Ceiling
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (discount.expiresAtJalali != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today, size: 13, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'مهلت تا: ${discount.expiresAtJalali}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                if (discount.maxDiscountTomans != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_upward, size: 13, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'سقف: ${JalaliUtils.toPersianDigits(discount.maxDiscountTomans.toString())} تومان',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
              ],
            ),

            const Divider(height: 20),

            // Actions Row: Edit, Delete
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Phase 6: the backend has no coupon edit endpoint, so editing is disabled
                // instead of being applied only on this device.
                TextButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('ویرایش'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0D9488),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _confirmDelete(context, discount),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('حذف'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openCreateEditDialog(BuildContext context, {DiscountCouponModel? existing}) {
    showDialog(
      context: context,
      builder: (ctx) => _CreateEditDiscountDialog(existing: existing),
    );
  }

  void _confirmDelete(BuildContext context, DiscountCouponModel discount) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کد تخفیف'),
        content: Text('آیا از حذف کد تخفیف «${discount.code}» اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(discountsControllerProvider.notifier)
                  .deleteDiscount(discount.id);
              if (!context.mounted) return;
              if (res.isFailure) {
                _showFailure(context, res.error);
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('کد تخفیف با موفقیت حذف گردید')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('تایید حذف'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('راهنمای کدهای تخفیف'),
        content: const Text(
          'کدهای تعریف‌شده در این صفحه مستقیماً در فرم ثبت‌نام جامع و پرداخت شهریه توسط منشی یا سامانه پذیرش قابل اعمال هستند.\n\nمی‌توانید کدهای درصدی همراه با سقف حداکثر تخفیف یا کدهای با مبلغ ثابت ریالی/تومانی تعریف نمایید.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('متوجه شدم'),
          ),
        ],
      ),
    );
  }
}

class _CreateEditDiscountDialog extends ConsumerStatefulWidget {
  final DiscountCouponModel? existing;

  const _CreateEditDiscountDialog({this.existing});

  @override
  ConsumerState<_CreateEditDiscountDialog> createState() =>
      _CreateEditDiscountDialogState();
}

class _CreateEditDiscountDialogState
    extends ConsumerState<_CreateEditDiscountDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _codeCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _valueCtrl;
  late TextEditingController _maxDiscountCtrl;
  late TextEditingController _expiresAtCtrl;
  late TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _codeCtrl = TextEditingController(text: d?.code ?? '');
    _titleCtrl = TextEditingController(text: d?.title ?? '');
    _valueCtrl = TextEditingController(
      text: d != null ? d.value.toInt().toString() : '',
    );
    _maxDiscountCtrl = TextEditingController(
      text: d?.maxDiscountTomans?.toString() ?? '',
    );
    _expiresAtCtrl = TextEditingController(
      text: d?.expiresAtJalali ?? '',
    );
    _descCtrl = TextEditingController(text: d?.description ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(discountDialogTypeProvider.notifier).state = d?.discountType ?? 'percentage';
      ref.read(discountDialogIsActiveProvider.notifier).state = d?.isActive ?? true;
    });
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _titleCtrl.dispose();
    _valueCtrl.dispose();
    _maxDiscountCtrl.dispose();
    _expiresAtCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final discountType = ref.watch(discountDialogTypeProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 650),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0D9488),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_offer, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    isEditing ? 'ویرایش کد تخفیف' : 'تعریف کد تخفیف و جشنواره جدید',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // کد تخفیف و نوع
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _codeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                labelText: 'کد تخفیف (لاتین)',
                                hintText: 'مثال: NOROOZ1405',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'کد تخفیف الزامی است';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: const ['percentage', 'fixed'].contains(ref.watch(discountDialogTypeProvider))
                                  ? ref.watch(discountDialogTypeProvider)
                                  : 'percentage',
                              decoration: InputDecoration(
                                labelText: 'نوع تخفیف',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'percentage',
                                  child: Text('درصدی (٪)', style: TextStyle(fontSize: 12)),
                                ),
                                DropdownMenuItem(
                                  value: 'fixed',
                                  child: Text('مبلغ ثابت (تومان)', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  ref.read(discountDialogTypeProvider.notifier).state = val;
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // عنوان یا مناسبت
                      TextFormField(
                        controller: _titleCtrl,
                        decoration: InputDecoration(
                          labelText: 'عنوان مناسبت یا طرح تخفیف',
                          hintText: 'مثال: جشنواره عیدانه نوروز، تخفیف خواهر/برادری',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'عنوان تخفیف الزامی است';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // مقدار تخفیف و سقف حداکثر
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _valueCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: discountType == 'percentage'
                                    ? 'درصد تخفیف (از ۱۰۰)'
                                    : 'مبلغ تخفیف (تومان)',
                                hintText: discountType == 'percentage' ? 'مثال: ۲۰' : 'مثال: ۳۰۰۰۰۰',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'مقدار الزامی است';
                                }
                                final num = double.tryParse(val.trim());
                                if (num == null || num <= 0) {
                                  return 'مقدار باید بزرگتر از صفر باشد';
                                }
                                if (discountType == 'percentage' && num > 100) {
                                  return 'درصد نمی‌تواند بیش از ۱۰۰ باشد';
                                }
                                return null;
                              },
                            ),
                          ),
                          if (discountType == 'percentage') ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _maxDiscountCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'سقف تخفیف (تومان - اختیاری)',
                                  hintText: 'مثال: ۱۰۰۰۰۰۰',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),

                      // مهلت انقضا (جلالی) — انتخاب از تقویم
                      _JalaliDateField(
                        controller: _expiresAtCtrl,
                        label: 'تاریخ انقضا (شمسی - اختیاری)',
                        hint: 'انتخاب تاریخ از تقویم',
                      ),
                      const SizedBox(height: 14),

                      // توضیحات
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'توضیحات و شرایط استفاده (اختیاری)',
                          hintText: 'شرایط اعمال این کد تخفیف را بنویسید...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // سوییچ فعال بودن
                      SwitchListTile(
                        value: ref.watch(discountDialogIsActiveProvider),
                        activeColor: const Color(0xFF0D9488),
                        onChanged: (val) => ref.read(discountDialogIsActiveProvider.notifier).state = val,
                        title: const Text('کد تخفیف هم‌اکنون فعال باشد',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        subtitle: const Text('در صورت غیرفعال بودن، در ثبت‌نام اعمال نمی‌شود',
                            style: TextStyle(fontSize: 11, color: Colors.grey)),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('انصراف'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(isEditing ? 'ذخیره تغییرات' : 'ایجاد و ثبت کد تخفیف'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    final controller = ref.read(discountsControllerProvider.notifier);
    final value = double.tryParse(_valueCtrl.text.trim()) ?? 0.0;
    final maxDiscount = int.tryParse(_maxDiscountCtrl.text.trim());

    final discountType = ref.read(discountDialogTypeProvider);
    final isActive = ref.read(discountDialogIsActiveProvider);

    setState(() => _saving = true);
    final Result<DiscountCouponModel> res;
    if (widget.existing != null) {
      final updated = widget.existing!.copyWith(
        code: _codeCtrl.text.trim().toUpperCase(),
        title: _titleCtrl.text.trim(),
        discountType: discountType,
        value: value,
        maxDiscountTomans: maxDiscount,
        expiresAtJalali: _expiresAtCtrl.text.trim().isEmpty
            ? null
            : _expiresAtCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        isActive: isActive,
      );
      res = await controller.updateDiscount(updated);
    } else {
      res = await controller.addDiscount(
        code: _codeCtrl.text.trim().toUpperCase(),
        title: _titleCtrl.text.trim(),
        discountType: discountType,
        value: value,
        maxDiscountTomans: maxDiscount,
        expiresAtJalali: _expiresAtCtrl.text.trim().isEmpty
            ? null
            : _expiresAtCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        isActive: isActive,
      );
    }
    if (!mounted) return;
    setState(() => _saving = false);

    // Phase 6: success is shown only after the server accepted the coupon.
    if (res.isFailure) {
      _showFailure(context, res.error);
      return;
    }

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.existing != null
            ? 'کد تخفیف با موفقیت ویرایش شد'
            : 'کد تخفیف جدید با موفقیت ایجاد شد'),
        backgroundColor: const Color(0xFF0D9488),
      ),
    );
  }
}

/// یک فیلد read-only که با کلیک، تقویم شمسی داخلی را باز می‌کند.
class _JalaliDateField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;

  const _JalaliDateField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  Future<void> _pickDate(BuildContext context) async {
    final picked = await JalaliUtils.showJalaliDatePicker(
      context,
      initialDate: controller.text.isNotEmpty ? controller.text : null,
      minYear: Jalali.now().year,
      maxYear: Jalali.now().year + 5,
    );
    if (picked != null) {
      controller.text = picked;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final hasDate = controller.text.isNotEmpty;
        return TextFormField(
          controller: controller,
          readOnly: true,
          onTap: () => _pickDate(context),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            prefixIcon: const Icon(Icons.calendar_today, size: 18),
            suffixIcon: hasDate
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => controller.clear(),
                    child: const Icon(Icons.clear, size: 18),
                  )
                : const Icon(Icons.arrow_drop_down, size: 22, color: Colors.grey),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      },
    );
  }
}
