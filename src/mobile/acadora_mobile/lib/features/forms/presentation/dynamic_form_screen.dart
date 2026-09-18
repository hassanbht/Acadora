import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/forms_controller.dart';
import '../data/forms_repository.dart';
import 'widgets/signature_pad_canvas.dart';
import 'forms_inbox_screen.dart';
import 'registration_form_settings_screen.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/jalali_utils.dart';

class DynamicFormScreen extends ConsumerStatefulWidget {
  const DynamicFormScreen({super.key});

  @override
  ConsumerState<DynamicFormScreen> createState() => _DynamicFormScreenState();
}

class _DynamicFormScreenState extends ConsumerState<DynamicFormScreen> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(formsControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final canManageForms = authState.isAdmin ||
        authState.activeExperience == 'staff' ||
        authState.activeExperience == 'manager' ||
        (user?.capabilities.contains('academy.manage') ?? false) ||
        (user?.capabilities.contains('forms.manage') ?? false) ||
        user?.role == 'staff' ||
        user?.role == 'manager' ||
        user?.role == 'owner';
    final theme = Theme.of(context);
    final selectedTemplate = state.selectedTemplate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('فرم‌ها و رضایت‌نامه‌های دیجیتال'),
        actions: [
          if (canManageForms) ...[
            IconButton(
              icon: const Icon(Icons.tune),
              tooltip: 'تنظیم فیلدهای فرم ثبت‌نام',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const RegistrationFormSettingsScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.inbox_outlined),
              tooltip: 'کارتابل فرم‌های ارسال‌شده',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const FormsInboxScreen()),
                );
              },
            ),
          ],
        ],
      ),
      body: state.templates.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Template Selector Carousel
                const Text('انتخاب نوع فرم:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.templates.map((tpl) {
                      final isSelected = selectedTemplate?.templateId == tpl.templateId;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(tpl.title),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              ref.read(formsControllerProvider.notifier).selectTemplate(tpl.templateId);
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 16),

                if (selectedTemplate != null) ...[
                  // Template Header Info
                  Card(
                    color: const Color(0xFF0D9488).withOpacity(0.08),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.description, color: Color(0xFF0D9488), size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  selectedTemplate.title,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            selectedTemplate.description,
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Dynamic Form Body
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...selectedTemplate.fields.map((field) => _buildFieldWidget(field, state)),
                        const SizedBox(height: 24),

                        // Submission Result Alert
                        if (state.isSubmissionSuccess && state.lastGeneratedHash != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.green.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.verified, color: Colors.green, size: 20),
                                    const SizedBox(width: 8),
                                    const Text('فرم با امضای دیجیتال پلمپ و ثبت شد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.green)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'کد هش اصالت SHA-256: ${state.lastGeneratedHash}',
                                  style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: Colors.green.shade900),
                                ),
                              ],
                            ),
                          ),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: state.isSubmitting
                                ? null
                                : () async {
                                    if (_formKey.currentState?.validate() == false) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          backgroundColor: Colors.red,
                                          content: Text('لطفاً خطاهای موجود در فرم را برطرف نمایید.'),
                                        ),
                                      );
                                      return;
                                    }

                                    final res = await ref.read(formsControllerProvider.notifier).submitCurrentForm(
                                          submitterName: user?.fullName ?? '',
                                        );
                                    if (res.isSuccess && mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          backgroundColor: Color(0xFF10B981),
                                          content: Text('فرم دیجیتال با موفقیت ارسال شد و در کارتابل قرار گرفت.'),
                                        ),
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.send, size: 18),
                            label: Text(state.isSubmitting ? 'در حال پلمپ و ارسال...' : 'تایید نهایی و ارسال الکترونیک فرم'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildFieldWidget(FormFieldDefinition field, FormsState state) {
    final theme = Theme.of(context);

    switch (field.type) {
      case FormFieldType.text:
      case FormFieldType.number:
        String? Function(String?)? validator;
        List<TextInputFormatter>? inputFormatters;
        TextInputType keyboardType = TextInputType.text;
        final idLower = field.fieldId.toLowerCase();
        final labelLower = field.label.toLowerCase();

        final isNationalCode = idLower.contains('national') || idLower.contains('melli') || labelLower.contains('ملی');
        final isMobile = idLower.contains('mobile') || labelLower.contains('موبایل') || (labelLower.contains('همراه') && !labelLower.contains('ثابت'));
        final isPostal = idLower.contains('postal') || idLower.contains('zip') || labelLower.contains('پستی');
        final isEmail = idLower.contains('email') || labelLower.contains('ایمیل') || labelLower.contains('پست الکترونیک');
        final isPhone = idLower.contains('phone') || idLower.contains('tel') || labelLower.contains('تلفن') || labelLower.contains('تماس');

        if (isNationalCode) {
          keyboardType = TextInputType.number;
          inputFormatters = [const IranDigitsOnlyFormatter(maxLength: 10)];
          validator = (val) => JalaliUtils.validateIranianNationalCode(val, isRequired: field.isRequired);
        } else if (isMobile) {
          keyboardType = TextInputType.phone;
          inputFormatters = [const IranDigitsOnlyFormatter(maxLength: 11)];
          validator = (val) => JalaliUtils.validateIranianMobile(val, isRequired: field.isRequired);
        } else if (isPostal) {
          keyboardType = TextInputType.number;
          inputFormatters = [const IranDigitsOnlyFormatter(maxLength: 10)];
          validator = (val) => JalaliUtils.validateIranianPostalCode(val, isRequired: field.isRequired);
        } else if (isEmail) {
          keyboardType = TextInputType.emailAddress;
          validator = (val) => JalaliUtils.validateEmail(val, isRequired: field.isRequired);
        } else if (isPhone) {
          keyboardType = TextInputType.phone;
          inputFormatters = [const IranDigitsOnlyFormatter(maxLength: 11)];
          validator = (val) => JalaliUtils.validateIranianLandline(val, isRequired: field.isRequired);
        } else if (field.type == FormFieldType.number) {
          keyboardType = TextInputType.number;
          inputFormatters = [const IranDigitsOnlyFormatter()];
          if (field.isRequired) {
            validator = (val) => (val == null || val.trim().isEmpty) ? '${field.label} الزامی است' : null;
          }
        } else if (field.isRequired) {
          validator = (val) => (val == null || val.trim().isEmpty) ? '${field.label} الزامی است' : null;
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(field.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              TextFormField(
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                decoration: InputDecoration(
                  hintText: field.placeholder,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: validator,
                onChanged: (val) {
                  ref.read(formsControllerProvider.notifier).setFieldValue(field.fieldId, val);
                },
              ),
            ],
          ),
        );

      case FormFieldType.dropdown:
        final options = field.options ?? [];
        final currentValue = state.formValues[field.fieldId] as String?;

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(field.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: currentValue ?? (options.isNotEmpty ? options.first : null),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: options.map((opt) => DropdownMenuItem(value: opt, child: Text(opt, style: const TextStyle(fontSize: 12)))).toList(),
                onChanged: (val) {
                  if (val != null) {
                    ref.read(formsControllerProvider.notifier).setFieldValue(field.fieldId, val);
                  }
                },
              ),
            ],
          ),
        );

      case FormFieldType.checkbox:
        final isChecked = (state.formValues[field.fieldId] as bool?) ?? false;

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Material(
            color: Colors.grey.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade300),
            ),
            child: CheckboxListTile(
              value: isChecked,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(field.label, style: const TextStyle(fontSize: 12)),
              onChanged: (val) {
                ref.read(formsControllerProvider.notifier).setFieldValue(field.fieldId, val ?? false);
              },
            ),
          ),
        );

      case FormFieldType.jalaliDate:
        final selectedDate = (state.formValues[field.fieldId] as String?) ?? '۱۴۰۳/۰۶/۱۰';

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(field.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              InkWell(
                onTap: () async {
                  final picked = await JalaliUtils.showJalaliDatePicker(
                    context,
                    initialDate: selectedDate,
                  );
                  if (picked != null) {
                    ref.read(formsControllerProvider.notifier).setFieldValue(field.fieldId, picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 18, color: Color(0xFF0D9488)),
                      const SizedBox(width: 10),
                      Text(selectedDate, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const Spacer(),
                      const Text('تغییر تاریخ', style: TextStyle(fontSize: 11, color: Color(0xFF0D9488))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

      case FormFieldType.signature:
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(field.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              SignaturePadCanvas(
                onSignatureChanged: (points) {
                  ref.read(formsControllerProvider.notifier).updateSignature(points);
                },
                onClear: () {
                  ref.read(formsControllerProvider.notifier).clearSignature();
                },
              ),
            ],
          ),
        );
    }
  }
}
