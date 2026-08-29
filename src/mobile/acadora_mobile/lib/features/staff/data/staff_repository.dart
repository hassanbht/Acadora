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

  StaffRepository(this._apiClient) {
    // Seed with sample initial registration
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
    final allItems = [
      SearchResultItem(
        id: 'std-101',
        title: 'آوا کاظمی',
        subtitle: 'هنرجو • پایه پیشرفته طراحی دیجیتال • ۰۹۱۲۱۱۱۰۰۰۱',
        type: SearchResultType.student,
      ),
      SearchResultItem(
        id: 'std-102',
        title: 'امیرعلی کاظمی',
        subtitle: 'هنرجو • مبانی نقاشی کودکان • ۰۹۱۲۱۱۱۰۰۰۱',
        type: SearchResultType.student,
      ),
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
    ];

    if (clean.isEmpty) {
      return Result.success(allItems);
    }

    final filtered = allItems
        .where((i) => i.title.toLowerCase().contains(clean) || i.subtitle.toLowerCase().contains(clean))
        .toList();

    return Result.success(filtered);
  }

  Future<Result<Student360ProfileModel>> getStudent360(String studentId) async {
    return Result.success(
      Student360ProfileModel(
        studentId: studentId,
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
      ),
    );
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
    return Result.success(model);
  }

  Future<Result<bool>> submitQuickEnrollment({
    required String studentId,
    required String classId,
    required int discountTomans,
    required String paymentMethod, // 'pos', 'cash'
  }) async {
    return Result.success(true);
  }
}

