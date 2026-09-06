import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/evaluations/digital_certificate_viewer_screen.dart';
import 'package:acadora_mobile/features/finance/expense_management_screen.dart';
import 'package:acadora_mobile/features/manager/actionable_operational_dashboard.dart';
import 'package:acadora_mobile/features/parent/child_pickup_management_screen.dart';
import 'package:acadora_mobile/features/parent/parent_family_dashboard_screen.dart';

void main() {
  group('ChildPickupManagementScreen Tests', () {
    testWidgets('Renders pickup persons and opens QR bottomsheet', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ChildPickupManagementScreen(),
        ),
      
              ),
            );

      expect(find.text('مدیریت تحویل کودک و اشخاص مجاز'), findsOneWidget);
      expect(find.text('زهرا رضایی'), findsOneWidget);
      expect(find.text('حسین بهتویی'), findsOneWidget);

      // Open QR sheet
      final qrButton = find.text('نمایش بارکد و رمز تحویل فرزند امروز');
      await tester.ensureVisible(qrButton);
      await tester.pumpAndSettle();
      await tester.tap(qrButton);
      await tester.pumpAndSettle();

      expect(find.text('مجوز الکترونیکی تحویل کودک'), findsOneWidget);
    });
  });

  group('ParentFamilyDashboardScreen Tests', () {
    testWidgets('Switches between children and renders consolidated stats', (tester) async {
      FamilyChildModel? selectedChild;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ParentFamilyDashboardScreen(
            onChildSelected: (child) {
              selectedChild = child;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('داشبورد تجمیعی خانواده و فرزندان'), findsOneWidget);
      expect(find.text('آرتین بهتویی'), findsWidgets);
      expect(find.text('رونیکا بهتویی'), findsOneWidget);

      // Switch to Ronika
      await tester.tap(find.text('رونیکا بهتویی'));
      await tester.pumpAndSettle();

      expect(selectedChild, isNotNull);
      expect(selectedChild!.name, equals('رونیکا بهتویی'));
      expect(find.text('نقاشی خلاق و تصویرسازی کودک سطح ۱'), findsOneWidget);
    });
  });

  group('DigitalCertificateViewerScreen Tests', () {
    testWidgets('Renders certificate details and QR code seal', (tester) async {
      bool shared = false;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: DigitalCertificateViewerScreen(
            onShare: () {
              shared = true;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('آکادمی هنر و فناوری آکادورا'), findsOneWidget);
      expect(find.text('اصالت‌سنجی برخط گواهینامه'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.share));
      await tester.pump();

      expect(shared, isTrue);
    });
  });

  group('ActionableOperationalDashboard Tests', () {
    testWidgets('Renders KPI metrics and triggers actionable alerts', (tester) async {
      ActionAlertModel? triggeredAlert;
      String? clickedQuickAction;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ActionableOperationalDashboard(
            onAlertAction: (alert) {
              triggeredAlert = alert;
            },
            onQuickAction: (action) {
              clickedQuickAction = action;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('داشبورد عملیاتی و اقدامات سریع'), findsOneWidget);
      expect(find.text('کلاس‌های امروز'), findsOneWidget);
      expect(find.text('هشدارهای عملیاتی فوری (نیازمند اقدام)'), findsOneWidget);

      // Click first action button
      final firstAlertButton = find.text('ثبت جلسه جبرانی / تماس با والد');
      await tester.ensureVisible(firstAlertButton);
      await tester.pumpAndSettle();
      await tester.tap(firstAlertButton);
      await tester.pumpAndSettle();

      expect(triggeredAlert, isNotNull);
      expect(triggeredAlert!.id, equals('alt-1'));

      // Click quick action button
      final quickBtn = find.text('+ ثبت‌نام هنرجو');
      await tester.ensureVisible(quickBtn);
      await tester.pumpAndSettle();
      await tester.tap(quickBtn);
      await tester.pumpAndSettle();

      expect(clickedQuickAction, equals('+ ثبت‌نام هنرجو'));
    });
  });

  group('ExpenseManagementScreen Tests', () {
    testWidgets('Renders cashflow summary and filters expenses', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: ExpenseManagementScreen(),
        ),
      
              ),
            );

      expect(find.text('مدیریت هزینه‌ها و تراز نقدینگی'), findsOneWidget);
      expect(find.text('تراز مالی و سود خالص ماهانه'), findsOneWidget);
      expect(find.text('خرید کاغذ طراحی و رنگ اکریلیک'), findsOneWidget);

      // Tap filter chip
      await tester.tap(find.text('قبوض و انرژی'));
      await tester.pumpAndSettle();

      expect(find.text('تمدید اشتراک اینترنت پرسرعت و فیبر نوری'), findsOneWidget);
      expect(find.text('خرید کاغذ طراحی و رنگ اکریلیک'), findsNothing);
    });
  });
}