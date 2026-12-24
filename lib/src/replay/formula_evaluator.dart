import 'dart:math' as math;

part 'formula_evaluator_builtins.dart';
part 'formula_evaluator_parser.dart';

/// Lightweight, zero-dependency numeric extractor and arithmetic expression
/// evaluator for Maestro `assertFormula` steps (e.g. `expr: "total_all"`,
/// `expr: "price * qty - discount"`,
/// `expr: "calc_item_detail_total(unit_price, qty=1, vat_rate=8)"`).
class FormulaEvaluator {
  const FormulaEvaluator._();

  /// Extracts a numeric value from UI strings such as `"42"`, `"42 sản phẩm"`,
  /// `"125,000"`, `"125.000đ"`, or `"-50.5"`.
  static double? extractNumber(String raw) {
    final String cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    // Match the first numeric token (supporting commas/dots as separators).
    final RegExpMatch? m = RegExp(r'-?\d[\d.,]*').firstMatch(cleaned);
    if (m == null) return null;
    String token = m.group(0)!;

    // Normalize thousands vs decimal separators:
    // - "125.000" or "1.250.000" (3 digits after dot, no comma) -> thousands
    // - "125,000" or "1,250,000" (3 digits after comma, no dot) -> thousands
    // - "125,000.50" -> comma is thousands, dot is decimal
    // - "125.000,50" -> dot is thousands, comma is decimal
    final bool hasDot = token.contains('.');
    final bool hasComma = token.contains(',');
    if (hasDot && hasComma) {
      if (token.lastIndexOf(',') > token.lastIndexOf('.')) {
        token = token.replaceAll('.', '').replaceAll(',', '.');
      } else {
        token = token.replaceAll(',', '');
      }
    } else if (hasComma) {
      if (RegExp(r'^-?\d{1,3}(,\d{3})+$').hasMatch(token)) {
        token = token.replaceAll(',', '');
      } else {
        token = token.replaceAll(',', '.');
      }
    } else if (hasDot) {
      if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(token)) {
        token = token.replaceAll('.', '');
      }
    }
    return double.tryParse(token);
  }

  /// Evaluates an arithmetic [expression] with named [variables] (supporting
  /// `+`, `-`, `*`, `/`, unary `-`, parentheses, `${var}` templates, and
  /// built-in math / POS helper functions with positional or `name=value`
  /// keyword arguments).
  static double? evaluate({
    required String expression,
    Map<String, String> variables = const <String, String>{},
  }) {
    final Map<String, double> numericVars = <String, double>{};
    variables.forEach((String k, String v) {
      final double? parsed = extractNumber(v);
      if (parsed != null) {
        numericVars[k] = parsed;
        numericVars[k.toLowerCase()] = parsed;
        numericVars[k.toUpperCase()] = parsed;
      }
    });

    // Replace explicit `${var}` templates first; bare identifiers are resolved
    // inside `_ExprParser` so function names & keyword argument names are never
    // accidentally clobbered by variables sharing the same name.
    final String expanded = expression.replaceAllMapped(
      RegExp(r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}'),
      (Match m) {
        final String name = (m.group(1) ?? '').trim();
        final double? numVal = numericVars[name] ?? numericVars[name.toLowerCase()];
        return numVal != null ? numVal.toString() : (m.group(0) ?? '');
      },
    );

    final _ExprParser parser = _ExprParser(expanded, numericVars);
    return parser.parse();
  }
}
