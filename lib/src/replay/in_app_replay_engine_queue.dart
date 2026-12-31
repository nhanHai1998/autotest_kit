part of 'in_app_replay_engine.dart';

extension _InAppReplayEngineQueue on InAppReplayEngine {
  Future<void> _startQueue(
    List<SavedTestCaseModel> cases, {
    TestAccountProfileModel? accountOverride,
    bool? autoMode,
  }) async {
    if (cases.isEmpty) return;
    // Fire-and-forget: file IO must never block (or hang under FakeAsync) a run.
    unawaited(_loadPrefsOnce());
    _runToken++;
    final int token = _runToken;
    _activeAccountOverride = accountOverride;
    _autoMode = autoMode ?? preferredAutoMode;
    _pendingForkRecord = null;
    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    recorder.setPaused(true);

    _authAborted = false;
    final List<SavedTestCaseModel> expandedCases = cases
        .expand((SavedTestCaseModel c) => c.expandDataSets())
        .toList();
    final List<SavedTestCaseModel> effectiveQueue =
        await _prepareQueueWithAuth(cases: expandedCases, token: token);
    if (token != _runToken || _authAborted) return;

    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: List<SavedTestCaseModel>.unmodifiable(effectiveQueue),
      currentCaseIndex: 0,
      outcomes: const <ReplayCaseOutcome>[],
      autoMode: _autoMode,
    );
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
  }

  Future<void> _replayUpToAndRecord({
    required SavedTestCaseModel sourceCase,
    required List<RecordedStepModel> prefixSteps,
    List<RecordedStepModel> suffixSteps = const <RecordedStepModel>[],
    String suggestedTitle = '',
    TestAccountProfileModel? accountOverride,
  }) async {
    final String resolvedTitle = suggestedTitle.trim().isNotEmpty
        ? suggestedTitle.trim()
        : (suffixSteps.isNotEmpty
            ? '${sourceCase.title} (Chèn thêm bước)'
            : '${sourceCase.title} (Rẽ nhánh)');

    if (prefixSteps.isEmpty) {
      stop();
      recorder.startRecordingFromDraft(
        prefixSteps: const <RecordedStepModel>[],
        suffixSteps: suffixSteps,
        suggestedTitle: resolvedTitle,
        suggestedExpected: sourceCase.expectedResult,
        suggestedGroupName: sourceCase.groupName,
        parentCaseCode: sourceCase.caseCode,
      );
      return;
    }

    _runToken++;
    final int token = _runToken;
    _activeAccountOverride = accountOverride;
    _autoMode = true;
    _pendingForkRecord = _PendingForkRecord(
      sourceCase: sourceCase,
      prefixSteps: List<RecordedStepModel>.unmodifiable(prefixSteps),
      suffixSteps: List<RecordedStepModel>.unmodifiable(suffixSteps),
      suggestedTitle: resolvedTitle,
    );
    _semanticsHandle ??= RendererBinding.instance.ensureSemantics();
    recorder.setPaused(true);

    final SavedTestCaseModel prefixCase = sourceCase.copyWith(
      title: 'Đang chạy tới bước ${prefixSteps.length}: ${sourceCase.title}',
      steps: List<RecordedStepModel>.generate(
        prefixSteps.length,
        (int i) => prefixSteps[i].copyWith(stepIndex: i + 1),
      ),
      apiFingerprints: const <ApiFingerprintModel>[],
    );

    _authAborted = false;
    final List<SavedTestCaseModel> effectiveQueue =
        await _prepareQueueWithAuth(
      cases: <SavedTestCaseModel>[prefixCase],
      token: token,
    );
    if (token != _runToken || _authAborted) {
      _pendingForkRecord = null;
      return;
    }

    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: List<SavedTestCaseModel>.unmodifiable(effectiveQueue),
      currentCaseIndex: 0,
      outcomes: const <ReplayCaseOutcome>[],
      autoMode: true,
    );
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
  }

  Future<List<SavedTestCaseModel>> _prepareQueueWithAuth({
    required List<SavedTestCaseModel> cases,
    required int token,
  }) async {
    final ReplayAuthPrepResult res =
        await InAppReplayEngine._authGuard.prepareQueue(
      cases: cases,
      config: _readConfig?.call(),
      settings: _readSettings?.call(),
      account: _currentAccount,
      savedCases: store.cases.value,
      currentRoute: recorder.currentRoute,
      autoMode: _autoMode,
      isCancelled: () => token != _runToken,
      onStateChange: (ReplayState next) => state.value = next,
    );
    if (res.completedState != null) {
      _authAborted = true;
      _releaseResources();
      state.value = res.completedState!;
      return cases;
    }
    if (res.waitingLoginState != null) {
      _authAborted = true;
      state.value = res.waitingLoginState!;
      unawaited(
        InAppReplayEngine._authGuard.watchForLoginThenStart(
          isCancelled: () => token != _runToken,
          isStillWaiting: () =>
              state.value.phase == ReplayPhase.waitingStartScreen,
          readIsLoggedIn: () => _readConfig?.call().isLoggedInProvider?.call(),
          onLoggedIn: () =>
              _prepareAndRunCurrentCase(token: token, skipRouteCheck: false),
        ),
      );
      return cases;
    }
    if (res.aborted) {
      _authAborted = true;
    }
    return res.effectiveQueue;
  }

  Future<void> _rerunCurrent() async {
    final ReplayState cur = state.value;
    if (cur.currentCase == null) return;
    _runToken++;
    final int token = _runToken;
    state.value = ReplayState(
      phase: ReplayPhase.running,
      queue: cur.queue,
      currentCaseIndex: cur.currentCaseIndex,
      outcomes: cur.outcomes,
      autoMode: _autoMode,
    );
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
  }

  Future<void> _continueFromCurrentScreen() async {
    final ReplayState cur = state.value;
    if (cur.phase != ReplayPhase.waitingStartScreen ||
        cur.currentCase == null) {
      return;
    }
    _runToken++;
    final int token = _runToken;
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: true);
  }

  Future<void> _skipWaitingCase() async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? active = cur.currentCase;
    if (cur.phase != ReplayPhase.waitingStartScreen || active == null) return;
    final List<ReplayCaseOutcome> nextOutcomes = <ReplayCaseOutcome>[
      ...cur.outcomes,
      ReplayCaseOutcome(
        testCase: active,
        verdict: SavedCaseStatus.untested,
        stepsExecuted: 0,
        stepsFailed: 0,
        newApiErrors: 0,
        newPayloadErrors: 0,
        note: 'Bỏ qua do chưa ở màn bắt đầu',
      ),
    ];
    await _advanceQueue(cur: cur, nextOutcomes: nextOutcomes);
  }

  Future<void> _submitVerdict({
    required SavedCaseStatus verdict,
    String note = '',
  }) async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? active = cur.currentCase;
    if (cur.phase != ReplayPhase.waitingTester || active == null) return;

    if (verdict != SavedCaseStatus.untested) {
      await store.updateVerdict(
        id: active.id,
        status: verdict,
        note: note,
        appVersion: _readConfig?.call().appVersion ?? '',
        baselineFingerprints: verdict == SavedCaseStatus.passed
            ? _lastCapturedFingerprints
            : null,
      );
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
    await _advanceQueue(cur: cur, nextOutcomes: nextOutcomes);
  }

  Future<void> _advanceQueue({
    required ReplayState cur,
    required List<ReplayCaseOutcome> nextOutcomes,
  }) async {
    final int nextIdx = cur.currentCaseIndex + 1;
    if (nextIdx >= cur.queue.length) {
      _releaseResources();
      state.value = ReplayState(
        phase: ReplayPhase.completed,
        queue: cur.queue,
        currentCaseIndex: nextIdx,
        outcomes: List<ReplayCaseOutcome>.unmodifiable(nextOutcomes),
        autoMode: _autoMode,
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
      autoMode: _autoMode,
    );
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
  }

  void _releaseResources() {
    _semanticsHandle?.dispose();
    _semanticsHandle = null;
    recorder.setPaused(false);
  }
}
