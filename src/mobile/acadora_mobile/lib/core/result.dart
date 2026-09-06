class AppError {
  final String code;
  final String message;
  final dynamic details;

  const AppError({
    required this.code,
    required this.message,
    this.details,
  });

  /// true فقط وقتی پاسخ معناداری از بک‌اند نرسیده (قطعی شبکه یا خطای غیرقابل‌تفسیر) —
  /// نه رد شدن واقعی درخواست توسط سرور (مثلاً رمز اشتباه). فقط در این حالت مجاز است
  /// روی fallback محلی/آفلاین سوییچ کرد.
  bool get isConnectivityFailure =>
      code == 'network.timeout' || code == 'server_error' || code == 'test_offline';

  @override
  String toString() => 'AppError($code: $message)';
}

abstract class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  T get value => (this as Success<T>).data;
  AppError get error => (this as Failure<T>).appError;

  static Result<T> success<T>(T data) => Success(data);
  static Result<T> failure<T>(AppError error) => Failure(error);
}

class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends Result<T> {
  final AppError appError;
  const Failure(this.appError);
}
