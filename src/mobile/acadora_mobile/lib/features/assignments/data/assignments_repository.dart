import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

final assignmentsRepositoryProvider = Provider<AssignmentsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AssignmentsRepository(apiClient);
});

enum SubmissionStatus {
  submitted,
  graded,
  late,
  pending,
}

class AssignmentSubmissionModel {
  final String submissionId;
  final String assignmentId;
  final String studentId;
  final String studentName;
  final String submittedAtJalali;
  final String submittedFileName;
  final String? submittedFileUrl;
  final int? submittedFileSizeBytes;
  final String? studentNotes;
  final int? score;
  final String? teacherFeedback;
  final String? gradedAtJalali;
  final SubmissionStatus status;

  AssignmentSubmissionModel({
    required this.submissionId,
    required this.assignmentId,
    required this.studentId,
    required this.studentName,
    required this.submittedAtJalali,
    required this.submittedFileName,
    this.submittedFileUrl,
    this.submittedFileSizeBytes,
    this.studentNotes,
    this.score,
    this.teacherFeedback,
    this.gradedAtJalali,
    this.status = SubmissionStatus.submitted,
  });

  AssignmentSubmissionModel copyWith({
    int? score,
    String? teacherFeedback,
    String? gradedAtJalali,
    SubmissionStatus? status,
    String? submittedFileName,
    String? submittedFileUrl,
    int? submittedFileSizeBytes,
    String? studentNotes,
  }) {
    return AssignmentSubmissionModel(
      submissionId: submissionId,
      assignmentId: assignmentId,
      studentId: studentId,
      studentName: studentName,
      submittedAtJalali: submittedAtJalali,
      submittedFileName: submittedFileName ?? this.submittedFileName,
      submittedFileUrl: submittedFileUrl ?? this.submittedFileUrl,
      submittedFileSizeBytes: submittedFileSizeBytes ?? this.submittedFileSizeBytes,
      studentNotes: studentNotes ?? this.studentNotes,
      score: score ?? this.score,
      teacherFeedback: teacherFeedback ?? this.teacherFeedback,
      gradedAtJalali: gradedAtJalali ?? this.gradedAtJalali,
      status: status ?? this.status,
    );
  }
}

class AssignmentModel {
  final String id;
  final String classId;
  final String courseTitle;
  final String instructorName;
  final int sessionNumber;
  final String title;
  final String description;
  final String dueDateJalali;
  final String dueTime;
  final DateTime dueDate;
  final int maxScore;
  final String? attachmentFileName;
  final String? attachmentUrl;
  final int? attachmentSizeBytes;
  final int submissionsCount;
  final int totalStudentsCount;
  final bool isClosed;
  final DateTime createdAt;
  final DateTime updatedAt;

  AssignmentModel({
    required this.id,
    required this.classId,
    required this.courseTitle,
    required this.instructorName,
    this.sessionNumber = 1,
    required this.title,
    required this.description,
    required this.dueDateJalali,
    this.dueTime = '۲۳:۵۹',
    DateTime? dueDate,
    this.maxScore = 100,
    this.attachmentFileName,
    this.attachmentUrl,
    this.attachmentSizeBytes,
    this.submissionsCount = 0,
    this.totalStudentsCount = 6,
    this.isClosed = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : dueDate = dueDate ?? DateTime.now().add(const Duration(days: 5)),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  AssignmentModel copyWith({
    String? classId,
    String? courseTitle,
    String? instructorName,
    int? sessionNumber,
    String? title,
    String? description,
    String? dueDateJalali,
    String? dueTime,
    DateTime? dueDate,
    int? maxScore,
    String? attachmentFileName,
    String? attachmentUrl,
    int? attachmentSizeBytes,
    int? submissionsCount,
    int? totalStudentsCount,
    bool? isClosed,
    DateTime? updatedAt,
  }) {
    return AssignmentModel(
      id: id,
      classId: classId ?? this.classId,
      courseTitle: courseTitle ?? this.courseTitle,
      instructorName: instructorName ?? this.instructorName,
      sessionNumber: sessionNumber ?? this.sessionNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDateJalali: dueDateJalali ?? this.dueDateJalali,
      dueTime: dueTime ?? this.dueTime,
      dueDate: dueDate ?? this.dueDate,
      maxScore: maxScore ?? this.maxScore,
      attachmentFileName: attachmentFileName ?? this.attachmentFileName,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      attachmentSizeBytes: attachmentSizeBytes ?? this.attachmentSizeBytes,
      submissionsCount: submissionsCount ?? this.submissionsCount,
      totalStudentsCount: totalStudentsCount ?? this.totalStudentsCount,
      isClosed: isClosed ?? this.isClosed,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

class AssignmentsRepository extends ChangeNotifier {
  final ApiClient _apiClient;
  final List<AssignmentModel> _assignments = [];
  final Map<String, List<AssignmentSubmissionModel>> _submissionsByAssignment = {};

  AssignmentsRepository(this._apiClient) {
    _initSampleAssignments();
  }

  void _initSampleAssignments() {
    _assignments.addAll([
      AssignmentModel(
        id: 'asg-101',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        instructorName: 'استاد علیرضا کاظمی',
        sessionNumber: 5,
        title: 'طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
        description:
            'یک کاراکتر حیوان دلخواه را با رعایت نسبت‌های آناتومی کارتونی در فتوشاپ طراحی کرده و لایه‌های رنگ و سایه را تفکیک نمایید.',
        dueDateJalali: '۱۴۰۵/۰۶/۳۰',
        dueTime: '۲۳:۵۹',
        dueDate: DateTime.now().add(const Duration(days: 4)),
        maxScore: 100,
        attachmentFileName: 'character_anatomy_guide.pdf',
        submissionsCount: 4,
        totalStudentsCount: 5,
      ),
      AssignmentModel(
        id: 'asg-102',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        instructorName: 'استاد علیرضا کاظمی',
        sessionNumber: 4,
        title: 'ترکیب‌بندی پرسپکتیو تک‌نقطه‌ای فضای شهری',
        description: 'طراحی یک کوچه یا خیابان با خط افق مشخص و عمق میدان مناسب.',
        dueDateJalali: '۱۴۰۵/۰۶/۲۵',
        dueTime: '۲۰:۰۰',
        dueDate: DateTime.now().subtract(const Duration(days: 2)),
        maxScore: 100,
        attachmentFileName: 'perspective_reference.jpg',
        submissionsCount: 5,
        totalStudentsCount: 5,
        isClosed: true,
      ),
      AssignmentModel(
        id: 'asg-201',
        classId: 'cls-102',
        courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
        instructorName: 'استاد علیرضا کاظمی',
        sessionNumber: 3,
        title: 'طراحی چرخه راه رفتن کاراکتر (Walk Cycle)',
        description: 'طراحی ۸ فریم کلیدی راه رفتن شخصیت اصلی با رعایت اصول تایمینگ و توقف.',
        dueDateJalali: '۱۴۰۵/۰۷/۰۲',
        dueTime: '۲۲:۰۰',
        dueDate: DateTime.now().add(const Duration(days: 6)),
        maxScore: 100,
        attachmentFileName: 'walk_cycle_timing_chart.png',
        submissionsCount: 2,
        totalStudentsCount: 3,
      ),
      AssignmentModel(
        id: 'asg-301',
        classId: 'cls-103',
        courseTitle: 'دوره برنامه‌نویسی پایتون و بازی‌سازی',
        instructorName: 'استاد علیرضا کاظمی',
        sessionNumber: 6,
        title: 'پیاده‌سازی بازی دوز (Tic-Tac-Toe) با پایتون',
        description: 'طراحی حلقه بازی و بررسی شرایط برنده شدن با لیست‌های دوبعدی.',
        dueDateJalali: '۱۴۰۵/۰۷/۰۵',
        dueTime: '۲۳:۵۹',
        dueDate: DateTime.now().add(const Duration(days: 9)),
        maxScore: 100,
        attachmentFileName: 'tictactoe_starter_code.py',
        submissionsCount: 1,
        totalStudentsCount: 2,
      ),
    ]);

    // Sample submissions for asg-101
    _submissionsByAssignment['asg-101'] = [
      AssignmentSubmissionModel(
        submissionId: 'sub-01',
        assignmentId: 'asg-101',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        submittedAtJalali: '۱۴۰۵/۰۶/۲۷ ساعت ۱۸:۳۰',
        submittedFileName: 'ava_fantasy_cat_character.psd (6.2 MB)',
        studentNotes: 'استاد گرامی لایه‌های نور و سایه در فولدر جداگانه ذخیره شد.',
        score: 98,
        teacherFeedback: 'آفرین آوا جان، انتخاب پالت رنگی و سایه‌زنی گوش‌ها بی‌نظیر است.',
        gradedAtJalali: '۱۴۰۵/۰۶/۲۸',
        status: SubmissionStatus.graded,
      ),
      AssignmentSubmissionModel(
        submissionId: 'sub-02',
        assignmentId: 'asg-101',
        studentId: 'std-102',
        studentName: 'پرهام رضایی',
        submittedAtJalali: '۱۴۰۵/۰۶/۲۸ ساعت ۱۱:۱۵',
        submittedFileName: 'parham_dragon_v1.png (3.4 MB)',
        studentNotes: 'طراحی اژدهای فانتزی با براش بافت‌دار',
        status: SubmissionStatus.submitted,
      ),
      AssignmentSubmissionModel(
        submissionId: 'sub-03',
        assignmentId: 'asg-101',
        studentId: 'std-103',
        studentName: 'سارا حسینی',
        submittedAtJalali: '۱۴۰۵/۰۶/۲۸ ساعت ۱۹:۴۵',
        submittedFileName: 'sara_rabbit_digital.psd (4.8 MB)',
        studentNotes: 'خرگوش فضایی برای پروژه کتاب داستان',
        status: SubmissionStatus.submitted,
      ),
      AssignmentSubmissionModel(
        submissionId: 'sub-04',
        assignmentId: 'asg-101',
        studentId: 'std-104',
        studentName: 'مانی کیانی',
        submittedAtJalali: '۱۴۰۵/۰۶/۲۹ ساعت ۱۰:۰۰',
        submittedFileName: 'mani_robot_bear.png (2.1 MB)',
        studentNotes: 'خرس روباتیک با خطوط کمیک',
        status: SubmissionStatus.submitted,
      ),
    ];
  }

  List<AssignmentModel> getAssignments({String? classId, String? teacherName}) {
    return _assignments.where((a) {
      if (classId != null && a.classId != classId) return false;
      if (teacherName != null && !a.instructorName.contains(teacherName)) return false;
      return true;
    }).toList();
  }

  List<AssignmentSubmissionModel> getSubmissionsForAssignment(String assignmentId) {
    return _submissionsByAssignment[assignmentId] ?? [];
  }

  Future<Result<AssignmentModel>> createAssignment({
    required String classId,
    required String courseTitle,
    required String instructorName,
    required int sessionNumber,
    required String title,
    required String description,
    required String dueDateJalali,
    String dueTime = '۲۳:۵۹',
    DateTime? dueDate,
    int maxScore = 100,
    String? attachmentFileName,
    String? attachmentUrl,
    int? attachmentSizeBytes,
    int totalStudentsCount = 5,
  }) async {
    final newAssignment = AssignmentModel(
      id: 'asg-${DateTime.now().millisecondsSinceEpoch}',
      classId: classId,
      courseTitle: courseTitle,
      instructorName: instructorName,
      sessionNumber: sessionNumber,
      title: title,
      description: description,
      dueDateJalali: dueDateJalali,
      dueTime: dueTime,
      dueDate: dueDate,
      maxScore: maxScore,
      attachmentFileName: attachmentFileName,
      attachmentUrl: attachmentUrl ?? (attachmentFileName != null ? 'https://storage.acadora.ir/assignments/$attachmentFileName' : null),
      attachmentSizeBytes: attachmentSizeBytes ?? (attachmentFileName != null ? 3145728 : null),
      submissionsCount: 0,
      totalStudentsCount: totalStudentsCount,
      isClosed: false,
    );

    _assignments.insert(0, newAssignment);
    _submissionsByAssignment[newAssignment.id] = [];
    notifyListeners();
    return Result.success(newAssignment);
  }

  /// شبیه‌سازی آپلود فایل پیوست تکلیف با بازگرداندن متادیتای ذخیره‌شده
  Future<Result<Map<String, dynamic>>> uploadAssignmentAttachment({
    required String fileName,
    required int fileSizeBytes,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final fileUrl = 'https://storage.acadora.ir/assignments/$fileName';
    return Result.success({
      'fileName': fileName,
      'fileUrl': fileUrl,
      'fileSizeBytes': fileSizeBytes,
      'uploadedAt': DateTime.now().toIso8601String(),
    });
  }

  /// شبیه‌سازی دانلود فایل پیوست تکلیف
  Future<Result<String>> downloadAssignmentAttachment(String assignmentId) async {
    await Future.delayed(const Duration(milliseconds: 350));
    final asg = _assignments.firstWhere(
      (a) => a.id == assignmentId,
      orElse: () => throw Exception('Assignment not found'),
    );
    if (asg.attachmentFileName == null) {
      return Result.failure(AppError(code: 'no_attachment', message: 'این تکلیف فایل پیوست ندارد'));
    }
    return Result.success(asg.attachmentUrl ?? 'https://storage.acadora.ir/assignments/${asg.attachmentFileName}');
  }

  /// ثبت و ارسال فایل تمرین توسط دانش‌آموز
  Future<Result<AssignmentSubmissionModel>> submitStudentHomework({
    required String assignmentId,
    required String studentId,
    required String studentName,
    required String submittedFileName,
    String? submittedFileUrl,
    int? submittedFileSizeBytes,
    String? studentNotes,
  }) async {
    final list = _submissionsByAssignment.putIfAbsent(assignmentId, () => []);
    final existingIdx = list.indexWhere((s) => s.studentId == studentId);

    final submission = AssignmentSubmissionModel(
      submissionId: 'sub-${DateTime.now().millisecondsSinceEpoch}',
      assignmentId: assignmentId,
      studentId: studentId,
      studentName: studentName,
      submittedAtJalali: '${JalaliUtils.formatJalali(DateTime.now())} ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      submittedFileName: submittedFileName,
      submittedFileUrl: submittedFileUrl ?? 'https://storage.acadora.ir/submissions/$submittedFileName',
      submittedFileSizeBytes: submittedFileSizeBytes ?? 2097152,
      studentNotes: studentNotes,
      status: SubmissionStatus.submitted,
    );

    if (existingIdx != -1) {
      list[existingIdx] = submission;
    } else {
      list.insert(0, submission);
    }

    // به‌روزرسانی تعداد ارسال‌ها در تکلیف
    final asgIdx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (asgIdx != -1) {
      _assignments[asgIdx] = _assignments[asgIdx].copyWith(
        submissionsCount: list.length,
      );
    }

    notifyListeners();
    return Result.success(submission);
  }

  /// شبیه‌سازی دانلود فایل تمرین ارسالی هنرجو
  Future<Result<String>> downloadSubmissionFile(String submissionId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    for (final submissions in _submissionsByAssignment.values) {
      for (final sub in submissions) {
        if (sub.submissionId == submissionId) {
          return Result.success(sub.submittedFileUrl ?? 'https://storage.acadora.ir/submissions/${sub.submittedFileName}');
        }
      }
    }
    return Result.failure(AppError(code: 'not_found', message: 'فایل تمرین ارسالی یافت نشد'));
  }

  Future<Result<AssignmentModel>> updateAssignment(AssignmentModel updatedAssignment) async {
    final idx = _assignments.indexWhere((a) => a.id == updatedAssignment.id);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    final modified = updatedAssignment.copyWith(updatedAt: DateTime.now());
    _assignments[idx] = modified;
    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteAssignment(String assignmentId) async {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    _assignments.removeAt(idx);
    _submissionsByAssignment.remove(assignmentId);
    notifyListeners();
    return Result.success(true);
  }

  Future<Result<AssignmentSubmissionModel>> gradeSubmission({
    required String assignmentId,
    required String submissionId,
    required int score,
    required String teacherFeedback,
  }) async {
    final list = _submissionsByAssignment[assignmentId];
    if (list == null) {
      return Result.failure(AppError(code: 'not_found', message: 'ارسالی یافت نشد'));
    }

    final idx = list.indexWhere((s) => s.submissionId == submissionId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'تکلیف ارسالی هنرجو یافت نشد'));
    }

    final updated = list[idx].copyWith(
      score: score,
      teacherFeedback: teacherFeedback,
      gradedAtJalali: JalaliUtils.formatJalali(DateTime.now()),
      status: SubmissionStatus.graded,
    );

    list[idx] = updated;
    notifyListeners();
    return Result.success(updated);
  }
}
