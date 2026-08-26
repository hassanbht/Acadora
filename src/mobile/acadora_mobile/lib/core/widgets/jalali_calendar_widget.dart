import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../jalali_utils.dart';

class JalaliCalendarWidget extends StatelessWidget {
  final Jalali selectedDate;
  final ValueChanged<Jalali> onDateSelected;

  const JalaliCalendarWidget({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = Jalali.now();

    // Persian days of the week: شنبه (0) to جمعه (6)
    final weekDayNames = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

    // Find the Saturday of the current week
    final currentWeekSaturday = selectedDate.addDays(-(selectedDate.weekDay - 1));

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${selectedDate.formatter.mN} ${selectedDate.year}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'امروز: ${JalaliUtils.toPersianDigits(now.day.toString())} ${now.formatter.mN}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (index) {
                final dayDate = currentWeekSaturday.addDays(index);
                final isSelected = dayDate.day == selectedDate.day &&
                    dayDate.month == selectedDate.month &&
                    dayDate.year == selectedDate.year;
                final isToday = dayDate.day == now.day &&
                    dayDate.month == now.month &&
                    dayDate.year == now.year;

                return InkWell(
                  onTap: () => onDateSelected(dayDate),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : (isToday ? theme.colorScheme.primary.withOpacity(0.1) : Colors.transparent),
                      borderRadius: BorderRadius.circular(12),
                      border: isToday && !isSelected
                          ? Border.all(color: theme.colorScheme.primary, width: 1.5)
                          : null,
                    ),
                    child: Column(
                      children: [
                        Text(
                          weekDayNames[index],
                          style: TextStyle(
                            fontSize: 12,
                            color: isSelected ? Colors.white : Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          JalaliUtils.toPersianDigits(dayDate.day.toString()),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
