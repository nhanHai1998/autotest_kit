/// Lightweight, zero-dependency numeric extractor and arithmetic expression
/// evaluator for Maestro `assertFormula` steps (e.g. `expr: "total_all"`,
/// `expr: "price * qty - discount"`).
class FormulaEvaluator {
  const FormulaEvaluator._();

  /// Extracts a numeric value from UI strings such as `"42"`, `"42 sản phẩm"`,
  /// `"125,000"`, `"125.000đ"`, or `"-50.5"`.
  static double? extractNumber(String raw) {
    final String cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    // Match the first numeric token (supporting commas/dots as separators).
    final RegExpMatch? m =
        RegExp(r'-?\d[\d.,]*').firstMatch(cleaned);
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
  /// `+`, `-`, `*`, `/`, unary `-`, and parentheses).
  static double? evaluate({
    required String expression,
    Map<String, String> variables = const <String, String>{},
  }) {
    final String substituted = expression.replaceAllMapped(
      RegExp(r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*)'),
      (Match m) {
        final String name = (m.group(1) ?? m.group(2) ?? '').trim();
        final String? rawVal = variables[name] ??
            variables[name.toUpperCase()] ??
            variables[name.toLowerCase()];
        if (rawVal == null) return m.group(0) ?? '';
        final double? numVal = extractNumber(rawVal);
        return numVal != null ? numVal.toString() : rawVal;
      },
    );

    final _ExprParser parser = _ExprParser(substituted);
    final double? val = parser.parse();
    return val;
  }
}

class _ExprParser {
  _ExprParser(this._input);

  final String _input;
  int _pos = 0;

  double? parse() {
    final double? res = _parseAddSub();
    _skipSpaces();
    if (res == null || _pos != _input.length) return null;
    return res;
  }

  double? _parseAddSub() {
    double? left = _parseMulDiv();
    if (left == null) return null;
    while (true) {
      _skipSpaces();
      if (_peek() == '+') {
        _pos++;
        final double? right = _parseMulDiv();
        if (right == null) return null;
        left = left! + right;
      } else if (_peek() == '-') {
        _pos++;
        final double? right = _parseMulDiv();
        if (right == null) return null;
        left = left! - right;
      } else {
        break;
      }
    }
    return left;
  }

  double? _parseMulDiv() {
    double? left = _parseUnary();
    if (left == null) return null;
    while (true) {
      _skipSpaces();
      if (_peek() == '*') {
        _pos++;
        final double? right = _parseUnary();
        if (right == null) return null;
        left = left! * right;
      } else if (_peek() == '/') {
        _pos++;
        final double? right = _parseUnary();
        if (right == null || right == 0) return null;
        left = left! / right;
      } else {
        break;
      }
    }
    return left;
  }

  double? _parseUnary() {
    _skipSpaces();
    if (_peek() == '-') {
      _pos++;
      final double? v = _parseUnary();
      return v == null ? null : -v;
    }
    if (_peek() == '+') {
      _pos++;
      return _parseUnary();
    }
    return _parsePrimary();
  }

  double? _parsePrimary() {
    _skipSpaces();
    if (_peek() == '(') {
      _pos++;
      final double? inner = _parseAddSub();
      _skipSpaces();
      if (inner == null || _peek() != ')') return null;
      _pos++;
      return inner;
    }
    final int start = _pos;
    while (_pos < _input.length &&
        (RegExp(r'[0-9.]').hasMatch(_input[_pos]))) {
      _pos++;
    }
    if (_pos == start) return null;
    return double.tryParse(_input.substring(start, _pos));
  }

  void _skipSpaces() {
    while (_pos < _input.length && _input[_pos].trim().isEmpty) {
      _pos++;
    }
  }

  String _peek() => _pos < _input.length ? _input[_pos] : '';
}
