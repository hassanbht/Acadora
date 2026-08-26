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

  AvailableClassModel({
    required this.classId,
    required this.courseTitle,
    required this.teacherName,
    required this.tuitionFeeTomans,
    required this.remainingCapacity,
    required this.scheduleTime,
  });
}

class StaffRepository {
  final ApiClient _apiClient;

  StaffRepository(this._apiClient);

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
        financialBalanceTomans: -1200000, // ۱,۲۰۰,۰۰۰ تومان بدهی قسط سررسید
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
      ),
      AvailableClassModel(
        classId: 'cls-2',
        courseTitle: 'نقاشی دیجیتال مفهومی (Concept Art)',
        teacherName: 'استاد علیرضا کاظمی',
        tuitionFeeTomans: 3800000,
        remainingCapacity: 2,
        scheduleTime: 'روزهای زوج • ۱۸:۳۰ الی ۲۰:۳۰ (آتلیه ۲)',
      ),
    ]);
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
