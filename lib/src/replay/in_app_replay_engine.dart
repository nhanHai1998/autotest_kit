import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_api_assert_evaluator.dart';
import 'replay_auth_guard.dart';
import 'replay_failure_choice.dart';
import 'replay_pace.dart';
import 'replay_prefs_store.dart';
import 'replay_pointer_driver.dart';
import 'replay_route_effect_guard.dart';
import 'replay_state.dart';
import 'replay_step_executor.dart';
import 'replay_target_resolver.dart';

export 'replay_state.dart';

/// Pure-Flutter on-device replay engine.
///
/// Orchestrates saved test-case queues, navigates automatically to the case's
/// starting screen (or guides QA cleanly if the route requires parameters),
/// delegates strict Semantics waiting & disambiguation to
/// [ReplayTargetResolver], and synthetic input injection to
/// [ReplayPointerDriver] — requiring ZERO PC, ZERO USB cable, and ZERO ADB.
class InAppReplayEngine {
  InAppReplayEngine({
    required this.recorder,
    required this.apiInspector,
    required this.store,
    this.baselineStore,
    AutoTestKitConfig Function()? readConfig,
    AutoTestRuntimeSettings Function()? readSettings,
  })  : _readConfig = readConfig,
        _readSettings = readSettings {
    _driver = ReplayPointerDriver(
      tapIndicator: tapIndicator,
      dispatchingPointer: dispatchingPointer,
    );
    _resolver = ReplayTargetResolver(driver: _driver);
    _wirePrefsPersistence();
    _apiAssertEvaluator = ReplayApiAssertEvaluator(apiInspector: apiInspector);
    _stepExecutor = ReplayStepExecutor(
      driver: _driver,
      resolver: _resolver,
      apiAssertEvaluator: _apiAssertEvaluator,
      baselineStore: baselineStore,
    );
  }

  final AutoTestActionRecorder recorder;
  final AutoTestApiInspector apiInspector;
  final SavedCasesStore store;
  final BaselineScreenMapStore? baselineStore;
  final AutoTestKitConfig Function()? _readConfig;
  final AutoTestRuntimeSettings Function()? _readSettings;

  final ValueNotifier<ReplayState> state =
      ValueNotifier<ReplayState>(const ReplayState());

  /// Current visual tap ripple coordinate painted on screen while replaying.
  final ValueNotifier<Offset?> tapIndicator = ValueNotifier<Offset?>(null);

  /// True while a synthetic pointer event is being dispatched so the Replay
  /// HUD automatically becomes pointer-transparent and never swallows taps.
  final ValueNotifier<bool> dispatchingPointer = ValueNotifier<bool>(false);

  /// Maximum duration to wait for a target Semantics Key / Label to appear
  /// before failing the step cleanly (never blindly tapping stale coordinates).
  Duration stepWaitTimeout = const Duration(seconds: 10);

  /// Extra pause after every step so testers can watch the run (`Nhanh` = 0).
  final ValueNotifier<ReplayPace> pace =
      ValueNotifier<ReplayPace>(ReplayPace.fast);

  /// When true the run freezes before the next step until resumed.
  final ValueNotifier<bool> paused = ValueNotifier<bool>(false);

  /// Freeze the run when a step fails so the tester can read the error and
  /// choose to retry, skip or stop (instead of the run racing past it).
  final ValueNotifier<bool> pauseOnFailure = ValueNotifier<bool>(true);

  /// Strict Key matching: act only when exactly one widget carries the Key.
  final ValueNotifier<bool> strictMatch = ValueNotifier<bool>(false);

  bool _prefsLoaded = false;
  bool _applyingPrefs = false;

  void _wirePrefsPersistence() {
    void save() {
      final AutoTestKitConfig? cfg = _readConfig?.call();
      if (cfg == null || _applyingPrefs) return;
      unawaited(
        ReplayPrefsStore(cfg).save(
          ReplayPrefs(
            pace: pace.value,
            pauseOnFailure: pauseOnFailure.value,
            strictMatch: strictMatch.value,
          ),
        ),
      );
    }

    pace.addListener(save);
    pauseOnFailure.addListener(save);
    strictMatch.addListener(save);
  }

  Future<void> _loadPrefsOnce() async {
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    final AutoTestKitConfig? cfg = _readConfig?.call();
    if (cfg == null) return;
    final ReplayPrefs? saved = await ReplayPrefsStore(cfg).load();
    if (saved == null) return;
    _applyingPrefs = true;
    pace.value = saved.pace;
    pauseOnFailure.value = saved.pauseOnFailure;
    strictMatch.value = saved.strictMatch;
    _applyingPrefs = false;
  }

  /// Non-empty while the run is frozen on a failed step (shown in the HUD).
  final ValueNotifier<String> failureNotice = ValueNotifier<String>('');

  Completer<ReplayFailureChoice>? _failureCompleter;

  /// Called by the HUD buttons to resolve a frozen failed step.
  void resolveFailure(ReplayFailureChoice choice) {
    final Completer<ReplayFailureChoice>? c = _failureCompleter;
    if (c != null && !c.isCompleted) c.complete(choice);
  }

  Future<ReplayFailureChoice> _awaitFailureChoice({
    required String message,
    required int token,
  }) async {
    final Completer<ReplayFailureChoice> completer =
        Completer<ReplayFailureChoice>();
    _failureCompleter = completer;
    failureNotice.value = message;
    // Release the wait if the run is cancelled meanwhile.
    final Timer watchdog = Timer.periodic(
      const Duration(milliseconds: 300),
      (Timer t) {
        if (token != _runToken && !completer.isCompleted) {
          completer.complete(ReplayFailureChoice.stop);
        }
      },
    );
    try {
      return await completer.future;
    } finally {
      watchdog.cancel();
      _failureCompleter = null;
      failureNotice.value = '';
    }
  }

  /// Endpoint patterns of the assert steps that directly follow index [from]
  /// and expect the API to be rejected (`error`, `4xx`, `reject`, `>=400`).
  List<String> _expectedErrorEndpoints(
    List<RecordedStepModel> steps,
    int from,
  ) {
    final List<String> out = <String>[];
    for (var j = from; j < steps.length; j++) {
      final RecordedStepModel s = steps[j];
      if (s.actionType != RecordedActionType.assertPin) break;
      if (s.assertRule != AssertRuleType.apiResponse) continue;
      final String v = s.expectedValue.trim().toLowerCase();
      final int? code = int.tryParse(v);
      final bool expectsError = v == 'error' ||
          v == '4xx' ||
          v == 'false' ||
          v == 'reject' ||
          (code != null && code >= 400);
      if (expectsError && s.semanticsId.trim().isNotEmpty) {
        out.add(s.semanticsId.trim());
      }
    }
    return out;
  }

  bool _matchesExpectedEndpoint(RecordedApiEntryModel e, List<String> pats) {
    final String target = '${e.path} ${e.fullUrl}';
    for (final String p in pats) {
      if (target.contains(p)) return true;
      try {
        if (RegExp(p).hasMatch(target)) return true;
      } on Object {
        // not a regex
      }
    }
    return false;
  }

  ({String? message, int maxSeq}) _newApiFailure({
    required int afterSeq,
    List<String> expectedErrorEndpoints = const <String>[],
  }) {
    var maxSeq = afterSeq;
    RecordedApiEntryModel? bad;
    for (final RecordedApiEntryModel e in apiInspector.chronologicalEntries) {
      if (e.seq > maxSeq) maxSeq = e.seq;
      if (e.seq <= afterSeq || !e.hasApiError) continue;
      if (_expectedNegativeApiSeqs.contains(e.seq)) continue;
      if (_matchesExpectedEndpoint(e, expectedErrorEndpoints)) continue;
      bad ??= e;
    }
    if (bad == null) return (message: null, maxSeq: maxSeq);
    final String summary =
        bad.errorSummary.isNotEmpty ? ' · ${bad.errorSummary}' : '';
    return (
      message:
          'API lỗi: ${bad.method} ${bad.path} → ${bad.statusCode}$summary',
      maxSeq: maxSeq,
    );
  }

  late final ReplayPointerDriver _driver;
  late final ReplayTargetResolver _resolver;
  late final ReplayApiAssertEvaluator _apiAssertEvaluator;
  late final ReplayStepExecutor _stepExecutor;
  static const ReplayAuthGuard _authGuard = ReplayAuthGuard();

  SemanticsHandle? _semanticsHandle;
  int _runToken = 0;
  TestAccountProfileModel? _activeAccountOverride;
  bool _autoMode = false;
  final Map<String, String> _runtimeVars = <String, String>{};
  int _caseApiSeqBefore = 0;
  final Set<int> _expectedNegativeApiSeqs = <int>{};
  List<ApiFingerprintModel> _lastCapturedFingerprints =
      const <ApiFingerprintModel>[];
  bool _authAborted = false;
  _PendingForkRecord? _pendingForkRecord;

  /// Sentinel used in `ReplayState.expectedStartRoute` when the host app is
  /// currently logged out, no test account is configured, and the selected
  /// case does not include its own login steps.
  static const String kLoginRequiredSentinel =
      ReplayAuthGuard.kLoginRequiredSentinel;

  /// Remembers QA's last choice of unattended batch mode (`Chạy thông suốt`)
  /// inside `SavedCasesPage` without changing route return types.
  bool preferredAutoMode = false;

  bool get isActive => state.value.phase != ReplayPhase.idle;

  TestAccountProfileModel? get _currentAccount =>
      _activeAccountOverride ?? _readSettings?.call().activeTestAccount;

  /// Starts replaying [cases] sequentially, pausing after each case to ask
  /// the Tester whether the feature behaves right or still has a bug.
  ///
  /// When the host app reports it is logged out (via `isLoggedInProvider`) or
  /// provides `onEnsureLoggedIn`, this automatically prepares the session
  /// using the selected [TestAccountProfileModel] (or prepends the saved
  /// `loginCaseId` flow) so batch suites run reliably across devices.
  Future<void> startQueue(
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
    final List<SavedTestCaseModel> effectiveQueue =
        await _prepareQueueWithAuth(cases: cases, token: token);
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

  /// Replays [prefixSteps] from [sourceCase] (step `1..N`), then automatically
  /// stops replay and starts live recording seeded with [prefixSteps] so QA
  /// can diverge from step N without repeating the opening actions.
  ///
  /// When [suffixSteps] is non-empty, stopping the recording automatically
  /// splices `[prefixSteps] + [newly recorded steps] + [suffixSteps]` into a
  /// single clean test case (Insert-Record mode).
  Future<void> replayUpToAndRecord({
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
    final ReplayAuthPrepResult res = await _authGuard.prepareQueue(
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
        _authGuard.watchForLoginThenStart(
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
      autoMode: _autoMode,
    );
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
  }

  /// Proceeds with running the current case immediately from whatever screen
  /// is open right now (used from `ReplayPhase.waitingStartScreen`).
  Future<void> continueFromCurrentScreen() async {
    final ReplayState cur = state.value;
    if (cur.phase != ReplayPhase.waitingStartScreen ||
        cur.currentCase == null) {
      return;
    }
    _runToken++;
    final int token = _runToken;
    await _prepareAndRunCurrentCase(token: token, skipRouteCheck: true);
  }

  /// Skips the current case while waiting for its starting screen.
  Future<void> skipWaitingCase() async {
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

  /// Stops replay immediately and hides the replay HUD.
  void stop() {
    _runToken++;
    paused.value = false;
    resolveFailure(ReplayFailureChoice.stop);
    _activeAccountOverride = null;
    _pendingForkRecord = null;
    tapIndicator.value = null;
    dispatchingPointer.value = false;
    _releaseResources();
    state.value = const ReplayState();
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

  String _resolveStartRoute(SavedTestCaseModel testCase) {
    for (final RecordedStepModel s in testCase.steps) {
      if (s.actionType != RecordedActionType.routeChange &&
          s.actionType != RecordedActionType.bugMark) {
        final String r = s.route.trim();
        if (r.isNotEmpty && r != '/') return r;
      }
    }
    final String fallback = testCase.route.trim();
    return (fallback.isNotEmpty && fallback != '/') ? fallback : '';
  }

  bool _routesMatch(String current, String expected) {
    final String a = current.trim();
    final String b = expected.trim();
    if (a.isEmpty || b.isEmpty) return true;
    return a == b;
  }

  Future<void> _prepareAndRunCurrentCase({
    required int token,
    required bool skipRouteCheck,
  }) async {
    final ReplayState cur = state.value;
    final SavedTestCaseModel? testCase = cur.currentCase;
    if (testCase == null) return;

    final String startRoute = _resolveStartRoute(testCase);
    final bool prevFailed = cur.outcomes.isNotEmpty &&
        cur.outcomes.last.verdict == SavedCaseStatus.failed;
    if (cur.currentCaseIndex > 0 || prevFailed) {
      await _dismissOpenModals(token: token, resetToRoot: prevFailed);
      if (token != _runToken) return;
    }
    final String currentRoute = recorder.currentRoute;
    final bool needsRoutePrep = !skipRouteCheck &&
        startRoute.isNotEmpty &&
        (!_routesMatch(currentRoute, startRoute) || prevFailed);

    if (needsRoutePrep) {
      final Future<bool> Function(String)? navCallback =
          _readConfig?.call().onNavigateToRoute;

      var arrived = false;
      if (navCallback != null) {
        state.value = ReplayState(
          phase: ReplayPhase.running,
          queue: cur.queue,
          currentCaseIndex: cur.currentCaseIndex,
          currentStepLabel: '🧭 Đang chuyển về màn $startRoute...',
          expectedStartRoute: startRoute,
          currentRoute: currentRoute,
          outcomes: cur.outcomes,
          autoMode: _autoMode,
        );
        try {
          final bool navStarted = await navCallback(startRoute);
          if (token != _runToken) return;
          if (navStarted) {
            for (var i = 0; i < 18; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 200));
              if (token != _runToken) return;
              if (_routesMatch(recorder.currentRoute, startRoute)) {
                arrived = true;
                // Wait a moment for page animation & initial build to settle.
                await Future<void>.delayed(const Duration(milliseconds: 350));
                break;
              }
            }
          }
        } on Object {
          arrived = false;
        }
      }

      if (token != _runToken) return;
      if (!arrived && !_routesMatch(recorder.currentRoute, startRoute)) {
        if (_autoMode) {
          // Many bundled E2E YAML flows self-navigate from Home even though
          // their `# Route:` header lists the target screen. If the case's
          // opening gate already matches the live screen, run it instead of skipping!
          if (_canStartFromCurrentScreen(testCase)) {
            await _runCurrentCase(token);
            return;
          }
          final List<ReplayCaseOutcome> nextOutcomes = <ReplayCaseOutcome>[
            ...cur.outcomes,
            ReplayCaseOutcome(
              testCase: testCase,
              verdict: SavedCaseStatus.untested,
              stepsExecuted: 0,
              stepsFailed: 0,
              newApiErrors: 0,
              newPayloadErrors: 0,
              note: 'Bỏ qua tự động: cần mở màn "$startRoute"',
            ),
          ];
          await _advanceQueue(cur: cur, nextOutcomes: nextOutcomes);
          return;
        }
        state.value = ReplayState(
          phase: ReplayPhase.waitingStartScreen,
          queue: cur.queue,
          currentCaseIndex: cur.currentCaseIndex,
          expectedStartRoute: startRoute,
          currentRoute: recorder.currentRoute,
          currentStepLabel:
              'Mở màn "$startRoute" để bắt đầu tự chạy (hoặc bấm Chạy luôn)',
          outcomes: cur.outcomes,
          autoMode: _autoMode,
        );
        unawaited(_watchForStartRoute(token: token, startRoute: startRoute));
        return;
      }
    }

    await _runCurrentCase(token);
  }

  /// Closes any leftover modal dialogs or bottom sheets (`PopupRoute`) left
  /// open by a previous case in the queue. When [resetToRoot] is `true` (after
  /// a failed case), pops all pushed pages back to the app's root shell so the
  /// next case starts with fresh controllers instead of cascading failures.
  Future<void> _dismissOpenModals({
    required int token,
    bool resetToRoot = false,
  }) async {
    try {
      final Element? root = WidgetsBinding.instance.rootElement;
      if (root == null) return;
      NavigatorState? rootNav;
      void visitor(Element el) {
        if (rootNav != null) return;
        if (el is StatefulElement && el.state is NavigatorState) {
          rootNav = el.state as NavigatorState;
          return;
        }
        el.visitChildren(visitor);
      }

      root.visitChildren(visitor);
      if (rootNav == null) return;
      var poppedAny = false;
      if (resetToRoot) {
        if (rootNav!.canPop()) {
          rootNav!.popUntil((Route<dynamic> route) => route.isFirst);
          poppedAny = true;
        }
      } else {
        for (var i = 0; i < 6; i++) {
          if (token != _runToken) return;
          var topIsPopup = false;
          rootNav!.popUntil((Route<dynamic> route) {
            topIsPopup = route is PopupRoute<dynamic>;
            return true;
          });
          if (!topIsPopup || !rootNav!.canPop()) break;
          rootNav!.pop();
          poppedAny = true;
          await Future<void>.delayed(const Duration(milliseconds: 220));
        }
      }
      if (poppedAny) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    } on Object {
      // Ignore navigation edge cases when tearing down overlays.
    }
  }

  /// Checks whether the first non-optional gate/tap step of [testCase] already
  /// matches an element on the current screen (typical of self-navigating YAML
  /// flows that start from Home).
  bool _canStartFromCurrentScreen(SavedTestCaseModel testCase) {
    var inspected = 0;
    for (final RecordedStepModel s in testCase.steps) {
      if (s.actionType == RecordedActionType.routeChange ||
          s.actionType == RecordedActionType.bugMark ||
          s.optional) {
        continue;
      }
      if (s.actionType == RecordedActionType.assertPin ||
          s.actionType == RecordedActionType.tap) {
        inspected++;
        if (_resolver.hasMatchNow(s)) return true;
        if (inspected >= 2) break;
      }
    }
    return false;
  }

  Future<void> _watchForStartRoute({
    required int token,
    required String startRoute,
  }) async {
    while (token == _runToken &&
        state.value.phase == ReplayPhase.waitingStartScreen) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (token != _runToken ||
          state.value.phase != ReplayPhase.waitingStartScreen) {
        return;
      }
      final String curRoute = recorder.currentRoute;
      if (_routesMatch(curRoute, startRoute)) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (token != _runToken) return;
        await _runCurrentCase(token);
        return;
      }
      if (curRoute != state.value.currentRoute) {
        final ReplayState cur = state.value;
        state.value = ReplayState(
          phase: ReplayPhase.waitingStartScreen,
          queue: cur.queue,
          currentCaseIndex: cur.currentCaseIndex,
          expectedStartRoute: startRoute,
          currentRoute: curRoute,
          currentStepLabel: cur.currentStepLabel,
          outcomes: cur.outcomes,
        );
      }
    }
  }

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
        if (choice == ReplayFailureChoice.retry) {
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
      _resolver.strictMatch = strictMatch.value;
      final int seqBeforeTap = recorder.routeChangeSeq;
      Future<String?> runStep() => _stepExecutor.executeStep(
        testCase: testCase,
        step: step,
        defaultStepTimeout: stepWaitTimeout,
        runtimeVars: _runtimeVars,
        caseApiSeqBefore: _caseApiSeqBefore,
        expectedNegativeApiSeqs: _expectedNegativeApiSeqs,
        activeAccount: _currentAccount,
        isCancelled: () => token != _runToken,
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
        ).ensure(seqBeforeTap: seqBeforeTap, retryTap: runStep);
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
          final ReplayFailureChoice choice = await _awaitFailureChoice(
            message: failures.last,
            token: token,
          );
          if (token != _runToken) return;
          switch (choice) {
            case ReplayFailureChoice.retry:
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

    // Automatic Baseline Screen Map regression check on the final screen.
    // If no baseline exists yet for this route and the run passed cleanly,
    // auto-save the screen map so future runs automatically detect popup/UI drift.
    if (baselineStore != null) {
      final String endRoute = recorder.currentRoute.trim();
      if (endRoute.isNotEmpty) {
        final ScreenSnapshotModel? base = baselineStore!.getForRoute(endRoute);
        final ScreenSnapshotModel live =
            SemanticsHitTester.captureScreenSnapshot(
          route: endRoute,
          screenKey: endRoute,
          trigger: base == null ? 'auto_pass' : 'replay_verify',
        );
        if (base != null && base.trigger != 'auto_pass') {
          final ScreenMapDiffModel diff = ScreenMapDiffModel.compare(
            current: live,
            baseline: base,
          );
          if (diff.hasRegression) {
            if (diff.missingKeys.isNotEmpty) {
              final String preview = diff.missingKeys.take(4).join(', ');
              final String more = diff.missingKeys.length > 4
                  ? ' (+${diff.missingKeys.length - 4})'
                  : '';
              failures.add(
                'Map Key lệch Bản chuẩn ($endRoute): mất ${diff.missingKeys.length} Key ($preview$more)',
              );
            }
            if (diff.changedLabels.isNotEmpty) {
              final ScreenLabelChangeModel first = diff.changedLabels.first;
              failures.add(
                'Map Key lệch chữ ($endRoute): ${diff.changedLabels.length} mục (VD ${first.key}: "${first.baselineLabel}" -> "${first.currentLabel}")',
              );
            }
          }
        } else if (base == null && failures.isEmpty && live.keys.isNotEmpty) {
          await baselineStore!.saveBaseline(live);
        }
      }
    }

    final List<RecordedApiEntryModel> newApis = apiInspector.entries
        .where((RecordedApiEntryModel e) => e.seq > apiSeqBefore)
        .toList();

    final List<ApiFingerprintModel> liveFingerprints = <ApiFingerprintModel>[];
    for (final RecordedApiEntryModel entry in newApis) {
      final ApiFingerprintModel? fp =
          ApiFingerprintModel.tryFromApiEntry(entry);
      if (fp != null) liveFingerprints.add(fp);
    }
    _lastCapturedFingerprints =
        List<ApiFingerprintModel>.unmodifiable(liveFingerprints);

    // Baseline API Payload Fingerprint comparison (catches false passes like
    // "bought 4 items -> run 2 bought only 3 items", AND validates negative
    // test cases expecting a specific 4xx / business error).
    final List<ApiFingerprintModel> baselineFps = testCase.apiFingerprints;
    if (baselineFps.isNotEmpty) {
      failures.addAll(
        ApiFingerprintModel.compareList(
          baseline: baselineFps,
          actual: liveFingerprints,
        ),
      );
    }

    final int newApiErrs = newApis
        .where(
          (RecordedApiEntryModel e) =>
              (e.isHttpError || e.isBusinessError) &&
              !_expectedNegativeApiSeqs.contains(e.seq) &&
              !ApiFingerprintModel.isExpectedNegativeError(
                entry: e,
                baseline: baselineFps,
              ),
        )
        .length;
    final int newPayloadErrs = newApis
        .where((RecordedApiEntryModel e) => e.hasPayloadViolation)
        .length;

    final _PendingForkRecord? forkReq = _pendingForkRecord;
    if (forkReq != null && cur.currentCaseIndex == cur.queue.length - 1) {
      _pendingForkRecord = null;
      _releaseResources();
      state.value = const ReplayState();
      recorder.startRecordingFromDraft(
        prefixSteps: forkReq.prefixSteps,
        suffixSteps: forkReq.suffixSteps,
        suggestedTitle: forkReq.suggestedTitle,
        suggestedExpected: forkReq.sourceCase.expectedResult,
        suggestedGroupName: forkReq.sourceCase.groupName,
        parentCaseCode: forkReq.sourceCase.caseCode,
      );
      return;
    }

    final ReplayState finishedCaseState = ReplayState(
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
      autoMode: _autoMode,
    );

    if (_autoMode) {
      final bool isClean = finishedCaseState.autoChecksClean;
      final SavedCaseStatus autoVerdict =
          isClean ? SavedCaseStatus.passed : SavedCaseStatus.failed;
      final String autoNote = isClean
          ? 'Tự động PASS ($executed/${runnable.length} bước)'
          : ReplayApiAssertEvaluator.buildAutoFailureNote(
              failures: failures,
              newApiErrs: newApiErrs,
              newPayloadErrs: newPayloadErrs,
            );
      final Uint8List? failShot =
          isClean ? null : await _tryCaptureFailureScreenshot();
      await store.updateVerdict(
        id: testCase.id,
        status: autoVerdict,
        note: autoNote,
        appVersion: _readConfig?.call().appVersion ?? '',
        baselineFingerprints: isClean && testCase.apiFingerprints.isEmpty
            ? liveFingerprints
            : null,
      );
      if (token != _runToken) return;
      final List<ReplayCaseOutcome> nextOutcomes = <ReplayCaseOutcome>[
        ...cur.outcomes,
        ReplayCaseOutcome(
          testCase: testCase.copyWith(status: autoVerdict, lastNote: autoNote),
          verdict: autoVerdict,
          stepsExecuted: executed,
          stepsFailed: failures.length,
          newApiErrors: newApiErrs,
          newPayloadErrors: newPayloadErrs,
          note: autoNote,
          screenshotBytes: failShot,
        ),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (token != _runToken) return;
      await _advanceQueue(cur: finishedCaseState, nextOutcomes: nextOutcomes);
      return;
    }

    state.value = finishedCaseState;
  }

  Future<Uint8List?> _tryCaptureFailureScreenshot() async {
    try {
      final ui.Image? img =
          await AutoTestScreenCapture.captureImage(pixelRatio: 1.5);
      if (img == null) return null;
      final ByteData? data =
          await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      return data?.buffer.asUint8List();
    } on Object {
      return null;
    }
  }

  /// Exposed for unit testing bracket & dot JSON path resolution
  /// (e.g. `vouchers[0].id`, `products[0].discountAmount`, `vouchers.0.id`).
  static Object? resolveJsonPath(Object? root, String path) =>
      ReplayApiAssertEvaluator.resolveJsonPath(root, path);

  void dispose() {
    stop();
    state.dispose();
    tapIndicator.dispose();
    dispatchingPointer.dispose();
  }
}

class _PendingForkRecord {
  const _PendingForkRecord({
    required this.sourceCase,
    required this.prefixSteps,
    required this.suffixSteps,
    required this.suggestedTitle,
  });

  final SavedTestCaseModel sourceCase;
  final List<RecordedStepModel> prefixSteps;
  final List<RecordedStepModel> suffixSteps;
  final String suggestedTitle;
}
