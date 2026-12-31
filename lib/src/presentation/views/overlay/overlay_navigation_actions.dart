part of 'autotest_floating_overlay.dart';

extension _OverlayNavigationActions on _AutoTestFloatingOverlayState {
  NavigatorState? _resolveNavigator(BuildContext context) {
    final NavigatorState? direct =
        widget.navigatorKey?.currentState ??
        Navigator.maybeOf(context, rootNavigator: true);
    if (direct != null) return direct;
    NavigatorState? found;
    void visitor(Element el) {
      if (found != null) return;
      if (el is StatefulElement && el.state is NavigatorState) {
        found = el.state as NavigatorState;
        return;
      }
      el.visitChildren(visitor);
    }

    context.visitChildElements(visitor);
    return found;
  }

  String _deviceSummary(BuildContext context) =>
      OverlayReportHelpers.deviceSummary(context);

  Future<T?> _pushPage<T>(Widget page) async {
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) return null;
    AutoTestKit.recorder.setPaused(true);
    _setState(() {
      _isExpanded = false;
      _isOverlaySheetOpen = true;
    });
    try {
      return await nav.push<T>(MaterialPageRoute<T>(builder: (_) => page));
    } finally {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() => _isOverlaySheetOpen = false);
      }
    }
  }

  Future<void> _openBugReporter({bool preferFreshScreenshot = false}) async {
    final BugReportDraftModel? draft = AutoTestKit.pendingBugDraft;
    final String route = AutoTestKit.recorder.currentRoute;
    final String device = _deviceSummary(context);
    final SafeAreaOverlaySpec safeArea = SafeAreaOverlaySpec.fromInsets(
      viewPadding: MediaQuery.viewPaddingOf(context),
      screenSize: MediaQuery.sizeOf(context),
    );

    _setState(() => _isExpanded = false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      AutoTestKit.recorder.captureCurrentScreen(trigger: 'bug_report');
    } catch (_) {
      // Never block Bug Reporter if semantics snapshot fails on current route.
    }
    final bool reuseDraftImage =
        !preferFreshScreenshot && draft?.capturedImage != null;
    final ui.Image? captured = reuseDraftImage
        ? draft!.capturedImage
        : await AutoTestScreenCapture.captureImage();
    if (!mounted) return;
    if (_resolveNavigator(context) == null) {
      _showQuickToast('Không tìm thấy Navigator để mở Báo lỗi.');
      return;
    }

    final bool? stopSessionAfterBug = await _pushPage<bool>(
      BugAnnotatorPage(
        capturedImage: captured,
        route: draft != null && !preferFreshScreenshot ? draft.route : route,
        deviceSummary: device,
        initialDraft: draft,
        safeAreaOverlay: safeArea,
        initialStep: preferFreshScreenshot ? 0 : (draft?.step ?? 0),
        onQuickSent: (String ch) => _showQuickToast('⚡ Đã gửi nhanh tới $ch!'),
      ),
    );
    if (!mounted) return;
    if (stopSessionAfterBug == true && AutoTestKit.recorder.isRecording.value) {
      AutoTestKit.recorder.stopRecording();
      await _pushPage<void>(
        SessionReviewPage(deviceSummary: _deviceSummary(context)),
      );
    }
  }

  Future<void> _openSavedCasesAndReplay() async {
    final SavedCasesPageResult? result =
        await _pushPage<SavedCasesPageResult>(const SavedCasesPage());
    if (!mounted || result == null) return;
    final CaseStudioForkRecordAction? fork = result.forkRecord;
    if (fork != null) {
      _setState(() {
        _isExpanded = false;
        _isDocked = true;
      });
      _showQuickToast(
        fork.isInsertMode
            ? '➕ Chạy ${fork.prefixSteps.length} bước đầu rồi bật Ghi chèn (+${fork.suffixSteps.length} bước đuôi)...'
            : '🔀 Chạy ${fork.prefixSteps.length} bước đầu rồi bật Ghi rẽ nhánh...',
      );
      unawaited(
        AutoTestKit.replayer.replayUpToAndRecord(
          sourceCase: fork.sourceCase,
          prefixSteps: fork.prefixSteps,
          suffixSteps: fork.suffixSteps,
        ),
      );
      return;
    }
    if (result.replayCases.isEmpty) return;
    _setState(() {
      _isExpanded = false;
      _isDocked = true;
    });
    unawaited(AutoTestKit.replayer.startQueue(result.replayCases));
  }

  Future<void> _reportFailedReplayedCase(
    SavedTestCaseModel testCase,
    ReplayState replayState,
  ) async {
    final String route = AutoTestKit.recorder.currentRoute;
    final String device = _deviceSummary(context);
    final BugAnnotatorPage page =
        await OverlayReportHelpers.buildFailedReplayBugPage(
      testCase: testCase,
      replayState: replayState,
      route: route,
      device: device,
    );
    if (!mounted) return;

    await _pushPage<bool>(page);
    if (!mounted) return;
    await AutoTestKit.replayer.submitVerdict(
      verdict: SavedCaseStatus.failed,
      note: replayState.stepFailures.isNotEmpty
          ? replayState.stepFailures.first
          : 'Tester xác nhận vẫn lỗi khi chạy lại',
    );
  }

  Future<void> _sendReplaySummaryToDiscord(ReplayState state) async {
    final String toast =
        await OverlayReportHelpers.sendReplaySummaryToDiscord(state);
    _showQuickToast(toast);
  }

  Future<void> _exportReplaySummaryCsv(ReplayState state) async {
    final String toast = await ReplayBatchCsvExporter.copyAndSave(
      state: state,
      config: AutoTestKit.config,
    );
    _showQuickToast(toast);
  }

  Future<void> _openNetworkChaosSheet() async {
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) return;
    _setState(() {
      _isExpanded = false;
      _isOverlaySheetOpen = true;
    });
    try {
      await showNetworkChaosSheet(nav.context);
    } finally {
      if (mounted) {
        _setState(() => _isOverlaySheetOpen = false);
      }
    }
  }

  Future<void> _toggleRecording() async {
    if (AutoTestKit.recorder.isRecording.value) {
      AutoTestKit.recorder.stopRecording();
      await _pushPage(
        SessionReviewPage(deviceSummary: _deviceSummary(context)),
      );
    } else {
      AutoTestKit.recorder.startRecording();
      _setState(() {
        _isExpanded = false;
        _isDocked = true;
      });
    }
  }

  void _onOsScreenshotCaptured() {
    if (!mounted || _isOverlaySheetOpen) return;
    _screenshotBannerTimer?.cancel();
    _setState(() => _showScreenshotBanner = true);
    _screenshotBannerTimer = Timer(const Duration(seconds: 7), () {
      if (mounted) _setState(() => _showScreenshotBanner = false);
    });
  }

  void _dismissScreenshotBanner() {
    _screenshotBannerTimer?.cancel();
    if (mounted) _setState(() => _showScreenshotBanner = false);
  }
}
