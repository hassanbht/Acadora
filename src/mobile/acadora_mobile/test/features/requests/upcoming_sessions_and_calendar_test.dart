import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';
import 'package:acadora_mobile/features/requests/data/requests_repository.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  group('JalaliUtils Calendar & Upcoming Sessions Tests', () {
    test('tryParseJalali correctly parses Jalali strings to DateTime', () {
      final dt = JalaliUtils.tryParseJalali('1405/06/28');
      expect(dt, isNotNull);
      final jalali = Jalali.fromDateTime(dt!);
      expect(jalali.year, equals(1405));
      expect(jalali.month, equals(6));
      expect(jalali.day, equals(28));

      // Test with Persian digits
      final dtPersianDigits = JalaliUtils.tryParseJalali('۱۴۰۵/۰۶/۲۸');
      expect(dtPersianDigits, isNotNull);
      final jPersian = Jalali.fromDateTime(dtPersianDigits!);
      expect(jPersian.year, equals(1405));
      expect(jPersian.month, equals(6));
      expect(jPersian.day, equals(28));

      // Invalid strings return null
      expect(JalaliUtils.tryParseJalali(null), isNull);
      expect(JalaliUtils.tryParseJalali(''), isNull);
      expect(JalaliUtils.tryParseJalali('invalid-date'), isNull);
    });

    test('getDayNameFromDate returns correct Persian weekday', () {
      // 1405/01/01 is a known date; let's check with Jalali
      final jFriday = Jalali(1405, 1, 1); // determine its day
      final dt = jFriday.toDateTime();
      final dayName = JalaliUtils.getDayNameFromDate(dt);
      expect(dayName.isNotEmpty, isTrue);

      final expectedFormatter = jFriday.formatter;
      expect(dayName, equals(expectedFormatter.wN));
    });

    test('getUpcomingSessionsForClass generates projected upcoming sessions', () {
      final repo = RequestsRepository.instance;
      final upcoming = repo.getUpcomingSessionsForClass(
        classId: 'test-class-123',
        courseTitle: 'برنامه‌نویسی پایتون کودکان',
        count: 5,
      );

      expect(upcoming.length, equals(5));
      expect(upcoming.first.classId, equals('test-class-123'));
      expect(upcoming.first.courseTitle, equals('برنامه‌نویسی پایتون کودکان'));
      expect(upcoming.first.sessionNumber, equals(1));
      expect(upcoming.first.dateJalali.isNotEmpty, isTrue);
      expect(upcoming.first.dayName.isNotEmpty, isTrue);
      expect(upcoming.first.time.isNotEmpty, isTrue);

      // Subsequent session has incremented sessionNumber
      expect(upcoming[1].sessionNumber, equals(2));
      expect(upcoming[4].sessionNumber, equals(5));
    });
  });
}
