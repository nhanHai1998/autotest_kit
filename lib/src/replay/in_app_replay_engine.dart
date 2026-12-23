import 'dart:async';
import 'dart:convert';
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
import 'replay_pointer_driver.dart';
import 'replay_state.dart';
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

  late final ReplayPointerDriver _driver;
  late final ReplayTargetResolver _resolver;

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
  static const String kLoginRequiredSentinel = '__LOGIN_REQUIRED__';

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
    final AutoTestKitConfig? config = _readConfig?.call();
    final AutoTestRuntimeSettings? settings = _readSettings?.call();
    final TestAccountProfileModel? account = _currentAccount;
    final bool? isLoggedIn = config?.isLoggedInProvider?.call();

    // 1. Host-provided programmatic login / account switcher hook.
    if (config?.onEnsureLoggedIn != null &&
        account != null &&
        account.hasCredentials &&
        (isLoggedIn == null || !isLoggedIn)) {
      state.value = ReplayState(
        phase: ReplayPhase.running,
        queue: List<SavedTestCaseModel>.unmodifiable(cases),
        currentCaseIndex: 0,
        currentStepLabel: '🔐 Đang đảm bảo đăng nhập (${account.label})...',
        outcomes: const <ReplayCaseOutcome>[],
      );
      var loginOk = false;
      try {
        loginOk = await config!.onEnsureLoggedIn!(account);
      } on Object {
        loginOk = false;
      }
      if (token != _runToken) return cases;
      final bool hasLoginFallback =
          (settings?.loginCaseId.trim() ?? '').isNotEmpty;
      if (!loginOk && !hasLoginFallback) {
        _authAborted = true;
        _releaseResources();
        state.value = ReplayState(
          phase: ReplayPhase.completed,
          queue: List<SavedTestCaseModel>.unmodifiable(cases),
          currentCaseIndex: 0,
          autoMode: _autoMode,
          outcomes: <ReplayCaseOutcome>[
            ReplayCaseOutcome(
              testCase: cases.first,
              verdict: SavedCaseStatus.failed,
              stepsExecuted: 0,
              stepsFailed: 1,
              newApiErrors: 0,
              newPayloadErrors: 0,
              note:
                  'Đăng nhập tự động (${account.label}) thất bại — dừng sớm tránh chạy hụt ${cases.length} case',
            ),
          ],
        );
        return cases;
      }
    }

    // 2. Auto-prepend saved login case if still logged out & a loginCaseId is set.
    final bool stillLoggedOut = config?.isLoggedInProvider?.call() == false;
    final String loginId = settings?.loginCaseId.trim() ?? '';
    if (stillLoggedOut && loginId.isNotEmpty && cases.first.id != loginId) {
      for (final SavedTestCaseModel candidate in store.cases.value) {
        if (candidate.id == loginId) {
          return <SavedTestCaseModel>[candidate, ...cases];
        }
      }
    }

    // 3. Tester-safe Login Guard: if the app is still logged out, no account
    //    or login flow is configured, AND the selected case itself does not
    //    contain login steps, pause cleanly and wait for Tester to sign in
    //    (auto-resuming the instant `isLoggedInProvider` turns true!).
    if (stillLoggedOut && !_caseIncludesLoginSteps(cases.first)) {
      _authAborted = true;
      state.value = ReplayState(
        phase: ReplayPhase.waitingStartScreen,
        queue: List<SavedTestCaseModel>.unmodifiable(cases),
        currentCaseIndex: 0,
        expectedStartRoute: kLoginRequiredSentinel,
        currentRoute: recorder.currentRoute,
        currentStepLabel:
            '🔐 Bạn chưa đăng nhập — hãy đăng nhập vào chi nhánh cần test (hoặc thêm Tài khoản trong ⚙ Kết nối). Vào Trang chủ là case tự chạy ngay!',
        outcomes: const <ReplayCaseOutcome>[],
        autoMode: _autoMode,
      );
      unawaited(_watchForLoginThenStart(token: token));
      return cases;
    }

    return cases;
  }

  /// Detects whether [testCase] performs its own login steps so the login
  /// guard never blocks dedicated auth/login flows.
  bool _caseIncludesLoginSteps(SavedTestCaseModel testCase) {
    final String meta =
        '${testCase.route} ${testCase.groupName} ${testCase.caseCode} ${testCase.title}'
            .toLowerCase();
    if (meta.contains('login') ||
        meta.contains('dang_nhap') ||
        meta.contains('đăng nhập') ||
        meta.contains('/auth')) {
      return true;
    }
    final int checkCount =
        testCase.steps.length < 6 ? testCase.steps.length : 6;
    for (var i = 0; i < checkCount; i++) {
      final RecordedStepModel s = testCase.steps[i];
      final String sig =
          '${s.route} ${s.semanticsId} ${s.fallbackLabel}'.toLowerCase();
      if (sig.contains('account_login') ||
          sig.contains('login_username') ||
          sig.contains('login_loginbtn') ||
          sig.contains('dang_nhap')) {
        return true;
      }
    }
    return false;
  }

  Future<void> _watchForLoginThenStart({required int token}) async {
    // Poll up to 5 minutes while Tester signs in manually on the device.
    for (var i = 0; i < 750; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (token != _runToken) return;
      if (state.value.phase != ReplayPhase.waitingStartScreen) return;
      final bool? loggedIn = _readConfig?.call().isLoggedInProvider?.call();
      if (loggedIn == true) {
        // Give Home / PageBuilder a brief settle window after login redirect.
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (token != _runToken) return;
        if (state.value.phase != ReplayPhase.waitingStartScreen) return;
        await _prepareAndRunCurrentCase(token: token, skipRouteCheck: false);
        return;
      }
    }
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
    _caseApiSeqBefore = apiSeqBefore;
    _expectedNegativeApiSeqs.clear();
    _runtimeVars.clear();
    final String runId = _generateRunId();
    _runtimeVars['RUN_ID'] = runId;
    _runtimeVars['RUN_ID_8'] =
        runId.length >= 8 ? runId.substring(runId.length - 8) : runId;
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
        testCase: testCase,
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
        final String diag = (step.actionType == RecordedActionType.tap ||
                step.actionType == RecordedActionType.input)
            ? _diagnoseRouteMapDiff(recorder.currentRoute.trim())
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
        if (step.actionType == RecordedActionType.tap ||
            step.actionType == RecordedActionType.input ||
            isGateWait) {
          break;
        }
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
          : _buildAutoFailureNote(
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

  static String _buildAutoFailureNote({
    required List<String> failures,
    required int newApiErrs,
    required int newPayloadErrs,
  }) {
    final List<String> parts = <String>[];
    if (failures.isNotEmpty) parts.add(failures.first);
    if (newApiErrs > 0) parts.add('$newApiErrs lỗi API');
    if (newPayloadErrs > 0) parts.add('$newPayloadErrs lỗi Payload');
    return parts.isEmpty ? 'Tự động FAIL' : parts.join(' · ');
  }

  ({String value, String? error}) _resolveDynamicText({
    required String raw,
    required SavedTestCaseModel testCase,
    bool isMaskedPassword = false,
  }) {
    final TestAccountProfileModel account = _currentAccount ??
        const TestAccountProfileModel(id: 'empty', label: '');

    if (isMaskedPassword &&
        (raw.isEmpty || raw == '***' || raw == r'${PASSWORD}')) {
      if (account.password.isNotEmpty) {
        return (value: account.password, error: null);
      }
      final String? envPass = testCase.envVariables['PASSWORD'] ??
          testCase.envVariables['password'];
      if (envPass != null && envPass.isNotEmpty) {
        return (value: envPass, error: null);
      }
      return (
        value: '',
        error:
            'Thiếu mật khẩu (\${PASSWORD}) — hãy thêm/chọn Tài khoản kiểm thử trong Cài đặt trước khi chạy lại',
      );
    }

    final Map<String, String> combinedFallback = <String, String>{
      ...testCase.envVariables,
      ..._runtimeVars,
    };
    final ({String resolved, List<String> missingVariables}) res =
        account.resolveTemplate(
      raw,
      fallbackVariables: combinedFallback,
    );
    if (res.missingVariables.isNotEmpty) {
      final String missingList =
          res.missingVariables.map((String v) => '\${$v}').join(', ');
      return (
        value: '',
        error:
            'Thiếu biến đăng nhập/môi trường $missingList — hãy cấu hình Tài khoản kiểm thử trong Cài đặt',
      );
    }
    return (value: res.resolved, error: null);
  }

  Future<String?> _executeStep({
    required SavedTestCaseModel testCase,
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
        autoMode: _autoMode,
      );
    }

    final String devFilter = step.deviceFilter.trim().toLowerCase();
    if (devFilter.isNotEmpty) {
      final Size logical = _driver.logicalScreenSize();
      final bool isTablet = logical.shortestSide >= 600;
      if ((devFilter == 'phone' && isTablet) ||
          (devFilter == 'tablet' && !isTablet)) {
        return null;
      }
    }

    final Duration effectiveTimeout = step.timeoutMs > 0
        ? Duration(milliseconds: step.timeoutMs.clamp(400, 30000))
        : (step.optional
            ? const Duration(milliseconds: 1600)
            : stepWaitTimeout);

    switch (step.actionType) {
      case RecordedActionType.tap:
        final ({String value, String? error}) labelRes = _resolveDynamicText(
          raw: step.fallbackLabel,
          testCase: testCase,
        );
        if (labelRes.error != null) {
          return step.optional ? null : labelRes.error;
        }
        final RecordedStepModel effectiveTap =
            labelRes.value == step.fallbackLabel
                ? step
                : step.copyWith(fallbackLabel: labelRes.value);
        final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
            await _resolver.waitForStepPoint(
          step: effectiveTap,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: updateHudStatus,
        );
        if (resolved.point == null) {
          if (step.optional) return null;
          return resolved.error ??
              'Không tìm thấy "${effectiveTap.semanticsId.isNotEmpty ? effectiveTap.semanticsId : effectiveTap.fallbackLabel}" trên màn hình';
        }
        updateHudStatus(effectiveTap.humanAction);
        if (effectiveTap.tapPointPercent.isNotEmpty) {
          await _driver.dispatchTap(resolved.point!);
        } else {
          await _driver.performTap(
            position: resolved.point!,
            semanticsOwner: resolved.item?.semanticsOwner,
            tapActionNodeId: resolved.item?.tapActionNodeId,
          );
        }
        return null;

      case RecordedActionType.input:
        final ({String value, String? error}) inputRes = _resolveDynamicText(
          raw: step.textValue,
          testCase: testCase,
          isMaskedPassword: step.masked,
        );
        if (inputRes.error != null) {
          return step.optional ? null : inputRes.error;
        }
        if (step.semanticsId.isNotEmpty || step.fallbackLabel.isNotEmpty) {
          final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
              await _resolver.waitForStepPoint(
            step: step,
            timeout: effectiveTimeout,
            isCancelled: isCancelled,
            onWaitingStatus: updateHudStatus,
          );
          if (resolved.point == null) {
            if (step.optional) return null;
            return resolved.error ??
                'Không tìm thấy ô nhập "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}"';
          }
          updateHudStatus(step.humanAction);
          await _driver.performTap(
            position: resolved.point!,
            semanticsOwner: resolved.item?.semanticsOwner,
            tapActionNodeId: resolved.item?.tapActionNodeId,
          );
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
          if (step.optional) return null;
          final String display = step.masked ? '***' : inputRes.value;
          return 'Không tìm thấy ô nhập đang focus cho "$display"';
        }
        final String text = inputRes.value;
        editable.userUpdateTextEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
          SelectionChangedCause.keyboard,
        );
        return null;

      case RecordedActionType.swipe:
        if (step.note.startsWith('scrollUntilVisible:')) {
          final int maxScrolls = int.tryParse(step.note.split(':').last) ?? 5;
          final ({String value, String? error}) lblRes = _resolveDynamicText(
            raw: step.fallbackLabel,
            testCase: testCase,
          );
          final ({String value, String? error}) expRes = _resolveDynamicText(
            raw: step.expectedValue,
            testCase: testCase,
          );
          final ({String value, String? error}) txtRes = _resolveDynamicText(
            raw: step.textValue,
            testCase: testCase,
          );
          final RecordedStepModel resolvedScrollStep = step.copyWith(
            assertRule: AssertRuleType.visible,
            fallbackLabel: lblRes.error == null ? lblRes.value : step.fallbackLabel,
            expectedValue: expRes.error == null ? expRes.value : step.expectedValue,
            textValue: txtRes.error == null ? txtRes.value : step.textValue,
          );
          final String dir =
              step.swipeDirection.isNotEmpty ? step.swipeDirection : 'down';
          // Maestro direction DOWN means reveal lower content (swipe finger up).
          final String fingerDir = switch (dir.toLowerCase()) {
            'down' => 'up',
            'up' => 'down',
            'right' => 'left',
            'left' => 'right',
            _ => 'up',
          };
          for (var attempt = 0; attempt <= maxScrolls; attempt++) {
            final String? check = await _resolver.verifyAssertStep(
              step: resolvedScrollStep,
              runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
                ...testCase.envVariables,
                ..._runtimeVars,
              }),
              timeout: const Duration(milliseconds: 500),
              isCancelled: () => token != _runToken,
              onWaitingStatus: (_) {},
            );
            if (check == null) return null;
            if (attempt < maxScrolls) {
              await _driver.dispatchSwipe(
                fingerDir,
                pane: step.swipePane,
                verticalFraction: 0.24,
                preventFling: true,
              );
              await Future<void>.delayed(const Duration(milliseconds: 350));
            }
          }
          return step.optional
              ? null
              : 'Cuộn $maxScrolls lần vẫn không thấy "${resolvedScrollStep.semanticsId.isNotEmpty ? resolvedScrollStep.semanticsId : resolvedScrollStep.fallbackLabel}"';
        }
        await _driver.dispatchSwipe(step.swipeDirection, pane: step.swipePane);
        return null;

      case RecordedActionType.dismissKeyboard:
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        return null;

      case RecordedActionType.dismissOverlay:
        final Offset? pt = _driver.parsePercentPoint(step.tapPointPercent);
        if (pt != null) await _driver.dispatchTap(pt);
        return null;

      case RecordedActionType.captureVar:
        final ({String? value, String? error}) captured =
            await _resolver.captureKeyValue(
          step: step,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: updateHudStatus,
        );
        if (captured.error != null) {
          return step.optional ? null : captured.error;
        }
        if (step.variableName.isNotEmpty && captured.value != null) {
          _runtimeVars[step.variableName] = captured.value!;
        }
        return null;

      case RecordedActionType.assertPin:
        if (step.assertRule == AssertRuleType.apiResponse ||
            step.assertRule == AssertRuleType.apiPayload) {
          final String? apiErr = await _verifyApiAssertStep(
            step: step,
            timeout: effectiveTimeout,
            isCancelled: isCancelled,
          );
          return step.optional ? null : apiErr;
        }
        final ({String value, String? error}) expRes = _resolveDynamicText(
          raw: step.expectedValue,
          testCase: testCase,
        );
        if (expRes.error != null) return step.optional ? null : expRes.error;
        final ({String value, String? error}) txtRes = _resolveDynamicText(
          raw: step.textValue,
          testCase: testCase,
        );
        if (txtRes.error != null) return step.optional ? null : txtRes.error;
        final ({String value, String? error}) lblRes = _resolveDynamicText(
          raw: step.fallbackLabel,
          testCase: testCase,
        );
        if (lblRes.error != null) return step.optional ? null : lblRes.error;
        final RecordedStepModel effectiveAssert = step.copyWith(
          expectedValue: expRes.value,
          textValue: txtRes.value,
          fallbackLabel: lblRes.value,
        );
        final String? assertErr = await _resolver.verifyAssertStep(
          step: effectiveAssert,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: updateHudStatus,
          runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
            ...testCase.envVariables,
            ..._runtimeVars,
          }),
        );
        return step.optional ? null : assertErr;

      case RecordedActionType.routeChange:
      case RecordedActionType.bugMark:
        return null;
    }
  }

  /// Compares the live screen's Key map against the saved baseline for [route]
  /// when a tap/input step fails, surfacing possible popup/overlay obstruction.
  String _diagnoseRouteMapDiff(String route) {
    if (baselineStore == null || route.isEmpty) return '';
    final ScreenSnapshotModel? base = baselineStore!.getForRoute(route);
    if (base == null) return '';
    final ScreenSnapshotModel live = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'replay_diag',
    );
    final ScreenMapDiffModel diff = ScreenMapDiffModel.compare(
      current: live,
      baseline: base,
    );
    final List<String> parts = <String>[];
    if (diff.addedKeys.isNotEmpty) {
      final String preview = diff.addedKeys.take(3).join(', ');
      parts.add('+${diff.addedKeys.length} key lạ: $preview');
    }
    if (diff.missingKeys.isNotEmpty) {
      final String preview = diff.missingKeys.take(3).join(', ');
      parts.add('thiếu ${diff.missingKeys.length} key: $preview');
    }
    if (parts.isEmpty) return '';
    return 'nghi bị popup/màn khác che — ${parts.join(', ')}';
  }

  static String _generateRunId() {
    final DateTime now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(now.month)}${two(now.day)}${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  Future<String?> _verifyApiAssertStep({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
  }) async {
    final String endpointPattern = step.semanticsId.trim();
    if (endpointPattern.isEmpty) return null;

    bool matchesEndpoint(RecordedApiEntryModel e) {
      final String target = '${e.path} ${e.fullUrl}';
      if (target.contains(endpointPattern)) return true;
      try {
        return RegExp(endpointPattern).hasMatch(target);
      } on Object {
        return false;
      }
    }

    RecordedApiEntryModel? matched;
    final DateTime deadline = DateTime.now().add(
      Duration(milliseconds: timeout.inMilliseconds.clamp(500, 10000)),
    );
    while (!isCancelled()) {
      final List<RecordedApiEntryModel> candidates = apiInspector.entries
          .where(
            (RecordedApiEntryModel e) =>
                e.seq > _caseApiSeqBefore && matchesEndpoint(e),
          )
          .toList();
      if (candidates.isNotEmpty) {
        // entries are newest-first
        matched = candidates.first;
        break;
      }
      if (DateTime.now().isAfter(deadline)) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    if (matched == null) {
      return 'Không ghi nhận API khớp "$endpointPattern"';
    }

    if (step.assertRule == AssertRuleType.apiResponse) {
      final String rawExpected = step.expectedValue.trim().toLowerCase();
      if (rawExpected == 'error' ||
          rawExpected == '4xx' ||
          rawExpected == 'false' ||
          rawExpected == 'reject') {
        if (!matched.isHttpError && !matched.isBusinessError) {
          return 'API ${matched.method} ${matched.path}: Kỳ vọng lỗi/từ chối nhưng trả HTTP ${matched.statusCode} (thành công)';
        }
        _expectedNegativeApiSeqs.add(matched.seq);
        return null;
      }
      final int? expectedCode = int.tryParse(rawExpected);
      if (expectedCode != null) {
        if (matched.statusCode != expectedCode) {
          return 'API ${matched.method} ${matched.path}: HTTP ${matched.statusCode} != $expectedCode';
        }
        if (expectedCode >= 400 || matched.isBusinessError) {
          _expectedNegativeApiSeqs.add(matched.seq);
        }
        return null;
      }
      if (matched.statusCode < 200 || matched.statusCode >= 300) {
        return 'API ${matched.method} ${matched.path}: HTTP ${matched.statusCode}';
      }
      return null;
    }

    // apiPayload checks: notNull:a,b;nonEmpty:c,d
    if (step.expectedValue.isEmpty) return null;
    Object? decoded;
    try {
      decoded = matched.requestBodyJson.isNotEmpty
          ? jsonDecode(matched.requestBodyJson)
          : null;
    } on Object {
      decoded = null;
    }
    if (decoded is! Map<Object?, Object?>) return null;
    for (final String clause in step.expectedValue.split(';')) {
      final int sep = clause.indexOf(':');
      if (sep <= 0) continue;
      final String op = clause.substring(0, sep).trim();
      final List<String> fields = clause
          .substring(sep + 1)
          .split(',')
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList();
      for (final String fieldPath in fields) {
        final Object? val = resolveJsonPath(decoded, fieldPath);
        if (op == 'notNull' && val == null) {
          return 'Payload ${matched.path}: trường "$fieldPath" bị null/thiếu';
        }
        if (op == 'nonEmpty' &&
            (val == null ||
                (val is String && val.isEmpty) ||
                (val is List && val.isEmpty) ||
                (val is Map && val.isEmpty))) {
          return 'Payload ${matched.path}: trường "$fieldPath" bị rỗng';
        }
      }
    }
    return null;
  }

  /// Exposed for unit testing bracket & dot JSON path resolution
  /// (e.g. `vouchers[0].id`, `products[0].discountAmount`, `vouchers.0.id`).
  static Object? resolveJsonPath(Object? root, String path) {
    Object? cur = root;
    final String normalized = path.replaceAllMapped(
      RegExp(r'\[(\d+)\]'),
      (Match m) => '.${m.group(1)}',
    );
    for (final String seg in normalized.split('.')) {
      if (seg.isEmpty) continue;
      if (cur is Map<Object?, Object?>) {
        cur = cur[seg];
      } else if (cur is List<Object?>) {
        final int? idx = int.tryParse(seg);
        if (idx == null || idx < 0 || idx >= cur.length) return null;
        cur = cur[idx];
      } else {
        return null;
      }
    }
    return cur;
  }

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
