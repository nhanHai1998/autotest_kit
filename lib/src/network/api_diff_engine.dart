import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';

/// Kind of structural difference detected between two JSON values.
enum ApiDiffKind { added, removed, changed }

/// Single leaf-level difference between two recorded API calls.
class ApiDiffItem {
  const ApiDiffItem({
    required this.section,
    required this.path,
    required this.kind,
    this.beforeValue,
    this.afterValue,
  });

  final String section;
  final String path;
  final ApiDiffKind kind;
  final String? beforeValue;
  final String? afterValue;
}

/// Complete comparison result between two [RecordedApiEntryModel] instances.
class ApiDiffResult {
  const ApiDiffResult({
    required this.before,
    required this.after,
    required this.queryDiffs,
    required this.requestDiffs,
    required this.responseDiffs,
  });

  final RecordedApiEntryModel before;
  final RecordedApiEntryModel after;
  final List<ApiDiffItem> queryDiffs;
  final List<ApiDiffItem> requestDiffs;
  final List<ApiDiffItem> responseDiffs;

  int get totalDiffs =>
      queryDiffs.length + requestDiffs.length + responseDiffs.length;

  bool get isIdentical => totalDiffs == 0;
}

/// Computes field-by-field diffs for Query Params, Request Body, and Response
/// Body between two recorded API calls (e.g., `POST /bill/create` vs
/// `PUT /bill/update`).
class ApiDiffEngine {
  ApiDiffEngine._();

  static ApiDiffResult compare({
    required RecordedApiEntryModel before,
    required RecordedApiEntryModel after,
  }) {
    return ApiDiffResult(
      before: before,
      after: after,
      queryDiffs: _diffJsonStrings(
        section: 'Query',
        beforeJson: before.queryParamsJson,
        afterJson: after.queryParamsJson,
      ),
      requestDiffs: _diffJsonStrings(
        section: 'Request',
        beforeJson: before.requestBodyJson,
        afterJson: after.requestBodyJson,
      ),
      responseDiffs: _diffJsonStrings(
        section: 'Response',
        beforeJson: before.responseBodyJson,
        afterJson: after.responseBodyJson,
      ),
    );
  }

  static List<ApiDiffItem> _diffJsonStrings({
    required String section,
    required String beforeJson,
    required String afterJson,
  }) {
    final Object? left = _tryDecode(beforeJson);
    final Object? right = _tryDecode(afterJson);
    final List<ApiDiffItem> out = <ApiDiffItem>[];
    _diffValues(
      section: section,
      path: '',
      left: left,
      right: right,
      out: out,
    );
    return List<ApiDiffItem>.unmodifiable(out);
  }

  static Object? _tryDecode(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == 'null') return null;
    try {
      return jsonDecode(trimmed);
    } on Object {
      return trimmed;
    }
  }

  static void _diffValues({
    required String section,
    required String path,
    required Object? left,
    required Object? right,
    required List<ApiDiffItem> out,
  }) {
    if (left == null && right == null) return;
    if (left is Map<Object?, Object?> && right is Map<Object?, Object?>) {
      final Set<String> keys = <String>{
        ...left.keys.map((Object? k) => '$k'),
        ...right.keys.map((Object? k) => '$k'),
      };
      final List<String> sorted = keys.toList()..sort();
      for (final String key in sorted) {
        final String childPath = path.isEmpty ? key : '$path.$key';
        final bool inLeft = left.containsKey(key);
        final bool inRight = right.containsKey(key);
        if (!inLeft && inRight) {
          out.add(
            ApiDiffItem(
              section: section,
              path: childPath,
              kind: ApiDiffKind.added,
              afterValue: _formatLeaf(right[key]),
            ),
          );
        } else if (inLeft && !inRight) {
          out.add(
            ApiDiffItem(
              section: section,
              path: childPath,
              kind: ApiDiffKind.removed,
              beforeValue: _formatLeaf(left[key]),
            ),
          );
        } else {
          _diffValues(
            section: section,
            path: childPath,
            left: left[key],
            right: right[key],
            out: out,
          );
        }
      }
      return;
    }

    if (left is List<Object?> && right is List<Object?>) {
      final int maxLen =
          left.length > right.length ? left.length : right.length;
      for (int i = 0; i < maxLen; i++) {
        final String childPath = '$path[$i]';
        if (i >= left.length) {
          out.add(
            ApiDiffItem(
              section: section,
              path: childPath,
              kind: ApiDiffKind.added,
              afterValue: _formatLeaf(right[i]),
            ),
          );
        } else if (i >= right.length) {
          out.add(
            ApiDiffItem(
              section: section,
              path: childPath,
              kind: ApiDiffKind.removed,
              beforeValue: _formatLeaf(left[i]),
            ),
          );
        } else {
          _diffValues(
            section: section,
            path: childPath,
            left: left[i],
            right: right[i],
            out: out,
          );
        }
      }
      return;
    }

    final String leftStr = _formatLeaf(left);
    final String rightStr = _formatLeaf(right);
    if (leftStr == rightStr) return;

    final ApiDiffKind kind = left == null
        ? ApiDiffKind.added
        : (right == null ? ApiDiffKind.removed : ApiDiffKind.changed);
    out.add(
      ApiDiffItem(
        section: section,
        path: path.isEmpty ? '(root)' : path,
        kind: kind,
        beforeValue: left == null ? null : leftStr,
        afterValue: right == null ? null : rightStr,
      ),
    );
  }

  static String _formatLeaf(Object? value) {
    if (value == null) return 'null';
    if (value is String) return value;
    if (value is num || value is bool) return '$value';
    try {
      final String encoded = jsonEncode(value);
      return encoded.length > 140 ? '${encoded.substring(0, 140)}…' : encoded;
    } on Object {
      return '$value';
    }
  }
}
