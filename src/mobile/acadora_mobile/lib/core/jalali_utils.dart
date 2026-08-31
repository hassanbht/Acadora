import 'package:flutter/material.dart';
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
    if (!isValidIranianMobile(val)) {
      return 'شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)';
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

class _JalaliDatePickerDialog extends StatefulWidget {
  final String? initialDate;
  final int? minYear;
  final int? maxYear;

  const _JalaliDatePickerDialog({
    this.initialDate,
    this.minYear,
    this.maxYear,
  });

  @override
  State<_JalaliDatePickerDialog> createState() => _JalaliDatePickerDialogState();
}

class _JalaliDatePickerDialogState extends State<_JalaliDatePickerDialog> {
  late int _selectedYear;
  late int _selectedMonth;
  late int _selectedDay;

  final List<String> _monthNames = const [
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'
  ];

  final List<String> _weekDayHeaders = const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

  @override
  void initState() {
    super.initState();
    final now = Jalali.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _selectedDay = now.day;

    final effectiveMin = widget.minYear ?? 1340;
    final effectiveMax = widget.maxYear ?? (now.year + 10);

    if (widget.initialDate != null && widget.initialDate!.isNotEmpty) {
      final clean = JalaliUtils.toEnglishDigits(widget.initialDate!);
      final parts = clean.split(RegExp(r'[/\\-]'));
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && y >= effectiveMin && y <= effectiveMax) {
          _selectedYear = y;
        }
        if (m != null && m >= 1 && m <= 12) {
          _selectedMonth = m;
        }
        if (d != null && d >= 1 && d <= 31) {
          _selectedDay = d;
        }
      }
    }

    if (_selectedYear < effectiveMin) _selectedYear = effectiveMin;
    if (_selectedYear > effectiveMax) _selectedYear = effectiveMax;
  }

  int get _maxDays {
    final j = Jalali(_selectedYear, _selectedMonth);
    return j.monthLength;
  }

  int get _firstDayOffset {
    final firstDay = Jalali(_selectedYear, _selectedMonth, 1);
    // Jalali weekDay: 1 is Saturday (شنبه), 7 is Friday (جمعه)
    return (firstDay.weekDay - 1) % 7;
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedDay > _maxDays) {
      _selectedDay = _maxDays;
    }

    final currentYear = Jalali.now().year;
    final effectiveMin = widget.minYear ?? 1340;
    final effectiveMax = widget.maxYear ?? (currentYear + 10);

    // List of years in descending order so recent years are easily reached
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
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Year Selector
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: years.contains(_selectedYear) ? _selectedYear : years.first,
                  decoration: InputDecoration(
                    labelText: 'سال',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: years.map((y) {
                    return DropdownMenuItem<int>(
                      value: y,
                      child: Text(JalaliUtils.toPersianDigits(y.toString())),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedYear = val);
                  },
                ),
              ),
              const SizedBox(width: 8),
              // Month Selector
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<int>(
                  value: _selectedMonth,
                  decoration: InputDecoration(
                    labelText: 'ماه',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: List.generate(12, (index) {
                    return DropdownMenuItem<int>(
                      value: index + 1,
                      child: Text(_monthNames[index]),
                    );
                  }),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedMonth = val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Day Selection Header
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'روز: ${JalaliUtils.toPersianDigits(_selectedDay.toString())} ${_monthNames[_selectedMonth - 1]} ${JalaliUtils.toPersianDigits(_selectedYear.toString())}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0D9488)),
            ),
          ),
          const SizedBox(height: 8),

          // Week day headers row (ش ی د س چ پ ج)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _weekDayHeaders.map((name) {
              return SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: name == 'ج' ? Colors.red.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 4),

          // Days Grid (1 to maxDays with weekday offset)
          SizedBox(
            height: 200,
            width: 300,
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: _firstDayOffset + _maxDays,
              itemBuilder: (ctx, index) {
                if (index < _firstDayOffset) {
                  return const SizedBox.shrink();
                }
                final dayNum = index - _firstDayOffset + 1;
                final isSelected = dayNum == _selectedDay;
                return InkWell(
                  onTap: () => setState(() => _selectedDay = dayNum),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0D9488) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      JalaliUtils.toPersianDigits(dayNum.toString()),
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.black87,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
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
      actions: [
        TextButton(
          onPressed: () {
            final now = Jalali.now();
            setState(() {
              _selectedYear = now.year;
              _selectedMonth = now.month;
              _selectedDay = now.day;
            });
          },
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
            final formatted = '${JalaliUtils.toPersianDigits(_selectedYear.toString())}/${JalaliUtils.toPersianDigits(_selectedMonth.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(_selectedDay.toString().padLeft(2, '0'))}';
            Navigator.pop(context, formatted);
          },
          child: const Text('تایید تاریخ'),
        ),
      ],
    );
  }
}

