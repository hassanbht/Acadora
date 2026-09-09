import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/ai/voice_observation_recorder_screen.dart';
import 'package:acadora_mobile/features/facilities/studio_rental_manager_screen.dart';
import 'package:acadora_mobile/features/messaging/parent_teacher_chat_screen.dart';
import 'package:acadora_mobile/features/reports/dynamic_report_builder_screen.dart';
import 'package:acadora_mobile/features/sync/offline_conflict_resolution_screen.dart';

void main() {
  group('VoiceObservationRecorderScreen Tests', () {
    testWidgets(
        'Toggles voice recording, renders transcription, and saves observation',
        (tester) async {
      String? savedTranscription;
      int? savedScore;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: VoiceObservationRecorderScreen(
            onSaveObservation: (t, s) {
              savedTranscription = t;
              savedScore = s;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('ثبت صوتی بازخورد کلاسی استاد'), findsOneWidget);
      expect(find.text('آرتین بهتویی'), findsOneWidget);

      // Tap mic to start
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pump();

      expect(find.byIcon(Icons.stop), findsOneWidget);

      // Tap stop to transcribe
      await tester.tap(find.byIcon(Icons.stop));
      await tester.pumpAndSettle();

      expect(find.textContaining('متن پیاده‌شده هوش مصنوعی'), findsOneWidget);
      expect(find.text('۹۵ از ۱۰۰'), findsOneWidget);

      // Save
      final saveBtn = find.text('تأیید و درج در پرونده و کارنامه هنرجو');
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pump();

      expect(savedScore, equals(95));
      expect(savedTranscription, isNotEmpty);
    });
  });

  group('ParentTeacherChatScreen Tests', () {
    testWidgets('Renders chat thread and sends message', (tester) async {
      String? sentText;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ParentTeacherChatScreen(
            teacherName: 'مدرس آزمایشی',
            studentName: 'دانش‌آموز آزمایشی',
            sampleMessages: [
              DirectChatMessageModel(
                sender: 'مدرس آزمایشی',
                text: 'پیام آزمایشی درباره عملکرد درخشانی دانش‌آموز.',
                isMe: false,
                timestamp: DateTime(2025, 1, 1),
              ),
            ],
            onSendMessage: (t) {
              sentText = t;
            },
          ),
        ),

              ),
            );
      await tester.pump();

      expect(find.text('مدرس آزمایشی'), findsOneWidget);
      expect(find.textContaining('عملکرد درخشانی'), findsOneWidget);

      // Type and send message
      await tester.enterText(
          find.byType(TextField), 'سلام استاد، تکلیف ارسال شد.');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();

      expect(sentText, equals('سلام استاد، تکلیف ارسال شد.'));
      expect(find.text('سلام استاد، تکلیف ارسال شد.'), findsOneWidget);
    });
  });

  group('OfflineConflictResolutionScreen Tests', () {
    testWidgets('Renders pending sync conflicts and resolves with device value',
        (tester) async {
      String? resolvedResolution;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: OfflineConflictResolutionScreen(
            sampleConflicts: [
              SyncConflictItemModel(
                id: 'conf-test-1',
                entityType: 'حضور و غیاب جلسه (SessionAttendance)',
                fieldName: 'وضعیت حضور دانش‌آموز آزمایشی',
                serverValue: 'غایب (ثبت‌شده توسط پذیرش شعبه)',
                deviceValue: 'حاضر با تاخیر (ثبت‌شده توسط تبلت استاد در اتاق)',
                conflictReason:
                    'ویرایش همزمان آفلاین در دو دستگاه مختلف قبل از سینک با سرور',
              ),
            ],
            onResolve: (id, res) {
              resolvedResolution = res;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('مرکز حل تعارضات همگام‌سازی آفلاین'), findsOneWidget);
      expect(find.textContaining('SessionAttendance'), findsOneWidget);
      expect(find.text('اعمال نسخه تبلت'), findsOneWidget);

      // Resolve
      await tester.tap(find.text('اعمال نسخه تبلت'));
      await tester.pump();

      expect(resolvedResolution, equals('UseDeviceValue'));
      expect(
          find.textContaining('دیتابیس Drift کاملاً سینک است'), findsOneWidget);
    });
  });

  group('DynamicReportBuilderScreen Tests', () {
    testWidgets('Configures columns and exports PDF report', (tester) async {
      String? exportedFormat;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: DynamicReportBuilderScreen(
            onExportReport: (title, format) {
              exportedFormat = format;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('موتور گزارش‌ساز پویا و خروجی رسمی'), findsOneWidget);
      expect(find.text('خروجی PDF رسمی'), findsOneWidget);

      // Export PDF
      final pdfBtn = find.text('خروجی PDF رسمی');
      await tester.ensureVisible(pdfBtn);
      await tester.pumpAndSettle();
      await tester.tap(pdfBtn);
      await tester.pump();

      expect(exportedFormat, equals('PDF'));
    });
  });

  group('StudioRentalManagerScreen Tests', () {
    testWidgets('Selects studio and submits booking with hours calculation',
        (tester) async {
      String? bookedStudio;
      int? bookedTotal;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: StudioRentalManagerScreen(
            onBook: (studio, renter, hours, total) {
              bookedStudio = studio;
              bookedTotal = total;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('مدیریت رزرو و اجاره استودیو و اتاق'), findsOneWidget);
      expect(find.text('استودیو ضبط انیمیشن و کروماکی'), findsWidgets);

      // Increase hours from 3 to 4
      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pump();

      expect(find.text('۴ ساعت'), findsWidgets);

      // Book
      final bookBtn = find.text('تأیید نهایی رزرو و صدور فاکتور اجاره');
      await tester.ensureVisible(bookBtn);
      await tester.pumpAndSettle();
      await tester.tap(bookBtn);
      await tester.pump();

      expect(bookedStudio, equals('استودیو ضبط انیمیشن و کروماکی'));
      expect(
          bookedTotal, equals(1000000)); // 4 hours * 250,000 = 1,000,000 Tomans
    });
  });
}