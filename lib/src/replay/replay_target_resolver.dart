import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'formula_evaluator.dart';
import 'replay_pointer_driver.dart';

part 'replay_target_resolver_assert.dart';
part 'replay_target_resolver_matching.dart';

/// Strict Semantics waiting & assertion verifier for [InAppReplayEngine].
///
/// Guarantees that when a step has a recorded `semanticsId`, replay strictly
/// waits for that exact key to appear AND settle (`<= 4px` drift across 2 polls)
/// before tapping — never falling back to blind coordinates or wrong labels.
/// When multiple widgets share the same `semanticsId` (e.g. repeated list item
/// buttons), disambiguates cleanly via recorded `fallbackLabel`, interactivity,
/// and nearest recorded bounds.
class ReplayTargetResolver {
  ReplayTargetResolver({required this.driver});

  final ReplayPointerDriver driver;

  /// Strict mode: act only when exactly ONE widget carries the recorded Key and
  /// never fall back to a similar Key of another route/device.
  bool strictMatch = false;

  /// Human readable explanation of how the last Key was matched (for logs).
  String lastMatchInfo = '';

  String _ambiguity = '';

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
    final bool canAutoScroll = !step.optional && id.isNotEmpty && maxWaitMs >= 5000;
    int autoScrollPhase = 0; // 0: waiting, 1..3: scroll DOWN, 4..7: scroll UP, 8+: done
    int nextAutoScrollAtMs = 3000;
    final Size screenSize = driver.logicalScreenSize();
    final String autoScrollPane = screenSize.width >= 600 &&
            step.bounds != null &&
            (step.bounds!.left + step.bounds!.right) / 2 >= screenSize.width * 0.45
        ? 'right'
        : '';

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (isCancelled()) return (point: null, item: null, error: 'Đã dừng');
      SchedulerBinding.instance.scheduleFrame();

      final int elapsedMs = attempt * pollMs;
      final bool allowSubstring = id.isEmpty && elapsedMs >= 2000;
      final bool allowCrossDevice =
          id.isNotEmpty && elapsedMs >= 700 && !strictMatch;
      final VisualKeyItem? match = _findCandidate(
        step: step,
        id: id,
        label: label,
        allowSubstringLabel: allowSubstring,
        allowCrossDeviceSuffix: allowCrossDevice,
      );

      if (match != null) {
        // Explicit Maestro YAML `tapOn: { id: ..., point: "x%,y%" }` has
        // `bounds == null` and encodes a widget-local relative offset.
        // Legacy recorded cases (<= v0.18.1) stored screen-relative `%` in
        // `tapPointPercent` alongside `bounds != null`, so always tap
        // `match.rect.center` for recorded steps.
        final bool useWidgetRelativePoint =
            step.tapPointPercent.isNotEmpty && step.bounds == null;
        final String relative = step.tapLocalPercent.isNotEmpty
            ? step.tapLocalPercent
            : (useWidgetRelativePoint ? step.tapPointPercent : '');
        final Offset targetPoint = relative.isNotEmpty
            ? (driver.resolveRelativePoint(match.rect, relative) ??
                match.rect.center)
            : match.rect.center;
        if (lastSeenCenter != null &&
            (targetPoint - lastSeenCenter).distance <= 4.0) {
          debugPrint(
            '[AUTOTEST_REPLAY] key="$id" label="$label" -> "${match.identifier}" '
            '[$lastMatchInfo] at (${targetPoint.dx.toStringAsFixed(0)},'
            '${targetPoint.dy.toStringAsFixed(0)})',
          );
          return (point: targetPoint, item: match, error: null);
        }
        lastSeenCenter = targetPoint;
        onWaitingStatus('Đang chờ ổn định $targetDesc...');
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }

      lastSeenCenter = null;

      // Auto-scroll finder for Tester-recorded cases across different screen sizes:
      // if key is still off-screen after 3s, gently scroll down (3x) then up (4x).
      if (canAutoScroll && autoScrollPhase < 7 && elapsedMs >= nextAutoScrollAtMs) {
        autoScrollPhase++;
        final String dir = autoScrollPhase <= 3 ? 'DOWN' : 'UP';
        onWaitingStatus('🔎 Tự cuộn ${dir == 'DOWN' ? 'xuống' : 'lên'} tìm $targetDesc ($autoScrollPhase/7)...');
        await driver.dispatchSwipe(
          dir,
          pane: autoScrollPane,
          verticalFraction: 0.36,
          preventFling: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 220));
        nextAutoScrollAtMs = elapsedMs + 650;
        continue;
      }

      if (attempt == 0 || attempt % 3 == 0) {
        final String sec = (elapsedMs / 1000.0).toStringAsFixed(1);
        final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(0);
        onWaitingStatus('⏳ Đang chờ $targetDesc (${sec}s/${maxSec}s)...');
      }
      await Future<void>.delayed(const Duration(milliseconds: pollMs));
    }

    final String maxSec = (maxWaitMs / 1000.0).toStringAsFixed(1);
    if (_ambiguity.isNotEmpty) {
      return (
        point: null,
        item: null,
        error:
            '$_ambiguity — chế độ khớp chặt không đoán, hãy thêm Key riêng cho từng nút',
      );
    }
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
  }) =>
      _verifyAssertStep(
        step: step,
        timeout: timeout,
        isCancelled: isCancelled,
        onWaitingStatus: onWaitingStatus,
        runtimeVariables: runtimeVariables,
      );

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

  /// Extracts the first regex capture group from [raw] when [pattern] is
  /// supplied (for `captureVar` / `assertFormula` steps targeting multi-line
  /// cards that contain multiple numbers such as product codes + prices).
  static String extractWithPattern({
    required String raw,
    required String pattern,
  }) =>
      _extractWithPattern(raw: raw, pattern: pattern);

  /// Extracts the semantic widget suffix (e.g. `_inp_common_field_productname`)
  /// from a full route-prefixed key (e.g. `product_proddetail_inp_common_field_productname`).
  /// Returns `null` for regex patterns or non-canonical keys.
  static String? extractActionSuffix(String id) => _extractActionSuffix(id);

  /// Extracts the leading feature/module token (e.g. `product`, `customer`, `sheet`)
  /// so cross-device Phone<->Tablet fallback stays strictly within the same module.
  static String extractModulePrefix(String id) => _extractModulePrefix(id);

  /// Returns `true` when [candidateId] represents the same widget action on a
  /// sibling route (e.g. Tablet master-detail `product_productmanagement_*` vs
  /// Phone detail route `product_proddetail_*`).
  static bool matchesCrossDeviceSuffix({
    required String candidateId,
    required String recordedId,
  }) =>
      _matchesCrossDeviceSuffix(
        candidateId: candidateId,
        recordedId: recordedId,
      );
}
