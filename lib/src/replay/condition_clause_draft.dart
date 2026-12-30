/// Single visual condition row edited in the No-Code `NẾU → THÌ` builder.
class ConditionClauseDraft {
  const ConditionClauseDraft({
    required this.leftExpr,
    required this.operator,
    required this.rightValue,
  });

  final String leftExpr;
  final String operator;
  final String rightValue;

  static final RegExp _apiRefRe =
      RegExp(r'^(apiReq|api)\(([^)]+)\)(?:\.(.+))?$');
  static final RegExp _uiRefRe = RegExp(r'^ui\(([^)]+)\)$');

  ConditionClauseDraft copyWith({
    String? leftExpr,
    String? operator,
    String? rightValue,
  }) {
    return ConditionClauseDraft(
      leftExpr: leftExpr ?? this.leftExpr,
      operator: operator ?? this.operator,
      rightValue: rightValue ?? this.rightValue,
    );
  }

  /// True when [rightValue] represents a toggle/boolean (`ON`/`OFF`/`true`/`false`).
  bool get isBooleanLike {
    final String lower = rightValue.trim().toLowerCase();
    return lower == 'on' ||
        lower == 'off' ||
        lower == 'true' ||
        lower == 'false';
  }

  /// True when [isBooleanLike] and currently ON / true.
  bool get isBooleanOn {
    final String lower = rightValue.trim().toLowerCase();
    return lower == 'on' || lower == 'true';
  }

  /// Preserves `ON`/`OFF` vs `true`/`false` style when toggling in the UI.
  String toggledBooleanValue({required bool on}) {
    final String lower = rightValue.trim().toLowerCase();
    if (lower == 'true' || lower == 'false') {
      return on ? 'true' : 'false';
    }
    return on ? 'ON' : 'OFF';
  }

  /// Serializes this row back to `StepConditionEvaluator` expression syntax.
  String toExpression() {
    final String l = leftExpr.trim();
    final String r = rightValue.trim();
    return '$l $operator $r'.trim();
  }

  /// Friendly short label for the left operand (hides raw `api(...)` syntax).
  String get friendlyLeftLabel {
    final String trimmed = leftExpr.trim();
    final RegExpMatch? uiMatch = _uiRefRe.firstMatch(trimmed);
    if (uiMatch != null) {
      return 'Nút "${(uiMatch.group(1) ?? '').trim()}"';
    }
    final RegExpMatch? m = _apiRefRe.firstMatch(trimmed);
    if (m != null) {
      final String kind = m.group(1) ?? 'api';
      final String endpoint = _shortEndpoint(m.group(2) ?? '');
      final String field = (m.group(3) ?? '').trim();
      if (kind == 'apiReq') {
        return field.isEmpty
            ? 'Gửi đi $endpoint'
            : 'Gửi đi $endpoint → $field';
      }
      if (field.contains('[*]')) {
        return 'Mọi mục $endpoint → ${field.replaceAll('[*]', '')}';
      }
      return field.isEmpty ? 'API $endpoint' : 'API $endpoint → $field';
    }
    if (trimmed.startsWith('cfg.')) {
      return 'Cấu hình: ${trimmed.substring(4)}';
    }
    if (trimmed.startsWith('perm.')) {
      return 'Quyền: ${trimmed.substring(5)}';
    }
    return 'Biến "$trimmed"';
  }

  /// Converts this clause into natural, tester-friendly Vietnamese.
  String toVietnamesePhrase() {
    final String subject = friendlyLeftLabel;
    final String upperRight = rightValue.trim().toUpperCase();
    if (_uiRefRe.hasMatch(leftExpr.trim()) &&
        (upperRight == 'VISIBLE' || upperRight == 'HIDDEN') &&
        (operator == '==' || operator == '!=')) {
      final bool expectVisible =
          (upperRight == 'VISIBLE') == (operator == '==');
      return expectVisible ? '$subject đang HIỆN' : '$subject đang BỊ ẨN';
    }
    if (isBooleanLike && (operator == '==' || operator == '!=')) {
      final bool expectOn =
          operator == '==' ? isBooleanOn : !isBooleanOn;
      return '$subject đang ${expectOn ? 'BẬT' : 'TẮT'}';
    }
    final String opText = operatorLabel(operator);
    return '$subject $opText "$rightValue"';
  }

  /// Vietnamese display label for a condition operator.
  static String operatorLabel(String op) {
    return switch (op.trim().toLowerCase()) {
      '==' => 'bằng',
      '!=' => 'khác',
      'contains' => 'có chứa',
      '!contains' => 'không chứa',
      '>' => 'lớn hơn',
      '>=' => 'lớn hơn hoặc bằng',
      '<' => 'nhỏ hơn',
      '<=' => 'nhỏ hơn hoặc bằng',
      _ => op,
    };
  }

  static String _shortEndpoint(String raw) {
    final List<String> parts =
        raw.split('/').where((String s) => s.isNotEmpty).toList();
    if (parts.length <= 2) return raw;
    return '/${parts[parts.length - 2]}/${parts.last}';
  }
}
