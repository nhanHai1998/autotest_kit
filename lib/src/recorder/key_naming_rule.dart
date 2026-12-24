import 'package:autotest_kit/src/models/models_src.dart';
import 'visual_key_item.dart';

/// Single source of truth for how a Semantics Key is generated from a screen
/// (route), a kind of widget and its visible label.
///
/// Dev wraps the widget with a Key following this rule; Tester fills the same
/// Key into recorded steps ("Bổ sung Key"). Both sides use the same rule, so
/// recorded journeys keep working and never have to be recorded again.
class KeyNamingRule {
  const KeyNamingRule._();

  /// Human readable rule shown in the "Bổ sung Key" dialog and docs.
  static const String ruleText =
      'Key = <màn>_<loại>_<tên>  (chữ thường, không dấu, nối bằng dấu _)\n'
      '• màn: tên route bỏ dấu "/"  →  /order ⇒ order\n'
      '• loại: tap = nút / vùng bấm · input = ô nhập · text = chữ hiển thị\n'
      '• tên: nhãn trên nút, bỏ dấu tiếng Việt, tối đa 32 ký tự  →  '
      '"Thêm món" ⇒ them_mon\n'
      'Ví dụ: màn /order, nút "Thêm món" ⇒ order_tap_them_mon\n'
      'Đặt đúng quy tắc thì các bước đã ghi tự khớp, không phải ghi lại hành trình.';

  static final RegExp _valid = RegExp(r'^[a-z0-9]+(_[a-z0-9]+)*$');

  /// Whether [key] follows the lowercase `a_b_c` shape.
  static bool isValid(String key) => _valid.hasMatch(key.trim());

  static String kindOf(RecordedActionType type) => switch (type) {
        RecordedActionType.input => 'input',
        RecordedActionType.tap => 'tap',
        _ => 'text',
      };

  /// Suggested Key for a recorded [step] that lacks one.
  static String suggestForStep(RecordedStepModel step) => suggest(
        route: step.route,
        kind: kindOf(step.actionType),
        label: step.fallbackLabel.isNotEmpty
            ? step.fallbackLabel
            : step.textValue,
      );

  static String suggest({
    required String route,
    required String kind,
    required String label,
  }) {
    final String head = VisualKeyItem.slugify(route);
    final String tail = VisualKeyItem.slugify(label);
    return '${head.isEmpty ? 'screen' : head}_${kind}_'
        '${tail.isEmpty ? 'item' : tail}';
  }
}
