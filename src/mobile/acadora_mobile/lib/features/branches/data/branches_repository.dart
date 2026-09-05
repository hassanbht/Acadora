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
  final bool isOnline;

  BranchModel({
    required this.branchId,
    required this.name,
    required this.address,
    required this.phone,
    required this.roomsCount,
    required this.activeClassesCount,
    this.isCurrent = false,
    this.isOnline = false,
  });

  BranchModel copyWith({
    String? branchId,
    String? name,
    String? address,
    String? phone,
    int? roomsCount,
    int? activeClassesCount,
    bool? isCurrent,
    bool? isOnline,
  }) {
    return BranchModel(
      branchId: branchId ?? this.branchId,
      name: name ?? this.name,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      roomsCount: roomsCount ?? this.roomsCount,
      activeClassesCount: activeClassesCount ?? this.activeClassesCount,
      isCurrent: isCurrent ?? this.isCurrent,
      isOnline: isOnline ?? this.isOnline,
    );
  }
}

class RoomScheduleModel {
  final String roomId;
  final String branchId;
  final String roomName; // 'آتلیه طراحی و نقاشی ۱', 'کارگاه سفال و مجسمه‌سازی', 'سایت انیمیشن و کامپیوتر', 'استودیو صدا و موسیقی'
  final String roomType; // 'art_studio', 'digital_lab', 'pottery_workshop', 'voice_studio', 'general_class'
  final int capacity;
  final String? currentClassTitle;
  final String? instructorName;
  final String timeSlotJalali;
  final String status; // 'in_session', 'available', 'cleaning'

  RoomScheduleModel({
    required this.roomId,
    this.branchId = 'br-01',
    required this.roomName,
    this.roomType = 'art_studio',
    required this.capacity,
    this.currentClassTitle,
    this.instructorName,
    required this.timeSlotJalali,
    required this.status,
  });

  RoomScheduleModel copyWith({
    String? roomId,
    String? branchId,
    String? roomName,
    String? roomType,
    int? capacity,
    String? currentClassTitle,
    String? instructorName,
    String? timeSlotJalali,
    String? status,
  }) {
    return RoomScheduleModel(
      roomId: roomId ?? this.roomId,
      branchId: branchId ?? this.branchId,
      roomName: roomName ?? this.roomName,
      roomType: roomType ?? this.roomType,
      capacity: capacity ?? this.capacity,
      currentClassTitle: currentClassTitle ?? this.currentClassTitle,
      instructorName: instructorName ?? this.instructorName,
      timeSlotJalali: timeSlotJalali ?? this.timeSlotJalali,
      status: status ?? this.status,
    );
  }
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
      isOnline: true,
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

  // Mutable lists for in-memory operations and invariant checks
  static final List<BranchModel> _branchesStore = List.from(sampleBranches);
  static final List<RoomScheduleModel> _roomsStore = List.from(sampleRoomSchedules);
  static final List<TeacherDispatchModel> _dispatchesStore = [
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
  ];

  Future<Result<List<BranchModel>>> getBranches() async {
    return Result.success(List.from(_branchesStore));
  }

  Future<Result<List<RoomScheduleModel>>> getRoomSchedules(String branchId) async {
    return Result.success(List.from(_roomsStore));
  }

  Future<Result<List<TeacherDispatchModel>>> getTeacherDispatches() async {
    return Result.success(List.from(_dispatchesStore));
  }

  // --- BRANCH CRUD WITH INVARIANTS ---
  Future<Result<BranchModel>> addBranch({
    required String name,
    required String address,
    required String phone,
    int roomsCount = 1,
    bool isOnline = false,
  }) async {
    final newBranch = BranchModel(
      branchId: 'br-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      name: name,
      address: address,
      phone: phone,
      roomsCount: roomsCount,
      activeClassesCount: 0,
      isOnline: isOnline,
    );
    _branchesStore.add(newBranch);
    return Result.success(newBranch);
  }

  Future<Result<BranchModel>> updateBranch(BranchModel updated) async {
    final index = _branchesStore.indexWhere((b) => b.branchId == updated.branchId);
    if (index == -1) return Result.failure(const AppError(code: 'not_found', message: 'شعبه یافت نشد'));
    _branchesStore[index] = updated;
    return Result.success(updated);
  }

  /// Invariant Rule: حذف فیزیکی ممنوع / شعبه با کلاس‌های فعال قابل حذف نیست
  Future<Result<bool>> deleteBranch(String branchId) async {
    final branch = _branchesStore.firstWhere(
      (b) => b.branchId == branchId,
      orElse: () => BranchModel(branchId: '', name: '', address: '', phone: '', roomsCount: 0, activeClassesCount: 0),
    );
    if (branch.branchId.isEmpty) return Result.failure(const AppError(code: 'not_found', message: 'شعبه مورد نظر یافت نشد'));

    // Invariant check: Active classes circulation
    if (branch.activeClassesCount > 0) {
      return Result.failure(AppError(
        code: 'invariant.active_classes_exist',
        message: 'امکان حذف این شعبه وجود ندارد زیرا دارای ${branch.activeClassesCount} کلاس و گردش آموزشی فعال است. ابتدا کلاس‌ها را منتقل یا بایگانی کنید.',
      ));
    }

    _branchesStore.removeWhere((b) => b.branchId == branchId);
    return Result.success(true);
  }

  // --- ROOM / STUDIO CRUD WITH INVARIANTS ---
  Future<Result<RoomScheduleModel>> addRoom({
    required String branchId,
    required String roomName,
    required String roomType,
    required int capacity,
  }) async {
    final newRoom = RoomScheduleModel(
      roomId: 'rm-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      branchId: branchId,
      roomName: roomName,
      roomType: roomType,
      capacity: capacity,
      timeSlotJalali: 'آماده تخصیص سانس',
      status: 'available',
    );
    _roomsStore.add(newRoom);
    return Result.success(newRoom);
  }

  Future<Result<RoomScheduleModel>> updateRoom(RoomScheduleModel updated) async {
    final index = _roomsStore.indexWhere((r) => r.roomId == updated.roomId);
    if (index == -1) return Result.failure(const AppError(code: 'not_found', message: 'آتلیه یافت نشد'));
    _roomsStore[index] = updated;
    return Result.success(updated);
  }

  /// Invariant Rule: آتلیه‌ای که کلاس در جریان دارد یا سانس فعال دارد حذف نمی‌شود
  Future<Result<bool>> deleteRoom(String roomId) async {
    final room = _roomsStore.firstWhere(
      (r) => r.roomId == roomId,
      orElse: () => RoomScheduleModel(roomId: '', roomName: '', capacity: 0, timeSlotJalali: '', status: ''),
    );
    if (room.roomId.isEmpty) return Result.failure(const AppError(code: 'not_found', message: 'آتلیه مورد نظر یافت نشد'));

    if (room.currentClassTitle != null || room.status == 'in_session') {
      return Result.failure(AppError(
        code: 'invariant.room_in_use',
        message: 'امکان حذف این آتلیه وجود ندارد زیرا در حال حاضر کلاس «${room.currentClassTitle ?? "در حال برگزاری"}» در این مکان فعال است.',
      ));
    }

    _roomsStore.removeWhere((r) => r.roomId == roomId);
    return Result.success(true);
  }

  // --- TEACHER DISPATCH CRUD ---
  Future<Result<TeacherDispatchModel>> addTeacherDispatch({
    required String teacherId,
    required String teacherName,
    required String specialty,
    required List<String> assignedBranches,
    required String weeklyScheduleSummary,
  }) async {
    final newDispatch = TeacherDispatchModel(
      teacherId: teacherId,
      teacherName: teacherName,
      specialty: specialty,
      assignedBranches: assignedBranches,
      weeklyScheduleSummary: weeklyScheduleSummary,
    );
    _dispatchesStore.add(newDispatch);
    return Result.success(newDispatch);
  }

  Future<Result<bool>> deleteTeacherDispatch(String teacherId) async {
    _dispatchesStore.removeWhere((d) => d.teacherId == teacherId);
    return Result.success(true);
  }
}

