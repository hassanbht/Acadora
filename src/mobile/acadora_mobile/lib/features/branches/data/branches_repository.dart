import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final branchesRepositoryProvider = Provider<BranchesRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return BranchesRepository(apiClient);
});

class BranchModel {
  final String branchId;
  final String name; // 'شعبه مرکزی ونک', 'شعبه سعادت‌آباد', 'شعبه نیاوران', 'شعبه مجازی/آنلاین'
  final String address;
  final String phone;
  final int roomsCount;
  final int activeClassesCount;
  final bool isCurrent;

  BranchModel({
    required this.branchId,
    required this.name,
    required this.address,
    required this.phone,
    required this.roomsCount,
    required this.activeClassesCount,
    this.isCurrent = false,
  });

  BranchModel copyWith({
    bool? isCurrent,
  }) {
    return BranchModel(
      branchId: branchId,
      name: name,
      address: address,
      phone: phone,
      roomsCount: roomsCount,
      activeClassesCount: activeClassesCount,
      isCurrent: isCurrent ?? this.isCurrent,
    );
  }
}

class RoomScheduleModel {
  final String roomId;
  final String roomName; // 'آتلیه طراحی و نقاشی ۱', 'کارگاه سفال و مجسمه‌سازی', 'سایت انیمیشن و کامپیوتر', 'استودیو صدا و موسیقی'
  final int capacity;
  final String? currentClassTitle;
  final String? instructorName;
  final String timeSlotJalali;
  final String status; // 'in_session', 'available', 'cleaning'

  RoomScheduleModel({
    required this.roomId,
    required this.roomName,
    required this.capacity,
    this.currentClassTitle,
    this.instructorName,
    required this.timeSlotJalali,
    required this.status,
  });
}

class TeacherDispatchModel {
  final String teacherId;
  final String teacherName;
  final String specialty;
  final List<String> assignedBranches;
  final String weeklyScheduleSummary;

  TeacherDispatchModel({
    required this.teacherId,
    required this.teacherName,
    required this.specialty,
    required this.assignedBranches,
    required this.weeklyScheduleSummary,
  });
}

class BranchesRepository {
  final ApiClient _apiClient;

  BranchesRepository(this._apiClient);

  static List<BranchModel> get sampleBranches => [
    BranchModel(
      branchId: 'br-01',
      name: 'شعبه مرکزی ونک',
      address: 'تهران، میدان ونک، خیابان ملاصدرا، پلاک ۴۲',
      phone: '۰۲۱-۸۸۸۸۱۰۰۰',
      roomsCount: 6,
      activeClassesCount: 14,
      isCurrent: true,
    ),
    BranchModel(
      branchId: 'br-02',
      name: 'شعبه سعادت‌آباد',
      address: 'تهران، سعادت‌آباد، میدان کاج، نبش خیابان نهم',
      phone: '۰۲۱-۲۲۰۰۵۵۰۰',
      roomsCount: 4,
      activeClassesCount: 9,
      isCurrent: false,
    ),
    BranchModel(
      branchId: 'br-03',
      name: 'شعبه نیاوران',
      address: 'تهران، نیاوران، خیابان باهنر، مجتمع آموزشی آکادورا',
      phone: '۰۲۱-۲۶۱۱۸۸۰۰',
      roomsCount: 5,
      activeClassesCount: 11,
      isCurrent: false,
    ),
    BranchModel(
      branchId: 'br-04',
      name: 'شعبه آموزش آنلاین و مجازی',
      address: 'پلتفرم آموزش آنلاین اختصاصی آکادورا (WebRTC)',
      phone: '۰۲۱-۸۸۸۸۱۰۹۹',
      roomsCount: 10,
      activeClassesCount: 22,
      isCurrent: false,
    ),
  ];

  static List<RoomScheduleModel> get sampleRoomSchedules => [
    RoomScheduleModel(
      roomId: 'rm-01',
      roomName: 'آتلیه طراحی و نقاشی ۱',
      capacity: 12,
      currentClassTitle: 'طراحی پایه و آناتومی نوجوانان',
      instructorName: 'استاد سحر علیزاده',
      timeSlotJalali: '۱۵:۰۰ الی ۱۷:۰۰',
      status: 'in_session',
    ),
    RoomScheduleModel(
      roomId: 'rm-02',
      roomName: 'سایت انیمیشن و کامپیوتر (Wacom)',
      capacity: 15,
      currentClassTitle: 'متحرک‌سازی ۲D و کانسپت آرت دیجیتال',
      instructorName: 'استاد علیرضا کاظمی',
      timeSlotJalali: '۱۷:۳۰ الی ۱۹:۳۰',
      status: 'in_session',
    ),
    RoomScheduleModel(
      roomId: 'rm-03',
      roomName: 'کارگاه سفال و مجسمه‌سازی',
      capacity: 10,
      currentClassTitle: null,
      instructorName: null,
      timeSlotJalali: 'سانس آزاد جهت تمرین هنرجویان',
      status: 'available',
    ),
    RoomScheduleModel(
      roomId: 'rm-04',
      roomName: 'استودیو صدا و دوبلاژ انیمیشن',
      capacity: 6,
      currentClassTitle: null,
      instructorName: null,
      timeSlotJalali: 'در حال ضدعفونی و نظافت تجهیزات',
      status: 'cleaning',
    ),
  ];

  Future<Result<List<BranchModel>>> getBranches() async {
    return Result.success(sampleBranches);
  }

  Future<Result<List<RoomScheduleModel>>> getRoomSchedules(String branchId) async {
    return Result.success(sampleRoomSchedules);
  }

  Future<Result<List<TeacherDispatchModel>>> getTeacherDispatches() async {
    return Result.success([
      TeacherDispatchModel(
        teacherId: 'tch-01',
        teacherName: 'استاد علیرضا کاظمی',
        specialty: 'انیمیشن و کانسپت آرت',
        assignedBranches: ['شعبه مرکزی ونک', 'شعبه سعادت‌آباد'],
        weeklyScheduleSummary: 'شنبه و دوشنبه: ونک • چهارشنبه: سعادت‌آباد',
      ),
      TeacherDispatchModel(
        teacherId: 'tch-02',
        teacherName: 'استاد سحر علیزاده',
        specialty: 'طراحی فیگوراتیو و نقاشی',
        assignedBranches: ['شعبه مرکزی ونک', 'شعبه نیاوران'],
        weeklyScheduleSummary: 'یکشنبه و سه‌شنبه: نیاوران • پنج‌شنبه: ونک',
      ),
    ]);
  }
}
