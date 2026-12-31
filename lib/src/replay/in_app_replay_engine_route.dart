part of 'in_app_replay_engine.dart';

extension _InAppReplayEngineRoute on InAppReplayEngine {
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
    final Future<void> Function(String, bool)? resetHook =
        _readConfig?.call().onResetStateBeforeCase;
    if (resetHook != null && (cur.currentCaseIndex > 0 || prevFailed)) {
      try {
        await resetHook(testCase.caseCode, prevFailed);
      } on Object {
        // Never abort replay if the host app's clean-state hook throws.
      }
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
}
