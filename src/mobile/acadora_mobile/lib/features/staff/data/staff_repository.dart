import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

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
}

class StaffRepository {
  final ApiClient _apiClient;
  final List<ComprehensiveRegistrationModel> _registeredForms = [];
  final Map<String, Student360ProfileModel> _studentProfiles = {};

  StaffRepository(this._apiClient) {
    // Seed distinct dynamic student profiles
    _studentProfiles['std-101'] = Student360ProfileModel(
      studentId: 'std-101',
      fullName: 'آوا کاظمی',
      nationalCode: '۰۰۱۲۳۴۵۶۷۸',
      phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
      guardianName: 'علیرضا کاظمی (پدر)',
      guardianPhone: '۰۹۱۲۱۱۱۰۰۰۱',
      activeCoursesCount: 2,
      attendanceRatePercent: 96,
      financialBalanceTomans: -1200000,
      enrolledCourses: [
        'طراحی کاراکتر و تصویرسازی دیجیتال پیشرفته',
        'کارگاه انیمیشن دو بعدی',
      ],
      recentInvoices: [
        'فاکتور #۱۰۲ — قسط دوم شهریه تابستان (۱,۲۰۰,۰۰۰ تومان - در انتظار)',
        'فاکتور #۱۰۱ — ثبت‌نام دوره جامع (۲,۵۰۰,۰۰۰ تومان - پرداخت شده)',
      ],
    );

    _studentProfiles['std-102'] = Student360ProfileModel(
      studentId: 'std-102',
      fullName: 'امیرعلی کاظمی',
      nationalCode: '۰۰۲۳۳۴۴۵۵۶',
      phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
      guardianName: 'علیرضا کاظمی (پدر)',
      guardianPhone: '۰۹۱۲۱۱۱۰۰۰۱',
      activeCoursesCount: 1,
      attendanceRatePercent: 100,
      financialBalanceTomans: 0,
      enrolledCourses: [
        'مبانی نقاشی و رنگ‌آمیزی کودکان',
      ],
      recentInvoices: [
        'فاکتور #۱۰۳ — ثبت‌نام ترم پاییز (۱,۸۰۰,۰۰۰ تومان - تسویه شده)',
      ],
    );

    _studentProfiles['std-103'] = Student360ProfileModel(
      studentId: 'std-103',
      fullName: 'سارا محمدی',
      nationalCode: '۰۰۳۴۴۵۵۶۶۷',
      phoneNumber: '۰۹۱۲۵۵۵۶۶۷۷',
      guardianName: 'مریم ابراهیمی (مادر)',
      guardianPhone: '۰۹۱۲۵۵۵۶۶۷۷',
      activeCoursesCount: 1,
      attendanceRatePercent: 90,
      financialBalanceTomans: -2600000,
      enrolledCourses: [
        'کارگاه رنگ، لعاب و مجسمه‌سازی کودکان',
      ],
      recentInvoices: [
        'فاکتور #۱۰۴ — شهریه کارگاه مجسمه‌سازی (۲,۶۰۰,۰۰۰ تومان - بدهکار)',
      ],
    );

    _studentProfiles['std-104'] = Student360ProfileModel(
      studentId: 'std-104',
      fullName: 'کیان پارسا',
      nationalCode: '۰۰۴۵۵۶۶۷۷۸',
      phoneNumber: '۰۹۱۲۷۷۷۸۸۹۹',
      guardianName: 'رضا پارسا (پدر)',
      guardianPhone: '۰۹۱۲۷۷۷۸۸۹۹',
      activeCoursesCount: 1,
      attendanceRatePercent: 94,
      financialBalanceTomans: 0,
      enrolledCourses: [
        'دوره برنامه‌نویسی پایتون و توسعه بازی برای نوجوانان',
      ],
      recentInvoices: [
        'فاکتور #۱۰۵ — پرداخت کامل دوره پایتون (۳,۵۰۰,۰۰۰ تومان - تسویه)',
      ],
    );

    // Seed initial registration form matching آوا کاظمی
    _registeredForms.add(
      ComprehensiveRegistrationModel(
        id: 'reg-1405-01',
        trackingCode: 'REG-1405-8A9C12',
        studentFullName: 'آوا کاظمی',
        fatherName: 'علیرضا',
        studentNationalCode: '۰۰۱۲۳۴۵۶۷۸',
        studentBirthDateJalali: '۱۳۹۲/۰۴/۱۵',
        homeAddress: 'تهران، خیابان ولیعصر، بالاتر از میدان ونک، کوچه شادمان، پلاک ۱۲',
        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
        mobilePhone: '۰۹۱۲۱۱۱۰۰۰۱',
        referralSources: ['اینستاگرام', 'نزدیکی به منزل'],
        motivation: 'علاقه شدید به هنر کاراکترسازی و تصویرسازی انیمیشن دو بعدی',
        healthAndAllergies: 'عدم حساسیت به رنگ‌های پایه آب و آکریلیک، سلامت کامل',
        livingSituation: 'پدر و مادر',
        classId: 'cls-1',
        courseTitle: 'کارگاه انیمیشن دو بعدی و طراحی حرکت',
        teacherName: 'استاد مهدی نادری',
        scheduleDays: 'پنج‌شنبه‌ها',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
        tuitionFeeTomans: 3200000,
        discountTomans: 200000,
        finalPayableTomans: 3000000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-778899',
        parentName: 'علیرضا کاظمی',
        parentNationalCode: '۰۰۱۴۴۵۵۶۶۷',
        parentSignatureBase64: 'data:image/png;base64,mockSignatureAva',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'c4ca4238a0b923820dcc509a6f75849b29e083ee3026e10757a3e7a9b0c1d2e3',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۵',
      ),
    );
  }

  Future<Result<List<SearchResultItem>>> searchOmni(String query) async {
    final clean = query.trim().toLowerCase();

    final List<SearchResultItem> allItems = [];

    // Add all registered profiles dynamically
    for (var entry in _studentProfiles.entries) {
      final p = entry.value;
      allItems.add(
        SearchResultItem(
          id: p.studentId,
          title: p.fullName,
          subtitle: 'هنرجو • کد ملی: ${p.nationalCode} • ${p.phoneNumber}',
          type: SearchResultType.student,
        ),
      );
    }

    // Add items from registered forms if not present
    for (var form in _registeredForms) {
      if (!allItems.any((item) => item.id == form.id || item.title == form.studentFullName)) {
        allItems.add(
          SearchResultItem(
            id: form.id,
            title: form.studentFullName,
            subtitle: 'هنرجوی ثبت‌نامی • کد پیگیری: ${form.trackingCode} • ${form.mobilePhone}',
            type: SearchResultType.student,
          ),
        );
      }
    }

    // Add guardians, teachers, classes
    allItems.addAll([
      SearchResultItem(
        id: 'grd-101',
        title: 'مهندس علیرضا کاظمی',
        subtitle: 'ولی دانش‌آموز (پدر آوا و امیرعلی) • ۰۹۱۲۱۱۱۰۰۰۱',
        type: SearchResultType.guardian,
      ),
      SearchResultItem(
        id: 'tch-101',
        title: 'استاد نیلوفر حسینی',
        subtitle: 'مدرس • کارگاه رنگ و خلاقیت کودکان • ۰۹۱۲۳۳۳۴۴۴۴',
        type: SearchResultType.teacher,
      ),
      SearchResultItem(
        id: 'cls-101',
        title: 'کارگاه تصویرسازی دیجیتال پیشرفته (آتلیه ۲)',
        subtitle: 'کلاس • روزهای زوج ۱۶:۰۰ الی ۱۸:۰۰ • ظرفیت: ۲ نفر خالی',
        type: SearchResultType.courseClass,
      ),
    ]);

    if (clean.isEmpty) {
      return Result.success(allItems);
    }

    final filtered = allItems
        .where((i) => i.title.toLowerCase().contains(clean) || i.subtitle.toLowerCase().contains(clean))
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
        guardianName: '${matchedForm.parentName} (${matchedForm.fatherName.isNotEmpty ? "پدر" : "ولی"})',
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

    // 3. Fallback dynamically for searched studentId rather than hardcoded static object
    final String studentName = studentId.startsWith('std-') ? 'هنرجوی کد $studentId' : studentId;
    final fallbackProfile = Student360ProfileModel(
      studentId: studentId,
      fullName: studentName,
      nationalCode: '۰۰۱${studentId.hashCode.abs().toString().padLeft(7, "0").substring(0, 7)}',
      phoneNumber: '۰۹۱۲۰۰۰۰۰۰۰',
      guardianName: 'ولی ثبت شده',
      guardianPhone: '۰۹۱۲۰۰۰۰۰۰۰',
      activeCoursesCount: 1,
      attendanceRatePercent: 95,
      financialBalanceTomans: 0,
      enrolledCourses: ['دوره آموزشی فعال'],
      recentInvoices: ['فاکتور #۱۰۱ — ثبت‌نام دوره (تسویه شده)'],
    );

    return Result.success(fallbackProfile);
  }

  Future<Result<List<AvailableClassModel>>> getAvailableClasses() async {
    return Result.success([
      AvailableClassModel(
        classId: 'cls-1',
        courseTitle: 'کارگاه انیمیشن دو بعدی و طراحی حرکت',
        teacherName: 'استاد مهدی نادری',
        tuitionFeeTomans: 3200000,
        remainingCapacity: 4,
        scheduleTime: 'پنج‌شنبه‌ها • ۱۰:۰۰ الی ۱۲:۰۰ (سایت ۱)',
        scheduleDays: 'پنج‌شنبه‌ها',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
      ),
      AvailableClassModel(
        classId: 'cls-2',
        courseTitle: 'نقاشی دیجیتال مفهومی (Concept Art)',
        teacherName: 'استاد علیرضا کاظمی',
        tuitionFeeTomans: 3800000,
        remainingCapacity: 2,
        scheduleTime: 'روزهای زوج • ۱۸:۳۰ الی ۲۰:۳۰ (آتلیه ۲)',
        scheduleDays: 'روزهای زوج (شنبه، دوشنبه، چهارشنبه)',
        scheduleHours: '۱۸:۳۰ الی ۲۰:۳۰',
      ),
      AvailableClassModel(
        classId: 'cls-3',
        courseTitle: 'کارگاه رنگ، لعاب و مجسمه‌سازی کودکان',
        teacherName: 'استاد نیلوفر حسینی',
        tuitionFeeTomans: 2600000,
        remainingCapacity: 5,
        scheduleTime: 'سه‌شنبه‌ها • ۱۶:۰۰ الی ۱۸:۰۰ (کارگاه هنر)',
        scheduleDays: 'سه‌شنبه‌ها',
        scheduleHours: '۱۶:۰۰ الی ۱۸:۰۰',
      ),
      AvailableClassModel(
        classId: 'cls-4',
        courseTitle: 'مبانی طراحی چهره و فیگوراتیو',
        teacherName: 'استاد سپیده رضوانی',
        tuitionFeeTomans: 2900000,
        remainingCapacity: 3,
        scheduleTime: 'یکشنبه و سه‌شنبه • ۱۷:۰۰ الی ۱۹:۰۰ (آتلیه ۱)',
        scheduleDays: 'یکشنبه و سه‌شنبه',
        scheduleHours: '۱۷:۰۰ الی ۱۹:۰۰',
      ),
    ]);
  }

  Future<Result<List<ComprehensiveRegistrationModel>>> getRegisteredForms() async {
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
      guardianName: '${model.parentName} (${model.fatherName.isNotEmpty ? "پدر" : "ولی"})',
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

    return Result.success(model);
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
