import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final formsRepositoryProvider = Provider<FormsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return FormsRepository(apiClient);
});

enum FormFieldType {
  text,
  number,
  dropdown,
  checkbox,
  jalaliDate,
  signature,
}

class RegistrationFieldConfigModel {
  final String fieldId;
  String label;
  FormFieldType type;
  String sectionKey;
  final bool isStandard;
  bool isEnabled;
  bool isRequired;
  List<String>? options;
  String? placeholder;
  int sortOrder;

  RegistrationFieldConfigModel({
    required this.fieldId,
    required this.label,
    required this.type,
    required this.sectionKey,
    this.isStandard = false,
    this.isEnabled = true,
    this.isRequired = false,
    this.options,
    this.placeholder,
    this.sortOrder = 0,
  });

  RegistrationFieldConfigModel copyWith({
    String? label,
    FormFieldType? type,
    String? sectionKey,
    bool? isEnabled,
    bool? isRequired,
    List<String>? options,
    String? placeholder,
    int? sortOrder,
  }) {
    return RegistrationFieldConfigModel(
      fieldId: fieldId,
      label: label ?? this.label,
      type: type ?? this.type,
      sectionKey: sectionKey ?? this.sectionKey,
      isStandard: isStandard,
      isEnabled: isEnabled ?? this.isEnabled,
      isRequired: isRequired ?? this.isRequired,
      options: options ?? this.options,
      placeholder: placeholder ?? this.placeholder,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class FormFieldDefinition {
  final String fieldId;
  final String label;
  final FormFieldType type;
  final bool isRequired;
  final List<String>? options;
  final String? placeholder;

  FormFieldDefinition({
    required this.fieldId,
    required this.label,
    required this.type,
    this.isRequired = true,
    this.options,
    this.placeholder,
  });
}

class FormTemplateModel {
  final String templateId;
  final String title;
  final String description;
  final String category;
  final List<FormFieldDefinition> fields;

  FormTemplateModel({
    required this.templateId,
    required this.title,
    required this.description,
    required this.category,
    required this.fields,
  });
}

class FormSubmissionModel {
  final String submissionId;
  final String templateId;
  final String templateTitle;
  final String submitterName;
  final String submittedAtJalali;
  final String status; // 'pending', 'approved', 'rejected'
  final Map<String, dynamic> fieldValues;
  final String signatureHash;

  FormSubmissionModel({
    required this.submissionId,
    required this.templateId,
    required this.templateTitle,
    required this.submitterName,
    required this.submittedAtJalali,
    required this.status,
    required this.fieldValues,
    required this.signatureHash,
  });

  FormSubmissionModel copyWith({
    String? status,
  }) {
    return FormSubmissionModel(
      submissionId: submissionId,
      templateId: templateId,
      templateTitle: templateTitle,
      submitterName: submitterName,
      submittedAtJalali: submittedAtJalali,
      status: status ?? this.status,
      fieldValues: fieldValues,
      signatureHash: signatureHash,
    );
  }
}

class FormsRepository {
  final ApiClient _apiClient;

  FormsRepository(this._apiClient);

  List<FormTemplateModel> getTemplates() {
    return [
      FormTemplateModel(
        templateId: 'tpl-registration-1405',
        title: 'فرم ثبت‌نام آموزشگاه هنرهای تجسمی سیب',
        description:
            'ثبت‌نام جامع هنرجو، پرونده سلامت، رضایت‌نامه دیجیتال اولیا، تعهدات و تسویه شهریه',
        category: 'ثبت‌نام و پذیرش',
        fields: [
          FormFieldDefinition(
            fieldId: 'student_name',
            label: 'نام و نام خانوادگی هنرجو',
            type: FormFieldType.text,
            placeholder: '',
          ),
          FormFieldDefinition(
            fieldId: 'father_name',
            label: 'فرزند (نام پدر / ولی)',
            type: FormFieldType.text,
            placeholder: 'مثال: علیرضا',
          ),
          FormFieldDefinition(
            fieldId: 'national_code',
            label: 'کد ملی هنرجو (۱۰ رقم)',
            type: FormFieldType.text,
            placeholder: '۰۰۱۰۳۴۵۶۷۱',
          ),
          FormFieldDefinition(
            fieldId: 'birth_date',
            label: 'تاریخ تولد (روز/ماه/سال)',
            type: FormFieldType.jalaliDate,
          ),
          FormFieldDefinition(
            fieldId: 'address',
            label: 'نشانی منزل',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'mobile_phone',
            label: 'تلفن همراه',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'motivation',
            label: 'انگیزه از فراگیری هنر',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'health_notes',
            label: 'اطلاعات سلامت و حساسیت‌ها',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'parent_signature',
            label: 'امضای دیجیتال و رضایت‌نامه رسمی ولی',
            type: FormFieldType.signature,
          ),
        ],
      ),
      FormTemplateModel(
        templateId: 'tpl-consent-photo',
        title: 'رضایت‌نامه انتشار عکس و ویدیوی هنرجو',
        description:
            'مجوز نمایش نمونه کارهای هنری و تصاویر کارگاهی در شبکه‌های اجتماعی آموزشگاه',
        category: 'رضایت‌نامه‌ها',
        fields: [
          FormFieldDefinition(
            fieldId: 'student_name',
            label: 'نام و نام‌خانوادگی هنرجو',
            type: FormFieldType.text,
            placeholder: '',
          ),
          FormFieldDefinition(
            fieldId: 'scope',
            label: 'محدوده انتشار مجاز',
            type: FormFieldType.dropdown,
            options: [
              'فقط کانال‌های رسمی آموزشگاه',
              'وب‌سایت و رسانه‌های عمومی',
              'بدون تصویر چهره (فقط اثر هنری)'
            ],
          ),
          FormFieldDefinition(
            fieldId: 'consent_agreement',
            label:
                'اینجانب به عنوان ولی قانونی، شرایط انتشار اثر را مطالعه کرده و می‌پذیرم',
            type: FormFieldType.checkbox,
          ),
          FormFieldDefinition(
            fieldId: 'parent_signature',
            label: 'امضای دیجیتال ولی قانونی',
            type: FormFieldType.signature,
          ),
        ],
      ),
      FormTemplateModel(
        templateId: 'tpl-medical-allergy',
        title: 'فرم پرونده سلامت و حساسیت‌های پزشکی',
        description:
            'اطلاعات حساسیت به رنگ، ابزار کارگاهی یا بیماری‌های زمینه‌ای',
        category: 'سلامت و ایمنی',
        fields: [
          FormFieldDefinition(
            fieldId: 'allergies_detail',
            label: 'توضیحات حساسیت یا آلرژی (رنگ روغن، حلال، خاک رس)',
            type: FormFieldType.text,
            placeholder: 'در صورت عدم حساسیت، واژه «ندارد» را وارد کنید',
          ),
          FormFieldDefinition(
            fieldId: 'emergency_phone',
            label: 'شماره تماس اضطراری در ساعات کلاس',
            type: FormFieldType.text,
            placeholder: '۰۹۱۲۰۰۰۰۰۰۰',
          ),
          FormFieldDefinition(
            fieldId: 'parent_signature',
            label: 'تایید و امضای دیجیتال ولی',
            type: FormFieldType.signature,
          ),
        ],
      ),
      FormTemplateModel(
        templateId: 'tpl-absence-makeup',
        title: 'درخواست غیبت موجه و رزرو جلسه جبرانی',
        description:
            'ثبت غیبت حداقل ۲۴ ساعت قبل از کلاس جهت صدور اعتبار جبرانی',
        category: 'آموزشی',
        fields: [
          FormFieldDefinition(
            fieldId: 'session_date',
            label: 'تاریخ جلسه مورد نظر',
            type: FormFieldType.jalaliDate,
          ),
          FormFieldDefinition(
            fieldId: 'absence_reason',
            label: 'علت غیبت (سفر، بیماری، امتحانات مدرسه)',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'parent_signature',
            label: 'امضای درخواست‌دهنده',
            type: FormFieldType.signature,
          ),
        ],
      ),
      FormTemplateModel(
        templateId: 'tpl-refund-request',
        title: 'درخواست انصراف و استرداد شهریه',
        description:
            'محاسبه استرداد جلسات باقیمانده بر اساس قوانین انضباطی آموزشگاه',
        category: 'مالی',
        fields: [
          FormFieldDefinition(
            fieldId: 'bank_shaba',
            label: 'شماره شبا جهت واریز وجه استرداد (IR...)',
            type: FormFieldType.text,
            placeholder: 'IR000000000000000000000000',
          ),
          FormFieldDefinition(
            fieldId: 'reason',
            label: 'دلیل انصراف',
            type: FormFieldType.text,
          ),
          FormFieldDefinition(
            fieldId: 'parent_signature',
            label: 'امضای تعهد انصراف',
            type: FormFieldType.signature,
          ),
        ],
      ),
    ];
  }

  static final List<FormSubmissionModel> _staticSubmissions = [];

  List<FormSubmissionModel> get _submissions => _staticSubmissions;

  static void resetForTesting() {
    _staticSubmissions.clear();
  }

  static void seedForTesting(List<FormSubmissionModel> submissions) {
    _staticSubmissions.clear();
    _staticSubmissions.addAll(submissions);
  }

  Future<Result<List<FormSubmissionModel>>> getSubmissions() async {
    return Result.success(List.unmodifiable(_submissions));
  }

  Future<Result<String>> submitForm({
    required String templateId,
    required String submitterName,
    required Map<String, dynamic> fieldValues,
    required String rawSignatureData,
  }) async {
    // Generate deterministic 64-hex seal for document integrity (32-bit FNV-1a compatible with Dart Web/JS)
    final contentToHash =
        '$templateId:$submitterName:${jsonEncode(fieldValues)}:$rawSignatureData';
    final bytes = utf8.encode(contentToHash);
    var hashVal = 0x811c9dc5;
    for (final b in bytes) {
      hashVal ^= b;
      hashVal = (hashVal * 0x01000193) & 0xFFFFFFFF;
    }
    final rawHex = hashVal.toRadixString(16).padLeft(8, '0');
    final signatureHash = (rawHex * 8).substring(0, 64);

    final templates = getTemplates();
    final template = templates.firstWhere(
      (t) => t.templateId == templateId,
      orElse: () => FormTemplateModel(
        templateId: templateId,
        title: 'فرم ثبت‌شده',
        description: '',
        category: 'عمومی',
        fields: [],
      ),
    );

    final now = DateTime.now();
    final submission = FormSubmissionModel(
      submissionId: 'sub-${now.millisecondsSinceEpoch}',
      templateId: templateId,
      templateTitle: template.title,
      submitterName: submitterName,
      submittedAtJalali:
          '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}',
      status: 'pending',
      fieldValues: fieldValues,
      signatureHash: signatureHash,
    );
    _submissions.insert(0, submission);

    return Result.success(signatureHash);
  }

  Future<Result<bool>> updateSubmissionStatus({
    required String submissionId,
    required String newStatus, // 'approved', 'rejected'
  }) async {
    final index =
        _submissions.indexWhere((s) => s.submissionId == submissionId);
    if (index != -1) {
      _submissions[index] = _submissions[index].copyWith(status: newStatus);
    }
    return Result.success(true);
  }

  // --- Registration Field Configuration Methods (⭐) ---
  final List<RegistrationFieldConfigModel> _registrationFields = [
    RegistrationFieldConfigModel(
      fieldId: 'student.first_name',
      label: 'نام هنرجو',
      type: FormFieldType.text,
      sectionKey: 'student_basic',
      isStandard: true,
      isEnabled: true,
      isRequired: true,
      placeholder: 'مثال: آوا',
      sortOrder: 1,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'student.last_name',
      label: 'نام خانوادگی هنرجو',
      type: FormFieldType.text,
      sectionKey: 'student_basic',
      isStandard: true,
      isEnabled: true,
      isRequired: true,
      placeholder: 'مثال: کاظمی',
      sortOrder: 2,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'student.national_id',
      label: 'کد ملی هنرجو (۱۰ رقم)',
      type: FormFieldType.text,
      sectionKey: 'student_basic',
      isStandard: true,
      isEnabled: true,
      isRequired: false,
      placeholder: '۰۰۱۲۳۴۵۶۷۸',
      sortOrder: 3,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'student.birth_date',
      label: 'تاریخ تولد هنرجو',
      type: FormFieldType.jalaliDate,
      sectionKey: 'student_basic',
      isStandard: true,
      isEnabled: true,
      isRequired: false,
      sortOrder: 4,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'guardian.full_name',
      label: 'نام و نام خانوادگی سرپرست/ولی',
      type: FormFieldType.text,
      sectionKey: 'guardian_info',
      isStandard: true,
      isEnabled: true,
      isRequired: true,
      placeholder: 'مثال: علیرضا کاظمی',
      sortOrder: 1,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'guardian.mobile',
      label: 'شماره همراه سرپرست (جهت دریافت پیامک)',
      type: FormFieldType.text,
      sectionKey: 'guardian_info',
      isStandard: true,
      isEnabled: true,
      isRequired: true,
      placeholder: '۰۹۱۲۱۱۱۲۲۳۳',
      sortOrder: 2,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'custom.school_name',
      label: 'نام مدرسه / مقطع تحصیلی',
      type: FormFieldType.text,
      sectionKey: 'educational',
      isStandard: false,
      isEnabled: true,
      isRequired: false,
      placeholder: 'مثال: دبستان رشد - پایه چهارم',
      sortOrder: 1,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'custom.equipment_model',
      label: 'مدل ساز / دوربین / قلم نوری شخصی',
      type: FormFieldType.text,
      sectionKey: 'equipment',
      isStandard: false,
      isEnabled: true,
      isRequired: true,
      placeholder: 'مثال: تبلت Wacom One / دوربین Nikon D750',
      sortOrder: 1,
    ),
    RegistrationFieldConfigModel(
      fieldId: 'custom.referral_source',
      label: 'نحوه آشنایی با آموزشگاه',
      type: FormFieldType.dropdown,
      sectionKey: 'custom',
      isStandard: false,
      isEnabled: true,
      isRequired: false,
      options: [
        'اینستاگرام',
        'معرفی دوستان و آشنایان',
        'سایت آموزشگاه',
        'مراجعه حضوری'
      ],
      sortOrder: 2,
    ),
  ];

  List<RegistrationFieldConfigModel> getRegistrationFieldConfigs() {
    return List.from(_registrationFields);
  }

  Future<void> fetchCustomFieldsFromApi() async {
    try {
      final res = await _apiClient.get<dynamic>(
        '/api/v1/custom-fields/definitions?entityType=student',
        fromJson: (json) => json,
      );
      if (res.isSuccess && res.value != null && res.value is List) {
        final list = res.value as List;
        for (final item in list) {
          final fieldKey = item['fieldKey']?.toString() ?? '';
          final labelFa = item['labelFa']?.toString() ?? '';
          final req = item['isRequired'] == true;
          final active = item['isActive'] != false;
          final order = item['displayOrder'] is int ? item['displayOrder'] as int : 1;

          final existingIdx = _registrationFields.indexWhere((f) => f.fieldId == 'custom.$fieldKey' || f.fieldId == fieldKey);
          if (existingIdx != -1) {
            _registrationFields[existingIdx].label = labelFa;
            _registrationFields[existingIdx].isRequired = req;
            _registrationFields[existingIdx].isEnabled = active;
          } else {
            _registrationFields.add(RegistrationFieldConfigModel(
              fieldId: 'custom.$fieldKey',
              label: labelFa,
              type: FormFieldType.text,
              sectionKey: 'custom',
              isStandard: false,
              isEnabled: active,
              isRequired: req,
              sortOrder: order,
            ));
          }
        }
      }
    } catch (_) {}
  }

  Future<Result<bool>> updateRegistrationFieldConfig({
    required String fieldId,
    required bool isEnabled,
    required bool isRequired,
    String? label,
    String? placeholder,
    int? sortOrder,
  }) async {
    final idx = _registrationFields.indexWhere((f) => f.fieldId == fieldId);
    if (idx != -1) {
      _registrationFields[idx].isEnabled = isEnabled;
      _registrationFields[idx].isRequired = isRequired;
      if (label != null) {
        _registrationFields[idx].label = label;
      }
      if (placeholder != null) {
        _registrationFields[idx].placeholder = placeholder;
      }
      if (sortOrder != null) {
        _registrationFields[idx].sortOrder = sortOrder;
      }
      return Result.success(true);
    }
    return Result.failure(
        const AppError(code: 'not_found', message: 'فیلد مورد نظر یافت نشد'));
  }

  Future<Result<RegistrationFieldConfigModel>> addCustomRegistrationField({
    required String label,
    required FormFieldType type,
    required String sectionKey,
    required bool isRequired,
    List<String>? options,
    String? placeholder,
  }) async {
    final keySuffix = DateTime.now().millisecondsSinceEpoch.toString();
    final fieldId = 'custom.field_$keySuffix';
    final newField = RegistrationFieldConfigModel(
      fieldId: fieldId,
      label: label,
      type: type,
      sectionKey: sectionKey,
      isStandard: false,
      isEnabled: true,
      isRequired: isRequired,
      options: options,
      placeholder: placeholder,
      sortOrder: _registrationFields.length + 1,
    );
    _registrationFields.add(newField);

    // ارسال برخط به سرور بر اساس قانون ۱۱
    try {
      await _apiClient.post<dynamic>(
        '/api/v1/custom-fields/definitions',
        data: {
          'entityType': 'student',
          'fieldKey': 'field_$keySuffix',
          'labelFa': label,
          'labelEn': 'field_$keySuffix',
          'dataType': type == FormFieldType.number
              ? 2
              : (type == FormFieldType.checkbox
                  ? 3
                  : (type == FormFieldType.jalaliDate
                      ? 4
                      : (type == FormFieldType.dropdown ? 5 : 1))),
          'isRequired': isRequired,
          'optionsJson': options != null ? jsonEncode(options) : null,
          'defaultValue': null,
          'displayOrder': newField.sortOrder,
          'isActive': true,
        },
        fromJson: (json) => json,
      );
    } catch (_) {}

    return Result.success(newField);
  }

  Future<Result<bool>> removeCustomRegistrationField(String fieldId) async {
    final idx = _registrationFields.indexWhere((f) => f.fieldId == fieldId);
    if (idx != -1) {
      if (_registrationFields[idx].isStandard) {
        return Result.failure(const AppError(
            code: 'invalid_operation',
            message:
                'فیلدهای استاندارد سیستمی قابل حذف نیستند؛ می‌توانید آن‌ها را غیرفعال کنید.'));
      }
      _registrationFields.removeAt(idx);
      return Result.success(true);
    }
    return Result.failure(
        const AppError(code: 'not_found', message: 'فیلد مورد نظر یافت نشد'));
  }
}
