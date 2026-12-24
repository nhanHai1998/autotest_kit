import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'replay_pointer_driver.dart';

/// Smart "scroll until the target shows up" search used by replay when a step's
/// widget is not on screen (it scrolled out of view, the list is longer on this
/// device, or data order changed).
///
/// Unlike a blind fixed swipe it:
/// - scrolls the SAME list the tester used (anchored on the recorded widget
///   bounds, so tablet panes / side lists work),
/// - moves one "page" at a time with overlap so no row can be skipped,
/// - detects the end of a list (screen content stops changing) and reverses,
/// - checks the target after EVERY swipe instead of after a fixed count,
/// - tries vertical first, then horizontal (chip rows / carousels).
class ReplayScrollFinder {
  ReplayScrollFinder({required this.driver});

  final ReplayPointerDriver driver;

  /// Hard cap on swipes for one search so a missing widget fails fast.
  static const int maxSwipes = 30;

  /// Returns `true` as soon as [isVisible] reports the target.
  Future<bool> search({
    required RecordedStepModel step,
    required bool Function() isVisible,
    required bool Function() isCancelled,
    required ValueChanged<String> onStatus,
    required String targetDesc,
  }) async {
    final Size screen = driver.logicalScreenSize();
    if (screen.isEmpty) return false;
    final Offset anchor = _anchorFor(step, screen);
    var swipes = 0;

    Future<bool> sweep({
      required bool horizontal,
      required bool revealForward,
      required int limit,
    }) async {
      String? last = _signature();
      for (var i = 0; i < limit && swipes < maxSwipes; i++) {
        if (isCancelled()) return false;
        swipes++;
        final String where = horizontal
            ? (revealForward ? 'sang phải' : 'sang trái')
            : (revealForward ? 'xuống' : 'lên');
        onStatus('🔎 Tự cuộn $where tìm $targetDesc ($swipes/$maxSwipes)...');
        await driver.dispatchSwipe(
          '',
          preventFling: true,
          swipePath: _pathFor(
            anchor: anchor,
            screen: screen,
            horizontal: horizontal,
            revealForward: revealForward,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 380));
        if (isVisible()) return true;
        final String now = _signature();
        // Content did not move: reached the end of this list, stop this sweep.
        if (now == last) return false;
        last = now;
      }
      return false;
    }

    // Vertical: first reveal what is below, then come back up past the start.
    if (await sweep(horizontal: false, revealForward: true, limit: 10)) {
      return true;
    }
    if (await sweep(horizontal: false, revealForward: false, limit: 20)) {
      return true;
    }
    // Horizontal rows (category chips, carousels).
    if (await sweep(horizontal: true, revealForward: true, limit: 6)) {
      return true;
    }
    if (await sweep(horizontal: true, revealForward: false, limit: 12)) {
      return true;
    }
    return false;
  }

  /// Where to put the finger: the column / row the target lived in when it was
  /// recorded, falling back to the screen center.
  Offset _anchorFor(RecordedStepModel step, Size screen) {
    final RecordedBoundsModel? b = step.bounds;
    if (b == null || b.width <= 0 || b.height <= 0) {
      return Offset(screen.width * 0.5, screen.height * 0.5);
    }
    return Offset(
      ((b.left + b.right) / 2).clamp(screen.width * 0.08, screen.width * 0.92),
      ((b.top + b.bottom) / 2)
          .clamp(screen.height * 0.30, screen.height * 0.70),
    );
  }

  /// One page of travel (about 28% of the screen) so consecutive pages overlap
  /// and no row is skipped. Slow enough (~360ms) to avoid fling overshoot.
  String _pathFor({
    required Offset anchor,
    required Size screen,
    required bool horizontal,
    required bool revealForward,
  }) {
    String pct(double x, double y) =>
        '${(x / screen.width * 100).clamp(1.0, 99.0).toStringAsFixed(1)}%,'
        '${(y / screen.height * 100).clamp(1.0, 99.0).toStringAsFixed(1)}%';
    if (horizontal) {
      final double span = screen.width * 0.28;
      // Revealing content to the right = finger moves LEFT.
      final double fromX = anchor.dx + (revealForward ? span : -span) / 2;
      final double toX = anchor.dx - (revealForward ? span : -span) / 2;
      return '${pct(fromX, anchor.dy)}>${pct(toX, anchor.dy)}@360';
    }
    final double span = screen.height * 0.28;
    // Revealing content below = finger moves UP.
    final double fromY = anchor.dy + (revealForward ? span : -span) / 2;
    final double toY = anchor.dy - (revealForward ? span : -span) / 2;
    return '${pct(anchor.dx, fromY)}>${pct(anchor.dx, toY)}@360';
  }

  /// Cheap fingerprint of what is on screen; unchanged after a swipe means the
  /// list could not scroll any further in that direction.
  String _signature() {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    final StringBuffer sb = StringBuffer();
    for (final VisualKeyItem it in items) {
      sb
        ..write(it.identifier)
        ..write('|')
        ..write(it.label)
        ..write('|')
        ..write(it.rect.left.round())
        ..write(',')
        ..write(it.rect.top.round())
        ..write(';');
    }
    return sb.toString();
  }
}
