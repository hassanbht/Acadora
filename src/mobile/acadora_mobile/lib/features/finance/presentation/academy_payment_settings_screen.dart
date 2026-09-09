import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../application/academy_payment_settings_controller.dart';

final academyPaymentPreviewRevisionProvider = StateProvider.autoDispose<int>((ref) => 0);

class AcademyPaymentSettingsScreen extends ConsumerStatefulWidget {
  const AcademyPaymentSettingsScreen({super.key});

  @override
  ConsumerState<AcademyPaymentSettingsScreen> createState() =>
      _AcademyPaymentSettingsScreenState();
}

class _AcademyPaymentSettingsScreenState
    extends ConsumerState<AcademyPaymentSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _bankNameController;
  late TextEditingController _cardNumberController;
  late TextEditingController _holderNameController;
  late TextEditingController _shabaController;
  late TextEditingController _accountNumberController;
  late TextEditingController _academicYearController;
  late TextEditingController _depositNoteController;

  static const List<String> _popularBanks = [
    'بانک ملت',
    'بانک ملی',
    'بانک پاسارگاد',
    'بانک سامان',
    'بانک صادرات',
    'بانک تجارت',
    'بانک پارسیان',
    'بانک رسالت',
    'بانک شهر',
    'بانک سپه',
    'بانک سرمایه',
  ];

  @override
  void initState() {
    super.initState();
    final config = ref.read(academyPaymentSettingsProvider);
    _titleController = TextEditingController(text: config.institutionTitle);
    _bankNameController = TextEditingController(text: config.bankName);
    _cardNumberController = TextEditingController(text: config.cardNumber);
    _holderNameController = TextEditingController(text: config.accountHolderName);
    _shabaController = TextEditingController(text: config.shabaNumber);
    _accountNumberController = TextEditingController(text: config.accountNumber);
    _academicYearController = TextEditingController(text: config.academicYear);
    _depositNoteController = TextEditingController(text: config.depositNote);

    // Trigger setState on text changes to update the live card preview
    _titleController.addListener(_onTextChanged);
    _bankNameController.addListener(_onTextChanged);
    _cardNumberController.addListener(_onTextChanged);
    _holderNameController.addListener(_onTextChanged);
    _shabaController.addListener(_onTextChanged);
    _academicYearController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) ref.read(academyPaymentPreviewRevisionProvider.notifier).state++;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bankNameController.dispose();
    _cardNumberController.dispose();
    _holderNameController.dispose();
    _shabaController.dispose();
    _accountNumberController.dispose();
    _academicYearController.dispose();
    _depositNoteController.dispose();
    super.dispose();
  }

  void _saveSettings() {
    if (!_formKey.currentState!.validate()) return;

    ref.read(academyPaymentSettingsProvider.notifier).updateSettings(
          institutionTitle: _titleController.text,
          bankName: _bankNameController.text,
          cardNumber: _cardNumberController.text,
          accountHolderName: _holderNameController.text,
          shabaNumber: _shabaController.text,
          accountNumber: _accountNumberController.text,
          academicYear: _academicYearController.text,
          depositNote: _depositNoteController.text,
        );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 8),
            Text('اطلاعات کارت واریز آموزشگاه با موفقیت ذخیره شد'),
          ],
        ),
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _resetDefaults() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('بازنشانی به تنظیمات پیش‌فرض'),
        content: const Text(
            'آیا مایلید اطلاعات حساب و کارت به مشخصات اولیه بازگردانده شود؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(academyPaymentSettingsProvider.notifier).resetToDefaults();
              final def = ref.read(academyPaymentSettingsProvider);
              _titleController.text = def.institutionTitle;
              _bankNameController.text = def.bankName;
              _cardNumberController.text = def.cardNumber;
              _holderNameController.text = def.accountHolderName;
              _shabaController.text = def.shabaNumber;
              _accountNumberController.text = def.accountNumber;
              _academicYearController.text = def.academicYear;
              _depositNoteController.text = def.depositNote;
              ref.read(academyPaymentPreviewRevisionProvider.notifier).state++;
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('بازنشانی', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String _formatCardInput(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
    if (digits.length <= 4) return digits;
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' - ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(academyPaymentPreviewRevisionProvider);
    final theme = Theme.of(context);
    final displayedCard = _formatCardInput(_cardNumberController.text);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تنظیمات کارت و حساب بانکی آموزشگاه',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('تعریف شماره کارت و شبای واریز برای ثبت‌نام و فیش‌ها',
                style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بازنشانی پیش‌فرض',
            onPressed: _resetDefaults,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Live Bank Card Preview
            _buildLiveCardPreview(theme, displayedCard),
            const SizedBox(height: 24),

            // Form Fields Section Header
            Row(
              children: [
                Icon(Icons.edit_note, color: theme.colorScheme.primary, size: 22),
                const SizedBox(width: 8),
                const Text(
                  'مشخصات حساب و درگاه واریزی',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Institution Title
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'نام یا برند آموزشگاه *',
                hintText: 'مثال: آموزشگاه هنرهای تجسمی سیب',
                prefixIcon: const Icon(Icons.school_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'نام آموزشگاه الزامی است' : null,
            ),
            const SizedBox(height: 14),

            // Bank Name + Quick Chips
            TextFormField(
              controller: _bankNameController,
              decoration: InputDecoration(
                labelText: 'نام بانک صادرکننده *',
                hintText: 'مثال: بانک ملت',
                prefixIcon: const Icon(Icons.account_balance),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'نام بانک الزامی است' : null,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _popularBanks.map((bank) {
                final isSelected = _bankNameController.text.trim() == bank;
                return ChoiceChip(
                  label: Text(bank, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
                  selected: isSelected,
                  selectedColor: const Color(0xFF0D9488),
                  onSelected: (selected) {
                    if (selected) {
                      _bankNameController.text = bank;
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Card Number
            TextFormField(
              controller: _cardNumberController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹\s\-]')),
              ],
              decoration: InputDecoration(
                labelText: 'شماره کارت ۱۶ رقمی واریز *',
                hintText: '۶۳۹۶-۰۷۱۲-۳۳۴۳-۰۰۰۸',
                prefixIcon: const Icon(Icons.credit_card),
                helperText: 'شماره کارت را بدون خط تیره یا با خط تیره وارد کنید.',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9۰-۹]'), '');
                if (digits.length != 16) {
                  return 'شماره کارت باید دقیقاً ۱۶ رقم باشد';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Account Holder Name
            TextFormField(
              controller: _holderNameController,
              decoration: InputDecoration(
                labelText: 'نام و نام خانوادگی صاحب حساب *',
                hintText: 'مثال: ژیلا محمدی (مدیر آموزشگاه)',
                prefixIcon: const Icon(Icons.person_pin_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'نام صاحب حساب الزامی است' : null,
            ),
            const SizedBox(height: 14),

            // Shaba Number (IBAN)
            TextFormField(
              controller: _shabaController,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: InputDecoration(
                labelText: 'شماره شبا (IBAN) با پیشوند IR *',
                hintText: 'IR880120000000019284729101',
                prefixIcon: const Icon(Icons.numbers),
                helperText: 'جهت واریزهای بین‌بانکی ساتنا و پایا',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'شماره شبا الزامی است';
                final clean = v.trim().toUpperCase();
                if (!clean.startsWith('IR') || clean.length < 24) {
                  return 'شماره شبا نامعتبر است (باید با IR شروع شود)';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Account Number (Optional) & Academic Year
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _accountNumberController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'شماره حساب (اختیاری)',
                      hintText: '۱۹۲۸۴۷۲۹۱۰۱',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _academicYearController,
                    decoration: InputDecoration(
                      labelText: 'سال تحصیلی',
                      hintText: 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
                      prefixIcon: const Icon(Icons.calendar_today_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Deposit Note
            TextFormField(
              controller: _depositNoteController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'راهنما یا توضیحات واریز برای ثبت‌نام کننده',
                hintText:
                    'مثال: لطفاً پس از واریز کارت‌به‌کارت، شماره پیگیری یا عکس فیش را ثبت نمایید.',
                prefixIcon: const Icon(Icons.info_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 24),

            // Save Button
            ElevatedButton.icon(
              onPressed: _saveSettings,
              icon: const Icon(Icons.save_rounded, color: Colors.white),
              label: const Text(
                'ذخیره و اعمال در فرم‌های ثبت‌نام',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 2,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveCardPreview(ThemeData theme, String displayedCard) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF047857), Color(0xFF065F46)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF047857).withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Academy Title + Bank Name + Chip Icon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleController.text.isNotEmpty
                          ? _titleController.text
                          : 'آموزشگاه هنرهای تجسمی سیب',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _bankNameController.text.isNotEmpty
                          ? _bankNameController.text
                          : 'تنظیم نشده',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.nfc, color: Colors.amber, size: 26),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 16-Digit Card Number
          Center(
            child: Text(
              displayedCard.isNotEmpty
                  ? JalaliUtils.toPersianDigits(displayedCard)
                  : '۶۳۹۶ - ۰۷۱۲ - ۳۳۴۳ - ۰۰۰۸',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Vazirmatn',
                fontFamilyFallback: ['Vazirmatn', 'Tahoma', 'sans-serif'],
                fontWeight: FontWeight.bold,
                fontSize: 20,
                letterSpacing: 2.5,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Shaba Number
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.numbers, color: Colors.white70, size: 14),
                const SizedBox(width: 4),
                Text(
                  'شبا: ${_shabaController.text.isNotEmpty ? _shabaController.text : "IR880120000000019284729101"}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontFamily: 'Vazirmatn',
                    fontFamilyFallback: ['Vazirmatn', 'Tahoma', 'sans-serif'],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Footer: Account Holder + Academic Year
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'بنام: ${_holderNameController.text.isNotEmpty ? _holderNameController.text : "تنظیم نشده"}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold),
              ),
              Text(
                _academicYearController.text.isNotEmpty
                    ? _academicYearController.text
                    : 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.85), fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
