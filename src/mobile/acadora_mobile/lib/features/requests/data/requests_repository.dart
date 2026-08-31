import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';
import '../../../core/jalali_utils.dart';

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
  return RequestsRepository.instance;
});

class RequestsRepository extends ChangeNotifier {
  static final RequestsRepository instance = RequestsRepository._();
  RequestsRepository._() {
    _initSampleData();
  }

  final List<LeaveRequestModel> _leaveRequests = [];
  final List<MakeupBookingModel> _makeupBookings = [];

  List<LeaveRequestModel> get leaveRequests => List.unmodifiable(_leaveRequests);
  List<MakeupBookingModel> get makeupBookings => List.unmodifiable(_makeupBookings);

  void _initSampleData() {
    final now = DateTime.now();

    _leaveRequests.addAll([
      LeaveRequestModel(
        id: 'leave-101',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        parentId: 'parent-01',
        parentName: 'علیرضا کاظمی (ولی دانش‌آموز)',
        parentPhone: '۰۹۱۲۱۱۱۰۰۰۱',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        teacherName: 'استاد علیرضا کاظمی',
        sessionDateJalali: '۱۴۰۵/۰۶/۱۸',
        sessionTime: '۱۶:۰۰ الی ۱۸:۰۰',
        sessionNumber: 5,
        reasonCategory: 'کسالت و بیماری',
        description: 'به علت سرماخوردگی شدید و توصیه پزشک امکان حضور در جلسه ۵ وجود ندارد.',
        attachmentName: 'medical_cert_14050618.pdf',
        status: RequestStatus.approved,
        reviewerName: 'سارا احمدی (منشی آموزشگاه)',
        reviewerNotes: 'با مرخصی موافقت گردید و ۱ جلسه اعتبار جبرانی اختصاص یافت.',
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      LeaveRequestModel(
        id: 'leave-102',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        parentId: 'parent-01',
        parentName: 'علیرضا کاظمی (ولی دانش‌آموز)',
        parentPhone: '۰۹۱۲۱۱۱۰۰۰۱',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        teacherName: 'استاد علیرضا کاظمی',
        sessionDateJalali: '۱۴۰۵/۰۶/۲۵',
        sessionTime: '۱۶:۰۰ الی ۱۸:۰۰',
        sessionNumber: 7,
        reasonCategory: 'سفر خانوادگی',
        description: 'سفر ضروری خانوادگی به مشهد مقدس.',
        status: RequestStatus.pending,
        createdAt: now.subtract(const Duration(hours: 3)),
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
      LeaveRequestModel(
        id: 'leave-103',
        studentId: 'child-2',
        studentName: 'امیرعلی کاظمی',
        parentId: 'parent-01',
        parentName: 'علیرضا کاظمی (ولی دانش‌آموز)',
        parentPhone: '۰۹۱۲۱۱۱۰۰۰۱',
        classId: 'cls-102',
        courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
        teacherName: 'استاد مریم شریفی',
        sessionDateJalali: '۱۴۰۵/۰۶/۲۲',
        sessionTime: '۱۷:۰۰ الی ۱۹:۰۰',
        sessionNumber: 3,
        reasonCategory: 'تداخل آزمون مدرسه',
        description: 'امتحان میان‌ترم زبان انگلیسی در همان ساعت.',
        status: RequestStatus.pending,
        createdAt: now.subtract(const Duration(hours: 1)),
        updatedAt: now.subtract(const Duration(hours: 1)),
      ),
    ]);

    _makeupBookings.addAll([
      MakeupBookingModel(
        id: 'mkp-201',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        parentId: 'parent-01',
        parentName: 'علیرضا کاظمی (ولی دانش‌آموز)',
        parentPhone: '۰۹۱۲۱۱۱۰۰۰۱',
        sourceLeaveId: 'leave-101',
        sourceCourseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        sourceMissedDateJalali: '۱۴۰۵/۰۶/۱۸',
        targetClassId: 'cls-101-B',
        targetCourseTitle: 'کلاس تصویرسازی دیجیتال (گروه موازی B)',
        targetTeacherName: 'استاد علیرضا کاظمی',
        targetRoomName: 'آتلیه دیجیتال ۲',
        targetDateJalali: '۱۴۰۵/۰۶/۲۹',
        targetTime: '۱۶:۰۰ الی ۱۸:۰۰',
        notes: 'هماهنگ‌شده با استاد جهت حضور به عنوان مهمان جبرانی.',
        status: RequestStatus.pending,
        createdAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
    ]);
  }

  // سانس‌های موازی و فعال برای جلسات جبرانی
  List<AvailableMakeupSlotModel> getAvailableMakeupSlots(String courseIdOrTitle) {
    return [
      AvailableMakeupSlotModel(
        classId: 'cls-101-B',
        courseTitle: 'کلاس تصویرسازی دیجیتال (گروه موازی B)',
        teacherName: 'استاد علیرضا کاظمی',
        roomName: 'آتلیه دیجیتال ۲',
        dayName: 'پنج‌شنبه',
        dateJalali: '۱۴۰۵/۰۶/۲۹',
        timeRange: '۱۶:۰۰ الی ۱۸:۰۰',
        remainingCapacity: 4,
      ),
      AvailableMakeupSlotModel(
        classId: 'cls-101-C',
        courseTitle: 'کارگاه تصویرسازی و مت‌پینتینگ (گروه C)',
        teacherName: 'استاد نیلوفر حسینی',
        roomName: 'کارگاه هنر و لعاب',
        dayName: 'جمعه',
        dateJalali: '۱۴۰۵/۰۶/۳۰',
        timeRange: '۱۰:۰۰ الی ۱۲:۰۰',
        remainingCapacity: 2,
      ),
      AvailableMakeupSlotModel(
        classId: 'cls-102-B',
        courseTitle: 'کارگاه ساخت انیمیشن ۲D (گروه موازی)',
        teacherName: 'استاد مریم شریفی',
        roomName: 'آتلیه انیمیشن ۲',
        dayName: 'دوشنبه',
        dateJalali: '۱۴۰۵/۰۷/۰۱',
        timeRange: '۱۷:۰۰ الی ۱۹:۰۰',
        remainingCapacity: 3,
      ),
    ];
  }

  // ─── عملیات درخواست‌های مرخصی ─────────────────────────────────────────────
  Future<Result<LeaveRequestModel>> createLeaveRequest(LeaveRequestModel request) async {
    _leaveRequests.insert(0, request);
    notifyListeners();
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
    return Result.success(updated);
  }

  // ─── عملیات رزرو جلسات جبرانی ─────────────────────────────────────────────
  Future<Result<MakeupBookingModel>> createMakeupBooking(MakeupBookingModel booking) async {
    _makeupBookings.insert(0, booking);
    notifyListeners();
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
    return Result.success(updated);
  }
}
