import 'package:flutter/foundation.dart';

enum AppLogLevel {
  debug,
  info,
  warning,
  error,
}

class AppLogEntry {
  final DateTime timestamp;
  final AppLogLevel level;
  final String tag;
  final String message;
  final String? errorDetails;
  final String? stackTrace;

  AppLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.errorDetails,
    this.stackTrace,
  });

  String get timeFormatted {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    final ms = timestamp.millisecond.toString().padLeft(3, '0');
    return '$h:$m:$s.$ms';
  }
}

/// مدیریت و ثبت متمرکز لاگ‌ها در اپلیکیشن
/// دارای حافظه بافر در زمان اجرا جهت مشاهده در دیباگ، کنسول و رابط کاربری
class AppLogger {
  AppLogger._();

  static final List<AppLogEntry> _logs = [];
  static final ValueNotifier<int> logCountNotifier = ValueNotifier<int>(0);

  static List<AppLogEntry> get logs => List.unmodifiable(_logs);

  static void clear() {
    _logs.clear();
    logCountNotifier.value = 0;
  }

  static void log({
    required AppLogLevel level,
    required String tag,
    required String message,
    dynamic error,
    StackTrace? stackTrace,
  }) {
    final entry = AppLogEntry(
      timestamp: DateTime.now(),
      level: level,
      tag: tag,
      message: message,
      errorDetails: error?.toString(),
      stackTrace: stackTrace?.toString(),
    );

    // نگهداری آخرین ۵۰۰ لاگ در حافظه
    if (_logs.length >= 500) {
      _logs.removeAt(0);
    }
    _logs.add(entry);
    logCountNotifier.value = _logs.length;

    // چاپ فرمت‌شده در کنسول در حالت دیباگ
    if (kDebugMode) {
      final prefix = switch (level) {
        AppLogLevel.debug => '🐛 [DEBUG]',
        AppLogLevel.info => 'ℹ️ [INFO]',
        AppLogLevel.warning => '⚠️ [WARN]',
        AppLogLevel.error => '🛑 [ERROR]',
      };
      debugPrint('$prefix [${entry.timeFormatted}] [$tag] $message');
      if (error != null) {
        debugPrint('   ↳ Error: $error');
      }
      if (stackTrace != null) {
        debugPrint('   ↳ StackTrace: $stackTrace');
      }
    }
  }

  static void debug(String tag, String message) =>
      log(level: AppLogLevel.debug, tag: tag, message: message);

  static void info(String tag, String message) =>
      log(level: AppLogLevel.info, tag: tag, message: message);

  static void warning(String tag, String message, [dynamic error]) =>
      log(level: AppLogLevel.warning, tag: tag, message: message, error: error);

  static void error(String tag, String message, [dynamic error, StackTrace? stackTrace]) =>
      log(level: AppLogLevel.error, tag: tag, message: message, error: error, stackTrace: stackTrace);
}
