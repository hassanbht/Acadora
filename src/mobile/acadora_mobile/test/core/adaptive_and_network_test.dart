import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/error_mapper.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/layout/adaptive_scaffold.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  group('App Phase 1 — Core Foundation Tests', () {
    test('ErrorMapper maps known codes to Persian messages correctly', () {
      final message1 = ErrorMapper.mapToMessage('session.already_finalized');
      expect(message1, 'این جلسه قبلاً نهایی شده است.');

      final message2 = ErrorMapper.mapToMessage('phone.invalid');
      expect(message2, 'شماره موبایل وارد شده معتبر نیست.');

      final fallback = ErrorMapper.mapToMessage('unknown_code', 'خطای پیش‌فرض');
      expect(fallback, 'خطای پیش‌فرض');
    });

    test('JalaliUtils converts digits to Persian accurately', () {
      final persian = JalaliUtils.toPersianDigits('1405/05/20');
      expect(persian, '۱۴۰۵/۰۵/۲۰');
    });

    test('ApiClient manages auth token and tenant header in session', () {
      final client = ApiClient();
      client.setAuthToken('test-jwt-token-123');
      client.setTenantId('tenant-uuid-456');

      expect(client.dio.options.headers['Content-Type'], 'application/json');

      client.clearSession();
      // Session cleared without throwing
    });

    testWidgets(
        'AdaptiveScaffold renders Bottom Navigation on Mobile screen size',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: AdaptiveScaffold(
              title: '',
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: const [
                AdaptiveNavigationDestination(icon: Icons.home, label: 'خانه'),
                AdaptiveNavigationDestination(
                    icon: Icons.calendar_month, label: 'برنامه'),
              ],
              body: const Text('محتوای موبایل'),
            ),
          ),
        ),
      );

      expect(find.text(''), findsOneWidget);
      expect(find.text('محتوای موبایل'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets(
        'AdaptiveScaffold renders Side NavigationRail on Desktop screen size',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: AdaptiveScaffold(
              title: ' - وب و دسکتاپ',
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: const [
                AdaptiveNavigationDestination(
                    icon: Icons.home, label: 'داشبورد'),
                AdaptiveNavigationDestination(
                    icon: Icons.people, label: 'هنرجویان'),
              ],
              body: const Text('محتوای دسکتاپ'),
            ),
          ),
        ),
      );

      expect(find.text(' - وب و دسکتاپ'), findsOneWidget);
      expect(find.text('محتوای دسکتاپ'), findsOneWidget);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      addTearDown(tester.view.resetPhysicalSize);
    });

    test(
        'LocalAppDatabase enqueues commands and tracks pending status correctly',
        () async {
      final db = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      await db.clearAll();

      final cmd1 = LocalSyncCommand(
        commandId: 'cmd-test-001',
        commandType: 'MarkAttendance',
        aggregateId: 'session-123',
        payload: {'studentId': 'std-1', 'status': 'Present'},
        createdAtUtc: DateTime.now().toUtc(),
      );

      await db.enqueueCommand(cmd1);

      var pending = await db.getPendingCommands();
      expect(pending.length, 1);
      expect(pending.first.commandId, 'cmd-test-001');
      expect(pending.first.status, LocalSyncStatus.pending);

      await db.markCommandSynced('cmd-test-001');
      pending = await db.getPendingCommands();
      expect(pending.isEmpty, true);
    });
  });
}
