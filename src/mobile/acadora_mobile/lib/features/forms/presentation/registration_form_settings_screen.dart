import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/forms_repository.dart';

final regFormFieldConfigsProvider =
    StateProvider.autoDispose<List<RegistrationFieldConfigModel>>((ref) => []);

final regFormSelectedSectionProvider =
    StateProvider.autoDispose<String>((ref) => 'all');

class RegistrationFormSettingsScreen extends ConsumerStatefulWidget {
  const RegistrationFormSettingsScreen({super.key});

  @override
  ConsumerState<RegistrationFormSettingsScreen> createState() =>
      _RegistrationFormSettingsScreenState();
}

class _RegistrationFormSettingsScreenState
    extends ConsumerState<RegistrationFormSettingsScreen> {
  bool _isLoading = false;

  final Map<String, String> _sectionLabels = {
    'all': 'همه بخش‌ها',
    'student_basic': 'اطلاعات هنرجو',
    'guardian_info': 'اطلاعات اولیا و سرپرست',
    'educational': 'سوابق آموزشی و مدرسه',
    'equipment': 'تجهیزات و ابزار کار',
    'medical': 'پزشکی و سلامت',
    'custom': 'فیلدهای اختصاصی آموزشگاه',
  };

  @override
  void initState() {
    super.initState();
    _loadFields();
  }

  Future<void> _loadFields() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(formsRepositoryProvider);
      final res = await repo.getRegistrationFieldConfigsAsync();
      if (mounted) {
        ref.read(regFormFieldConfigsProvider.notifier).state =
            res.isSuccess ? res.value : repo.getRegistrationFieldConfigs();
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showEditFieldDialog(RegistrationFieldConfigModel field) {
    final formKey = GlobalKey<FormState>();
    final labelController = TextEditingController(text: field.label);
    final placeholderController =
        TextEditingController(text: field.placeholder ?? '');
    final optionsController =
        TextEditingController(text: field.options?.join(', ') ?? '');
    bool isRequired = field.isRequired;
    bool isEnabled = field.isEnabled;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 520,
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.edit_note_rounded,
                                color: Color(0xFF0D9488),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ویرایش فیلد: ${field.label}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15),
                                  ),
                                  Text(
                                    'تنظیم عنوان نمایشی، متن راهنما و الزامی بودن در فرم آموزشگاه',
                                    style: const TextStyle(
                                        color: Colors.grey, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Label
                        TextFormField(
                          controller: labelController,
                          decoration: InputDecoration(
                            labelText: 'عنوان فیلد (نمایش به کاربر) *',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'عنوان فیلد الزامی است'
                              : null,
                        ),
                        const SizedBox(height: 14),

                        if (field.type == FormFieldType.dropdown) ...[
                          TextFormField(
                            controller: optionsController,
                            decoration: InputDecoration(
                              labelText:
                                  'گزینه‌های انتخابی (با ویرگول جدا کنید) *',
                              hintText: 'مثال: مبتدی, متوسط, پیشرفته',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'حداقل یک گزینه الزامی است'
                                : null,
                          ),
                          const SizedBox(height: 14),
                        ],

                        TextFormField(
                          controller: placeholderController,
                          decoration: InputDecoration(
                            labelText: 'متن راهنما (Placeholder)',
                            hintText: 'مثال: لطفاً مدل دقیق را بنویسید',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Switch enabled
                        SwitchListTile(
                          title: const Text('فعال بودن و نمایش در فرم',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: const Text(
                            'در صورت غیرفعال بودن، این فیلد در فرم ثبت‌نام نشان داده نمی‌شود',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          value: isEnabled,
                          activeColor: const Color(0xFF0D9488),
                          onChanged: (val) {
                            setDialogState(() => isEnabled = val);
                          },
                        ),

                        // Switch required
                        SwitchListTile(
                          title: const Text('پاسخ به این فیلد اجباری باشد؟',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: const Text(
                            'در صورت فعال بودن، کاربر بدون تکمیل این فیلد قادر به تکمیل ثبت‌نام نخواهد بود',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          value: isRequired,
                          activeColor: const Color(0xFF0D9488),
                          onChanged: isEnabled
                              ? (val) {
                                  setDialogState(() => isRequired = val);
                                }
                              : null,
                        ),
                        const SizedBox(height: 18),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('انصراف'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () async {
                                if (formKey.currentState!.validate()) {
                                  final repo =
                                      ref.read(formsRepositoryProvider);
                                  final res =
                                      await repo.updateRegistrationFieldConfig(
                                    fieldId: field.fieldId,
                                    isEnabled: isEnabled,
                                    isRequired: isRequired,
                                    label: labelController.text.trim(),
                                    placeholder:
                                        placeholderController.text.trim(),
                                  );

                                  if (mounted) {
                                    Navigator.pop(context);
                                    if (res.isSuccess) {
                                      _loadFields();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'تنظیمات فیلد با موفقیت به‌روزرسانی شد'),
                                          backgroundColor: Color(0xFF0D9488),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(res.error.message),
                                          backgroundColor: Colors.red.shade800,
                                        ),
                                      );
                                    }
                                  }
                                }
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('ذخیره تغییرات'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddFieldDialog() {
    final formKey = GlobalKey<FormState>();
    final labelController = TextEditingController();
    final placeholderController = TextEditingController();
    final optionsController = TextEditingController();
    FormFieldType selectedType = FormFieldType.text;
    String selectedSection = 'custom';
    bool isRequired = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 520,
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.add_circle_outline,
                                color: Color(0xFF0D9488),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'افزودن فیلد اختصاصی جدید به فرم ثبت‌نام',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15),
                                  ),
                                  Text(
                                    'تعریف سوالات و داده‌های اختصاصی متناسب با نوع آموزشگاه',
                                    style: TextStyle(
                                        color: Colors.grey, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Section Dropdown
                        DropdownButtonFormField<String>(
                          value: selectedSection,
                          decoration: InputDecoration(
                            labelText: 'بخش / مرحله فرم *',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          items: _sectionLabels.entries
                              .where((e) => e.key != 'all')
                              .map((e) {
                            return DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedSection = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Label
                        TextFormField(
                          controller: labelController,
                          decoration: InputDecoration(
                            labelText: 'عنوان فیلد (نمایش به کاربر) *',
                            hintText: 'مثال: برند دوربین عکاسی / نام ساز انتخابی',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'عنوان فیلد الزامی است'
                              : null,
                        ),
                        const SizedBox(height: 14),

                        // Field Type
                        DropdownButtonFormField<FormFieldType>(
                          value: selectedType,
                          decoration: InputDecoration(
                            labelText: 'نوع فیلد *',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: FormFieldType.text,
                              child: Text('متنی کوتاه (Text)'),
                            ),
                            DropdownMenuItem(
                              value: FormFieldType.number,
                              child: Text('عددی (Number)'),
                            ),
                            DropdownMenuItem(
                              value: FormFieldType.dropdown,
                              child: Text('انتخاب تکی کشویی (Dropdown)'),
                            ),
                            DropdownMenuItem(
                              value: FormFieldType.checkbox,
                              child: Text('بله / خیر (Checkbox)'),
                            ),
                            DropdownMenuItem(
                              value: FormFieldType.jalaliDate,
                              child: Text('تاریخ شمسی (Jalali Date)'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedType = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        if (selectedType == FormFieldType.dropdown) ...[
                          TextFormField(
                            controller: optionsController,
                            decoration: InputDecoration(
                              labelText: 'گزینه‌های انتخابی (با ویرگول جدا کنید) *',
                              hintText: 'مثال: مبتدی, متوسط, پیشرفته',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'حداقل یک گزینه الزامی است'
                                : null,
                          ),
                          const SizedBox(height: 14),
                        ],

                        TextFormField(
                          controller: placeholderController,
                          decoration: InputDecoration(
                            labelText: 'متن راهنما (Placeholder)',
                            hintText: 'مثال: لطفاً مدل دقیق را بنویسید',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Is Required Switch
                        SwitchListTile(
                          title: const Text('پاسخ به این فیلد اجباری باشد؟',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: const Text(
                            'در صورت فعال بودن، کاربر بدون تکمیل این فیلد قادر به ادامه ثبت‌نام نخواهد بود',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          value: isRequired,
                          activeColor: const Color(0xFF0D9488),
                          onChanged: (val) {
                            setDialogState(() => isRequired = val);
                          },
                        ),
                        const SizedBox(height: 18),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('انصراف'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () async {
                                if (formKey.currentState!.validate()) {
                                  List<String>? options;
                                  if (selectedType == FormFieldType.dropdown) {
                                    options = optionsController.text
                                        .split(',')
                                        .map((s) => s.trim())
                                        .where((s) => s.isNotEmpty)
                                        .toList();
                                  }
                                  final repo = ref.read(formsRepositoryProvider);
                                  final res =
                                      await repo.addCustomRegistrationField(
                                    label: labelController.text.trim(),
                                    type: selectedType,
                                    sectionKey: selectedSection,
                                    isRequired: isRequired,
                                    options: options,
                                    placeholder:
                                        placeholderController.text.trim().isNotEmpty
                                            ? placeholderController.text.trim()
                                            : null,
                                  );

                                  if (mounted) {
                                    if (res.isSuccess) {
                                      Navigator.pop(context);
                                      _loadFields();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'فیلد جدید با موفقیت به فرم ثبت‌نام اضافه شد'),
                                          backgroundColor: Color(0xFF0D9488),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(res.error.message),
                                          backgroundColor: Colors.red.shade800,
                                        ),
                                      );
                                    }
                                  }
                                }
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('ثبت و افزودن فیلد'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final fields = ref.watch(regFormFieldConfigsProvider);
    final selectedSectionFilter = ref.watch(regFormSelectedSectionProvider);
    final filteredFields = selectedSectionFilter == 'all'
        ? fields
        : fields.where((f) => f.sectionKey == selectedSectionFilter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('تنظیمات فیلدهای فرم ثبت‌نام آموزشگاه'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بارگذاری مجدد از سرور',
            onPressed: _loadFields,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddFieldDialog,
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('افزودن فیلد سفارشی'),
      ),
      body: Column(
        children: [
          if (_isLoading)
            const LinearProgressIndicator(
              color: Color(0xFF0D9488),
              backgroundColor: Color(0xFFCCFBF1),
              minHeight: 3,
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Banner
                Card(
                  color: const Color(0xFF0D9488).withOpacity(0.08),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child:
                              const Icon(Icons.tune, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    'پیکربندی فرم پذیرش و ثبت‌نام آموزشگاه',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0D9488).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'تنظیمات اختصاصی آموزشگاه',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D9488),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'در این بخش می‌توانید فیلدهای موردنیاز آموزشگاه خود را فعال، پنهان، اجباری یا اختیاری نمایید و عنوان آن‌ها را سفارشی‌سازی کنید. تغییرات بلافاصله در فرم ثبت‌نام اعمال می‌شود.',
                                style:
                                    TextStyle(fontSize: 12, color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Section Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _sectionLabels.entries.map((e) {
                      final isSelected = selectedSectionFilter == e.key;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: FilterChip(
                          label: Text(e.value),
                          selected: isSelected,
                          selectedColor: const Color(0xFF0D9488).withOpacity(0.2),
                          checkmarkColor: const Color(0xFF0D9488),
                          onSelected: (selected) {
                            ref
                                .read(regFormSelectedSectionProvider.notifier)
                                .state = e.key;
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),

                // Fields List Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'لیست فیلدهای متناظر در این بخش (${filteredFields.length} فیلد):',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      '${filteredFields.where((f) => f.isEnabled).length} فیلد فعال',
                      style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF0D9488),
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (filteredFields.isEmpty && !_isLoading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(Icons.inbox_outlined,
                              size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 8),
                          const Text('هیچ فیلدی در این بخش تعریف نشده است',
                              style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  ),

                ...filteredFields.map((field) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: field.isEnabled
                            ? Colors.grey.shade300
                            : Colors.red.shade100,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: field.isStandard
                                      ? Colors.blue.shade50
                                      : Colors.purple.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  field.isStandard
                                      ? 'استاندارد فرم'
                                      : 'فیلد سفارشی',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: field.isStandard
                                        ? Colors.blue.shade800
                                        : Colors.purple.shade800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _sectionLabels[field.sectionKey] ??
                                      field.sectionKey,
                                  style: TextStyle(
                                      fontSize: 10, color: Colors.grey.shade700),
                                ),
                              ),
                              const Spacer(),
                              // Edit Button
                              IconButton(
                                icon: const Icon(Icons.edit_outlined,
                                    color: Color(0xFF0D9488), size: 20),
                                tooltip: 'ویرایش عنوان و تنظیمات فیلد',
                                onPressed: () => _showEditFieldDialog(field),
                              ),
                              if (!field.isStandard)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red, size: 20),
                                  tooltip: 'حذف فیلد سفارشی',
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('حذف فیلد سفارشی'),
                                        content: Text(
                                            'آیا از حذف فیلد "${field.label}" از فرم ثبت‌نام آموزشگاه اطمینان دارید؟'),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('انصراف'),
                                          ),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.red),
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('حذف'),
                                          ),
                                        ],
                                      ),
                                    );

                                    if (confirm == true) {
                                      final repo =
                                          ref.read(formsRepositoryProvider);
                                      await repo.removeCustomRegistrationField(
                                          field.fieldId);
                                      _loadFields();
                                    }
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Title and key
                          Text(
                            field.label,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: field.isEnabled
                                  ? Colors.black87
                                  : Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'شناسه سیستمی: ${field.fieldId}  |  نوع داده: ${field.type.name}',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600),
                          ),

                          if (field.placeholder != null &&
                              field.placeholder!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'متن راهنما: ${field.placeholder}',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade700),
                            ),
                          ],

                          if (field.options != null &&
                              field.options!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'گزینه‌ها: ${field.options!.join(' ، ')}',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade700),
                            ),
                          ],

                          const Divider(height: 18),

                          // Toggles Row
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              // Enable Toggle
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Switch(
                                    value: field.isEnabled,
                                    activeColor: const Color(0xFF0D9488),
                                    onChanged: (val) async {
                                      final repo =
                                          ref.read(formsRepositoryProvider);
                                      final res = await repo
                                          .updateRegistrationFieldConfig(
                                        fieldId: field.fieldId,
                                        isEnabled: val,
                                        isRequired: field.isRequired,
                                      );
                                      if (mounted) {
                                        if (res.isSuccess) {
                                          _loadFields();
                                        } else {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(res.error.message),
                                              backgroundColor:
                                                  Colors.red.shade800,
                                            ),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    field.isEnabled
                                        ? 'نمایش در فرم: فعال'
                                        : 'پنهان / غیرفعال',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: field.isEnabled
                                          ? const Color(0xFF0D9488)
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),

                              // Required Toggle
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(
                                    value: field.isRequired,
                                    activeColor: const Color(0xFF0D9488),
                                    onChanged: field.isEnabled
                                        ? (val) async {
                                            if (val != null) {
                                              final repo = ref.read(
                                                  formsRepositoryProvider);
                                              final res = await repo
                                                  .updateRegistrationFieldConfig(
                                                fieldId: field.fieldId,
                                                isEnabled: field.isEnabled,
                                                isRequired: val,
                                              );
                                              if (mounted) {
                                                if (res.isSuccess) {
                                                  _loadFields();
                                                } else {
                                                  ScaffoldMessenger.of(
                                                          context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(res.error.message),
                                                      backgroundColor:
                                                          Colors.red.shade800,
                                                    ),
                                                  );
                                                }
                                              }
                                            }
                                          }
                                        : null,
                                  ),
                                  Text(
                                    field.isRequired
                                        ? 'پاسخ: اجباری *'
                                        : 'پاسخ: اختیاری',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: field.isRequired
                                          ? Colors.red.shade700
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
