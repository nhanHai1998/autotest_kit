part of 'autotest_action_recorder.dart';

extension _ActionRecorderSteps on AutoTestActionRecorder {
  /// Marks the most recent tap/input step (within 8s) with a warning when an
  /// API error arrives right after it, so QA can spot & delete accidental or
  /// failed steps (e.g. a `Lưu tạm` that returned `WAREHOUSE_OVER_STOCK`).
  void _onApiErrorCountChanged() {
    final int count = apiInspector.apiErrorCount.value;
    final bool increased = count > _lastSeenApiErrorCount;
    _lastSeenApiErrorCount = count;
    if (!increased || !isRecording.value || _steps.isEmpty) return;
    RecordedApiEntryModel? bad;
    for (final RecordedApiEntryModel e in apiInspector.entries) {
      if (e.hasApiError) {
        bad = e;
        break;
      }
    }
    if (bad == null) return;
    final DateTime now = DateTime.now();
    for (var i = _steps.length - 1; i >= 0; i--) {
      final RecordedStepModel s = _steps[i];
      if (s.actionType != RecordedActionType.tap &&
          s.actionType != RecordedActionType.input) {
        continue;
      }
      final DateTime? ts = DateTime.tryParse(s.timestampIso);
      if (ts == null || now.difference(ts).inSeconds > 8) return;
      if (s.note.startsWith('⚠️')) return;
      final String summary =
          bad.errorSummary.isNotEmpty ? ' · ${bad.errorSummary}' : '';
      _steps[i] = s.copyWith(
        note:
            '⚠️ API lỗi sau bước này: ${bad.method} ${bad.path} → ${bad.statusCode}$summary — thao tác nhầm thì xoá bước; nếu lỗi này là ĐÚNG (vd hết hàng) bấm "Lỗi này là đúng"',
      );
      lastRecordedStep.value = _steps[i];
      return;
    }
  }

  bool _sameInputTarget(RecordedStepModel step, FlushedInputEvent event) {
    if (step.actionType != RecordedActionType.input) return false;
    if (step.route != event.route) return false;
    if (event.semanticsId.isNotEmpty) {
      return step.semanticsId == event.semanticsId;
    }
    return step.semanticsId.isEmpty && step.fallbackLabel == event.label;
  }

  void _recordFlushedInput(FlushedInputEvent event) {
    final String storedText = event.masked ? r'${PASSWORD}' : event.text;
    // Strip a phantom dismissOverlay sandwiched between keystrokes on the
    // exact same input field (e.g. custom numpad taps).
    if (_steps.length >= 2 &&
        _steps.last.actionType == RecordedActionType.dismissOverlay &&
        _steps.last.route == event.route &&
        _sameInputTarget(_steps[_steps.length - 2], event)) {
      _steps.removeLast();
    }
    if (_steps.isNotEmpty && _sameInputTarget(_steps.last, event)) {
      final RecordedStepModel last = _steps.last;
      if (last.textValue == storedText) return;
      final RecordedStepModel merged = last.copyWith(
        timestampIso: DateTime.now().toIso8601String(),
        textValue: storedText,
        masked: event.masked,
      );
      _steps[_steps.length - 1] = merged;
      stepCount.value = _steps.length;
      lastRecordedStep.value = merged;
      return;
    }
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.input,
        route: event.route,
        semanticsId: event.semanticsId,
        fallbackLabel: event.label,
        textValue: storedText,
        masked: event.masked,
        missingTestId: event.semanticsId.isEmpty,
      ),
    );
  }

  void _addBugReport(RecordedBugModel bug) {
    _bugs.add(bug);
    if (isRecording.value) {
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: bug.timestampIso,
          actionType: RecordedActionType.bugMark,
          route: bug.route,
          note: '[${bug.category.labelVi}] ${bug.title}',
        ),
      );
    }
  }

  RecordedStepModel _addCaptureVarStep({
    required SemanticsHitResult? hit,
    required String variableName,
    required String note,
  }) {
    final String capturedText = hit?.toggleState != null
        ? (hit!.toggleState! ? 'ON' : 'OFF')
        : ((hit?.value.isNotEmpty ?? false)
            ? hit!.value
            : (hit?.label ?? ''));
    final RecordedStepModel step = RecordedStepModel(
      stepIndex: _steps.length + 1,
      timestampIso: DateTime.now().toIso8601String(),
      actionType: RecordedActionType.captureVar,
      route: currentRoute,
      semanticsId: hit?.identifier ?? '',
      fallbackLabel: hit?.label ?? '',
      textValue: capturedText,
      missingTestId: hit == null || hit.identifier.isEmpty,
      variableName: variableName.trim(),
      bounds: hit?.bounds,
      note: note.trim().isNotEmpty
          ? note.trim()
          : 'Nhớ biến ${variableName.trim()} = $capturedText',
    );
    _steps.add(step);
    stepCount.value = _steps.length;
    return step;
  }

  RecordedStepModel _addAssertStep({
    required SemanticsHitResult? hit,
    required AssertRuleType rule,
    required String expectedValue,
    required String whenCondition,
    required String note,
  }) {
    final String capturedText = hit?.toggleState != null
        ? (hit!.toggleState! ? 'ON' : 'OFF')
        : ((hit?.value.isNotEmpty ?? false)
            ? hit!.value
            : (hit?.label ?? ''));
    final RecordedStepModel step = RecordedStepModel(
      stepIndex: _steps.length + 1,
      timestampIso: DateTime.now().toIso8601String(),
      actionType: RecordedActionType.assertPin,
      route: currentRoute,
      semanticsId: hit?.identifier ?? '',
      fallbackLabel: hit?.label ?? '',
      textValue: capturedText,
      missingTestId: hit == null || hit.identifier.isEmpty,
      assertRule: rule,
      expectedValue: expectedValue.trim(),
      whenCondition: whenCondition.trim(),
      bounds: hit?.bounds,
      note: note.trim().isNotEmpty ? note.trim() : 'Pinned by QA',
    );
    _addStep(step);
    return step;
  }

  RecordedStepModel? _undoLastActionStep() {
    if (_steps.isEmpty) return null;
    while (_steps.length > 1 &&
        _steps.last.actionType == RecordedActionType.routeChange) {
      _steps.removeLast();
    }
    final RecordedStepModel removed = _steps.removeLast();
    stepCount.value = _steps.length;
    return removed;
  }

  void _removeStepAt(int index) {
    if (index < 0 || index >= _steps.length) return;
    _steps.removeAt(index);
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

  void _removeStepsAt(Set<int> indices) {
    if (indices.isEmpty) return;
    final List<int> sortedDesc = indices
        .where((int i) => i >= 0 && i < _steps.length)
        .toList()
      ..sort((int a, int b) => b.compareTo(a));
    for (final int idx in sortedDesc) {
      _steps.removeAt(idx);
    }
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

  void _markApiErrorExpected(int index) {
    if (index < 0 || index >= _steps.length) return;
    final RecordedStepModel s = _steps[index];
    final RegExpMatch? m =
        RegExp(r'API lỗi sau bước này: (\w+) (\S+) →').firstMatch(s.note);
    if (m == null) return;
    final String path = m.group(2)!;
    _steps[index] = s.copyWith(
      note: '✅ Lỗi API này là đúng kỳ vọng (đã ghim: "$path" phải trả lỗi)',
    );
    _steps.insert(
      index + 1,
      RecordedStepModel(
        stepIndex: index + 2,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.assertPin,
        route: s.route,
        semanticsId: path,
        assertRule: AssertRuleType.apiResponse,
        expectedValue: 'error',
        note: 'Kỳ vọng API lỗi (đúng nghiệp vụ)',
      ),
    );
    for (var i = 0; i < _steps.length; i++) {
      _steps[i] = _steps[i].copyWith(stepIndex: i + 1);
    }
    stepCount.value = _steps.length;
  }

  RecordedSessionModel _buildSession({
    required String sessionName,
    required String testerName,
    required String deviceSummary,
    required String caseCode,
    required String suiteName,
    required String expectedResult,
    required String notes,
    required bool isBaseline,
  }) {
    _inputTracker.observeNow();
    _inputTracker.flush();
    final String nowIso = DateTime.now().toIso8601String();
    return RecordedSessionModel(
      caseCode: caseCode.trim(),
      suiteName: suiteName.trim(),
      expectedResult: expectedResult.trim(),
      isBaseline: isBaseline,
      sessionName:
          sessionName.trim().isEmpty ? 'recorded_flow' : sessionName.trim(),
      appId: _config.appId,
      appName: _config.appName,
      environment: _config.environment,
      startedAtIso: _startedAtIso.isEmpty ? nowIso : _startedAtIso,
      endedAtIso: nowIso,
      testerName: testerName,
      appVersion: _config.appVersion,
      deviceSummary: deviceSummary,
      notes: notes,
      metadata: _config.metadataProvider?.call() ?? const <String, String>{},
      steps: List<RecordedStepModel>.unmodifiable(_steps),
      apiEntries: apiInspector.chronologicalEntries,
      bugs: List<RecordedBugModel>.unmodifiable(_bugs),
      flutterErrors: _errorHook.errors,
      screenSnapshots: Map<String, ScreenSnapshotModel>.unmodifiable(
        _screenSnapshots,
      ),
    );
  }

  Map<String, String> _capturedVariables() {
    final Map<String, String> vars = <String, String>{};
    for (final RecordedStepModel s in _steps) {
      if (s.actionType == RecordedActionType.captureVar &&
          s.variableName.trim().isNotEmpty) {
        vars[s.variableName.trim()] = s.textValue;
      }
    }
    return Map<String, String>.unmodifiable(vars);
  }

  void _addStep(RecordedStepModel step) {
    _steps.add(step);
    stepCount.value = _steps.length;
    lastRecordedStep.value = step;
  }
}
