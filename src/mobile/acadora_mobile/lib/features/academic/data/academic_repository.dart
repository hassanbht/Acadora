import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final academicRepositoryProvider =
    ChangeNotifierProvider<AcademicRepository>((ref) {
  final repo = AcademicRepository.instance;
  final apiClient = ref.watch(apiClientProvider);
  repo.setApiClient(apiClient);
  return repo;
});

class TeacherItem {
  final String id;
  final String fullName;
  final String mobile;
  final String? skills;

  TeacherItem({
    required this.id,
    required this.fullName,
    required this.mobile,
    this.skills,
  });
}

class CourseItem {
  final String id;
  String title;
  String code;
  String? description;
  String? syllabus;
  int capacity;
  int tuitionFeeTomans;
  bool isActive;
  final bool hasEnrollments; // if true, deletion is blocked

  CourseItem({
    required this.id,
    required this.title,
    required this.code,
    this.description,
    this.syllabus,
    this.capacity = 12,
    this.tuitionFeeTomans = 0,
    this.isActive = true,
    this.hasEnrollments = false,
  });
}

class CourseOfferingDetailItem {
  final String id;
  final String courseId;
  String courseTitle;
  String courseCode;
  String teacherId;
  String teacherName;
  int durationHours;
  String syllabus;
  String startDateJalali;
  int capacity;
  bool hasEnrollments; // if true, deletion is blocked

  CourseOfferingDetailItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherId,
    required this.teacherName,
    required this.durationHours,
    required this.syllabus,
    required this.startDateJalali,
    required this.capacity,
    this.hasEnrollments = false,
  });
}

class ClassSchedulePatternModel {
  final String id;
  int dayOfWeek; // 0 = Saturday (شنبه), 1 = Sunday (یکشنبه), ..., 6 = Friday (جمعه)
  String dayName; // "شنبه", "یکشنبه", ...
  String startTime; // "16:00"
  String endTime; // "18:00"
  String roomName; // "اتاق ۱ (دیجیتال)"

  ClassSchedulePatternModel({
    required this.id,
    required this.dayOfWeek,
    required this.dayName,
    required this.startTime,
    required this.endTime,
    required this.roomName,
  });
}

class ClassGroupItem {
  final String id;
  final String courseId;
  String courseTitle;
  String courseCode;
  String teacherId;
  String teacherName;
  String? assistantTeacherName;
  String title; // e.g. "کلاس A - ترم تابستان"
  String code; // e.g. "CLS-101"
  int capacity;
  int enrolledCount;
  String startDateJalali;
  String? endDateJalali;
  int durationHours; // e.g. 36
  String roomName;
  String syllabus;
  List<ClassSchedulePatternModel> schedulePatterns;
  bool hasEnrollments;

  ClassGroupItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherId,
    required this.teacherName,
    this.assistantTeacherName,
    required this.title,
    required this.code,
    required this.capacity,
    this.enrolledCount = 0,
    required this.startDateJalali,
    this.endDateJalali,
    required this.durationHours,
    required this.roomName,
    required this.syllabus,
    required this.schedulePatterns,
    this.hasEnrollments = false,
  });

  String get scheduleDaysFormatted {
    if (schedulePatterns.isEmpty) return 'تعریف نشده';
    return schedulePatterns.map((p) => p.dayName).join(' و ');
  }

  String get scheduleTimeFormatted {
    if (schedulePatterns.isEmpty) return 'تعریف نشده';
    final p = schedulePatterns.first;
    return '${p.startTime} الی ${p.endTime} (${p.roomName})';
  }
}

class AcademicRepository extends ChangeNotifier {
  static final AcademicRepository instance = AcademicRepository._();
  AcademicRepository._();

  ApiClient? _apiClient;
  bool _isInitialized = false;
  bool _syncing = false;

  void setApiClient(ApiClient client) {
    _apiClient = client;
    if (!_isInitialized) {
      _isInitialized = true;
      syncFromApi(client);
    }
  }

  Future<void> reload() async {
    if (_apiClient != null) {
      await syncFromApi(_apiClient!);
    }
  }

  @override
  // ignore: must_call_super
  void dispose() {
    // Singleton remains reusable across widget and test lifecycles
  }

  final List<TeacherItem> _teachers = [];
  final List<CourseItem> _courses = [];
  final List<CourseOfferingDetailItem> _offerings = [];
  final List<ClassGroupItem> _classGroups = [];

  List<TeacherItem> get teachers => List.unmodifiable(_teachers);
  List<CourseItem> get courses => List.unmodifiable(_courses);
  List<CourseOfferingDetailItem> get offerings => List.unmodifiable(_offerings);
  List<ClassGroupItem> get classGroups => List.unmodifiable(_classGroups);
  List<ClassGroupItem> get classes => classGroups;

  /// اولین جزئیات اجرایی مربوط به یک دوره (برای فراخوانی سرفصل)
  CourseOfferingDetailItem? getOfferingByCourseId(String courseId) {
    return _offerings
        .where((o) => o.courseId == courseId)
        .cast<CourseOfferingDetailItem?>()
        .firstOrNull;
  }

  /// سرفصل یک دوره: ابتدا از Offering، اگر نبود از CourseItem
  String? getSyllabusByCourseId(String courseId) {
    final offering = getOfferingByCourseId(courseId);
    if (offering != null && offering.syllabus.isNotEmpty) {
      return offering.syllabus;
    }
    final course = _courses
        .where((c) => c.id == courseId)
        .cast<CourseItem?>()
        .firstOrNull;
    return course?.syllabus;
  }

  /// دریافت ظرفیت تعریف‌شده یک دوره
  int getCapacityByCourseId(String courseId) {
    final course = _courses.where((c) => c.id == courseId).cast<CourseItem?>().firstOrNull;
    return course?.capacity ?? 12;
  }

  /// دریافت شهریه / هزینه مصوب یک دوره (به تومان)
  int getTuitionFeeByCourseId(String courseId) {
    final course = _courses.where((c) => c.id == courseId).cast<CourseItem?>().firstOrNull;
    return course?.tuitionFeeTomans ?? 0;
  }

  List<String> get courseTitles => _courses.map((c) => c.title).toList();

  void resetForTesting() {
    _teachers.clear();
    _courses.clear();
    _offerings.clear();
    _classGroups.clear();
    notifyListeners();
  }

  static int _idCounter = 0;
  static String _nextId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}-${++_idCounter}';

  TeacherItem addTeacher({
    required String fullName,
    required String mobile,
    String? skills,
  }) {
    final localId = _nextId('tch');
    final newTeacher = TeacherItem(
      id: localId,
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(newTeacher);
    notifyListeners();

    if (_apiClient != null) {
      final parts = fullName.trim().split(' ');
      final firstName = parts.isNotEmpty ? parts.first : fullName.trim();
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : 'مدرس';
      _apiClient!.post<dynamic>(
        '/api/v1/people/teachers',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'mobile': mobile.trim(),
          'skills': skills?.trim(),
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = (res.value['teacherProfileId'] ?? res.value['personId'] ?? res.value['id'])?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _teachers.indexWhere((t) => t.id == localId);
            if (idx != -1) {
              _teachers[idx] = TeacherItem(
                id: serverId,
                fullName: newTeacher.fullName,
                mobile: newTeacher.mobile,
                skills: newTeacher.skills,
              );
              notifyListeners();
            }
          }
        }
      }).catchError((_) {});
    }

    return newTeacher;
  }

  Future<TeacherItem> addTeacherAsync({
    required String fullName,
    required String mobile,
    String? skills,
  }) async {
    final localId = _nextId('tch');
    var teacher = TeacherItem(
      id: localId,
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(teacher);
    notifyListeners();

    if (_apiClient != null) {
      final parts = fullName.trim().split(' ');
      final firstName = parts.isNotEmpty ? parts.first : fullName.trim();
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : 'مدرس';
      try {
        final res = await _apiClient!.post<dynamic>(
          '/api/v1/people/teachers',
          data: {
            'firstName': firstName,
            'lastName': lastName,
            'mobile': mobile.trim(),
            'skills': skills?.trim(),
          },
          fromJson: (json) => json,
        );
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = (res.value['teacherProfileId'] ?? res.value['personId'] ?? res.value['id'])?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _teachers.indexWhere((t) => t.id == localId);
            teacher = TeacherItem(
              id: serverId,
              fullName: teacher.fullName,
              mobile: teacher.mobile,
              skills: teacher.skills,
            );
            if (idx != -1) {
              _teachers[idx] = teacher;
            }
            notifyListeners();
          }
        }
      } catch (_) {}
    }

    return teacher;
  }

  CourseItem addCourse({
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int capacity = 12,
    int tuitionFeeTomans = 0,
  }) {
    final localId = _nextId('crs');
    final newCourse = CourseItem(
      id: localId,
      title: title.trim(),
      code: code.trim().toUpperCase(),
      description: description?.trim(),
      syllabus: syllabus?.trim(),
      capacity: capacity,
      tuitionFeeTomans: tuitionFeeTomans,
    );
    _courses.insert(0, newCourse);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.post<dynamic>(
        ApiEndpoints.courses,
        data: {
          'title': newCourse.title,
          'code': newCourse.code,
          'description': newCourse.description,
          'syllabus': newCourse.syllabus,
          'defaultDurationMinutes': 90,
          'defaultSessionsCount': 12,
          'certificateEnabled': true,
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _courses.indexWhere((c) => c.id == localId);
            if (idx != -1) {
              _courses[idx] = CourseItem(
                id: serverId,
                title: newCourse.title,
                code: newCourse.code,
                description: newCourse.description,
                syllabus: newCourse.syllabus,
                capacity: newCourse.capacity,
                tuitionFeeTomans: newCourse.tuitionFeeTomans,
              );
              notifyListeners();
            }
          }
        }
      }).catchError((_) {});
    }

    return newCourse;
  }

  void updateCourse({
    required String courseId,
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int? capacity,
    int? tuitionFeeTomans,
  }) {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index != -1) {
      _courses[index].title = title.trim();
      _courses[index].code = code.trim().toUpperCase();
      _courses[index].description = description?.trim();
      _courses[index].syllabus = syllabus?.trim();
      if (capacity != null) {
        _courses[index].capacity = capacity;
      }
      if (tuitionFeeTomans != null) {
        _courses[index].tuitionFeeTomans = tuitionFeeTomans;
      }

      // Sync offering and class group titles if updated
      for (var off in _offerings) {
        if (off.courseId == courseId) {
          off.courseTitle = title.trim();
          off.courseCode = code.trim().toUpperCase();
          if (capacity != null) off.capacity = capacity;
        }
      }
      for (var cls in _classGroups) {
        if (cls.courseId == courseId) {
          cls.courseTitle = title.trim();
          cls.courseCode = code.trim().toUpperCase();
        }
      }

      notifyListeners();

      if (_apiClient != null) {
        _apiClient!.put<dynamic>(
          '${ApiEndpoints.courses}/$courseId',
          data: {
            'title': title.trim(),
            'code': code.trim().toUpperCase(),
            'description': description?.trim(),
            'syllabus': syllabus?.trim(),
            'defaultDurationMinutes': 90,
            'defaultSessionsCount': 12,
            'certificateEnabled': true,
          },
          fromJson: (json) => json,
        ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
      }
    }
  }

  String? deleteCourse(String courseId) {
    final course = _courses.firstWhere((c) => c.id == courseId);

    final hasOfferingDetails = _offerings.any((o) => o.courseId == courseId);
    final hasClasses = _classGroups.any((c) => c.courseId == courseId);
    if (hasOfferingDetails || hasClasses) {
      return 'امکان حذف دوره‌ای که دارای جزئیات اجرایی یا کلاس‌های فعال تعریف‌شده است وجود ندارد.';
    }

    if (course.hasEnrollments) {
      return 'امکان حذف دوره‌ای که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _courses.removeWhere((c) => c.id == courseId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.courses}/$courseId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null;
  }

  void addOfferingDetail({
    required String courseId,
    required String teacherId,
    required String teacherName,
    required int durationHours,
    required String syllabus,
    required String startDateJalali,
    required int capacity,
  }) {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;

    final newOffering = CourseOfferingDetailItem(
      id: _nextId('off'),
      courseId: course?.id ?? courseId,
      courseTitle: course?.title ?? 'دوره تخصصی',
      courseCode: course?.code ?? 'CRS-00',
      teacherId: teacherId,
      teacherName: teacherName.trim(),
      durationHours: durationHours,
      syllabus: syllabus.trim(),
      startDateJalali: startDateJalali.trim(),
      capacity: capacity,
    );

    _offerings.insert(0, newOffering);
    notifyListeners();

    // جزئیات دوره از طریق موجودیت ClassGroup روی سرور پایدار می‌شود تا پس از
    // restart قابل بازیابی باشد (نگاشت انتخابی به /academic/classes)
    if (_apiClient != null) {
      _apiClient!.post<dynamic>(
        ApiEndpoints.classes,
        data: {
          'branchId': '00000000-0000-0000-0000-000000000000',
          'courseLevelId': courseId,
          'teacherPersonId': teacherId,
          'title': course?.title ?? 'دوره تخصصی',
          'code': course?.code ?? 'CRS-00',
          'minCapacity': 1,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          'totalPlannedSessions': 12,
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _offerings.indexWhere((o) => o.id == newOffering.id);
            if (idx != -1) {
              _offerings[idx] = CourseOfferingDetailItem(
                id: serverId,
                courseId: newOffering.courseId,
                courseTitle: newOffering.courseTitle,
                courseCode: newOffering.courseCode,
                teacherId: teacherId,
                teacherName: teacherName.trim(),
                durationHours: durationHours,
                syllabus: syllabus.trim(),
                startDateJalali: newOffering.startDateJalali,
                capacity: capacity,
              );
              notifyListeners();
            }
          }
        }
      }).catchError((_) {});
    }
  }

  void updateOfferingDetail({
    required String offeringId,
    required String teacherId,
    required String teacherName,
    required int durationHours,
    required String syllabus,
    required String startDateJalali,
    required int capacity,
  }) {
    final index = _offerings.indexWhere((o) => o.id == offeringId);
    if (index == -1) return;
    _offerings[index].teacherId = teacherId;
    _offerings[index].teacherName = teacherName.trim();
    _offerings[index].durationHours = durationHours;
    _offerings[index].syllabus = syllabus.trim();
    _offerings[index].startDateJalali = startDateJalali.trim();
    _offerings[index].capacity = capacity;
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.put<dynamic>(
        '${ApiEndpoints.classes}/$offeringId',
        data: {
          'teacherPersonId': teacherId,
          'title': _offerings[index].courseTitle,
          'code': _offerings[index].courseCode,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        },
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }
  }

  String? deleteOfferingDetail(String offeringId) {
    final offering = _offerings.firstWhere((o) => o.id == offeringId);
    if (offering.hasEnrollments) {
      return 'امکان حذف دوره/کلاس اجرایی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _offerings.removeWhere((o) => o.id == offeringId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.classes}/$offeringId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null;
  }

  // --- Class Group CRUD Methods ---
  ClassGroupItem addClassGroup({
    required String courseId,
    required String teacherId,
    required String teacherName,
    String? assistantTeacherName,
    required String title,
    required String code,
    required int capacity,
    required String startDateJalali,
    String? endDateJalali,
    required int durationHours,
    required String roomName,
    required String syllabus,
    required List<ClassSchedulePatternModel> schedulePatterns,
    String? branchId,
    String? roomId,
  }) {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;
    final localId = _nextId('cls');

    final newClass = ClassGroupItem(
      id: localId,
      courseId: course?.id ?? courseId,
      courseTitle: course?.title ?? title.trim(),
      courseCode: course?.code ?? code.trim().toUpperCase(),
      teacherId: teacherId,
      teacherName: teacherName.trim(),
      assistantTeacherName: assistantTeacherName?.trim(),
      title: title.trim(),
      code: code.trim().toUpperCase(),
      capacity: capacity,
      enrolledCount: 0,
      startDateJalali: startDateJalali.trim(),
      endDateJalali: endDateJalali?.trim(),
      durationHours: durationHours,
      roomName: roomName.trim(),
      syllabus: syllabus.trim(),
      schedulePatterns: schedulePatterns,
      hasEnrollments: false,
    );

    _classGroups.insert(0, newClass);
    notifyListeners();

    if (_apiClient != null) {
      final patternCount = schedulePatterns.isNotEmpty ? schedulePatterns.length * 4 : 12;
      _apiClient!.post<dynamic>(
        ApiEndpoints.classes,
        data: {
          'branchId': (branchId != null && branchId.isNotEmpty) ? branchId : '00000000-0000-0000-0000-000000000000',
          'courseLevelId': courseId,
          'teacherPersonId': teacherId,
          'title': newClass.title,
          'code': newClass.code,
          'minCapacity': 1,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          if (roomId != null && roomId.isNotEmpty) 'roomId': roomId,
          'totalPlannedSessions': patternCount,
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _classGroups.indexWhere((c) => c.id == localId);
            if (idx != -1) {
              _classGroups[idx] = ClassGroupItem(
                id: serverId,
                courseId: newClass.courseId,
                courseTitle: newClass.courseTitle,
                courseCode: newClass.courseCode,
                teacherId: newClass.teacherId,
                teacherName: newClass.teacherName,
                assistantTeacherName: newClass.assistantTeacherName,
                title: newClass.title,
                code: newClass.code,
                capacity: newClass.capacity,
                enrolledCount: newClass.enrolledCount,
                startDateJalali: newClass.startDateJalali,
                endDateJalali: newClass.endDateJalali,
                durationHours: newClass.durationHours,
                roomName: newClass.roomName,
                syllabus: newClass.syllabus,
                schedulePatterns: newClass.schedulePatterns,
                hasEnrollments: false,
              );
              notifyListeners();

              // Add schedule patterns to backend
              for (final pat in schedulePatterns) {
                _apiClient!.post<dynamic>(
                  '${ApiEndpoints.classes}/$serverId/patterns',
                  data: {
                    'dayOfWeek': pat.dayOfWeek,
                    'startTime': pat.startTime,
                    'endTime': pat.endTime,
                    'roomId': roomId,
                  },
                  fromJson: (json) => json,
                ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
              }
            }
          }
        }
      }).catchError((_) {});
    }

    return newClass;
  }

  void updateClassGroup({
    required String classId,
    required String teacherId,
    required String teacherName,
    String? assistantTeacherName,
    required String title,
    required String code,
    required int capacity,
    required String startDateJalali,
    String? endDateJalali,
    required int durationHours,
    required String roomName,
    required String syllabus,
    required List<ClassSchedulePatternModel> schedulePatterns,
    String? branchId,
    String? roomId,
  }) {
    final index = _classGroups.indexWhere((c) => c.id == classId);
    if (index != -1) {
      _classGroups[index].teacherId = teacherId;
      _classGroups[index].teacherName = teacherName.trim();
      _classGroups[index].assistantTeacherName = assistantTeacherName?.trim();
      _classGroups[index].title = title.trim();
      _classGroups[index].code = code.trim().toUpperCase();
      _classGroups[index].capacity = capacity;
      _classGroups[index].startDateJalali = startDateJalali.trim();
      _classGroups[index].endDateJalali = endDateJalali?.trim();
      _classGroups[index].durationHours = durationHours;
      _classGroups[index].roomName = roomName.trim();
      _classGroups[index].syllabus = syllabus.trim();
      _classGroups[index].schedulePatterns = schedulePatterns;
      notifyListeners();

      if (_apiClient != null) {
        _apiClient!.put<dynamic>(
          '${ApiEndpoints.classes}/$classId',
          data: {
            if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
            if (roomId != null && roomId.isNotEmpty) 'roomId': roomId,
            'teacherPersonId': teacherId,
            'title': title.trim(),
            'code': code.trim().toUpperCase(),
            'maxCapacity': capacity,
            'startDateUtc': DateTime.now().toUtc().toIso8601String(),
            'durationHours': durationHours,
            'syllabus': syllabus.trim(),
          },
          fromJson: (json) => json,
        ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
      }
    }
  }

  String? deleteClassGroup(String classId) {
    final classItem = _classGroups.firstWhere((c) => c.id == classId);
    if (classItem.hasEnrollments) {
      return 'امکان حذف کلاسی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _classGroups.removeWhere((c) => c.id == classId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.classes}/$classId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null; // Success
  }

  /// همگام‌سازی و دریافت دوره‌ها، اساتید و کلاس‌ها (و جزئیات اجرایی دوره)
  /// از API سرور. هر اندپوینتی که موفق باشد، لیست مربوطه کاملاً از روی دادهٔ
  /// سرور بازسازی می‌شود (حذف اقلام منسوخ). در صورت خطای شبکه، دادهٔ محلی حفظ می‌شود.
  Future<void> syncFromApi(ApiClient apiClient) async {
    if (_syncing) return;
    _syncing = true;
    try {
      await _doSyncFromApi(apiClient);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _doSyncFromApi(ApiClient apiClient) async {
    try {
      await _loadTeachers(apiClient);
      await _loadCourses(apiClient);
      await _loadClasses(apiClient);
    } catch (_) {
      // حفظ دادهٔ محلی در صورت بروز خطای غیرمنتظره شبکه/نگاشت
    }
    notifyListeners();
  }

  Future<void> _loadTeachers(ApiClient apiClient) async {
    // 1. واکشی اساتید
    final teachersRes = await apiClient.get<List<dynamic>>(
      '/api/v1/people/teachers',
      fromJson: (json) => json is List ? json : [],
    );
    if (teachersRes.isSuccess) {
      final fresh = <TeacherItem>[];
      for (final item in teachersRes.value) {
        if (item is Map<String, dynamic>) {
          final id = item['id']?.toString() ?? item['personId']?.toString() ?? '';
          final fullName = item['fullName'] as String? ?? '';
          final mobile = item['mobile'] as String? ?? '';
          final skills = item['skills'] as String?;
          if (id.isNotEmpty && fullName.isNotEmpty) {
            fresh.add(TeacherItem(
              id: id,
              fullName: fullName,
              mobile: mobile,
              skills: skills,
            ));
          }
        }
      }
      _teachers
        ..clear()
        ..addAll(fresh);
    }
  }

  Future<void> _loadCourses(ApiClient apiClient) async {
    // 2. واکشی دوره‌ها
    final coursesRes = await apiClient.get<List<dynamic>>(
      ApiEndpoints.courses,
      fromJson: (json) => json is List ? json : [],
    );
    if (coursesRes.isSuccess) {
      final fresh = <CourseItem>[];
      for (final item in coursesRes.value) {
        if (item is Map<String, dynamic>) {
          final id = item['id']?.toString() ?? '';
          final title =
              item['title'] as String? ?? item['name'] as String? ?? '';
          final code = item['code'] as String? ?? 'CRS-100';
          if (id.isNotEmpty && title.isNotEmpty) {
            fresh.add(CourseItem(
              id: id,
              title: title,
              code: code,
              description: item['description'] as String?,
              syllabus: item['syllabus'] as String?,
              capacity: (item['capacity'] as num?)?.toInt() ??
                  (item['defaultCapacity'] as num?)?.toInt() ??
                  12,
              tuitionFeeTomans: (item['tuitionFeeTomans'] as num?)?.toInt() ??
                  (item['price'] as num?)?.toInt() ??
                  (item['tuitionFee'] as num?)?.toInt() ??
                  0,
            ));
          }
        }
      }
      _courses
        ..clear()
        ..addAll(fresh);
    }
  }

  Future<void> _loadClasses(ApiClient apiClient) async {
    // 3. واکشی کلاس‌ها؛ هر کلاسِ سرور هم نشان‌دهندهٔ جزئیات اجرایی دوره (offering)
    //    است، پس لیست classGroups و offerings از همین داده بازسازی می‌شود.
    final classesRes = await apiClient.get<List<dynamic>>(
      ApiEndpoints.classes,
      fromJson: (json) => json is List ? json : [],
    );
    if (classesRes.isSuccess) {
      final freshClasses = <ClassGroupItem>[];
      final freshOfferings = <CourseOfferingDetailItem>[];
      for (final item in classesRes.value) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id']?.toString() ?? '';
        final title = item['title'] as String? ?? '';
        final code = item['code'] as String? ?? 'CLS-100';
        if (id.isEmpty || title.isEmpty) continue;

        final courseId = item['courseId']?.toString() ?? '';
        final courseTitle = item['courseTitle'] as String? ?? title;
        final teacherId = item['teacherPersonId']?.toString() ?? '';
        final teacherName = item['teacherName'] as String? ?? 'استاد دوره';
        final durationHours = (item['durationHours'] as num?)?.toInt() ?? 36;
        final syllabus = item['syllabus'] as String? ?? '';
        final startDateJalali =
            item['startDateJalali'] as String? ?? '۱۴۰۵/۰۱/۱۵';
        final capacity =
            (item['maxCapacity'] as num?)?.toInt() ??
                (item['capacity'] as num?)?.toInt() ??
                12;

        freshClasses.add(ClassGroupItem(
          id: id,
          courseId: courseId,
          courseTitle: courseTitle,
          courseCode: item['courseCode'] as String? ?? code,
          teacherId: teacherId,
          teacherName: teacherName,
          title: title,
          code: code,
          capacity: capacity,
          startDateJalali: startDateJalali,
          durationHours: durationHours,
          roomName: item['roomName'] as String? ?? 'اتاق اصلی',
          syllabus: syllabus,
          schedulePatterns: [],
        ));
        freshOfferings.add(CourseOfferingDetailItem(
          id: id,
          courseId: courseId,
          courseTitle: courseTitle,
          courseCode: item['courseCode'] as String? ?? code,
          teacherId: teacherId,
          teacherName: teacherName,
          durationHours: durationHours,
          syllabus: syllabus,
          startDateJalali: startDateJalali,
          capacity: capacity,
        ));
      }
      _classGroups
        ..clear()
        ..addAll(freshClasses);
      _offerings
        ..clear()
        ..addAll(freshOfferings);
    }
  }
}
