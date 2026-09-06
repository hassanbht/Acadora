import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';

void main() {
  group('Iranian National Code (کد ملی) Validation Tests', () {
    test('Valid 10-digit Iranian national codes pass validation', () {
      // Known mathematically valid Iranian national codes based on Mod 11
      expect(JalaliUtils.isValidIranianNationalCode('0010000003'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('0080000002'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('0070000001'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('0010345671'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('0079020941'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('0499370899'), isTrue);
    });

    test('Valid national codes with Persian and Arabic digits pass validation', () {
      expect(JalaliUtils.isValidIranianNationalCode('۰۰۱۰۰۰۰۰۰۳'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('۰۰۸۰۰۰۰۰۰۲'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('۰۰۱۰۳۴۵۶۷۱'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('٠٠١٠٣٤٥٦٧١'), isTrue); // Arabic-Indic
    });

    test('Valid national codes with dashes or spaces pass validation', () {
      expect(JalaliUtils.isValidIranianNationalCode(' 0010345671 '), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('001-034567-1'), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode('۰۰۱-۰۳۴۵۶۷-۱'), isTrue);
    });

    test('Repeating identical 10 digits are rejected as invalid', () {
      expect(JalaliUtils.isValidIranianNationalCode('0000000000'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('1111111111'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('2222222222'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('9999999999'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('۰۰۰۰۰۰۰۰۰۰'), isFalse);
    });

    test('Invalid checksum or incorrect length codes are rejected', () {
      expect(JalaliUtils.isValidIranianNationalCode('0010345672'), isFalse); // wrong check digit
      expect(JalaliUtils.isValidIranianNationalCode('0012345678'), isFalse); // wrong check digit
      expect(JalaliUtils.isValidIranianNationalCode('12345'), isFalse); // too short
      expect(JalaliUtils.isValidIranianNationalCode('0010345671123'), isFalse); // too long
      expect(JalaliUtils.isValidIranianNationalCode('abcdefghij'), isFalse); // non-digits
      expect(JalaliUtils.isValidIranianNationalCode(''), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode(null), isFalse);
    });

    test('validateIranianNationalCode returns proper Persian error messages', () {
      // Required empty
      expect(
        JalaliUtils.validateIranianNationalCode('', isRequired: true),
        'لطفاً کد ملی را وارد نمایید',
      );
      expect(
        JalaliUtils.validateIranianNationalCode(null, isRequired: true),
        'لطفاً کد ملی را وارد نمایید',
      );
      // Optional empty
      expect(
        JalaliUtils.validateIranianNationalCode('', isRequired: false),
        isNull,
      );

      // Invalid checksum
      expect(
        JalaliUtils.validateIranianNationalCode('0012345678'),
        'کد ملی ۱۰ رقمی وارد شده نامعتبر است',
      );

      // Valid
      expect(
        JalaliUtils.validateIranianNationalCode('0010345671'),
        isNull,
      );
      expect(
        JalaliUtils.validateIranianNationalCode('۰۰۱۰۳۴۵۶۷۱'),
        isNull,
      );
    });
  });

  group('Iranian Mobile Number (شماره همراه) Validation Tests', () {
    test('Valid Iranian mobile numbers in different formats pass validation', () {
      expect(JalaliUtils.isValidIranianMobile('09123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('+989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('00989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('9123456789'), isTrue);
    });

    test('Valid mobile numbers with Persian and Arabic digits pass validation', () {
      expect(JalaliUtils.isValidIranianMobile('۰۹۱۲۳۴۵۶۷۸۹'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('۰۹۳۵۱۱۱۲۲۳۳'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('+۹۸۹۱۲۳۴۵۶۷۸۹'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('٠٩١٢٣٤٥٦٧٨٩'), isTrue);
    });

    test('Valid mobile numbers with dashes or spaces pass validation', () {
      expect(JalaliUtils.isValidIranianMobile('0912-345-6789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile(' 0912 345 6789 '), isTrue);
      expect(JalaliUtils.isValidIranianMobile('۰۹۱۲ ۳۴۵ ۶۷۸۹'), isTrue);
    });

    test('Invalid mobile numbers are rejected', () {
      expect(JalaliUtils.isValidIranianMobile('02188776655'), isFalse); // landline
      expect(JalaliUtils.isValidIranianMobile('0912345'), isFalse); // too short
      expect(JalaliUtils.isValidIranianMobile('0912345678901'), isFalse); // too long
      expect(JalaliUtils.isValidIranianMobile('08123456789'), isFalse); // does not start with 9
      expect(JalaliUtils.isValidIranianMobile('abcd'), isFalse);
      expect(JalaliUtils.isValidIranianMobile(''), isFalse);
      expect(JalaliUtils.isValidIranianMobile(null), isFalse);
    });

    test('validateIranianMobile returns proper Persian error messages', () {
      // Required empty
      expect(
        JalaliUtils.validateIranianMobile('', isRequired: true),
        'لطفاً شماره همراه را وارد نمایید',
      );
      expect(
        JalaliUtils.validateIranianMobile(null, isRequired: true),
        'لطفاً شماره همراه را وارد نمایید',
      );
      // Optional empty
      expect(
        JalaliUtils.validateIranianMobile('', isRequired: false),
        isNull,
      );

      // Invalid format
      expect(
        JalaliUtils.validateIranianMobile('02188776655'),
        'شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)',
      );

      // Valid
      expect(
        JalaliUtils.validateIranianMobile('09123456789'),
        isNull,
      );
      expect(
        JalaliUtils.validateIranianMobile('۰۹۱۲۳۴۵۶۷۸۹'),
        isNull,
      );
    });
  });

  group('Form Integration Widget Tests', () {
    testWidgets('Form correctly blocks invalid national code and mobile number', (tester) async {
      final formKey = GlobalKey<FormState>();
      final nationalCodeController = TextEditingController();
      final mobileController = TextEditingController();
      bool submitted = false;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: nationalCodeController,
                    decoration: const InputDecoration(labelText: 'کد ملی'),
                    validator: (val) => JalaliUtils.validateIranianNationalCode(val, isRequired: true),
                  ),
                  TextFormField(
                    controller: mobileController,
                    decoration: const InputDecoration(labelText: 'شماره همراه'),
                    validator: (val) => JalaliUtils.validateIranianMobile(val, isRequired: true),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        submitted = true;
                      }
                    },
                    child: const Text('ثبت اطلاعات'),
                  ),
                ],
              ),
            ),
          ),
        ),
      
              ),
            );

      // 1. Submit empty form
      await tester.tap(find.text('ثبت اطلاعات'));
      await tester.pumpAndSettle();

      expect(submitted, isFalse);
      expect(find.text('لطفاً کد ملی را وارد نمایید'), findsOneWidget);
      expect(find.text('لطفاً شماره همراه را وارد نمایید'), findsOneWidget);

      // 2. Enter invalid national code and invalid mobile
      await tester.enterText(find.byType(TextFormField).at(0), '0012345678'); // invalid checksum
      await tester.enterText(find.byType(TextFormField).at(1), '02188776655'); // landline
      await tester.tap(find.text('ثبت اطلاعات'));
      await tester.pumpAndSettle();

      expect(submitted, isFalse);
      expect(find.text('کد ملی ۱۰ رقمی وارد شده نامعتبر است'), findsOneWidget);
      expect(find.text('شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)'), findsOneWidget);

      // 3. Enter valid national code and valid mobile in Persian digits
      await tester.enterText(find.byType(TextFormField).at(0), '۰۰۱۰۳۴۵۶۷۱'); // valid checksum
      await tester.enterText(find.byType(TextFormField).at(1), '۰۹۱۲۱۱۱۰۰۰۱'); // valid mobile
      await tester.tap(find.text('ثبت اطلاعات'));
      await tester.pumpAndSettle();

      expect(find.text('کد ملی ۱۰ رقمی وارد شده نامعتبر است'), findsNothing);
      expect(find.text('شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)'), findsNothing);
      expect(submitted, isTrue);
    });
  });
}