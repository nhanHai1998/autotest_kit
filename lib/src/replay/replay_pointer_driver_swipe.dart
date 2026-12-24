part of 'replay_pointer_driver.dart';

/// Synthetic swipe/scroll injection for [ReplayPointerDriver].
extension ReplaySwipeDispatch on ReplayPointerDriver {
  /// Swipes with a real finger path. When [swipePath] (recorded
  /// `"x1%,y1%>x2%,y2%@ms"`) is set the swipe reproduces the tester's exact
  /// start/end spot and speed; otherwise it falls back to a centered swipe in
  /// [direction] (legacy / YAML cases).
  Future<void> dispatchSwipe(
    String direction, {
    String pane = '',
    double verticalFraction = 0.25,
    bool preventFling = false,
    String swipePath = '',
  }) async {
    final Size size = logicalScreenSize();
    if (size.isEmpty) return;
    final ({Offset from, Offset to, int ms})? exact = parseSwipePath(swipePath);
    final ({Offset from, Offset to}) path = exact != null
        ? (from: exact.from, to: exact.to)
        : _legacyPath(size, direction, pane, verticalFraction);
    final Offset start = path.from;
    final Offset end = path.to;

    dispatchingPointer.value = true;
    final int ptr = _nextPointer++;
    final int viewId = _activeViewId();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      var ts = _nowTimeStamp();
      GestureBinding.instance.handlePointerEvent(
        PointerAddedEvent(
          viewId: viewId,
          timeStamp: ts,
          device: ptr,
          position: start,
          kind: PointerDeviceKind.touch,
        ),
      );
      ts += const Duration(milliseconds: 1);
      GestureBinding.instance.handlePointerEvent(
        PointerDownEvent(
          viewId: viewId,
          timeStamp: ts,
          pointer: ptr,
          device: ptr,
          position: start,
          kind: PointerDeviceKind.touch,
        ),
      );
      // Match the tester's real speed: ~22ms per move sample.
      final int steps =
          exact == null ? 8 : (exact.ms / 22).round().clamp(4, 40);
      var prev = start;
      for (var i = 1; i <= steps; i++) {
        final Offset next = Offset.lerp(start, end, i / steps)!;
        tapIndicator.value = next;
        ts += const Duration(milliseconds: 22);
        GestureBinding.instance.handlePointerEvent(
          PointerMoveEvent(
            viewId: viewId,
            timeStamp: ts,
            pointer: ptr,
            device: ptr,
            position: next,
            delta: next - prev,
            kind: PointerDeviceKind.touch,
          ),
        );
        prev = next;
        await Future<void>.delayed(const Duration(milliseconds: 22));
      }
      if (preventFling) {
        // Hold still at the final point so Flutter's VelocityTracker computes
        // ~0 release velocity and never flings past the target widget.
        for (var hold = 0; hold < 3; hold++) {
          ts += const Duration(milliseconds: 25);
          GestureBinding.instance.handlePointerEvent(
            PointerMoveEvent(
              viewId: viewId,
              timeStamp: ts,
              pointer: ptr,
              device: ptr,
              position: end,
              delta: Offset.zero,
              kind: PointerDeviceKind.touch,
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      }
      ts += const Duration(milliseconds: 16);
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(
          viewId: viewId,
          timeStamp: ts,
          pointer: ptr,
          device: ptr,
          position: end,
          kind: PointerDeviceKind.touch,
        ),
      );
      GestureBinding.instance.handlePointerEvent(
        PointerRemovedEvent(
          viewId: viewId,
          timeStamp: ts + const Duration(milliseconds: 1),
          device: ptr,
          position: end,
          kind: PointerDeviceKind.touch,
        ),
      );
    } finally {
      dispatchingPointer.value = false;
      tapIndicator.value = null;
    }
  }

  ({Offset from, Offset to}) _legacyPath(
    Size size,
    String direction,
    String pane,
    double verticalFraction,
  ) {
    final String normalizedPane = pane.trim().toLowerCase();
    final double centerX = size.width >= 600
        ? switch (normalizedPane) {
            'right' || 'cart' => size.width * 0.78,
            'left' || 'catalog' || 'products' => size.width * 0.28,
            _ => size.width * 0.5,
          }
        : size.width * 0.5;
    final Offset center = Offset(centerX, size.height * 0.48);
    final double dx = size.width * 0.3;
    // Keep vertical start/end strictly inside the safe scrollable viewport so
    // PointerDown never lands on a fixed bottom CTA bar or fixed AppBar.
    final double dy = size.height * verticalFraction.clamp(0.08, 0.24);
    switch (direction.toUpperCase()) {
      case 'UP':
        return (
          from: Offset(center.dx, center.dy + dy),
          to: Offset(center.dx, center.dy - dy),
        );
      case 'DOWN':
        return (
          from: Offset(center.dx, center.dy - dy),
          to: Offset(center.dx, center.dy + dy),
        );
      case 'LEFT':
        return (
          from: Offset(center.dx + dx, center.dy),
          to: Offset(center.dx - dx, center.dy),
        );
      default:
        return (
          from: Offset(center.dx - dx, center.dy),
          to: Offset(center.dx + dx, center.dy),
        );
    }
  }
}
