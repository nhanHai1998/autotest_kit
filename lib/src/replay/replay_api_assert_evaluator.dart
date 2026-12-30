import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';

/// Evaluates `AssertRuleType.apiResponse` and `AssertRuleType.apiPayload` steps
/// against [AutoTestApiInspector], plus JSON path lookup and failure summary
/// formatting for [InAppReplayEngine].
class ReplayApiAssertEvaluator {
  const ReplayApiAssertEvaluator({required this.apiInspector});

  final AutoTestApiInspector apiInspector;

  Future<String?> verifyApiAssertStep({
    required RecordedStepModel step,
    required Duration timeout,
    required int caseApiSeqBefore,
    required Set<int> expectedNegativeApiSeqs,
    required bool Function() isCancelled,
  }) async {
    final String endpointPattern = step.semanticsId.trim();
    if (endpointPattern.isEmpty) return null;

    bool matchesEndpoint(RecordedApiEntryModel e) {
      final String target = '${e.path} ${e.fullUrl}';
      if (target.contains(endpointPattern)) return true;
      try {
        return RegExp(endpointPattern).hasMatch(target);
      } on Object {
        return false;
      }
    }

    RecordedApiEntryModel? matched;
    final DateTime deadline = DateTime.now().add(
      Duration(milliseconds: timeout.inMilliseconds.clamp(500, 10000)),
    );
    while (!isCancelled()) {
      final List<RecordedApiEntryModel> candidates = apiInspector.entries
          .where(
            (RecordedApiEntryModel e) =>
                e.seq > caseApiSeqBefore && matchesEndpoint(e),
          )
          .toList();
      if (candidates.isNotEmpty) {
        // entries are newest-first
        matched = candidates.first;
        break;
      }
      if (DateTime.now().isAfter(deadline)) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    if (matched == null) {
      return 'Không ghi nhận API khớp "$endpointPattern"';
    }

    if (step.assertRule == AssertRuleType.apiResponse) {
      final String rawExpected = step.expectedValue.trim().toLowerCase();
      if (rawExpected == 'error' ||
          rawExpected == '4xx' ||
          rawExpected == 'false' ||
          rawExpected == 'reject') {
        if (!matched.isHttpError && !matched.isBusinessError) {
          return 'API ${matched.method} ${matched.path}: Kỳ vọng lỗi/từ chối nhưng trả HTTP ${matched.statusCode} (thành công)';
        }
        expectedNegativeApiSeqs.add(matched.seq);
        return null;
      }
      final int? expectedCode = int.tryParse(rawExpected);
      if (expectedCode != null) {
        if (matched.statusCode != expectedCode) {
          return 'API ${matched.method} ${matched.path}: HTTP ${matched.statusCode} != $expectedCode';
        }
        if (expectedCode >= 400 || matched.isBusinessError) {
          expectedNegativeApiSeqs.add(matched.seq);
        }
        return null;
      }
      if (matched.statusCode < 200 || matched.statusCode >= 300) {
        return 'API ${matched.method} ${matched.path}: HTTP ${matched.statusCode}';
      }
      return null;
    }

    // apiPayload checks:
    //   notNull:a,b | nonEmpty:c,d | eq:path=val (Request body/query)
    //   resNotNull:a,b | resEq:path=val (Response body)
    if (step.expectedValue.isEmpty) return null;
    Object? decodeJson(String raw) {
      if (raw.trim().isEmpty) return null;
      try {
        return jsonDecode(raw);
      } on Object {
        return null;
      }
    }

    final Object? reqBody = decodeJson(matched.requestBodyJson);
    final Object? reqQuery = decodeJson(matched.queryParamsJson);
    final Object? resBody = decodeJson(matched.responseBodyJson);

    Object? resolveRequestField(String fieldPath) {
      final Object? fromBody = resolveJsonPath(reqBody, fieldPath);
      if (fromBody != null) return fromBody;
      return resolveJsonPath(reqQuery, fieldPath);
    }

    for (final String clause in step.expectedValue.split(';')) {
      final int sep = clause.indexOf(':');
      if (sep <= 0) continue;
      final String op = clause.substring(0, sep).trim();
      final String rest = clause.substring(sep + 1).trim();
      if (op == 'eq' || op == 'resEq') {
        final int eqIdx = rest.indexOf('=');
        if (eqIdx <= 0) continue;
        final String fieldPath = rest.substring(0, eqIdx).trim();
        final String expectedVal = rest.substring(eqIdx + 1).trim();
        final Object? actual = op == 'resEq'
            ? resolveJsonPath(resBody, fieldPath)
            : resolveRequestField(fieldPath);
        final String actualStr = actual?.toString().trim() ?? '';
        if (actual == null || actualStr != expectedVal) {
          final String side = op == 'resEq' ? 'Response' : 'Request';
          return '$side ${matched.path}: "$fieldPath" = "$actualStr" (mong đợi "$expectedVal")';
        }
        continue;
      }
      final List<String> fields = rest
          .split(',')
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList();
      for (final String fieldPath in fields) {
        if (op == 'resNotNull') {
          if (resolveJsonPath(resBody, fieldPath) == null) {
            return 'Response ${matched.path}: trường "$fieldPath" bị null/thiếu';
          }
          continue;
        }
        final Object? val = resolveRequestField(fieldPath);
        if (op == 'notNull' && val == null) {
          return 'Payload ${matched.path}: trường "$fieldPath" bị null/thiếu';
        }
        if (op == 'nonEmpty' &&
            (val == null ||
                (val is String && val.isEmpty) ||
                (val is List && val.isEmpty) ||
                (val is Map && val.isEmpty))) {
          return 'Payload ${matched.path}: trường "$fieldPath" bị rỗng';
        }
      }
    }
    return null;
  }

  /// Resolves bracket & dot JSON paths (e.g. `vouchers[0].id`,
  /// `products[0].discountAmount`, `vouchers.0.id`).
  static Object? resolveJsonPath(Object? root, String path) {
    Object? cur = root;
    final String normalized = path.replaceAllMapped(
      RegExp(r'\[(\d+)\]'),
      (Match m) => '.${m.group(1)}',
    );
    for (final String seg in normalized.split('.')) {
      if (seg.isEmpty) continue;
      if (cur is Map<Object?, Object?>) {
        cur = cur[seg];
      } else if (cur is List<Object?>) {
        final int? idx = int.tryParse(seg);
        if (idx == null || idx < 0 || idx >= cur.length) return null;
        cur = cur[idx];
      } else {
        return null;
      }
    }
    return cur;
  }

  static String buildAutoFailureNote({
    required List<String> failures,
    required int newApiErrs,
    required int newPayloadErrs,
  }) {
    final List<String> parts = <String>[];
    if (failures.isNotEmpty) parts.add(failures.first);
    if (newApiErrs > 0) parts.add('$newApiErrs lỗi API');
    if (newPayloadErrs > 0) parts.add('$newPayloadErrs lỗi Payload');
    return parts.isEmpty ? 'Tự động FAIL' : parts.join(' · ');
  }
}
