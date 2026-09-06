import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/online/presentation/online_classroom_screen.dart';
import 'package:acadora_mobile/features/online/presentation/assignment_submission_screen.dart';
import 'package:acadora_mobile/features/online/application/online_classroom_controller.dart';
import 'package:acadora_mobile/features/online/data/online_classroom_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 6 — Online Classroom & Assignment Tests', () {
    setUp(() {
      OnlineClassroomRepository.seedForTesting(
        activeSession: OnlineLiveSessionModel(
          sessionId: 'ses-live-01',
          courseTitle: 'کارگاه آنلاین تصویرسازی دیجیتال کاراکتر',
          teacherName: 'استاد علیرضا کاظمی',
          joinUrl: 'https://live.acadora.ir/room/char-art',
          isLive: true,
          participantsCount: 14,
        ),
        recordings: [
          WhiteboardRecordingItem(
            recordingId: 'rec-01',
            title: 'جلسه اول: مبانی فرم و حجم در فوتوشاپ',
            sessionDate: '۱۴۰۳/۰۴/۱۵',
            durationMinutes: 75,
            videoUrl: 'https://cdn.acadora.ir/rec1.mp4',
          ),
          WhiteboardRecordingItem(
            recordingId: 'rec-02',
            title: 'جلسه دوم: رنگ‌آمیزی و سایه‌زنی تخت',
            sessionDate: '۱۴۰۳/۰۴/۲۲',
            durationMinutes: 80,
            videoUrl: 'https://cdn.acadora.ir/rec2.mp4',
          ),
        ],
        assignments: [
          StudentAssignmentItem(
            assignmentId: 'asg-1',
            title: 'طراحی خطی کاراکتر کارتونی (Line Art)',
            description: 'طراحی ۲ نمای روبرو و سه‌رخ با خطوط تمیز',
            dueDate: '۱۴۰۳/۰۵/۰۱',
            attachmentFileName: 'ref_character.pdf',
            score: 95,
            teacherFeedback: 'خطوط بسیار روان و تمیز هستند، عالی!',
            isSubmitted: true,
          ),
          StudentAssignmentItem(
            assignmentId: 'asg-2',
            title: 'پالت رنگی و سایه‌زنی تخت (Flat Shading)',
            description: 'انتخاب ۵ رنگ اصلی و سایه‌زنی جهت‌دار',
            dueDate: '۱۴۰۳/۰۵/۰۸',
            attachmentFileName: null,
            score: null,
            isSubmitted: false,
          ),
        ],
      );
    });

    tearDown(() {
      OnlineClassroomRepository.resetForTesting();
    });

    testWidgets('OnlineClassroomScreen renders live room tab and whiteboard tab', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: OnlineClassroomScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کلاس آنلاین و وایت‌برد — آکادورا'), findsOneWidget);
      expect(find.text('اتاق کلاس زنده'), findsOneWidget);
      expect(find.text('آرشیو ضبط وایت‌برد'), findsOneWidget);
      expect(find.text('کارگاه آنلاین تصویرسازی دیجیتال کاراکتر'), findsOneWidget);
      expect(find.text('گفتگوی زنده کلاس'), findsOneWidget);
    });

    testWidgets('AssignmentSubmissionScreen renders homework list and grades', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AssignmentSubmissionScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کارتابل تکالیف و پروژه‌ها'), findsOneWidget);
      expect(find.text('طراحی خطی کاراکتر کارتونی (Line Art)'), findsOneWidget);
      expect(find.text('پالت رنگی و سایه‌زنی تخت (Flat Shading)'), findsOneWidget);
      expect(find.text('نمره کسب‌شده: ۹۵ از ۱۰۰'), findsOneWidget);
    });

    test('OnlineClassroomController toggles audio/video and submits homework', () async {
      final client = ApiClient();
      final repository = OnlineClassroomRepository(client);
      final controller = OnlineClassroomController(repository);

      await controller.loadClassroomData();

      expect(controller.state.liveSession, isNotNull);
      expect(controller.state.recordings.length, 2);
      expect(controller.state.assignments.length, 2);

      // Toggle mic
      expect(controller.state.isMicMuted, false);
      controller.toggleMic();
      expect(controller.state.isMicMuted, true);

      // Send live chat
      controller.sendLiveChatMessage('تمرین ارسال شد استاد');
      expect(controller.state.chatMessages.last, contains('تمرین ارسال شد استاد'));

      // Submit assignment
      final submitResult = await controller.submitAssignment('asg-1', 'line_art_v1.png');
      expect(submitResult.isSuccess, true);
      expect(controller.state.isAssignmentSubmitted, true);
    });
  });
}
