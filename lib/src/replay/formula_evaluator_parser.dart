part of 'formula_evaluator.dart';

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

    return _evalFormulaBuiltin(fnName.toLowerCase(), posArgs, kwArgs);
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
