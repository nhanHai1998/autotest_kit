import 'dart:math' as math;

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

class _ExprParser {
  _ExprParser(this._input, this._vars);

  final String _input;
  final Map<String, double> _vars;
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

    // Identifier: either a function call `fn(...)`, boolean literal, or variable.
    if (_pos < _input.length && _isIdentStart(_input[_pos])) {
      final String ident = _readIdent();
      _skipSpaces();
      if (_peek() == '(') {
        return _parseFunctionCall(ident);
      }
      final String lower = ident.toLowerCase();
      if (lower == 'true') return 1.0;
      if (lower == 'false') return 0.0;
      return _vars[ident] ?? _vars[lower] ?? _vars[ident.toUpperCase()];
    }

    final int start = _pos;
    while (_pos < _input.length && _isNumChar(_input[_pos])) {
      _pos++;
    }
    if (_pos == start) return null;
    return double.tryParse(_input.substring(start, _pos));
  }

  double? _parseFunctionCall(String fnName) {
    if (_peek() != '(') return null;
    _pos++; // consume '('
    final List<double> posArgs = <double>[];
    final Map<String, double> kwArgs = <String, double>{};

    _skipSpaces();
    if (_peek() != ')') {
      while (true) {
        _skipSpaces();
        // Lookahead for `keyword=expr`
        final int savedPos = _pos;
        String? kwName;
        if (_pos < _input.length && _isIdentStart(_input[_pos])) {
          final String cand = _readIdent();
          _skipSpaces();
          if (_peek() == '=' &&
              (_pos + 1 >= _input.length || _input[_pos + 1] != '=')) {
            _pos++; // consume '='
            kwName = cand.toLowerCase();
          } else {
            _pos = savedPos;
          }
        }
        final double? argVal = _parseAddSub();
        if (argVal == null) return null;
        if (kwName != null) {
          kwArgs[kwName] = argVal;
        } else {
          posArgs.add(argVal);
        }
        _skipSpaces();
        if (_peek() == ',') {
          _pos++;
          continue;
        }
        break;
      }
    }
    _skipSpaces();
    if (_peek() != ')') return null;
    _pos++; // consume ')'

    return _evalBuiltin(fnName.toLowerCase(), posArgs, kwArgs);
  }

  static double? _evalBuiltin(
    String name,
    List<double> pos,
    Map<String, double> kw,
  ) {
    double arg(int index, String key, double fallback) {
      if (kw.containsKey(key)) return kw[key]!;
      if (index < pos.length) return pos[index];
      return fallback;
    }

    switch (name) {
      case 'min':
        if (pos.isEmpty) return null;
        return pos.reduce(math.min);
      case 'max':
        if (pos.isEmpty) return null;
        return pos.reduce(math.max);
      case 'abs':
        return pos.isEmpty ? null : pos.first.abs();
      case 'round':
        return pos.isEmpty ? null : pos.first.roundToDouble();
      case 'floor':
        return pos.isEmpty ? null : pos.first.floorToDouble();
      case 'ceil':
        return pos.isEmpty ? null : pos.first.ceilToDouble();

      case 'calc_discount':
        if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
        return _calcDiscount(
          subtotal: arg(0, 'subtotal', 0),
          discountPct: arg(1, 'discount_pct', 0),
          discountAmt: arg(2, 'discount_amt', 0),
          discountMax: arg(3, 'discount_max', 0),
        );

      case 'calc_vat_total':
        if (pos.isEmpty && !kw.containsKey('pre_tax')) return null;
        final double preTax = arg(0, 'pre_tax', 0);
        final double vatRate = arg(1, 'vat_rate', 10);
        return (preTax * (1.0 + vatRate / 100.0)).roundToDouble();

      case 'calc_item_detail_total':
        if (pos.isEmpty && !kw.containsKey('unit_price')) return null;
        final double unitPrice = arg(0, 'unit_price', 0);
        final double qty = arg(1, 'qty', 1);
        final double discountAmt = arg(2, 'discount_amt', 0);
        final double discountPct = arg(3, 'discount_pct', 0);
        final double vatRate = arg(4, 'vat_rate', 10);
        final double sub = unitPrice * qty;
        final double disc = _calcDiscount(
          subtotal: sub,
          discountPct: discountPct,
          discountAmt: discountAmt,
        );
        return ((sub - disc) * (1.0 + vatRate / 100.0)).roundToDouble();

      case 'calc_fnb_total':
        if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
        final double subtotal = arg(0, 'subtotal', 0);
        final double disc = _calcDiscount(
          subtotal: subtotal,
          discountPct: arg(1, 'discount_pct', 0),
          discountAmt: arg(2, 'discount_amt', 0),
          discountMax: arg(3, 'discount_max', 0),
        );
        final double surcharge = arg(4, 'surcharge', 0);
        final double vatRate = arg(5, 'vat_rate', 10);
        return (((subtotal - disc) + surcharge) * (1.0 + vatRate / 100.0))
            .roundToDouble();

      case 'calc_retail_total':
        if (pos.isEmpty && !kw.containsKey('subtotal')) return null;
        final double subtotal = arg(0, 'subtotal', 0);
        final double disc = _calcDiscount(
          subtotal: subtotal,
          discountPct: arg(1, 'discount_pct', 0),
          discountAmt: arg(2, 'discount_amt', 0),
        );
        final double vatRate = arg(3, 'vat_rate', 10);
        final double includeVat = arg(4, 'price_include_vat', 0);
        final double taxable = subtotal - disc;
        if (includeVat > 0) return taxable.roundToDouble();
        return (taxable * (1.0 + vatRate / 100.0)).roundToDouble();

      case 'calc_change':
        final double cashGiven = arg(0, 'cash_given', 0);
        final double total = arg(1, 'total', 0);
        return math.max(0.0, cashGiven - total);

      case 'calc_debt':
        final double total = arg(0, 'total', 0);
        final double paid = arg(1, 'paid_amount', 0);
        return math.max(0.0, (total - paid).roundToDouble());

      case 'calc_gold_line_total':
        final double unitPrice = arg(0, 'unit_price', 0);
        final double qty = arg(1, 'qty', 1);
        final double piecework = arg(2, 'piecework', 0);
        final double d1 = arg(3, 'd1', 0);
        final double d2 = arg(4, 'd2', 0);
        final double discountPct = arg(5, 'discount_pct', 0);
        final double discountAmt = arg(6, 'discount_amt', 0);
        final bool clamp = arg(7, 'clamp_discount', 1) > 0;
        final double base = unitPrice * qty;
        final double wage = piecework + d1 + d2;
        double disc = 0;
        if (discountAmt > 0) {
          disc = clamp ? math.min(discountAmt, base) : discountAmt;
        } else if (discountPct > 0) {
          disc = (base * discountPct / 100.0).roundToDouble();
          if (clamp) disc = math.min(disc, base);
        }
        final double netBase = clamp ? math.max(0.0, base - disc) : (base - disc);
        return (netBase + wage).roundToDouble();

      case 'calc_gold_tax_reduction':
        final double preTax = arg(0, 'pre_tax', 0);
        final double taxRate = arg(1, 'tax_rate', 3);
        final double reductionPct = arg(2, 'reduction_pct', 20);
        if (preTax <= 0 || taxRate <= 0 || reductionPct <= 0) return 0.0;
        return (preTax * (taxRate / 100.0) * (reductionPct / 100.0))
            .roundToDouble();

      case 'calc_gold_order_total':
        final double subtotal = arg(0, 'subtotal', 0);
        final double disc = _calcDiscount(
          subtotal: subtotal,
          discountPct: arg(1, 'discount_pct', 0),
          discountAmt: arg(2, 'discount_amt', 0),
        );
        final double surcharge = arg(3, 'surcharge', 0);
        final double vatRate = arg(4, 'vat_rate', 0);
        final double taxRedRate = arg(5, 'tax_reduction_rate', 0);
        final double taxRedPct = arg(6, 'tax_reduction_pct', 20);
        final double preTax = math.max(0.0, subtotal - disc) + surcharge;
        final double vatAmt =
            vatRate > 0 ? (preTax * vatRate / 100.0).roundToDouble() : 0.0;
        final double taxRed = (taxRedRate > 0 && preTax > 0 && taxRedPct > 0)
            ? (preTax * (taxRedRate / 100.0) * (taxRedPct / 100.0))
                .roundToDouble()
            : 0.0;
        return math.max(0.0, (preTax + vatAmt - taxRed).roundToDouble());

      default:
        return null;
    }
  }

  static double _calcDiscount({
    required double subtotal,
    double discountPct = 0,
    double discountAmt = 0,
    double discountMax = 0,
  }) {
    double disc = 0;
    if (discountAmt > 0) {
      disc = discountAmt;
    } else if (discountPct > 0) {
      disc = (subtotal * discountPct / 100.0).roundToDouble();
      if (discountMax > 0) {
        disc = math.min(disc, discountMax);
      }
    }
    return math.min(disc, subtotal);
  }

  String _readIdent() {
    final int start = _pos;
    while (_pos < _input.length && _isIdentPart(_input[_pos])) {
      _pos++;
    }
    return _input.substring(start, _pos);
  }

  static bool _isIdentStart(String ch) {
    final int c = ch.codeUnitAt(0);
    return (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95;
  }

  static bool _isIdentPart(String ch) {
    final int c = ch.codeUnitAt(0);
    return _isIdentStart(ch) || (c >= 48 && c <= 57);
  }

  static bool _isNumChar(String ch) {
    final int c = ch.codeUnitAt(0);
    return (c >= 48 && c <= 57) || c == 46;
  }

  void _skipSpaces() {
    while (_pos < _input.length && _input[_pos].trim().isEmpty) {
      _pos++;
    }
  }

  String _peek() => _pos < _input.length ? _input[_pos] : '';
}
