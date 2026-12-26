import 'package:flutter/rendering.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'key_naming_rule.dart';

/// Visual element captured from Flutter's live [SemanticsOwner] tree for
/// on-screen Key X-Ray inspection.
class VisualKeyItem {
  const VisualKeyItem({
    required this.rect,
    required this.identifier,
    required this.label,
    required this.value,
    required this.isInteractive,
    required this.isTextField,
    this.isDynamicValue = false,
    this.toggleState,
    this.semanticsOwner,
    this.tapActionNodeId,
  });

  /// Logical-pixel bounding box matching Flutter's root [Stack] coordinates.
  final Rect rect;
  final String identifier;
  final String label;
  final String value;
  final bool isInteractive;
  final bool isTextField;

  /// Non-null for Switch / Checkbox / Radio / Toggle controls: `true` = ON/checked,
  /// `false` = OFF/unchecked. `null` for non-toggle widgets.
  final bool? toggleState;

  /// True when the node displays dynamic numeric, currency, or date/time output
  /// (e.g. `125.000đ`, `3`, `18/12/2026`) that should carry an explicit result
  /// key for assertion & regression verification.
  final bool isDynamicValue;

  /// Live [SemanticsOwner] owning this node (used by on-device replay to
  /// invoke [SemanticsAction.tap] directly with zero coordinate/overlay miss).
  final SemanticsOwner? semanticsOwner;

  /// [SemanticsNode.id] of this node (or its tappable child/parent) that
  /// handles [SemanticsAction.tap].
  final int? tapActionNodeId;

  bool get hasKey => identifier.isNotEmpty;

  static final RegExp _dynamicKeyPattern = RegExp(
    r'(_\d{1,2}_\d{2}\b|_\d+_(phut|gio|giay|ngay|min|sec|hr)\b|_\d{1,2}_\d{1,2}_20\d{2}\b|_\d{4,}d\b)',
    caseSensitive: false,
  );

  /// True when [identifier] itself embeds a volatile timestamp/duration/amount
  /// (e.g. `..._2_phut`, `..._17_49`, `..._25_12_2026`) that will break replay.
  bool get hasDynamicKey =>
      identifier.isNotEmpty && _dynamicKeyPattern.hasMatch(identifier);

  String get displayText {
    if (label.isNotEmpty) return label;
    if (value.isNotEmpty) return value;
    return isInteractive ? '(Nút không chữ / Icon)' : '(Không có chữ)';
  }

  /// Key suggestion for Dev using the SAME rule the app uses at runtime
  /// (`<màn>_<loại>_<tên>`, see `KeyNamingRule`).
  String suggestKey(String route) {
    final String rawLabel = label.isNotEmpty ? label : value;
    if (isDynamicValue && !isInteractive && !isTextField) {
      final String lower = rawLabel.toLowerCase();
      final String tail =
          (lower.contains('đ') || lower.contains('vnd') || lower.contains('₫'))
              ? 'amount'
              : ((rawLabel.contains('/') || rawLabel.contains(':'))
                  ? 'datetime'
                  : 'value');
      return KeyNamingRule.suggest(route: route, kind: 'res', label: tail);
    }
    final String kind = isTextField ? 'inp' : (isInteractive ? 'tap' : 'txt');
    final String fallback =
        isTextField ? 'field' : (isInteractive ? 'button' : 'label');
    return KeyNamingRule.suggest(
      route: route,
      kind: kind,
      label: rawLabel.trim().isEmpty ? fallback : rawLabel,
    );
  }

  /// Public helper to turn any label/route into a Key-friendly slug.
  static String slugify(String raw) => _slugify(raw);

  static String _slugify(String raw) {
    final String folded = _foldVietnamese(raw).toLowerCase();
    final String cleaned = folded
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.length > 32) {
      return cleaned.substring(0, 32).replaceAll(RegExp(r'_+$'), '');
    }
    return cleaned;
  }

  /// Public: strip Vietnamese diacritics (`Thêm món` -> `Them mon`).
  static String foldVietnamese(String input) => _foldVietnamese(input);

  static String _foldVietnamese(String input) {
    const Map<String, String> map = <String, String>{
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final StringBuffer out = StringBuffer();
    for (final int rune in input.toLowerCase().runes) {
      final String ch = String.fromCharCode(rune);
      out.write(map[ch] ?? ch);
    }
    return out.toString();
  }
}

/// Result of hit-testing the live Flutter [SemanticsNode] tree at a tap point.
class SemanticsHitResult {
  const SemanticsHitResult({
    required this.identifier,
    required this.label,
    required this.value,
    required this.bounds,
    required this.area,
    this.isRouteContainer = false,
    this.isInteractive = false,
    this.isTextField = false,
    this.toggleState,
    this.routeScopeId = 0,
    this.zOrder = 0,
  });

  final String identifier;
  final String label;
  final String value;
  final RecordedBoundsModel bounds;
  final double area;

  /// True when this node is a full-screen route/dialog/modal-barrier wrapper
  /// (e.g. `"Hộp thoại"`, `"Dialog"`, `"Dismiss"`, `"Đóng"`) with no explicit ID.
  final bool isRouteContainer;

  /// True when this node accepts tap/longPress/text input or is flagged as a
  /// button/link.
  final bool isInteractive;

  /// True when this node represents an editable text field (`isTextField` or
  /// `SemanticsAction.setText`).
  final bool isTextField;

  /// Non-null for Switch / Checkbox / Radio / Toggle controls (`true` = ON,
  /// `false` = OFF).
  final bool? toggleState;

  /// Monotonic route/overlay scope counter (higher = closer to top of stack,
  /// e.g. active BottomSheet / Dialog / Dropdown over background page).
  final int routeScopeId;

  /// Tree traversal paint order (higher = painted on top).
  final int zOrder;
}
