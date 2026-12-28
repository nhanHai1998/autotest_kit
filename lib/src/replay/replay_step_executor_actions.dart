part of 'replay_step_executor.dart';

extension _ReplayStepExecutorActions on ReplayStepExecutor {
  Future<String?> _executeTap({
    required SavedTestCaseModel testCase,
    required RecordedStepModel step,
    required Duration effectiveTimeout,
    required Map<String, String> runtimeVars,
    required TestAccountProfileModel? activeAccount,
    required bool Function() isCancelled,
    required void Function(String label) onHudStatus,
    bool forceSemanticsTap = false,
  }) async {
    final ({String value, String? error}) labelRes = resolveDynamicText(
      raw: step.fallbackLabel,
      testCase: testCase,
      runtimeVars: runtimeVars,
      activeAccount: activeAccount,
    );
    if (labelRes.error != null) {
      return step.optional ? null : labelRes.error;
    }
    final RecordedStepModel effectiveTap =
        labelRes.value == step.fallbackLabel
            ? step
            : step.copyWith(fallbackLabel: labelRes.value);
    final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
        await resolver.waitForStepPoint(
      step: effectiveTap,
      timeout: effectiveTimeout,
      isCancelled: isCancelled,
      onWaitingStatus: onHudStatus,
    );
    if (resolved.point == null) {
      if (step.optional) return null;
      return resolved.error ??
          'Không tìm thấy "${effectiveTap.semanticsId.isNotEmpty ? effectiveTap.semanticsId : effectiveTap.fallbackLabel}" trên màn hình';
    }
    onHudStatus(effectiveTap.humanAction);
    // Real pointer tap at the recorded in-widget spot (what the user did)
    // for local-% steps and explicit YAML `point:` steps.
    final bool useWidgetRelativeTap =
        !forceSemanticsTap &&
        (effectiveTap.tapLocalPercent.isNotEmpty ||
            (effectiveTap.tapPointPercent.isNotEmpty &&
                effectiveTap.bounds == null));
    if (useWidgetRelativeTap) {
      await driver.dispatchTap(resolved.point!);
    } else {
      await driver.performTap(
        position: resolved.point!,
        semanticsOwner: resolved.item?.semanticsOwner,
        tapActionNodeId: resolved.item?.tapActionNodeId,
      );
    }
    return null;
  }

  Future<String?> _executeInput({
    required SavedTestCaseModel testCase,
    required RecordedStepModel step,
    required Duration effectiveTimeout,
    required Map<String, String> runtimeVars,
    required TestAccountProfileModel? activeAccount,
    required bool Function() isCancelled,
    required void Function(String label) onHudStatus,
  }) async {
    final ({String value, String? error}) inputRes = resolveDynamicText(
      raw: step.textValue,
      testCase: testCase,
      runtimeVars: runtimeVars,
      activeAccount: activeAccount,
      isMaskedPassword: step.masked,
    );
    if (inputRes.error != null) {
      return step.optional ? null : inputRes.error;
    }
    if (step.semanticsId.isNotEmpty || step.fallbackLabel.isNotEmpty) {
      final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
          await resolver.waitForStepPoint(
        step: step,
        timeout: effectiveTimeout,
        isCancelled: isCancelled,
        onWaitingStatus: onHudStatus,
      );
      if (resolved.point == null) {
        if (step.optional) return null;
        return resolved.error ??
            'Không tìm thấy ô nhập "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}"';
      }
      onHudStatus(step.humanAction);
      await driver.performTap(
        position: resolved.point!,
        semanticsOwner: resolved.item?.semanticsOwner,
        tapActionNodeId: resolved.item?.tapActionNodeId,
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (isCancelled()) return null;
    EditableTextState? editable = driver.findFocusedEditableText();
    for (var retry = 0; retry < 5 && editable == null; retry++) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (isCancelled()) return null;
      editable = driver.findFocusedEditableText();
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
  }

  Future<String?> _executeSwipe({
    required SavedTestCaseModel testCase,
    required RecordedStepModel step,
    required Map<String, String> runtimeVars,
    required TestAccountProfileModel? activeAccount,
    required bool Function() isCancelled,
  }) async {
    if (step.note.startsWith('scrollUntilVisible:')) {
      final int maxScrolls = int.tryParse(step.note.split(':').last) ?? 5;
      final ({String value, String? error}) lblRes = resolveDynamicText(
        raw: step.fallbackLabel,
        testCase: testCase,
        runtimeVars: runtimeVars,
        activeAccount: activeAccount,
      );
      final ({String value, String? error}) expRes = resolveDynamicText(
        raw: step.expectedValue,
        testCase: testCase,
        runtimeVars: runtimeVars,
        activeAccount: activeAccount,
      );
      final ({String value, String? error}) txtRes = resolveDynamicText(
        raw: step.textValue,
        testCase: testCase,
        runtimeVars: runtimeVars,
        activeAccount: activeAccount,
      );
      final RecordedStepModel resolvedScrollStep = step.copyWith(
        assertRule: AssertRuleType.visible,
        fallbackLabel:
            lblRes.error == null ? lblRes.value : step.fallbackLabel,
        expectedValue:
            expRes.error == null ? expRes.value : step.expectedValue,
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
        final String? check = await resolver.verifyAssertStep(
          step: resolvedScrollStep,
          runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
            ...testCase.envVariables,
            ...runtimeVars,
          }),
          timeout: const Duration(milliseconds: 500),
          isCancelled: isCancelled,
          onWaitingStatus: (_) {},
        );
        if (check == null) return null;
        if (attempt < maxScrolls) {
          await driver.dispatchSwipe(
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
    await driver.dispatchSwipe(
      step.swipeDirection,
      pane: step.swipePane,
      swipePath: step.swipePath,
    );
    // Let the list settle (fling) before the next step resolves its target.
    await Future<void>.delayed(const Duration(milliseconds: 380));
    return null;
  }

  Future<String?> _executeAssertPin({
    required SavedTestCaseModel testCase,
    required RecordedStepModel step,
    required Duration effectiveTimeout,
    required Map<String, String> runtimeVars,
    required int caseApiSeqBefore,
    int caseToastSeqBefore = 0,
    required Set<int> expectedNegativeApiSeqs,
    required TestAccountProfileModel? activeAccount,
    required bool Function() isCancelled,
    required void Function(String label) onHudStatus,
  }) async {
    if (step.whenCondition.trim().isNotEmpty) {
      final Map<String, String> allVars = <String, String>{
        ...AutoTestKit.resolveAppConfigVariables(),
        ...testCase.envVariables,
        ...runtimeVars,
      };
      final ConditionEvaluationResult condRes =
          StepConditionEvaluator.evaluate(
        condition: step.whenCondition,
        variables: allVars,
        apiEntries: apiAssertEvaluator.apiInspector.entries,
      );
      if (!condRes.matched) {
        onHudStatus('⏭ Bỏ qua (${condRes.summary})');
        return null;
      }
    }
    if (step.assertRule == AssertRuleType.toast) {
      final String expectedText = AssertRuleEvaluator.expandDynamicReferences(
        raw: step.expectedValue.isNotEmpty ? step.expectedValue : step.textValue,
        variables: <String, String>{...testCase.envVariables, ...runtimeVars},
        apiEntries: apiAssertEvaluator.apiInspector.entries,
      ).trim();
      final String expectedType = step.semanticsId
          .replaceFirst('toast:', '')
          .trim()
          .toLowerCase();
      final DateTime deadline = DateTime.now().add(
        Duration(milliseconds: effectiveTimeout.inMilliseconds.clamp(500, 10000)),
      );
      while (!isCancelled()) {
        final List<RecordedToastEntryModel> toasts =
            AutoTestKit.toastHistory.entriesAfter(caseToastSeqBefore);
        for (final RecordedToastEntryModel t in toasts) {
          final bool typeOk = expectedType.isEmpty ||
              expectedType == 'any' ||
              t.type == expectedType;
          final bool textOk = expectedText.isEmpty ||
              t.message.toLowerCase().contains(expectedText.toLowerCase());
          if (typeOk && textOk) {
            return null;
          }
        }
        if (DateTime.now().isAfter(deadline)) break;
        onHudStatus('⏳ Đang chờ Toast "$expectedText"...');
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      final List<RecordedToastEntryModel> seen =
          AutoTestKit.toastHistory.entriesAfter(caseToastSeqBefore);
      final String seenDesc = seen.isEmpty
          ? 'chưa có Toast nào xuất hiện'
          : 'Toast gần nhất: "${seen.first.message}" (${seen.first.type})';
      final String toastErr =
          'Không thấy Toast "${expectedText.isNotEmpty ? expectedText : expectedType}" ($seenDesc)';
      return step.optional ? null : toastErr;
    }
    if (step.assertRule == AssertRuleType.apiResponse ||
        step.assertRule == AssertRuleType.apiPayload) {
      final String? apiErr = await apiAssertEvaluator.verifyApiAssertStep(
        step: step,
        timeout: effectiveTimeout,
        caseApiSeqBefore: caseApiSeqBefore,
        expectedNegativeApiSeqs: expectedNegativeApiSeqs,
        isCancelled: isCancelled,
      );
      return step.optional ? null : apiErr;
    }
    final ({String value, String? error}) expRes = resolveDynamicText(
      raw: step.expectedValue,
      testCase: testCase,
      runtimeVars: runtimeVars,
      activeAccount: activeAccount,
    );
    if (expRes.error != null) return step.optional ? null : expRes.error;
    final ({String value, String? error}) txtRes = resolveDynamicText(
      raw: step.textValue,
      testCase: testCase,
      runtimeVars: runtimeVars,
      activeAccount: activeAccount,
    );
    if (txtRes.error != null) return step.optional ? null : txtRes.error;
    final ({String value, String? error}) lblRes = resolveDynamicText(
      raw: step.fallbackLabel,
      testCase: testCase,
      runtimeVars: runtimeVars,
      activeAccount: activeAccount,
    );
    if (lblRes.error != null) return step.optional ? null : lblRes.error;
    final RecordedStepModel effectiveAssert = step.copyWith(
      expectedValue: expRes.value,
      textValue: txtRes.value,
      fallbackLabel: lblRes.value,
    );
    final String? assertErr = await resolver.verifyAssertStep(
      step: effectiveAssert,
      timeout: effectiveTimeout,
      isCancelled: isCancelled,
      onWaitingStatus: onHudStatus,
      runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
        ...testCase.envVariables,
        ...runtimeVars,
      }),
      apiEntries: apiAssertEvaluator.apiInspector.entries,
    );
    return step.optional ? null : assertErr;
  }
}
