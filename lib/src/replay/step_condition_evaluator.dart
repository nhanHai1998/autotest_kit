import 'package:autotest_kit/src/models/models_src.dart';
import 'condition_evaluation_result.dart';
import 'step_condition_api_resolver.dart';
import 'step_condition_comparator.dart';

export 'condition_evaluation_result.dart';

/// Evaluates cross-screen & API-backed conditional guards (`whenCondition`)
/// for `assertPin` steps.
///
/// Supported syntax (clauses can be combined with `&&`, `||`, `(...)`, `!(...)`):
/// - **UI / runtime variable** (persists across screens & logout/login):
///   - `cfg_vat == ON`, `quyen_sua_gia != OFF`, `ton_dau > 0`, `role contains ADMIN`
/// - **Live API response** (reads the newest matching entry from `apiEntries`):
///   - `api(/config).data.vatEnabled == true`
///   - `api(/order/get-all-with-paging).data[*].status == 1`
///   - `api(/config).status == 200`
/// - **Live API request params / body**:
///   - `apiReq(/order/get-all-with-paging).status == 1`
class StepConditionEvaluator {
  const StepConditionEvaluator._();

  static final RegExp _clauseRe = RegExp(
    r'^(.+?)\s*(==|!=|>=|<=|>|<|!contains|contains)\s*(.+)$',
    caseSensitive: false,
  );

  /// Evaluates [condition] (supports `&&`, `||`, `!(...)`, and grouping
  /// parentheses `(...)`) against captured [variables] and newest-first
  /// [apiEntries].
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
  /// returns its string value (or `null` if not found).
  static String? resolveApiExpression({
    required String apiExpr,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final ResolvedConditionOperand res =
        StepConditionApiResolver.resolveOperand(
      expr: apiExpr.trim(),
      variables: const <String, String>{},
      apiEntries: apiEntries,
    );
    return res.found ? res.display : null;
  }

  /// Extracts quick selectable `(path, value, isList)` suggestions from a
  /// captured [RecordedApiEntryModel]'s JSON response.
  static List<({String path, String value, bool isList})> extractApiFields(
    RecordedApiEntryModel entry, {
    int maxFields = 24,
  }) {
    return StepConditionApiResolver.extractApiFields(
      entry,
      maxFields: maxFields,
    );
  }

  /// Resolves a wildcard array path like `data[*].status`.
  static List<Object?>? resolveWildcardPath(Object? root, String path) {
    return StepConditionApiResolver.resolveWildcardPath(root, path);
  }

  /// Resolves dotted & bracketed JSON paths (`data.items[0].name`).
  static Object? resolvePath(Object? root, String path) {
    return StepConditionApiResolver.resolvePath(root, path);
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

  static ConditionEvaluationResult _evaluateClause({
    required String clause,
    required Map<String, String> variables,
    required List<RecordedApiEntryModel> apiEntries,
  }) {
    final RegExpMatch? m = _clauseRe.firstMatch(clause);
    if (m == null) {
      final ResolvedConditionOperand resolved =
          StepConditionApiResolver.resolveOperand(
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
      final bool truthy = StepConditionComparator.isTruthy(
        resolved.raw,
        resolved.display,
      );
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
    final String rightRaw = StepConditionComparator.stripQuotes(
      (m.group(3) ?? '').trim(),
    );

    final ResolvedConditionOperand left =
        StepConditionApiResolver.resolveOperand(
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
      return StepConditionComparator.evaluateWildcardList(
        leftExpr: leftExpr,
        items: left.raw! as List<Object?>,
        op: op,
        rightRaw: rightRaw,
        variables: variables,
      );
    }

    return StepConditionComparator.evaluateScalarComparison(
      leftExpr: leftExpr,
      leftRaw: left.raw,
      leftDisplay: left.display,
      op: op,
      rightRaw: rightRaw,
      variables: variables,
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
}
