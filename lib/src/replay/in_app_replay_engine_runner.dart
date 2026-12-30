part of 'in_app_replay_engine.dart';

extension _InAppReplayEngineRunner on InAppReplayEngine {
  Future<void> _runCurrentCase(int token) async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? testCase = cur.currentCase;
    if (testCase == null) return;

    final List<RecordedStepModel> runnable = <RecordedStepModel>[];
    // Parallel flags: this tap was followed by a recorded route change.
    final List<bool> expectsRouteChange = <bool>[];
    for (var j = 0; j < testCase.steps.length; j++) {
      final RecordedStepModel s = testCase.steps[j];
      if (s.actionType == RecordedActionType.routeChange ||
          s.actionType == RecordedActionType.bugMark) {
        continue;
      }
      runnable.add(s);
      expectsRouteChange.add(
        s.actionType == RecordedActionType.tap &&
            !s.optional &&
            j + 1 < testCase.steps.length &&
            testCase.steps[j + 1].actionType == RecordedActionType.routeChange,
      );
    }

    final int apiSeqBefore = apiInspector.entries.isEmpty
        ? 0
        : apiInspector.entries
            .map((RecordedApiEntryModel e) => e.seq)
            .reduce((int a, int b) => a > b ? a : b);

    final List<String> failures = <String>[];
    _caseApiSeqBefore = apiSeqBefore;
    final int caseToastSeqBefore = AutoTestKit.toastHistory.latestSeq;
    _expectedNegativeApiSeqs.clear();
    _runtimeVars.clear();
    final String runId = ReplayStepExecutor.generateRunId();
    _runtimeVars['RUN_ID'] = runId;
    _runtimeVars['RUN_ID_8'] =
        runId.length >= 8 ? runId.substring(runId.length - 8) : runId;
    SchedulerBinding.instance.scheduleFrame();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (token != _runToken) return;

    var executed = 0;
    var apiCursor = apiSeqBefore;
    var stopCase = false;
    for (var i = 0; i < runnable.length; i++) {
      if (token != _runToken) return;
      // Errors that landed from the previous step (API responses arrive after
      // the tap). Only while "Dừng khi lỗi" is on; never changes unattended runs.
      final ({String? message, int maxSeq}) apiFail = _newApiFailure(
        afterSeq: apiCursor,
        expectedErrorEndpoints: _expectedErrorEndpoints(runnable, i),
      );
      apiCursor = apiFail.maxSeq;
      if (i > 0 && pauseOnFailure.value && apiFail.message != null) {
        failures.add('Bước $i: ${apiFail.message}');
        final ReplayFailureChoice choice = await _awaitFailureChoice(
          message: failures.last,
          token: token,
        );
        if (token != _runToken) return;
        if (choice == ReplayFailureChoice.retry ||
            choice == ReplayFailureChoice.healToIndex) {
          failures.removeLast();
          i -= 2;
          continue;
        }
        if (choice == ReplayFailureChoice.stop) {
          stopCase = true;
          break;
        }
      }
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

      while (paused.value && token == _runToken) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      if (token != _runToken) return;
      RecordedStepModel effectiveStep = step;
      if (step.actionType == RecordedActionType.input &&
          step.requiresManualInput) {
        final ReplayInputChoice inputChoice = await _awaitManualInput(
          step: step,
          stepNumber: i + 1,
          token: token,
        );
        if (token != _runToken) return;
        if (inputChoice.cancelled) {
          stopCase = true;
          break;
        }
        if (!inputChoice.fillAutomatically) {
          executed = i + 1;
          await Future<void>.delayed(const Duration(milliseconds: 350));
          await WidgetsBinding.instance.endOfFrame;
          continue;
        }
        effectiveStep = step.copyWith(
          textValue: inputChoice.value,
          masked: false,
        );
      }
      _resolver.strictMatch = strictMatch.value;
      final int seqBeforeTap = recorder.routeChangeSeq;
      Future<String?> runStep({bool forceSemanticsTap = false}) =>
          _stepExecutor.executeStep(
        testCase: testCase,
        step: effectiveStep,
        defaultStepTimeout: stepWaitTimeout,
        runtimeVars: _runtimeVars,
        caseApiSeqBefore: _caseApiSeqBefore,
        caseToastSeqBefore: caseToastSeqBefore,
        expectedNegativeApiSeqs: _expectedNegativeApiSeqs,
        activeAccount: _currentAccount,
        isCancelled: () => token != _runToken,
        forceSemanticsTap: forceSemanticsTap,
        onHudStatus: (String label) {
          if (token != _runToken) return;
          state.value = ReplayState(
            phase: ReplayPhase.running,
            queue: cur.queue,
            currentCaseIndex: cur.currentCaseIndex,
            currentStepIndex: i + 1,
            totalStepsInCase: runnable.length,
            currentStepLabel: label,
            stepFailures: List<String>.unmodifiable(failures),
            outcomes: cur.outcomes,
            autoMode: _autoMode,
          );
        },
      );
      String? err = await runStep();
      if (err == null && expectsRouteChange[i]) {
        final bool navigated = await ReplayRouteEffectGuard(
          routeChangeSeq: () => recorder.routeChangeSeq,
          isCancelled: () => token != _runToken,
        ).ensure(
          seqBeforeTap: seqBeforeTap,
          retryTap: () => runStep(forceSemanticsTap: true),
        );
        if (token != _runToken) return;
        if (!navigated) {
          err = 'Đã bấm nhưng màn hình không chuyển như lúc ghi '
              '(đã thử bấm lại 2 lần) — nút có thể đang bị khoá khi chuyển trang';
        }
      }
      if (token != _runToken) return;
      if (pace.value.delay > Duration.zero) {
        await Future<void>.delayed(pace.value.delay);
        if (token != _runToken) return;
      }
      executed = i + 1;
      if (err != null) {
        final String diag = (step.actionType == RecordedActionType.tap ||
                step.actionType == RecordedActionType.input)
            ? _stepExecutor.diagnoseRouteMapDiff(recorder.currentRoute.trim())
            : '';
        failures.add(
          diag.isNotEmpty
              ? 'Bước ${i + 1}: $err ($diag)'
              : 'Bước ${i + 1}: $err',
        );
        final bool isGateWait =
            step.actionType == RecordedActionType.assertPin &&
                !step.optional &&
                step.timeoutMs >= 5000;
        bool endsCase = step.actionType == RecordedActionType.tap ||
            step.actionType == RecordedActionType.input ||
            isGateWait;
        if (pauseOnFailure.value) {
          // Check if the missing target is a deleted dynamic item ID whose
          // generalized pattern still matches live items on screen.
          String healPattern = '';
          if (step.matchIndex == null &&
              step.semanticsId.trim().isNotEmpty &&
              (step.actionType == RecordedActionType.tap ||
                  step.actionType == RecordedActionType.input ||
                  step.actionType == RecordedActionType.assertPin)) {
            final String candidate =
                RecordedStepModel.generalizeItemKey(step.semanticsId);
            if (candidate.isNotEmpty && candidate != step.semanticsId.trim()) {
              final int liveCount = _resolver.countMatchingPattern(candidate);
              if (liveCount > 0) {
                healPattern = candidate;
                healSuggestionLabel.value =
                    '🔄 Đổi sang Mục đầu (#1) ($liveCount mục) & chạy tiếp';
              }
            }
          }
          final ReplayFailureChoice choice = await _awaitFailureChoice(
            message: failures.last,
            token: token,
          );
          healSuggestionLabel.value = '';
          if (token != _runToken) return;
          switch (choice) {
            case ReplayFailureChoice.retry:
              failures.removeLast();
              i--;
              continue;
            case ReplayFailureChoice.healToIndex:
              if (healPattern.isNotEmpty) {
                final RecordedStepModel healed = step.copyWith(
                  semanticsId: healPattern,
                  matchIndex: 0,
                );
                runnable[i] = healed;
                // Persist healed step back into SavedCasesStore so future runs
                // never hit the deleted item ID again.
                SavedTestCaseModel latest = testCase;
                for (final SavedTestCaseModel c in store.cases.value) {
                  if (c.id == testCase.id) {
                    latest = c;
                    break;
                  }
                }
                final List<RecordedStepModel> updatedSteps = latest.steps
                    .map(
                      (RecordedStepModel s) =>
                          s.stepIndex == step.stepIndex ? healed : s,
                    )
                    .toList();
                unawaited(
                  store.upsert(latest.copyWith(steps: updatedSteps)),
                );
              }
              failures.removeLast();
              i--;
              continue;
            case ReplayFailureChoice.skip:
              endsCase = false;
            case ReplayFailureChoice.stop:
              endsCase = true;
          }
        }
        if (endsCase) break;
      }
      // Closing popups/overlays or navigating back takes longer on real devices
      // than normal taps; give modal barriers and route animations time to clear
      // before resolving the next target.
      final int settleMs = switch (step.actionType) {
        RecordedActionType.dismissOverlay ||
        RecordedActionType.routeChange =>
          650,
        _ => 420,
      };
      await Future<void>.delayed(Duration(milliseconds: settleMs));
      await WidgetsBinding.instance.endOfFrame;
    }

    if (!stopCase && pauseOnFailure.value && runnable.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final ({String? message, int maxSeq}) lastApi =
          _newApiFailure(afterSeq: apiCursor);
      if (lastApi.message != null && token == _runToken) {
        failures.add('Bước ${runnable.length}: ${lastApi.message}');
        await _awaitFailureChoice(message: failures.last, token: token);
      }
    }

    tapIndicator.value = null;
    if (token != _runToken) return;

    await _finalizeCaseRun(
      token: token,
      cur: cur,
      testCase: testCase,
      runnableCount: runnable.length,
      executed: executed,
      apiSeqBefore: apiSeqBefore,
      failures: failures,
    );
  }

  Future<ReplayInputChoice> _awaitManualInput({
    required RecordedStepModel step,
    required int stepNumber,
    required int token,
  }) async {
    final Completer<ReplayInputChoice> c = Completer<ReplayInputChoice>();
    _inputPromptCompleter = c;
    final String raw = step.textValue.trim();
    final bool isPlaceholder =
        raw.startsWith(r'${') && raw.endsWith('}');
    pendingInputPrompt.value = ReplayInputPrompt(
      stepNumber: stepNumber,
      label: step.fallbackLabel.isNotEmpty
          ? step.fallbackLabel
          : (step.semanticsId.isNotEmpty ? step.semanticsId : 'Ô nhập liệu'),
      semanticsId: step.semanticsId,
      suggestedValue: (isPlaceholder || step.masked) ? '' : raw,
      note: step.note,
      isMasked: step.masked,
    );
    final ReplayInputChoice choice = await c.future;
    if (token != _runToken) return const ReplayInputChoice.cancel();
    return choice;
  }
}
