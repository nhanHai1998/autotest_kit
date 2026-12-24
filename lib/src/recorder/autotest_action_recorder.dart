import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'draft_yaml_builder.dart';
import 'recorder_error_hook.dart';
import 'recorder_input_tracker.dart';
import 'semantics_hit_tester.dart';

/// Captures QA interactions directly in RAM via Flutter's [SemanticsOwner],
/// [RecorderInputTracker] (0ms focus + controller tracking), route updates,
/// and [RecorderErrorHook].
class AutoTestActionRecorder {
  AutoTestActionRecorder({
    required AutoTestKitConfig config,
    required this.apiInspector,
  }) : _config = config {
    apiInspector.apiErrorCount.addListener(_onApiErrorCountChanged);
  }

  AutoTestKitConfig _config;
  final AutoTestApiInspector apiInspector;

  final ValueNotifier<bool> isRecording = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isPaused = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isAssertPinMode = ValueNotifier<bool>(false);
  final ValueNotifier<int> stepCount = ValueNotifier<int>(0);
  final ValueNotifier<RecordedStepModel?> lastRecordedStep =
      ValueNotifier<RecordedStepModel?>(null);
  final ValueNotifier<int> screenSnapshotCount = ValueNotifier<int>(0);

  late final RecorderErrorHook _errorHook = RecorderErrorHook(
    currentRouteProvider: () => currentRoute,
    maxErrorsProvider: () => _config.maxFlutterErrors,
  );
  late final RecorderInputTracker _inputTracker = RecorderInputTracker(
    isActive: () => isRecording.value && !isPaused.value,
    currentRouteProvider: () => currentRoute,
    onFlushInput: _recordFlushedInput,
  );

  final List<RecordedStepModel> _steps = <RecordedStepModel>[];
  final List<RecordedStepModel> _pendingSuffixSteps = <RecordedStepModel>[];
  final List<RecordedBugModel> _bugs = <RecordedBugModel>[];
  final Map<String, ScreenSnapshotModel> _screenSnapshots =
      <String, ScreenSnapshotModel>{};

  String _draftTitle = '';
  String _draftExpected = '';
  String _draftGroupName = '';
  String _draftParentCaseCode = '';

  String _startedAtIso = '';
  String _currentRoute = '/';
  int? _activePointerId;
  Offset? _pointerDownPos;
  double _pointerMaxDisplacement = 0;
  SemanticsHitResult? _pointerDownHit;
  String _pointerDownRoute = '/';
  String _pointerDownPointPct = '';
  bool _pointerDownKeyboardOpen = false;
  bool _tapCommittedDuringPointer = false;
  Timer? _autoSnapshotTimer;
  SemanticsHandle? _semanticsHandle;

  void updateConfig(AutoTestKitConfig config) {
    _config = config;
  }

  bool get isEnabled => _config.enabled;

  ValueNotifier<int> get flutterErrorCount => _errorHook.errorCount;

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

  List<String> get flutterErrors => _errorHook.errors;

  Map<String, ScreenSnapshotModel> get screenSnapshots =>
      Map<String, ScreenSnapshotModel>.unmodifiable(_screenSnapshots);

  String get currentRoute {
    final String? provided = _config.currentRouteProvider?.call();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return _currentRoute;
  }

  /// Monotonic count of observed route changes (push/pop/replace), counted
  /// even while not recording; lets replay verify a tap really navigated.
  int get routeChangeSeq => _routeChangeSeq;
  int _routeChangeSeq = 0;

  int _lastSeenApiErrorCount = 0;

  /// Marks the most recent tap/input step (within 8s) with a warning when an
  /// API error arrives right after it, so QA can spot & delete accidental or
  /// failed steps (e.g. a `Lưu tạm` that returned `WAREHOUSE_OVER_STOCK`).
  void _onApiErrorCountChanged() {
    final int count = apiInspector.apiErrorCount.value;
    final bool increased = count > _lastSeenApiErrorCount;
    _lastSeenApiErrorCount = count;
    if (!increased || !isRecording.value || _steps.isEmpty) return;
    RecordedApiEntryModel? bad;
    for (final RecordedApiEntryModel e in apiInspector.entries) {
      if (e.hasApiError) {
        bad = e;
        break;
      }
    }
    if (bad == null) return;
    final DateTime now = DateTime.now();
    for (var i = _steps.length - 1; i >= 0; i--) {
      final RecordedStepModel s = _steps[i];
      if (s.actionType != RecordedActionType.tap &&
          s.actionType != RecordedActionType.input) {
        continue;
      }
      final DateTime? ts = DateTime.tryParse(s.timestampIso);
      if (ts == null || now.difference(ts).inSeconds > 8) return;
      if (s.note.startsWith('⚠️')) return;
      final String summary = bad.errorSummary.isNotEmpty
          ? ' · ${bad.errorSummary}'
          : '';
      _steps[i] = s.copyWith(
        note:
            '⚠️ API lỗi sau bước này: ${bad.method} ${bad.path} → ${bad.statusCode}$summary — thao tác nhầm thì xoá bước; nếu lỗi này là ĐÚNG (vd hết hàng) bấm "Lỗi này là đúng"',
      );
      lastRecordedStep.value = _steps[i];
      return;
    }
  }

  void installFlutterErrorHook() => _errorHook.install();

  void uninstallFlutterErrorHook() => _errorHook.uninstall();

  /// Fully tears down active recording, timers, semantics handle, error hook,
  /// and clears in-memory session buffers when [AutoTestKit] is disabled.
  void shutdown() {
    _errorHook.uninstall();
    _errorHook.clear();
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _inputTracker.stop();
    _inputTracker.reset();
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = false;
    _steps.clear();
    _pendingSuffixSteps.clear();
    _bugs.clear();
    _screenSnapshots.clear();
    _draftTitle = '';
    _draftExpected = '';
    _draftGroupName = '';
    _draftParentCaseCode = '';
    _clearPointerSnapshot();
    stepCount.value = 0;
    lastRecordedStep.value = null;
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
    _clearPointerSnapshot();
    _inputTracker.reset();
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = true;
    stepCount.value = 0;

    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    _inputTracker.start();
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  /// Starts a recording session pre-seeded with [prefixSteps] (and optional
  /// [suffixSteps] spliced automatically on [stopRecording]).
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
    _clearPointerSnapshot();
    _inputTracker.reset();
    isAssertPinMode.value = false;
    isPaused.value = false;
    isRecording.value = true;
    stepCount.value = _steps.length;
    lastRecordedStep.value = _steps.isNotEmpty ? _steps.last : null;

    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    _inputTracker.start();
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  /// Temporarily pauses capturing (e.g. while QA is annotating a bug or
  /// inspecting API logs) without stopping the active test case.
  void setPaused(bool paused) {
    if (!isRecording.value || isPaused.value == paused) return;
    if (paused) {
      _inputTracker.observeNow();
      _inputTracker.flush();
      _clearPointerSnapshot();
      _inputTracker.reset();
    }
    isPaused.value = paused;
  }

  void stopRecording() {
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _inputTracker.observeNow();
    _inputTracker.flush();
    _inputTracker.stop();
    _clearPointerSnapshot();
    _inputTracker.reset();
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
    final String previousRoute = _currentRoute;
    _currentRoute = routeName;
    _routeChangeSeq++;
    if (!isRecording.value) return;
    _inputTracker.observeNow();
    _inputTracker.flush();
    // Commit pending pointerDown tap BEFORE recording routeChange so
    // navigation steps stay strictly chronological: [tap] -> [routeChange].
    if (_pointerDownPos != null &&
        _pointerMaxDisplacement < 18.0 &&
        !_tapCommittedDuringPointer &&
        !isAssertPinMode.value) {
      _commitTapStep(
        hit: _pointerDownHit,
        route: _pointerDownRoute.isNotEmpty ? _pointerDownRoute : previousRoute,
        pointPct: _pointerDownPointPct,
        keyboardOpen: _pointerDownKeyboardOpen,
        position: _pointerDownPos,
      );
      _tapCommittedDuringPointer = true;
    }
    if (_steps.isNotEmpty &&
        _steps.last.actionType == RecordedActionType.routeChange &&
        _steps.last.route == routeName) {
      return;
    }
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

  void handlePointerDown(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    if (_activePointerId != null &&
        pointer != null &&
        pointer != _activePointerId) {
      return;
    }
    _inputTracker.observeNow();
    _activePointerId = pointer;
    _pointerDownPos = globalPosition;
    _pointerMaxDisplacement = 0;
    _pointerDownRoute = currentRoute;
    _pointerDownPointPct = _toPercentPoint(globalPosition);
    _pointerDownKeyboardOpen = _isKeyboardOpen();
    _pointerDownHit = SemanticsHitTester.hitTest(globalPosition);
    _tapCommittedDuringPointer = false;
  }

  void handlePointerMove(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    final Offset? down = _pointerDownPos;
    if (down == null) return;
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    final double disp = (globalPosition - down).distance;
    if (disp > _pointerMaxDisplacement) {
      _pointerMaxDisplacement = disp;
    }
  }

  void handlePointerCancel({int? pointer}) {
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    _clearPointerSnapshot();
  }

  void handlePointerUp(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    final Offset? down = _pointerDownPos;
    if (down == null) {
      // Never fabricate a phantom tap from an orphan PointerUp (e.g. a touch
      // that started on the floating AutoTest overlay or before recording).
      _clearPointerSnapshot();
      return;
    }
    final SemanticsHitResult? downHit = _pointerDownHit;
    final String downRoute =
        _pointerDownRoute.isNotEmpty ? _pointerDownRoute : currentRoute;
    final String downPointPct = _pointerDownPointPct.isNotEmpty
        ? _pointerDownPointPct
        : _toPercentPoint(globalPosition);
    final bool downKeyboardOpen = _pointerDownKeyboardOpen;
    final bool alreadyCommitted = _tapCommittedDuringPointer;
    final double maxDisp = _pointerMaxDisplacement;
    _clearPointerSnapshot();

    if (alreadyCommitted) return;

    final Offset delta = globalPosition - down;
    final double distance = delta.distance;
    final double peakMove = distance > maxDisp ? distance : maxDisp;

    _inputTracker.observeNow();
    _inputTracker.flush();

    if (isAssertPinMode.value) {
      isAssertPinMode.value = false;
      pinAssertAt(globalPosition);
      return;
    }

    // Any drag >= 48px (fast or slow) is a scroll/swipe, NEVER a tap.
    if (distance >= 48) {
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: DateTime.now().toIso8601String(),
          actionType: RecordedActionType.swipe,
          route: downRoute,
          swipeDirection: _resolveSwipeDirection(delta),
          swipePane: _resolveSwipePane(down),
        ),
      );
      return;
    }

    // Flutter cancels taps once pointer displacement crosses kTouchSlop (18px).
    // Short scroll nudges (18..47px) or drag-and-return gestures never trigger
    // InkWell/BaseTap onTap, so never record them as phantom taps!
    if (peakMove >= 18.0) {
      return;
    }

    final SemanticsHitResult? hit =
        downHit ?? SemanticsHitTester.hitTest(globalPosition);
    _commitTapStep(
      hit: hit,
      route: downRoute,
      pointPct: downPointPct,
      keyboardOpen: downKeyboardOpen,
      position: down,
    );
  }

  void _commitTapStep({
    required SemanticsHitResult? hit,
    required String route,
    required String pointPct,
    required bool keyboardOpen,
    Offset? position,
  }) {
    if (hit == null ||
        (hit.identifier.isEmpty &&
            (hit.isRouteContainer || hit.label.isEmpty))) {
      if (keyboardOpen) {
        _addStep(
          RecordedStepModel(
            stepIndex: _steps.length + 1,
            timestampIso: DateTime.now().toIso8601String(),
            actionType: RecordedActionType.dismissKeyboard,
            route: route,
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
            route: route,
            fallbackLabel: hit!.label,
            tapPointPercent: pointPct,
            note: 'Chạm nền mờ / vùng trống đóng hộp thoại',
          ),
        );
        return;
      }
    }

    // Only keep screen-relative `tapPointPercent` for pure coordinate-only
    // steps (unkeyed icon with no text label). When a semantic key or text
    // target was matched, leave `tapPointPercent` empty so replay taps the
    // widget's own center / SemanticsAction instead of misinterpreting a
    // screen percentage as a widget-local relative point!
    final bool hasSemanticTarget =
        hit != null && (hit.identifier.isNotEmpty || hit.label.isNotEmpty);
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.tap,
        route: route,
        semanticsId: hit?.identifier ?? '',
        fallbackLabel: hit?.label ?? '',
        textValue: hit?.value ?? '',
        missingTestId: hit == null || hit.identifier.isEmpty,
        tapPointPercent: hasSemanticTarget ? '' : pointPct,
        tapLocalPercent: hasSemanticTarget
            ? _toLocalPercent(position: position, bounds: hit.bounds)
            : '',
        bounds: hit?.bounds,
      ),
    );
  }

  void _recordFlushedInput(FlushedInputEvent event) {
    final String storedText = event.masked ? r'${PASSWORD}' : event.text;
    if (_steps.isNotEmpty) {
      final RecordedStepModel last = _steps.last;
      if (last.actionType == RecordedActionType.input &&
          last.semanticsId == event.semanticsId &&
          last.textValue == storedText) {
        return;
      }
    }
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.input,
        route: event.route,
        semanticsId: event.semanticsId,
        fallbackLabel: event.label,
        textValue: storedText,
        masked: event.masked,
        missingTestId: event.semanticsId.isEmpty,
      ),
    );
  }

  /// Tap position relative to the matched widget bounds, e.g. `"12.5%,48.0%"`.
  String _toLocalPercent({
    required Offset? position,
    required RecordedBoundsModel bounds,
  }) {
    if (position == null || bounds.width <= 0 || bounds.height <= 0) return '';
    final double x =
        ((position.dx - bounds.left) / bounds.width * 100).clamp(0.0, 100.0);
    final double y =
        ((position.dy - bounds.top) / bounds.height * 100).clamp(0.0, 100.0);
    return '${x.toStringAsFixed(1)}%,${y.toStringAsFixed(1)}%';
  }

  void _clearPointerSnapshot() {
    _activePointerId = null;
    _pointerDownPos = null;
    _pointerMaxDisplacement = 0;
    _pointerDownHit = null;
    _pointerDownRoute = '';
    _pointerDownPointPct = '';
    _pointerDownKeyboardOpen = false;
    _tapCommittedDuringPointer = false;
  }

  String _resolveSwipePane(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    if (w < 600) return '';
    return logicalPos.dx < w * 0.5 ? 'left' : 'right';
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

  bool undoLastStep() => undoLastActionStep() != null;

  /// Removes the last user-visible step (also dropping any trailing silent
  /// `routeChange` emitted right after that tap) and returns the removed step
  /// so the HUD can tell the tester exactly what was undone.
  RecordedStepModel? undoLastActionStep() {
    if (_steps.isEmpty) return null;
    while (_steps.length > 1 &&
        _steps.last.actionType == RecordedActionType.routeChange) {
      _steps.removeLast();
    }
    final RecordedStepModel removed = _steps.removeLast();
    stepCount.value = _steps.length;
    return removed;
  }

  void removeStepAt(int index) {
    if (index < 0 || index >= _steps.length) return;
    _steps.removeAt(index);
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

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

  /// The tester says the API error that followed step [index] is the CORRECT
  /// business behaviour (e.g. selling an out-of-stock item must be rejected).
  /// Pins an `apiResponse` assertion expecting an error right after the step,
  /// so replay treats that error as expected instead of failing/pausing on it.
  void markApiErrorExpected(int index) {
    if (index < 0 || index >= _steps.length) return;
    final RecordedStepModel s = _steps[index];
    final RegExpMatch? m =
        RegExp(r'API lỗi sau bước này: (\w+) (\S+) →').firstMatch(s.note);
    if (m == null) return;
    final String path = m.group(2)!;
    _steps[index] = s.copyWith(
      note: '✅ Lỗi API này là đúng kỳ vọng (đã ghim: "$path" phải trả lỗi)',
    );
    _steps.insert(
      index + 1,
      RecordedStepModel(
        stepIndex: index + 2,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.assertPin,
        route: s.route,
        semanticsId: path,
        assertRule: AssertRuleType.apiResponse,
        expectedValue: 'error',
        note: 'Kỳ vọng API lỗi (đúng nghiệp vụ)',
      ),
    );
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
    _inputTracker.observeNow();
    _inputTracker.flush();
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
      flutterErrors: _errorHook.errors,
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

  String _resolveSwipeDirection(Offset delta) {
    if (delta.dx.abs() > delta.dy.abs()) {
      return delta.dx > 0 ? 'RIGHT' : 'LEFT';
    }
    return delta.dy > 0 ? 'DOWN' : 'UP';
  }

  void dispose() {
    _autoSnapshotTimer?.cancel();
    _autoSnapshotTimer = null;
    _inputTracker.stop();
    _errorHook.dispose();
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    isRecording.dispose();
    isPaused.dispose();
    isAssertPinMode.dispose();
    stepCount.dispose();
    lastRecordedStep.dispose();
    screenSnapshotCount.dispose();
  }
}
