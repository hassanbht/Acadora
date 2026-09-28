import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/kiosk/presentation/kiosk_scanner_screen.dart';
import 'package:acadora_mobile/features/kiosk/presentation/widgets/pickup_guard_dialog.dart';
import 'package:acadora_mobile/features/kiosk/application/kiosk_controller.dart';
import 'package:acadora_mobile/features/kiosk/data/kiosk_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

import 'package:acadora_mobile/features/staff/data/staff_repository.dart';

void main() {
  group('App Phase 5 — Kiosk Shell & Child Pickup Tests', () {
    testWidgets('KioskScannerScreen renders kiosk layout and scan buttons',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: KioskScannerScreen(),
          ),
        ),
      );

      expect(find.text('کیوسک هوشمند حضور و غیاب '), findsOneWidget);
      expect(find.text('اسکن QR کد پویا (ورود)'), findsOneWidget);
      expect(find.text('تحویل کودک (خروج)'), findsOneWidget);
      expect(find.text('آخرین رویدادهای ثبت‌شده'), findsOneWidget);
    });

    testWidgets('PickupGuardDialog displays authorized pickup persons',
        (tester) async {
      final samplePersons = [
        AuthorizedPickupPersonModel(
          personId: 'p1',
          fullName: 'علیرضا کاظمی',
          relation: 'پدر',
          phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
        ),
        AuthorizedPickupPersonModel(
          personId: 'p2',
          fullName: 'اصغر مرادی',
          relation: 'راننده سرویس ۴',
          phoneNumber: '۰۹۳۵۲۲۲۰۰۰۳',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: PickupGuardDialog(
                authorizedPersons: samplePersons,
                studentName: 'آوا کاظمی',
              ),
            ),
          ),
        ),
      );

      expect(find.text('اشخاص مجاز تحویل آوا کاظمی'), findsOneWidget);
      expect(find.text('علیرضا کاظمی'), findsOneWidget);
      expect(find.text('اصغر مرادی'), findsOneWidget);
      expect(find.text('تایید تحویل'), findsNWidgets(2));
    });

    test('KioskController handles QR scan and confirms child pickup', () async {
      StaffRepository.seedForTesting(
        profiles: {
          'std-101': Student360ProfileModel(
            studentId: 'TOTP_SAMPLE_PAYLOAD',
            fullName: 'آوا کاظمی',
            nationalCode: '0012345678',
            phoneNumber: '09121110001',
            guardianName: 'علیرضا کاظمی',
            guardianPhone: '09121110001',
            activeCoursesCount: 1,
            attendanceRatePercent: 95,
            financialBalanceTomans: 0,
            enrolledCourses: ['دوره نقاشی دیجیتال'],
            recentInvoices: [],
          ),
        },
      );
      addTearDown(() => StaffRepository.resetForTesting());

      final client = ApiClient();
      final repository = KioskRepository(client);
      final controller = KioskController(repository);

      await controller.scanQrCode('TOTP_SAMPLE_PAYLOAD');

      expect(controller.state.lastScanResult, isNotNull);
      expect(controller.state.lastScanResult!.studentName, 'آوا کاظمی');
      expect(controller.state.recentScans.length, 1);

      // Confirm child pickup
      final confirmResult = await controller.confirmPickup('p-1');
      expect(confirmResult.isSuccess, true);
      expect(controller.state.isPickupConfirmed, true);
    });
  });
}
