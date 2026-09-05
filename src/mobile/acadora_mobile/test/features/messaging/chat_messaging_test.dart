import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/messaging/presentation/chat_screen.dart';
import 'package:acadora_mobile/features/messaging/application/messaging_controller.dart';
import 'package:acadora_mobile/features/messaging/data/messaging_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 7 — In-App Messaging & Safety Shield Tests', () {
    testWidgets('ChatScreen renders teacher header and working hours policy banner', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ChatScreen(teacherName: 'استاد علیرضا کاظمی'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('استاد علیرضا کاظمی'), findsOneWidget);
      expect(find.text('ساعات مجاز ارتباط با اساتید: ۸:۰۰ الی ۲۰:۰۰ (پیام‌های شبانه فردا صبح تحویل داده می‌شوند)'), findsOneWidget);
      expect(find.text('پیام خود را بنویسید...'), findsOneWidget);
    });

    test('MessagingController filters Iranian phone numbers from chat content', () async {
      final client = ApiClient();
      final repository = MessagingRepository(client);
      final controller = MessagingController(repository);

      await controller.loadMessages();

      final result = await controller.sendMessage('سلام، لطفا با شماره من 09129876543 تماس بگیرید');

      expect(result.isSuccess, true);
      final sentMessage = controller.state.messages.last;
      expect(sentMessage.content, contains('[شماره تماس فیلتر شد]'));
      expect(sentMessage.content, isNot(contains('09129876543')));
      expect(sentMessage.warningMessage, contains('شماره تماس جهت حفظ حریم خصوصی فیلتر شد'));
    });

    test('MessagingController marks night-time messages as delayed for working hours', () async {
      final client = ApiClient();
      final repository = MessagingRepository(client);
      final controller = MessagingController(repository);

      // Enable simulated night mode (after 20:00)
      controller.setSimulatedNightTime(true);

      final result = await controller.sendMessage('تکلیف جلسه بعدی چیست؟');

      expect(result.isSuccess, true);
      final sentMessage = controller.state.messages.last;
      expect(sentMessage.isDelayedForWorkingHours, true);
      expect(sentMessage.warningMessage, contains('پیام در ساعات استراحت ثبت شد'));
    });
  });
}
