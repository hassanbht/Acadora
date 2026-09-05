import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final onlineClassroomRepositoryProvider = Provider<OnlineClassroomRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return OnlineClassroomRepository(apiClient);
});

class OnlineLiveSessionModel {
  final String sessionId;
  final String courseTitle;
  final String teacherName;
  final String joinUrl;
  final bool isLive;
  final int participantsCount;

  OnlineLiveSessionModel({
    required this.sessionId,
    required this.courseTitle,
    required this.teacherName,
    required this.joinUrl,
    required this.isLive,
    required this.participantsCount,
  });
}

class WhiteboardRecordingItem {
  final String recordingId;
  final String title;
  final String sessionDate;
  final int durationMinutes;
  final String videoUrl;

  WhiteboardRecordingItem({
    required this.recordingId,
    required this.title,
    required this.sessionDate,
    required this.durationMinutes,
    required this.videoUrl,
  });
}

class StudentAssignmentItem {
  final String assignmentId;
  final String title;
  final String? description;
  final String dueDate;
  final String? attachmentFileName;
  final String? attachmentUrl;
  final int? attachmentSizeBytes;
  final String? submittedFileName;
  final String? submittedFileUrl;
  final int? submittedFileSizeBytes;
  final String? submittedNotes;
  final int? score; // e.g. 95
  final String? teacherFeedback;
  final bool isSubmitted;

  StudentAssignmentItem({
    required this.assignmentId,
    required this.title,
    this.description,
    required this.dueDate,
    this.attachmentFileName,
    this.attachmentUrl,
    this.attachmentSizeBytes,
    this.submittedFileName,
    this.submittedFileUrl,
    this.submittedFileSizeBytes,
    this.submittedNotes,
    this.score,
    this.teacherFeedback,
    this.isSubmitted = false,
  });

  StudentAssignmentItem copyWith({
    String? submittedFileName,
    String? submittedFileUrl,
    int? submittedFileSizeBytes,
    String? submittedNotes,
    int? score,
    String? teacherFeedback,
    bool? isSubmitted,
  }) {
    return StudentAssignmentItem(
      assignmentId: assignmentId,
      title: title,
      description: description,
      dueDate: dueDate,
      attachmentFileName: attachmentFileName,
      attachmentUrl: attachmentUrl,
      attachmentSizeBytes: attachmentSizeBytes,
      submittedFileName: submittedFileName ?? this.submittedFileName,
      submittedFileUrl: submittedFileUrl ?? this.submittedFileUrl,
      submittedFileSizeBytes: submittedFileSizeBytes ?? this.submittedFileSizeBytes,
      submittedNotes: submittedNotes ?? this.submittedNotes,
      score: score ?? this.score,
      teacherFeedback: teacherFeedback ?? this.teacherFeedback,
      isSubmitted: isSubmitted ?? this.isSubmitted,
    );
  }
}

class OnlineClassroomRepository {
  final ApiClient _apiClient;

  OnlineClassroomRepository(this._apiClient);

  Future<Result<OnlineLiveSessionModel>> getActiveLiveSession() async {
    return Result.success(
      OnlineLiveSessionModel(
        sessionId: 'online-301',
        courseTitle: 'کارگاه آنلاین تصویرسازی دیجیتال کاراکتر',
        teacherName: 'استاد علیرضا کاظمی',
        joinUrl: 'https://live.acadora.ir/room/session-301',
        isLive: true,
        participantsCount: 14,
      ),
    );
  }

  Future<Result<List<WhiteboardRecordingItem>>> getRecordingsArchive() async {
    return Result.success([
      WhiteboardRecordingItem(
        recordingId: 'rec-1',
        title: 'جلسه ۳: اصول سایه‌زنی و رنگ‌آمیزی برداری در فتوشاپ',
        sessionDate: '۱۴۰۵/۰۵/۲۴',
        durationMinutes: 85,
        videoUrl: 'https://storage.acadora.ir/recordings/rec-1.mp4',
      ),
      WhiteboardRecordingItem(
        recordingId: 'rec-2',
        title: 'جلسه ۲: مبانی پرسپکتیو دو نقطه‌ای و ساختار کاراکتر',
        sessionDate: '۱۴۰۵/۰۵/۲۱',
        durationMinutes: 90,
        videoUrl: 'https://storage.acadora.ir/recordings/rec-2.mp4',
      ),
    ]);
  }

  final List<StudentAssignmentItem> _studentAssignments = [
    StudentAssignmentItem(
      assignmentId: 'asg-1',
      title: 'طراحی خطی کاراکتر کارتونی (Line Art)',
      description: 'طراحی خطوط اصلی و تفکیک لایه‌های بدن، چشم‌ها و لباس کاراکتر با ضخامت خطوط پویا.',
      dueDate: '۱۴۰۵/۰۵/۳۰',
      attachmentFileName: 'line_art_guide_and_brush_pack.pdf',
      attachmentUrl: 'https://storage.acadora.ir/assignments/line_art_guide_and_brush_pack.pdf',
      attachmentSizeBytes: 4194304, // 4 MB
      isSubmitted: false,
    ),
    StudentAssignmentItem(
      assignmentId: 'asg-2',
      title: 'پالت رنگی و سایه‌زنی تخت (Flat Shading)',
      description: 'انتخاب سه پالت رنگی گرم، سرد و خنثی و پیاده‌سازی روی مدل تمرین کلاسی.',
      dueDate: '۱۴۰۵/۰۵/۲۲',
      attachmentFileName: 'color_palette_reference_grid.png',
      attachmentUrl: 'https://storage.acadora.ir/assignments/color_palette_reference_grid.png',
      attachmentSizeBytes: 2097152, // 2 MB
      submittedFileName: 'character_flat_v1.png',
      submittedFileUrl: 'https://storage.acadora.ir/submissions/character_flat_v1.png',
      submittedFileSizeBytes: 3145728, // 3 MB
      submittedNotes: 'استاد گرامی، سایه‌زنی پوست بر اساس پالت گرم کار شده است.',
      score: 95,
      teacherFeedback: 'ترکیب‌بندی عالی و انتخاب پالت رنگی بسیار هوشمندانه. آفرین!',
      isSubmitted: true,
    ),
  ];

  Future<Result<List<StudentAssignmentItem>>> getAssignments() async {
    return Result.success(List.from(_studentAssignments));
  }

  Future<Result<String>> downloadAssignmentAttachment(String assignmentId) async {
    await Future.delayed(const Duration(milliseconds: 350));
    final asg = _studentAssignments.firstWhere(
      (a) => a.assignmentId == assignmentId,
      orElse: () => throw Exception('Assignment not found'),
    );
    if (asg.attachmentFileName == null) {
      return Result.failure(AppError(code: 'no_file', message: 'این تکلیف فایل پیوست ندارد'));
    }
    return Result.success(asg.attachmentUrl ?? 'https://storage.acadora.ir/assignments/${asg.attachmentFileName}');
  }

  Future<Result<String>> downloadSubmittedSolution(String assignmentId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final asg = _studentAssignments.firstWhere(
      (a) => a.assignmentId == assignmentId,
      orElse: () => throw Exception('Assignment not found'),
    );
    if (asg.submittedFileName == null) {
      return Result.failure(AppError(code: 'no_file', message: 'فایل تمرین یافت نشد'));
    }
    return Result.success(asg.submittedFileUrl ?? 'https://storage.acadora.ir/submissions/${asg.submittedFileName}');
  }

  Future<Result<bool>> submitAssignment(
    String assignmentId,
    String fileName, {
    int? fileSizeBytes,
    String? notes,
  }) async {
    final idx = _studentAssignments.indexWhere((a) => a.assignmentId == assignmentId);
    if (idx != -1) {
      _studentAssignments[idx] = _studentAssignments[idx].copyWith(
        isSubmitted: true,
        submittedFileName: fileName,
        submittedFileUrl: 'https://storage.acadora.ir/submissions/$fileName',
        submittedFileSizeBytes: fileSizeBytes ?? 2621440,
        submittedNotes: notes,
      );
    }
    return Result.success(true);
  }
}
