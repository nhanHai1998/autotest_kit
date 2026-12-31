import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'payload_validator.dart';

export 'autotest_dio_interceptor.dart';

part 'autotest_api_inspector_helpers.dart';

/// In-memory ring buffer capturing recent HTTP requests/responses, detecting
/// HTTP/business errors, duplicate calls, slow endpoints, and outgoing payload
/// rule violations (even on HTTP 200 OK).
class AutoTestApiInspector {
  AutoTestApiInspector({
    AutoTestKitConfig config = const AutoTestKitConfig(),
    this.currentRouteProvider,
  }) : _config = config;

  static const int _maxStoredBodyChars = 32000;

  AutoTestKitConfig _config;
  String Function()? currentRouteProvider;
  int _seq = 0;
  final List<RecordedApiEntryModel> _entries = <RecordedApiEntryModel>[];
  final Map<String, DateTime> _recentSignatureAt = <String, DateTime>{};

  final ValueNotifier<int> totalCount = ValueNotifier<int>(0);
  final ValueNotifier<int> apiErrorCount = ValueNotifier<int>(0);
  final ValueNotifier<int> payloadViolationCount = ValueNotifier<int>(0);
  final ValueNotifier<int> slowCount = ValueNotifier<int>(0);
  final ValueNotifier<int> duplicateCount = ValueNotifier<int>(0);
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

    final String signature =
        '$upperMethod|$path|${jsonEncode(queryParameters ?? const <String, Object?>{})}';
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

    final String activeRoute =
        (currentRouteProvider?.call() ?? _config.currentRouteProvider?.call() ?? '')
            .trim();
    final RecordedApiEntryModel entry = RecordedApiEntryModel(
      seq: _seq,
      timestampIso: now.toIso8601String(),
      method: upperMethod,
      path: path,
      fullUrl: fullUrl,
      route: activeRoute,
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

  void _syncCounters() {
    totalCount.value = _entries.length;
    apiErrorCount.value =
        _entries.where((RecordedApiEntryModel e) => e.hasApiError).length;
    payloadViolationCount.value = _entries.fold<int>(
      0,
      (int sum, RecordedApiEntryModel e) => sum + e.payloadViolations.length,
    );
    slowCount.value =
        _entries.where((RecordedApiEntryModel e) => e.isSlow).length;
    duplicateCount.value =
        _entries.where((RecordedApiEntryModel e) => e.isDuplicate).length;
  }

  void dispose() {
    totalCount.dispose();
    apiErrorCount.dispose();
    payloadViolationCount.dispose();
    slowCount.dispose();
    duplicateCount.dispose();
    pinnedFields.dispose();
    pinnedApiSeqs.dispose();
  }
}
