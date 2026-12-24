import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

part 'replay_pointer_driver_swipe.dart';

/// Synthetic touch, SemanticsAction, & text-field driver used by
/// [InAppReplayEngine] to trigger buttons, swipes, and text input directly
/// inside the running Flutter app.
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

  Duration _nowTimeStamp() {
    final Duration frameTs = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    if (frameTs > Duration.zero) return frameTs;
    return Duration(microseconds: DateTime.now().microsecondsSinceEpoch);
  }

  /// Performs a tap on a resolved target:
  /// 1. When a live [semanticsOwner] + [tapActionNodeId] is available, invokes
  ///    `SemanticsAction.tap` directly through Flutter's Semantics Engine so
  ///    `InkWell`/`BaseButton`/`BaseTap`/`GestureDetector`/`TextField` ALWAYS
  ///    receive the tap even if padding/HUD/resampling would otherwise block it.
  /// 2. Falls back to full-lifecycle synthetic pointer injection (`Added` ->
  ///    `Down` -> `Up` -> `Removed`) with monotonic timestamps for widgets that
  ///    only listen to raw pointers.
  Future<void> performTap({
    required Offset position,
    SemanticsOwner? semanticsOwner,
    int? tapActionNodeId,
  }) async {
    if (semanticsOwner != null && tapActionNodeId != null) {
      tapIndicator.value = position;
      try {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        semanticsOwner.performAction(tapActionNodeId, SemanticsAction.tap);
        await Future<void>.delayed(const Duration(milliseconds: 140));
      } finally {
        tapIndicator.value = null;
      }
      return;
    }
    await dispatchTap(position);
  }

  Future<void> dispatchTap(Offset position) async {
    tapIndicator.value = position;
    dispatchingPointer.value = true;
    final int ptr = _nextPointer++;
    final int viewId = _activeViewId();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      final Duration t0 = _nowTimeStamp();
      GestureBinding.instance.handlePointerEvent(
        PointerAddedEvent(
          viewId: viewId,
          timeStamp: t0,
          device: ptr,
          position: position,
          kind: PointerDeviceKind.touch,
        ),
      );
      GestureBinding.instance.handlePointerEvent(
        PointerDownEvent(
          viewId: viewId,
          timeStamp: t0 + const Duration(milliseconds: 1),
          pointer: ptr,
          device: ptr,
          position: position,
          kind: PointerDeviceKind.touch,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final Duration t1 = t0 + const Duration(milliseconds: 61);
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(
          viewId: viewId,
          timeStamp: t1,
          pointer: ptr,
          device: ptr,
          position: position,
          kind: PointerDeviceKind.touch,
        ),
      );
      GestureBinding.instance.handlePointerEvent(
        PointerRemovedEvent(
          viewId: viewId,
          timeStamp: t1 + const Duration(milliseconds: 1),
          device: ptr,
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

  /// Parses `"x1%,y1%>x2%,y2%@ms"` into absolute logical offsets.
  ({Offset from, Offset to, int ms})? parseSwipePath(String raw) {
    final String s = raw.trim();
    if (s.isEmpty) return null;
    final List<String> atParts = s.split('@');
    final List<String> pts = atParts.first.split('>');
    if (pts.length != 2) return null;
    final Offset? a = parsePercentPoint(pts[0]);
    final Offset? b = parsePercentPoint(pts[1]);
    if (a == null || b == null) return null;
    final int ms = atParts.length > 1 ? (int.tryParse(atParts[1]) ?? 200) : 200;
    return (from: a, to: b, ms: ms.clamp(80, 1200));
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

  /// Resolves a `"50%,75%"` relative point inside a widget's [rect].
  Offset? resolveRelativePoint(Rect rect, String pct) {
    final List<String> parts = pct.split(',');
    if (parts.length != 2) return null;
    final double? x = double.tryParse(parts[0].replaceAll('%', '').trim());
    final double? y = double.tryParse(parts[1].replaceAll('%', '').trim());
    if (x == null || y == null) return null;
    return Offset(
      rect.left + rect.width * (x.clamp(0, 100) / 100.0),
      rect.top + rect.height * (y.clamp(0, 100) / 100.0),
    );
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
