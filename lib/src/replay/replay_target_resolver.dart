import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'formula_evaluator.dart';
import 'replay_pointer_driver.dart';

/// Strict Semantics waiting & assertion verifier for [InAppReplayEngine].
///
/// Guarantees that when a step has a recorded `semanticsId`, replay strictly
/// waits for that exact key to appear AND settle (`<= 4px` drift across 2 polls)
/// before tapping — never falling back to blind coordinates or wrong labels.
/// When multiple widgets share the same `semanticsId` (e.g. repeated list item
/// buttons), disambiguates cleanly via recorded `fallbackLabel`, interactivity,
/// and nearest recorded bounds.
class ReplayTargetResolver {
  const ReplayTargetResolver({required this.driver});

  final ReplayPointerDriver driver;

  Future<({Offset? point, VisualKeyItem? item, String? error})>
      waitForStepPoint({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
    required ValueChanged<String> onWaitingStatus,
  }) async {
    final String id = step.semanticsId.trim();
    final String label = step.fallbackLabel.trim();

    // Pure coordinate-only step (e.g. unkeyed icon with no text at all).
    if (id.isEmpty && label.isEmpty) {
      final Offset? pct = driver.parsePercentPoint(step.tapPointPercent);
      if (pct != null) return (point: pct, item: null, error: null);
      if (step.bounds != null) {
        return (
          point: Offset(
            (step.bounds!.left + step.bounds!.right) / 2,
            (step.bounds!.top + step.bounds!.bottom) / 2,
          ),
          item: null,
          error: null,
        );
      }
      return (point: null, item: null, error: 'Bước không có Key, chữ hay tọa độ');
    }

    const int pollMs = 180;
    final int maxWaitMs = timeout.inMilliseconds.clamp(400, 30000);
    final int maxAttempts = (maxWaitMs / pollMs).ceil().clamp(2, 200);
    final String targetDesc = id.isNotEmpty ? 'Key "$id"' : 'chữ "$label"';

    Offset? lastSeenCenter;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (isCancelled()) return (point: null, item: null, error: 'Đã dừng');
      SchedulerBinding.instance.scheduleFrame();

      final int elapsedMs = attempt * pollMs;
      final bool allowSubstring = id.isEmpty && elapsedMs >= 2000;
      final VisualKeyItem? match = _findCandidate(
        step: step,
        id: id,
        label: label,
        allowSubstringLabel: allowSubstring,
      );

      if (match != null) {
        final Offset targetPoint = step.tapPointPercent.isNotEmpty
            ? (driver.resolveRelativePoint(match.rect, step.tapPointPercent) ??
                match.rect.center)
            : match.rect.center;
        if (lastSeenCenter != null &&
            (targetPoint - lastSeenCenter).distance <= 4.0) {
          return (point: targetPoint, item: match, error: null);
        }
        lastSeenCenter = targetPoint;
        onWaitingStatus('Đang chờ ổn định $targetDesc...');
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }

      lastSeenCenter = null;
      if (attempt == 0 || attempt % 3 == 0) {
        final String sec = (elapsedMs / 1000.0).toStringAsFixed(1);
        final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(0);
        onWaitingStatus('⏳ Đang chờ $targetDesc (${sec}s/${maxSec}s)...');
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(1);
    return (
      point: null,
      item: null,
      error:
          'Hết ${maxSec}s vẫn không thấy $targetDesc trên màn hình (đã dừng, không bấm mù tọa độ cũ)',
    );
  }

  Future<({String? value, String? error})> captureKeyValue({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
    required ValueChanged<String> onWaitingStatus,
  }) async {
    final String id = step.semanticsId.trim();
    if (id.isEmpty) {
      return (value: null, error: 'captureVar thiếu Key ID');
    }
    const int pollMs = 180;
    final int maxAttempts =
        (timeout.inMilliseconds / pollMs).ceil().clamp(2, 160);
    for (var i = 0; i < maxAttempts; i++) {
      if (isCancelled()) return (value: null, error: 'Đã dừng');
      SchedulerBinding.instance.scheduleFrame();
      final VisualKeyItem? match = _findCandidate(
        step: step,
        id: id,
        label: '',
        allowSubstringLabel: false,
      );
      if (match != null) {
        final String rawCaptured =
            match.value.trim().isNotEmpty ? match.value.trim() : match.label.trim();
        final String captured = extractWithPattern(
          raw: rawCaptured,
          pattern: step.fallbackLabel.trim(),
        );
        return (value: captured, error: null);
      }
      if (i % 3 == 0) {
        onWaitingStatus('⏳ Đang chờ chụp "${step.variableName}" từ $id...');
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }
    return (
      value: null,
      error: 'Không tìm thấy Key "$id" để chụp biến "${step.variableName}"',
    );
  }

  Future<String?> verifyAssertStep({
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
        final String actualRaw = extractWithPattern(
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

  static bool _matchesId(String candidateId, String pattern) {
    if (candidateId == pattern) return true;
    if (candidateId.isEmpty || pattern.isEmpty) return false;
    final bool looksRegex = _looksLikeRegex(pattern);
    if (!looksRegex) return false;
    try {
      return RegExp('^(?:$pattern)\$', dotAll: true).hasMatch(candidateId);
    } on Object {
      return false;
    }
  }

  static bool _looksLikeRegex(String pattern) =>
      pattern.contains('(') ||
      pattern.contains('|') ||
      pattern.contains('?') ||
      pattern.contains('*') ||
      pattern.contains('+') ||
      pattern.contains('[') ||
      pattern.contains('^') ||
      pattern.contains(r'$');

  /// Extracts the first regex capture group from [raw] when [pattern] is
  /// supplied (for `captureVar` / `assertFormula` steps targeting multi-line
  /// cards that contain multiple numbers such as product codes + prices).
  static String extractWithPattern({
    required String raw,
    required String pattern,
  }) {
    if (raw.isEmpty || pattern.isEmpty) return raw;
    try {
      final String cleaned =
          pattern.replaceFirst(RegExp(r'^\(\?[imsx]+\)'), '');
      RegExpMatch? m =
          RegExp(cleaned, dotAll: true, caseSensitive: false).firstMatch(raw);
      if (m == null && (cleaned.contains(r'\n') || cleaned.contains('\n'))) {
        // Flutter Semantics often joins multi-line card texts with spaces
        // rather than newlines (unlike Android UIAutomator content-desc),
        // and YAML double-quoted `\\n` may arrive as either literal `\n` or `0x0A`.
        final String flex =
            cleaned.replaceAll(r'\n', r'\s+').replaceAll('\n', r'\s+');
        m = RegExp(flex, dotAll: true, caseSensitive: false).firstMatch(raw);
      }
      if (m != null && m.groupCount >= 1) {
        final String? g1 = m.group(1);
        if (g1 != null && g1.trim().isNotEmpty) return g1.trim();
      }
    } on Object {
      // Fallback to raw text when pattern is not a valid regex.
    }
    return raw;
  }

  static bool _matchesText(String candidate, String pattern) {
    if (candidate.isEmpty || pattern.isEmpty) return false;
    if (candidate == pattern || candidate.contains(pattern)) return true;
    if (!_looksLikeRegex(pattern)) return false;
    try {
      final String cleaned =
          pattern.replaceFirst(RegExp(r'^\(\?[imsx]+\)'), '');
      return RegExp(cleaned, dotAll: true, caseSensitive: false)
          .hasMatch(candidate);
    } on Object {
      return false;
    }
  }

  VisualKeyItem? _findCandidate({
    required RecordedStepModel step,
    required String id,
    required String label,
    required bool allowSubstringLabel,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    if (id.isNotEmpty) {
      final List<VisualKeyItem> matches = items
          .where((VisualKeyItem it) => _matchesId(it.identifier, id))
          .toList();
      if (matches.isEmpty) return null;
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
        expectedLabel: label,
      );
    }

    final List<VisualKeyItem> exactMatches = items
        .where((VisualKeyItem it) => it.label == label || it.value == label)
        .toList();
    if (exactMatches.isNotEmpty) {
      return _pickBestMatch(
        candidates: exactMatches,
        step: step,
        expectedLabel: label,
      );
    }

    if (allowSubstringLabel || _looksLikeRegex(label)) {
      final List<VisualKeyItem> subMatches = items
          .where(
            (VisualKeyItem it) =>
                _matchesText(it.label, label) || _matchesText(it.value, label),
          )
          .toList();
      if (subMatches.isNotEmpty) {
        return _pickBestMatch(
          candidates: subMatches,
          step: step,
          expectedLabel: label,
        );
      }
    }
    return null;
  }

  /// Disambiguates multiple visible candidates sharing the same key or label
  /// using (1) exact visible label match, (2) interactive flag, and (3) nearest
  /// recorded bounding box / tap coordinate.
  VisualKeyItem _pickBestMatch({
    required List<VisualKeyItem> candidates,
    required RecordedStepModel step,
    required String expectedLabel,
  }) {
    final Offset? refPoint = _referencePointForStep(step);
    final List<VisualKeyItem> sorted = List<VisualKeyItem>.from(candidates)
      ..sort((VisualKeyItem a, VisualKeyItem b) {
        if (expectedLabel.isNotEmpty) {
          final bool aExact =
              a.label == expectedLabel || a.value == expectedLabel;
          final bool bExact =
              b.label == expectedLabel || b.value == expectedLabel;
          if (aExact != bExact) return aExact ? -1 : 1;
        }
        if (a.isInteractive != b.isInteractive) {
          return a.isInteractive ? -1 : 1;
        }
        if (refPoint != null) {
          final double da = (a.rect.center - refPoint).distance;
          final double db = (b.rect.center - refPoint).distance;
          return da.compareTo(db);
        }
        return 0;
      });
    return sorted.first;
  }

  Offset? _referencePointForStep(RecordedStepModel step) {
    if (step.bounds != null) {
      return Offset(
        (step.bounds!.left + step.bounds!.right) / 2,
        (step.bounds!.top + step.bounds!.bottom) / 2,
      );
    }
    return driver.parsePercentPoint(step.tapPointPercent);
  }

  /// Returns `true` if [step]'s target Key or text is currently present on screen.
  bool hasMatchNow(RecordedStepModel step) {
    final String id = step.semanticsId.trim();
    final String expected = step.expectedValue.trim().isNotEmpty
        ? step.expectedValue.trim()
        : (step.textValue.trim().isNotEmpty
            ? step.textValue.trim()
            : step.fallbackLabel.trim());
    if (id.isEmpty && expected.isEmpty) return false;
    return _findAssertMatch(step: step, id: id, expected: expected) != null;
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
