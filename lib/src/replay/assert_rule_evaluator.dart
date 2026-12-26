import 'package:autotest_kit/src/models/models_src.dart';
import 'formula_evaluator.dart';
import 'step_condition_evaluator.dart';

/// Verdict produced by [AssertRuleEvaluator.evaluate].
class AssertEvaluationResult {
  const AssertEvaluationResult({
    required this.passed,
    required this.message,
    this.actualDisplay = '',
  });

  final bool passed;
  final String message;
  final String actualDisplay;
}

/// Pure, synchronous assertion evaluator shared by:
/// 1. Live instant validation inside `AssertRuleSheet` (both standalone & recording).
/// 2. On-device replay verification inside `ReplayTargetResolver`.
class AssertRuleEvaluator {
  const AssertRuleEvaluator._();

  /// Friendly format presets accepted by [AssertRuleType.matchesRegex].
  static const Map<String, ({String label, String pattern})> formatPresets =
      <String, ({String label, String pattern})>{
    'digits': (label: 'Chỉ gồm số', pattern: r'^\d+$'),
    'integer': (label: 'Số nguyên', pattern: r'^-?\d+$'),
    'decimal': (label: 'Số thập phân / Tiền', pattern: r'^-?\d[\d.,]*$'),
    'phone': (label: 'Số điện thoại VN', pattern: r'^(0|\+84)\d{8,10}$'),
    'email': (
      label: 'Email',
      pattern: r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
    ),
    'tax_code': (label: 'Mã số thuế', pattern: r'^\d{10}(-\d{3})?$'),
  };

  static final RegExp _apiInlineRe = RegExp(
    r'api\([^)]+\)(?:\.[A-Za-z0-9_\[\].]+)?',
  );

  /// Expands `${var}` placeholders and inline `api(/endpoint).json.path`
  /// references inside [raw] so both text assertions (`equals`, `contains`) and
  /// numeric/formula assertions (Combo, BOM recipe stock) can reference live
  /// UI variables & API responses seamlessly.
  static String expandDynamicReferences({
    required String raw,
    Map<String, String> variables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
  }) {
    String out = raw;
    if (apiEntries.isNotEmpty && out.contains('api(')) {
      out = out.replaceAllMapped(_apiInlineRe, (Match m) {
        final String token = m.group(0) ?? '';
        final String? val = StepConditionEvaluator.resolveApiExpression(
          apiExpr: token,
          apiEntries: apiEntries,
        );
        return val ?? token;
      });
    }
    if (variables.isNotEmpty && out.contains(r'${')) {
      out = out.replaceAllMapped(
        RegExp(r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}'),
        (Match m) {
          final String name = (m.group(1) ?? '').trim();
          final String? exact = variables[name];
          if (exact != null) return exact;
          for (final MapEntry<String, String> e in variables.entries) {
            if (e.key.toLowerCase() == name.toLowerCase()) return e.value;
          }
          return m.group(0) ?? '';
        },
      );
    }
    return out;
  }

  /// Evaluates [rule] against [actualText] and [expectedValue].
  static AssertEvaluationResult evaluate({
    required AssertRuleType rule,
    required String actualText,
    required String expectedValue,
    String targetDisplay = '',
    double tolerance = 0,
    Map<String, String> variables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
    bool elementFound = true,
  }) {
    final String subject = targetDisplay.trim().isNotEmpty
        ? '"${targetDisplay.trim()}"'
        : 'mục này';
    final String actual = actualText.trim();
    final String expected = expandDynamicReferences(
      raw: expectedValue.trim(),
      variables: variables,
      apiEntries: apiEntries,
    ).trim();

    switch (rule) {
      case AssertRuleType.notVisible:
        return elementFound
            ? AssertEvaluationResult(
                passed: false,
                message:
                    'Kiểm tra thất bại: $subject đáng lẽ phải ẩn nhưng vẫn đang hiển thị',
                actualDisplay: actual,
              )
            : AssertEvaluationResult(
                passed: true,
                message: 'Đạt: $subject đang ẩn đúng như kỳ vọng',
              );

      case AssertRuleType.visible:
        return elementFound
            ? AssertEvaluationResult(
                passed: true,
                message: 'Đạt: $subject đang hiển thị trên màn hình',
                actualDisplay: actual,
              )
            : AssertEvaluationResult(
                passed: false,
                message:
                    'Kiểm tra thất bại: Không thấy $subject trên màn hình',
              );

      case AssertRuleType.apiResponse:
      case AssertRuleType.apiPayload:
        return const AssertEvaluationResult(
          passed: true,
          message: 'Kiểm tra theo API',
        );

      case AssertRuleType.toast:
        if (expected.isEmpty) {
          return AssertEvaluationResult(
            passed: actual.isNotEmpty,
            message: actual.isNotEmpty
                ? 'Đạt: Có thông báo Toast "$actual"'
                : 'Chưa ghi nhận thông báo Toast nào',
            actualDisplay: actual,
          );
        }
        final bool ok = actual.toLowerCase().contains(expected.toLowerCase());
        return AssertEvaluationResult(
          passed: ok,
          message: ok
              ? 'Đạt: Toast chứa "$expected"'
              : 'Toast không khớp "$expected" (thực tế: "$actual")',
          actualDisplay: actual,
        );

      case AssertRuleType.equals:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject để so khớp chính xác',
          );
        }
        if (expected.isNotEmpty && actual != expected) {
          return AssertEvaluationResult(
            passed: false,
            message:
                'Sai giá trị: mong đợi "$expected" nhưng thực tế là "$actual"',
            actualDisplay: actual,
          );
        }
        return AssertEvaluationResult(
          passed: true,
          message: 'Đạt: Khớp chính xác "$actual"',
          actualDisplay: actual,
        );

      case AssertRuleType.notEquals:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject để kiểm tra khác giá trị',
          );
        }
        if (expected.isEmpty) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Chưa nhập giá trị cần loại trừ',
            actualDisplay: actual,
          );
        }
        if (actual == expected) {
          return AssertEvaluationResult(
            passed: false,
            message:
                'Giá trị không được bằng "$expected" nhưng thực tế đang là "$actual"',
            actualDisplay: actual,
          );
        }
        return AssertEvaluationResult(
          passed: true,
          message: 'Đạt: "$actual" khác "$expected"',
          actualDisplay: actual,
        );

      case AssertRuleType.contains:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject',
          );
        }
        if (expected.isNotEmpty && !actual.contains(expected)) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không chứa "$expected" (thực tế: "$actual")',
            actualDisplay: actual,
          );
        }
        return AssertEvaluationResult(
          passed: true,
          message: 'Đạt: Chứa "$expected"',
          actualDisplay: actual,
        );

      case AssertRuleType.notEmpty:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject để kiểm tra không rỗng',
          );
        }
        if (actual.isEmpty) {
          return const AssertEvaluationResult(
            passed: false,
            message: 'Ô đang rỗng (yêu cầu không được rỗng)',
            actualDisplay: '',
          );
        }
        return AssertEvaluationResult(
          passed: true,
          message: 'Đạt: Có dữ liệu ("$actual")',
          actualDisplay: actual,
        );

      case AssertRuleType.isEmpty:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject để kiểm tra rỗng',
          );
        }
        if (actual.isNotEmpty) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Yêu cầu phải rỗng nhưng thực tế là "$actual"',
            actualDisplay: actual,
          );
        }
        return const AssertEvaluationResult(
          passed: true,
          message: 'Đạt: Ô đang rỗng',
          actualDisplay: '',
        );

      case AssertRuleType.greaterThan:
      case AssertRuleType.greaterOrEqual:
      case AssertRuleType.lessThan:
      case AssertRuleType.lessOrEqual:
        return _evaluateNumericCompare(
          rule: rule,
          elementFound: elementFound,
          subject: subject,
          actual: actual,
          expected: expected,
          variables: variables,
        );

      case AssertRuleType.between:
        return _evaluateBetween(
          elementFound: elementFound,
          subject: subject,
          actual: actual,
          expected: expected,
          variables: variables,
        );

      case AssertRuleType.lengthBetween:
        return _evaluateLength(
          elementFound: elementFound,
          subject: subject,
          actual: actual,
          expected: expected,
        );

      case AssertRuleType.matchesRegex:
        return _evaluateRegex(
          elementFound: elementFound,
          subject: subject,
          actual: actual,
          expected: expected,
        );

      case AssertRuleType.formula:
        if (!elementFound) {
          return AssertEvaluationResult(
            passed: false,
            message: 'Không thấy $subject để kiểm tra công thức',
          );
        }
        final double? actualNum = FormulaEvaluator.extractNumber(actual);
        final double? expectedNum = FormulaEvaluator.evaluate(
          expression: expected,
          variables: variables,
        );
        if (actualNum != null && expectedNum != null) {
          final double diff = (actualNum - expectedNum).abs();
          if (diff <= tolerance.abs() + 1e-9) {
            return AssertEvaluationResult(
              passed: true,
              message:
                  'Đạt: $expected = ${_fmt(expectedNum)} (thực tế: ${_fmt(actualNum)})',
              actualDisplay: actual,
            );
          }
          return AssertEvaluationResult(
            passed: false,
            message:
                'Sai công thức "$expected": mong đợi ${_fmt(expectedNum)} (±$tolerance) nhưng thực tế là "$actual" (${_fmt(actualNum)})',
            actualDisplay: actual,
          );
        }
        final String? varExact = variables[expected];
        if (varExact != null && actual == varExact) {
          return AssertEvaluationResult(
            passed: true,
            message: 'Đạt: Khớp biến "$expected" = "$actual"',
            actualDisplay: actual,
          );
        }
        return AssertEvaluationResult(
          passed: false,
          message: 'Sai kết quả "$expected": thực tế là "$actual"',
          actualDisplay: actual,
        );
    }
  }

  static AssertEvaluationResult _evaluateNumericCompare({
    required AssertRuleType rule,
    required bool elementFound,
    required String subject,
    required String actual,
    required String expected,
    required Map<String, String> variables,
  }) {
    if (!elementFound) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không thấy $subject để so sánh chỉ số',
      );
    }
    if (expected.isEmpty) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Chưa nhập ngưỡng số để so sánh',
        actualDisplay: actual,
      );
    }
    final double? actualNum = FormulaEvaluator.extractNumber(actual);
    if (actualNum == null) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không đọc được số từ giá trị thực tế "$actual"',
        actualDisplay: actual,
      );
    }
    final double? threshold = FormulaEvaluator.evaluate(
      expression: expected,
      variables: variables,
    );
    if (threshold == null) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Ngưỡng so sánh "$expected" không phải số hợp lệ',
        actualDisplay: actual,
      );
    }
    const double eps = 1e-9;
    final bool ok = switch (rule) {
      AssertRuleType.greaterThan => actualNum > threshold + eps,
      AssertRuleType.greaterOrEqual => actualNum >= threshold - eps,
      AssertRuleType.lessThan => actualNum < threshold - eps,
      AssertRuleType.lessOrEqual => actualNum <= threshold + eps,
      _ => false,
    };
    final String op = switch (rule) {
      AssertRuleType.greaterThan => '>',
      AssertRuleType.greaterOrEqual => '>=',
      AssertRuleType.lessThan => '<',
      AssertRuleType.lessOrEqual => '<=',
      _ => '?',
    };
    return AssertEvaluationResult(
      passed: ok,
      message: ok
          ? 'Đạt: ${_fmt(actualNum)} $op ${_fmt(threshold)}'
          : 'Không đạt: thực tế ${_fmt(actualNum)} không thỏa $op ${_fmt(threshold)}',
      actualDisplay: actual,
    );
  }

  static AssertEvaluationResult _evaluateBetween({
    required bool elementFound,
    required String subject,
    required String actual,
    required String expected,
    required Map<String, String> variables,
  }) {
    if (!elementFound) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không thấy $subject để kiểm tra khoảng giá trị',
      );
    }
    final ({double? min, double? max})? range = _parseNumericRange(
      expected,
      variables: variables,
    );
    if (range == null || (range.min == null && range.max == null)) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Nhập khoảng dạng "min..max" (VD: 0..100 hoặc 1..999)',
        actualDisplay: actual,
      );
    }
    final double? actualNum = FormulaEvaluator.extractNumber(actual);
    if (actualNum == null) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không đọc được số từ giá trị thực tế "$actual"',
        actualDisplay: actual,
      );
    }
    const double eps = 1e-9;
    final bool minOk = range.min == null || actualNum >= range.min! - eps;
    final bool maxOk = range.max == null || actualNum <= range.max! + eps;
    final String rangeText =
        '[${range.min != null ? _fmt(range.min!) : '-∞'}, ${range.max != null ? _fmt(range.max!) : '+∞'}]';
    return AssertEvaluationResult(
      passed: minOk && maxOk,
      message: (minOk && maxOk)
          ? 'Đạt: ${_fmt(actualNum)} nằm trong $rangeText'
          : 'Ngoài khoảng: thực tế ${_fmt(actualNum)} không nằm trong $rangeText',
      actualDisplay: actual,
    );
  }

  static AssertEvaluationResult _evaluateLength({
    required bool elementFound,
    required String subject,
    required String actual,
    required String expected,
  }) {
    if (!elementFound) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không thấy $subject để kiểm tra độ dài',
      );
    }
    final int len = actual.length;
    final String raw = expected.trim();
    if (raw.isEmpty) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Nhập độ dài dạng "10" hoặc "3..50" (hiện $len ký tự)',
        actualDisplay: actual,
      );
    }
    final int? exact = int.tryParse(raw);
    if (exact != null) {
      final bool ok = len == exact;
      return AssertEvaluationResult(
        passed: ok,
        message: ok
            ? 'Đạt: Đúng $len ký tự'
            : 'Sai độ dài: thực tế $len ký tự (yêu cầu đúng $exact)',
        actualDisplay: actual,
      );
    }
    final ({double? min, double? max})? range = _parseNumericRange(raw);
    if (range == null || (range.min == null && range.max == null)) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Độ dài không hợp lệ "$raw" (dùng dạng "10" hoặc "3..50")',
        actualDisplay: actual,
      );
    }
    final int? minLen = range.min?.round();
    final int? maxLen = range.max?.round();
    final bool minOk = minLen == null || len >= minLen;
    final bool maxOk = maxLen == null || len <= maxLen;
    final String desc = '${minLen ?? 0}..${maxLen ?? '∞'}';
    return AssertEvaluationResult(
      passed: minOk && maxOk,
      message: (minOk && maxOk)
          ? 'Đạt: $len ký tự (trong $desc)'
          : 'Sai độ dài: thực tế $len ký tự (yêu cầu $desc)',
      actualDisplay: actual,
    );
  }

  static AssertEvaluationResult _evaluateRegex({
    required bool elementFound,
    required String subject,
    required String actual,
    required String expected,
  }) {
    if (!elementFound) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Không thấy $subject để kiểm tra định dạng',
      );
    }
    if (expected.isEmpty) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Chưa chọn mẫu định dạng hoặc nhập Regex',
        actualDisplay: actual,
      );
    }
    final ({String label, String pattern})? preset =
        formatPresets[expected.toLowerCase()];
    final String pattern = preset?.pattern ?? expected;
    final String label = preset?.label ?? expected;
    try {
      final bool ok = RegExp(pattern).hasMatch(actual);
      return AssertEvaluationResult(
        passed: ok,
        message: ok
            ? 'Đạt: "$actual" khớp định dạng $label'
            : 'Sai định dạng $label (thực tế: "$actual")',
        actualDisplay: actual,
      );
    } catch (_) {
      return AssertEvaluationResult(
        passed: false,
        message: 'Biểu thức Regex không hợp lệ: "$pattern"',
        actualDisplay: actual,
      );
    }
  }

  static ({double? min, double? max})? _parseNumericRange(
    String raw, {
    Map<String, String> variables = const <String, String>{},
  }) {
    final String s = raw.trim();
    if (s.isEmpty) return null;
    List<String> parts;
    if (s.contains('..')) {
      parts = s.split('..');
    } else if (s.contains('~')) {
      parts = s.split('~');
    } else if (s.contains(',')) {
      parts = s.split(',');
    } else if (RegExp(r'\s+-\s+').hasMatch(s)) {
      parts = s.split(RegExp(r'\s+-\s+'));
    } else {
      return null;
    }
    if (parts.length != 2) return null;
    final String left = parts[0].trim();
    final String right = parts[1].trim();
    final double? min = left.isEmpty
        ? null
        : FormulaEvaluator.evaluate(expression: left, variables: variables);
    final double? max = right.isEmpty
        ? null
        : FormulaEvaluator.evaluate(expression: right, variables: variables);
    if (left.isNotEmpty && min == null) return null;
    if (right.isNotEmpty && max == null) return null;
    return (min: min, max: max);
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}
