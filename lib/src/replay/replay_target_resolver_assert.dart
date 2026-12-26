part of 'replay_target_resolver.dart';

extension _ReplayTargetResolverAssert on ReplayTargetResolver {
  Future<String?> _verifyAssertStep({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
    required ValueChanged<String> onWaitingStatus,
    Map<String, String> runtimeVariables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
  }) async {
    final String id = step.semanticsId.trim();
    final String expected = step.expectedValue.trim().isNotEmpty
        ? step.expectedValue.trim()
        : (step.textValue.trim().isNotEmpty
            ? step.textValue.trim()
            : step.fallbackLabel.trim());

    const int pollMs = 200;
    final int maxAttempts =
        (timeout.inMilliseconds / pollMs).ceil().clamp(3, 80);
    String? lastError;
    for (var i = 0; i < maxAttempts; i++) {
      if (isCancelled()) return null;
      SchedulerBinding.instance.scheduleFrame();
      final VisualKeyItem? found = _findAssertMatch(
        step: step,
        id: id,
        expected: expected,
      );
      lastError = _evaluateAssertRule(
        step: step,
        found: found,
        id: id,
        expected: expected,
        runtimeVariables: runtimeVariables,
        apiEntries: apiEntries,
      );
      if (lastError == null) return null;
      if (i % 3 == 0) {
        onWaitingStatus(
          '⏳ Đang chờ kiểm tra "${id.isNotEmpty ? id : expected}"...',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    return lastError;
  }

  String? _evaluateAssertRule({
    required RecordedStepModel step,
    required VisualKeyItem? found,
    required String id,
    required String expected,
    required Map<String, String> runtimeVariables,
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
  }) {
    if (step.assertRule == AssertRuleType.apiResponse ||
        step.assertRule == AssertRuleType.apiPayload) {
      return null;
    }

    String actualText = '';
    if (found != null) {
      if (step.assertRule == AssertRuleType.contains) {
        actualText = '${found.label} ${found.value}'.trim();
      } else if (step.assertRule == AssertRuleType.formula) {
        final String rawNodeText = found.value.trim().isNotEmpty
            ? found.value.trim()
            : found.label.trim();
        actualText = ReplayTargetResolver.extractWithPattern(
          raw: rawNodeText,
          pattern: step.fallbackLabel.trim(),
        );
      } else {
        actualText =
            found.value.isNotEmpty ? found.value : found.label;
      }
    }

    final AssertEvaluationResult res = AssertRuleEvaluator.evaluate(
      rule: step.assertRule,
      actualText: actualText,
      expectedValue: expected,
      targetDisplay: id.isNotEmpty ? id : expected,
      tolerance: step.tolerance,
      variables: runtimeVariables,
      apiEntries: apiEntries,
      elementFound: found != null,
    );
    return res.passed ? null : res.message;
  }

  VisualKeyItem? _findAssertMatch({
    required RecordedStepModel step,
    required String id,
    required String expected,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    if (id.isNotEmpty) {
      List<VisualKeyItem> matches = items
          .where((VisualKeyItem it) => _matchesId(it.identifier, id))
          .toList();
      if (matches.isEmpty) return null;
      if (expected.isNotEmpty && step.assertRule == AssertRuleType.visible) {
        matches = matches
            .where(
              (VisualKeyItem it) =>
                  _matchesText(it.label, expected) ||
                  (!it.isTextField && _matchesText(it.value, expected)),
            )
            .toList();
        if (matches.isEmpty) return null;
      }
      if (step.matchIndex != null) {
        final int rawIdx = step.matchIndex!;
        final int idx = rawIdx < 0 ? matches.length + rawIdx : rawIdx;
        if (idx >= 0 && idx < matches.length) {
          return matches[idx];
        }
        return null;
      }
      if (matches.length == 1) return matches.first;
      return _pickBestMatch(
        candidates: matches,
        step: step,
        expectedLabel: expected,
      );
    }
    if (expected.isNotEmpty) {
      for (final VisualKeyItem it in items) {
        // Never falsely match user-typed text inside a search/input box (`it.value`),
        // but DO still check `it.label` so Flutter `TextFormField` validation error
        // messages (which live in `label`) are properly matched!
        if (_matchesText(it.label, expected) ||
            (!it.isTextField && _matchesText(it.value, expected))) {
          return it;
        }
      }
    }
    return null;
  }
}
