import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/events/presentation/events_catalog_screen.dart';
import 'package:acadora_mobile/features/events/presentation/event_ticket_wallet_screen.dart';
import 'package:acadora_mobile/features/events/application/events_controller.dart';
import 'package:acadora_mobile/features/events/data/events_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/core/database/local_database.dart';

class _MockStaffAuthController extends AuthController {
  _MockStaffAuthController() : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(activeExperience: 'staff');
  }
}

class _MockParentAuthController extends AuthController {
  _MockParentAuthController() : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(activeExperience: 'parent');
  }
}

void main() {
  group('App Phase 12 — Workshops & Masterclass Events Hub Tests', () {
    testWidgets('EventsCatalogScreen renders masterclasses and remaining capacity', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: EventsCatalogScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('رویدادها و کارگاه‌های ویژه'), findsOneWidget);
      expect(find.textContaining('کانسپت آرت'), findsWidgets);
      expect(find.textContaining('باقیمانده'), findsWidgets);
      expect(find.textContaining('رزرو و صدور بلیت'), findsWidgets);
    });

    testWidgets('EventTicketWalletScreen displays user booked tickets and barcode', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: EventTicketWalletScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کیف بلیت‌های دیجیتال من'), findsOneWidget);
      expect(find.textContaining('بلیت'), findsWidgets);
    });

    test('EventsController loads events and books ticket successfully', () async {
      final client = ApiClient();
      final repository = EventsRepository(client);
      final controller = EventsController(repository);

      await controller.loadEvents();
      await controller.loadMyTickets();

      final initialTicketsCount = controller.state.myTickets.length;

      final bookResult = await controller.bookTicket(
        eventId: 'evt-02',
        attendeeName: 'امیرعلی کاظمی',
        seatsCount: 1,
      );

      expect(bookResult.isSuccess, true);
      expect(controller.state.isBookingSuccess, true);
      expect(controller.state.lastBookedTicket, isNotNull);
      expect(controller.state.lastBookedTicket!.attendeeName, 'امیرعلی کاظمی');
      expect(controller.state.myTickets.length, initialTicketsCount + 1);
    });

    testWidgets('EventsCatalogScreen hides admin button for parents/non-staff', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockParentAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: EventsCatalogScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Parents / non-staff must NOT see admin management icon or event types management button
      expect(find.byIcon(Icons.style_outlined), findsNothing);
      expect(find.byIcon(Icons.add_circle_outline), findsNothing);
      expect(find.byIcon(Icons.admin_panel_settings_outlined), findsNothing);
      expect(find.byTooltip('کیف بلیت‌های من'), findsOneWidget);
    });

    testWidgets('EventsCatalogScreen allows staff to define, edit and delete events', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockStaffAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: EventsCatalogScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Staff sees Event Types button, Add buttons, admin panel, and edit/delete on cards
      expect(find.byIcon(Icons.style_outlined), findsOneWidget);
      expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
      expect(find.byIcon(Icons.admin_panel_settings_outlined), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsWidgets);
      expect(find.byIcon(Icons.delete_outline), findsWidgets);

      // Tap on Add button to open dialog
      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();

      expect(find.text('تعریف رویداد / کارگاه جدید'), findsWidgets);
      expect(find.text('عنوان کارگاه / رویداد *'), findsOneWidget);
    });
  });
}
