import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/file_storage_repository.dart';
import '../../../core/result.dart';

final assignmentsRepositoryProvider = Provider<AssignmentsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final fileStorage = ref.watch(fileStorageRepositoryProvider);
  return AssignmentsRepository(apiClient, fileStorage);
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

  factory AssignmentSubmissionModel.fromJson(Map<String, dynamic> json) {
    return AssignmentSubmissionModel(
      submissionId: json['submissionId']?.toString() ?? json['id']?.toString() ?? '',
      assignmentId: json['assignmentId']?.toString() ?? '',
      studentId: json['studentId']?.toString() ?? '',
      studentName: json['studentName']?.toString() ?? '',
      submittedAtJalali: json['submittedAtJalali']?.toString() ?? '',
      submittedFileName: json['submittedFileName']?.toString() ?? '',
      submittedFileUrl: json['submittedFileUrl']?.toString(),
      submittedFileSizeBytes: json['submittedFileSizeBytes'] as int?,
      studentNotes: json['studentNotes']?.toString(),
      score: json['score'] as int?,
      teacherFeedback: json['teacherFeedback']?.toString(),
      gradedAtJalali: json['gradedAtJalali']?.toString(),
      status: json['status'] == 'graded' ? SubmissionStatus.graded : SubmissionStatus.submitted,
    );
  }

  Map<String, dynamic> toJson() => {
        'submissionId': submissionId,
        'assignmentId': assignmentId,
        'studentId': studentId,
        'studentName': studentName,
        'submittedAtJalali': submittedAtJalali,
        'submittedFileName': submittedFileName,
        'submittedFileUrl': submittedFileUrl,
        'submittedFileSizeBytes': submittedFileSizeBytes,
        'studentNotes': studentNotes,
        'score': score,
        'teacherFeedback': teacherFeedback,
        'gradedAtJalali': gradedAtJalali,
        'status': status.name,
      };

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
    this.totalStudentsCount = 0,
    this.isClosed = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : dueDate = dueDate ?? DateTime.now().add(const Duration(days: 5)),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  factory AssignmentModel.fromJson(Map<String, dynamic> json) {
    return AssignmentModel(
      id: json['id']?.toString() ?? '',
      classId: json['classId']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? '',
      instructorName: json['instructorName']?.toString() ?? '',
      sessionNumber: (json['sessionNumber'] is num) ? (json['sessionNumber'] as num).toInt() : 1,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      dueDateJalali: json['dueDateJalali']?.toString() ?? '',
      dueTime: json['dueTime']?.toString() ?? '۲۳:۵۹',
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      maxScore: (json['maxScore'] is num) ? (json['maxScore'] as num).toInt() : 100,
      attachmentFileName: json['attachmentFileName']?.toString(),
      attachmentUrl: json['attachmentUrl']?.toString(),
      attachmentSizeBytes: json['attachmentSizeBytes'] as int?,
      submissionsCount: (json['submissionsCount'] is num) ? (json['submissionsCount'] as num).toInt() : 0,
      totalStudentsCount: (json['totalStudentsCount'] is num) ? (json['totalStudentsCount'] as num).toInt() : 0,
      isClosed: json['isClosed'] == true,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'classId': classId,
        'classGroupId': classId,
        'courseTitle': courseTitle,
        'instructorName': instructorName,
        'sessionNumber': sessionNumber,
        'title': title,
        'description': description,
        'dueDateJalali': dueDateJalali,
        'dueTime': dueTime,
        'dueDate': dueDate.toIso8601String(),
        'dueDateUtc': dueDate.toUtc().toIso8601String(),
        'maxScore': maxScore,
        'attachmentFileName': attachmentFileName,
        'attachmentUrl': attachmentUrl,
        'attachmentSizeBytes': attachmentSizeBytes,
        'submissionsCount': submissionsCount,
        'totalStudentsCount': totalStudentsCount,
        'isClosed': isClosed,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  AssignmentModel copyWith({
    String? id,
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
      id: id ?? this.id,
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
  final FileStorageRepository _fileStorage;
  final List<AssignmentModel> _assignments = [];
  final Map<String, List<AssignmentSubmissionModel>> _submissionsByAssignment = {};

  AssignmentsRepository(this._apiClient, [FileStorageRepository? fileStorage])
      : _fileStorage = fileStorage ?? FileStorageRepository(_apiClient);

  List<AssignmentModel> getAssignments({String? classId, String? teacherName}) {
    return _assignments.where((a) {
      if (classId != null && a.classId != classId) return false;
      if (teacherName != null && !a.instructorName.contains(teacherName)) return false;
      return true;
    }).toList();
  }

  Future<Result<List<AssignmentModel>>> fetchAssignments({String? classId, String? teacherName}) async {
    try {
      final res = await _apiClient.get<List<AssignmentModel>>(
        ApiEndpoints.assignments,
        queryParameters: {
          if (classId != null) 'classId': classId,
          if (teacherName != null) 'teacherName': teacherName,
        },
        fromJson: (json) {
          if (json is List) {
            return json.map((e) => AssignmentModel.fromJson(e as Map<String, dynamic>)).toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        _assignments.clear();
        _assignments.addAll(res.value);
        notifyListeners();
        return res;
      }
    } catch (_) {}
    return Result.success(getAssignments(classId: classId, teacherName: teacherName));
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
    int totalStudentsCount = 0,
  }) async {
    final tempId = 'asg-${DateTime.now().millisecondsSinceEpoch}';
    final newAssignment = AssignmentModel(
      id: tempId,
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
      attachmentUrl: attachmentUrl ??
          (attachmentFileName != null ? 'https://storage.acadora.ir/assignments/$attachmentFileName' : null),
      attachmentSizeBytes: attachmentSizeBytes ?? (attachmentFileName != null ? 3145728 : null),
      submissionsCount: 0,
      totalStudentsCount: totalStudentsCount,
      isClosed: false,
    );

    _assignments.insert(0, newAssignment);
    _submissionsByAssignment[newAssignment.id] = [];
    notifyListeners();

    try {
      final res = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.assignments,
        data: newAssignment.toJson(),
        fromJson: (json) => json as Map<String, dynamic>,
      );
      if (res.isSuccess && res.value['id'] != null) {
        final serverId = res.value['id'].toString();
        final serverAssignment = newAssignment.copyWith(id: serverId);
        final idx = _assignments.indexWhere((a) => a.id == tempId);
        if (idx != -1) {
          _assignments[idx] = serverAssignment;
          final subs = _submissionsByAssignment.remove(tempId) ?? [];
          _submissionsByAssignment[serverId] = subs;
          notifyListeners();
        }
        return Result.success(serverAssignment);
      }
    } catch (_) {}

    return Result.success(newAssignment);
  }

  /// آپلود فایل پیوست تکلیف با بازگرداندن متادیتای ذخیره‌شده
  Future<Result<Map<String, dynamic>>> uploadAssignmentAttachment({
    required String fileName,
    required int fileSizeBytes,
    List<int>? bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (bytes != null && bytes.isNotEmpty) {
      final uploadRes = await _fileStorage.uploadBytes(
        bytes: bytes,
        fileName: fileName,
        category: 'assignments',
        onProgress: onProgress,
      );
      if (uploadRes.isSuccess) {
        final stored = uploadRes.value;
        return Result.success({
          'fileId': stored.fileId,
          'fileName': stored.fileName,
          'fileUrl': stored.downloadUrl,
          'fileSizeBytes': stored.sizeBytes,
          'uploadedAt': stored.createdAtUtc.toIso8601String(),
        });
      }
    }

    final fileUrl = 'https://storage.acadora.ir/assignments/$fileName';
    return Result.success({
      'fileName': fileName,
      'fileUrl': fileUrl,
      'fileSizeBytes': fileSizeBytes,
      'uploadedAt': DateTime.now().toIso8601String(),
    });
  }

  /// دانلود فایل پیوست تکلیف
  Future<Result<String>> downloadAssignmentAttachment(String assignmentId) async {
    final asg = _assignments.firstWhere(
      (a) => a.id == assignmentId,
      orElse: () => throw Exception('Assignment not found'),
    );
    if (asg.attachmentFileName == null) {
      return Result.failure(const AppError(code: 'no_attachment', message: 'این تکلیف فایل پیوست ندارد'));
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
      submittedAtJalali:
          '${JalaliUtils.formatJalali(DateTime.now())} ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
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

    try {
      await _apiClient.post(
        ApiEndpoints.submitHomework(assignmentId),
        data: submission.toJson(),
        fromJson: (json) => json,
      );
    } catch (_) {}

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

  /// دانلود فایل تمرین ارسالی هنرجو
  Future<Result<String>> downloadSubmissionFile(String submissionId) async {
    for (final submissions in _submissionsByAssignment.values) {
      for (final sub in submissions) {
        if (sub.submissionId == submissionId) {
          return Result.success(sub.submittedFileUrl ?? 'https://storage.acadora.ir/submissions/${sub.submittedFileName}');
        }
      }
    }
    return Result.failure(const AppError(code: 'not_found', message: 'فایل تمرین ارسالی یافت نشد'));
  }

  Future<Result<AssignmentModel>> updateAssignment(AssignmentModel updatedAssignment) async {
    final idx = _assignments.indexWhere((a) => a.id == updatedAssignment.id);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    final modified = updatedAssignment.copyWith(updatedAt: DateTime.now());
    _assignments[idx] = modified;

    try {
      final res = await _apiClient.put<Map<String, dynamic>>(
        ApiEndpoints.assignmentDetail(updatedAssignment.id),
        data: modified.toJson(),
        fromJson: (json) => json as Map<String, dynamic>,
      );
      if (res.isSuccess && res.value['id'] != null) {
        final serverId = res.value['id'].toString();
        if (serverId != modified.id) {
          final serverAssignment = modified.copyWith(id: serverId);
          _assignments[idx] = serverAssignment;
          notifyListeners();
          return Result.success(serverAssignment);
        }
      }
    } catch (_) {}

    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteAssignment(String assignmentId) async {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    _assignments.removeAt(idx);
    _submissionsByAssignment.remove(assignmentId);

    try {
      await _apiClient.delete(
        ApiEndpoints.assignmentDetail(assignmentId),
        fromJson: (json) => json,
      );
    } catch (_) {}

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
      return Result.failure(const AppError(code: 'not_found', message: 'ارسالی یافت نشد'));
    }

    final idx = list.indexWhere((s) => s.submissionId == submissionId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف ارسالی هنرجو یافت نشد'));
    }

    final updated = list[idx].copyWith(
      score: score,
      teacherFeedback: teacherFeedback,
      gradedAtJalali: JalaliUtils.formatJalali(DateTime.now()),
      status: SubmissionStatus.graded,
    );

    list[idx] = updated;

    try {
      await _apiClient.post(
        ApiEndpoints.gradeSubmission(assignmentId, submissionId),
        data: updated.toJson(),
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(updated);
  }
}

