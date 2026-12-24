part of 'autotest_action_recorder.dart';

extension _ActionRecorderLifecycleCapture on AutoTestActionRecorder {
  void _shutdown() {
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

  void _startRecording() {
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

  void _startRecordingFromDraft({
    required List<RecordedStepModel> prefixSteps,
    required List<RecordedStepModel> suffixSteps,
    required String suggestedTitle,
    required String suggestedExpected,
    required String suggestedGroupName,
    required String parentCaseCode,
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

  void _setPaused(bool paused) {
    if (!isRecording.value || isPaused.value == paused) return;
    if (paused) {
      _inputTracker.observeNow();
      _inputTracker.flush();
      _clearPointerSnapshot();
      _inputTracker.reset();
    }
    isPaused.value = paused;
  }

  void _stopRecording() {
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

  ScreenSnapshotModel _captureCurrentScreen({
    required String trigger,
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

  List<VisualKeyItem> _captureVisualKeyItems() {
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

  Future<List<VisualKeyItem>> _captureVisualKeyItemsAsync({
    required bool saveSnapshotIfRecording,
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

  void _dispose() {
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
