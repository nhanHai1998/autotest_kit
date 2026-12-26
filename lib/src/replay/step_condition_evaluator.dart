import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';
import 'formula_evaluator.dart';

/// Result of evaluating a step's `whenCondition` guard.
class ConditionEvaluationResult {
  const ConditionEvaluationResult({
    required this.matched,
    required this.summary,
    this.resolvedValue = '',
  });

  final bool matched;
  final String summary;
  final String resolvedValue;
}

/// Evaluates cross-screen & API-backed conditional guards (`whenCondition`)
/// for `assertPin` steps.
///
/// Supported syntax (clauses can be combined with `&&`):
/// - **UI / runtime variable** (persists across screens & logout/login):
///   - `cfg_vat == ON`
///   - `quyen_sua_gia != OFF`
///   - `ton_dau > 0`
///   - `role contains ADMIN`
/// - **Live API response** (reads the newest matching entry from `apiEntries`):
///   - `api(/config).data.vatEnabled == true`
///   - `api(/permissions).data.codes contains ORDER_EDIT_PRICE`
///   - `api(/order/detail).data.total >= 100000`
///   - `api(/config).status == 200`
class StepConditionEvaluator {
  const StepConditionEvaluator._();

  static final RegExp _apiRefRe = RegExp(r'^(apiReq|api)\(([^)]+)\)(?:\.(.+))?$');

  static final RegExp _clauseRe = RegExp(
    r'^(.+?)\s*(==|!=|>=|<=|>|<|!contains|contains)\s*(.+)$',
    caseSensitive: false,
  );

  /// Evaluates [condition] (supports `&&`, `||`, and grouping parentheses `(...)`)
  /// against captured [variables] and newest-first [apiEntries].
  static ConditionEvaluationResult evaluate({
    required String condition,
    Map<String, String> variables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
  }) {
    final String trimmed = condition.trim();
    if (trimmed.isEmpty) {
      return const ConditionEvaluationResult(
        matched: true,
        summary: 'Không có điều kiện',
      );
    }
    return _evaluateOrExpr(
      expr: trimmed,
      variables: variables,
      apiEntries: apiEntries,
    );
  }

  /// Resolves an `api(/endpoint).json.path` token against [apiEntries] and
  /// returns its string value (or `null` if not found). Shared with
  /// [AssertRuleEvaluator] so formulas & text assertions can reference API data
  /// (e.g. BOM recipe quantities, combo components, product name/unit/warehouse).
  static String? resolveApiExpression({
    required String apiExpr,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final ({
      Object? raw,
      String display,
      bool found,
      String error,
      bool isWildcardList,
    }) res = _resolveLeftOperand(
      expr: apiExpr.trim(),
      variables: const <String, String>{},
      apiEntries: apiEntries,
    );
    return res.found ? res.display : null;
  }

  static ConditionEvaluationResult _evaluateOrExpr({
    required String expr,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final String unwrapped = _stripOuterParens(expr);
    final List<String> orParts = _splitTopLevel(unwrapped, '||');
    if (orParts.length > 1) {
      final List<String> failedSummaries = <String>[];
      for (final String part in orParts) {
        final ConditionEvaluationResult res = _evaluateAndExpr(
          expr: part,
          variables: variables,
          apiEntries: apiEntries,
        );
        if (res.matched) return res;
        failedSummaries.add(res.summary);
      }
      return ConditionEvaluationResult(
        matched: false,
        summary: failedSummaries.join(' HOẶC '),
      );
    }
    return _evaluateAndExpr(
      expr: unwrapped,
      variables: variables,
      apiEntries: apiEntries,
    );
  }

  static ConditionEvaluationResult _evaluateAndExpr({
    required String expr,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final String unwrapped = _stripOuterParens(expr);
    final List<String> andParts = _splitTopLevel(unwrapped, '&&');
    if (andParts.length > 1) {
      final List<String> summaries = <String>[];
      String lastVal = '';
      for (final String part in andParts) {
        final ConditionEvaluationResult res = _evaluateOrExpr(
          expr: part,
          variables: variables,
          apiEntries: apiEntries,
        );
        lastVal = res.resolvedValue;
        if (!res.matched) return res;
        summaries.add(res.summary);
      }
      return ConditionEvaluationResult(
        matched: true,
        summary: summaries.join(' & '),
        resolvedValue: lastVal,
      );
    }
    if (unwrapped.startsWith('!(') && unwrapped.endsWith(')')) {
      final ConditionEvaluationResult inner = _evaluateOrExpr(
        expr: unwrapped.substring(2, unwrapped.length - 1),
        variables: variables,
        apiEntries: apiEntries,
      );
      return ConditionEvaluationResult(
        matched: !inner.matched,
        summary: !inner.matched
            ? 'Phủ định đúng (${inner.summary})'
            : 'Phủ định sai (${inner.summary})',
        resolvedValue: inner.resolvedValue,
      );
    }
    return _evaluateClause(
      clause: unwrapped,
      variables: variables,
      apiEntries: apiEntries,
    );
  }

  static String _stripOuterParens(String raw) {
    String s = raw.trim();
    while (s.startsWith('(') && s.endsWith(')')) {
      int depth = 0;
      bool wrapsAll = true;
      for (var i = 0; i < s.length; i++) {
        final String ch = s[i];
        if (ch == '(') {
          depth++;
        } else if (ch == ')') {
          depth--;
          if (depth == 0 && i < s.length - 1) {
            wrapsAll = false;
            break;
          }
        }
      }
      if (!wrapsAll || depth != 0) break;
      s = s.substring(1, s.length - 1).trim();
    }
    return s;
  }

  static List<String> _splitTopLevel(String input, String delimiter) {
    final List<String> out = <String>[];
    int depth = 0;
    bool inSingle = false;
    bool inDouble = false;
    int start = 0;
    for (var i = 0; i < input.length; i++) {
      final String ch = input[i];
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
      } else if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
      } else if (!inSingle && !inDouble) {
        if (ch == '(') {
          depth++;
        } else if (ch == ')') {
          if (depth > 0) depth--;
        } else if (depth == 0 &&
            i + delimiter.length <= input.length &&
            input.substring(i, i + delimiter.length) == delimiter) {
          final String seg = input.substring(start, i).trim();
          if (seg.isNotEmpty) out.add(seg);
          start = i + delimiter.length;
          i += delimiter.length - 1;
        }
      }
    }
    final String tail = input.substring(start).trim();
    if (tail.isNotEmpty) out.add(tail);
    return out;
  }

  /// Extracts quick selectable `(fieldPath, displayValue)` suggestions from a
  /// captured [RecordedApiEntryModel]'s JSON response so QA can build an API
  /// condition with 1 tap instead of typing JSON paths manually.
  static List<({String path, String value, bool isList})> extractApiFields(
    RecordedApiEntryModel entry, {
    int maxFields = 24,
  }) {
    if (entry.responseBodyJson.trim().isEmpty) {
      return const <({String path, String value, bool isList})>[];
    }
    Object? decoded;
    try {
      decoded = jsonDecode(entry.responseBodyJson);
    } on Object {
      return const <({String path, String value, bool isList})>[];
    }

    final List<({String path, String value, bool isList})> out =
        <({String path, String value, bool isList})>[];

    void walk(Object? node, String prefix, int depth) {
      if (out.length >= maxFields || depth > 3 || node == null) return;
      if (node is Map<Object?, Object?>) {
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
              out.add((
                path: path,
                value: preview.join(', '),
                isList: true,
              ));
            } else if (val.isNotEmpty && val.first is Map<Object?, Object?>) {
              walk(val.first, '$path[*]', depth + 1);
            }
          } else if (val is Map<Object?, Object?>) {
            walk(val, path, depth + 1);
          }
        }
      }
    }

    walk(decoded, '', 0);
    return out;
  }

  static ConditionEvaluationResult _evaluateClause({
    required String clause,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final RegExpMatch? m = _clauseRe.firstMatch(clause);
    if (m == null) {
      // Bare truthy check: e.g. `cfg_vat` or `api(/config).data.vatEnabled`.
      final ({
        Object? raw,
        String display,
        bool found,
        String error,
        bool isWildcardList,
      }) resolved = _resolveLeftOperand(
        expr: clause,
        variables: variables,
        apiEntries: apiEntries,
      );
      if (!resolved.found) {
        return ConditionEvaluationResult(
          matched: false,
          summary: resolved.error,
        );
      }
      final bool truthy = _isTruthy(resolved.raw, resolved.display);
      return ConditionEvaluationResult(
        matched: truthy,
        summary: truthy
            ? '$clause = ${resolved.display}'
            : '$clause chưa bật (${resolved.display})',
        resolvedValue: resolved.display,
      );
    }

    final String leftExpr = (m.group(1) ?? '').trim();
    final String op = (m.group(2) ?? '').trim().toLowerCase();
    final String rightRaw = _stripQuotes((m.group(3) ?? '').trim());

    final ({
      Object? raw,
      String display,
      bool found,
      String error,
      bool isWildcardList,
    }) left = _resolveLeftOperand(
      expr: leftExpr,
      variables: variables,
      apiEntries: apiEntries,
    );
    if (!left.found) {
      return ConditionEvaluationResult(
        matched: false,
        summary: left.error,
      );
    }

    if (left.isWildcardList && left.raw is List<Object?>) {
      return _evaluateWildcardList(
        leftExpr: leftExpr,
        items: left.raw! as List<Object?>,
        op: op,
        rightRaw: rightRaw,
        variables: variables,
      );
    }

    return _evaluateScalarComparison(
      leftExpr: leftExpr,
      leftRaw: left.raw,
      leftDisplay: left.display,
      op: op,
      rightRaw: rightRaw,
      variables: variables,
    );
  }

  static ConditionEvaluationResult _evaluateWildcardList({
    required String leftExpr,
    required List<Object?> items,
    required String op,
    required String rightRaw,
    required Map<String, String> variables,
  }) {
    if (items.isEmpty) {
      return ConditionEvaluationResult(
        matched: false,
        summary: 'Mảng $leftExpr đang rỗng (0 phần tử)',
      );
    }
    for (var i = 0; i < items.length; i++) {
      final Object? item = items[i];
      final String itemDisplay = item == null
          ? 'null'
          : (item is List ? item.join(', ') : item.toString());
      final ConditionEvaluationResult single = _evaluateScalarComparison(
        leftExpr: '$leftExpr[$i]',
        leftRaw: item,
        leftDisplay: itemDisplay,
        op: op,
        rightRaw: rightRaw,
        variables: variables,
      );
      if (!single.matched) {
        return ConditionEvaluationResult(
          matched: false,
          summary:
              'Lọt sai ở mục #${i + 1}/${items.length}: ${single.summary}',
          resolvedValue: itemDisplay,
        );
      }
    }
    return ConditionEvaluationResult(
      matched: true,
      summary:
          'Đạt cả ${items.length}/${items.length} mục của $leftExpr ($op "$rightRaw")',
      resolvedValue: '${items.length} items',
    );
  }

  static ConditionEvaluationResult _evaluateScalarComparison({
    required String leftExpr,
    required Object? leftRaw,
    required String leftDisplay,
    required String op,
    required String rightRaw,
    required Map<String, String> variables,
  }) {
    switch (op) {
      case '==':
        final bool eq = _valuesEqual(leftRaw, leftDisplay, rightRaw);
        return ConditionEvaluationResult(
          matched: eq,
          summary: eq
              ? '$leftExpr = $leftDisplay'
              : '$leftExpr là "$leftDisplay" (cần "$rightRaw")',
          resolvedValue: leftDisplay,
        );
      case '!=':
        final bool eq = _valuesEqual(leftRaw, leftDisplay, rightRaw);
        return ConditionEvaluationResult(
          matched: !eq,
          summary: !eq
              ? '$leftExpr = $leftDisplay (khác "$rightRaw")'
              : '$leftExpr đang bằng "$rightRaw"',
          resolvedValue: leftDisplay,
        );
      case 'contains':
      case '!contains':
        final bool has = _valueContains(leftRaw, leftDisplay, rightRaw);
        final bool ok = op == 'contains' ? has : !has;
        return ConditionEvaluationResult(
          matched: ok,
          summary: ok
              ? '$leftExpr ${op == 'contains' ? 'chứa' : 'không chứa'} "$rightRaw"'
              : '$leftExpr ${op == 'contains' ? 'không chứa' : 'đang chứa'} "$rightRaw"',
          resolvedValue: leftDisplay,
        );
      case '>':
      case '>=':
      case '<':
      case '<=':
        final double? a = FormulaEvaluator.extractNumber(leftDisplay);
        final double? b = FormulaEvaluator.evaluate(
          expression: rightRaw,
          variables: variables,
        );
        if (a == null || b == null) {
          return ConditionEvaluationResult(
            matched: false,
            summary: 'Không so sánh số được: "$leftDisplay" $op "$rightRaw"',
            resolvedValue: leftDisplay,
          );
        }
        const double eps = 1e-9;
        final bool ok = switch (op) {
          '>' => a > b + eps,
          '>=' => a >= b - eps,
          '<' => a < b - eps,
          '<=' => a <= b + eps,
          _ => false,
        };
        return ConditionEvaluationResult(
          matched: ok,
          summary: ok
              ? '$leftExpr ($leftDisplay) $op $rightRaw'
              : '$leftExpr là $leftDisplay (không thỏa $op $rightRaw)',
          resolvedValue: leftDisplay,
        );
      default:
        return ConditionEvaluationResult(
          matched: false,
          summary: 'Toán tử không hỗ trợ: $op',
        );
    }
  }

  static ({
    Object? raw,
    String display,
    bool found,
    String error,
    bool isWildcardList,
  }) _resolveLeftOperand({
    required String expr,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final RegExpMatch? apiMatch = _apiRefRe.firstMatch(expr);
    if (apiMatch != null) {
      final String kind = (apiMatch.group(1) ?? 'api').trim();
      final String endpointPattern = (apiMatch.group(2) ?? '').trim();
      final String jsonPath = (apiMatch.group(3) ?? '').trim();
      final RecordedApiEntryModel? entry = _findLatestApi(
        endpointPattern: endpointPattern,
        apiEntries: apiEntries,
      );
      if (entry == null) {
        return (
          raw: null,
          display: '',
          found: false,
          error: 'Chưa ghi nhận API khớp "$endpointPattern"',
          isWildcardList: false,
        );
      }
      if (kind == 'apiReq') {
        Object? val;
        if (entry.queryParamsJson.isNotEmpty) {
          try {
            val = resolvePath(jsonDecode(entry.queryParamsJson), jsonPath);
          } on Object {
            val = null;
          }
        }
        if (val == null && entry.requestBodyJson.isNotEmpty) {
          try {
            val = resolvePath(jsonDecode(entry.requestBodyJson), jsonPath);
          } on Object {
            val = null;
          }
        }
        if (val == null) {
          return (
            raw: null,
            display: '',
            found: false,
            error: 'Request API "${entry.path}" không có tham số "$jsonPath"',
            isWildcardList: false,
          );
        }
        return (
          raw: val,
          display: val is List ? val.join(', ') : val.toString(),
          found: true,
          error: '',
          isWildcardList: false,
        );
      }
      if (jsonPath.isEmpty ||
          jsonPath == 'status' ||
          jsonPath == 'statusCode') {
        return (
          raw: entry.statusCode,
          display: entry.statusCode.toString(),
          found: true,
          error: '',
          isWildcardList: false,
        );
      }
      Object? decoded;
      try {
        decoded = entry.responseBodyJson.isNotEmpty
            ? jsonDecode(entry.responseBodyJson)
            : null;
      } on Object {
        decoded = null;
      }
      if (decoded == null) {
        return (
          raw: null,
          display: '',
          found: false,
          error: 'API "${entry.path}" không có JSON response',
          isWildcardList: false,
        );
      }
      if (jsonPath.contains('[*]')) {
        final List<Object?>? wildVals = resolveWildcardPath(decoded, jsonPath);
        if (wildVals == null) {
          return (
            raw: null,
            display: '',
            found: false,
            error: 'API "${entry.path}" không có mảng khớp "$jsonPath"',
            isWildcardList: false,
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
        return (
          raw: null,
          display: '',
          found: false,
          error: 'API "${entry.path}" không có trường "$jsonPath"',
          isWildcardList: false,
        );
      }
      return (
        raw: val,
        display: val is List ? val.join(', ') : val.toString(),
        found: true,
        error: '',
        isWildcardList: false,
      );
    }

    // UI / runtime variable lookup (case-insensitive fallback).
    final String cleanKey =
        expr.startsWith(r'${') && expr.endsWith('}')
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
      return (
        raw: null,
        display: '',
        found: false,
        error: 'Chưa có biến "$cleanKey"',
        isWildcardList: false,
      );
    }
    return (
      raw: v,
      display: v,
      found: true,
      error: '',
      isWildcardList: false,
    );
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

  static RecordedApiEntryModel? _findLatestApi({
    required String endpointPattern,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    if (endpointPattern.isEmpty) return null;
    // apiEntries is newest-first.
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

  static String _stripQuotes(String s) {
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      return s.substring(1, s.length - 1);
    }
    return s;
  }

  static bool? _asCanonicalBool(Object? raw, String display) {
    if (raw is bool) return raw;
    final String lower = display.trim().toLowerCase();
    if (lower == 'true' || lower == 'on' || lower == '1' || lower == 'yes') {
      return true;
    }
    if (lower == 'false' || lower == 'off' || lower == '0' || lower == 'no') {
      return false;
    }
    return null;
  }

  static bool _isTruthy(Object? raw, String display) {
    final bool? b = _asCanonicalBool(raw, display);
    if (b != null) return b;
    if (raw is List) return raw.isNotEmpty;
    if (raw is Map) return raw.isNotEmpty;
    return display.trim().isNotEmpty;
  }

  static bool _valuesEqual(Object? leftRaw, String leftDisplay, String right) {
    final bool? lb = _asCanonicalBool(leftRaw, leftDisplay);
    final bool? rb = _asCanonicalBool(null, right);
    if (lb != null && rb != null) return lb == rb;
    if (leftDisplay.trim().toLowerCase() == right.trim().toLowerCase()) {
      return true;
    }
    final double? ln = FormulaEvaluator.extractNumber(leftDisplay);
    final double? rn = FormulaEvaluator.extractNumber(right);
    if (ln != null &&
        rn != null &&
        RegExp(r'^-?\d[\d.,]*$').hasMatch(right.trim())) {
      return (ln - rn).abs() <= 1e-9;
    }
    return false;
  }

  static bool _valueContains(
    Object? leftRaw,
    String leftDisplay,
    String right,
  ) {
    final String needle = right.trim().toLowerCase();
    if (leftRaw is List<Object?>) {
      for (final Object? item in leftRaw) {
        if (item == null) continue;
        final String s = item.toString().trim().toLowerCase();
        if (s == needle || s.contains(needle)) return true;
      }
      return false;
    }
    return leftDisplay.toLowerCase().contains(needle);
  }
}
