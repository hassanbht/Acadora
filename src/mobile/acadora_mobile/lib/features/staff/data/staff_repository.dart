import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  });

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
    );
  }
}

class StaffRepository {
  static StaffRepository? _instance;
  static StaffRepository get instance => _instance ??= StaffRepository(ApiClient());

  final ApiClient _apiClient;
  static final List<ComprehensiveRegistrationModel> _registeredForms = [];
  static final Map<String, Student360ProfileModel> _studentProfiles = {};

  List<ComprehensiveRegistrationModel> get registeredForms => List.unmodifiable(_registeredForms);
  Map<String, Student360ProfileModel> get studentProfiles => Map.unmodifiable(_studentProfiles);

  static void resetForTesting() {
    _registeredForms.clear();
    _studentProfiles.clear();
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
    return Result.success(List.unmodifiable(_registeredForms));
  }

  Future<Result<ComprehensiveRegistrationModel>> submitFullRegistration(
    ComprehensiveRegistrationModel model,
  ) async {
    _registeredForms.insert(0, model);

    // Create and save dynamic 360 profile instantly
    final isDebt = model.paymentMethod != 'pos';
    final payable = model.finalPayableTomans;

    final newProfile = Student360ProfileModel(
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

    _studentProfiles[model.id] = newProfile;
    _studentProfiles[model.studentNationalCode] = newProfile;
    _studentProfiles[model.studentFullName] = newProfile;

    // ارسال مستقیم به API سرور طبق اصل شکست‌ناپذیر ۱۱ (Online-First)
    try {
      final nameParts = model.studentFullName.trim().split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts.first : 'هنرجو';
      final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : 'ثبت‌نامی';
      final mobile = model.mobilePhone.isNotEmpty ? model.mobilePhone : '09120000000';

      // ۱. ثبت شخص هنرجو در سرور (جدول person + student_profile + app_user)
      await _apiClient.post<dynamic>(
        '/api/v1/people/students',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'nationalCode': model.studentNationalCode.isNotEmpty ? model.studentNationalCode : '0012345678',
          'mobile': mobile,
          'notes': 'ثبت‌نام جامع دوره: ${model.courseTitle}',
        },
        fromJson: (json) => json,
      );

      // ۲. ثبت فاکتور مالی در سرور در صورت داشتن مبلغ
      if (payable > 0) {
        await _apiClient.post<dynamic>(
          '/api/v1/finance/invoices',
          data: {
            'title': 'شهریه ثبت‌نام دوره ${model.courseTitle}',
            'amountRials': payable * 10, // تومان به ریال
            'notes': 'روش پرداخت: ${model.paymentMethod} - کد رهگیری #${model.trackingCode}',
          },
          fromJson: (json) => json,
        );
      }
    } catch (_) {
      // در صورت خطای شبکه، فرم در حافظه در دسترس است
    }

    return Result.success(model);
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

  Future<Result<bool>> deleteRegistration(String registrationId) async {
    final index = _registeredForms.indexWhere((f) => f.id == registrationId);
    if (index != -1) {
      final removed = _registeredForms.removeAt(index);
      _studentProfiles.remove(removed.id);
      _studentProfiles.remove(removed.studentNationalCode);
      _studentProfiles.remove(removed.studentFullName);
      return Result.success(true);
    }
    return Result.failure(const AppError(
      code: 'not_found',
      message: 'پرونده ثبت‌نام مورد نظر یافت نشد',
    ));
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
