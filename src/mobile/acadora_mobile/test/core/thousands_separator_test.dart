import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';
import 'package:acadora_mobile/core/widgets/thousands_separator_input_formatter.dart';

void main() {
  group('JalaliUtils Number & Currency Formatting Tests', () {
    test('formatNumber formats numbers with thousand separators', () {
      expect(JalaliUtils.formatNumber(1000, persianDigits: false), equals('1,000'));
      expect(JalaliUtils.formatNumber(1500000, persianDigits: false), equals('1,500,000'));
      expect(JalaliUtils.formatNumber(0, persianDigits: false), equals('0'));
      expect(JalaliUtils.formatNumber(null, persianDigits: false), equals('0'));
    });

    test('formatNumber formats with Persian digits when requested', () {
      expect(JalaliUtils.formatNumber(1250000), equals('۱,۲۵۰,۰۰۰'));
      expect(JalaliUtils.formatNumber(50), equals('۵۰'));
    });

    test('formatPrice formats amounts with unit', () {
      expect(JalaliUtils.formatPrice(3500000, unit: 'تومان'), equals('۳,۵۰۰,۰۰۰ تومان'));
      expect(JalaliUtils.formatPrice(0, unit: 'تومان'), equals('۰ تومان'));
      expect(JalaliUtils.formatPrice(null, unit: 'تومان'), equals('۰ تومان'));
    });

    test('cleanNumber strips separators, spaces, and converts Persian digits', () {
      expect(JalaliUtils.cleanNumber('۱,۲۵۰,۰۰۰'), equals('1250000'));
      expect(JalaliUtils.cleanNumber('۱،۲۵۰،۰۰۰'), equals('1250000'));
      expect(JalaliUtils.cleanNumber('  500,000 تومان  '), equals('500000'));
      expect(JalaliUtils.cleanNumber('12.50', allowDecimal: true), equals('12.50'));
    });

    test('parseFormattedInt parses strings safely', () {
      expect(JalaliUtils.parseFormattedInt('۱,۵۰۰,۰۰۰'), equals(1500000));
      expect(JalaliUtils.parseFormattedInt('2,350,000'), equals(2350000));
      expect(JalaliUtils.parseFormattedInt(''), equals(0));
      expect(JalaliUtils.parseFormattedInt(null), equals(0));
      expect(JalaliUtils.parseFormattedInt('invalid', 10), equals(10));
    });
  });

  group('ThousandsSeparatorInputFormatter Tests', () {
    final formatter = ThousandsSeparatorInputFormatter();

    test('formats typing sequence with commas', () {
      // Typing 1 -> 1
      var val = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '1', selection: TextSelection.collapsed(offset: 1)),
      );
      expect(val.text, equals('1'));
      expect(val.selection.end, equals(1));

      // Typing 1000 -> 1,000
      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(text: '1000', selection: TextSelection.collapsed(offset: 4)),
      );
      expect(val.text, equals('1,000'));
      expect(val.selection.end, equals(5));

      // Typing 1000000 -> 1,000,000
      val = formatter.formatEditUpdate(
        val,
        const TextEditingValue(text: '1000000', selection: TextSelection.collapsed(offset: 7)),
      );
      expect(val.text, equals('1,000,000'));
      expect(val.selection.end, equals(9));
    });

    test('converts Persian digits to English with commas', () {
      final val = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '۲۵۰۰۰۰', selection: TextSelection.collapsed(offset: 6)),
      );
      expect(val.text, equals('250,000'));
      expect(val.selection.end, equals(7));
    });

    test('helper toInt extracts integer correctly', () {
      expect(ThousandsSeparatorInputFormatter.toInt('1,250,000'), equals(1250000));
      expect(ThousandsSeparatorInputFormatter.toInt('۲۵۰,۰۰۰'), equals(250000));
      expect(ThousandsSeparatorInputFormatter.toInt(''), equals(0));
    });
  });
}
