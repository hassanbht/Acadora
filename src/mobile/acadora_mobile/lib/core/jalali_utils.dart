import 'package:shamsi_date/shamsi_date.dart';

class JalaliUtils {
  static String formatJalali(DateTime dateTime) {
    final jalali = Jalali.fromDateTime(dateTime);
    return '${jalali.year}/${_pad(jalali.month)}/${_pad(jalali.day)}';
  }

  static String formatJalaliWithTime(DateTime dateTime) {
    final jalali = Jalali.fromDateTime(dateTime);
    return '${jalali.year}/${_pad(jalali.month)}/${_pad(jalali.day)} - ${_pad(dateTime.hour)}:${_pad(dateTime.minute)}';
  }

  static String getTodayPersianString() {
    final j = Jalali.now();
    final monthNames = [
      '', 'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
      'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'
    ];
    final dayNames = [
      'شنبه', 'یکشنبه', 'دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنج‌شنبه', 'جمعه'
    ];
    final dayName = dayNames[j.weekDay - 1];
    return '$dayName، ${toPersianDigits(j.day.toString())} ${monthNames[j.month]} ${toPersianDigits(j.year.toString())}';
  }

  static String toPersianDigits(String input) {
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = input;
    for (var i = 0; i < english.length; i++) {
      result = result.replaceAll(english[i], persian[i]);
    }
    return result;
  }

  static String toEnglishDigits(String input) {
    const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    var result = input;
    for (var i = 0; i < english.length; i++) {
      result = result.replaceAll(persian[i], english[i]);
      result = result.replaceAll(arabic[i], english[i]);
    }
    return result;
  }

  static String _pad(int number) => number.toString().padLeft(2, '0');
}
