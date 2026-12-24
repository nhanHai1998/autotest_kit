part of 'replay_target_resolver.dart';

extension _ReplayTargetResolverAssert on ReplayTargetResolver {
  Future<String?> _verifyAssertStep({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
    required ValueChanged<String> onWaitingStatus,
    Map<String, String> runtimeVariables = const <String, String>{},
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
  }) {
    switch (step.assertRule) {
      case AssertRuleType.notVisible:
        return found == null
            ? null
            : 'Kiểm tra thất bại: "${id.isNotEmpty ? id : expected}" đáng lẽ phải ẩn nhưng vẫn đang hiển thị';
      case AssertRuleType.visible:
        return found != null
            ? null
            : 'Kiểm tra thất bại: Không thấy "${id.isNotEmpty ? id : expected}" trên màn hình';
      case AssertRuleType.formula:
        if (found == null) {
          return 'Không thấy "${id.isNotEmpty ? id : expected}" để kiểm tra công thức';
        }
        final String rawNodeText =
            found.value.trim().isNotEmpty ? found.value.trim() : found.label.trim();
        final String actualRaw = ReplayTargetResolver.extractWithPattern(
          raw: rawNodeText,
          pattern: step.fallbackLabel.trim(),
        );
        final double? actualNum = FormulaEvaluator.extractNumber(actualRaw);
        final double? expectedNum = FormulaEvaluator.evaluate(
          expression: expected,
          variables: runtimeVariables,
        );
        if (actualNum != null && expectedNum != null) {
          final double diff = (actualNum - expectedNum).abs();
          if (diff <= step.tolerance.abs() + 1e-9) return null;
          return 'Sai công thức "$expected": mong đợi $expectedNum (±${step.tolerance}) nhưng thực tế là "$actualRaw" ($actualNum)';
        }
        // Fallback string comparison for non-numeric captured vars.
        final String? varExact = runtimeVariables[expected];
        if (varExact != null && actualRaw == varExact) return null;
        return 'Sai kết quả "$expected": thực tế là "$actualRaw"';
      case AssertRuleType.equals:
        if (found == null) {
          return 'Không thấy "${id.isNotEmpty ? id : expected}" để so khớp chính xác';
        }
        final String actual = found.value.isNotEmpty ? found.value : found.label;
        if (expected.isNotEmpty && actual != expected) {
          return 'Sai giá trị: mong đợi "$expected" nhưng thực tế là "$actual"';
        }
        return null;
      case AssertRuleType.contains:
        if (found == null) {
          return 'Không thấy "${id.isNotEmpty ? id : expected}"';
        }
        final String actual = '${found.label} ${found.value}';
        if (expected.isNotEmpty && !actual.contains(expected)) {
          return 'Không chứa "$expected" (thực tế: "${actual.trim()}")';
        }
        return null;
      case AssertRuleType.apiResponse:
      case AssertRuleType.apiPayload:
        return null;
    }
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
