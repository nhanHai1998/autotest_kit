import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'payload_validator.dart';

/// In-memory ring buffer capturing recent HTTP requests/responses, detecting
/// HTTP/business errors, duplicate calls, slow endpoints, and outgoing payload
/// rule violations (even on HTTP 200 OK).
class AutoTestApiInspector {
  AutoTestApiInspector({AutoTestKitConfig config = const AutoTestKitConfig()})
      : _config = config;

  static const int _maxStoredBodyChars = 32000;

  AutoTestKitConfig _config;
  int _seq = 0;
  final List<RecordedApiEntryModel> _entries = <RecordedApiEntryModel>[];
  final Map<String, DateTime> _recentSignatureAt = <String, DateTime>{};

  final ValueNotifier<int> totalCount = ValueNotifier<int>(0);
  final ValueNotifier<int> apiErrorCount = ValueNotifier<int>(0);
  final ValueNotifier<int> payloadViolationCount = ValueNotifier<int>(0);
  final ValueNotifier<List<HighlightedFieldModel>> pinnedFields =
      ValueNotifier<List<HighlightedFieldModel>>(
    const <HighlightedFieldModel>[],
  );
  final ValueNotifier<Set<int>> pinnedApiSeqs = ValueNotifier<Set<int>>(
    const <int>{},
  );

  void updateConfig(AutoTestKitConfig config) {
    _config = config;
  }

  bool get isEnabled => _config.enabled;

  /// Most recent entries first.
  List<RecordedApiEntryModel> get entries =>
      List<RecordedApiEntryModel>.unmodifiable(_entries.reversed);

  /// Chronological entries (oldest first) for trace export.
  List<RecordedApiEntryModel> get chronologicalEntries =>
      List<RecordedApiEntryModel>.unmodifiable(_entries);

  List<RecordedApiEntryModel> entriesBySeqs(Iterable<int> seqs) {
    final Set<int> wanted = seqs.toSet();
    return _entries
        .where((RecordedApiEntryModel e) => wanted.contains(e.seq))
        .toList();
  }

  /// Returns recent mutation APIs (`POST`/`PUT`/`PATCH`/`DELETE`) or APIs with
  /// issues within the last [windowSeconds] seconds — useful for auto-attaching
  /// context when QA reports a bug without manually picking APIs.
  List<RecordedApiEntryModel> recentRelevantEntries({int windowSeconds = 90}) {
    final DateTime cutoff =
        DateTime.now().subtract(Duration(seconds: windowSeconds));
    return _entries.where((RecordedApiEntryModel e) {
      final DateTime? ts = DateTime.tryParse(e.timestampIso);
      final bool isRecent = ts == null || !ts.isBefore(cutoff);
      return isRecent && (e.hasAnyIssue || e.isMutation);
    }).toList();
  }

  void clear() {
    _entries.clear();
    _recentSignatureAt.clear();
    clearPinnedBugs();
    _syncCounters();
  }

  /// Replaces pinned fields for [apiSeq] in the shared multi-API bug tray.
  void setPinnedFieldsForApi({
    required int apiSeq,
    required List<HighlightedFieldModel> fields,
  }) {
    final List<HighlightedFieldModel> next = pinnedFields.value
        .where((HighlightedFieldModel h) => h.apiSeq != apiSeq)
        .toList()
      ..addAll(fields);
    pinnedFields.value = List<HighlightedFieldModel>.unmodifiable(next);
    final Set<int> nextSeqs = Set<int>.from(pinnedApiSeqs.value);
    if (fields.isNotEmpty) {
      nextSeqs.add(apiSeq);
    }
    pinnedApiSeqs.value = Set<int>.unmodifiable(nextSeqs);
  }

  void togglePinnedApi(int apiSeq) {
    final Set<int> nextSeqs = Set<int>.from(pinnedApiSeqs.value);
    if (!nextSeqs.add(apiSeq)) {
      nextSeqs.remove(apiSeq);
    }
    pinnedApiSeqs.value = Set<int>.unmodifiable(nextSeqs);
  }

  void removePinnedField(HighlightedFieldModel target) {
    pinnedFields.value = List<HighlightedFieldModel>.unmodifiable(
      pinnedFields.value.where((HighlightedFieldModel h) => h != target),
    );
  }

  void clearPinnedBugs() {
    pinnedFields.value = const <HighlightedFieldModel>[];
    pinnedApiSeqs.value = const <int>{};
  }

  /// Records a completed or failed HTTP call (usable directly by non-Dio
  /// clients as well as [AutoTestDioInterceptor]).
  RecordedApiEntryModel recordCall({
    required String method,
    required String path,
    required String fullUrl,
    required int statusCode,
    required int durationMs,
    Map<String, Object?>? queryParameters,
    Map<String, Object?>? requestHeaders,
    Object? requestBody,
    Object? responseBody,
    String errorMessage = '',
  }) {
    final String upperMethod = method.toUpperCase();
    final DateTime now = DateTime.now();
    _seq++;

    final String signature = '$upperMethod|$path|${jsonEncode(queryParameters ?? const <String, Object?>{})}';
    final DateTime? prevAt = _recentSignatureAt[signature];
    final bool isDuplicate = prevAt != null &&
        now.difference(prevAt).inMilliseconds <= _config.duplicateApiWindowMs;
    _recentSignatureAt[signature] = now;

    final Object? sanitizedReq = _sanitizeValue(requestBody);
    final Object? sanitizedRes = _sanitizeValue(responseBody);
    final Map<String, Object?> sanitizedHeaders =
        _sanitizeMap(requestHeaders ?? const <String, Object?>{});
    final Map<String, Object?> sanitizedQuery =
        _sanitizeMap(queryParameters ?? const <String, Object?>{});

    final String reqJson = _encodePrettyBounded(sanitizedReq);
    final String resJson = _encodePrettyBounded(sanitizedRes);
    final String headersJson = _encodePrettyBounded(sanitizedHeaders);
    final String queryJson = _encodePrettyBounded(sanitizedQuery);

    final bool benign = _isBenignPath(path);
    final bool isHttpError =
        !benign && (statusCode == 0 || statusCode >= 400);
    final ({bool isError, String summary}) business =
        _detectBusinessError(responseBody);
    final bool isBusinessError = !benign && business.isError;
    final bool isSlow = durationMs >= _config.slowApiThresholdMs;

    final List<PayloadViolationModel> violations = _runPayloadValidators(
      AutoTestPayloadContext(
        method: upperMethod,
        path: path,
        fullUrl: fullUrl,
        requestBody: requestBody,
        statusCode: statusCode,
        responseBody: responseBody,
      ),
    );

    final String summary = _buildErrorSummary(
      statusCode: statusCode,
      errorMessage: errorMessage,
      businessSummary: business.summary,
      violations: violations,
    );

    final RecordedApiEntryModel entry = RecordedApiEntryModel(
      seq: _seq,
      timestampIso: now.toIso8601String(),
      method: upperMethod,
      path: path,
      fullUrl: fullUrl,
      queryParamsJson: queryJson,
      requestHeadersJson: headersJson,
      requestBodyJson: reqJson,
      responseBodyJson: resJson,
      statusCode: statusCode,
      durationMs: durationMs,
      isHttpError: isHttpError,
      isBusinessError: isBusinessError,
      isDuplicate: isDuplicate,
      isSlow: isSlow,
      errorSummary: summary,
      curlCommand: _buildCurl(
        method: upperMethod,
        fullUrl: fullUrl,
        headers: sanitizedHeaders,
        requestBodyJson: reqJson,
      ),
      payloadViolations: violations,
    );

    _entries.add(entry);
    final int limit = _config.maxApiEntries > 0 ? _config.maxApiEntries : 50;
    while (_entries.length > limit) {
      _entries.removeAt(0);
    }
    _syncCounters();
    return entry;
  }

  List<PayloadViolationModel> _runPayloadValidators(
    AutoTestPayloadContext ctx,
  ) {
    if (_config.payloadValidators.isEmpty) {
      return const <PayloadViolationModel>[];
    }
    final List<PayloadViolationModel> found = <PayloadViolationModel>[];
    for (final AutoTestPayloadValidator v in _config.payloadValidators) {
      try {
        if (v.matches(method: ctx.method, path: ctx.path)) {
          found.addAll(v.validate(ctx));
        }
      } on Object catch (err) {
        debugPrint('[AutoTestKit] PayloadValidator(${v.name}) error: $err');
      }
    }
    return found;
  }

  bool _isBenignPath(String path) {
    for (final String pattern in _config.benignApiErrorPatterns) {
      if (pattern.isNotEmpty && path.contains(pattern)) {
        return true;
      }
    }
    return false;
  }

  ({bool isError, String summary}) _detectBusinessError(Object? responseBody) {
    if (responseBody is! Map<Object?, Object?>) {
      return (isError: false, summary: '');
    }
    final Object? status = responseBody['status'];
    final Object? errorCode = responseBody['errorCode'];
    final Object? message = responseBody['message'];
    final bool hasErrCode =
        errorCode != null && errorCode != 0 && errorCode != '0' && errorCode != '';
    if (status == false || hasErrCode) {
      final String msg = message?.toString() ?? 'status=$status, errorCode=$errorCode';
      return (isError: true, summary: msg);
    }
    return (isError: false, summary: '');
  }

  String _buildErrorSummary({
    required int statusCode,
    required String errorMessage,
    required String businessSummary,
    required List<PayloadViolationModel> violations,
  }) {
    if (violations.isNotEmpty) {
      return 'Payload (${violations.length} lỗi): ${violations.first.message}';
    }
    if (errorMessage.isNotEmpty) {
      return errorMessage;
    }
    if (businessSummary.isNotEmpty) {
      return businessSummary;
    }
    if (statusCode >= 400) {
      return 'HTTP $statusCode';
    }
    return '';
  }

  bool _isSensitiveKey(String key) {
    final String lower = key.toLowerCase();
    // Split camelCase / PascalCase / snake_case / kebab-case into tokens so
    // short sensitive keywords like "pin", "otp", "key" never falsely redact
    // unrelated business fields such as "isTopping", "toppings", or "shipping".
    final List<String> tokens = key
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (Match m) => '${m.group(1)}_${m.group(2)}',
        )
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((String t) => t.isNotEmpty)
        .toList();
    for (final String s in _config.sensitiveFieldKeys) {
      final String needle = s.toLowerCase().trim();
      if (needle.isEmpty) continue;
      if (needle.length <= 4) {
        if (lower == needle || tokens.contains(needle)) {
          return true;
        }
      } else if (lower.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  Object? _sanitizeValue(Object? value, {int depth = 0}) {
    if (value == null || value is num || value is bool) {
      return value;
    }
    if (value is String) {
      final String trimmed = value.trim();
      if (depth == 0 &&
          ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
              (trimmed.startsWith('[') && trimmed.endsWith(']')))) {
        try {
          final Object? decoded = jsonDecode(trimmed);
          return _sanitizeValue(decoded, depth: depth + 1);
        } on Object {
          return value;
        }
      }
      if (value.length > 600) {
        return '${value.substring(0, 600)}… (${value.length} chars)';
      }
      return value;
    }
    if (value is FormData) {
      final Map<String, Object?> formMap = <String, Object?>{};
      for (final MapEntry<String, String> f in value.fields) {
        formMap[f.key] = _isSensitiveKey(f.key) ? '***REDACTED***' : f.value;
      }
      if (value.files.isNotEmpty) {
        formMap['_files'] = value.files
            .map(
              (MapEntry<String, MultipartFile> f) =>
                  '${f.key}: ${f.value.filename ?? 'file'} (${f.value.length} bytes)',
            )
            .toList();
      }
      return formMap;
    }
    if (depth >= 8) {
      return '<nested>';
    }
    if (value is Map<Object?, Object?>) {
      return _sanitizeMap(value, depth: depth + 1);
    }
    if (value is List<Object?>) {
      final int maxListItems = depth >= 2 ? 12 : 25;
      final List<Object?> items = value
          .take(maxListItems)
          .map((Object? item) => _sanitizeValue(item, depth: depth + 1))
          .toList();
      if (value.length > maxListItems) {
        items.add('... (+${value.length - maxListItems} mục nữa)');
      }
      return items;
    }
    return value.toString();
  }

  Map<String, Object?> _sanitizeMap(
    Map<Object?, Object?> raw, {
    int depth = 0,
  }) {
    final Map<String, Object?> out = <String, Object?>{};
    var count = 0;
    for (final MapEntry<Object?, Object?> entry in raw.entries) {
      if (count >= 80) {
        out['_truncatedKeys'] = '+${raw.length - count} more keys';
        break;
      }
      final String key = entry.key.toString();
      if (_isSensitiveKey(key)) {
        out[key] = '***REDACTED***';
      } else {
        out[key] = _sanitizeValue(entry.value, depth: depth + 1);
      }
      count++;
    }
    return out;
  }

  String _encodePrettyBounded(Object? value) {
    if (value == null) return '';
    if (value is Map<Object?, Object?> && value.isEmpty) return '';
    try {
      final String encoded = value is String
          ? value
          : const JsonEncoder.withIndent('  ').convert(value);
      if (encoded.length <= _maxStoredBodyChars) {
        return encoded;
      }
      // Re-encode compactly before hard-slicing so valid JSON stays parseable
      // for the interactive field inspector whenever possible.
      if (value is! String) {
        final String compact = jsonEncode(value);
        if (compact.length <= _maxStoredBodyChars) {
          return compact;
        }
        if (value is Map<String, Object?>) {
          final Map<String, Object?> trimmed = <String, Object?>{};
          for (final MapEntry<String, Object?> e in value.entries) {
            final Map<String, Object?> candidate = <String, Object?>{
              ...trimmed,
              e.key: e.value,
            };
            if (jsonEncode(candidate).length > _maxStoredBodyChars - 120) {
              trimmed['_truncated'] =
                  'Response too large (${compact.length} chars) — remaining keys omitted';
              break;
            }
            trimmed[e.key] = e.value;
          }
          return const JsonEncoder.withIndent('  ').convert(trimmed);
        }
      }
      return '${encoded.substring(0, _maxStoredBodyChars)}\n... [truncated ${encoded.length - _maxStoredBodyChars} chars]';
    } on Object {
      return value.toString();
    }
  }

  String _buildCurl({
    required String method,
    required String fullUrl,
    required Map<String, Object?> headers,
    required String requestBodyJson,
  }) {
    final StringBuffer sb = StringBuffer('curl -X $method "$fullUrl"');
    headers.forEach((String k, Object? v) {
      if (v == null) return;
      final String lower = k.toLowerCase();
      if (lower == 'content-length' || lower == 'host') return;
      sb.write(' \\\n  -H "$k: $v"');
    });
    if (requestBodyJson.isNotEmpty) {
      final String escaped = requestBodyJson.replaceAll("'", r"'\''");
      sb.write(" \\\n  -d '$escaped'");
    }
    return sb.toString();
  }

  void _syncCounters() {
    totalCount.value = _entries.length;
    apiErrorCount.value =
        _entries.where((RecordedApiEntryModel e) => e.hasApiError).length;
    payloadViolationCount.value = _entries.fold<int>(
      0,
      (int sum, RecordedApiEntryModel e) => sum + e.payloadViolations.length,
    );
  }

  void dispose() {
    totalCount.dispose();
    apiErrorCount.dispose();
    payloadViolationCount.dispose();
    pinnedFields.dispose();
    pinnedApiSeqs.dispose();
  }
}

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
