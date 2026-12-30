import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';

typedef ResolvedConditionOperand = ({
  Object? raw,
  String display,
  bool found,
  String error,
  bool isWildcardList,
});

/// Resolves left-hand operands of condition clauses from captured UI variables
/// or live `api(...)` / `apiReq(...)` entries, including JSON paths and `[*]`
/// wildcard arrays.
class StepConditionApiResolver {
  const StepConditionApiResolver._();

  static final RegExp _apiRefRe =
      RegExp(r'^(apiReq|api)\(([^)]+)\)(?:\.(.+))?$');
  static final RegExp _uiRefRe = RegExp(r'^ui\(([^)]+)\)$');

  /// Extracts quick selectable `(path, value, isList)` suggestions from a
  /// captured [RecordedApiEntryModel]'s JSON response so QA can build an API
  /// condition with 1 tap instead of typing JSON paths manually.
  static List<({String path, String value, bool isList})> extractApiFields(
    RecordedApiEntryModel entry, {
    int maxFields = 24,
  }) {
    if (entry.responseBodyJson.trim().isEmpty) {
      return const <({String path, String value, bool isList})>[];
    }
    final Object? decoded = _tryDecodeJson(entry.responseBodyJson);
    if (decoded == null) {
      return const <({String path, String value, bool isList})>[];
    }

    final List<({String path, String value, bool isList})> out =
        <({String path, String value, bool isList})>[];

    void walk(Object? node, String prefix, int depth) {
      if (out.length >= maxFields || depth > 3 || node == null) return;
      if (node is! Map<Object?, Object?>) return;
      for (final MapEntry<Object?, Object?> e in node.entries) {
        if (out.length >= maxFields) break;
        final String key = e.key.toString();
        final String path = prefix.isEmpty ? key : '$prefix.$key';
        final Object? val = e.value;
        if (val is bool || val is num || val is String) {
          final String s = val.toString();
          if (s.length <= 60) {
            out.add((path: path, value: s, isList: false));
          }
        } else if (val is List<Object?>) {
          final List<String> preview = val
              .where((Object? it) => it is String || it is num || it is bool)
              .take(4)
              .map((Object? it) => it.toString())
              .toList();
          if (preview.isNotEmpty) {
            out.add((path: path, value: preview.join(', '), isList: true));
          } else if (val.isNotEmpty && val.first is Map<Object?, Object?>) {
            walk(val.first, '$path[*]', depth + 1);
          }
        } else if (val is Map<Object?, Object?>) {
          walk(val, path, depth + 1);
        }
      }
    }

    walk(decoded, '', 0);
    return out;
  }

  /// Resolves an operand expression (`api(...)`, `apiReq(...)`, `${var}`, or
  /// bare variable name) against [variables] and newest-first [apiEntries].
  static ResolvedConditionOperand resolveOperand({
    required String expr,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final RegExpMatch? uiMatch = _uiRefRe.firstMatch(expr);
    if (uiMatch != null) {
      final String targetKey = (uiMatch.group(1) ?? '').trim();
      final bool isVisible = SemanticsHitTester.captureVisualKeyItems(
        includeChildTexts: false,
      ).any((VisualKeyItem it) => it.identifier == targetKey);
      final String state = isVisible ? 'VISIBLE' : 'HIDDEN';
      return (
        raw: state,
        display: state,
        found: true,
        error: '',
        isWildcardList: false,
      );
    }
    final RegExpMatch? apiMatch = _apiRefRe.firstMatch(expr);
    if (apiMatch != null) {
      return _resolveApiRef(
        kind: (apiMatch.group(1) ?? 'api').trim(),
        endpointPattern: (apiMatch.group(2) ?? '').trim(),
        jsonPath: (apiMatch.group(3) ?? '').trim(),
        apiEntries: apiEntries,
      );
    }
    return _resolveVariable(expr: expr, variables: variables);
  }

  /// Resolves a wildcard array path like `data[*].status` or
  /// `data.items[*].inventoryCount`, returning one extracted value per item.
  static List<Object?>? resolveWildcardPath(Object? root, String path) {
    final int idx = path.indexOf('[*]');
    if (idx < 0) return null;
    final String prefix = path.substring(0, idx).replaceAll(RegExp(r'\.$'), '');
    final String suffix =
        path.substring(idx + 3).replaceFirst(RegExp(r'^\.'), '');
    final Object? listObj =
        prefix.isEmpty ? root : resolvePath(root, prefix);
    if (listObj is! List<Object?>) return null;
    if (suffix.isEmpty) return listObj;
    final List<Object?> out = <Object?>[];
    for (final Object? item in listObj) {
      if (suffix.contains('[*]')) {
        final List<Object?>? nested = resolveWildcardPath(item, suffix);
        if (nested != null) out.addAll(nested);
      } else {
        out.add(resolvePath(item, suffix));
      }
    }
    return out;
  }

  /// Resolves dotted & bracketed JSON paths (`data.items[0].name` or
  /// `data.items.0.name`).
  static Object? resolvePath(Object? root, String path) {
    Object? cur = root;
    final String normalized = path.replaceAllMapped(
      RegExp(r'\[(\d+)\]'),
      (Match m) => '.${m.group(1)}',
    );
    for (final String seg in normalized.split('.')) {
      if (seg.isEmpty) continue;
      if (cur is Map<Object?, Object?>) {
        if (!cur.containsKey(seg)) return null;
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

  static ResolvedConditionOperand _resolveApiRef({
    required String kind,
    required String endpointPattern,
    required String jsonPath,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final RecordedApiEntryModel? entry = _findLatestApi(
      endpointPattern: endpointPattern,
      apiEntries: apiEntries,
    );
    if (entry == null) {
      return _notFound('Chưa ghi nhận API khớp "$endpointPattern"');
    }
    if (kind == 'apiReq') {
      return _resolveApiRequest(entry: entry, jsonPath: jsonPath);
    }
    return _resolveApiResponse(entry: entry, jsonPath: jsonPath);
  }

  static ResolvedConditionOperand _resolveApiRequest({
    required RecordedApiEntryModel entry,
    required String jsonPath,
  }) {
    Object? val;
    if (entry.queryParamsJson.isNotEmpty) {
      val = resolvePath(_tryDecodeJson(entry.queryParamsJson), jsonPath);
    }
    if (val == null && entry.requestBodyJson.isNotEmpty) {
      val = resolvePath(_tryDecodeJson(entry.requestBodyJson), jsonPath);
    }
    if (val == null) {
      return _notFound(
        'Request API "${entry.path}" không có tham số "$jsonPath"',
      );
    }
    return _found(val);
  }

  static ResolvedConditionOperand _resolveApiResponse({
    required RecordedApiEntryModel entry,
    required String jsonPath,
  }) {
    if (jsonPath.isEmpty ||
        jsonPath == 'status' ||
        jsonPath == 'statusCode') {
      return _found(entry.statusCode);
    }
    final Object? decoded = entry.responseBodyJson.isNotEmpty
        ? _tryDecodeJson(entry.responseBodyJson)
        : null;
    if (decoded == null) {
      return _notFound('API "${entry.path}" không có JSON response');
    }
    if (jsonPath.contains('[*]')) {
      final List<Object?>? wildVals = resolveWildcardPath(decoded, jsonPath);
      if (wildVals == null) {
        return _notFound(
          'API "${entry.path}" không có mảng khớp "$jsonPath"',
        );
      }
      return (
        raw: wildVals,
        display: wildVals.join(', '),
        found: true,
        error: '',
        isWildcardList: true,
      );
    }
    final Object? val = resolvePath(decoded, jsonPath);
    if (val == null) {
      return _notFound('API "${entry.path}" không có trường "$jsonPath"');
    }
    return _found(val);
  }

  static ResolvedConditionOperand _resolveVariable({
    required String expr,
    required Map<String, String> variables,
  }) {
    final String cleanKey = expr.startsWith(r'${') && expr.endsWith('}')
        ? expr.substring(2, expr.length - 1).trim()
        : expr;
    String? v = variables[cleanKey];
    if (v == null) {
      for (final MapEntry<String, String> e in variables.entries) {
        if (e.key.toLowerCase() == cleanKey.toLowerCase()) {
          v = e.value;
          break;
        }
      }
    }
    if (v == null) {
      // When host app permissions are loaded (any `perm.*` or `cfg.*` present),
      // an absent `perm.XXX` simply means the logged-in user lacks that
      // permission (`OFF`), so both `perm.X == ON` and `perm.X == OFF` work.
      if (cleanKey.startsWith('perm.') &&
          variables.keys.any(
            (String k) => k.startsWith('perm.') || k.startsWith('cfg.'),
          )) {
        return (
          raw: 'OFF',
          display: 'OFF',
          found: true,
          error: '',
          isWildcardList: false,
        );
      }
      return _notFound('Chưa có biến "$cleanKey"');
    }
    return (
      raw: v,
      display: v,
      found: true,
      error: '',
      isWildcardList: false,
    );
  }

  static RecordedApiEntryModel? _findLatestApi({
    required String endpointPattern,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    if (endpointPattern.isEmpty) return null;
    for (final RecordedApiEntryModel e in apiEntries) {
      final String hay = '${e.path} ${e.fullUrl}';
      if (hay.contains(endpointPattern)) return e;
      try {
        if (RegExp(endpointPattern).hasMatch(hay)) return e;
      } on Object {
        // Ignore invalid regex and continue substring matching.
      }
    }
    return null;
  }

  static Object? _tryDecodeJson(String raw) {
    try {
      return jsonDecode(raw);
    } on Object {
      return null;
    }
  }

  static ResolvedConditionOperand _found(Object val) {
    return (
      raw: val,
      display: val is List ? val.join(', ') : val.toString(),
      found: true,
      error: '',
      isWildcardList: false,
    );
  }

  static ResolvedConditionOperand _notFound(String error) {
    return (
      raw: null,
      display: '',
      found: false,
      error: error,
      isWildcardList: false,
    );
  }
}
