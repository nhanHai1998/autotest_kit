/// Verification rule attached to an `assertPin` step so autotests verify
/// exact correctness rather than blindly replaying taps.
enum AssertRuleType {
  visible('visible', 'Phải hiển thị'),
  equals('equals', 'Khớp chính xác'),
  contains('contains', 'Chứa chuỗi'),
  notVisible('not_visible', 'Không hiển thị'),
  formula('formula', 'Theo công thức'),
  apiResponse('api_response', 'Phản hồi API'),
  apiPayload('api_payload', 'Dữ liệu gửi API');

  const AssertRuleType(this.value, this.labelVi);

  final String value;
  final String labelVi;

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

/// One recorded user interaction or assertion pin inside a test session.
class RecordedStepModel {
  const RecordedStepModel({
    required this.stepIndex,
    required this.timestampIso,
    required this.actionType,
    required this.route,
    this.semanticsId = '',
    this.fallbackLabel = '',
    this.textValue = '',
    this.masked = false,
    this.missingTestId = false,
    this.swipeDirection = '',
    this.tapPointPercent = '',
    this.tapLocalPercent = '',
    this.assertRule = AssertRuleType.visible,
    this.expectedValue = '',
    this.bounds,
    this.note = '',
    this.optional = false,
    this.variableName = '',
    this.timeoutMs = 0,
    this.tolerance = 0,
    this.matchIndex,
    this.swipePane = '',
    this.deviceFilter = '',
  });

  factory RecordedStepModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    int intVal(String key) {
      final Object? v = json[key];
      return v is int ? v : (v is num ? v.toInt() : 0);
    }

    bool boolVal(String key) => json[key] == true;

    double doubleVal(String key) {
      final Object? v = json[key];
      return v is num ? v.toDouble() : 0;
    }

    int? nullableIntVal(String key) {
      final Object? v = json[key];
      return v is int ? v : (v is num ? v.toInt() : null);
    }

    RecordedBoundsModel? parsedBounds;
    final Object? rawBounds = json['bounds'];
    if (rawBounds is Map<Object?, Object?>) {
      parsedBounds = RecordedBoundsModel.fromJson(
        rawBounds.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    }

    return RecordedStepModel(
      stepIndex: intVal('stepIndex'),
      timestampIso: str('timestampIso'),
      actionType: RecordedActionType.fromValue(str('actionType')),
      route: str('route'),
      semanticsId: str('semanticsId'),
      fallbackLabel: str('fallbackLabel'),
      textValue: str('textValue'),
      masked: boolVal('masked'),
      missingTestId: boolVal('missingTestId'),
      swipeDirection: str('swipeDirection'),
      tapPointPercent: str('tapPointPercent'),
      tapLocalPercent: str('tapLocalPercent'),
      assertRule: AssertRuleType.fromValue(str('assertRule')),
      expectedValue: str('expectedValue'),
      bounds: parsedBounds,
      note: str('note'),
      optional: boolVal('optional'),
      variableName: str('variableName'),
      timeoutMs: intVal('timeoutMs'),
      tolerance: doubleVal('tolerance'),
      matchIndex: nullableIntVal('matchIndex'),
      swipePane: str('swipePane'),
      deviceFilter: str('deviceFilter'),
    );
  }

  final int stepIndex;
  final String timestampIso;
  final RecordedActionType actionType;
  final String route;
  final String semanticsId;
  final String fallbackLabel;
  final String textValue;
  final bool masked;
  final bool missingTestId;
  final String swipeDirection;
  final String tapPointPercent;

  /// Tap position RELATIVE to the matched widget's own bounds (`"x%,y%"`),
  /// so replay taps the exact sub-button (e.g. `-` inside a stepper) by real
  /// pointer at the same spot, independent of screen size / layout shifts.
  final String tapLocalPercent;
  final AssertRuleType assertRule;
  final String expectedValue;
  final RecordedBoundsModel? bounds;
  final String note;
  final bool optional;
  final String variableName;
  final int timeoutMs;
  final double tolerance;
  final int? matchIndex;
  final String swipePane;
  final String deviceFilter;

  /// Whether this interaction is anchored to an explicit Semantics Key ID.
  bool get hasKey => semanticsId.trim().isNotEmpty;

  /// Whether this action type expects a widget Key (taps, keyed inputs, UI asserts, captureVar).
  /// Optional fallback taps (e.g. OS permission dialogs), API-level asserts
  /// (`apiResponse` / `apiPayload`), and Maestro-style standalone `inputText`
  /// steps (which type into the already-focused widget tapped in the previous
  /// step) do not require their own Flutter Semantics Key ID.
  bool get expectsWidgetKey {
    if (optional) return false;
    if (actionType == RecordedActionType.assertPin &&
        (assertRule == AssertRuleType.apiResponse ||
            assertRule == AssertRuleType.apiPayload)) {
      return false;
    }
    if (actionType == RecordedActionType.input &&
        !hasKey &&
        !missingTestId &&
        fallbackLabel.trim().isEmpty &&
        tapPointPercent.trim().isEmpty) {
      return false;
    }
    return actionType == RecordedActionType.tap ||
        actionType == RecordedActionType.input ||
        actionType == RecordedActionType.assertPin ||
        actionType == RecordedActionType.captureVar;
  }

  /// Plain-Vietnamese human-readable description so non-technical Testers
  /// immediately understand what action was performed (even when anchored by
  /// a technical Semantics Key ID).
  String get humanAction {
    final String visibleName = fallbackLabel.trim().isNotEmpty
        ? fallbackLabel.trim()
        : (actionType != RecordedActionType.input && textValue.trim().isNotEmpty
            ? textValue.trim()
            : _humanizeKeyId(semanticsId));

    switch (actionType) {
      case RecordedActionType.tap:
        if (visibleName.isNotEmpty) {
          return 'Chạm "$visibleName"';
        }
        return tapPointPercent.isNotEmpty
            ? 'Chạm vào vị trí ($tapPointPercent)'
            : 'Chạm trên màn hình $route';
      case RecordedActionType.swipe:
        final String dirVi = switch (swipeDirection.toUpperCase()) {
          'UP' => 'lên',
          'DOWN' => 'xuống',
          'LEFT' => 'sang trái',
          'RIGHT' => 'sang phải',
          _ => 'lên',
        };
        return 'Vuốt $dirVi trên màn $route';
      case RecordedActionType.input:
        final String display = masked ? 'mật khẩu (***)' : '"$textValue"';
        return visibleName.isNotEmpty
            ? 'Nhập $display vào ô "$visibleName"'
            : 'Nhập $display vào ô đang chọn';
      case RecordedActionType.dismissKeyboard:
        return 'Ẩn bàn phím (chạm vùng trống)';
      case RecordedActionType.dismissOverlay:
        return 'Đóng hộp thoại / popup (chạm nền mờ)';
      case RecordedActionType.assertPin:
        final String exp =
            expectedValue.isNotEmpty ? expectedValue : textValue;
        final String subject = visibleName.isNotEmpty ? '"$visibleName"' : 'mục trên màn';
        return 'Kiểm tra $subject (${assertRule.labelVi}${exp.isNotEmpty ? ': "$exp"' : ''})';
      case RecordedActionType.captureVar:
        final String vName = variableName.isNotEmpty ? variableName : 'var';
        return 'Chụp giá trị "$vName" từ ${visibleName.isNotEmpty ? '"$visibleName"' : semanticsId}';
      case RecordedActionType.routeChange:
        return 'Chuyển sang màn hình $route';
      case RecordedActionType.bugMark:
        return 'Đánh dấu lỗi: ${note.isNotEmpty ? note : route}';
    }
  }

  /// Technical line showing exact Key ID (or missing-key warning) + route.
  String get technicalSubtitle {
    if (hasKey) {
      return 'Key: $semanticsId · $route';
    }
    if (expectsWidgetKey) {
      return fallbackLabel.trim().isNotEmpty
          ? 'Không có Key (bám theo chữ) · $route'
          : 'Không có Key (bám theo vị trí ${tapPointPercent.isNotEmpty ? tapPointPercent : 'tọa độ'}) · $route';
    }
    return route;
  }

  static String _humanizeKeyId(String rawId) {
    final String clean = rawId.trim();
    if (clean.isEmpty) return '';
    final List<String> tokens = clean
        .split(RegExp(r'[._/\-]+'))
        .where((String t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return clean;
    final List<String> tail =
        tokens.length > 3 ? tokens.sublist(tokens.length - 3) : tokens;
    return tail.join(' ');
  }

  /// Human-readable one-line summary for session review & Jira steps.
  String describe() {
    final String target = semanticsId.isNotEmpty
        ? 'id="$semanticsId"'
        : (fallbackLabel.isNotEmpty
            ? '"$fallbackLabel"'
            : (tapPointPercent.isNotEmpty
                ? 'point($tapPointPercent)'
                : 'screen($route)'));
    switch (actionType) {
      case RecordedActionType.tap:
        return 'Chạm $target${missingTestId ? ' [thiếu ID]' : ''}';
      case RecordedActionType.swipe:
        return 'Vuốt ${swipeDirection.isNotEmpty ? swipeDirection : 'UP'} trên $route';
      case RecordedActionType.input:
        final String display = masked ? '***' : textValue;
        return 'Nhập "$display" vào $target';
      case RecordedActionType.dismissKeyboard:
        return 'Ẩn bàn phím (chạm vùng trống${tapPointPercent.isNotEmpty ? ' $tapPointPercent' : ''})';
      case RecordedActionType.dismissOverlay:
        return 'Đóng hộp thoại / popup (chạm ngoài${tapPointPercent.isNotEmpty ? ' $tapPointPercent' : ''})';
      case RecordedActionType.assertPin:
        final String exp =
            expectedValue.isNotEmpty ? expectedValue : textValue;
        return 'Kiểm tra [${assertRule.labelVi}] $target${exp.isNotEmpty ? ' = "$exp"' : ''}';
      case RecordedActionType.captureVar:
        return 'Lưu biến $variableName từ $target';
      case RecordedActionType.routeChange:
        return 'Chuyển màn hình -> $route';
      case RecordedActionType.bugMark:
        return 'Đánh dấu lỗi: ${note.isNotEmpty ? note : route}';
    }
  }

  RecordedStepModel copyWith({
    int? stepIndex,
    String? timestampIso,
    RecordedActionType? actionType,
    String? route,
    String? semanticsId,
    String? fallbackLabel,
    String? textValue,
    bool? masked,
    bool? missingTestId,
    String? swipeDirection,
    String? tapPointPercent,
    String? tapLocalPercent,
    AssertRuleType? assertRule,
    String? expectedValue,
    RecordedBoundsModel? bounds,
    String? note,
    bool? optional,
    String? variableName,
    int? timeoutMs,
    double? tolerance,
    int? matchIndex,
    String? swipePane,
    String? deviceFilter,
  }) {
    return RecordedStepModel(
      stepIndex: stepIndex ?? this.stepIndex,
      timestampIso: timestampIso ?? this.timestampIso,
      actionType: actionType ?? this.actionType,
      route: route ?? this.route,
      semanticsId: semanticsId ?? this.semanticsId,
      fallbackLabel: fallbackLabel ?? this.fallbackLabel,
      textValue: textValue ?? this.textValue,
      masked: masked ?? this.masked,
      missingTestId: missingTestId ?? this.missingTestId,
      swipeDirection: swipeDirection ?? this.swipeDirection,
      tapPointPercent: tapPointPercent ?? this.tapPointPercent,
      tapLocalPercent: tapLocalPercent ?? this.tapLocalPercent,
      assertRule: assertRule ?? this.assertRule,
      expectedValue: expectedValue ?? this.expectedValue,
      bounds: bounds ?? this.bounds,
      note: note ?? this.note,
      optional: optional ?? this.optional,
      variableName: variableName ?? this.variableName,
      timeoutMs: timeoutMs ?? this.timeoutMs,
      tolerance: tolerance ?? this.tolerance,
      matchIndex: matchIndex ?? this.matchIndex,
      swipePane: swipePane ?? this.swipePane,
      deviceFilter: deviceFilter ?? this.deviceFilter,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'stepIndex': stepIndex,
        'timestampIso': timestampIso,
        'actionType': actionType.value,
        'route': route,
        'semanticsId': semanticsId,
        'fallbackLabel': fallbackLabel,
        'textValue': textValue,
        'masked': masked,
        'missingTestId': missingTestId,
        'swipeDirection': swipeDirection,
        if (tapPointPercent.isNotEmpty) 'tapPointPercent': tapPointPercent,
        if (tapLocalPercent.isNotEmpty) 'tapLocalPercent': tapLocalPercent,
        if (actionType == RecordedActionType.assertPin) ...<String, Object?>{
          'assertRule': assertRule.value,
          'expectedValue': expectedValue,
          if (tolerance != 0) 'tolerance': tolerance,
        },
        if (optional) 'optional': true,
        if (variableName.isNotEmpty) 'variableName': variableName,
        if (timeoutMs > 0) 'timeoutMs': timeoutMs,
        if (matchIndex != null) 'matchIndex': matchIndex,
        if (swipePane.isNotEmpty) 'swipePane': swipePane,
        if (deviceFilter.isNotEmpty) 'deviceFilter': deviceFilter,
        if (bounds != null) 'bounds': bounds!.toJson(),
        'note': note,
      };
}
