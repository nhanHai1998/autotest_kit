import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'draft_yaml_builder.dart';
import 'semantics_hit_tester.dart';

/// Captures QA interactions directly in RAM via Flutter's [SemanticsOwner],
/// focused [EditableTextState], route updates, and [FlutterError.onError].
class AutoTestActionRecorder {
  AutoTestActionRecorder({
    required AutoTestKitConfig config,
    required this.apiInspector,
  }) : _config = config;

  AutoTestKitConfig _config;
  final AutoTestApiInspector apiInspector;

  final ValueNotifier<bool> isRecording = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isPaused = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isAssertPinMode = ValueNotifier<bool>(false);
  final ValueNotifier<int> stepCount = ValueNotifier<int>(0);
  final ValueNotifier<RecordedStepModel?> lastRecordedStep =
      ValueNotifier<RecordedStepModel?>(null);
  final ValueNotifier<int> flutterErrorCount = ValueNotifier<int>(0);
  final ValueNotifier<int> screenSnapshotCount = ValueNotifier<int>(0);

  final List<RecordedStepModel> _steps = <RecordedStepModel>[];
  final List<RecordedStepModel> _pendingSuffixSteps = <RecordedStepModel>[];
  final List<RecordedBugModel> _bugs = <RecordedBugModel>[];
  final List<String> _flutterErrors = <String>[];
  final Map<String, ScreenSnapshotModel> _screenSnapshots =
      <String, ScreenSnapshotModel>{};

  String _draftTitle = '';
  String _draftExpected = '';
  String _draftGroupName = '';
  String _draftParentCaseCode = '';

  String _startedAtIso = '';
  String _currentRoute = '/';
  Offset? _pointerDownPos;
  int _pointerDownMs = 0;
  String _lastCommittedInputText = '';
  String _lastInputTargetId = '';
  String _lastInputTargetLabel = '';
  Timer? _inputPollTimer;
  Timer? _autoSnapshotTimer;
  FlutterExceptionHandler? _previousErrorHandler;
  FlutterExceptionHandler? _installedErrorHandler;
  bool _errorHookInstalled = false;
  SemanticsHandle? _semanticsHandle;

  void updateConfig(AutoTestKitConfig config) {
    _config = config;
  }

  bool get isEnabled => _config.enabled;

  List<RecordedStepModel> get steps =>
      List<RecordedStepModel>.unmodifiable(_steps);

  int get pendingSuffixCount => _pendingSuffixSteps.length;
  bool get isInsertRecording => _pendingSuffixSteps.isNotEmpty;
  String get draftTitle => _draftTitle;
  String get draftExpected => _draftExpected;
  String get draftGroupName => _draftGroupName;
  String get draftParentCaseCode => _draftParentCaseCode;

  List<RecordedBugModel> get bugs =>
      List<RecordedBugModel>.unmodifiable(_bugs);

  List<String> get flutterErrors =>
      List<String>.unmodifiable(_flutterErrors);

  Map<String, ScreenSnapshotModel> get screenSnapshots =>
      Map<String, ScreenSnapshotModel>.unmodifiable(_screenSnapshots);

  String get currentRoute {
    final String? provided = _config.currentRouteProvider?.call();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return _currentRoute;
  }

  void installFlutterErrorHook() {
    if (_errorHookInstalled) return;
    _errorHookInstalled = true;
    final FlutterExceptionHandler? previous = FlutterError.onError;
    _previousErrorHandler = previous;
    void handler(FlutterErrorDetails details) {
      if (!_errorHookInstalled) {
        previous?.call(details);
        return;
      }
      final String summary = details.exceptionAsString().trim();
      final String entry =
          '[${DateTime.now().toIso8601String()}] [route:$currentRoute] $summary';
      _flutterErrors.add(entry);
      final int maxErr =
          _config.maxFlutterErrors > 0 ? _config.maxFlutterErrors : 20;
      while (_flutterErrors.length > maxErr) {
        _flutterErrors.removeAt(0);
      }
      flutterErrorCount.value = _flutterErrors.length;
      previous?.call(details);
    }

    _installedErrorHandler = handler;
    FlutterError.onError = handler;
  }

  /// Restores the original [FlutterError.onError] handler if it was installed
  /// by this recorder. Safe to call multiple times.
  void uninstallFlutterErrorHook() {
    if (!_errorHookInstalled) return;
    _errorHookInstalled = false;
    if (identical(FlutterError.onError, _installedErrorHandler)) {
      FlutterError.onError = _previousErrorHandler;
    }
    _installedErrorHandler = null;
    _previousErrorHandler = null;
  }

  /// Fully tears down active recording, timers, semantics handle, error hook,
  /// and clears in-memory session buffers when [AutoTestKit] is disabled.
  void shutdown() {
    uninstallFlutterErrorHook();
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _stopInputMonitor();
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = false;
    _steps.clear();
    _pendingSuffixSteps.clear();
    _bugs.clear();
    _flutterErrors.clear();
    _screenSnapshots.clear();
    _draftTitle = '';
    _draftExpected = '';
    _draftGroupName = '';
    _draftParentCaseCode = '';
    _lastCommittedInputText = '';
    _lastInputTargetId = '';
    _lastInputTargetLabel = '';
    stepCount.value = 0;
    lastRecordedStep.value = null;
    flutterErrorCount.value = 0;
    screenSnapshotCount.value = 0;
  }

  void startRecording() {
    _steps.clear();
    _pendingSuffixSteps.clear();
    _draftTitle = '';
    _draftExpected = '';
    _draftGroupName = '';
    _draftParentCaseCode = '';
    _bugs.clear();
    _screenSnapshots.clear();
    screenSnapshotCount.value = 0;
    _startedAtIso = DateTime.now().toIso8601String();
    _lastCommittedInputText = '';
    _lastInputTargetId = '';
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = true;
    stepCount.value = 0;

    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    _startInputMonitor();
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  /// Starts a recording session pre-seeded with [prefixSteps] (typically replayed
  /// from an existing case up to step N). When [suffixSteps] is non-empty,
  /// stopping the recording automatically splices `[prefix] + [new] + [suffix]`
  /// cleanly re-indexed (`1..M`) so QA can insert actions in the middle of a
  /// long case without re-recording the tail.
  void startRecordingFromDraft({
    required List<RecordedStepModel> prefixSteps,
    List<RecordedStepModel> suffixSteps = const <RecordedStepModel>[],
    String suggestedTitle = '',
    String suggestedExpected = '',
    String suggestedGroupName = '',
    String parentCaseCode = '',
  }) {
    _steps.clear();
    for (var i = 0; i < prefixSteps.length; i++) {
      _steps.add(prefixSteps[i].copyWith(stepIndex: i + 1));
    }
    _pendingSuffixSteps
      ..clear()
      ..addAll(suffixSteps);
    _draftTitle = suggestedTitle.trim();
    _draftExpected = suggestedExpected.trim();
    _draftGroupName = suggestedGroupName.trim();
    _draftParentCaseCode = parentCaseCode.trim();
    _bugs.clear();
    _screenSnapshots.clear();
    screenSnapshotCount.value = 0;
    _startedAtIso = DateTime.now().toIso8601String();
    _lastCommittedInputText = '';
    _lastInputTargetId = '';
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = true;
    stepCount.value = _steps.length;
    lastRecordedStep.value = _steps.isNotEmpty ? _steps.last : null;

    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    _startInputMonitor();
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  /// Temporarily pauses capturing (e.g. while QA is annotating a bug or
  /// inspecting API logs) without stopping the active test case.
  void setPaused(bool paused) {
    if (!isRecording.value || isPaused.value == paused) return;
    if (paused) {
      _flushFocusedTextInput();
      _lastCommittedInputText = '';
      _lastInputTargetId = '';
    }
    isPaused.value = paused;
  }

  void stopRecording() {
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _flushFocusedTextInput();
    _stopInputMonitor();
    if (_pendingSuffixSteps.isNotEmpty) {
      for (final RecordedStepModel tail in _pendingSuffixSteps) {
        _steps.add(tail.copyWith(stepIndex: _steps.length + 1));
      }
      _pendingSuffixSteps.clear();
      stepCount.value = _steps.length;
      lastRecordedStep.value = _steps.isNotEmpty ? _steps.last : null;
    }
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = false;
  }

  /// Captures a live Semantics key-map snapshot of the current screen or
  /// dialog and merges it into the session's screen contract table.
  ScreenSnapshotModel captureCurrentScreen({
    String trigger = 'manual_scan',
    String? screenKeyOverride,
  }) {
    final bool needsTempHandle = _semanticsHandle == null;
    SemanticsHandle? temp;
    if (needsTempHandle) {
      temp = RendererBinding.instance.ensureSemantics();
    }
    try {
      final String route = currentRoute;
      final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
        route: route,
        screenKey: screenKeyOverride ?? route,
        trigger: trigger,
      );
      if (snap.keys.isNotEmpty || snap.unkeyedTexts.isNotEmpty) {
        final ScreenSnapshotModel? existing = _screenSnapshots[snap.screenKey];
        _screenSnapshots[snap.screenKey] =
            existing == null ? snap : existing.merge(snap);
        screenSnapshotCount.value = _screenSnapshots.length;
      }
      return snap;
    } finally {
      temp?.dispose();
    }
  }

  /// Captures visual key bounding boxes synchronously (assumes semantics is
  /// already active or temporarily ensures it).
  List<VisualKeyItem> captureVisualKeyItems() {
    final bool needsTempHandle = _semanticsHandle == null;
    SemanticsHandle? temp;
    if (needsTempHandle) {
      temp = RendererBinding.instance.ensureSemantics();
    }
    try {
      return SemanticsHitTester.captureVisualKeyItems();
    } finally {
      temp?.dispose();
    }
  }

  /// Ensures Flutter's semantics tree is flushed for at least 1 frame (needed
  /// when QA opens `Soi Key` without an active recording session) and returns
  /// visual bounding boxes for all keyed and unkeyed widgets on screen.
  Future<List<VisualKeyItem>> captureVisualKeyItemsAsync({
    bool saveSnapshotIfRecording = true,
  }) async {
    final bool needsTempHandle = _semanticsHandle == null;
    SemanticsHandle? temp;
    if (needsTempHandle) {
      temp = RendererBinding.instance.ensureSemantics();
      SchedulerBinding.instance.scheduleFrame();
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
    try {
      if (saveSnapshotIfRecording && isRecording.value) {
        final String route = currentRoute;
        final ScreenSnapshotModel snap =
            SemanticsHitTester.captureScreenSnapshot(
              route: route,
              screenKey: route,
              trigger: 'manual_scan',
            );
        if (snap.keys.isNotEmpty || snap.unkeyedTexts.isNotEmpty) {
          final ScreenSnapshotModel? existing = _screenSnapshots[snap.screenKey];
          _screenSnapshots[snap.screenKey] =
              existing == null ? snap : existing.merge(snap);
          screenSnapshotCount.value = _screenSnapshots.length;
        }
      }
      return SemanticsHitTester.captureVisualKeyItems();
    } finally {
      temp?.dispose();
    }
  }

  void _scheduleAutoScreenSnapshot({required String trigger}) {
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = Timer(const Duration(milliseconds: 650), () {
      if (!isRecording.value || isPaused.value) return;
      captureCurrentScreen(trigger: trigger);
    });
  }

  void toggleAssertPinMode() {
    if (!isRecording.value) return;
    isAssertPinMode.value = !isAssertPinMode.value;
  }

  void recordRouteChange(String routeName) {
    if (routeName.isEmpty) return;
    if (isPaused.value) return;
    _currentRoute = routeName;
    if (!isRecording.value) return;
    _flushFocusedTextInput();
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.routeChange,
        route: routeName,
      ),
    );
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  void addBugReport(RecordedBugModel bug) {
    _bugs.add(bug);
    if (isRecording.value) {
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: bug.timestampIso,
          actionType: RecordedActionType.bugMark,
          route: bug.route,
          note: '[${bug.category.labelVi}] ${bug.title}',
        ),
      );
    }
  }

  void handlePointerDown(Offset globalPosition) {
    if (!isRecording.value || isPaused.value) return;
    _pointerDownPos = globalPosition;
    _pointerDownMs = DateTime.now().millisecondsSinceEpoch;
  }

  void handlePointerUp(Offset globalPosition) {
    if (!isRecording.value || isPaused.value) return;
    final Offset down = _pointerDownPos ?? globalPosition;
    _pointerDownPos = null;

    final Offset delta = globalPosition - down;
    final double distance = delta.distance;
    final int elapsedMs = DateTime.now().millisecondsSinceEpoch - _pointerDownMs;

    _flushFocusedTextInput();

    if (isAssertPinMode.value) {
      isAssertPinMode.value = false;
      pinAssertAt(globalPosition);
      return;
    }

    if (distance >= 48 && elapsedMs < 1500) {
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: DateTime.now().toIso8601String(),
          actionType: RecordedActionType.swipe,
          route: currentRoute,
          swipeDirection: _resolveSwipeDirection(delta),
        ),
      );
      return;
    }

    final SemanticsHitResult? hit = SemanticsHitTester.hitTest(globalPosition);
    final String pointPct = _toPercentPoint(globalPosition);
    final bool keyboardOpen = _isKeyboardOpen();

    if (hit == null ||
        (hit.identifier.isEmpty &&
            (hit.isRouteContainer || hit.label.isEmpty))) {
      if (keyboardOpen) {
        _addStep(
          RecordedStepModel(
            stepIndex: _steps.length + 1,
            timestampIso: DateTime.now().toIso8601String(),
            actionType: RecordedActionType.dismissKeyboard,
            route: currentRoute,
            tapPointPercent: pointPct,
            note: 'Chạm vùng trống ẩn bàn phím',
          ),
        );
        return;
      }
      if (hit?.isRouteContainer == true) {
        _addStep(
          RecordedStepModel(
            stepIndex: _steps.length + 1,
            timestampIso: DateTime.now().toIso8601String(),
            actionType: RecordedActionType.dismissOverlay,
            route: currentRoute,
            fallbackLabel: hit!.label,
            tapPointPercent: pointPct,
            note: 'Chạm nền mờ / vùng trống đóng hộp thoại',
          ),
        );
        return;
      }
    }

    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.tap,
        route: currentRoute,
        semanticsId: hit?.identifier ?? '',
        fallbackLabel: hit?.label ?? '',
        textValue: hit?.value ?? '',
        missingTestId: hit == null || hit.identifier.isEmpty,
        tapPointPercent: pointPct,
        bounds: hit?.bounds,
      ),
    );
  }

  String _toPercentPoint(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    final double h = view.physicalSize.height / dpr;
    if (w <= 0 || h <= 0) return '';
    final int xPct = ((logicalPos.dx / w) * 100).round().clamp(0, 100);
    final int yPct = ((logicalPos.dy / h) * 100).round().clamp(0, 100);
    return '$xPct%,$yPct%';
  }

  bool _isKeyboardOpen() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return false;
    return WidgetsBinding.instance.platformDispatcher.views.first.viewInsets.bottom >
        0;
  }

  RecordedStepModel pinAssertAt(
    Offset globalPosition, {
    AssertRuleType rule = AssertRuleType.visible,
    String expectedValue = '',
    String note = '',
  }) {
    final SemanticsHitResult? hit = SemanticsHitTester.hitTest(globalPosition);
    return addAssertStep(
      hit: hit,
      rule: rule,
      expectedValue: expectedValue,
      note: note,
    );
  }

  /// Returns variables pinned via `captureVar` in the current recording session
  /// so `AssertRuleSheet` can show clickable chips & live formula preview.
  Map<String, String> get capturedVariables {
    final Map<String, String> vars = <String, String>{};
    for (final RecordedStepModel s in _steps) {
      if (s.actionType == RecordedActionType.captureVar &&
          s.variableName.trim().isNotEmpty) {
        vars[s.variableName.trim()] = s.textValue;
      }
    }
    return Map<String, String>.unmodifiable(vars);
  }

  /// Records a `captureVar` step so a live UI number (e.g. starting stock `10`)
  /// can be referenced later by `assertFormula` steps (e.g. `ton_dau - 3`).
  RecordedStepModel addCaptureVarStep({
    required SemanticsHitResult? hit,
    required String variableName,
    String note = '',
  }) {
    final String capturedText = (hit?.value.isNotEmpty ?? false)
        ? hit!.value
        : (hit?.label ?? '');
    final RecordedStepModel step = RecordedStepModel(
      stepIndex: _steps.length + 1,
      timestampIso: DateTime.now().toIso8601String(),
      actionType: RecordedActionType.captureVar,
      route: currentRoute,
      semanticsId: hit?.identifier ?? '',
      fallbackLabel: hit?.label ?? '',
      textValue: capturedText,
      missingTestId: hit == null || hit.identifier.isEmpty,
      variableName: variableName.trim(),
      bounds: hit?.bounds,
      note: note.trim().isNotEmpty
          ? note.trim()
          : 'Nhớ biến ${variableName.trim()} = $capturedText',
    );
    _steps.add(step);
    stepCount.value = _steps.length;
    return step;
  }

  RecordedStepModel addAssertStep({
    required SemanticsHitResult? hit,
    AssertRuleType rule = AssertRuleType.visible,
    String expectedValue = '',
    String note = '',
  }) {
    final String capturedText = (hit?.value.isNotEmpty ?? false)
        ? hit!.value
        : (hit?.label ?? '');
    final RecordedStepModel step = RecordedStepModel(
      stepIndex: _steps.length + 1,
      timestampIso: DateTime.now().toIso8601String(),
      actionType: RecordedActionType.assertPin,
      route: currentRoute,
      semanticsId: hit?.identifier ?? '',
      fallbackLabel: hit?.label ?? '',
      textValue: capturedText,
      missingTestId: hit == null || hit.identifier.isEmpty,
      assertRule: rule,
      expectedValue: expectedValue.trim(),
      bounds: hit?.bounds,
      note: note.trim().isNotEmpty ? note.trim() : 'Pinned by QA',
    );
    _addStep(step);
    return step;
  }

  bool undoLastStep() {
    if (_steps.isEmpty) return false;
    _steps.removeLast();
    stepCount.value = _steps.length;
    return true;
  }

  void removeStepAt(int index) {
    if (index < 0 || index >= _steps.length) return;
    _steps.removeAt(index);
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

  /// Removes multiple steps by zero-based [indices] in one operation and
  /// cleanly re-indexes the remaining steps (`1..N`).
  void removeStepsAt(Set<int> indices) {
    if (indices.isEmpty) return;
    final List<int> sortedDesc = indices
        .where((int i) => i >= 0 && i < _steps.length)
        .toList()
      ..sort((int a, int b) => b.compareTo(a));
    for (final int idx in sortedDesc) {
      _steps.removeAt(idx);
    }
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

  RecordedSessionModel buildSession({
    required String sessionName,
    required String testerName,
    required String deviceSummary,
    String caseCode = '',
    String suiteName = '',
    String expectedResult = '',
    String notes = '',
    bool isBaseline = false,
  }) {
    _flushFocusedTextInput();
    final String nowIso = DateTime.now().toIso8601String();
    return RecordedSessionModel(
      caseCode: caseCode.trim(),
      suiteName: suiteName.trim(),
      expectedResult: expectedResult.trim(),
      isBaseline: isBaseline,
      sessionName:
          sessionName.trim().isEmpty ? 'recorded_flow' : sessionName.trim(),
      appId: _config.appId,
      appName: _config.appName,
      environment: _config.environment,
      startedAtIso: _startedAtIso.isEmpty ? nowIso : _startedAtIso,
      endedAtIso: nowIso,
      testerName: testerName,
      appVersion: _config.appVersion,
      deviceSummary: deviceSummary,
      notes: notes,
      metadata: _config.metadataProvider?.call() ?? const <String, String>{},
      steps: List<RecordedStepModel>.unmodifiable(_steps),
      apiEntries: apiInspector.chronologicalEntries,
      bugs: List<RecordedBugModel>.unmodifiable(_bugs),
      flutterErrors: List<String>.unmodifiable(_flutterErrors),
      screenSnapshots: Map<String, ScreenSnapshotModel>.unmodifiable(
        _screenSnapshots,
      ),
    );
  }

  String buildDraftYaml({
    required String appId,
    List<RecordedStepModel>? customSteps,
    List<RecordedApiEntryModel>? apis,
  }) {
    return DraftYamlBuilder.build(
      appId: appId,
      steps: customSteps ?? _steps,
      apis: apis ?? apiInspector.chronologicalEntries,
    );
  }

  void _addStep(RecordedStepModel step) {
    _steps.add(step);
    stepCount.value = _steps.length;
    lastRecordedStep.value = step;
  }

  void _startInputMonitor() {
    _stopInputMonitor();
    _inputPollTimer = Timer.periodic(
      const Duration(milliseconds: 600),
      (_) => _observeFocusedTextField(),
    );
  }

  void _stopInputMonitor() {
    _inputPollTimer?.cancel();
    _inputPollTimer = null;
  }

  void _observeFocusedTextField() {
    if (!isRecording.value || isPaused.value) return;
    final EditableTextState? editable = _findFocusedEditableText();
    if (editable == null) {
      _flushFocusedTextInput();
      return;
    }
    final String currentText = editable.textEditingValue.text;
    final bool isPassword = editable.widget.obscureText;
    final String targetId = _resolveEditableSemanticsId(editable);
    final String targetLabel = _resolveEditableLabel(editable);

    if (targetId != _lastInputTargetId && _lastCommittedInputText.isNotEmpty) {
      _flushFocusedTextInput();
    }
    _lastInputTargetId = targetId;
    if (targetLabel.isNotEmpty) {
      _lastInputTargetLabel = targetLabel;
    }
    if (currentText.isNotEmpty && currentText != _lastCommittedInputText) {
      _lastCommittedInputText = currentText;
      if (isPassword) {
        _lastInputTargetId = '$targetId|__MASKED__';
      }
    }
  }

  void _flushFocusedTextInput() {
    if (_lastCommittedInputText.isEmpty) return;
    final bool isMasked = _lastInputTargetId.endsWith('|__MASKED__');
    final String cleanId = _lastInputTargetId.replaceAll('|__MASKED__', '');
    final String text = _lastCommittedInputText;
    final String label = _lastInputTargetLabel;
    _lastCommittedInputText = '';
    _lastInputTargetId = '';
    _lastInputTargetLabel = '';

    final String storedText = isMasked ? r'${PASSWORD}' : text;
    if (_steps.isNotEmpty) {
      final RecordedStepModel last = _steps.last;
      if (last.actionType == RecordedActionType.input &&
          last.semanticsId == cleanId &&
          last.textValue == storedText) {
        return;
      }
    }

    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.input,
        route: currentRoute,
        semanticsId: cleanId,
        fallbackLabel: label,
        textValue: storedText,
        masked: isMasked,
        missingTestId: cleanId.isEmpty,
      ),
    );
  }

  EditableTextState? _findFocusedEditableText() {
    final BuildContext? ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return null;
    if (ctx is StatefulElement && ctx.state is EditableTextState) {
      return ctx.state as EditableTextState;
    }
    return ctx.findAncestorStateOfType<EditableTextState>();
  }

  String _resolveEditableSemanticsId(EditableTextState state) {
    final RenderObject? ro = state.context.findRenderObject();
    if (ro is RenderBox && ro.hasSize) {
      final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
      final SemanticsHitResult? hit = SemanticsHitTester.hitTest(center);
      if (hit != null && hit.identifier.isNotEmpty) {
        return hit.identifier;
      }
    }
    return '';
  }

  String _resolveEditableLabel(EditableTextState state) {
    final RenderObject? ro = state.context.findRenderObject();
    if (ro is RenderBox && ro.hasSize) {
      final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
      final SemanticsHitResult? hit = SemanticsHitTester.hitTest(center);
      if (hit != null && hit.label.isNotEmpty) {
        return hit.label;
      }
    }
    return '';
  }

  String _resolveSwipeDirection(Offset delta) {
    if (delta.dx.abs() > delta.dy.abs()) {
      return delta.dx > 0 ? 'RIGHT' : 'LEFT';
    }
    return delta.dy > 0 ? 'DOWN' : 'UP';
  }

  void dispose() {
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _stopInputMonitor();
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    isRecording.dispose();
    isPaused.dispose();
    isAssertPinMode.dispose();
    stepCount.dispose();
    lastRecordedStep.dispose();
    flutterErrorCount.dispose();
    screenSnapshotCount.dispose();
  }
}
