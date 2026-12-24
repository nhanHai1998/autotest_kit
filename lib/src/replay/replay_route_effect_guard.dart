import 'dart:async';

/// Verifies that a replayed tap really caused the navigation recorded right
/// after it (push / pop / sheet open-close).
///
/// App buttons ignore taps while a page transition is still locked (e.g. the
/// back button of a screen that has just appeared). A replayed tap is then
/// silently dropped and every following step fails. When the original session
/// recorded a route change after the tap but none happened, the tap is
/// repeated after the lock expires.
class ReplayRouteEffectGuard {
  const ReplayRouteEffectGuard({
    required this.routeChangeSeq,
    required this.isCancelled,
    this.maxRetries = 2,
    this.waitPerAttempt = const Duration(milliseconds: 1400),
    this.settleAfterChange = const Duration(milliseconds: 320),
  });

  final int Function() routeChangeSeq;
  final bool Function() isCancelled;
  final int maxRetries;
  final Duration waitPerAttempt;
  final Duration settleAfterChange;

  /// Returns `true` when the expected route change was observed (retrying the
  /// tap through [retryTap] when needed), `false` when it never happened.
  Future<bool> ensure({
    required int seqBeforeTap,
    required Future<String?> Function() retryTap,
  }) async {
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      if (await _waitForChange(seqBeforeTap)) {
        await Future<void>.delayed(settleAfterChange);
        return true;
      }
      if (isCancelled() || attempt == maxRetries) break;
      final String? err = await retryTap();
      if (err != null) return false;
    }
    return false;
  }

  Future<bool> _waitForChange(int seqBeforeTap) async {
    final Stopwatch sw = Stopwatch()..start();
    while (sw.elapsed < waitPerAttempt) {
      if (isCancelled()) return false;
      if (routeChangeSeq() != seqBeforeTap) return true;
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    return routeChangeSeq() != seqBeforeTap;
  }
}
