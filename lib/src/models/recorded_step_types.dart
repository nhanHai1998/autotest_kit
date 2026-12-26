part of 'recorded_step_model.dart';

/// Verification rule attached to an `assertPin` step so autotests verify
/// exact correctness rather than blindly replaying taps.
enum AssertRuleType {
  visible('visible', 'Phải hiển thị'),
  equals('equals', 'Khớp chính xác'),
  notEquals('not_equals', 'Khác giá trị'),
  contains('contains', 'Chứa chuỗi'),
  notEmpty('not_empty', 'Không được rỗng'),
  isEmpty('is_empty', 'Phải rỗng'),
  greaterThan('gt', 'Lớn hơn (>)'),
  greaterOrEqual('gte', 'Lớn hơn/bằng (>=)'),
  lessThan('lt', 'Nhỏ hơn (<)'),
  lessOrEqual('lte', 'Nhỏ hơn/bằng (<=)'),
  between('between', 'Trong khoảng'),
  lengthBetween('length_between', 'Độ dài ký tự'),
  matchesRegex('regex', 'Đúng định dạng'),
  notVisible('not_visible', 'Không hiển thị'),
  formula('formula', 'Theo công thức'),
  apiResponse('api_response', 'Phản hồi API'),
  apiPayload('api_payload', 'Dữ liệu gửi API'),
  toast('toast', 'Thông báo Toast');

  const AssertRuleType(this.value, this.labelVi);

  final String value;
  final String labelVi;

  /// True for rules evaluated against a UI widget/field (excludes API & Toast rules).
  bool get isUiRule =>
      this != AssertRuleType.apiResponse &&
      this != AssertRuleType.apiPayload &&
      this != AssertRuleType.toast;

  /// True when the rule requires an expected value / threshold / pattern input.
  bool get needsExpectedInput =>
      this != AssertRuleType.visible &&
      this != AssertRuleType.notVisible &&
      this != AssertRuleType.notEmpty &&
      this != AssertRuleType.isEmpty;

  /// True for numeric comparison rules (`>`, `>=`, `<`, `<=`, `between`).
  bool get isNumericRule =>
      this == AssertRuleType.greaterThan ||
      this == AssertRuleType.greaterOrEqual ||
      this == AssertRuleType.lessThan ||
      this == AssertRuleType.lessOrEqual ||
      this == AssertRuleType.between;

  static AssertRuleType fromValue(String raw) {
    for (final AssertRuleType item in values) {
      if (item.value == raw) return item;
    }
    return AssertRuleType.visible;
  }
}

/// Supported user interaction types captured by [AutoTestActionRecorder].
enum RecordedActionType {
  tap('tap'),
  swipe('swipe'),
  input('input'),
  dismissKeyboard('dismiss_keyboard'),
  dismissOverlay('dismiss_overlay'),
  assertPin('assert_pin'),
  captureVar('capture_var'),
  routeChange('route_change'),
  bugMark('bug_mark');

  const RecordedActionType(this.value);

  final String value;

  static RecordedActionType fromValue(String raw) {
    for (final RecordedActionType item in values) {
      if (item.value == raw) return item;
    }
    return RecordedActionType.tap;
  }
}

/// Immutable screen bounds (in logical pixels) for a recorded node.
class RecordedBoundsModel {
  const RecordedBoundsModel({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  factory RecordedBoundsModel.fromJson(Map<String, Object?> json) {
    double numVal(String key) {
      final Object? v = json[key];
      return v is num ? v.toDouble() : 0;
    }

    return RecordedBoundsModel(
      left: numVal('left'),
      top: numVal('top'),
      right: numVal('right'),
      bottom: numVal('bottom'),
    );
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  Map<String, Object?> toJson() => <String, Object?>{
        'left': double.parse(left.toStringAsFixed(1)),
        'top': double.parse(top.toStringAsFixed(1)),
        'right': double.parse(right.toStringAsFixed(1)),
        'bottom': double.parse(bottom.toStringAsFixed(1)),
      };
}
