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
  final String dueDate;
  final String? submittedFileName;
  final int? score; // e.g. 95
  final String? teacherFeedback;
  final bool isSubmitted;

  StudentAssignmentItem({
    required this.assignmentId,
    required this.title,
    required this.dueDate,
    this.submittedFileName,
    this.score,
    this.teacherFeedback,
    this.isSubmitted = false,
  });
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

  Future<Result<List<StudentAssignmentItem>>> getAssignments() async {
    return Result.success([
      StudentAssignmentItem(
        assignmentId: 'asg-1',
        title: 'طراحی خطی کاراکتر کارتونی (Line Art)',
        dueDate: '۱۴۰۵/۰۵/۳۰',
        isSubmitted: false,
      ),
      StudentAssignmentItem(
        assignmentId: 'asg-2',
        title: 'پالت رنگی و سایه‌زنی تخت (Flat Shading)',
        dueDate: '۱۴۰۵/۰۵/۲۲',
        submittedFileName: 'character_flat_v1.png',
        score: 95,
        teacherFeedback: 'ترکیب‌بندی عالی و انتخاب پالت رنگی بسیار هوشمندانه. آفرین!',
        isSubmitted: true,
      ),
    ]);
  }

  Future<Result<bool>> submitAssignment(String assignmentId, String fileName) async {
    return Result.success(true);
  }
}
