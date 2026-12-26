import 'condition_evaluation_result.dart';
import 'formula_evaluator.dart';

/// Compares resolved condition operands against expected values using scalar
/// operators (`==`, `!=`, `contains`, `!contains`, `>`, `>=`, `<`, `<=`) or
/// wildcard list checks (`data[*]`).
class StepConditionComparator {
  const StepConditionComparator._();

  /// Checks every element of a wildcard list against [op] and [rightRaw].
  static ConditionEvaluationResult evaluateWildcardList({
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
      final ConditionEvaluationResult single = evaluateScalarComparison(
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

  /// Compares a single resolved value against [rightRaw] with [op].
  static ConditionEvaluationResult evaluateScalarComparison({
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
        return _compareNumeric(
          leftExpr: leftExpr,
          leftDisplay: leftDisplay,
          op: op,
          rightRaw: rightRaw,
          variables: variables,
        );
      default:
        return ConditionEvaluationResult(
          matched: false,
          summary: 'Toán tử không hỗ trợ: $op',
        );
    }
  }

  static String stripQuotes(String s) {
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      return s.substring(1, s.length - 1);
    }
    return s;
  }

  static bool isTruthy(Object? raw, String display) {
    final bool? b = _asCanonicalBool(raw, display);
    if (b != null) return b;
    if (raw is List) return raw.isNotEmpty;
    if (raw is Map) return raw.isNotEmpty;
    return display.trim().isNotEmpty;
  }

  static ConditionEvaluationResult _compareNumeric({
    required String leftExpr,
    required String leftDisplay,
    required String op,
    required String rightRaw,
    required Map<String, String> variables,
  }) {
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
