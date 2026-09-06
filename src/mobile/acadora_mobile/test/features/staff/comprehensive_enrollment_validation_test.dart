import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/staff/presentation/screens/comprehensive_enrollment_screen.dart';

void main() {
  group('ComprehensiveEnrollmentScreen Validation Tests', () {
    testWidgets('Tab 1: Blocks navigation if required fields are missing or national code/mobile is invalid', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      // Start with blank registration
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ComprehensiveEnrollmentScreen(initialStudentName: ''),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap Next when fields are empty
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();

      // Should show SnackBar for first name and stay on Tab 1
      expect(find.text('لطفاً نام هنرجو را وارد نمایید.'), findsOneWidget);
      expect(find.text('۱. اطلاعات فردی هنرجو'), findsOneWidget);

      // Enter First Name and Last Name
      final nameFields = find.byType(TextFormField);
      await tester.enterText(nameFields.at(0), 'سارا');
      await tester.enterText(nameFields.at(1), 'راد');

      // Tap Next without Father Name
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();
      expect(find.text('لطفاً نام پدر / ولی را وارد نمایید.'), findsOneWidget);

      // Enter Father Name
      await tester.enterText(nameFields.at(2), 'محمد');

      // Enter invalid National Code
      await tester.enterText(nameFields.at(3), '1111111111');
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();
      expect(find.text('کد ملی هنرجو نامعتبر است (باید ۱۰ رقم و مطابق الگوریتم ثبت احوال باشد).'), findsOneWidget);

      // Enter valid National Code
      await tester.enterText(nameFields.at(3), '0010345671');

      // Enter Birth Date
      await tester.enterText(nameFields.at(4), '۱۳۹۲/۰۴/۱۵');

      // Enter Address
      await tester.enterText(nameFields.at(5), 'تهران، میدان انقلاب');

      // Enter invalid Mobile Phone
      await tester.enterText(nameFields.at(7), '0912');
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();
      expect(find.text('شماره همراه هنرجو نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹).'), findsOneWidget);

      // Enter valid Mobile Phone
      await tester.enterText(nameFields.at(7), '09123456789');

      // Now tap Next -> Should successfully advance to Tab 2
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۳. نحوه آشنایی با آموزشگاه (پاسخ الزامی)'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Tab 2: Blocks navigation if referral source or motivation is missing', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ComprehensiveEnrollmentScreen(initialStudentName: 'آوا کاظمی'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Fill in required Tab 1 fields first
      final nameFields = find.byType(TextFormField);
      await tester.enterText(nameFields.at(2), 'علیرضا');
      await tester.enterText(nameFields.at(3), '0010345671');
      await tester.enterText(nameFields.at(4), '۱۳۹۲/۰۴/۱۵');
      await tester.enterText(nameFields.at(5), 'تهران، میدان انقلاب');
      await tester.enterText(nameFields.at(7), '09123456789');

      // Advance from Tab 1 to Tab 2
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۳. نحوه آشنایی با آموزشگاه (پاسخ الزامی)'), findsOneWidget);

      // Select referral source then deselect it
      await tester.tap(find.text('معرفی دوستان'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('معرفی دوستان'));
      await tester.pumpAndSettle();

      // Tap Next without any referral source selected
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();
      expect(find.text('لطفاً حداقل یک کانال آشنایی با آموزشگاه را انتخاب نمایید.'), findsOneWidget);

      // Select referral source
      await tester.tap(find.text('معرفی دوستان'));
      await tester.pumpAndSettle();

      // Clear motivation
      final motivationField = find.widgetWithText(TextFormField, 'انگیزه خود را بنویسید *');
      await tester.enterText(motivationField, '');

      // Tap Next without motivation
      await tester.tap(find.text('مرحله بعد'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('لطفاً انگیزه و اهداف از فراگیری هنر را بنویسید.'), findsOneWidget);

      // Enter motivation
      await tester.enterText(motivationField, 'علاقه‌مندی به نقاشی دیجیتال و هنر');

      // Now advances to Tab 3
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۱۰. اطلاعات کلاس و استاد (انتخاب از دوره‌های فعال)'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Pre-submission: Final submit validates all tabs before sending to server', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ComprehensiveEnrollmentScreen(initialStudentName: 'آوا کاظمی'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Invalidate a Tab 1 field
      final nameFields = find.byType(TextFormField);
      await tester.enterText(nameFields.at(0), ''); // clear first name

      // Jump directly to Tab 5
      final tab5 = find.text('۵. پرداخت و ثبت نهایی');
      await tester.ensureVisible(tab5);
      await tester.pumpAndSettle();
      await tester.tap(tab5);
      await tester.pumpAndSettle();

      expect(find.text('تایید نهایی و صدور سند ثبت‌نام'), findsOneWidget);

      // Attempt to submit
      await tester.tap(find.text('تایید نهایی و صدور سند ثبت‌نام'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Should block submission, jump back to Tab 1, and show error
      expect(find.text('لطفاً نام هنرجو را وارد نمایید.'), findsOneWidget);
      expect(find.text('۱. اطلاعات فردی هنرجو'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
