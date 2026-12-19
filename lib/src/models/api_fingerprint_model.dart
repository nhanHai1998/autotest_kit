import 'dart:convert';

import 'recorded_api_entry_model.dart';

/// Compact, deterministic business fingerprint of a mutation HTTP request
/// (`POST` / `PUT` / `PATCH` / `DELETE`) captured during a replay run.
///
/// Used to detect **false passes** (e.g. Run 1 bought 4 items and returned 200;
/// Run 2 had 1 item out of stock, bought only 3 items, and backend still
/// returned 200) AND to support **negative test cases** where receiving an
/// expected error (`4xx` / business error) counts as a PASS.
class ApiFingerprintModel {
  const ApiFingerprintModel({
    required this.method,
    required this.normalizedPath,
    required this.statusCode,
    required this.isError,
    this.errorSummary = '',
    this.keyMetrics = const <String, num>{},
  });

  factory ApiFingerprintModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    final Object? rawStatus = json['statusCode'];
    final int status =
        rawStatus is int ? rawStatus : (rawStatus is num ? rawStatus.toInt() : 0);

    final Map<String, num> metrics = <String, num>{};
    final Object? rawMetrics = json['keyMetrics'];
    if (rawMetrics is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawMetrics.entries) {
        final String k = entry.key?.toString().trim() ?? '';
        final Object? v = entry.value;
        if (k.isNotEmpty && v is num) {
          metrics[k] = v;
        }
      }
    }

    return ApiFingerprintModel(
      method: str('method'),
      normalizedPath: str('normalizedPath'),
      statusCode: status,
      isError: json['isError'] == true,
      errorSummary: str('errorSummary'),
      keyMetrics: Map<String, num>.unmodifiable(metrics),
    );
  }

  /// Creates a fingerprint from a live [RecordedApiEntryModel] if it is a
  /// mutation request (`POST`/`PUT`/`PATCH`/`DELETE`), or returns `null` for
  /// read-only `GET`/`HEAD`/`OPTIONS` calls.
  static ApiFingerprintModel? tryFromApiEntry(RecordedApiEntryModel entry) {
    final String upperMethod = entry.method.trim().toUpperCase();
    if (!_mutationMethods.contains(upperMethod)) return null;

    final Map<String, num> metrics = <String, num>{};
    _collectJsonMetrics(
      rawJson: entry.requestBodyJson,
      prefix: 'req',
      out: metrics,
    );

    final String summary = entry.errorSummary.trim();
    return ApiFingerprintModel(
      method: upperMethod,
      normalizedPath: normalizePath(entry.path),
      statusCode: entry.statusCode,
      isError: entry.isHttpError || entry.isBusinessError,
      errorSummary:
          summary.length > 100 ? '${summary.substring(0, 100)}…' : summary,
      keyMetrics: Map<String, num>.unmodifiable(metrics),
    );
  }

  static const Set<String> _mutationMethods = <String>{
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
  };

  static final RegExp _numericSegment = RegExp(r'^\d+$');
  static final RegExp _uuidSegment = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Business numeric key substrings worth pinning automatically across runs.
  static const List<String> _metricKeyHints = <String>[
    'total',
    'amount',
    'quantity',
    'qty',
    'count',
    'discount',
    'price',
    'fee',
    'vat',
    'tax',
  ];

  /// Strips query strings and replaces numeric/UUID segments with `:id` so
  /// repeated runs match the same endpoint even with different record IDs.
  static String normalizePath(String rawPath) {
    final String clean = rawPath.split('?').first.trim();
    if (clean.isEmpty) return '';
    final List<String> segments = clean.split('/');
    for (var i = 0; i < segments.length; i++) {
      final String seg = segments[i];
      if (_numericSegment.hasMatch(seg) || _uuidSegment.hasMatch(seg)) {
        segments[i] = ':id';
      }
    }
    return segments.join('/');
  }

  static void _collectJsonMetrics({
    required String rawJson,
    required String prefix,
    required Map<String, num> out,
  }) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty ||
        (!trimmed.startsWith('{') && !trimmed.startsWith('['))) {
      return;
    }
    try {
      final Object? decoded = jsonDecode(trimmed);
      _walkMetrics(node: decoded, path: prefix, depth: 0, out: out);
    } on Object {
      // Ignore malformed/non-JSON request payloads safely.
    }
  }

  static void _walkMetrics({
    required Object? node,
    required String path,
    required int depth,
    required Map<String, num> out,
  }) {
    if (depth > 3 || out.length >= 24) return;
    if (node is List<Object?>) {
      out['$path.length'] = node.length;
      return;
    }
    if (node is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in node.entries) {
        if (out.length >= 24) return;
        final String key = entry.key?.toString().trim() ?? '';
        if (key.isEmpty) continue;
        final Object? val = entry.value;
        final String nextPath = '$path.$key';
        if (val is List<Object?>) {
          out['$nextPath.length'] = val.length;
        } else if (val is num && _isImportantMetricKey(key)) {
          out[nextPath] = val;
        } else if (val is Map<Object?, Object?> && depth < 2) {
          _walkMetrics(
            node: val,
            path: nextPath,
            depth: depth + 1,
            out: out,
          );
        }
      }
    }
  }

  static bool _isImportantMetricKey(String key) {
    final String lower = key.toLowerCase();
    // Skip volatile IDs / timestamps / indices.
    if (lower == 'id' || lower.endsWith('id') || lower.contains('time')) {
      return false;
    }
    for (final String hint in _metricKeyHints) {
      if (lower.contains(hint)) return true;
    }
    return false;
  }

  /// Compares [actual] mutation API calls against the golden [baseline].
  ///
  /// Handles BOTH:
  /// - **Positive cases**: flags missing calls, unexpected errors, and changed
  ///   item counts / totals (e.g. `req.products.length: mong đợi 4, thực tế 3`).
  /// - **Negative cases**: when `baseline.isError == true`, receiving the same
  ///   error status passes cleanly; returning `200 OK` or a different error
  ///   code fails explicitly.
  static List<String> compareList({
    required List<ApiFingerprintModel> baseline,
    required List<ApiFingerprintModel> actual,
  }) {
    if (baseline.isEmpty) return const <String>[];
    final List<String> diffs = <String>[];
    final List<ApiFingerprintModel> pool =
        List<ApiFingerprintModel>.from(actual);

    for (final ApiFingerprintModel expected in baseline) {
      final int matchIdx = pool.indexWhere(
        (ApiFingerprintModel a) =>
            a.method == expected.method &&
            a.normalizedPath == expected.normalizedPath,
      );
      if (matchIdx < 0) {
        diffs.add(
          'Thiếu API mong đợi: ${expected.method} ${expected.normalizedPath}',
        );
        continue;
      }
      final ApiFingerprintModel live = pool.removeAt(matchIdx);
      final String label = '${expected.method} ${expected.normalizedPath}';

      if (expected.isError) {
        if (!live.isError) {
          diffs.add(
            '$label: case âm tính mong đợi lỗi (${expected.statusCode}), thực tế lại thành công (${live.statusCode})',
          );
          continue;
        }
        if (expected.statusCode >= 400 &&
            live.statusCode != expected.statusCode) {
          diffs.add(
            '$label: mong đợi mã lỗi ${expected.statusCode}, thực tế ${live.statusCode}',
          );
        }
      } else {
        if (live.isError) {
          diffs.add(
            '$label: mong đợi thành công (${expected.statusCode}), thực tế lỗi (${live.statusCode})',
          );
          continue;
        }
        for (final MapEntry<String, num> m in expected.keyMetrics.entries) {
          final num? liveVal = live.keyMetrics[m.key];
          if (liveVal == null) {
            diffs.add(
              '$label: thiếu trường ${m.key} (mong đợi ${m.value})',
            );
          } else if ((liveVal - m.value).abs() > 0.01) {
            diffs.add(
              '$label: ${m.key} mong đợi ${_fmt(m.value)}, thực tế ${_fmt(liveVal)}',
            );
          }
        }
      }
    }
    return diffs;
  }

  /// Returns `true` when [entry] matches an expected error in [baseline]
  /// (negative test case where returning an error IS the passing result).
  static bool isExpectedNegativeError({
    required RecordedApiEntryModel entry,
    required List<ApiFingerprintModel> baseline,
  }) {
    if (baseline.isEmpty) return false;
    final String upperMethod = entry.method.trim().toUpperCase();
    final String normPath = normalizePath(entry.path);
    return baseline.any(
      (ApiFingerprintModel b) =>
          b.isError &&
          b.method == upperMethod &&
          b.normalizedPath == normPath &&
          (b.statusCode < 400 || b.statusCode == entry.statusCode),
    );
  }

  static String _fmt(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  final String method;
  final String normalizedPath;
  final int statusCode;
  final bool isError;
  final String errorSummary;
  final Map<String, num> keyMetrics;

  Map<String, Object?> toJson() => <String, Object?>{
        'method': method,
        'normalizedPath': normalizedPath,
        'statusCode': statusCode,
        'isError': isError,
        if (errorSummary.isNotEmpty) 'errorSummary': errorSummary,
        if (keyMetrics.isNotEmpty) 'keyMetrics': keyMetrics,
      };
}
