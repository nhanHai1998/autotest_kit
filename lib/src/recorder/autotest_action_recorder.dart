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

part 'autotest_action_recorder_capture.dart';
part 'autotest_action_recorder_geometry.dart';
part 'autotest_action_recorder_pointer.dart';
part 'autotest_action_recorder_steps.dart';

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
  DateTime? _pointerDownAt;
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
  String get startedAtIso => _startedAtIso;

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

  void installFlutterErrorHook() => _errorHook.install();

  void uninstallFlutterErrorHook() => _errorHook.uninstall();

  /// Fully tears down active recording, timers, semantics handle, error hook,
  /// and clears in-memory session buffers when [AutoTestKit] is disabled.
  void shutdown() => _shutdown();

  void startRecording() => _startRecording();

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
    _startRecordingFromDraft(
      prefixSteps: prefixSteps,
      suffixSteps: suffixSteps,
      suggestedTitle: suggestedTitle,
      suggestedExpected: suggestedExpected,
      suggestedGroupName: suggestedGroupName,
      parentCaseCode: parentCaseCode,
    );
  }

  /// Temporarily pauses capturing (e.g. while QA is annotating a bug or
  /// inspecting API logs) without stopping the active test case.
  void setPaused(bool paused) => _setPaused(paused);

  void stopRecording() => _stopRecording();

  ScreenSnapshotModel captureCurrentScreen({
    String trigger = 'manual_scan',
    String? screenKeyOverride,
  }) =>
      _captureCurrentScreen(
        trigger: trigger,
        screenKeyOverride: screenKeyOverride,
      );

  List<VisualKeyItem> captureVisualKeyItems() => _captureVisualKeyItems();

  Future<List<VisualKeyItem>> captureVisualKeyItemsAsync({
    bool saveSnapshotIfRecording = true,
  }) =>
      _captureVisualKeyItemsAsync(
        saveSnapshotIfRecording: saveSnapshotIfRecording,
      );

  void toggleAssertPinMode() {
    if (!isRecording.value) return;
    isAssertPinMode.value = !isAssertPinMode.value;
  }

  void recordRouteChange(String routeName) => _recordRouteChange(routeName);

  void addBugReport(RecordedBugModel bug) => _addBugReport(bug);

  void handlePointerDown(Offset globalPosition, {int? pointer}) =>
      _handlePointerDown(globalPosition, pointer: pointer);

  void handlePointerMove(Offset globalPosition, {int? pointer}) =>
      _handlePointerMove(globalPosition, pointer: pointer);

  void handlePointerCancel({int? pointer}) =>
      _handlePointerCancel(pointer: pointer);

  void handlePointerUp(Offset globalPosition, {int? pointer}) =>
      _handlePointerUp(globalPosition, pointer: pointer);

  RecordedStepModel pinAssertAt(
    Offset globalPosition, {
    AssertRuleType rule = AssertRuleType.visible,
    String expectedValue = '',
    String note = '',
  }) =>
      addAssertStep(
        hit: SemanticsHitTester.hitTest(globalPosition),
        rule: rule,
        expectedValue: expectedValue,
        note: note,
      );

  Map<String, String> get capturedVariables => _capturedVariables();

  RecordedStepModel addCaptureVarStep({
    required SemanticsHitResult? hit,
    required String variableName,
    String note = '',
  }) =>
      _addCaptureVarStep(hit: hit, variableName: variableName, note: note);

  RecordedStepModel addAssertStep({
    required SemanticsHitResult? hit,
    AssertRuleType rule = AssertRuleType.visible,
    String expectedValue = '',
    String whenCondition = '',
    String note = '',
  }) =>
      _addAssertStep(
        hit: hit,
        rule: rule,
        expectedValue: expectedValue,
        whenCondition: whenCondition,
        note: note,
      );

  bool undoLastStep() => undoLastActionStep() != null;

  /// Removes the last user-visible step (also dropping any trailing silent
  /// `routeChange` emitted right after that tap) and returns the removed step
  /// so the HUD can tell the tester exactly what was undone.
  RecordedStepModel? undoLastActionStep() => _undoLastActionStep();

  void removeStepAt(int index) => _removeStepAt(index);

  void removeStepsAt(Set<int> indices) => _removeStepsAt(indices);

  /// Replaces recorded steps in place (used to fill in a missing Key).
  void replaceStepsAt(Map<int, RecordedStepModel> replacements) {
    for (final MapEntry<int, RecordedStepModel> e in replacements.entries) {
      if (e.key >= 0 && e.key < _steps.length) _steps[e.key] = e.value;
    }
  }

  /// The tester says the API error that followed step [index] is the CORRECT
  /// business behaviour (e.g. selling an out-of-stock item must be rejected).
  /// Pins an `apiResponse` assertion expecting an error right after the step,
  /// so replay treats that error as expected instead of failing/pausing on it.
  void markApiErrorExpected(int index) => _markApiErrorExpected(index);

  RecordedSessionModel buildSession({
    required String sessionName,
    required String testerName,
    required String deviceSummary,
    String caseCode = '',
    String suiteName = '',
    String expectedResult = '',
    String notes = '',
    bool isBaseline = false,
  }) =>
      _buildSession(
        sessionName: sessionName,
        testerName: testerName,
        deviceSummary: deviceSummary,
        caseCode: caseCode,
        suiteName: suiteName,
        expectedResult: expectedResult,
        notes: notes,
        isBaseline: isBaseline,
      );

  String buildDraftYaml({
    required String appId,
    List<RecordedStepModel>? customSteps,
    List<RecordedApiEntryModel>? apis,
  }) =>
      DraftYamlBuilder.build(
        appId: appId,
        steps: customSteps ?? _steps,
        apis: apis ?? apiInspector.chronologicalEntries,
      );

  void dispose() => _dispose();
}
