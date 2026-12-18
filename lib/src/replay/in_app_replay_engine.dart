import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_pointer_driver.dart';
import 'replay_state.dart';
import 'replay_target_resolver.dart';

export 'replay_state.dart';

/// Pure-Flutter on-device replay engine.
///
/// Orchestrates saved test-case queues, delegates strict Semantics waiting and
/// assertions to [ReplayTargetResolver], and synthetic input injection to
/// [ReplayPointerDriver] — requiring ZERO PC, ZERO USB cable, and ZERO ADB.
class InAppReplayEngine {
  InAppReplayEngine({
    required this.recorder,
    required this.apiInspector,
    required this.store,
  }) {
    _driver = ReplayPointerDriver(tapIndicator: tapIndicator);
    _resolver = ReplayTargetResolver(driver: _driver);
  }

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

  late final ReplayPointerDriver _driver;
  late final ReplayTargetResolver _resolver;

  SemanticsHandle? _semanticsHandle;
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
    bool isCancelled() => token != _runToken;
    void updateHudStatus(String label) {
      if (isCancelled()) return;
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
            await _resolver.waitForStepPoint(
          step: step,
          timeout: stepWaitTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: updateHudStatus,
        );
        if (resolved.point == null) {
          return resolved.error ??
              'Không tìm thấy "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}" trên màn hình';
        }
        updateHudStatus(step.humanAction);
        await _driver.dispatchTap(resolved.point!);
        return null;

      case RecordedActionType.input:
        if (step.masked) return null;
        if (step.semanticsId.isNotEmpty || step.fallbackLabel.isNotEmpty) {
          final ({Offset? point, String? error}) resolved =
              await _resolver.waitForStepPoint(
            step: step,
            timeout: stepWaitTimeout,
            isCancelled: isCancelled,
            onWaitingStatus: updateHudStatus,
          );
          if (resolved.point == null) {
            return resolved.error ??
                'Không tìm thấy ô nhập "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}"';
          }
          updateHudStatus(step.humanAction);
          await _driver.dispatchTap(resolved.point!);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        if (isCancelled()) return null;
        EditableTextState? editable = _driver.findFocusedEditableText();
        for (var retry = 0; retry < 5 && editable == null; retry++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          if (isCancelled()) return null;
          editable = _driver.findFocusedEditableText();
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
        await _driver.dispatchSwipe(step.swipeDirection);
        return null;

      case RecordedActionType.dismissKeyboard:
        FocusManager.instance.primaryFocus?.unfocus();
        return null;

      case RecordedActionType.dismissOverlay:
        final Offset? pt = _driver.parsePercentPoint(step.tapPointPercent);
        if (pt != null) await _driver.dispatchTap(pt);
        return null;

      case RecordedActionType.assertPin:
        return _resolver.verifyAssertStep(
          step: step,
          timeout: stepWaitTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: updateHudStatus,
        );

      case RecordedActionType.routeChange:
      case RecordedActionType.bugMark:
        return null;
    }
  }

  void dispose() {
    stop();
    state.dispose();
    tapIndicator.dispose();
  }
}
