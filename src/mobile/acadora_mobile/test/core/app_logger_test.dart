import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/logging/app_logger.dart';

void main() {
  group('AppLogger & Debug Log Viewer Unit Tests', () {
    setUp(() {
      AppLogger.clear();
    });

    test('AppLogger records logs across all levels correctly', () {
      expect(AppLogger.logs, isEmpty);

      AppLogger.info('TEST_TAG', 'This is an info message');
      AppLogger.warning('TEST_TAG', 'This is a warning message', 'MockWarning');
      AppLogger.error('TEST_TAG', 'This is an error message', 'MockError');
      AppLogger.debug('TEST_TAG', 'This is a debug message');

      expect(AppLogger.logs.length, 4);
      expect(AppLogger.logs[0].level, AppLogLevel.info);
      expect(AppLogger.logs[0].message, 'This is an info message');

      expect(AppLogger.logs[1].level, AppLogLevel.warning);
      expect(AppLogger.logs[1].errorDetails, 'MockWarning');

      expect(AppLogger.logs[2].level, AppLogLevel.error);
      expect(AppLogger.logs[2].errorDetails, 'MockError');

      expect(AppLogger.logs[3].level, AppLogLevel.debug);
    });

    test('AppLogger limits ring buffer size to 500 entries', () {
      for (int i = 0; i < 550; i++) {
        AppLogger.info('BURST', 'Message $i');
      }

      expect(AppLogger.logs.length, 500);
      expect(AppLogger.logs.last.message, 'Message 549');
    });

    test('AppLogger clear resets the buffer and notifier', () {
      AppLogger.error('SYSTEM', 'Fatal connection lost');
      expect(AppLogger.logs.length, 1);

      AppLogger.clear();
      expect(AppLogger.logs, isEmpty);
      expect(AppLogger.logCountNotifier.value, 0);
    });
  });
}
