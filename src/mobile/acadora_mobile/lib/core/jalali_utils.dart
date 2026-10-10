import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  /// تبدیل و پارس رشته تاریخ شمسی (مانند ۱۴۰۵/۰۶/۲۸ یا 1405/06/28) به شیء DateTime
  static DateTime? tryParseJalali(String? jalaliString) {
    if (jalaliString == null || jalaliString.trim().isEmpty) return null;
    try {
      final clean = toEnglishDigits(jalaliString.trim());
      final parts = clean.split(RegExp(r'[/\\-]'));
      if (parts.length != 3) return null;
      final y = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      final d = int.parse(parts[2]);
      if (y < 1200 || y > 1500 || m < 1 || m > 12 || d < 1 || d > 31) return null;
      return Jalali(y, m, d).toDateTime();
    } catch (_) {
      return null;
    }
  }

  /// تبدیل شیء DateTime به نام فارسی روز هفته (شنبه تا جمعه)
  static String getDayNameFromDate(DateTime dateTime) {
    final j = Jalali.fromDateTime(dateTime);
    final idx = (j.weekDay - 1).clamp(0, 6);
    return weekDayNamesPersian[idx];
  }

  /// نام روزهای هفته با ترتیب هفته ایرانی (شنبه=۰ تا جمعه=۶)
  static const List<String> weekDayNamesPersian = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه',
  ];

  /// تبدیل ورودی‌های مختلف (نام انگلیسی روز، اندیس ۰-۶، یا فینگلیش) به نام فارسی استاندارد
  static String toPersianDayName(dynamic day) {
    if (day == null) return '';
    final s = day.toString().trim();
    if (s.isEmpty) return '';

    // اگر عدد یا رشته عددی باشد (اندیس ۰ تا ۶ هفته ایرانی)
    final numVal = int.tryParse(toEnglishDigits(s));
    if (numVal != null && numVal >= 0 && numVal < weekDayNamesPersian.length) {
      return weekDayNamesPersian[numVal];
    }

    final lower = s.toLowerCase();
    switch (lower) {
      case 'saturday':
      case 'sat':
        return 'شنبه';
      case 'sunday':
      case 'sun':
        return 'یکشنبه';
      case 'monday':
      case 'mon':
        return 'دوشنبه';
      case 'tuesday':
      case 'tue':
        return 'سه‌شنبه';
      case 'wednesday':
      case 'wed':
        return 'چهارشنبه';
      case 'thursday':
      case 'thu':
        return 'پنج‌شنبه';
      case 'friday':
      case 'fri':
        return 'جمعه';
      case 'shanbeh':
        return 'شنبه';
      case 'yekshanbeh':
        return 'یکشنبه';
      case 'doshanbeh':
        return 'دوشنبه';
      case 'seshanbeh':
        return 'سه‌شنبه';
      case 'chaharshanbeh':
        return 'چهارشنبه';
      case 'panjshanbeh':
        return 'پنج‌شنبه';
      case 'jomeh':
      case 'joma':
        return 'جمعه';
      default:
        for (final pName in weekDayNamesPersian) {
          if (s == pName || s.contains(pName)) return s;
        }
        return s;
    }
  }

  /// تبدیل هر رشته زمان‌بندی حاوی نام‌های انگلیسی روزهای هفته و ارقام لاتین به نام‌ها و ارقام فارسی
  static String formatScheduleString(String schedule) {
    if (schedule.isEmpty) return '';
    var result = schedule;
    final replacements = {
      RegExp(r'\bSaturday\b', caseSensitive: false): 'شنبه',
      RegExp(r'\bSunday\b', caseSensitive: false): 'یکشنبه',
      RegExp(r'\bMonday\b', caseSensitive: false): 'دوشنبه',
      RegExp(r'\bTuesday\b', caseSensitive: false): 'سه‌شنبه',
      RegExp(r'\bWednesday\b', caseSensitive: false): 'چهارشنبه',
      RegExp(r'\bThursday\b', caseSensitive: false): 'پنج‌شنبه',
      RegExp(r'\bFriday\b', caseSensitive: false): 'جمعه',
      RegExp(r'\bSat\b', caseSensitive: false): 'شنبه',
      RegExp(r'\bSun\b', caseSensitive: false): 'یکشنبه',
      RegExp(r'\bMon\b', caseSensitive: false): 'دوشنبه',
      RegExp(r'\bTue\b', caseSensitive: false): 'سه‌شنبه',
      RegExp(r'\bWed\b', caseSensitive: false): 'چهارشنبه',
      RegExp(r'\bThu\b', caseSensitive: false): 'پنج‌شنبه',
      RegExp(r'\bFri\b', caseSensitive: false): 'جمعه',
    };
    replacements.forEach((pattern, persianName) {
      result = result.replaceAll(pattern, persianName);
    });
    return toPersianDigits(result);
  }

  static String getTodayPersianString() {
    final j = Jalali.now();
    final monthNames = [
      '', 'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
      'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'
    ];
    final dayName = weekDayNamesPersian[j.weekDay - 1];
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

  /// فرمت‌بندی ۳ رقم ۳ رقم مبالغ تومانی و ریالی با ارقام فارسی
  static String formatPrice(num? amount, {bool persianDigits = true, String unit = ''}) {
    if (amount == null) {
      final zero = persianDigits ? toPersianDigits('0') : '0';
      return unit.isEmpty ? zero : '$zero $unit';
    }
    final formatted = formatNumber(amount.toInt(), persianDigits: persianDigits);
    return unit.isEmpty ? formatted : '$formatted $unit';
  }

  /// فرمت‌بندی ۳ رقم ۳ رقم اعداد و مقادیر شمارشی (مانند ظرفیت، تعداد جلسات، فاکتور)
  static String formatNumber(num? number, {bool persianDigits = true, String separator = ','}) {
    if (number == null) return persianDigits ? toPersianDigits('0') : '0';
    final isNegative = number < 0;
    final absVal = number.abs();
    final isInteger = absVal % 1 == 0;
    final strVal = isInteger ? absVal.toInt().toString() : absVal.toString();

    String formatted;
    if (isInteger) {
      formatted = strVal.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]}$separator',
      );
    } else {
      final parts = strVal.split('.');
      final intPart = parts[0].replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]}$separator',
      );
      formatted = '$intPart.${parts[1]}';
    }

    final withSign = isNegative ? '-$formatted' : formatted;
    return persianDigits ? toPersianDigits(withSign) : withSign;
  }

  /// پاک‌سازی کامل رشته‌های عددی (حذف کاما، ویرگول فارسی، فاصله و تبدیل ارقام فارسی و عربی به انگلیسی)
  static String cleanNumber(String? input, {bool allowDecimal = false}) {
    if (input == null || input.trim().isEmpty) return '';
    final english = toEnglishDigits(input.trim());
    if (!allowDecimal) {
      return english.replaceAll(RegExp(r'[^0-9\-]'), '');
    }
    return english.replaceAll(RegExp(r'[^0-9\.\-]'), '');
  }

  /// پارس امن رشته فرمت‌شده به عدد صحیح (int)
  static int parseFormattedInt(String? input, [int defaultValue = 0]) {
    final clean = cleanNumber(input);
    if (clean.isEmpty) return defaultValue;
    return int.tryParse(clean) ?? defaultValue;
  }

  /// پارس امن رشته فرمت‌شده به عدد اعشاری (double)
  static double parseFormattedDouble(String? input, [double defaultValue = 0.0]) {
    final clean = cleanNumber(input, allowDecimal: true);
    if (clean.isEmpty) return defaultValue;
    return double.tryParse(clean) ?? defaultValue;
  }

  /// بررسی معتبر بودن شماره همراه ایران (مثال: 09123456789، +989123456789، 989123456789)
  static bool isValidIranianMobile(String? input) {
    if (input == null || input.trim().isEmpty) return false;
    final clean = toEnglishDigits(input.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    final regex = RegExp(r'^(?:\+98|0098|98|0)?9\d{9}$');
    return regex.hasMatch(clean);
  }

  /// اعتبارسنجی فیلد ورودی شماره همراه برای Form / TextFormField
  static String? validateIranianMobile(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً شماره همراه را وارد نمایید' : null;
    }
    final clean = toEnglishDigits(val.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d+$').hasMatch(clean)) {
      return 'شماره همراه فقط باید شامل ارقام عددی باشد';
    }
    if (!isValidIranianMobile(val)) {
      return 'شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)';
    }
    return null;
  }

  /// بررسی معتبر بودن شماره تلفن ثابت ایران (۸ تا ۱۱ رقم با یا بدون پیش‌شماره)
  static bool isValidIranianLandline(String? input) {
    if (input == null || input.trim().isEmpty) return false;
    final clean = toEnglishDigits(input.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d+$').hasMatch(clean)) return false;
    return clean.length >= 8 && clean.length <= 11;
  }

  /// اعتبارسنجی فیلد شماره تلفن ثابت برای Form / TextFormField
  static String? validateIranianLandline(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً شماره تلفن تماس را وارد نمایید' : null;
    }
    final clean = toEnglishDigits(val.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d+$').hasMatch(clean)) {
      return 'شماره تلفن فقط باید شامل ارقام عددی باشد';
    }
    if (clean.length < 8 || clean.length > 11) {
      return 'شماره تلفن ثابت باید بین ۸ تا ۱۱ رقم باشد (همراه با پیش‌شماره)';
    }
    return null;
  }

  /// بررسی معتبر بودن کد ملی ۱۰ رقمی بر اساس الگوریتم استاندارد سازمان ثبت احوال (Mod 11)
  static bool isValidIranianNationalCode(String? input) {
    if (input == null || input.trim().isEmpty) return false;
    final clean = toEnglishDigits(input.trim()).replaceAll(RegExp(r'[\s\-]'), '');

    // الزام ۱۰ رقم بودن
    if (!RegExp(r'^\d{10}$').hasMatch(clean)) return false;

    // رد کردن کدهای با ۱۰ رقم تکراری و یکسان (مانند 0000000000 یا 1111111111)
    final firstChar = clean[0];
    if (clean.split('').every((char) => char == firstChar)) return false;

    // الگوریتم استاندارد مبنای ۱۱
    int sum = 0;
    for (int i = 0; i < 9; i++) {
      sum += int.parse(clean[i]) * (10 - i);
    }

    final remainder = sum % 11;
    final controlDigit = int.parse(clean[9]);

    if (remainder < 2) {
      return controlDigit == remainder;
    } else {
      return controlDigit == (11 - remainder);
    }
  }

  /// اعتبارسنجی فیلد کد ملی ۱۰ رقمی برای Form / TextFormField
  static String? validateIranianNationalCode(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً کد ملی را وارد نمایید' : null;
    }
    if (!isValidIranianNationalCode(val)) {
      return 'کد ملی ۱۰ رقمی وارد شده نامعتبر است';
    }
    return null;
  }

  /// بررسی معتبر بودن کد پستی ۱۰ رقمی ایران
  static bool isValidIranianPostalCode(String? input) {
    if (input == null || input.trim().isEmpty) return false;
    final clean = toEnglishDigits(input.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d{10}$').hasMatch(clean)) return false;
    final firstChar = clean[0];
    if (clean.split('').every((char) => char == firstChar)) return false;
    if (clean[0] == '0' || clean[0] == '2') return false;
    return true;
  }

  /// اعتبارسنجی فیلد کد پستی ۱۰ رقمی برای Form / TextFormField
  static String? validateIranianPostalCode(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً کد پستی ۱۰ رقمی را وارد نمایید' : null;
    }
    final clean = toEnglishDigits(val.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d+$').hasMatch(clean)) {
      return 'کد پستی فقط باید شامل ارقام عددی باشد';
    }
    if (clean.length != 10) {
      return 'کد پستی باید ۱۰ رقم باشد';
    }
    if (!isValidIranianPostalCode(val)) {
      return 'کد پستی ۱۰ رقمی وارد شده نامعتبر است';
    }
    return null;
  }

  /// بررسی معتبر بودن آدرس ایمیل
  static bool isValidEmail(String? input) {
    if (input == null || input.trim().isEmpty) return false;
    final clean = input.trim();
    final regex = RegExp(
        r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$');
    return regex.hasMatch(clean);
  }

  /// اعتبارسنجی فیلد آدرس ایمیل برای Form / TextFormField
  static String? validateEmail(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً آدرس ایمیل را وارد نمایید' : null;
    }
    if (!isValidEmail(val)) {
      return 'فرمت آدرس ایمیل نامعتبر است (مثال: name@example.com)';
    }
    return null;
  }

  /// اعتبارسنجی فیلد تلفن اعم از همراه یا ثابت (جهت شماره‌های تماس عمومی)
  static String? validateGeneralPhone(String? val, {bool isRequired = true}) {
    if (val == null || val.trim().isEmpty) {
      return isRequired ? 'لطفاً شماره تماس را وارد نمایید' : null;
    }
    final clean = toEnglishDigits(val.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    if (!RegExp(r'^\d+$').hasMatch(clean)) {
      return 'شماره تماس فقط باید شامل ارقام عددی باشد';
    }
    if (clean.startsWith('09') || (clean.startsWith('9') && clean.length == 10)) {
      return validateIranianMobile(val, isRequired: isRequired);
    } else {
      return validateIranianLandline(val, isRequired: isRequired);
    }
  }

  /// نمایش دیالوگ تقویم شمسی جهت انتخاب تاریخ با قابلیت تایپ و انتخاب
  static Future<String?> showJalaliDatePicker(
    BuildContext context, {
    String? initialDate,
    int? minYear,
    int? maxYear,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => _JalaliDatePickerDialog(
        initialDate: initialDate,
        minYear: minYear,
        maxYear: maxYear,
      ),
    );
  }
  /// نمایش دیالوگ انتخاب ساعت با ویجت نوار لغزان / ساعت آنالوگ و دیجیتال با تقویم فارسی و RTL
  static Future<String?> showPersianTimePicker(
    BuildContext context, {
    String? initialValue,
  }) async {
    TimeOfDay initial = TimeOfDay.now();
    if (initialValue != null && initialValue.contains(':')) {
      final clean = toEnglishDigits(initialValue);
      final parts = clean.split(':');
      if (parts.length >= 2) {
        final h = int.tryParse(parts[0].trim());
        final m = int.tryParse(parts[1].trim());
        if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
          initial = TimeOfDay(hour: h, minute: m);
        }
      }
    }

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'انتخاب ساعت',
      cancelText: 'انصراف',
      confirmText: 'تایید ساعت',
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox(),
        );
      },
    );

    if (picked != null) {
      final hourStr = picked.hour.toString().padLeft(2, '0');
      final minuteStr = picked.minute.toString().padLeft(2, '0');
      return '$hourStr:$minuteStr';
    }
    return null;
  }

  static String _pad(int number) => number.toString().padLeft(2, '0');
}

class JalaliPickerState {
  final int year;
  final int month;
  final int day;
  const JalaliPickerState({required this.year, required this.month, required this.day});

  JalaliPickerState copyWith({int? year, int? month, int? day}) => JalaliPickerState(
    year: year ?? this.year,
    month: month ?? this.month,
    day: day ?? this.day,
  );
}

class JalaliPickerController extends StateNotifier<JalaliPickerState> {
  JalaliPickerController(super.state);

  void setYear(int y) => state = state.copyWith(year: y);
  void setMonth(int m) => state = state.copyWith(month: m);
  void setDay(int d) => state = state.copyWith(day: d);
  void nextMonth() {
    if (state.month >= 12) {
      state = state.copyWith(year: state.year + 1, month: 1);
    } else {
      state = state.copyWith(month: state.month + 1);
    }
  }

  void previousMonth() {
    if (state.month <= 1) {
      state = state.copyWith(year: state.year - 1, month: 12);
    } else {
      state = state.copyWith(month: state.month - 1);
    }
  }

  void setToday() {
    final now = Jalali.now();
    state = JalaliPickerState(year: now.year, month: now.month, day: now.day);
  }
}

final _jalaliPickerProvider = StateNotifierProvider.autoDispose.family<JalaliPickerController, JalaliPickerState, String?>((ref, initialDate) {
  final now = Jalali.now();
  int y = now.year;
  int m = now.month;
  int d = now.day;
  if (initialDate != null && initialDate.isNotEmpty) {
    final clean = JalaliUtils.toEnglishDigits(initialDate);
    final parts = clean.split(RegExp(r'[/\\-]'));
    if (parts.length == 3) {
      final py = int.tryParse(parts[0]);
      final pm = int.tryParse(parts[1]);
      final pd = int.tryParse(parts[2]);
      if (py != null) y = py;
      if (pm != null && pm >= 1 && pm <= 12) m = pm;
      if (pd != null && pd >= 1 && pd <= 31) d = pd;
    }
  }
  return JalaliPickerController(JalaliPickerState(year: y, month: m, day: d));
});

class _JalaliDatePickerDialog extends ConsumerWidget {
  final String? initialDate;
  final int? minYear;
  final int? maxYear;

  const _JalaliDatePickerDialog({
    this.initialDate,
    this.minYear,
    this.maxYear,
  });

  static const List<String> _monthNames = [
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'
  ];

  static const List<String> _weekDayHeaders = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pickerState = ref.watch(_jalaliPickerProvider(initialDate));
    final controller = ref.read(_jalaliPickerProvider(initialDate).notifier);

    final j = Jalali(pickerState.year, pickerState.month);
    final maxDays = j.monthLength;
    final selectedDay = pickerState.day > maxDays ? maxDays : pickerState.day;

    final firstDay = Jalali(pickerState.year, pickerState.month, 1);
    final firstDayOffset = (firstDay.weekDay - 1) % 7;
    final totalCells = firstDayOffset + maxDays;
    final rowCount = (totalCells / 7).ceil();
    final gridHeight = rowCount * 40.0;

    final currentYear = Jalali.now().year;
    final effectiveMin = minYear ?? 1340;
    final effectiveMax = maxYear ?? (currentYear + 10);

    final count = (effectiveMax - effectiveMin + 1).clamp(1, 150);
    final years = List.generate(count, (i) => effectiveMax - i);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.calendar_month, color: Color(0xFF0D9488)),
          SizedBox(width: 8),
          Text('انتخاب تاریخ شمسی', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SizedBox(
          width: 350,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 20),
                    tooltip: 'ماه قبل',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => controller.previousMonth(),
                  ),
                  const SizedBox(width: 4),
                  // Year Selector
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<int>(
                      value: years.contains(pickerState.year) ? pickerState.year : years.first,
                      isExpanded: true,
                      isDense: true,
                      icon: const Icon(Icons.arrow_drop_down, size: 18),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'سال',
                        labelStyle: const TextStyle(fontSize: 11),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      ),
                      items: years.map((y) {
                        return DropdownMenuItem<int>(
                          value: y,
                          child: Text(
                            JalaliUtils.toPersianDigits(y.toString()),
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) controller.setYear(val);
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Month Selector
                  Expanded(
                    flex: 6,
                    child: DropdownButtonFormField<int>(
                      value: pickerState.month,
                      isExpanded: true,
                      isDense: true,
                      icon: const Icon(Icons.arrow_drop_down, size: 18),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'ماه',
                        labelStyle: const TextStyle(fontSize: 11),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      ),
                      items: List.generate(12, (index) {
                        return DropdownMenuItem<int>(
                          value: index + 1,
                          child: Text(
                            _monthNames[index],
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                      onChanged: (val) {
                        if (val != null) controller.setMonth(val);
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 20),
                    tooltip: 'ماه بعد',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => controller.nextMonth(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Day Selection Header
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'روز: ${JalaliUtils.toPersianDigits(selectedDay.toString())} ${_monthNames[pickerState.month - 1]} ${JalaliUtils.toPersianDigits(pickerState.year.toString())}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0D9488)),
                ),
              ),
              const SizedBox(height: 8),

              // Week day headers
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: _weekDayHeaders.map((h) {
                  return SizedBox(
                    width: 38,
                    child: Center(
                      child: Text(
                        h,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 6),

              // Days Grid with exact dynamic height
              SizedBox(
                height: gridHeight,
                width: double.infinity,
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: totalCells,
                  itemBuilder: (ctx, index) {
                    if (index < firstDayOffset) {
                      return const SizedBox.shrink();
                    }
                    final dayNum = index - firstDayOffset + 1;
                    final isSelected = dayNum == selectedDay;
                    final isToday = pickerState.year == Jalali.now().year &&
                        pickerState.month == Jalali.now().month &&
                        dayNum == Jalali.now().day;
                    return InkWell(
                      onTap: () => controller.setDay(dayNum),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF0D9488)
                              : (isToday
                                  ? const Color(0xFF0D9488).withOpacity(0.12)
                                  : Colors.grey.shade100),
                          borderRadius: BorderRadius.circular(8),
                          border: isToday && !isSelected
                              ? Border.all(color: const Color(0xFF0D9488), width: 1.5)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          JalaliUtils.toPersianDigits(dayNum.toString()),
                          style: TextStyle(
                            color: isSelected ? Colors.white : (isToday ? const Color(0xFF0D9488) : Colors.black87),
                            fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => controller.setToday(),
          child: const Text('امروز'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('انصراف'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D9488),
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            final formatted = '${JalaliUtils.toPersianDigits(pickerState.year.toString())}/${JalaliUtils.toPersianDigits(pickerState.month.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(selectedDay.toString().padLeft(2, '0'))}';
            Navigator.pop(context, formatted);
          },
          child: const Text('تایید تاریخ'),
        ),
      ],
    );
  }
}

/// فرمت‌کننده ورودی برای فیلدهای عددی و تلفن/کدملی:
/// مانع ورود هرگونه کاراکتر غیرعددی (حروف، نشانه‌ها، فاصله) شده و ارقام فارسی و عربی را فوراً به ارقام لاتین تبدیل می‌کند.
class IranDigitsOnlyFormatter extends TextInputFormatter {
  final int? maxLength;
  const IranDigitsOnlyFormatter({this.maxLength});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    final converted = JalaliUtils.toEnglishDigits(newValue.text);
    var filtered = converted.replaceAll(RegExp(r'[^0-9]'), '');
    if (maxLength != null && filtered.length > maxLength!) {
      filtered = filtered.substring(0, maxLength);
    }

    int cursorPosition = filtered.length;
    if (newValue.selection.baseOffset >= 0 &&
        newValue.selection.baseOffset <= newValue.text.length) {
      final textBeforeCursor = JalaliUtils.toEnglishDigits(
        newValue.text.substring(0, newValue.selection.baseOffset),
      ).replaceAll(RegExp(r'[^0-9]'), '');
      cursorPosition = textBeforeCursor.length;
      if (maxLength != null && cursorPosition > maxLength!) {
        cursorPosition = maxLength!;
      }
    }

    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: cursorPosition),
    );
  }
}

