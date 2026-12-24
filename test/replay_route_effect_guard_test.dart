import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('retries a dropped tap until the route really changes', () async {
    int seq = 0;
    int taps = 0;
    final ReplayRouteEffectGuard guard = ReplayRouteEffectGuard(
      routeChangeSeq: () => seq,
      isCancelled: () => false,
      waitPerAttempt: const Duration(milliseconds: 200),
      settleAfterChange: Duration.zero,
    );
    final bool ok = await guard.ensure(
      seqBeforeTap: 0,
      retryTap: () async {
        taps++;
        // First retry is dropped by the page-transition lock, second works.
        if (taps == 2) seq++;
        return null;
      },
    );
    expect(ok, isTrue);
    expect(taps, 2);
  });

  test('gives up after maxRetries when the route never changes', () async {
    int taps = 0;
    final ReplayRouteEffectGuard guard = ReplayRouteEffectGuard(
      routeChangeSeq: () => 0,
      isCancelled: () => false,
      waitPerAttempt: const Duration(milliseconds: 100),
      settleAfterChange: Duration.zero,
    );
    final bool ok = await guard.ensure(
      seqBeforeTap: 0,
      retryTap: () async {
        taps++;
        return null;
      },
    );
    expect(ok, isFalse);
    expect(taps, 2);
  });

  test('does not retry when the first tap already navigated', () async {
    const int seq = 1;
    int taps = 0;
    final ReplayRouteEffectGuard guard = ReplayRouteEffectGuard(
      routeChangeSeq: () => seq,
      isCancelled: () => false,
      settleAfterChange: Duration.zero,
    );
    final bool ok = await guard.ensure(
      seqBeforeTap: 0,
      retryTap: () async {
        taps++;
        return null;
      },
    );
    expect(ok, isTrue);
    expect(taps, 0);
  });
}
