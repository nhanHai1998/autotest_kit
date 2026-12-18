import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'replay_pointer_driver.dart';

/// Strict Semantics waiting & assertion verifier for [InAppReplayEngine].
///
/// Guarantees that when a step has a recorded `semanticsId`, replay strictly
/// waits for that exact key to appear AND settle (`<= 4px` drift across 2 polls)
/// before tapping — never falling back to blind coordinates or wrong labels.
class ReplayTargetResolver {
  const ReplayTargetResolver({required this.driver});

  final ReplayPointerDriver driver;

  Future<({Offset? point, String? error})> waitForStepPoint({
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
      if (pct != null) return (point: pct, error: null);
      if (step.bounds != null) {
        return (
          point: Offset(
            (step.bounds!.left + step.bounds!.right) / 2,
            (step.bounds!.top + step.bounds!.bottom) / 2,
          ),
          error: null,
        );
      }
      return (point: null, error: 'Bước không có Key, chữ hay tọa độ');
    }

    const int pollMs = 180;
    final int maxWaitMs = timeout.inMilliseconds.clamp(400, 30000);
    final int maxAttempts = (maxWaitMs / pollMs).ceil().clamp(2, 200);
    final String targetDesc = id.isNotEmpty ? 'Key "$id"' : 'chữ "$label"';

    Offset? lastSeenCenter;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (isCancelled()) return (point: null, error: 'Đã dừng');
      SchedulerBinding.instance.scheduleFrame();

      final int elapsedMs = attempt * pollMs;
      final bool allowSubstring = id.isEmpty && elapsedMs >= 2000;
      final VisualKeyItem? match = _findCandidate(
        id: id,
        label: label,
        allowSubstringLabel: allowSubstring,
      );

      if (match != null) {
        final Offset center = match.rect.center;
        if (lastSeenCenter != null &&
            (center - lastSeenCenter).distance <= 4.0) {
          return (point: center, error: null);
        }
        lastSeenCenter = center;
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
      error:
          'Hết ${maxSec}s vẫn không thấy $targetDesc trên màn hình (đã dừng, không bấm mù tọa độ cũ)',
    );
  }

  Future<String?> verifyAssertStep({
    required RecordedStepModel step,
    required Duration timeout,
    required bool Function() isCancelled,
    required ValueChanged<String> onWaitingStatus,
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
    VisualKeyItem? found;
    for (var i = 0; i < maxAttempts; i++) {
      if (isCancelled()) return null;
      SchedulerBinding.instance.scheduleFrame();
      found = _findAssertMatch(id: id, expected: expected);
      if (step.assertRule == AssertRuleType.notVisible) {
        if (found == null) return null;
      } else {
        if (found != null) break;
      }
      if (i % 3 == 0) {
        onWaitingStatus(
          '⏳ Đang chờ kiểm tra "${id.isNotEmpty ? id : expected}"...',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    switch (step.assertRule) {
      case AssertRuleType.notVisible:
        return found == null
            ? null
            : 'Kiểm tra thất bại: "$expected" đáng lẽ phải ẩn nhưng vẫn đang hiển thị';
      case AssertRuleType.visible:
      case AssertRuleType.formula:
        return found != null
            ? null
            : 'Kiểm tra thất bại: Không thấy "${id.isNotEmpty ? id : expected}" trên màn hình';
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
    }
  }

  VisualKeyItem? _findCandidate({
    required String id,
    required String label,
    required bool allowSubstringLabel,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems();
    if (id.isNotEmpty) {
      for (final VisualKeyItem it in items) {
        if (it.identifier == id) return it;
      }
      return null;
    }

    for (final VisualKeyItem it in items) {
      if (it.isInteractive && (it.label == label || it.value == label)) {
        return it;
      }
    }
    for (final VisualKeyItem it in items) {
      if (it.label == label || it.value == label) return it;
    }
    if (allowSubstringLabel) {
      for (final VisualKeyItem it in items) {
        if (it.isInteractive &&
            (it.label.contains(label) || it.value.contains(label))) {
          return it;
        }
      }
      for (final VisualKeyItem it in items) {
        if (it.label.contains(label) || it.value.contains(label)) return it;
      }
    }
    return null;
  }

  VisualKeyItem? _findAssertMatch({
    required String id,
    required String expected,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems();
    if (id.isNotEmpty) {
      for (final VisualKeyItem it in items) {
        if (it.identifier == id) return it;
      }
      return null;
    }
    if (expected.isNotEmpty) {
      for (final VisualKeyItem it in items) {
        if (it.label == expected ||
            it.value == expected ||
            it.label.contains(expected) ||
            it.value.contains(expected)) {
          return it;
        }
      }
    }
    return null;
  }
}
