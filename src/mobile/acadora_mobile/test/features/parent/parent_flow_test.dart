import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/parent/presentation/widgets/multi_child_selector_widget.dart';
import 'package:acadora_mobile/features/parent/application/parent_controller.dart';
import 'package:acadora_mobile/features/parent/data/parent_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/invoices_and_wallet_screen.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 4 — Parent Shell, Multi-Child & Wallet Tests', () {
    testWidgets('MultiChildSelectorWidget renders children names and switches selection', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MultiChildSelectorWidget(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);

      // Tap on second child
      await tester.tap(find.text('امیرعلی کاظمی'));
      await tester.pumpAndSettle();
    });

    testWidgets('InvoicesAndWalletScreen renders wallet card and invoice list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: InvoicesAndWalletScreen(),
        ),
      );

      expect(find.text('صورتحساب‌ها و کیف پول'), findsOneWidget);
      expect(find.text('موجودی کیف پول اختصاصی'), findsOneWidget);
      expect(find.text('افزایش موجودی کیف پول'), findsOneWidget);
      expect(find.text('قسط دوم شهریه ترم تابستان — آوا'), findsOneWidget);
      expect(find.text('در انتظار پرداخت'), findsOneWidget);
    });

    test('ParentController loads children and handles makeup booking', () async {
      final client = ApiClient();
      final repository = ParentRepository(client);
      final controller = ParentController(repository);

      await controller.loadChildren();

      expect(controller.state.children.length, 2);
      expect(controller.state.activeChild?.fullName, 'آوا کاظمی');
      expect(controller.state.activeChildSchedule.length, 2);

      // Switch to second child
      await controller.selectChild(1);
      expect(controller.state.activeChild?.fullName, 'امیرعلی کاظمی');
      expect(controller.state.activeChildSchedule.length, 1);

      // Book makeup session
      final bookResult = await controller.bookMakeupSession('c2', '1405/05/28');
      expect(bookResult.isSuccess, true);
      expect(controller.state.makeupBookedSuccess, true);
    });
  });
}
