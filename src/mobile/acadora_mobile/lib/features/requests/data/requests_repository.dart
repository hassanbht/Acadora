import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';
import '../../../core/jalali_utils.dart';
import '../../academic/data/academic_repository.dart';

enum RequestStatus {
  pending,
  approved,
  rejected,
  cancelled,
}

extension RequestStatusX on RequestStatus {
  String get titlePersian {
    switch (this) {
      case RequestStatus.pending:
        return 'در انتظار بررسی';
      case RequestStatus.approved:
        return 'تایید شده';
      case RequestStatus.rejected:
        return 'رد شده';
      case RequestStatus.cancelled:
        return 'لغو شده توسط اولیا';
    }
  }

  Color get color {
    switch (this) {
      case RequestStatus.pending:
        return const Color(0xFFF59E0B); // Amber
      case RequestStatus.approved:
        return const Color(0xFF10B981); // Emerald
      case RequestStatus.rejected:
        return const Color(0xFFEF4444); // Red
      case RequestStatus.cancelled:
        return const Color(0xFF64748B); // Slate
    }
  }

  IconData get icon {
    switch (this) {
      case RequestStatus.pending:
        return Icons.hourglass_top_rounded;
      case RequestStatus.approved:
        return Icons.check_circle_rounded;
      case RequestStatus.rejected:
        return Icons.cancel_rounded;
      case RequestStatus.cancelled:
        return Icons.block_rounded;
    }
  }
}

// ─── مدل درخواست مرخصی / غیبت موجه ──────────────────────────────────────────
class LeaveRequestModel {
  final String id;
  final String studentId;
  final String studentName;
  final String parentId;
  final String parentName;
  final String parentPhone;
  final String classId;
  final String courseTitle;
  final String teacherName;
  final String sessionDateJalali;
  final String sessionTime;
  final int sessionNumber;
  final String reasonCategory; // 'کسالت و بیماری', 'سفر خانوادگی', 'تداخل آزمون مدرسه', 'مسائل شخصی و خانوادگی', 'سایر'
  final String description;
  final String? attachmentName;
  final RequestStatus status;
  final String? rejectionReason;
  final String? reviewerName;
  final String? reviewerNotes;
  final DateTime createdAt;
  final DateTime updatedAt;

  LeaveRequestModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.parentId,
    required this.parentName,
    this.parentPhone = '۰۹۱۲۱۱۱۰۰۰۱',
    required this.classId,
    required this.courseTitle,
    required this.teacherName,
    required this.sessionDateJalali,
    required this.sessionTime,
    required this.sessionNumber,
    required this.reasonCategory,
    required this.description,
    this.attachmentName,
    this.status = RequestStatus.pending,
    this.rejectionReason,
    this.reviewerName,
    this.reviewerNotes,
    required this.createdAt,
    required this.updatedAt,
  });

  LeaveRequestModel copyWith({
    String? courseTitle,
    String? teacherName,
    String? reasonCategory,
    String? description,
    String? sessionDateJalali,
    String? sessionTime,
    int? sessionNumber,
    String? attachmentName,
    RequestStatus? status,
    String? rejectionReason,
    String? reviewerName,
    String? reviewerNotes,
    DateTime? updatedAt,
  }) {
    return LeaveRequestModel(
      id: id,
      studentId: studentId,
      studentName: studentName,
      parentId: parentId,
      parentName: parentName,
      parentPhone: parentPhone,
      classId: classId,
      courseTitle: courseTitle ?? this.courseTitle,
      teacherName: teacherName ?? this.teacherName,
      sessionDateJalali: sessionDateJalali ?? this.sessionDateJalali,
      sessionTime: sessionTime ?? this.sessionTime,
      sessionNumber: sessionNumber ?? this.sessionNumber,
      reasonCategory: reasonCategory ?? this.reasonCategory,
      description: description ?? this.description,
      attachmentName: attachmentName ?? this.attachmentName,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      reviewerName: reviewerName ?? this.reviewerName,
      reviewerNotes: reviewerNotes ?? this.reviewerNotes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

// ─── مدل رزرو جلسه جبرانی ──────────────────────────────────────────────────
class MakeupBookingModel {
  final String id;
  final String studentId;
  final String studentName;
  final String parentId;
  final String parentName;
  final String parentPhone;
  final String sourceLeaveId;
  final String sourceCourseTitle;
  final String sourceMissedDateJalali;
  final String targetClassId;
  final String targetCourseTitle;
  final String targetTeacherName;
  final String targetRoomName;
  final String targetDateJalali;
  final String targetTime;
  final String notes;
  final RequestStatus status;
  final String? rejectionReason;
  final String? reviewerName;
  final DateTime createdAt;
  final DateTime updatedAt;

  MakeupBookingModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.parentId,
    required this.parentName,
    this.parentPhone = '۰۹۱۲۱۱۱۰۰۰۱',
    required this.sourceLeaveId,
    required this.sourceCourseTitle,
    required this.sourceMissedDateJalali,
    required this.targetClassId,
    required this.targetCourseTitle,
    required this.targetTeacherName,
    required this.targetRoomName,
    required this.targetDateJalali,
    required this.targetTime,
    required this.notes,
    this.status = RequestStatus.pending,
    this.rejectionReason,
    this.reviewerName,
    required this.createdAt,
    required this.updatedAt,
  });

  MakeupBookingModel copyWith({
    String? targetClassId,
    String? targetCourseTitle,
    String? targetTeacherName,
    String? targetRoomName,
    String? targetDateJalali,
    String? targetTime,
    String? notes,
    RequestStatus? status,
    String? rejectionReason,
    String? reviewerName,
    DateTime? updatedAt,
  }) {
    return MakeupBookingModel(
      id: id,
      studentId: studentId,
      studentName: studentName,
      parentId: parentId,
      parentName: parentName,
      parentPhone: parentPhone,
      sourceLeaveId: sourceLeaveId,
      sourceCourseTitle: sourceCourseTitle,
      sourceMissedDateJalali: sourceMissedDateJalali,
      targetClassId: targetClassId ?? this.targetClassId,
      targetCourseTitle: targetCourseTitle ?? this.targetCourseTitle,
      targetTeacherName: targetTeacherName ?? this.targetTeacherName,
      targetRoomName: targetRoomName ?? this.targetRoomName,
      targetDateJalali: targetDateJalali ?? this.targetDateJalali,
      targetTime: targetTime ?? this.targetTime,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      reviewerName: reviewerName ?? this.reviewerName,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

// ─── مدل سانس‌های موازی و جبرانی در دسترس ──────────────────────────────────────
class AvailableMakeupSlotModel {
  final String classId;
  final String courseTitle;
  final String teacherName;
  final String roomName;
  final String dayName;
  final String dateJalali;
  final String timeRange;
  final int remainingCapacity;

  AvailableMakeupSlotModel({
    required this.classId,
    required this.courseTitle,
    required this.teacherName,
    required this.roomName,
    required this.dayName,
    required this.dateJalali,
    required this.timeRange,
    required this.remainingCapacity,
  });
}

// ─── مخزن مرکزی درخواست‌های مرخصی و جلسات جبرانی ─────────────────────────────
final requestsRepositoryProvider = Provider<RequestsRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  RequestsRepository.instance.setApiClient(client);
  return RequestsRepository.instance;
});

class RequestsRepository extends ChangeNotifier {
  static final RequestsRepository instance = RequestsRepository._();
  RequestsRepository._();

  ApiClient? _apiClient;
  final List<LeaveRequestModel> _leaveRequests = [];
  final List<MakeupBookingModel> _makeupBookings = [];

  List<LeaveRequestModel> get leaveRequests => List.unmodifiable(_leaveRequests);
  List<MakeupBookingModel> get makeupBookings => List.unmodifiable(_makeupBookings);

  void setApiClient(ApiClient client) {
    _apiClient = client;
  }

  static String _ensureValidGuid(String? val) {
    if (val == null || val.isEmpty) return '00000000-0000-0000-0000-000000000000';
    final uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (uuidRegex.hasMatch(val)) return val;
    return '11111111-1111-1111-1111-111111111111';
  }

  Future<void> fetchRequestsFromApi() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient!.get<dynamic>(
        '/api/v1/forms/requests/my-requests',
        fromJson: (json) => json,
      );
      if (res.isSuccess && res.value != null) {
        final rawList = res.value is List ? (res.value as List) : [];
        if (rawList.isNotEmpty) {
          _leaveRequests.clear();
          for (final item in rawList) {
            final id = item['id']?.toString() ?? '';
            final reqType = item['requestType']?.toString() ?? 'درخواست';
            final reason = item['reason']?.toString() ?? '';
            final statusStr = item['status']?.toString() ?? 'Pending';
            final decNotes = item['decisionNotes']?.toString();
            final createdStr = item['createdAtUtc']?.toString();
            final created = createdStr != null ? DateTime.tryParse(createdStr) ?? DateTime.now() : DateTime.now();

            RequestStatus status = RequestStatus.pending;
            if (statusStr.toLowerCase() == 'approved') status = RequestStatus.approved;
            if (statusStr.toLowerCase() == 'rejected') status = RequestStatus.rejected;
            if (statusStr.toLowerCase() == 'cancelled') status = RequestStatus.cancelled;

            final jalali = '${created.year}/${created.month}/${created.day}';

            _leaveRequests.add(LeaveRequestModel(
              id: id,
              studentId: item['studentPersonId']?.toString() ?? '',
              studentName: 'هنرجو',
              parentId: item['guardianPersonId']?.toString() ?? '',
              parentName: 'اولیا',
              classId: item['classGroupId']?.toString() ?? '',
              courseTitle: reqType,
              teacherName: 'آموزشگاه',
              sessionDateJalali: jalali,
              sessionTime: 'مشخص‌شده در سامانه',
              sessionNumber: 1,
              reasonCategory: reqType,
              description: reason,
              status: status,
              reviewerNotes: decNotes,
              createdAt: created,
              updatedAt: created,
            ));
          }
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  void resetForTesting() {
    _leaveRequests.clear();
    _makeupBookings.clear();
    notifyListeners();
  }

  void seedForTesting({
    List<LeaveRequestModel>? leaveRequests,
    List<MakeupBookingModel>? makeupBookings,
  }) {
    resetForTesting();
    if (leaveRequests != null) _leaveRequests.addAll(leaveRequests);
    if (makeupBookings != null) _makeupBookings.addAll(makeupBookings);
    notifyListeners();
  }

  // سانس‌های موازی و فعال برای جلسات جبرانی
  List<AvailableMakeupSlotModel> getAvailableMakeupSlots(String courseIdOrTitle) {
    final classes = AcademicRepository.instance.classGroups;
    return classes.map((cg) {
      final rem = cg.capacity - cg.enrolledCount;
      final scheduleText = '${cg.scheduleDaysFormatted} (${cg.scheduleTimeFormatted})';
      return AvailableMakeupSlotModel(
        classId: cg.id,
        courseTitle: cg.courseTitle,
        teacherName: cg.teacherName,
        roomName: cg.roomName,
        dayName: cg.schedulePatterns.isNotEmpty ? cg.schedulePatterns.first.dayName : 'برنامه هفتگی',
        dateJalali: 'جلسه بعدی',
        timeRange: scheduleText,
        remainingCapacity: rem > 0 ? rem : 0,
      );
    }).where((slot) {
      if (courseIdOrTitle.isEmpty) return true;
      return slot.courseTitle.contains(courseIdOrTitle) || slot.classId == courseIdOrTitle;
    }).toList();
  }

  // ─── عملیات درخواست‌های مرخصی ─────────────────────────────────────────────
  Future<Result<LeaveRequestModel>> createLeaveRequest(LeaveRequestModel request) async {
    _leaveRequests.insert(0, request);
    notifyListeners();

    if (_apiClient != null) {
      try {
        final payload = {
          'studentPersonId': _ensureValidGuid(request.studentId),
          'guardianPersonId': _ensureValidGuid(request.parentId),
          'requestType': 1, // ExcusedAbsence
          'reason': '${request.reasonCategory}: ${request.description}',
          'classGroupId': _ensureValidGuid(request.classId),
        };
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/submit',
          data: payload,
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync leave request to API: $e');
      }
    }

    return Result.success(request);
  }

  Future<Result<LeaveRequestModel>> updateLeaveRequest(LeaveRequestModel request) async {
    final idx = _leaveRequests.indexWhere((r) => r.id == request.id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'درخواست مرخصی یافت نشد'));
    }

    // بررسی قانون دامنه: فقط درخواست‌های معوق قابل ویرایش‌اند
    if (_leaveRequests[idx].status != RequestStatus.pending) {
      return Result.failure(AppError(
        code: 'immutable_status',
        message: 'تنها درخواست‌های در انتظار بررسی قابل ویرایش می‌باشند',
      ));
    }

    _leaveRequests[idx] = request;
    notifyListeners();
    return Result.success(request);
  }

  Future<Result<bool>> cancelLeaveRequest(String id) async {
    final idx = _leaveRequests.indexWhere((r) => r.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'درخواست مرخصی یافت نشد'));
    }

    if (_leaveRequests[idx].status != RequestStatus.pending) {
      return Result.failure(AppError(
        code: 'immutable_status',
        message: 'تنها درخواست‌های در انتظار بررسی قابل لغو می‌باشند',
      ));
    }

    _leaveRequests[idx] = _leaveRequests[idx].copyWith(status: RequestStatus.cancelled);
    notifyListeners();
    return Result.success(true);
  }

  Future<Result<LeaveRequestModel>> approveLeaveRequest(
    String id, {
    required String reviewerName,
    String? reviewerNotes,
  }) async {
    final idx = _leaveRequests.indexWhere((r) => r.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'درخواست مرخصی یافت نشد'));
    }

    final updated = _leaveRequests[idx].copyWith(
      status: RequestStatus.approved,
      reviewerName: reviewerName,
      reviewerNotes: reviewerNotes ?? 'با درخواست مرخصی موافقت گردید و اعتبار جبرانی منظور شد.',
    );
    _leaveRequests[idx] = updated;
    notifyListeners();

    if (_apiClient != null && id.contains('-')) {
      try {
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/$id/approve',
          data: {
            'staffPersonId': '11111111-1111-1111-1111-111111111111',
            'notes': reviewerNotes ?? 'تایید شد',
          },
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync approve to API: $e');
      }
    }

    return Result.success(updated);
  }

  Future<Result<LeaveRequestModel>> rejectLeaveRequest(
    String id, {
    required String reviewerName,
    required String reason,
  }) async {
    final idx = _leaveRequests.indexWhere((r) => r.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'درخواست مرخصی یافت نشد'));
    }

    final updated = _leaveRequests[idx].copyWith(
      status: RequestStatus.rejected,
      reviewerName: reviewerName,
      rejectionReason: reason,
    );
    _leaveRequests[idx] = updated;
    notifyListeners();

    if (_apiClient != null && id.contains('-')) {
      try {
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/$id/reject',
          data: {
            'staffPersonId': '11111111-1111-1111-1111-111111111111',
            'rejectionReason': reason,
          },
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync reject to API: $e');
      }
    }

    return Result.success(updated);
  }

  // ─── عملیات رزرو جلسات جبرانی ─────────────────────────────────────────────
  Future<Result<MakeupBookingModel>> createMakeupBooking(MakeupBookingModel booking) async {
    _makeupBookings.insert(0, booking);
    notifyListeners();

    if (_apiClient != null) {
      try {
        final payload = {
          'studentPersonId': _ensureValidGuid(booking.studentId),
          'guardianPersonId': _ensureValidGuid(booking.parentId),
          'requestType': 2, // MakeupBooking
          'reason': 'رزرو جبرانی: ${booking.targetCourseTitle} - ${booking.targetDateJalali} ${booking.targetTime} - ${booking.notes}',
          'classGroupId': _ensureValidGuid(booking.targetClassId),
        };
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/submit',
          data: payload,
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync makeup booking to API: $e');
      }
    }

    return Result.success(booking);
  }

  Future<Result<MakeupBookingModel>> updateMakeupBooking(MakeupBookingModel booking) async {
    final idx = _makeupBookings.indexWhere((b) => b.id == booking.id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'رزرو جلسه جبرانی یافت نشد'));
    }

    // بررسی قانون دامنه: فقط رزروهای معوق قابل ویرایش‌اند
    if (_makeupBookings[idx].status != RequestStatus.pending) {
      return Result.failure(AppError(
        code: 'immutable_status',
        message: 'تنها رزروهای در انتظار بررسی قبل از تایید قابل ویرایش می‌باشند',
      ));
    }

    _makeupBookings[idx] = booking;
    notifyListeners();
    return Result.success(booking);
  }

  Future<Result<bool>> cancelMakeupBooking(String id) async {
    final idx = _makeupBookings.indexWhere((b) => b.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'رزرو جلسه جبرانی یافت نشد'));
    }

    if (_makeupBookings[idx].status != RequestStatus.pending) {
      return Result.failure(AppError(
        code: 'immutable_status',
        message: 'تنها رزروهای در انتظار بررسی قابل لغو می‌باشند',
      ));
    }

    _makeupBookings[idx] = _makeupBookings[idx].copyWith(status: RequestStatus.cancelled);
    notifyListeners();
    return Result.success(true);
  }

  Future<Result<MakeupBookingModel>> approveMakeupBooking(
    String id, {
    required String reviewerName,
  }) async {
    final idx = _makeupBookings.indexWhere((b) => b.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'رزرو جبرانی یافت نشد'));
    }

    final updated = _makeupBookings[idx].copyWith(
      status: RequestStatus.approved,
      reviewerName: reviewerName,
    );
    _makeupBookings[idx] = updated;
    notifyListeners();

    if (_apiClient != null && id.contains('-')) {
      try {
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/$id/approve',
          data: {
            'staffPersonId': '11111111-1111-1111-1111-111111111111',
            'notes': 'جلسه جبرانی تایید شد',
          },
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync approve to API: $e');
      }
    }

    return Result.success(updated);
  }

  Future<Result<MakeupBookingModel>> rejectMakeupBooking(
    String id, {
    required String reviewerName,
    required String reason,
  }) async {
    final idx = _makeupBookings.indexWhere((b) => b.id == id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'رزرو جبرانی یافت نشد'));
    }

    final updated = _makeupBookings[idx].copyWith(
      status: RequestStatus.rejected,
      reviewerName: reviewerName,
      rejectionReason: reason,
    );
    _makeupBookings[idx] = updated;
    notifyListeners();

    if (_apiClient != null && id.contains('-')) {
      try {
        await _apiClient!.post<dynamic>(
          '/api/v1/forms/requests/$id/reject',
          data: {
            'staffPersonId': '11111111-1111-1111-1111-111111111111',
            'rejectionReason': reason,
          },
          fromJson: (json) => json,
        );
      } catch (e) {
        debugPrint('Failed to sync reject to API: $e');
      }
    }

    return Result.success(updated);
  }
}
