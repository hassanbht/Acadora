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

  /// Phase 6: seeds the server-mirror cache in tests only (production data comes from the API).
  @visibleForTesting
  void seedForTesting({
    List<AssignmentModel> assignments = const [],
    Map<String, List<AssignmentSubmissionModel>> submissions = const {},
  }) {
    _assignments
      ..clear()
      ..addAll(assignments);
    _submissionsByAssignment
      ..clear()
      ..addAll(submissions.map((k, v) => MapEntry(k, List.of(v))));
    notifyListeners();
  }

  List<AssignmentModel> getAssignments({String? classId, String? teacherName}) {
    return _assignments.where((a) {
      if (classId != null && a.classId != classId) return false;
      if (teacherName != null && !a.instructorName.contains(teacherName)) return false;
      return true;
    }).toList();
  }

  /// Phase 6: a server failure is surfaced as a failure (the cached list is not re-presented as fresh server data).
  Future<Result<List<AssignmentModel>>> fetchAssignments({String? classId, String? teacherName}) async {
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
        return <AssignmentModel>[];
      },
    );
    if (res.isFailure) return Result.failure(res.error);
    _assignments
      ..clear()
      ..addAll(res.value);
    notifyListeners();
    return res;
  }

  List<AssignmentSubmissionModel> getSubmissionsForAssignment(String assignmentId) {
    return _submissionsByAssignment[assignmentId] ?? [];
  }

  /// Phase 6: the assignment only enters the cache after the server accepted it, with the server id.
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
    final hasStoredAttachment = attachmentUrl != null && attachmentUrl.isNotEmpty;
    final draft = AssignmentModel(
      id: '',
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
      attachmentFileName: hasStoredAttachment ? attachmentFileName : null,
      attachmentUrl: hasStoredAttachment ? attachmentUrl : null,
      attachmentSizeBytes: hasStoredAttachment ? attachmentSizeBytes : null,
      submissionsCount: 0,
      totalStudentsCount: totalStudentsCount,
      isClosed: false,
    );

    final payload = draft.toJson()..remove('id');
    final res = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.assignments,
      data: payload,
      fromJson: (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
    if (res.isFailure) return Result.failure(res.error);
    final serverId = res.value['id']?.toString();
    if (serverId == null || serverId.isEmpty) {
      return Result.failure(const AppError(code: 'invalid_response', message: 'invalid_response'));
    }

    final created = draft.copyWith(id: serverId);
    _assignments.insert(0, created);
    _submissionsByAssignment[serverId] = [];
    notifyListeners();
    return Result.success(created);
  }

  /// آپلود فایل پیوست تکلیف با بازگرداندن متادیتای ذخیره‌شده در سرور.
  /// Phase 6: no invented storage URL — without bytes or on upload failure a failure is returned.
  Future<Result<Map<String, dynamic>>> uploadAssignmentAttachment({
    required String fileName,
    required int fileSizeBytes,
    List<int>? bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (bytes == null || bytes.isEmpty) {
      return Result.failure(const AppError(code: 'no_file_bytes', message: 'no_file_bytes'));
    }
    final uploadRes = await _fileStorage.uploadBytes(
      bytes: bytes,
      fileName: fileName,
      category: 'assignments',
      onProgress: onProgress,
    );
    if (uploadRes.isFailure) return Result.failure(uploadRes.error);
    final stored = uploadRes.value;
    return Result.success({
      'fileId': stored.fileId,
      'fileName': stored.fileName,
      'fileUrl': stored.downloadUrl,
      'fileSizeBytes': stored.sizeBytes,
      'uploadedAt': stored.createdAtUtc.toIso8601String(),
    });
  }

  /// دانلود فایل پیوست تکلیف — only the URL the server stored.
  Future<Result<String>> downloadAssignmentAttachment(String assignmentId) async {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }
    final url = _assignments[idx].attachmentUrl;
    if (url == null || url.isEmpty) {
      return Result.failure(const AppError(code: 'no_attachment', message: 'این تکلیف فایل پیوست ندارد'));
    }
    return Result.success(url);
  }

  /// ثبت و ارسال فایل تمرین توسط دانش‌آموز.
  /// Phase 6: cached only after the server accepted it (server id); no invented file URL/size.
  Future<Result<AssignmentSubmissionModel>> submitStudentHomework({
    required String assignmentId,
    required String studentId,
    required String studentName,
    required String submittedFileName,
    String? submittedFileUrl,
    int? submittedFileSizeBytes,
    String? studentNotes,
  }) async {
    final now = DateTime.now();
    final submittedAtJalali =
        '${JalaliUtils.formatJalali(now)} ساعت ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    final payload = <String, dynamic>{
      'assignmentId': assignmentId,
      'studentId': studentId,
      'studentPersonId': studentId,
      'studentName': studentName,
      'submittedFileName': submittedFileName,
      'submittedFileUrl': submittedFileUrl,
      'fileAttachmentUrl': submittedFileUrl,
      'submittedFileSizeBytes': submittedFileSizeBytes,
      'studentNotes': studentNotes,
    };
    final res = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.submitHomework(assignmentId),
      data: payload,
      fromJson: (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
    if (res.isFailure) return Result.failure(res.error);
    final serverId = res.value['id']?.toString();
    if (serverId == null || serverId.isEmpty) {
      return Result.failure(const AppError(code: 'invalid_response', message: 'invalid_response'));
    }

    final submission = AssignmentSubmissionModel(
      submissionId: serverId,
      assignmentId: assignmentId,
      studentId: studentId,
      studentName: studentName,
      submittedAtJalali: submittedAtJalali,
      submittedFileName: submittedFileName,
      submittedFileUrl: submittedFileUrl,
      submittedFileSizeBytes: submittedFileSizeBytes,
      studentNotes: studentNotes,
      status: SubmissionStatus.submitted,
    );

    final list = _submissionsByAssignment.putIfAbsent(assignmentId, () => []);
    final existingIdx = list.indexWhere((s) => s.studentId == studentId);
    if (existingIdx != -1) {
      list[existingIdx] = submission;
    } else {
      list.insert(0, submission);
    }

    final asgIdx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (asgIdx != -1) {
      _assignments[asgIdx] = _assignments[asgIdx].copyWith(submissionsCount: list.length);
    }

    notifyListeners();
    return Result.success(submission);
  }

  /// دانلود فایل تمرین ارسالی هنرجو — only the URL the server stored.
  Future<Result<String>> downloadSubmissionFile(String submissionId) async {
    for (final submissions in _submissionsByAssignment.values) {
      for (final sub in submissions) {
        if (sub.submissionId == submissionId) {
          final url = sub.submittedFileUrl;
          if (url == null || url.isEmpty) {
            return Result.failure(const AppError(code: 'no_attachment', message: 'فایل تمرین ارسالی یافت نشد'));
          }
          return Result.success(url);
        }
      }
    }
    return Result.failure(const AppError(code: 'not_found', message: 'فایل تمرین ارسالی یافت نشد'));
  }

  /// Phase 6: the cache is only changed after the server accepted the update.
  Future<Result<AssignmentModel>> updateAssignment(AssignmentModel updatedAssignment) async {
    final idx = _assignments.indexWhere((a) => a.id == updatedAssignment.id);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    final modified = updatedAssignment.copyWith(updatedAt: DateTime.now());
    final res = await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.assignmentDetail(updatedAssignment.id),
      data: modified.toJson(),
      fromJson: (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
    if (res.isFailure) return Result.failure(res.error);

    final serverId = res.value['id']?.toString();
    final saved = (serverId != null && serverId.isNotEmpty && serverId != modified.id)
        ? modified.copyWith(id: serverId)
        : modified;
    final currentIdx = _assignments.indexWhere((a) => a.id == updatedAssignment.id);
    if (currentIdx != -1) {
      _assignments[currentIdx] = saved;
    }
    notifyListeners();
    return Result.success(saved);
  }

  /// Phase 6: removed from the cache only after the server confirmed the delete.
  Future<Result<bool>> deleteAssignment(String assignmentId) async {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'تکلیف کلاسی مورد نظر یافت نشد'));
    }

    final res = await _apiClient.delete<dynamic>(
      ApiEndpoints.assignmentDetail(assignmentId),
      fromJson: (json) => json,
    );
    if (res.isFailure) return Result.failure(res.error);

    _assignments.removeWhere((a) => a.id == assignmentId);
    _submissionsByAssignment.remove(assignmentId);
    notifyListeners();
    return Result.success(true);
  }

  /// Phase 6: the grade is only cached after the server accepted it.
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

    final res = await _apiClient.post<dynamic>(
      ApiEndpoints.gradeSubmission(assignmentId, submissionId),
      data: updated.toJson(),
      fromJson: (json) => json,
    );
    if (res.isFailure) return Result.failure(res.error);

    final currentIdx = list.indexWhere((s) => s.submissionId == submissionId);
    if (currentIdx != -1) list[currentIdx] = updated;
    notifyListeners();
    return Result.success(updated);
  }
}
