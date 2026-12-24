import 'package:autotest_kit/src/models/models_src.dart';
import 'visual_key_item.dart';

/// Mirrors how the app GENERATES Semantics Keys at runtime (Easy POS:
/// `AutoTestKeyHelper.resolveId`) so a Key typed in "Bổ sung Key" is exactly the
/// Key the widget will later carry, and recorded journeys keep working.
///
/// ```
/// <màn>_<loại>_<tên>            e.g. account_pagebuilder_btn_common_action_save
/// <màn>_<loại>_<tên>_<mã dòng>  e.g. sale_order_tap_select_product_sp01
/// ```
///
/// Apps can plug their own resolvers ([nameResolver], [screenResolver]) so the
/// suggestion uses the same Locale-key lookup / route normalisation as the app.
class KeyNamingRule {
  const KeyNamingRule._();

  /// Widget kinds -> short code used in the Key, with a plain description.
  static const Map<String, String> kinds = <String, String>{
    'inp': 'Ô nhập',
    'btn': 'Nút bấm',
    'tap': 'Vùng chạm / dòng list',
    'qty': 'Tăng / giảm số lượng',
    'res': 'Giá trị kết quả',
    'sw': 'Công tắc',
    'nav': 'Dòng điều hướng',
    'act': 'Nút trên thanh tiêu đề',
    'txt': 'Chữ hiển thị',
  };

  /// Human readable rule shown in the "Bổ sung Key" dialog and docs.
  static const String ruleText =
      'Key = <màn>_<loại>_<tên>   (thêm _<mã dòng> nếu là phần tử trong list)\n'
      '• màn: route bỏ "/" hoặc "/~", chữ thường, ký tự lạ → _  '
      '(/~SALE/ORDER ⇒ sale_order, route "/" ⇒ root). Trong popup: '
      'sheet_<tên> / dialog_<tên> / tab_<tên>\n'
      '• loại (theo widget): inp = ô nhập · btn = nút (BaseButton) · '
      'tap = vùng chạm / dòng list (BaseTap) · qty = tăng/giảm SL · '
      'res = giá trị kết quả · sw = công tắc · nav = dòng điều hướng · '
      'act = nút trên thanh tiêu đề · txt = chữ\n'
      '• tên: ƯU TIÊN khoá LocaleKeys của đúng chữ đó (chữ "Lưu" ⇒ '
      'common_action_save); không có thì bỏ dấu, ký tự lạ → _; icon .svg ⇒ tên file\n'
      '• mã dòng: mã SP / mã đơn / số thứ tự của dòng (AutoTestItemScope)\n'
      'Ví dụ: account_pagebuilder_btn_common_action_save\n'
      'Đặt đúng quy tắc thì các bước đã ghi tự khớp, không phải ghi lại hành trình.';

  /// Optional app hook: visible text -> name part (e.g. LocaleKeys reverse
  /// lookup). Defaults to a diacritic-free slug.
  static String Function(String label)? nameResolver;

  /// Optional app hook: route -> screen part. Defaults to [screenFor].
  static String Function(String route)? screenResolver;

  static final RegExp _valid = RegExp(r'^[a-z0-9]+(_[a-z0-9]+)*$');
  static final RegExp _keyShape = RegExp(
    r'^(.+?)_(inp|btn|tap|qty|res|sw|nav|act|txt)_',
  );

  /// Whether [key] follows the lowercase `a_b_c` shape.
  static bool isValid(String key) => _valid.hasMatch(key.trim());

  /// Lower-case, diacritic-free, `_`-separated (same as the app's slugify).
  static String slug(String raw) => VisualKeyItem.foldVietnamese(raw)
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  /// `/~SALE/ORDER` -> `sale_order`, `/` or empty -> `root`.
  static String screenFor(String route) {
    final String r = route.trim();
    if (r.isEmpty || r == '/') return 'root';
    final String cleaned = r.startsWith('/~')
        ? r.substring(2)
        : (r.startsWith('/') ? r.substring(1) : r);
    final String s = slug(cleaned);
    return s.isEmpty ? 'root' : s;
  }

  /// Name part for a visible [label] (LocaleKeys if the app plugs a resolver).
  static String nameFor(String label) {
    final String t = label.trim();
    if (t.isEmpty) return 'unknown';
    final String resolved = (nameResolver != null ? nameResolver!(t) : slug(t));
    return resolved.isEmpty ? 'unknown' : resolved;
  }

  /// Best default kind for a recorded action (the real kind depends on the
  /// widget class, so the dialog lets the tester change it).
  static String kindOf(RecordedActionType type) => switch (type) {
        RecordedActionType.input => 'inp',
        RecordedActionType.tap => 'tap',
        RecordedActionType.captureVar => 'res',
        _ => 'txt',
      };

  /// Learns the real screen prefix of each route from steps that ALREADY have
  /// a Key (e.g. route `/account` -> `account_pagebuilder`).
  static Map<String, String> inferScreens(Iterable<RecordedStepModel> steps) {
    final Map<String, String> out = <String, String>{};
    for (final RecordedStepModel s in steps) {
      if (!s.hasKey || s.route.isEmpty || out.containsKey(s.route)) continue;
      final RegExpMatch? m = _keyShape.firstMatch(s.semanticsId);
      if (m == null) continue;
      final String screen = m.group(1)!;
      if (screen.startsWith('sheet_') ||
          screen.startsWith('dialog_') ||
          screen.startsWith('tab_')) {
        continue;
      }
      out[s.route] = screen;
    }
    return out;
  }

  /// Suggested Key for a recorded [step] that lacks one.
  static String suggestForStep(
    RecordedStepModel step, {
    Map<String, String> screens = const <String, String>{},
    String? kind,
    String itemCode = '',
  }) =>
      suggest(
        route: step.route,
        screen: screens[step.route] ?? '',
        kind: kind ?? kindOf(step.actionType),
        label: step.fallbackLabel.isNotEmpty
            ? step.fallbackLabel
            : step.textValue,
        itemCode: itemCode,
      );

  static String suggest({
    required String route,
    required String kind,
    required String label,
    String screen = '',
    String itemCode = '',
  }) {
    final String head = screen.isNotEmpty
        ? screen
        : (screenResolver != null ? screenResolver!(route) : screenFor(route));
    final String item = itemCode.trim().isEmpty ? '' : '_${slug(itemCode)}';
    return '${head}_${kind}_${nameFor(label)}$item';
  }
}
