import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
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

// ─── نگاشت دلیل مرخصی بین برچسب فارسی و نام enum سرور ──────────────────────
// بک‌اند LeaveRequestReasonCategory را به‌صورت نام enum (Sickness, FamilyTravel,
// SchoolExamConflict, PersonalFamilyMatters, Other) دریافت/برمی‌گرداند.
const kLeaveReasonCategoryOptions = <({String label, String api})>[
  (label: 'کسالت و بیماری', api: 'Sickness'),
  (label: 'سفر خانوادگی', api: 'FamilyTravel'),
  (label: 'تداخل آزمون مدرسه', api: 'SchoolExamConflict'),
  (label: 'مسائل شخصی و خانوادگی', api: 'PersonalFamilyMatters'),
  (label: 'سایر', api: 'Other'),
];

String leaveReasonCategoryToApi(String label) =>
    kLeaveReasonCategoryOptions.firstWhere(
      (o) => o.label == label,
      orElse: () => kLeaveReasonCategoryOptions.last,
    ).api;

String leaveReasonCategoryToLabel(String? api) =>
    kLeaveReasonCategoryOptions.firstWhere(
      (o) => o.api == api,
      orElse: () => kLeaveReasonCategoryOptions.first,
    ).label;

// ─── مدل درخواست مرخصی / غیبت موجه ──────────────────────────────────────────
class LeaveRequestModel {
  final String id;
  final String studentId;
  final String studentName;
  final String parentId;
  final String parentName;
  final String parentPhone;
  final String classId;
  final String teacherPersonId;
  final String courseTitle;
  final String teacherName;
  final DateTime? leaveDateUtc;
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
    this.parentPhone = '',
    required this.classId,
    this.teacherPersonId = '',
    required this.courseTitle,
    required this.teacherName,
    this.leaveDateUtc,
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
    DateTime? leaveDateUtc,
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
      teacherPersonId: teacherPersonId,
      courseTitle: courseTitle ?? this.courseTitle,
      teacherName: teacherName ?? this.teacherName,
      leaveDateUtc: leaveDateUtc ?? this.leaveDateUtc,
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
    this.parentPhone = '',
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

// ─── مدل جلسه آتی کلاس جهت ثبت مرخصی ─────────────────────────────────────
class UpcomingClassSession {
  final String? sessionId;
  final String classId;
  final String courseTitle;
  final int sessionNumber;
  final DateTime date;
  final String dateJalali;
  final String dayName;
  final String time;
  final String? topic;
  final String? roomName;

  const UpcomingClassSession({
    this.sessionId,
    required this.classId,
    required this.courseTitle,
    required this.sessionNumber,
    required this.date,
    required this.dateJalali,
    required this.dayName,
    required this.time,
    this.topic,
    this.roomName,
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

  static final RegExp _uuidRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  /// Phase 6: قبلاً شناسه‌های نامعتبر با GUIDهای ساختگی (1111…/0000…) جایگزین می‌شدند و درخواست به نام
  /// شخص/کلاس دیگری ثبت می‌شد. اکنون فقط شناسه معتبر ارسال می‌شود؛ در غیر این صورت null.
  static String? _guidOrNull(String? val) {
    if (val == null || val.isEmpty) return null;
    return _uuidRegex.hasMatch(val) ? val : null;
  }

  static String? _ensureValidGuid(String? val) => _guidOrNull(val);

  static const AppError _notConnected =
      AppError(code: 'not_initialized', message: 'اتصال به سرور برقرار نیست');

  static const AppError _featureUnavailable = AppError(
      code: 'feature_unavailable',
      message: 'این عملیات هنوز به سرور متصل نیست');

  static RequestStatus _parseStatus(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'approved':
        return RequestStatus.approved;
      case 'rejected':
        return RequestStatus.rejected;
      case 'cancelled':
        return RequestStatus.cancelled;
      default:
        return RequestStatus.pending;
    }
  }

  /// Phase 6: واکشی درخواست‌های مرخصی/جبرانی اولیا از سرور. در صورت خطا Result.failure برمی‌گرداند
  /// (دیگر خطا بلعیده نمی‌شود)، فهرست خالی سرور هم جایگزین کش می‌شود (قبلاً کش کهنه باقی می‌ماند) و
  /// درخواست‌های نوع MakeupBooking در فهرست جبرانی قرار می‌گیرند (قبلاً همه در مرخصی‌ها ریخته می‌شدند).
  Future<Result<bool>> fetchRequestsFromApi() async {
    if (_apiClient == null) return Result.failure(_notConnected);
    final res = await _apiClient!.get<dynamic>(
      '/api/v1/forms/requests/my-requests',
      fromJson: (json) => json,
    );
    if (res.isFailure) return Result.failure(res.error);

    final rawList = res.value is List ? (res.value as List) : const [];
    final leaves = <LeaveRequestModel>[];
    final makeups = <MakeupBookingModel>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final id = item['id']?.toString() ?? '';
      final reqType = item['requestType']?.toString() ?? '';
      final reason = item['reason']?.toString() ?? '';
      final status = _parseStatus(item['status']?.toString());
      final decNotes = item['decisionNotes']?.toString();
      final created =
          DateTime.tryParse(item['createdAtUtc']?.toString() ?? '') ??
              DateTime.now();
      final jalali = JalaliUtils.formatJalali(created.toLocal());
      final studentId = item['studentPersonId']?.toString() ?? '';
      final guardianId = item['guardianPersonId']?.toString() ?? '';
      final classId = item['classGroupId']?.toString() ?? '';

      if (reqType == 'MakeupBooking') {
        makeups.add(MakeupBookingModel(
          id: id,
          studentId: studentId,
          studentName: '',
          parentId: guardianId,
          parentName: '',
          sourceLeaveId: '',
          sourceCourseTitle: '',
          sourceMissedDateJalali: '',
          targetClassId: classId,
          targetCourseTitle: reqType,
          targetTeacherName: '',
          targetRoomName: '',
          targetDateJalali: jalali,
          targetTime: '',
          notes: reason,
          status: status,
          rejectionReason: status == RequestStatus.rejected ? decNotes : null,
          createdAt: created,
          updatedAt: created,
        ));
      } else {
        leaves.add(LeaveRequestModel(
          id: id,
          studentId: studentId,
          studentName: '',
          parentId: guardianId,
          parentName: '',
          classId: classId,
          courseTitle: reqType,
          teacherName: '',
          sessionDateJalali: jalali,
          sessionTime: '',
          sessionNumber: 1,
          reasonCategory: reqType,
          description: reason,
          status: status,
          rejectionReason: status == RequestStatus.rejected ? decNotes : null,
          reviewerNotes: decNotes,
          createdAt: created,
          updatedAt: created,
        ));
      }
    }
    _leaveRequests
      ..clear()
      ..addAll(leaves);
    _makeupBookings
      ..clear()
      ..addAll(makeups);
    notifyListeners();
    return Result.success(true);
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

  /// واکشی یا تولید جلسات آتی یک کلاس برای انتخاب سریع در فرم‌های مرخصی
  List<UpcomingClassSession> getUpcomingSessionsForClass({
    required String classId,
    String? courseTitle,
    int count = 6,
  }) {
    final result = <UpcomingClassSession>[];
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    // ۱. بررسی تطبیق با کلاس‌های موجود در AcademicRepository
    final academicClasses = AcademicRepository.instance.classes;
    final matchingClass = academicClasses.cast<ClassGroupItem?>().firstWhere(
      (c) =>
          c != null &&
          (c.id == classId ||
              c.title == classId ||
              c.courseTitle == courseTitle ||
              (courseTitle != null && c.title == courseTitle)),
      orElse: () => null,
    );

    final title = matchingClass?.courseTitle ??
        matchingClass?.title ??
        courseTitle ??
        'کلاس آموزشی';
    final patterns = matchingClass?.schedulePatterns ??
        const <ClassSchedulePatternModel>[];

    // اگر کلاس دارای الگوهای زمان‌بندی هفتگی باشد
    if (patterns.isNotEmpty) {
      var currentJ = Jalali.now();
      int sessionNum = 1;

      // تلاش برای تخمین شماره جلسه بر اساس تاریخ شروع
      if (matchingClass != null && matchingClass.startDateJalali.isNotEmpty) {
        final startDate =
            JalaliUtils.tryParseJalali(matchingClass.startDateJalali);
        if (startDate != null && startDate.isBefore(now)) {
          final diffDays = now.difference(startDate).inDays;
          final weeklySessions = patterns.length.clamp(1, 7);
          final passedWeeks = (diffDays / 7).floor();
          sessionNum = (passedWeeks * weeklySessions) + 1;
        }
      }

      int checkedDays = 0;
      while (result.length < count && checkedDays < 70) {
        final currentWeekDay = (currentJ.weekDay - 1) % 7; // شنبه=۰ تا جمعه=۶
        for (final p in patterns) {
          if (p.dayOfWeek == currentWeekDay) {
            final dt = currentJ.toDateTime();
            if (!dt.isBefore(todayStart)) {
              final jalaliStr =
                  '${JalaliUtils.toPersianDigits(currentJ.year.toString())}/${JalaliUtils.toPersianDigits(currentJ.month.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(currentJ.day.toString().padLeft(2, '0'))}';
              final timeStr = p.startTime.isNotEmpty && p.endTime.isNotEmpty
                  ? '${p.startTime} الی ${p.endTime}'
                  : p.startTime;
              result.add(UpcomingClassSession(
                classId: matchingClass?.id ?? classId,
                courseTitle: title,
                sessionNumber: sessionNum,
                date: dt,
                dateJalali: jalaliStr,
                dayName: p.dayName.isNotEmpty
                    ? p.dayName
                    : JalaliUtils.weekDayNamesPersian[currentWeekDay],
                time: timeStr,
                roomName: p.roomName.isNotEmpty
                    ? p.roomName
                    : matchingClass?.roomName,
              ));
              sessionNum++;
              if (result.length >= count) break;
            }
          }
        }
        currentJ = currentJ.addDays(1);
        checkedDays++;
      }
    }

    // اگر هیچ جلسه‌ای از روی الگو پیدا نشد، به صورت دوره‌ای برای هفته‌های آتی تولید کن
    if (result.isEmpty) {
      var j = Jalali.now();
      for (int i = 0; i < count; i++) {
        final futureJ = j.addDays(i * 7);
        final dt = futureJ.toDateTime();
        final weekDay = (futureJ.weekDay - 1).clamp(0, 6);
        final jalaliStr =
            '${JalaliUtils.toPersianDigits(futureJ.year.toString())}/${JalaliUtils.toPersianDigits(futureJ.month.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(futureJ.day.toString().padLeft(2, '0'))}';
        result.add(UpcomingClassSession(
          classId: matchingClass?.id ?? classId,
          courseTitle: title,
          sessionNumber: i + 1,
          date: dt,
          dateJalali: jalaliStr,
          dayName: JalaliUtils.weekDayNamesPersian[weekDay],
          time: '۱۶:۰۰ الی ۱۸:۰۰',
          roomName: matchingClass?.roomName ?? 'کلاس تخصصی',
        ));
      }
    }

    return result;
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

  // ─── عملیات مرخصی استاد (Teacher Leave Requests) ─────────────────────────
  // این دسته مستقیماً با /api/v1/academic/leave-requests در ارتباط است؛ آیتم‌های
  // آن با جریان مرخصی هنرجو (شکل بالا) کاملاً جدا هستند.

  LeaveRequestModel _parseTeacherLeaveFromApi(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final classId = json['classGroupId']?.toString() ?? '';
    final leaveDate =
        DateTime.tryParse(json['leaveDateUtc']?.toString() ?? '')?.toLocal();

    String courseTitle = '';
    String teacherName = '';
    String sessionTime = '';
    try {
      final cg = AcademicRepository.instance.classGroups
          .firstWhere((c) => c.id == classId);
      courseTitle = cg.courseTitle.isEmpty ? 'کلاس' : cg.courseTitle;
      teacherName = cg.teacherName;
      final schedule = cg.scheduleTimeFormatted;
      if (!schedule.contains('تعریف نشده')) {
        sessionTime = schedule;
      }
    } catch (_) {}

    final statusRaw = json['status']?.toString() ?? 'Pending';
    RequestStatus status;
    switch (statusRaw.toLowerCase()) {
      case 'approved':
        status = RequestStatus.approved;
      case 'rejected':
        status = RequestStatus.rejected;
      case 'cancelled':
        status = RequestStatus.cancelled;
      default:
        status = RequestStatus.pending;
    }

    final createdAtStr = json['createdAt']?.toString();
    final createdAt =
        DateTime.tryParse(createdAtStr ?? '') ?? DateTime.now();

    return LeaveRequestModel(
      id: id,
      teacherPersonId: json['teacherPersonId']?.toString() ?? '',
      studentId: '',
      studentName: '',
      parentId: '',
      parentName: '',
      classId: classId,
      courseTitle: courseTitle,
      teacherName: teacherName,
      leaveDateUtc: leaveDate,
      sessionDateJalali:
          leaveDate != null ? JalaliUtils.formatJalali(leaveDate) : 'بدون تاریخ',
      sessionTime: sessionTime,
      sessionNumber: (json['sessionNumber'] as num?)?.toInt() ?? 1,
      reasonCategory: leaveReasonCategoryToLabel(json['reasonCategory']?.toString()),
      description: json['description']?.toString() ?? '',
      attachmentName: json['attachmentName']?.toString(),
      status: status,
      rejectionReason: json['rejectionReason']?.toString(),
      reviewerNotes: json['reviewerNotes']?.toString(),
      createdAt: createdAt,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? createdAt,
    );
  }

  /// واکشی مرخصی‌های استاد از سرور؛ سرور برای کاربرِ استاد فقط مرخصی‌های خودش را برمی‌گرداند.
  Future<Result<List<LeaveRequestModel>>> fetchTeacherLeaveRequests() async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final res = await _apiClient!.get<dynamic>(
        ApiEndpoints.teacherLeaveRequests,
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);

      final rawList = res.value is List ? (res.value as List) : const [];
      final items = <LeaveRequestModel>[];
      for (final item in rawList) {
        if (item is Map) {
          items.add(_parseTeacherLeaveFromApi(item.cast<String, dynamic>()));
        }
      }
      return Result.success(items);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error', message: 'خطا در دریافت مرخصی‌ها: $e'));
    }
  }

  /// ثبت درخواست مرخصی جدید توسط استاد.
  Future<Result<LeaveRequestModel>> createTeacherLeaveRequest({
    required String classGroupId,
    required DateTime leaveDateUtc,
    required int sessionNumber,
    required String reasonCategoryLabel,
    required String description,
    String? attachmentName,
  }) async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final payload = <String, dynamic>{
        'classGroupId': classGroupId,
        'leaveDateUtc': leaveDateUtc.toUtc().toIso8601String(),
        'sessionNumber': sessionNumber,
        'reasonCategory': leaveReasonCategoryToApi(reasonCategoryLabel),
        'description': description,
      };
      if (attachmentName != null && attachmentName.trim().isNotEmpty) {
        payload['attachmentName'] = attachmentName.trim();
      }

      final res = await _apiClient!.post<dynamic>(
        ApiEndpoints.teacherLeaveRequests,
        data: payload,
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);

      final created =
          _parseTeacherLeaveFromApi(res.value is Map ? res.value.cast<String, dynamic>() : <String, dynamic>{});
      return Result.success(created);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error', message: 'خطا در ثبت مرخصی: $e'));
    }
  }

  /// ویرایش درخواست مرخصی در انتظار بررسی توسط استاد.
  Future<Result<bool>> updateTeacherLeaveRequest({
    required String id,
    required DateTime leaveDateUtc,
    required int sessionNumber,
    required String reasonCategoryLabel,
    required String description,
    String? attachmentName,
  }) async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final payload = <String, dynamic>{
        'leaveDateUtc': leaveDateUtc.toUtc().toIso8601String(),
        'sessionNumber': sessionNumber,
        'reasonCategory': leaveReasonCategoryToApi(reasonCategoryLabel),
        'description': description,
      };
      if (attachmentName != null && attachmentName.trim().isNotEmpty) {
        payload['attachmentName'] = attachmentName.trim();
      }

      final res = await _apiClient!.put<dynamic>(
        ApiEndpoints.teacherLeaveRequestDetail(id),
        data: payload,
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);
      return Result.success(true);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error', message: 'خطا در ویرایش مرخصی: $e'));
    }
  }

  /// لغو (حذف) درخواست مرخصی در انتظار بررسی توسط استاد.
  /// سرور حذف فیزیکی نمی‌کند؛ وضعیت را به Cancelled تغییر می‌دهد.
  Future<Result<bool>> cancelTeacherLeaveRequest(String id) async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final res = await _apiClient!.delete<dynamic>(
        ApiEndpoints.teacherLeaveRequestDetail(id),
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);
      return Result.success(true);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error', message: 'خطا در حذف مرخصی: $e'));
    }
  }

  /// واکشی همه مرخصی‌های اساتید برای کارمند / مدیر.
  /// سرور بر اساس نقش کاربر فعلی تصمیم می‌گیرد همه را یا فقط خود را برگرداند.
  Future<Result<List<LeaveRequestModel>>> fetchAllTeacherLeaveRequests() async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final res = await _apiClient!.get<dynamic>(
        ApiEndpoints.teacherLeaveRequests,
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);

      final rawList = res.value is List ? (res.value as List) : const [];
      final items = <LeaveRequestModel>[];
      for (final item in rawList) {
        if (item is Map) {
          final parsed =
              _parseTeacherLeaveFromApi(item.cast<String, dynamic>());
          // ضمیمه‌سازی نام استاد از داده‌های خام API (اگر سرور برگرداند)
          final teacherPersonId = item['teacherPersonId']?.toString() ?? '';
          final teacherNameFromApi = item['teacherName']?.toString() ?? '';
          items.add(teacherNameFromApi.isNotEmpty
              ? LeaveRequestModel(
                  id: parsed.id,
                  teacherPersonId: teacherPersonId,
                  studentId: parsed.studentId,
                  studentName: parsed.studentName,
                  parentId: parsed.parentId,
                  parentName: parsed.parentName,
                  classId: parsed.classId,
                  courseTitle: parsed.courseTitle,
                  teacherName: teacherNameFromApi,
                  leaveDateUtc: parsed.leaveDateUtc,
                  sessionDateJalali: parsed.sessionDateJalali,
                  sessionTime: parsed.sessionTime,
                  sessionNumber: parsed.sessionNumber,
                  reasonCategory: parsed.reasonCategory,
                  description: parsed.description,
                  attachmentName: parsed.attachmentName,
                  status: parsed.status,
                  rejectionReason: parsed.rejectionReason,
                  reviewerName: parsed.reviewerName,
                  reviewerNotes: parsed.reviewerNotes,
                  createdAt: parsed.createdAt,
                  updatedAt: parsed.updatedAt,
                )
              : parsed);
        }
      }
      return Result.success(items);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error',
          message: 'خطا در دریافت مرخصی‌های اساتید: $e'));
    }
  }

  /// تائید یا رد مرخصی استاد توسط کارمند / مدیر.
  /// [approved] تائید (true) یا رد (false)
  /// [reviewerPersonId] شناسه فرد بررسی‌کننده از session
  /// [notes] یادداشت تائید یا دلیل رد (در صورت رد اجباری است)
  Future<Result<bool>> reviewTeacherLeaveRequest(
    String id, {
    required bool approved,
    required String reviewerPersonId,
    String? notes,
  }) async {
    if (_apiClient == null) {
      return Result.failure(const AppError(
          code: 'not_initialized', message: 'اتصال به سرور برقرار نیست'));
    }
    try {
      final payload = <String, dynamic>{
        'approved': approved,
        'reviewerPersonId': _ensureValidGuid(reviewerPersonId),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      };

      final res = await _apiClient!.post<dynamic>(
        ApiEndpoints.teacherLeaveRequestReview(id),
        data: payload,
        fromJson: (json) => json,
      );
      if (res.isFailure) return Result.failure(res.error);
      return Result.success(true);
    } catch (e) {
      return Result.failure(AppError(
          code: 'unknown_error',
          message: approved
              ? 'خطا در تائید مرخصی: $e'
              : 'خطا در رد مرخصی: $e'));
    }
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
