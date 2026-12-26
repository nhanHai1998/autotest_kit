part 'recorded_step_types.dart';
part 'recorded_step_model_describe.dart';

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
    this.swipePath = '',
    this.promptBeforeInput = false,
    this.whenCondition = '',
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
      swipePath: str('swipePath'),
      promptBeforeInput: boolVal('promptBeforeInput'),
      whenCondition: str('whenCondition'),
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

  /// Exact finger path of a recorded swipe in screen percent, format
  /// `"x1%,y1%>x2%,y2%@durationMs"`, so replay swipes at the SAME spot, the
  /// SAME distance and the SAME speed as the tester (not screen center).
  final String swipePath;

  /// When true, in-app replay pauses right before this input step so QA can
  /// enter a fresh OTP, new password, or dynamic value instead of retyping
  /// the stale recorded text.
  final bool promptBeforeInput;

  /// Optional cross-screen / API-backed conditional guard (e.g.
  /// `cfg_vat == ON` or `api(/config).data.vatEnabled == true`).
  /// When non-empty and not satisfied at replay time, this step is skipped.
  final String whenCondition;

  /// True when this step requires QA input at replay time (via switch or
  /// `${PROMPT}` / `${OTP}` / `${NEW_PASSWORD}` placeholder).
  bool get requiresManualInput =>
      promptBeforeInput ||
      textValue.contains(r'${PROMPT}') ||
      textValue.contains(r'${OTP}') ||
      textValue.contains(r'${NEW_PASSWORD}');

  /// Heuristic hint for Case Studio: true when the target looks like an OTP,
  /// captcha, or change-password input that usually changes on every run.
  static bool looksLikeDynamicInput({
    required String semanticsId,
    required String label,
  }) {
    final String hay = '${semanticsId.toLowerCase()} ${label.toLowerCase()}';
    return hay.contains('otp') ||
        hay.contains('captcha') ||
        hay.contains('verify') ||
        hay.contains('xác thực') ||
        hay.contains('new_pass') ||
        hay.contains('mật khẩu mới') ||
        hay.contains('confirm_pass') ||
        hay.contains('đổi mật khẩu');
  }

  /// Whether this interaction is anchored to an explicit Semantics Key ID.
  bool get hasKey => semanticsId.trim().isNotEmpty;

  /// Whether this action type expects a widget Key (taps, keyed inputs, UI asserts, captureVar).
  bool get expectsWidgetKey => _stepExpectsWidgetKey(this);

  /// Plain-Vietnamese human-readable description so non-technical Testers
  /// immediately understand what action was performed (even when anchored by
  /// a technical Semantics Key ID).
  String get humanAction => _stepHumanAction(this);

  /// Technical line showing exact Key ID (or missing-key warning) + route.
  String get technicalSubtitle => _stepTechnicalSubtitle(this);

  /// Human-readable one-line summary for session review & Jira steps.
  String describe() => _stepDescribe(this);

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
    String? swipePath,
    bool? promptBeforeInput,
    String? whenCondition,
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
      swipePath: swipePath ?? this.swipePath,
      promptBeforeInput: promptBeforeInput ?? this.promptBeforeInput,
      whenCondition: whenCondition ?? this.whenCondition,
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
        if (swipePath.isNotEmpty) 'swipePath': swipePath,
        if (promptBeforeInput) 'promptBeforeInput': true,
        if (whenCondition.isNotEmpty) 'whenCondition': whenCondition,
        if (bounds != null) 'bounds': bounds!.toJson(),
        'note': note,
      };
}
