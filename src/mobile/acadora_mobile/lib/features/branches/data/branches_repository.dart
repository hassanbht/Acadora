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
  final String name; // 'شعبه مرکزی', 'شعبه مجازی/آنلاین'
  final String address;
  final String phone;
  final String code;
  final bool isActive;
  final int roomsCount;
  final int activeClassesCount;
  final bool isCurrent;
  final bool isOnline;

  BranchModel({
    required this.branchId,
    required this.name,
    required this.address,
    required this.phone,
    this.code = '',
    this.isActive = true,
    required this.roomsCount,
    required this.activeClassesCount,
    this.isCurrent = false,
    this.isOnline = false,
  });

  factory BranchModel.fromJson(Map<String, dynamic> json) {
    return BranchModel(
      branchId: (json['id'] ?? json['branchId']).toString(),
      name: json['name'] as String? ?? '',
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      code: json['code'] as String? ?? '',
      isActive: json['isActive'] as bool? ?? true,
      roomsCount: (json['roomsCount'] as num?)?.toInt() ?? 0,
      activeClassesCount: (json['activeClassesCount'] as num?)?.toInt() ?? 0,
      isCurrent: json['isCurrent'] as bool? ?? false,
      isOnline: json['isOnline'] as bool? ?? false,
    );
  }

  BranchModel copyWith({
    String? branchId,
    String? name,
    String? address,
    String? phone,
    String? code,
    bool? isActive,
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
      code: code ?? this.code,
      isActive: isActive ?? this.isActive,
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
  final String
      roomName; // 'اتاق طراحی و نقاشی ۱', 'کارگاه سفال و مجسمه‌سازی', 'سایت انیمیشن و کامپیوتر', 'استودیو صدا و موسیقی'
  final String
      roomType; // 'art_studio', 'digital_lab', 'pottery_workshop', 'voice_studio', 'general_class'
  final String code;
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
    this.code = '',
    required this.capacity,
    this.currentClassTitle,
    this.instructorName,
    required this.timeSlotJalali,
    required this.status,
  });

  factory RoomScheduleModel.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'Standard';
    return RoomScheduleModel(
      roomId: (json['id'] ?? json['roomId']).toString(),
      branchId: (json['branchId'] ?? '').toString(),
      roomName: json['name'] as String? ?? '',
      roomType: _mapRoomType(type),
      code: json['code'] as String? ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      timeSlotJalali: 'آماده تخصیص سانس',
      status: (json['isActive'] as bool? ?? true) ? 'available' : 'cleaning',
    );
  }

  /// Maps backend RoomType (enum string) to the app's local type slug.
  static String _mapRoomType(String type) {
    switch (type) {
      case 'ComputerLab':
        return 'digital_lab';
      case 'ArtStudio':
        return 'art_studio';
      case 'MusicRoom':
        return 'voice_studio';
      case 'Workshop':
        return 'pottery_workshop';
      case 'Standard':
      default:
        return 'general_class';
    }
  }

  /// Maps app type slug back to the backend RoomType enum.
  static String toApiRoomType(String type) {
    switch (type) {
      case 'digital_lab':
        return 'ComputerLab';
      case 'art_studio':
        return 'ArtStudio';
      case 'voice_studio':
        return 'MusicRoom';
      case 'pottery_workshop':
        return 'Workshop';
      case 'general_class':
      default:
        return 'Standard';
    }
  }

  RoomScheduleModel copyWith({
    String? roomId,
    String? branchId,
    String? roomName,
    String? roomType,
    String? code,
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
      code: code ?? this.code,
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

  // Static test helpers (only used in tests/screens that need local data)
  static List<BranchModel> get sampleBranches => [
        BranchModel(
          branchId: 'br-01',
          name: 'شعبه مرکزی',
          address: 'رشت،میدان معلم',
          phone: '۰1313133333',
          code: 'BR-01',
          isActive: true,
          roomsCount: 6,
          activeClassesCount: 14,
          isCurrent: true,
        ),
        BranchModel(
          branchId: 'br-02',
          name: 'شعبه سعادت‌آباد',
          address: 'تهران، سعادت‌آباد، میدان کاج، نبش خیابان نهم',
          phone: '۰۲۱-۲۲۰۰۵۵۰۰',
          code: 'BR-02',
          isActive: true,
          roomsCount: 4,
          activeClassesCount: 9,
          isCurrent: false,
        ),
        BranchModel(
          branchId: 'br-03',
          name: 'شعبه نیاوران',
          address: 'تهران، نیاوران، خیابان باهنر، مجتمع آموزشی آکادورا',
          phone: '۰۲۱-۲۶۱۱۸۸۰۰',
          code: 'BR-03',
          isActive: true,
          roomsCount: 5,
          activeClassesCount: 11,
          isCurrent: false,
        ),
        BranchModel(
          branchId: 'br-04',
          name: 'شعبه آموزش آنلاین و مجازی',
          address: 'پلتفرم آموزش آنلاین اختصاصی آکادورا (WebRTC)',
          phone: '۰۲۱-۸۸۸۸۱۰۹۹',
          code: 'BR-OL',
          isActive: true,
          roomsCount: 10,
          activeClassesCount: 22,
          isCurrent: false,
          isOnline: true,
        ),
      ];

  static List<RoomScheduleModel> get sampleRoomSchedules => [
        RoomScheduleModel(
          roomId: 'rm-01',
          roomName: 'اتاق طراحی و نقاشی ۱',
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
      ];

  // Mutable lists for in-memory operations and invariant checks (test-only)
  static final List<BranchModel> _branchesStore = [];
  static final List<RoomScheduleModel> _roomsStore = [];
  static final List<TeacherDispatchModel> _dispatchesStore = [];

  static void resetForTesting() {
    _branchesStore.clear();
    _roomsStore.clear();
    _dispatchesStore.clear();
  }

  static void seedForTesting({
    List<BranchModel>? branches,
    List<RoomScheduleModel>? rooms,
    List<TeacherDispatchModel>? dispatches,
  }) {
    resetForTesting();
    if (branches != null) _branchesStore.addAll(branches);
    if (rooms != null) _roomsStore.addAll(rooms);
    if (dispatches != null) _dispatchesStore.addAll(dispatches);
  }

  Future<Result<List<BranchModel>>> getBranches() async {
    final result = await _apiClient.get(
      ApiEndpoints.branches,
      fromJson: (json) {
        final list = json as List<dynamic>;
        return list
            .map((e) => BranchModel.fromJson(e as Map<String, dynamic>))
            .toList();
      },
    );
    // In test mode, API returns test_offline; fall back to local store
    if (!result.isSuccess && result.error.code == 'test_offline') {
      return Result.success(List<BranchModel>.from(
          _branchesStore.isNotEmpty ? _branchesStore : sampleBranches));
    }
    return result;
  }

  Future<Result<BranchModel>> addBranch({
    required String name,
    required String address,
    required String phone,
    required String code,
    String? email,
    String? managerPersonId,
    int roomsCount = 1,
    bool isOnline = false,
  }) async {
    final effectiveCode = code.isNotEmpty
        ? code
        : (name.length >= 3 ? name.substring(0, 3).toUpperCase() : 'BR');
    final payload = {
      'name': name,
      'code': effectiveCode,
      'address': address,
      'phone': phone,
      'email': email,
      'managerPersonId': managerPersonId,
    };
    final result = await _apiClient.post(
      ApiEndpoints.adminBranches,
      data: payload,
      fromJson: (json) => BranchModel.fromJson(json as Map<String, dynamic>),
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      final newBranch = BranchModel(
        branchId: 'br-${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        address: address,
        phone: phone,
        code: effectiveCode,
        roomsCount: roomsCount,
        activeClassesCount: 0,
        isCurrent: _branchesStore.isEmpty,
        isOnline: isOnline,
      );
      _branchesStore.add(newBranch);
      return Result.success(newBranch);
    }
    return result;
  }

  Future<Result<BranchModel>> updateBranch(BranchModel updated) async {
    final payload = {
      'name': updated.name,
      'code': updated.code.isNotEmpty
          ? updated.code
          : (updated.name.length >= 3
              ? updated.name.substring(0, 3).toUpperCase()
              : 'BR'),
      'address': updated.address,
      'phone': updated.phone,
      'email': null, // optional
      'managerPersonId': null, // optional
    };
    final result = await _apiClient.put(
      ApiEndpoints.branchDetail(updated.branchId),
      data: payload,
      fromJson: (json) => BranchModel.fromJson(json as Map<String, dynamic>),
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      final index =
          _branchesStore.indexWhere((b) => b.branchId == updated.branchId);
      if (index >= 0) {
        _branchesStore[index] = updated;
      }
      return Result.success(updated);
    }
    return result;
  }

  /// Invariant Rule: حذف فیزیکی ممنوع / شعبه با کلاس‌های فعال قابل حذف نیست
  Future<Result<bool>> deleteBranch(String branchId) async {
    final result = await _apiClient.delete(
      ApiEndpoints.branchDetail(branchId),
      fromJson: (json) => true,
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      _branchesStore.removeWhere((b) => b.branchId == branchId);
      return Result.success(true);
    }
    return result;
  }

  // --- ROOMS ---

  Future<Result<List<RoomScheduleModel>>> getRoomSchedules(
      String branchId) async {
    final result = await _apiClient.get(
      ApiEndpoints.branchRooms(branchId),
      fromJson: (json) {
        final list = json as List<dynamic>;
        return list
            .map((e) => RoomScheduleModel.fromJson(e as Map<String, dynamic>))
            .toList();
      },
    );
    // In test mode, API returns test_offline; fall back to local store
    if (!result.isSuccess && result.error.code == 'test_offline') {
      return Result.success(List<RoomScheduleModel>.from(
          _roomsStore.isNotEmpty ? _roomsStore : sampleRoomSchedules));
    }
    return result;
  }

  Future<Result<RoomScheduleModel>> addRoom({
    required String branchId,
    required String roomName,
    required String roomType,
    required int capacity,
    String code = '',
  }) async {
    final effectiveCode = code.trim().isNotEmpty
        ? (code.trim().length > 32
            ? code.trim().substring(0, 32)
            : code.trim().toUpperCase())
        : 'RM-${DateTime.now().millisecondsSinceEpoch % 1000000}';
    final payload = {
      'name': roomName,
      'code': effectiveCode,
      'capacity': capacity,
      'type': RoomScheduleModel.toApiRoomType(roomType),
    };
    final result = await _apiClient.post(
      ApiEndpoints.branchRooms(branchId),
      data: payload,
      fromJson: (json) =>
          RoomScheduleModel.fromJson(json as Map<String, dynamic>),
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      final newRoom = RoomScheduleModel(
        roomId: 'rm-${DateTime.now().millisecondsSinceEpoch}',
        branchId: branchId,
        roomName: roomName,
        roomType: roomType,
        code: effectiveCode,
        capacity: capacity,
        timeSlotJalali: 'آماده تخصیص سانس',
        status: 'available',
      );
      _roomsStore.add(newRoom);
      return Result.success(newRoom);
    }
    return result;
  }

  Future<Result<RoomScheduleModel>> updateRoom(
      RoomScheduleModel updated) async {
    final effectiveCode = updated.code.isEmpty
        ? updated.roomName.replaceAll(' ', '').toUpperCase()
        : updated.code.toUpperCase();
    final payload = {
      'name': updated.roomName,
      'code': effectiveCode,
      'capacity': updated.capacity,
      'type': RoomScheduleModel.toApiRoomType(updated.roomType),
    };
    final result = await _apiClient.put(
      ApiEndpoints.branchRoomDetail(updated.branchId, updated.roomId),
      data: payload,
      fromJson: (json) =>
          RoomScheduleModel.fromJson(json as Map<String, dynamic>),
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      final index = _roomsStore.indexWhere((r) => r.roomId == updated.roomId);
      if (index >= 0) {
        _roomsStore[index] = updated;
      }
      return Result.success(updated);
    }
    return result;
  }

  /// Invariant Rule: اتاق‌ای که کلاس در جریان دارد یا سانس فعال دارد حذف نمی‌شود
  Future<Result<bool>> deleteRoom(String branchId, String roomId) async {
    final result = await _apiClient.delete(
      ApiEndpoints.branchRoomDetail(branchId, roomId),
      fromJson: (json) => true,
    );
    if (!result.isSuccess && result.error.code == 'test_offline') {
      _roomsStore.removeWhere((r) => r.roomId == roomId);
      return Result.success(true);
    }
    return result;
  }

  // --- TEACHER DISPATCH (keep local for now, no API endpoints yet) ---

  static void resetDispatchesForTesting() {
    _dispatchesStore.clear();
  }

  static void seedDispatchesForTesting(List<TeacherDispatchModel>? dispatches) {
    resetDispatchesForTesting();
    if (dispatches != null) _dispatchesStore.addAll(dispatches);
  }

  Future<Result<List<TeacherDispatchModel>>> getTeacherDispatches() async {
    return Result.success(List.from(_dispatchesStore));
  }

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
