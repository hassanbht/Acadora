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
    return '$dayName، ${j.day} ${monthNames[j.month]} ${j.year}';
  }

  static String _pad(int number) => number.toString().padLeft(2, '0');
}
