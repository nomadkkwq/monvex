import 'package:dio/dio.dart';

Dio createDio({
  String? baseUrl,
  Duration timeout = const Duration(seconds: 15),
}) => Dio(
  BaseOptions(
    baseUrl: baseUrl ?? '',
    connectTimeout: timeout,
    receiveTimeout: timeout,
    sendTimeout: timeout,
    responseType: ResponseType.json,
    headers: {'Accept': 'application/json'},
  ),
);

/// True for failures where another endpoint may succeed (no connection, timeout, 5xx, 429).
bool isTransient(Object error) {
  if (error is! DioException) return false;
  final status = error.response?.statusCode;
  return status == null || status >= 500 || status == 429;
}

/// Tries [urls] in order and returns the first success. Only transient errors fail over; an
/// answer from a node (for example a rejected transaction) is returned to the caller as is.
Future<T> firstOk<T>(
  List<String> urls,
  Future<T> Function(String url) run,
) async {
  Object? last;
  for (final url in urls) {
    try {
      return await run(url);
    } catch (e) {
      if (!isTransient(e)) rethrow;
      last = e;
    }
  }
  throw last ?? StateError('No endpoints');
}

Map<String, dynamic> asMap(Object? data) =>
    data is Map<String, dynamic> ? data : const {};
