/// A single business-rule violation detected on an outgoing API request payload
/// (even when the backend responds with HTTP 200 OK).
class PayloadViolationModel {
  const PayloadViolationModel({
    required this.ruleId,
    required this.fieldPath,
    required this.message,
    this.actualValue = '',
    this.expectedValue = '',
  });

  factory PayloadViolationModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    return PayloadViolationModel(
      ruleId: str('ruleId'),
      fieldPath: str('fieldPath'),
      message: str('message'),
      actualValue: str('actualValue'),
      expectedValue: str('expectedValue'),
    );
  }

  final String ruleId;
  final String fieldPath;
  final String message;
  final String actualValue;
  final String expectedValue;

  Map<String, Object?> toJson() => <String, Object?>{
        'ruleId': ruleId,
        'fieldPath': fieldPath,
        'message': message,
        'actualValue': actualValue,
        'expectedValue': expectedValue,
      };
}

/// Captured HTTP request/response entry in [AutoTestApiInspector]'s ring buffer.
class RecordedApiEntryModel {
  const RecordedApiEntryModel({
    required this.seq,
    required this.timestampIso,
    required this.method,
    required this.path,
    required this.fullUrl,
    this.route = '',
    this.queryParamsJson = '',
    this.requestHeadersJson = '',
    this.requestBodyJson = '',
    this.responseBodyJson = '',
    this.statusCode = 0,
    this.durationMs = 0,
    this.isHttpError = false,
    this.isBusinessError = false,
    this.isDuplicate = false,
    this.isSlow = false,
    this.errorSummary = '',
    this.curlCommand = '',
    this.payloadViolations = const <PayloadViolationModel>[],
  });

  factory RecordedApiEntryModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    int intVal(String key) {
      final Object? v = json[key];
      return v is int ? v : (v is num ? v.toInt() : 0);
    }

    bool boolVal(String key) => json[key] == true;

    final List<PayloadViolationModel> violations = <PayloadViolationModel>[];
    final Object? rawViolations = json['payloadViolations'];
    if (rawViolations is List<Object?>) {
      for (final Object? item in rawViolations) {
        if (item is Map<Object?, Object?>) {
          violations.add(
            PayloadViolationModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    return RecordedApiEntryModel(
      seq: intVal('seq'),
      timestampIso: str('timestampIso'),
      method: str('method'),
      path: str('path'),
      fullUrl: str('fullUrl'),
      route: str('route'),
      queryParamsJson: str('queryParamsJson'),
      requestHeadersJson: str('requestHeadersJson'),
      requestBodyJson: str('requestBodyJson'),
      responseBodyJson: str('responseBodyJson'),
      statusCode: intVal('statusCode'),
      durationMs: intVal('durationMs'),
      isHttpError: boolVal('isHttpError'),
      isBusinessError: boolVal('isBusinessError'),
      isDuplicate: boolVal('isDuplicate'),
      isSlow: boolVal('isSlow'),
      errorSummary: str('errorSummary'),
      curlCommand: str('curlCommand'),
      payloadViolations: violations,
    );
  }

  final int seq;
  final String timestampIso;
  final String method;
  final String path;
  final String fullUrl;
  final String route;
  final String queryParamsJson;
  final String requestHeadersJson;
  final String requestBodyJson;
  final String responseBodyJson;
  final int statusCode;
  final int durationMs;
  final bool isHttpError;
  final bool isBusinessError;
  final bool isDuplicate;
  final bool isSlow;
  final String errorSummary;
  final String curlCommand;
  final List<PayloadViolationModel> payloadViolations;

  bool get hasApiError => isHttpError || isBusinessError;
  bool get hasPayloadViolation => payloadViolations.isNotEmpty;
  bool get hasAnyIssue => hasApiError || hasPayloadViolation || isDuplicate;

  bool get isMutation =>
      method == 'POST' ||
      method == 'PUT' ||
      method == 'PATCH' ||
      method == 'DELETE';

  Map<String, Object?> toJson() => <String, Object?>{
        'seq': seq,
        'timestampIso': timestampIso,
        'method': method,
        'path': path,
        'fullUrl': fullUrl,
        if (route.isNotEmpty) 'route': route,
        'queryParamsJson': queryParamsJson,
        'requestHeadersJson': requestHeadersJson,
        'requestBodyJson': requestBodyJson,
        'responseBodyJson': responseBodyJson,
        'statusCode': statusCode,
        'durationMs': durationMs,
        'isHttpError': isHttpError,
        'isBusinessError': isBusinessError,
        'isDuplicate': isDuplicate,
        'isSlow': isSlow,
        'errorSummary': errorSummary,
        'curlCommand': curlCommand,
        'payloadViolations':
            payloadViolations.map((PayloadViolationModel e) => e.toJson()).toList(),
      };
}
