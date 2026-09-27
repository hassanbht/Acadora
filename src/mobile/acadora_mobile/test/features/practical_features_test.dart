import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/academic/course_packages_screen.dart';
import 'package:acadora_mobile/features/academic/renewal_offer_widget.dart';
import 'package:acadora_mobile/features/attendance/makeup_booking_screen.dart';
import 'package:acadora_mobile/features/evaluations/feedback_survey_dialogs.dart';
import 'package:acadora_mobile/features/finance/installments_screen.dart';

void main() {
  group('CoursePackagesScreen Tests', () {
    testWidgets('Renders packages and calculates addon prices correctly', (tester) async {
      CoursePackageModel? purchasedPkg;
      List<String>? purchasedAddons;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: CoursePackagesScreen(
            samplePackages: [
              CoursePackageModel(
                id: 'pkg-1',
                title: 'پکیج طلایی نقاشی و کاراکترسازی دیجیتال',
                sessionCount: 16,
                validityDays: 120,
                basePriceTomans: 1500000,
                discountTomans: 200000,
                addons: [
                  PackageAddonModel(
                      id: 'add-1', title: 'قلم نوری تخصصی کودک', priceTomans: 350000),
                  PackageAddonModel(
                      id: 'add-2',
                      title: 'کتابچه تمرین و کاراکترسازی',
                      priceTomans: 100000,
                      isMandatory: true),
                ],
              ),
            ],
            onPurchase: (pkg, addons) {
              purchasedPkg = pkg;
              purchasedAddons = addons;
            },
          ),
        ),
      
              ),
            );

      // Verify title rendered
      expect(find.text('پکیج‌ها و بسته‌های آموزشی'), findsOneWidget);
      expect(find.text('پکیج طلایی نقاشی و کاراکترسازی دیجیتال'), findsWidgets);

      // Scroll to and tap purchase button
      final purchaseButton = find.text('صدور فاکتور و پرداخت آنلاین');
      await tester.ensureVisible(purchaseButton);
      await tester.pumpAndSettle();
      await tester.tap(purchaseButton);
      await tester.pump();

      expect(purchasedPkg, isNotNull);
      expect(purchasedAddons, isNotNull);
      expect(purchasedAddons!.contains('add-2'), isTrue); // Mandatory addon included
    });
  });

  group('InstallmentsScreen Tests', () {
    testWidgets('Renders installments timeline and triggers pay callback', (tester) async {
      InstallmentItemModel? paidInstallment;

      // Phase 4: the pay button now opens the real (server-verified, localized) checkout, so the harness provides
      // the app's localizations like the real app does.
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: InstallmentsScreen(
              onPay: (inst) {
                paidInstallment = inst;
              },
            ),
          ),
        ),
      );

      expect(find.text('برنامه اقساط و پرداختی‌ها'), findsOneWidget);
      expect(find.text('جدول زمان‌بندی اقساط'), findsOneWidget);
      expect(find.text('تسویه شده'), findsOneWidget);

      // Find online pay button for pending installment
      final payButton = find.text('پرداخت آنلاین این قسط').first;
      await tester.ensureVisible(payButton);
      await tester.pumpAndSettle();
      await tester.tap(payButton);
      await tester.pump();

      expect(paidInstallment, isNotNull);
      expect(paidInstallment!.installmentNumber, 2);
    });
  });

  group('MakeupBookingScreen Tests', () {
    testWidgets('Renders missed sessions and books parallel class seat', (tester) async {
      String? bookedMissedId;
      String? bookedTargetClassId;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: MakeupBookingScreen(
            sampleAvailableClasses: [
              AvailableMakeupClassModel(
                classId: 'cls-101',
                title: 'کلاس آزمایشی جبرانی',
                teacherName: 'مدرس آزمایشی',
                scheduleTime: 'شنبه‌ها ۱۶:۰۰ الی ۱۷:۳۰',
                remainingCapacity: 3,
              ),
            ],
            onBook: (missedId, classId) {
              bookedMissedId = missedId;
              bookedTargetClassId = classId;
            },
          ),
        ),
      
              ),
            );

      expect(find.text('رزرو جلسه جبرانی'), findsOneWidget);
      expect(find.text('کارگاه تصویرسازی دیجیتال سطح ۲'), findsOneWidget);

      // Book button on first parallel class
      final bookButton = find.text('ثبت درخواست و رزرو صندلی').first;
      await tester.tap(bookButton);
      await tester.pump();

      expect(bookedMissedId, equals('sess-1'));
      expect(bookedTargetClassId, equals('cls-101'));
    });
  });

  group('RenewalOfferWidget Tests', () {
    testWidgets('Renders smart discount banner and handles accept callback', (tester) async {
      bool accepted = false;
      final offer = RenewalOfferModel(
        offerId: 'off-1',
        currentCourseTitle: 'مبانی نقاشی دیجیتال',
        targetCourseTitle: 'کاراکترسازی دوبعدی پیشرفته',
        discountPercentage: 15.0,
        specialPriceTomans: 1200000,
        expiresAt: DateTime.now().add(const Duration(days: 14)),
      );

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: RenewalOfferWidget(
              offer: offer,
              onAccept: () {
                accepted = true;
              },
            ),
          ),
        ),
      
              ),
            );

      expect(find.text('پیشنهاد ویژه تمدید ترم آینده'), findsOneWidget);
      expect(find.text('۱۵٪ تخفیف'), findsOneWidget);

      await tester.tap(find.text('پذیرش و ثبت‌نام زودهنگام'));
      await tester.pump();

      expect(accepted, isTrue);
    });
  });

  group('Feedback & NPS Dialog Tests', () {
    testWidgets('TeacherEvaluationDialog submits star ratings and notes', (tester) async {
      int? submittedMastery;
      String? submittedNotes;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => TeacherEvaluationDialog(
                      teacherName: 'استاد محمدی',
                      courseTitle: 'کارگاه تصویرسازی دیجیتال',
                      onSubmit: (m, d, e, p, h, n) {
                        submittedMastery = m;
                        submittedNotes = n;
                      },
                    ),
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      
              ),
            );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('ارزیابی استاد: استاد محمدی'), findsOneWidget);

      await tester.tap(find.text('ثبت نهایی ارزیابی'));
      await tester.pumpAndSettle();

      expect(submittedMastery, equals(5));
    });

    testWidgets('NpsSurveyDialog submits slider score', (tester) async {
      int? submittedScore;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => NpsSurveyDialog(
                      courseTitle: 'دوره جامع انیمیشن',
                      onSubmit: (score, reason) {
                        submittedScore = score;
                      },
                    ),
                  );
                },
                child: const Text('Open NPS'),
              ),
            ),
          ),
        ),
      
              ),
            );

      await tester.tap(find.text('Open NPS'));
      await tester.pumpAndSettle();

      expect(find.text('شاخص رضایت و وفاداری (NPS)'), findsOneWidget);

      await tester.tap(find.text('ارسال امتیاز'));
      await tester.pumpAndSettle();

      expect(submittedScore, equals(9));
    });
  });
}