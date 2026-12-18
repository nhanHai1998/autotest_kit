import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../models/recorded_api_entry_model.dart';
import '../models/recorded_step_model.dart';
import '../network/autotest_api_inspector.dart';
import '../recorder/autotest_action_recorder.dart';
import '../recorder/semantics_hit_tester.dart';
import '../storage/saved_cases_store.dart';

enum ReplayPhase { idle, running, waitingTester, completed }

/// Summary of one replayed case in the current verification session.
class ReplayCaseOutcome {
  const ReplayCaseOutcome({
    required this.testCase,
    required this.verdict,
    required this.stepsExecuted,
    required this.stepsFailed,
    required this.newApiErrors,
    required this.newPayloadErrors,
    this.note = '',
  });

  final SavedTestCaseModel testCase;
  final SavedCaseStatus verdict;
  final int stepsExecuted;
  final int stepsFailed;
  final int newApiErrors;
  final int newPayloadErrors;
  final String note;
}

/// Immutable snapshot of the live in-app replay state consumed by the HUD.
class ReplayState {
  const ReplayState({
    this.phase = ReplayPhase.idle,
    this.queue = const <SavedTestCaseModel>[],
    this.currentCaseIndex = 0,
    this.currentStepIndex = 0,
    this.totalStepsInCase = 0,
    this.currentStepLabel = '',
    this.stepFailures = const <String>[],
    this.newApiErrorCount = 0,
    this.newPayloadErrorCount = 0,
    this.outcomes = const <ReplayCaseOutcome>[],
  });

  final ReplayPhase phase;
  final List<SavedTestCaseModel> queue;
  final int currentCaseIndex;
  final int currentStepIndex;
  final int totalStepsInCase;
  final String currentStepLabel;
  final List<String> stepFailures;
  final int newApiErrorCount;
  final int newPayloadErrorCount;
  final List<ReplayCaseOutcome> outcomes;

  SavedTestCaseModel? get currentCase =>
      (currentCaseIndex >= 0 && currentCaseIndex < queue.length)
          ? queue[currentCaseIndex]
          : null;

  bool get autoChecksClean =>
      stepFailures.isEmpty &&
      newApiErrorCount == 0 &&
      newPayloadErrorCount == 0;

  int get passedCount =>
      outcomes.where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.passed).length;
  int get failedCount =>
      outcomes.where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.failed).length;
}

/// Pure-Flutter on-device replay engine.
///
/// Replays saved QA test cases directly inside the running Flutter app via
/// [GestureBinding.instance.handlePointerEvent], [SemanticsHitTester], and
/// [EditableTextState] — requiring ZERO PC, ZERO USB cable, and ZERO ADB.
class InAppReplayEngine {
  InAppReplayEngine({
    required this.recorder,
    required this.apiInspector,
    required this.store,
  });

  final AutoTestActionRecorder recorder;
  final AutoTestApiInspector apiInspector;
  final SavedCasesStore store;

  final ValueNotifier<ReplayState> state =
      ValueNotifier<ReplayState>(const ReplayState());

  /// Current visual tap ripple coordinate painted on screen while replaying.
  final ValueNotifier<Offset?> tapIndicator = ValueNotifier<Offset?>(null);

  /// Maximum duration to wait for a target Semantics Key / Label to appear
  /// before failing the step cleanly (never blindly tapping stale coordinates).
  Duration stepWaitTimeout = const Duration(seconds: 10);

  SemanticsHandle? _semanticsHandle;
  int _nextPointer = 90000;
  int _runToken = 0;

  bool get isActive => state.value.phase != ReplayPhase.idle;

  /// Starts replaying [cases] sequentially, pausing after each case to ask
  /// the Tester whether the feature behaves right or still has a bug.
  Future<void> startQueue(List<SavedTestCaseModel> cases) async {
    if (cases.isEmpty) return;
    _runToken++;
    final int token = _runToken;
    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    recorder.setPaused(true);

    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: List<SavedTestCaseModel>.unmodifiable(cases),
      currentCaseIndex: 0,
      outcomes: const <ReplayCaseOutcome>[],
    );
    await _runCurrentCase(token);
  }

  /// Re-runs the current case from step 1 (e.g. after Dev hot-reloads a fix).
  Future<void> rerunCurrent() async {
    final ReplayState cur = state.value;
    if (cur.currentCase == null) return;
    _runToken++;
    final int token = _runToken;
    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: cur.queue,
      currentCaseIndex: cur.currentCaseIndex,
      outcomes: cur.outcomes,
    );
    await _runCurrentCase(token);
  }

  /// Records Tester's verdict (`passed` / `failed` / `untested` for skip),
  /// persists it to [SavedCasesStore], and advances to the next case.
  Future<void> submitVerdict({
    required SavedCaseStatus verdict,
    String note = '',
  }) async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? active = cur.currentCase;
    if (cur.phase != ReplayPhase.waitingTester || active == null) return;

    if (verdict != SavedCaseStatus.untested) {
      await store.updateVerdict(id: active.id, status: verdict, note: note);
    }

    final List<ReplayCaseOutcome> nextOutcomes = <ReplayCaseOutcome>[
      ...cur.outcomes,
      ReplayCaseOutcome(
        testCase: active.copyWith(status: verdict, lastNote: note),
        verdict: verdict,
        stepsExecuted: cur.currentStepIndex,
        stepsFailed: cur.stepFailures.length,
        newApiErrors: cur.newApiErrorCount,
        newPayloadErrors: cur.newPayloadErrorCount,
        note: note,
      ),
    ];

    final int nextIdx = cur.currentCaseIndex + 1;
    if (nextIdx >= cur.queue.length) {
      _releaseResources();
      state.value = ReplayState(
        phase: ReplayPhase.completed,
        queue: cur.queue,
        currentCaseIndex: nextIdx,
        outcomes: List<ReplayCaseOutcome>.unmodifiable(nextOutcomes),
      );
      return;
    }

    _runToken++;
    final int token = _runToken;
    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: cur.queue,
      currentCaseIndex: nextIdx,
      outcomes: List<ReplayCaseOutcome>.unmodifiable(nextOutcomes),
    );
    await _runCurrentCase(token);
  }

  /// Stops replay immediately and hides the replay HUD.
  void stop() {
    _runToken++;
    tapIndicator.value = null;
    _releaseResources();
    state.value = const ReplayState();
  }

  void _releaseResources() {
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    recorder.setPaused(false);
  }

  Future<void> _runCurrentCase(int token) async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? testCase = cur.currentCase;
    if (testCase == null) return;

    final List<RecordedStepModel> runnable = testCase.steps
        .where(
          (RecordedStepModel s) =>
              s.actionType != RecordedActionType.routeChange &&
              s.actionType != RecordedActionType.bugMark,
        )
        .toList();

    final int apiSeqBefore = apiInspector.entries.isEmpty
        ? 0
        : apiInspector.entries
            .map((RecordedApiEntryModel e) => e.seq)
            .reduce((int a, int b) => a > b ? a : b);

    final List<String> failures = <String>[];
    SchedulerBinding.instance.scheduleFrame();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (token != _runToken) return;

    var executed = 0;
    for (var i = 0; i < runnable.length; i++) {
      if (token != _runToken) return;
      final RecordedStepModel step = runnable[i];
      state.value = ReplayState(
        phase: ReplayPhase.running,
        queue: cur.queue,
        currentCaseIndex: cur.currentCaseIndex,
        currentStepIndex: i + 1,
        totalStepsInCase: runnable.length,
        currentStepLabel: step.humanAction,
        stepFailures: List<String>.unmodifiable(failures),
        outcomes: cur.outcomes,
      );

      final String? err = await _executeStep(
        step: step,
        token: token,
        stepNumber: i + 1,
        totalSteps: runnable.length,
        queue: cur.queue,
        caseIndex: cur.currentCaseIndex,
        failures: failures,
        outcomes: cur.outcomes,
      );
      if (token != _runToken) return;
      executed = i + 1;
      if (err != null) {
        failures.add('Bước ${i + 1}: $err');
        // Stop running remaining steps on tap/input failure so Tester sees exact failing screen.
        if (step.actionType == RecordedActionType.tap ||
            step.actionType == RecordedActionType.input) {
          break;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }

    tapIndicator.value = null;
    if (token != _runToken) return;

    final List<RecordedApiEntryModel> newApis = apiInspector.entries
        .where((RecordedApiEntryModel e) => e.seq > apiSeqBefore)
        .toList();
    final int newApiErrs = newApis
        .where((RecordedApiEntryModel e) => e.isHttpError || e.isBusinessError)
        .length;
    final int newPayloadErrs = newApis
        .where((RecordedApiEntryModel e) => e.hasPayloadViolation)
        .length;

    state.value = ReplayState(
      phase: ReplayPhase.waitingTester,
      queue: cur.queue,
      currentCaseIndex: cur.currentCaseIndex,
      currentStepIndex: executed,
      totalStepsInCase: runnable.length,
      currentStepLabel: runnable.isEmpty
          ? 'Không có bước thao tác nào'
          : 'Hoàn tất $executed/${runnable.length} bước',
      stepFailures: List<String>.unmodifiable(failures),
      newApiErrorCount: newApiErrs,
      newPayloadErrorCount: newPayloadErrs,
      outcomes: cur.outcomes,
    );
  }

  Future<String?> _executeStep({
    required RecordedStepModel step,
    required int token,
    required int stepNumber,
    required int totalSteps,
    required List<SavedTestCaseModel> queue,
    required int caseIndex,
    required List<String> failures,
    required List<ReplayCaseOutcome> outcomes,
  }) async {
    void updateHudStatus(String label) {
      if (token != _runToken) return;
      state.value = ReplayState(
        phase: ReplayPhase.running,
        queue: queue,
        currentCaseIndex: caseIndex,
        currentStepIndex: stepNumber,
        totalStepsInCase: totalSteps,
        currentStepLabel: label,
        stepFailures: List<String>.unmodifiable(failures),
        outcomes: outcomes,
      );
    }

    switch (step.actionType) {
      case RecordedActionType.tap:
        final ({Offset? point, String? error}) resolved =
            await _waitForStepPoint(
          step: step,
          token: token,
          onWaitingStatus: updateHudStatus,
        );
        if (resolved.point == null) {
          return resolved.error ??
              'Không tìm thấy "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}" trên màn hình';
        }
        updateHudStatus(step.humanAction);
        await _dispatchTap(resolved.point!);
        return null;

      case RecordedActionType.input:
        if (step.masked) return null;
        if (step.semanticsId.isNotEmpty || step.fallbackLabel.isNotEmpty) {
          final ({Offset? point, String? error}) resolved =
              await _waitForStepPoint(
            step: step,
            token: token,
            onWaitingStatus: updateHudStatus,
          );
          if (resolved.point == null) {
            return resolved.error ??
                'Không tìm thấy ô nhập "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}"';
          }
          updateHudStatus(step.humanAction);
          await _dispatchTap(resolved.point!);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        if (token != _runToken) return null;
        EditableTextState? editable = _findFocusedEditableText();
        for (var retry = 0; retry < 5 && editable == null; retry++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          if (token != _runToken) return null;
          editable = _findFocusedEditableText();
        }
        if (editable == null) {
          return 'Không tìm thấy ô nhập đang focus cho "${step.textValue}"';
        }
        final String text = step.textValue;
        editable.userUpdateTextEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
          SelectionChangedCause.keyboard,
        );
        return null;

      case RecordedActionType.swipe:
        await _dispatchSwipe(step.swipeDirection);
        return null;

      case RecordedActionType.dismissKeyboard:
        FocusManager.instance.primaryFocus?.unfocus();
        return null;

      case RecordedActionType.dismissOverlay:
        final Offset? pt = _parsePercentPoint(step.tapPointPercent);
        if (pt != null) {
          await _dispatchTap(pt);
        }
        return null;

      case RecordedActionType.assertPin:
        return _verifyAssertStep(
          step,
          token,
          onWaitingStatus: updateHudStatus,
        );

      case RecordedActionType.routeChange:
      case RecordedActionType.bugMark:
        return null;
    }
  }

  /// Strictly waits for the recorded Semantics Key (or exact Label when the
  /// widget had no Key) to appear AND settle (stop animating) before tapping.
  ///
  /// NEVER falls back to stale screen coordinates when a Semantics Key or Label
  /// was recorded — prevents blind tapping while API/UI is still loading.
  Future<({Offset? point, String? error})> _waitForStepPoint({
    required RecordedStepModel step,
    required int token,
    required ValueChanged<String> onWaitingStatus,
  }) async {
    final String id = step.semanticsId.trim();
    final String label = step.fallbackLabel.trim();

    // Pure coordinate-only step (e.g. unkeyed icon with no text at all).
    if (id.isEmpty && label.isEmpty) {
      final Offset? pct = _parsePercentPoint(step.tapPointPercent);
      if (pct != null) return (point: pct, error: null);
      if (step.bounds != null) {
        return (
          point: Offset(
            (step.bounds!.left + step.bounds!.right) / 2,
            (step.bounds!.top + step.bounds!.bottom) / 2,
          ),
          error: null,
        );
      }
      return (point: null, error: 'Bước không có Key, chữ hay tọa độ');
    }

    const int pollMs = 180;
    final int maxWaitMs = stepWaitTimeout.inMilliseconds.clamp(400, 30000);
    final int maxAttempts = (maxWaitMs / pollMs).ceil().clamp(2, 200);
    final String targetDesc = id.isNotEmpty ? 'Key "$id"' : 'chữ "$label"';

    VisualKeyItem? findCandidate({required bool allowSubstringLabel}) {
      final List<VisualKeyItem> items =
          SemanticsHitTester.captureVisualKeyItems();
      // 1. Strict Semantics ID match — NEVER fall back to label when ID exists!
      if (id.isNotEmpty) {
        for (final VisualKeyItem it in items) {
          if (it.identifier == id) return it;
        }
        return null;
      }

      // 2. No Semantics ID -> match by exact label/value (interactive first).
      for (final VisualKeyItem it in items) {
        if (it.isInteractive && (it.label == label || it.value == label)) {
          return it;
        }
      }
      for (final VisualKeyItem it in items) {
        if (it.label == label || it.value == label) return it;
      }
      if (allowSubstringLabel) {
        for (final VisualKeyItem it in items) {
          if (it.isInteractive &&
              (it.label.contains(label) || it.value.contains(label))) {
            return it;
          }
        }
        for (final VisualKeyItem it in items) {
          if (it.label.contains(label) || it.value.contains(label)) return it;
        }
      }
      return null;
    }

    Offset? lastSeenCenter;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (token != _runToken) return (point: null, error: 'Đã dừng');
      SchedulerBinding.instance.scheduleFrame();

      final int elapsedMs = attempt * pollMs;
      final bool allowSubstring = id.isEmpty && elapsedMs >= 2000;
      final VisualKeyItem? match = findCandidate(
        allowSubstringLabel: allowSubstring,
      );

      if (match != null) {
        final Offset center = match.rect.center;
        // Require 2 consecutive stable polls (< 4px drift) so we don't tap mid-transition animation!
        if (lastSeenCenter != null &&
            (center - lastSeenCenter).distance <= 4.0) {
          return (point: center, error: null);
        }
        lastSeenCenter = center;
        onWaitingStatus('Đang chờ ổn định $targetDesc...');
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }

      lastSeenCenter = null;
      if (attempt == 0 || attempt % 3 == 0) {
        final String sec = (elapsedMs / 1000.0).toStringAsFixed(1);
        final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(0);
        onWaitingStatus('⏳ Đang chờ $targetDesc (${sec}s/${maxSec}s)...');
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(1);
    return (
      point: null,
      error:
          'Hết ${maxSec}s vẫn không thấy $targetDesc trên màn hình (đã dừng, không bấm mù tọa độ cũ)',
    );
  }

  Future<String?> _verifyAssertStep(
    RecordedStepModel step,
    int token, {
    required ValueChanged<String> onWaitingStatus,
  }) async {
    final String id = step.semanticsId.trim();
    final String expected = step.expectedValue.trim().isNotEmpty
        ? step.expectedValue.trim()
        : (step.textValue.trim().isNotEmpty
            ? step.textValue.trim()
            : step.fallbackLabel.trim());

    VisualKeyItem? findMatch() {
      final List<VisualKeyItem> items =
          SemanticsHitTester.captureVisualKeyItems();
      if (id.isNotEmpty) {
        for (final VisualKeyItem it in items) {
          if (it.identifier == id) return it;
        }
        return null;
      }
      if (expected.isNotEmpty) {
        for (final VisualKeyItem it in items) {
          if (it.label == expected ||
              it.value == expected ||
              it.label.contains(expected) ||
              it.value.contains(expected)) {
            return it;
          }
        }
      }
      return null;
    }

    const int pollMs = 200;
    final int maxAttempts =
        (stepWaitTimeout.inMilliseconds / pollMs).ceil().clamp(3, 80);
    VisualKeyItem? found;
    for (var i = 0; i < maxAttempts; i++) {
      if (token != _runToken) return null;
      SchedulerBinding.instance.scheduleFrame();
      found = findMatch();
      if (step.assertRule == AssertRuleType.notVisible) {
        if (found == null) return null;
      } else {
        if (found != null) break;
      }
      if (i % 3 == 0) {
        onWaitingStatus(
          '⏳ Đang chờ kiểm tra "${id.isNotEmpty ? id : expected}"...',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    switch (step.assertRule) {
      case AssertRuleType.notVisible:
        return found == null
            ? null
            : 'Kiểm tra thất bại: "$expected" đáng lẽ phải ẩn nhưng vẫn đang hiển thị';
      case AssertRuleType.visible:
      case AssertRuleType.formula:
        return found != null
            ? null
            : 'Kiểm tra thất bại: Không thấy "${id.isNotEmpty ? id : expected}" trên màn hình';
      case AssertRuleType.equals:
        if (found == null) {
          return 'Không thấy "${id.isNotEmpty ? id : expected}" để so khớp chính xác';
        }
        final String actual = found.value.isNotEmpty ? found.value : found.label;
        if (expected.isNotEmpty && actual != expected) {
          return 'Sai giá trị: mong đợi "$expected" nhưng thực tế là "$actual"';
        }
        return null;
      case AssertRuleType.contains:
        if (found == null) {
          return 'Không thấy "${id.isNotEmpty ? id : expected}"';
        }
        final String actual = '${found.label} ${found.value}';
        if (expected.isNotEmpty && !actual.contains(expected)) {
          return 'Không chứa "$expected" (thực tế: "${actual.trim()}")';
        }
        return null;
    }
  }

  Future<void> _dispatchTap(Offset position) async {
    tapIndicator.value = position;
    final int ptr = _nextPointer++;
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        pointer: ptr,
        position: position,
        kind: PointerDeviceKind.touch,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        pointer: ptr,
        position: position,
        kind: PointerDeviceKind.touch,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    tapIndicator.value = null;
  }

  Future<void> _dispatchSwipe(String direction) async {
    final Size size = _logicalScreenSize();
    if (size.isEmpty) return;
    final Offset center = size.center(Offset.zero);
    final double dx = size.width * 0.3;
    final double dy = size.height * 0.25;
    late final Offset start;
    late final Offset end;
    switch (direction.toUpperCase()) {
      case 'UP':
        start = Offset(center.dx, center.dy + dy);
        end = Offset(center.dx, center.dy - dy);
      case 'DOWN':
        start = Offset(center.dx, center.dy - dy);
        end = Offset(center.dx, center.dy + dy);
      case 'LEFT':
        start = Offset(center.dx + dx, center.dy);
        end = Offset(center.dx - dx, center.dy);
      default:
        start = Offset(center.dx - dx, center.dy);
        end = Offset(center.dx + dx, center.dy);
    }

    final int ptr = _nextPointer++;
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        pointer: ptr,
        position: start,
        kind: PointerDeviceKind.touch,
      ),
    );
    const int steps = 8;
    var prev = start;
    for (var i = 1; i <= steps; i++) {
      final Offset next = Offset.lerp(start, end, i / steps)!;
      tapIndicator.value = next;
      GestureBinding.instance.handlePointerEvent(
        PointerMoveEvent(
          pointer: ptr,
          position: next,
          delta: next - prev,
          kind: PointerDeviceKind.touch,
        ),
      );
      prev = next;
      await Future<void>.delayed(const Duration(milliseconds: 22));
    }
    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        pointer: ptr,
        position: end,
        kind: PointerDeviceKind.touch,
      ),
    );
    tapIndicator.value = null;
  }

  Size _logicalScreenSize() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) {
      return Size.zero;
    }
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    return Size(view.physicalSize.width / dpr, view.physicalSize.height / dpr);
  }

  Offset? _parsePercentPoint(String pct) {
    final List<String> parts = pct.split(',');
    if (parts.length != 2) return null;
    final double? x = double.tryParse(parts[0].replaceAll('%', '').trim());
    final double? y = double.tryParse(parts[1].replaceAll('%', '').trim());
    if (x == null || y == null) return null;
    final Size size = _logicalScreenSize();
    if (size.isEmpty) return null;
    return Offset(size.width * (x / 100.0), size.height * (y / 100.0));
  }

  EditableTextState? _findFocusedEditableText() {
    final BuildContext? ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return null;
    if (ctx is StatefulElement && ctx.state is EditableTextState) {
      return ctx.state as EditableTextState;
    }
    return ctx.findAncestorStateOfType<EditableTextState>();
  }

  void dispose() {
    stop();
    state.dispose();
    tapIndicator.dispose();
  }
}
