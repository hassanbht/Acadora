import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';

void main() {
  group('IranDigitsOnlyFormatter Tests', () {
    test('filters non-digit characters and keeps digits intact', () {
      const formatter = IranDigitsOnlyFormatter();
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(
        text: 'Hello 123 World! @# 456',
        selection: TextSelection.collapsed(offset: 23),
      );

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '123456');
    });

    test('converts Persian and Arabic digits to Latin digits', () {
      const formatter = IranDigitsOnlyFormatter();
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(
        text: 'تلفن: ۰۹۱۲۳۴۵۶۷۸۹ و ٠١٢٣٤',
        selection: TextSelection.collapsed(offset: 25),
      );

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '0912345678901234');
    });

    test('enforces maxLength correctly', () {
      const formatter = IranDigitsOnlyFormatter(maxLength: 11);
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(
        text: '0912345678999999',
        selection: TextSelection.collapsed(offset: 16),
      );

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, '09123456789');
      expect(result.text.length, 11);
    });
  });

  group('Iranian Mobile Validation Tests', () {
    test('validates valid 11-digit mobile numbers with English and Persian digits', () {
      expect(JalaliUtils.isValidIranianMobile('09123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('۰۹۱۲۳۴۵۶۷۸۹'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('+989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('00989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('989123456789'), isTrue);
      expect(JalaliUtils.isValidIranianMobile('9123456789'), isTrue);

      expect(JalaliUtils.validateIranianMobile('09123456789'), isNull);
      expect(JalaliUtils.validateIranianMobile('۰۹۱۲۳۴۵۶۷۸۹'), isNull);
    });

    test('rejects invalid mobile numbers and non-digits', () {
      expect(JalaliUtils.validateIranianMobile('0912345'), isNotNull);
      expect(JalaliUtils.validateIranianMobile('08123456789'), isNotNull);
      expect(JalaliUtils.validateIranianMobile('0912abc6789'), isNotNull);
      expect(JalaliUtils.validateIranianMobile(''), isNotNull);
      expect(JalaliUtils.validateIranianMobile(null), isNotNull);
      expect(JalaliUtils.validateIranianMobile('', isRequired: false), isNull);
    });
  });

  group('Iranian Landline Phone Validation Tests', () {
    test('validates 8 to 11 digit landlines', () {
      expect(JalaliUtils.isValidIranianLandline('02188881000'), isTrue);
      expect(JalaliUtils.isValidIranianLandline('۰۲۱۸۸۸۸۱۰۰۰'), isTrue);
      expect(JalaliUtils.isValidIranianLandline('88881000'), isTrue);
      expect(JalaliUtils.validateIranianLandline('02188881000'), isNull);
      expect(JalaliUtils.validateIranianLandline('88881000'), isNull);
    });

    test('rejects invalid landline formats', () {
      expect(JalaliUtils.validateIranianLandline('123'), isNotNull);
      expect(JalaliUtils.validateIranianLandline('021888810009999'), isNotNull);
      expect(JalaliUtils.validateIranianLandline('021-abc-8888'), isNotNull);
      expect(JalaliUtils.validateIranianLandline('', isRequired: false), isNull);
    });
  });

  group('Iranian National Code (کد ملی) Validation Tests', () {
    test('validates valid national codes with standard Mod 11 checksum', () {
      // Well known valid test Iranian national IDs
      const validCode1 = '0490795714';
      const validCode2 = '0064539113';
      expect(JalaliUtils.isValidIranianNationalCode(validCode1), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode(validCode2), isTrue);
      expect(JalaliUtils.isValidIranianNationalCode(JalaliUtils.toPersianDigits(validCode1)), isTrue);
      expect(JalaliUtils.validateIranianNationalCode(validCode1), isNull);
    });

    test('rejects all-identical repeating digits and invalid checksums', () {
      expect(JalaliUtils.isValidIranianNationalCode('0000000000'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('1111111111'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('0010000019'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('12345'), isFalse);
      expect(JalaliUtils.isValidIranianNationalCode('001000001a'), isFalse);

      expect(JalaliUtils.validateIranianNationalCode('1111111111'), isNotNull);
      expect(JalaliUtils.validateIranianNationalCode('123456789'), isNotNull);
    });
  });

  group('Iranian Postal Code (کد پستی) Validation Tests', () {
    test('validates 10-digit postal codes', () {
      expect(JalaliUtils.isValidIranianPostalCode('1983947111'), isTrue);
      expect(JalaliUtils.isValidIranianPostalCode(JalaliUtils.toPersianDigits('1983947111')), isTrue);
      expect(JalaliUtils.validateIranianPostalCode('1983947111'), isNull);
    });

    test('rejects postal codes starting with 0 or 2, wrong length, or repeated digits', () {
      expect(JalaliUtils.isValidIranianPostalCode('0983947111'), isFalse);
      expect(JalaliUtils.isValidIranianPostalCode('2983947111'), isFalse);
      expect(JalaliUtils.isValidIranianPostalCode('1111111111'), isFalse);
      expect(JalaliUtils.isValidIranianPostalCode('12345'), isFalse);
      expect(JalaliUtils.isValidIranianPostalCode('198394711a'), isFalse);

      expect(JalaliUtils.validateIranianPostalCode('0983947111'), isNotNull);
      expect(JalaliUtils.validateIranianPostalCode('12345'), isNotNull);
    });
  });

  group('Email Validation Tests', () {
    test('validates correct email addresses', () {
      expect(JalaliUtils.isValidEmail('user@acadora.ir'), isTrue);
      expect(JalaliUtils.isValidEmail('john.doe+tag@academy.com'), isTrue);
      expect(JalaliUtils.validateEmail('info@seebacademy.ir'), isNull);
    });

    test('rejects invalid email formats', () {
      expect(JalaliUtils.isValidEmail('not-an-email'), isFalse);
      expect(JalaliUtils.isValidEmail('user@'), isFalse);
      expect(JalaliUtils.isValidEmail('@domain.com'), isFalse);
      expect(JalaliUtils.isValidEmail('user@domain'), isFalse);
      expect(JalaliUtils.validateEmail('invalid-email'), isNotNull);
    });
  });

  group('Persian Day of Week & Schedule String Formatting Tests', () {
    test('converts English day names to Persian day names', () {
      expect(JalaliUtils.toPersianDayName('Saturday'), 'شنبه');
      expect(JalaliUtils.toPersianDayName('saturday'), 'شنبه');
      expect(JalaliUtils.toPersianDayName('Sunday'), 'یکشنبه');
      expect(JalaliUtils.toPersianDayName('Monday'), 'دوشنبه');
      expect(JalaliUtils.toPersianDayName('Tuesday'), 'سه‌شنبه');
      expect(JalaliUtils.toPersianDayName('Wednesday'), 'چهارشنبه');
      expect(JalaliUtils.toPersianDayName('Thursday'), 'پنج‌شنبه');
      expect(JalaliUtils.toPersianDayName('Friday'), 'جمعه');
    });

    test('converts Iran week indices (0=Saturday..6=Friday) to Persian day names', () {
      expect(JalaliUtils.toPersianDayName(0), 'شنبه');
      expect(JalaliUtils.toPersianDayName(1), 'یکشنبه');
      expect(JalaliUtils.toPersianDayName(2), 'دوشنبه');
      expect(JalaliUtils.toPersianDayName(3), 'سه‌شنبه');
      expect(JalaliUtils.toPersianDayName(4), 'چهارشنبه');
      expect(JalaliUtils.toPersianDayName(5), 'پنج‌شنبه');
      expect(JalaliUtils.toPersianDayName(6), 'جمعه');
      expect(JalaliUtils.toPersianDayName('0'), 'شنبه');
      expect(JalaliUtils.toPersianDayName('3'), 'سه‌شنبه');
      expect(JalaliUtils.toPersianDayName('6'), 'جمعه');
    });

    test('preserves existing Persian day names', () {
      expect(JalaliUtils.toPersianDayName('شنبه'), 'شنبه');
      expect(JalaliUtils.toPersianDayName('سه‌شنبه'), 'سه‌شنبه');
      expect(JalaliUtils.toPersianDayName('پنج‌شنبه'), 'پنج‌شنبه');
    });

    test('formatScheduleString replaces English days and converts digits to Persian', () {
      expect(
        JalaliUtils.formatScheduleString('Saturday 16:00–18:00'),
        'شنبه ۱۶:۰۰–۱۸:۰۰',
      );
      expect(
        JalaliUtils.formatScheduleString('Monday 10:00 - 12:00'),
        'دوشنبه ۱۰:۰۰ - ۱۲:۰۰',
      );
    });
  });
}
