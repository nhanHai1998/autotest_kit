import 'package:dio/dio.dart';

import 'autotest_api_inspector.dart';

/// Ready-to-use `Dio` interceptor that feeds [AutoTestApiInspector].
class AutoTestDioInterceptor extends Interceptor {
  AutoTestDioInterceptor(this.inspector);

  static const String _startTimeExtraKey = '_autotest_kit_start_ms';

  final AutoTestApiInspector inspector;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!inspector.isEnabled) {
      handler.next(options);
      return;
    }
    options.extra[_startTimeExtraKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (inspector.isEnabled) {
      _capture(
        options: response.requestOptions,
        statusCode: response.statusCode ?? 200,
        responseBody: response.data,
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (inspector.isEnabled) {
      _capture(
        options: err.requestOptions,
        statusCode: err.response?.statusCode ?? 0,
        responseBody: err.response?.data,
        errorMessage: err.message ?? err.type.name,
      );
    }
    handler.next(err);
  }

  void _capture({
    required RequestOptions options,
    required int statusCode,
    Object? responseBody,
    String errorMessage = '',
  }) {
    final Object? startObj = options.extra[_startTimeExtraKey];
    final int startMs = startObj is int
        ? startObj
        : DateTime.now().millisecondsSinceEpoch;
    final int durationMs = DateTime.now().millisecondsSinceEpoch - startMs;

    final Map<String, Object?> headers = options.headers.map(
      (String k, dynamic v) => MapEntry<String, Object?>(k, v as Object?),
    );
    final Map<String, Object?> query = options.queryParameters.map(
      (String k, dynamic v) => MapEntry<String, Object?>(k, v as Object?),
    );

    inspector.recordCall(
      method: options.method,
      path: options.path,
      fullUrl: options.uri.toString(),
      statusCode: statusCode,
      durationMs: durationMs < 0 ? 0 : durationMs,
      queryParameters: query,
      requestHeaders: headers,
      requestBody: options.data as Object?,
      responseBody: responseBody,
      errorMessage: errorMessage,
    );
  }
}
