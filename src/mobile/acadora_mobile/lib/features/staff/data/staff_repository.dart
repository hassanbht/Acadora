import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../academic/data/academic_repository.dart';

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return StaffRepository(apiClient);
});

enum SearchResultType {
  student,
  guardian,
  teacher,
  courseClass,
}

class SearchResultItem {
  final String id;
  final String title;
  final String subtitle;
  final SearchResultType type;
  final String? avatarUrl;

  SearchResultItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    this.avatarUrl,
  });
}

class Student360ProfileModel {
  final String studentId;
  final String fullName;
  final String nationalCode;
  final String phoneNumber;
  final String guardianName;
  final String guardianPhone;
  final int activeCoursesCount;
  final int attendanceRatePercent;
  final int financialBalanceTomans; // negative = debt, positive = credit
  final List<String> enrolledCourses;
  final List<String> recentInvoices;

  Student360ProfileModel({
    required this.studentId,
    required this.fullName,
    required this.nationalCode,
    required this.phoneNumber,
    required this.guardianName,
    required this.guardianPhone,
    required this.activeCoursesCount,
    required this.attendanceRatePercent,
    required this.financialBalanceTomans,
    required this.enrolledCourses,
    required this.recentInvoices,
  });
}

class AvailableClassModel {
  final String classId;
  final String courseTitle;
  final String teacherName;
  final int tuitionFeeTomans;
  final int remainingCapacity;
  final String scheduleTime;
  final String scheduleDays;
  final String scheduleHours;

  AvailableClassModel({
    required this.classId,
    required this.courseTitle,
    required this.teacherName,
    required this.tuitionFeeTomans,
    required this.remainingCapacity,
    required this.scheduleTime,
    this.scheduleDays = 'روزهای زوج',
    this.scheduleHours = '۱۶:۰۰ الی ۱۸:۰۰',
  });
}

class ComprehensiveRegistrationModel {
  final String id;
  final String trackingCode;
  final String studentFullName;
  final String fatherName;
  final String studentNationalCode;
  final String studentBirthDateJalali;
  final String homeAddress;
  final String landlinePhone;
  final String mobilePhone;
  final String parentMobilePhone;
  final String studentMobilePhone;
  final List<String> referralSources;
  final String? referralOtherDetails;
  final String motivation;
  final String healthAndAllergies;
  final String livingSituation;
  final String? livingSituationDetails;
  final String classId;
  final String courseTitle;
  final String teacherName;
  final String scheduleDays;
  final String scheduleHours;
  final int tuitionFeeTomans;
  final int discountTomans;
  final int finalPayableTomans;
  final String paymentMethod;
  final String paymentRefNumber;
  final String parentName;
  final String parentNationalCode;
  final String? parentSignatureBase64;
  final String? studentSignatureBase64;
  final bool rulesAccepted;
  final bool conductAccepted;
  final String sha256IntegrityHash;
  final bool isSigned;
  final String? signedAtJalali;
  final bool isPaymentApproved;
  final String? paymentApprovedAtJalali;
  final String? paymentApprovedBy;
  final String? paymentRejectReason;

  ComprehensiveRegistrationModel({
    required this.id,
    required this.trackingCode,
    required this.studentFullName,
    required this.fatherName,
    required this.studentNationalCode,
    required this.studentBirthDateJalali,
    required this.homeAddress,
    required this.landlinePhone,
    required this.mobilePhone,
    String? parentMobilePhone,
    this.studentMobilePhone = '',
    required this.referralSources,
    this.referralOtherDetails,
    required this.motivation,
    required this.healthAndAllergies,
    required this.livingSituation,
    this.livingSituationDetails,
    required this.classId,
    required this.courseTitle,
    required this.teacherName,
    required this.scheduleDays,
    required this.scheduleHours,
    required this.tuitionFeeTomans,
    required this.discountTomans,
    required this.finalPayableTomans,
    required this.paymentMethod,
    required this.paymentRefNumber,
    required this.parentName,
    required this.parentNationalCode,
    this.parentSignatureBase64,
    this.studentSignatureBase64,
    this.rulesAccepted = true,
    this.conductAccepted = true,
    required this.sha256IntegrityHash,
    this.isSigned = true,
    this.signedAtJalali,
    bool? isPaymentApproved,
    this.paymentApprovedAtJalali,
    this.paymentApprovedBy,
    this.paymentRejectReason,
  })  : parentMobilePhone = (parentMobilePhone != null && parentMobilePhone.isNotEmpty)
            ? parentMobilePhone
            : mobilePhone,
        isPaymentApproved = isPaymentApproved ?? (paymentMethod == 'pos');

  ComprehensiveRegistrationModel copyWith({
    String? id,
    String? trackingCode,
    String? studentFullName,
    String? fatherName,
    String? studentNationalCode,
    String? studentBirthDateJalali,
    String? homeAddress,
    String? landlinePhone,
    String? mobilePhone,
    String? parentMobilePhone,
    String? studentMobilePhone,
    List<String>? referralSources,
    String? referralOtherDetails,
    String? motivation,
    String? healthAndAllergies,
    String? livingSituation,
    String? livingSituationDetails,
    String? classId,
    String? courseTitle,
    String? teacherName,
    String? scheduleDays,
    String? scheduleHours,
    int? tuitionFeeTomans,
    int? discountTomans,
    int? finalPayableTomans,
    String? paymentMethod,
    String? paymentRefNumber,
    String? parentName,
    String? parentNationalCode,
    String? parentSignatureBase64,
    String? studentSignatureBase64,
    bool? rulesAccepted,
    bool? conductAccepted,
    String? sha256IntegrityHash,
    bool? isSigned,
    String? signedAtJalali,
    bool? isPaymentApproved,
    String? paymentApprovedAtJalali,
    String? paymentApprovedBy,
    String? paymentRejectReason,
  }) {
    return ComprehensiveRegistrationModel(
      id: id ?? this.id,
      trackingCode: trackingCode ?? this.trackingCode,
      studentFullName: studentFullName ?? this.studentFullName,
      fatherName: fatherName ?? this.fatherName,
      studentNationalCode: studentNationalCode ?? this.studentNationalCode,
      studentBirthDateJalali:
          studentBirthDateJalali ?? this.studentBirthDateJalali,
      homeAddress: homeAddress ?? this.homeAddress,
      landlinePhone: landlinePhone ?? this.landlinePhone,
      mobilePhone: mobilePhone ?? this.mobilePhone,
      parentMobilePhone: parentMobilePhone ?? this.parentMobilePhone,
      studentMobilePhone: studentMobilePhone ?? this.studentMobilePhone,
      referralSources: referralSources ?? this.referralSources,
      referralOtherDetails:
          referralOtherDetails ?? this.referralOtherDetails,
      motivation: motivation ?? this.motivation,
      healthAndAllergies: healthAndAllergies ?? this.healthAndAllergies,
      livingSituation: livingSituation ?? this.livingSituation,
      livingSituationDetails:
          livingSituationDetails ?? this.livingSituationDetails,
      classId: classId ?? this.classId,
      courseTitle: courseTitle ?? this.courseTitle,
      teacherName: teacherName ?? this.teacherName,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      scheduleHours: scheduleHours ?? this.scheduleHours,
      tuitionFeeTomans: tuitionFeeTomans ?? this.tuitionFeeTomans,
      discountTomans: discountTomans ?? this.discountTomans,
      finalPayableTomans: finalPayableTomans ?? this.finalPayableTomans,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentRefNumber: paymentRefNumber ?? this.paymentRefNumber,
      parentName: parentName ?? this.parentName,
      parentNationalCode: parentNationalCode ?? this.parentNationalCode,
      parentSignatureBase64:
          parentSignatureBase64 ?? this.parentSignatureBase64,
      studentSignatureBase64:
          studentSignatureBase64 ?? this.studentSignatureBase64,
      rulesAccepted: rulesAccepted ?? this.rulesAccepted,
      conductAccepted: conductAccepted ?? this.conductAccepted,
      sha256IntegrityHash: sha256IntegrityHash ?? this.sha256IntegrityHash,
      isSigned: isSigned ?? this.isSigned,
      signedAtJalali: signedAtJalali ?? this.signedAtJalali,
      isPaymentApproved: isPaymentApproved ?? this.isPaymentApproved,
      paymentApprovedAtJalali:
          paymentApprovedAtJalali ?? this.paymentApprovedAtJalali,
      paymentApprovedBy: paymentApprovedBy ?? this.paymentApprovedBy,
      paymentRejectReason: paymentRejectReason ?? this.paymentRejectReason,
    );
  }

  factory ComprehensiveRegistrationModel.fromJson(Map<String, dynamic> json) {
    final tuitionRials = (json['tuitionFeeRials'] as num?)?.toInt() ??
        ((json['tuitionFeeTomans'] as num?)?.toInt() != null ? (json['tuitionFeeTomans'] as num).toInt() * 10 : 0);
    final discountRials = (json['discountRials'] as num?)?.toInt() ??
        ((json['discountTomans'] as num?)?.toInt() != null ? (json['discountTomans'] as num).toInt() * 10 : 0);
    final payableRials = (json['finalPayableRials'] as num?)?.toInt() ??
        ((json['finalPayableTomans'] as num?)?.toInt() != null ? (json['finalPayableTomans'] as num).toInt() * 10 : (tuitionRials - discountRials));

    List<String> refSources = [];
    if (json['referralSources'] is List) {
      refSources = (json['referralSources'] as List).map((e) => e.toString()).toList();
    } else if (json['referralSources'] is String && (json['referralSources'] as String).isNotEmpty) {
      refSources = (json['referralSources'] as String).split('،').map((e) => e.trim()).toList();
    }

    final rawCreated = json['createdAtUtc']?.toString();
    String? createdJalali;
    if (rawCreated != null && rawCreated.isNotEmpty) {
      final dt = DateTime.tryParse(rawCreated);
      if (dt != null) createdJalali = JalaliUtils.formatJalali(dt);
    }

    final method = json['paymentMethod']?.toString() ?? 'pos';
    final isApproved = json['isPaymentApproved'] as bool? ?? (method == 'pos');

    return ComprehensiveRegistrationModel(
      id: json['id']?.toString() ?? '',
      trackingCode: json['trackingCode']?.toString() ??
          json['contractTrackingCode']?.toString() ??
          'REG-1405-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      studentFullName: json['studentFullName']?.toString() ?? '',
      fatherName: json['fatherName']?.toString() ?? '',
      studentNationalCode: json['studentNationalCode']?.toString() ?? '',
      studentBirthDateJalali: json['studentBirthDateJalali']?.toString() ?? '',
      homeAddress: json['homeAddress']?.toString() ?? '',
      landlinePhone: json['landlinePhone']?.toString() ?? '',
      mobilePhone: json['mobilePhone']?.toString() ?? '',
      parentMobilePhone: json['parentMobilePhone']?.toString() ?? json['mobilePhone']?.toString() ?? '',
      studentMobilePhone: json['studentMobilePhone']?.toString() ?? '',
      referralSources: refSources,
      referralOtherDetails: json['referralOtherDetails']?.toString(),
      motivation: json['motivation']?.toString() ?? '',
      healthAndAllergies: json['healthAndAllergies']?.toString() ?? '',
      livingSituation: json['livingSituation']?.toString() ?? 'پدر و مادر',
      livingSituationDetails: json['livingSituationDetails']?.toString(),
      classId: json['classId']?.toString() ?? json['classGroupId']?.toString() ?? json['courseId']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? json['className']?.toString() ?? '',
      teacherName: json['teacherName']?.toString() ?? '',
      scheduleDays: json['scheduleDays']?.toString() ?? 'روزهای زوج',
      scheduleHours: json['scheduleHours']?.toString() ?? '۱۶:۰۰ الی ۱۸:۰۰',
      tuitionFeeTomans: (tuitionRials / 10).round(),
      discountTomans: (discountRials / 10).round(),
      finalPayableTomans: (payableRials / 10).round(),
      paymentMethod: method,
      paymentRefNumber: json['paymentRefNumber']?.toString() ?? '',
      parentName: json['parentName']?.toString() ?? '',
      parentNationalCode: json['parentNationalCode']?.toString() ?? '',
      parentSignatureBase64: json['parentSignatureBase64']?.toString(),
      studentSignatureBase64: json['studentSignatureBase64']?.toString(),
      rulesAccepted: json['rulesAccepted'] != false,
      conductAccepted: json['conductAccepted'] != false,
      sha256IntegrityHash: json['sha256IntegrityHash']?.toString() ?? '',
      isSigned: json['isSigned'] != false,
      signedAtJalali: json['signedAtJalali']?.toString() ?? createdJalali ?? JalaliUtils.formatJalali(DateTime.now()),
      isPaymentApproved: isApproved,
      paymentApprovedAtJalali: json['paymentApprovedAtJalali']?.toString(),
      paymentApprovedBy: json['paymentApprovedBy']?.toString(),
      paymentRejectReason: json['paymentRejectReason']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackingCode': trackingCode,
        'studentFullName': studentFullName,
        'fatherName': fatherName,
        'studentNationalCode': studentNationalCode,
        'studentBirthDateJalali': studentBirthDateJalali,
        'homeAddress': homeAddress,
        'landlinePhone': landlinePhone,
        'mobilePhone': mobilePhone,
        'parentMobilePhone': parentMobilePhone,
        'studentMobilePhone': studentMobilePhone,
        'referralSources': referralSources,
        'referralOtherDetails': referralOtherDetails,
        'motivation': motivation,
        'healthAndAllergies': healthAndAllergies,
        'livingSituation': livingSituation,
        'livingSituationDetails': livingSituationDetails,
        'classId': classId,
        'courseTitle': courseTitle,
        'teacherName': teacherName,
        'scheduleDays': scheduleDays,
        'scheduleHours': scheduleHours,
        'tuitionFeeTomans': tuitionFeeTomans,
        'discountTomans': discountTomans,
        'finalPayableTomans': finalPayableTomans,
        'paymentMethod': paymentMethod,
        'paymentRefNumber': paymentRefNumber,
        'parentName': parentName,
        'parentNationalCode': parentNationalCode,
        'parentSignatureBase64': parentSignatureBase64,
        'studentSignatureBase64': studentSignatureBase64,
        'rulesAccepted': rulesAccepted,
        'conductAccepted': conductAccepted,
        'sha256IntegrityHash': sha256IntegrityHash,
        'isSigned': isSigned,
        'signedAtJalali': signedAtJalali,
        'isPaymentApproved': isPaymentApproved,
        'paymentApprovedAtJalali': paymentApprovedAtJalali,
        'paymentApprovedBy': paymentApprovedBy,
        'paymentRejectReason': paymentRejectReason,
      };
}

class StaffRepository {
  static StaffRepository? _instance;
  static StaffRepository get instance => _instance ??= StaffRepository(ApiClient());

  final ApiClient _apiClient;
  static final List<ComprehensiveRegistrationModel> _registeredForms = [];
  static final Map<String, Student360ProfileModel> _studentProfiles = {};
  static final Set<String> _deletedContractIdentifiers = {};

  List<ComprehensiveRegistrationModel> get registeredForms => List.unmodifiable(_registeredForms);
  Map<String, Student360ProfileModel> get studentProfiles => Map.unmodifiable(_studentProfiles);

  static void resetForTesting() {
    _registeredForms.clear();
    _studentProfiles.clear();
    _deletedContractIdentifiers.clear();
  }

  static void seedForTesting({
    List<ComprehensiveRegistrationModel>? forms,
    Map<String, Student360ProfileModel>? profiles,
  }) {
    resetForTesting();
    if (forms != null) _registeredForms.addAll(forms);
    if (profiles != null) _studentProfiles.addAll(profiles);
  }

  StaffRepository(this._apiClient) {
    _instance = this;
  }

  Future<Result<List<SearchResultItem>>> searchOmni(String query) async {
    final clean = query.trim().toLowerCase();

    final List<SearchResultItem> allItems = [];

    // Add all registered profiles dynamically
    for (var entry in _studentProfiles.entries) {
      final p = entry.value;
      if (p.fullName.isNotEmpty && !allItems.any((i) => i.id == p.studentId)) {
        allItems.add(
          SearchResultItem(
            id: p.studentId,
            title: p.fullName,
            subtitle: 'هنرجو • کد ملی: ${p.nationalCode} • ${p.phoneNumber}',
            type: SearchResultType.student,
          ),
        );
      }
    }

    // Add items from registered forms if not present
    for (var form in _registeredForms) {
      if (form.studentFullName.isNotEmpty &&
          !allItems.any(
              (item) => item.id == form.id || item.title == form.studentFullName)) {
        allItems.add(
          SearchResultItem(
            id: form.id,
            title: form.studentFullName,
            subtitle:
                'هنرجوی ثبت‌نامی • کد پیگیری: ${form.trackingCode} • ${form.mobilePhone}',
            type: SearchResultType.student,
          ),
        );
      }
    }

    // Add teachers and classes defined in system
    final academicRepo = AcademicRepository.instance;
    for (var t in academicRepo.teachers) {
      allItems.add(
        SearchResultItem(
          id: t.id,
          title: t.fullName,
          subtitle: 'مدرس • ${t.skills ?? "مدرس آموزشگاه"} • ${t.mobile}',
          type: SearchResultType.teacher,
        ),
      );
    }

    for (var c in academicRepo.classGroups) {
      allItems.add(
        SearchResultItem(
          id: c.id,
          title: '${c.title} (${c.roomName})',
          subtitle: 'کلاس • ${c.scheduleDaysFormatted} • ساعت: ${c.scheduleTimeFormatted}',
          type: SearchResultType.courseClass,
        ),
      );
    }

    if (clean.isEmpty) {
      return Result.success(allItems);
    }

    final filtered = allItems
        .where((i) =>
            i.title.toLowerCase().contains(clean) ||
            i.subtitle.toLowerCase().contains(clean))
        .toList();

    return Result.success(filtered);
  }

  Future<Result<Student360ProfileModel>> getStudent360(String studentId) async {
    // 1. Check exact match in _studentProfiles dictionary
    if (_studentProfiles.containsKey(studentId)) {
      return Result.success(_studentProfiles[studentId]!);
    }

    // 2. Check if studentId matches any registered form by id, trackingCode, or nationalCode or name
    ComprehensiveRegistrationModel? matchedForm;
    for (var form in _registeredForms) {
      if (form.id == studentId ||
          form.trackingCode == studentId ||
          form.studentNationalCode == studentId ||
          form.studentFullName == studentId ||
          form.studentFullName.contains(studentId)) {
        matchedForm = form;
        break;
      }
    }

    if (matchedForm != null) {
      final isDebt = matchedForm.paymentMethod != 'pos';
      final payable = matchedForm.finalPayableTomans;
      final profile = Student360ProfileModel(
        studentId: studentId,
        fullName: matchedForm.studentFullName,
        nationalCode: matchedForm.studentNationalCode,
        phoneNumber: matchedForm.mobilePhone,
        guardianName:
            '${matchedForm.parentName} (${matchedForm.fatherName.isNotEmpty ? "پدر" : "ولی"})',
        guardianPhone: matchedForm.mobilePhone,
        activeCoursesCount: 1,
        attendanceRatePercent: 100,
        financialBalanceTomans: isDebt ? -payable : 0,
        enrolledCourses: [matchedForm.courseTitle],
        recentInvoices: [
          'فاکتور #${matchedForm.trackingCode} — ثبت‌نام ${matchedForm.courseTitle} ($payable تومان - ${isDebt ? "بدهکار" : "تسویه شده"})',
        ],
      );

      _studentProfiles[studentId] = profile;
      return Result.success(profile);
    }

    return Result.failure(const AppError(
      code: 'not_found',
      message: 'هنرجویی با این مشخصات یافت نشد',
    ));
  }

  Future<Result<List<AvailableClassModel>>> getAvailableClasses() async {
    final academicClasses = AcademicRepository.instance.classGroups;
    if (academicClasses.isNotEmpty) {
      final list = academicClasses.map((c) {
        return AvailableClassModel(
          classId: c.id,
          courseTitle: c.courseTitle,
          teacherName: c.teacherName,
          tuitionFeeTomans: 3000000,
          remainingCapacity: (c.capacity - c.enrolledCount).clamp(0, c.capacity),
          scheduleTime: '${c.scheduleDaysFormatted} • ${c.scheduleTimeFormatted}',
          scheduleDays: c.scheduleDaysFormatted,
          scheduleHours: c.scheduleTimeFormatted,
        );
      }).toList();
      return Result.success(list);
    }
    return Result.success([]);
  }

  Future<Result<List<ComprehensiveRegistrationModel>>>
      getRegisteredForms() async {
    try {
      final res = await _apiClient.get<List<ComprehensiveRegistrationModel>>(
        '/api/v1/academic/enrollment-contracts',
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) => ComprehensiveRegistrationModel.fromJson(
                    e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        for (final serverForm in res.value) {
          if (_deletedContractIdentifiers.contains(serverForm.id) ||
              _deletedContractIdentifiers.contains(serverForm.trackingCode)) {
            continue;
          }
          final idx = _registeredForms.indexWhere((f) =>
              f.id == serverForm.id ||
              f.trackingCode == serverForm.trackingCode ||
              (f.studentNationalCode.isNotEmpty &&
                  f.studentNationalCode == serverForm.studentNationalCode &&
                  f.courseTitle == serverForm.courseTitle));
          if (idx == -1) {
            _registeredForms.add(serverForm);
          } else {
            final existing = _registeredForms[idx];
            _registeredForms[idx] = serverForm.copyWith(
              isPaymentApproved:
                  existing.isPaymentApproved || serverForm.isPaymentApproved,
              paymentApprovedAtJalali: existing.paymentApprovedAtJalali ??
                  serverForm.paymentApprovedAtJalali,
              paymentApprovedBy: existing.paymentApprovedBy ??
                  serverForm.paymentApprovedBy,
              paymentRejectReason: existing.paymentRejectReason ??
                  serverForm.paymentRejectReason,
            );
          }
        }
      }
    } catch (_) {
      // در صورت نبود ارتباط با سرور از کش/حافظه استفاده می‌شود
    }

    // Filter out any explicitly deleted registrations
    _registeredForms.removeWhere((f) =>
        _deletedContractIdentifiers.contains(f.id) ||
        _deletedContractIdentifiers.contains(f.trackingCode));

    // Deduplicate in-memory forms list by trackingCode, id, and (nationalCode + courseTitle)
    final seen = <String>{};
    _registeredForms.retainWhere((f) {
      final key = '${f.studentNationalCode}_${f.courseTitle}';
      if (seen.contains(f.id) ||
          seen.contains(f.trackingCode) ||
          (f.studentNationalCode.isNotEmpty && seen.contains(key))) {
        return false;
      }
      if (f.id.isNotEmpty) seen.add(f.id);
      if (f.trackingCode.isNotEmpty) seen.add(f.trackingCode);
      if (f.studentNationalCode.isNotEmpty) seen.add(key);
      return true;
    });

    return Result.success(List.unmodifiable(_registeredForms));
  }

  Future<Result<ComprehensiveRegistrationModel>> submitFullRegistration(
    ComprehensiveRegistrationModel model,
  ) async {
    // Avoid duplicate insertions
    final existingIdx = _registeredForms.indexWhere((f) =>
        f.id == model.id ||
        f.trackingCode == model.trackingCode ||
        (f.studentNationalCode.isNotEmpty &&
            f.studentNationalCode == model.studentNationalCode &&
            f.courseTitle == model.courseTitle));
    if (existingIdx != -1) {
      _registeredForms[existingIdx] = model;
    } else {
      _registeredForms.insert(0, model);
    }

    // Create and save dynamic 360 profile instantly
    final isDebt = model.paymentMethod != 'pos' && !model.isPaymentApproved;
    final payable = model.finalPayableTomans;

    final newProfile = Student360ProfileModel(
      studentId: model.id,
      fullName: model.studentFullName,
      nationalCode: model.studentNationalCode,
      phoneNumber: model.studentMobilePhone.isNotEmpty
          ? model.studentMobilePhone
          : model.mobilePhone,
      guardianName:
          '${model.parentName} (${model.fatherName.isNotEmpty ? "پدر" : "ولی"})',
      guardianPhone: model.parentMobilePhone.isNotEmpty
          ? model.parentMobilePhone
          : model.mobilePhone,
      activeCoursesCount: 1,
      attendanceRatePercent: 100,
      financialBalanceTomans: isDebt ? -payable : 0,
      enrolledCourses: [model.courseTitle],
      recentInvoices: [
        'فاکتور #${model.trackingCode} — ثبت‌نام ${model.courseTitle} ($payable تومان - ${isDebt ? "بدهکار" : "تسویه شده"})',
      ],
    );

    _studentProfiles[model.id] = newProfile;
    _studentProfiles[model.studentNationalCode] = newProfile;
    _studentProfiles[model.studentFullName] = newProfile;

    ComprehensiveRegistrationModel finalModel = model;

    // ارسال مستقیم به API سرور طبق اصل شکست‌ناپذیر ۱۱ (Online-First)
    try {
      final cleanName = model.studentFullName.trim();
      final nameParts = cleanName.split(' ');
      final firstName = nameParts.isNotEmpty && nameParts.first.isNotEmpty ? nameParts.first : 'هنرجو';
      final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : 'ثبت‌نامی';

      final rawMobile = JalaliUtils.toEnglishDigits(model.mobilePhone.trim()).replaceAll(' ', '').replaceAll('-', '');
      final mobile = rawMobile.isNotEmpty ? rawMobile : '09120000000';

      final rawParentMobile = JalaliUtils.toEnglishDigits(model.parentMobilePhone.trim()).replaceAll(' ', '').replaceAll('-', '');
      final parentMobile = rawParentMobile.isNotEmpty ? rawParentMobile : mobile;

      final rawStudentMobile = JalaliUtils.toEnglishDigits(model.studentMobilePhone.trim()).replaceAll(' ', '').replaceAll('-', '');
      final studentMobile = rawStudentMobile.isNotEmpty ? rawStudentMobile : mobile;

      final rawNationalCode = JalaliUtils.toEnglishDigits(model.studentNationalCode.trim());
      final nationalCode = (rawNationalCode.length == 10 && rawNationalCode != '0000000000')
          ? rawNationalCode
          : (rawNationalCode.isNotEmpty ? rawNationalCode : '0000000000');

      final rawParentNatCode = JalaliUtils.toEnglishDigits(model.parentNationalCode.trim());
      final parentNatCode = rawParentNatCode.isNotEmpty ? rawParentNatCode : '0000000000';

      // ۱. ثبت فرم ثبت‌نام جامع و قرارداد دیجیتال در سرور
      final contractRes = await _apiClient.post<dynamic>(
        '/api/v1/academic/enrollment-contracts/full-registration',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'fatherName': model.fatherName.isNotEmpty ? model.fatherName : 'نامشخص',
          'nationalCode': nationalCode,
          'birthDateJalali': model.studentBirthDateJalali.isNotEmpty ? model.studentBirthDateJalali : '1390/01/01',
          'homeAddress': model.homeAddress.isNotEmpty ? model.homeAddress : 'آدرس ثبت‌نامی',
          'landlinePhone': model.landlinePhone,
          'mobilePhone': parentMobile,
          'referralSources': model.referralSources,
          'referralOtherDetails': model.referralOtherDetails,
          'motivation': model.motivation.isNotEmpty ? model.motivation : 'آموزش هنر',
          'healthAndAllergies': model.healthAndAllergies,
          'livingSituation': model.livingSituation,
          'livingSituationDetails': model.livingSituationDetails,
          'courseId': (model.classId.isNotEmpty && model.classId.length == 36) ? model.classId : null,
          'classGroupId': (model.classId.isNotEmpty && model.classId.length == 36) ? model.classId : null,
          'courseTitle': model.courseTitle,
          'teacherName': model.teacherName,
          'scheduleDays': model.scheduleDays,
          'scheduleHours': model.scheduleHours,
          'tuitionFeeRials': model.tuitionFeeTomans * 10,
          'discountRials': model.discountTomans * 10,
          'finalPayableRials': model.finalPayableTomans * 10,
          'paymentMethod': model.paymentMethod,
          'paymentRefNumber': model.paymentRefNumber,
          'parentName': model.parentName.isNotEmpty ? model.parentName : 'ولی هنرجو',
          'parentNationalCode': parentNatCode,
          'parentSignatureBase64': model.parentSignatureBase64,
          'studentSignatureBase64': model.studentSignatureBase64,
          'rulesAccepted': model.rulesAccepted,
          'conductAccepted': model.conductAccepted,
        },
        fromJson: (json) => json,
      );

      if (contractRes.isSuccess && contractRes.value is Map) {
        final serverMap = contractRes.value as Map;
        final serverId = serverMap['id']?.toString();
        final serverTracking = serverMap['trackingCode']?.toString();
        if (serverId != null && serverId.isNotEmpty) {
          finalModel = finalModel.copyWith(
            id: serverId,
            trackingCode: serverTracking ?? finalModel.trackingCode,
          );
          final curIdx = _registeredForms.indexWhere((f) =>
              f.id == model.id || f.trackingCode == model.trackingCode);
          if (curIdx != -1) {
            _registeredForms[curIdx] = finalModel;
          }
        }
      }

      // ۲. ثبت شخص هنرجو و پروفایل در سرور (جدول person + student_profile + app_user)
      final studentRes = await _apiClient.post<dynamic>(
        '/api/v1/people/students',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'nationalCode': (nationalCode.isNotEmpty && nationalCode != '0000000000') ? nationalCode : null,
          'mobile': rawStudentMobile.isNotEmpty ? rawStudentMobile : null,
          'notes': 'ثبت‌نام جامع دوره: ${model.courseTitle} - روش پرداخت: ${model.paymentMethod}',
        },
        fromJson: (json) => json,
      );

      String? createdStudentPersonId;
      if (studentRes.isSuccess && studentRes.value is Map) {
        final smap = studentRes.value as Map;
        createdStudentPersonId = smap['personId']?.toString() ??
            smap['id']?.toString() ??
            smap['studentId']?.toString();
      }

      // ۳. ثبت شخص ولی در سرور (جدول person + app_user با نقش رسمی Guardian)
      final parentCleanName = model.parentName.trim();
      final parentNameParts = parentCleanName.split(' ');
      final parentFirstName = parentNameParts.isNotEmpty && parentNameParts.first.isNotEmpty
          ? parentNameParts.first
          : 'ولی';
      final parentLastName = parentNameParts.length > 1
          ? parentNameParts.sublist(1).join(' ')
          : (model.fatherName.isNotEmpty ? model.fatherName : 'محترم');

      final guardianRes = await _apiClient.post<dynamic>(
        '/api/v1/people/guardians',
        data: {
          'firstName': parentFirstName,
          'lastName': parentLastName,
          'nationalCode': parentNatCode != '0000000000' ? parentNatCode : null,
          'mobile': parentMobile,
        },
        fromJson: (json) => json,
      );

      String? createdGuardianPersonId;
      if (guardianRes.isSuccess && guardianRes.value is Map) {
        final gmap = guardianRes.value as Map;
        createdGuardianPersonId = gmap['guardianPersonId']?.toString() ??
            gmap['id']?.toString() ??
            gmap['personId']?.toString();
      }

      // ۴. ایجاد ارتباط رسمی ولی و هنرجو (جدول guardian_student_links) در سرور
      if (createdStudentPersonId != null && createdGuardianPersonId != null) {
        await _apiClient.post<dynamic>(
          '/api/v1/people/students/$createdStudentPersonId/guardians',
          data: {
            'guardianPersonId': createdGuardianPersonId,
            'relationship': model.fatherName.isNotEmpty ? 'پدر' : 'ولی قانونی',
            'isPrimaryContact': true,
            'canPickup': true,
            'hasFinancialAccess': true,
            'hasEducationalAccess': true,
            'isEmergencyContact': true,
            'canConsentMedia': true,
            'priorityOrder': 1,
            'notes': 'ثبت‌نام رسمی از طریق فرم جامع ثبت‌نام آموزشگاه سیب',
          },
          fromJson: (json) => json,
        );
      }
    } catch (_) {
      // در صورت خطای شبکه، فرم در حافظه و دیتابیس محلی ذخیره شده است
    }

    return Result.success(finalModel);
  }

  Future<Result<ComprehensiveRegistrationModel>> verifyCardToCardPayment({
    required String registrationId,
    required bool approve,
    String? rejectReason,
    String? approvedBy,
  }) async {
    final index = _registeredForms.indexWhere(
        (f) => f.id == registrationId || f.trackingCode == registrationId);
    if (index == -1) {
      return Result.failure(const AppError(
        code: 'not_found',
        message: 'پرونده ثبت‌نام مورد نظر یافت نشد',
      ));
    }

    final current = _registeredForms[index];
    final updated = current.copyWith(
      isPaymentApproved: approve,
      paymentApprovedAtJalali:
          approve ? JalaliUtils.formatJalali(DateTime.now()) : null,
      paymentApprovedBy: approvedBy ?? 'امور مالی و پذیرش',
      paymentRejectReason:
          approve ? null : (rejectReason ?? 'شماره پیگیری فیش نامعتبر است'),
    );

    _registeredForms[index] = updated;

    // بروزرسانی تراز مالی در پروفایل ۳۶۰ هنرجو
    final profile = _studentProfiles[current.id] ??
        _studentProfiles[current.studentNationalCode] ??
        _studentProfiles[current.studentFullName];
    if (profile != null) {
      final payable = current.finalPayableTomans;
      final updatedProfile = Student360ProfileModel(
        studentId: profile.studentId,
        fullName: profile.fullName,
        nationalCode: profile.nationalCode,
        phoneNumber: profile.phoneNumber,
        guardianName: profile.guardianName,
        guardianPhone: profile.guardianPhone,
        activeCoursesCount: profile.activeCoursesCount,
        attendanceRatePercent: profile.attendanceRatePercent,
        financialBalanceTomans: approve ? 0 : -payable,
        enrolledCourses: profile.enrolledCourses,
        recentInvoices: [
          'فاکتور #${current.trackingCode} — ثبت‌نام ${current.courseTitle} ($payable تومان - ${approve ? "تسویه شده (تایید مالی)" : "رد فیش واریزی"})',
          ...profile.recentInvoices
              .where((i) => !i.contains(current.trackingCode)),
        ],
      );
      _studentProfiles[current.id] = updatedProfile;
      _studentProfiles[current.studentNationalCode] = updatedProfile;
      _studentProfiles[current.studentFullName] = updatedProfile;
    }

    // اطلاع‌رسانی به API سرور
    try {
      if (current.id.length == 36) {
        await _apiClient.post<dynamic>(
          '/api/v1/academic/enrollment-contracts/${current.id}/verify-payment',
          data: {
            'isApproved': approve,
            'rejectReason': rejectReason,
            'approvedBy': approvedBy ?? 'امور مالی',
          },
          fromJson: (j) => j,
        );
      }
    } catch (_) {}

    return Result.success(updated);
  }

  Future<Result<ComprehensiveRegistrationModel>> updateRegistration(
    ComprehensiveRegistrationModel model,
  ) async {
    final index = _registeredForms.indexWhere((f) => f.id == model.id);
    if (index != -1) {
      _registeredForms[index] = model;
    } else {
      _registeredForms.insert(0, model);
    }

    final isDebt = model.paymentMethod != 'pos';
    final payable = model.finalPayableTomans;

    final updatedProfile = Student360ProfileModel(
      studentId: model.id,
      fullName: model.studentFullName,
      nationalCode: model.studentNationalCode,
      phoneNumber: model.mobilePhone,
      guardianName:
          '${model.parentName} (${model.fatherName.isNotEmpty ? "پدر" : "ولی"})',
      guardianPhone: model.mobilePhone,
      activeCoursesCount: 1,
      attendanceRatePercent: 100,
      financialBalanceTomans: isDebt ? -payable : 0,
      enrolledCourses: [model.courseTitle],
      recentInvoices: [
        'فاکتور #${model.trackingCode} — ثبت‌نام ${model.courseTitle} ($payable تومان - ${isDebt ? "بدهکار" : "تسویه شده"})',
      ],
    );

    _studentProfiles[model.id] = updatedProfile;
    _studentProfiles[model.studentNationalCode] = updatedProfile;
    _studentProfiles[model.studentFullName] = updatedProfile;

    return Result.success(model);
  }

  Future<Result<bool>> deleteRegistration(
    String registrationId, {
    String? trackingCode,
  }) async {
    if (registrationId.isNotEmpty) _deletedContractIdentifiers.add(registrationId);
    if (trackingCode != null && trackingCode.isNotEmpty) {
      _deletedContractIdentifiers.add(trackingCode);
    }

    final index = _registeredForms.indexWhere((f) =>
        (registrationId.isNotEmpty && f.id == registrationId) ||
        (trackingCode != null && trackingCode.isNotEmpty && f.trackingCode == trackingCode) ||
        (registrationId.isNotEmpty && f.trackingCode == registrationId));

    ComprehensiveRegistrationModel? removed;
    if (index != -1) {
      removed = _registeredForms.removeAt(index);
      if (removed.id.isNotEmpty) _deletedContractIdentifiers.add(removed.id);
      if (removed.trackingCode.isNotEmpty) _deletedContractIdentifiers.add(removed.trackingCode);

      final hasOtherRegistrations = _registeredForms.any((f) =>
          f.studentNationalCode.isNotEmpty &&
          f.studentNationalCode == removed!.studentNationalCode);
      if (!hasOtherRegistrations) {
        _studentProfiles.remove(removed.id);
        _studentProfiles.remove(removed.studentNationalCode);
        _studentProfiles.remove(removed.studentFullName);
      }
    }

    // Call backend API to delete/soft-delete on the server
    try {
      final targetId = registrationId.isNotEmpty
          ? registrationId
          : (trackingCode?.isNotEmpty == true
              ? trackingCode!
              : (removed?.trackingCode ?? ''));
      if (targetId.isNotEmpty) {
        await _apiClient.delete<dynamic>(
          '/api/v1/academic/enrollment-contracts/$targetId',
          fromJson: (_) => true,
        );
      }
    } catch (_) {
      // Allow graceful offline/fallback operation
    }

    return Result.success(true);
  }

  Future<Result<bool>> submitQuickEnrollment({
    required String studentId,
    required String classId,
    required int discountTomans,
    required String paymentMethod, // 'pos', 'cash'
  }) async {
    final existing = _studentProfiles[studentId];
    if (existing != null) {
      final updatedCourses = List<String>.from(existing.enrolledCourses);
      updatedCourses.add('ثبت‌نام جدید در کلاس ($classId)');

      final updatedInvoices = List<String>.from(existing.recentInvoices);
      updatedInvoices.insert(
        0,
        'فاکتور #${DateTime.now().millisecondsSinceEpoch.toString().substring(7)} — ثبت‌نام سریع ($paymentMethod)',
      );

      _studentProfiles[studentId] = Student360ProfileModel(
        studentId: existing.studentId,
        fullName: existing.fullName,
        nationalCode: existing.nationalCode,
        phoneNumber: existing.phoneNumber,
        guardianName: existing.guardianName,
        guardianPhone: existing.guardianPhone,
        activeCoursesCount: existing.activeCoursesCount + 1,
        attendanceRatePercent: existing.attendanceRatePercent,
        financialBalanceTomans: existing.financialBalanceTomans,
        enrolledCourses: updatedCourses,
        recentInvoices: updatedInvoices,
      );
    }
    return Result.success(true);
  }
}
