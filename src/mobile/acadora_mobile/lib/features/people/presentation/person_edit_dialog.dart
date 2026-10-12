import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../../core/jalali_utils.dart';
import '../application/person_directory_controller.dart';
import '../data/person_repository.dart';

class PersonEditDialog extends ConsumerStatefulWidget {
  const PersonEditDialog({super.key, required this.personId});

  final String personId;

  static Future<bool?> show(BuildContext context, String personId) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PersonEditDialog(personId: personId),
    );
  }

  @override
  ConsumerState<PersonEditDialog> createState() => _PersonEditDialogState();
}

class _PersonEditDialogState extends ConsumerState<PersonEditDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _mobile;
  late final TextEditingController _nationalCode;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _emergencyContact;

  DateTime? _selectedBirthDate;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _firstName = TextEditingController();
    _lastName = TextEditingController();
    _mobile = TextEditingController();
    _nationalCode = TextEditingController();
    _email = TextEditingController();
    _address = TextEditingController();
    _emergencyContact = TextEditingController();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _mobile.dispose();
    _nationalCode.dispose();
    _email.dispose();
    _address.dispose();
    _emergencyContact.dispose();
    super.dispose();
  }

  void _initFields(PersonDetail detail) {
    if (_initialized) return;
    _initialized = true;
    _firstName.text = detail.firstName;
    _lastName.text = detail.lastName;
    _mobile.text = detail.mobile ?? '';
    _nationalCode.text = detail.nationalCode ?? '';
    _email.text = detail.email ?? '';
    _address.text = detail.address ?? '';
    _emergencyContact.text = detail.emergencyContact ?? '';
    if (detail.birthDateUtc != null) {
      _selectedBirthDate = DateTime.tryParse(detail.birthDateUtc!);
    }
  }

  Future<void> _pickBirthDate() async {
    final initialStr = _selectedBirthDate != null
        ? '${Jalali.fromDateTime(_selectedBirthDate!).year}/${Jalali.fromDateTime(_selectedBirthDate!).month.toString().padLeft(2, '0')}/${Jalali.fromDateTime(_selectedBirthDate!).day.toString().padLeft(2, '0')}'
        : null;
    final picked = await JalaliUtils.showJalaliDatePicker(
      context,
      initialDate: initialStr,
      minYear: 1320,
      maxYear: Jalali.now().year,
    );
    if (picked == null) return;
    final parts = JalaliUtils.toEnglishDigits(picked).split('/').map(int.tryParse).toList();
    if (parts.length == 3 && parts.every((p) => p != null)) {
      final g = Jalali(parts[0]!, parts[1]!, parts[2]!).toDateTime();
      setState(() {
        _selectedBirthDate = DateTime.utc(g.year, g.month, g.day);
      });
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;

    final controller = ref.read(personDetailControllerProvider(widget.personId).notifier);
    final command = UpdatePersonCommand(
      firstName: _firstName.text,
      lastName: _lastName.text,
      mobile: _mobile.text,
      nationalCode: _nationalCode.text,
      birthDateUtc: _selectedBirthDate,
      email: _email.text,
      address: _address.text,
      emergencyContact: _emergencyContact.text,
    );

    final ok = await controller.update(command);
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اطلاعات هویتی شخص با موفقیت در سرور ذخیره شد'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      final err = ref.read(personDetailControllerProvider(widget.personId)).saveError;
      final msg = err?.message ?? 'خطا در ثبت ویرایش در سرور';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(personDetailControllerProvider(widget.personId));
    final detail = state.detail;

    if (detail != null) {
      _initFields(detail);
    }

    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.edit_note, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'ویرایش مشخصات فردی (Person)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: state.loading && detail == null
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (detail != null && detail.studentNumber != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Chip(
                              avatar: const Icon(Icons.school, size: 16),
                              label: Text('شماره هنرجویی: ${detail.studentNumber}'),
                              backgroundColor: theme.colorScheme.primaryContainer,
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _firstName,
                              decoration: const InputDecoration(
                                labelText: 'نام *',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'نام الزامی است' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _lastName,
                              decoration: const InputDecoration(
                                labelText: 'نام خانوادگی *',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'نام خانوادگی الزامی است' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _mobile,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'شماره همراه',
                                hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                                prefixIcon: Icon(Icons.phone_iphone_outlined),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return null;
                                return JalaliUtils.validateIranianMobile(v, isRequired: false);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _nationalCode,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'کد ملی',
                                hintText: '۱۰ رقم',
                                prefixIcon: Icon(Icons.credit_card_outlined),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return null;
                                return JalaliUtils.validateIranianNationalCode(v, isRequired: false);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickBirthDate,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.colorScheme.outlineVariant),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.cake_outlined, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                _selectedBirthDate == null
                                    ? 'انتخاب تاریخ تولد (اختیاری)'
                                    : 'تاریخ تولد: ${JalaliUtils.formatJalali(_selectedBirthDate!)}',
                                style: TextStyle(
                                  fontWeight: _selectedBirthDate != null ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              const Spacer(),
                              if (_selectedBirthDate != null)
                                IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () => setState(() => _selectedBirthDate = null),
                                  tooltip: 'حذف تاریخ تولد',
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'ایمیل (اختیاری)',
                          prefixIcon: Icon(Icons.alternate_email_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emergencyContact,
                        decoration: const InputDecoration(
                          labelText: 'تماس اضطراری (نام و شماره)',
                          hintText: 'مثال: پدر ۰۹۱۲۱۱۱۱۱۱۱',
                          prefixIcon: Icon(Icons.contact_phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _address,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'آدرس سکونت (اختیاری)',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('انصراف'),
        ),
        FilledButton.icon(
          onPressed: state.saving ? null : _submit,
          icon: state.saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save),
          label: const Text('ذخیره تغییرات'),
        ),
      ],
    );
  }
}
