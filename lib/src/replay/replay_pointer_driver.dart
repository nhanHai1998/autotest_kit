import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Synthetic touch & text-field driver used by [InAppReplayEngine] to inject
/// taps, swipes, and text input directly inside the running Flutter app.
class ReplayPointerDriver {
  ReplayPointerDriver({
    required this.tapIndicator,
    required this.dispatchingPointer,
  });

  final ValueNotifier<Offset?> tapIndicator;
  final ValueNotifier<bool> dispatchingPointer;
  int _nextPointer = 90000;

  int _activeViewId() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return 0;
    return WidgetsBinding.instance.platformDispatcher.views.first.viewId;
  }

  Future<void> dispatchTap(Offset position) async {
    tapIndicator.value = position;
    dispatchingPointer.value = true;
    final int ptr = _nextPointer++;
    final int viewId = _activeViewId();
    try {
      // Allow 1 microtask/frame for IgnorePointer on ReplayHudOverlay to take effect
      // so taps near the top AppBar/Search bar pass straight through the HUD.
      await Future<void>.delayed(const Duration(milliseconds: 16));
      GestureBinding.instance.handlePointerEvent(
        PointerDownEvent(
          viewId: viewId,
          pointer: ptr,
          position: position,
          kind: PointerDeviceKind.touch,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(
          viewId: viewId,
          pointer: ptr,
          position: position,
          kind: PointerDeviceKind.touch,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 120));
    } finally {
      dispatchingPointer.value = false;
      tapIndicator.value = null;
    }
  }

  Future<void> dispatchSwipe(String direction) async {
    final Size size = logicalScreenSize();
    if (size.isEmpty) return;
    final Offset center = size.center(Offset.zero);
    final double dx = size.width * 0.3;
    final double dy = size.height * 0.25;
    late final Offset start;
    late final Offset end;
    switch (direction.toUpperCase()) {
      case 'UP':
        start = Offset(center.dx, center.dy + dy);
        end = Offset(center.dx, center.dy - dy);
      case 'DOWN':
        start = Offset(center.dx, center.dy - dy);
        end = Offset(center.dx, center.dy + dy);
      case 'LEFT':
        start = Offset(center.dx + dx, center.dy);
        end = Offset(center.dx - dx, center.dy);
      default:
        start = Offset(center.dx - dx, center.dy);
        end = Offset(center.dx + dx, center.dy);
    }

    dispatchingPointer.value = true;
    final int ptr = _nextPointer++;
    final int viewId = _activeViewId();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      GestureBinding.instance.handlePointerEvent(
        PointerDownEvent(
          viewId: viewId,
          pointer: ptr,
          position: start,
          kind: PointerDeviceKind.touch,
        ),
      );
      const int steps = 8;
      var prev = start;
      for (var i = 1; i <= steps; i++) {
        final Offset next = Offset.lerp(start, end, i / steps)!;
        tapIndicator.value = next;
        GestureBinding.instance.handlePointerEvent(
          PointerMoveEvent(
            viewId: viewId,
            pointer: ptr,
            position: next,
            delta: next - prev,
            kind: PointerDeviceKind.touch,
          ),
        );
        prev = next;
        await Future<void>.delayed(const Duration(milliseconds: 22));
      }
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(
          viewId: viewId,
          pointer: ptr,
          position: end,
          kind: PointerDeviceKind.touch,
        ),
      );
    } finally {
      dispatchingPointer.value = false;
      tapIndicator.value = null;
    }
  }

  Size logicalScreenSize() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) {
      return Size.zero;
    }
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    return Size(view.physicalSize.width / dpr, view.physicalSize.height / dpr);
  }

  Offset? parsePercentPoint(String pct) {
    final List<String> parts = pct.split(',');
    if (parts.length != 2) return null;
    final double? x = double.tryParse(parts[0].replaceAll('%', '').trim());
    final double? y = double.tryParse(parts[1].replaceAll('%', '').trim());
    if (x == null || y == null) return null;
    final Size size = logicalScreenSize();
    if (size.isEmpty) return null;
    return Offset(size.width * (x / 100.0), size.height * (y / 100.0));
  }

  EditableTextState? findFocusedEditableText() {
    final BuildContext? ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return null;
    if (ctx is StatefulElement && ctx.state is EditableTextState) {
      return ctx.state as EditableTextState;
    }
    return ctx.findAncestorStateOfType<EditableTextState>();
  }
}
