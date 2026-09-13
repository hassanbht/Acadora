import 'package:flutter/services.dart';
import '../jalali_utils.dart';

/// فرمتر خودکار جداسازی ۳ رقم ۳ رقم ارقام در فیلدهای ورودی (TextFormField / TextField)
/// این فرمتر ارقام فارسی/عربی را به لاتین تبدیل کرده و به صورت خودکار با کاما جدا می‌کند.
/// همچنین موقعیت کرسر (Caret) را به درستی حفظ می‌کند تا تایپ روان و بدون پرش باشد.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  final bool allowFraction;
  final int decimalDigits;

  ThousandsSeparatorInputFormatter({
    this.allowFraction = false,
    this.decimalDigits = 2,
  });

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    // نرمال‌سازی ارقام فارسی و عربی به انگلیسی
    String normalized = JalaliUtils.toEnglishDigits(newValue.text);

    // فیلتر کردن کاراکترهای غیرمجاز
    if (!allowFraction) {
      normalized = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    } else {
      normalized = normalized.replaceAll(RegExp(r'[^0-9\.]'), '');
    }

    if (normalized.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    String integerPart = normalized;
    String? fractionalPart;

    if (allowFraction && normalized.contains('.')) {
      final dotIndex = normalized.indexOf('.');
      integerPart = normalized.substring(0, dotIndex);
      fractionalPart = normalized.substring(dotIndex + 1);
      if (fractionalPart.length > decimalDigits) {
        fractionalPart = fractionalPart.substring(0, decimalDigits);
      }
    }

    // حذف صفرهای زائد ابتدایی مگر اینکه تنها صفر باشد
    if (integerPart.length > 1 && integerPart.startsWith('0')) {
      integerPart = integerPart.replaceFirst(RegExp(r'^0+'), '');
      if (integerPart.isEmpty) integerPart = '0';
    }

    // اعمال کاما به بخش صحیح
    final formattedInt = integerPart.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );

    final String formattedText = (fractionalPart != null)
        ? '$formattedInt.$fractionalPart'
        : formattedInt;

    // محاسبه موقعیت دقیق کرسر با شمارش ارقام مؤثر پیش از کرسر
    final oldCursorPos = newValue.selection.end;
    int digitsBeforeCursor = 0;
    for (int i = 0; i < oldCursorPos && i < newValue.text.length; i++) {
      final char = newValue.text[i];
      if (RegExp(r'[0-9۰-۹]').hasMatch(char) || (allowFraction && char == '.')) {
        digitsBeforeCursor++;
      }
    }

    int newCursorPos = 0;
    int countedDigits = 0;
    for (int i = 0; i < formattedText.length; i++) {
      final char = formattedText[i];
      if (RegExp(r'[0-9]').hasMatch(char) || (allowFraction && char == '.')) {
        countedDigits++;
      }
      newCursorPos = i + 1;
      if (countedDigits == digitsBeforeCursor) {
        break;
      }
    }

    if (digitsBeforeCursor == 0) {
      newCursorPos = 0;
    }

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(
        offset: newCursorPos.clamp(0, formattedText.length),
      ),
    );
  }

  /// متد کمکی جهت استخراج سریع عدد صحیح از رشته ورودی
  static int toInt(String? text, [int defaultValue = 0]) {
    return JalaliUtils.parseFormattedInt(text, defaultValue);
  }

  /// متد کمکی جهت استخراج عدد اعشاری
  static double toDouble(String? text, [double defaultValue = 0.0]) {
    return JalaliUtils.parseFormattedDouble(text, defaultValue);
  }
}
