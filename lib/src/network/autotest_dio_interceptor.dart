import 'package:dio/dio.dart';

import 'autotest_api_inspector.dart';
import 'network_chaos_controller.dart';

/// Ready-to-use `Dio` interceptor that feeds [AutoTestApiInspector] and
/// optionally applies [NetworkChaosController] simulations (offline, slow 3G,
/// or targeted API fault injection).
class AutoTestDioInterceptor extends Interceptor {
  AutoTestDioInterceptor(this.inspector, {this.chaos});

  static const String _startTimeExtraKey = '_autotest_kit_start_ms';

  final AutoTestApiInspector inspector;
  final NetworkChaosController? chaos;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!inspector.isEnabled) {
      handler.next(options);
      return;
    }
    options.extra[_startTimeExtraKey] = DateTime.now().millisecondsSinceEpoch;

    final NetworkChaosController? activeChaos = chaos;
    if (activeChaos != null && activeChaos.isActive) {
      final int delayMs = activeChaos.artificialDelayMs;
      if (delayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }

      if (activeChaos.offlineMode) {
        const String msg = '[CHAOS] Giả lập mất kết nối mạng (Offline)';
        _capture(
          options: options,
          statusCode: 0,
          errorMessage: msg,
        );
        handler.reject(
          DioException.connectionError(
            requestOptions: options,
            reason: msg,
          ),
        );
        return;
      }

      final ApiFaultRule? rule = activeChaos.consumeMatchingFault(
        method: options.method,
        path: options.path,
      );
      if (rule != null) {
        final DioException injected = _buildInjectedError(options, rule);
        _capture(
          options: options,
          statusCode: rule.faultType.statusCode,
          responseBody: injected.response?.data,
          errorMessage: '[CHAOS] ${rule.faultType.label}',
        );
        handler.reject(injected);
        return;
      }
    }

    handler.next(options);
  }

  DioException _buildInjectedError(RequestOptions options, ApiFaultRule rule) {
    final String msg = '[CHAOS] ${rule.faultType.label}';
    switch (rule.faultType) {
      case ApiFaultType.connectionError:
        return DioException.connectionError(
          requestOptions: options,
          reason: msg,
        );
      case ApiFaultType.timeout:
        return DioException.connectionTimeout(
          timeout: const Duration(seconds: 15),
          requestOptions: options,
        );
      case ApiFaultType.http400:
      case ApiFaultType.http401:
      case ApiFaultType.http500:
        final int code = rule.faultType.statusCode;
        return DioException.badResponse(
          statusCode: code,
          requestOptions: options,
          response: Response<Map<String, Object?>>(
            requestOptions: options,
            statusCode: code,
            statusMessage: rule.faultType.label,
            data: <String, Object?>{
              'status': false,
              'message': msg,
              'chaosInjected': true,
            },
          ),
        );
    }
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
