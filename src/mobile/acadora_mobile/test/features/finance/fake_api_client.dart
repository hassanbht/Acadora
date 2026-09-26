import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';

/// One recorded request made through [FakeApiClient].
class FakeApiCall {
  FakeApiCall(this.method, this.path, this.data, [this.headers]);
  final String method;
  final String path;
  final dynamic data;
  final Map<String, String>? headers;
}

/// Phase 6 test double: answers every request through [handler] (raw JSON on success, or an
/// [AppError] to simulate a server rejection) and records the calls, so repositories can be tested
/// against both an accepting and a rejecting server without any real network.
class FakeApiClient extends ApiClient {
  FakeApiClient(this.handler) : super(baseUrl: 'http://localhost');

  /// Returns the raw JSON body for a successful response, or an [AppError] for a rejection.
  Object? Function(String method, String path, dynamic data) handler;

  final List<FakeApiCall> calls = [];

  Result<T> _answer<T>(String method, String path, dynamic data,
      T Function(dynamic json) fromJson,
      [Map<String, String>? headers]) {
    calls.add(FakeApiCall(method, path, data, headers));
    final out = handler(method, path, data);
    if (out is AppError) return Result.failure(out);
    return Result.success(fromJson(out));
  }

  @override
  Future<Result<T>> get<T>(String path,
          {Map<String, dynamic>? queryParameters,
          required T Function(dynamic json) fromJson}) async =>
      _answer('GET', path, queryParameters, fromJson);

  @override
  Future<Result<T>> post<T>(String path,
          {dynamic data, required T Function(dynamic json) fromJson}) async =>
      _answer('POST', path, data, fromJson);

  @override
  Future<Result<T>> postWithHeaders<T>(String path,
          {dynamic data,
          required Map<String, String> headers,
          required T Function(dynamic json) fromJson}) async =>
      _answer('POST', path, data, fromJson, headers);

  @override
  Future<Result<T>> put<T>(String path,
          {dynamic data, required T Function(dynamic json) fromJson}) async =>
      _answer('PUT', path, data, fromJson);

  @override
  Future<Result<T>> delete<T>(String path,
          {required T Function(dynamic json) fromJson}) async =>
      _answer('DELETE', path, null, fromJson);
}

const AppError fakeServerRejection =
    AppError(code: 'validation_error', message: 'rejected by server');
