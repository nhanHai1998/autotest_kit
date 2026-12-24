import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'visual_key_item.dart';

/// Detects taps that land on a transparent full-screen overlay barrier (e.g. a
/// custom dropdown / popup scrim built from a plain `GestureDetector`) which is
/// painted ABOVE the page but has no label, so the Semantics tree alone would
/// wrongly resolve the tap to the page widget hidden underneath.
///
/// Uses Flutter's real render hit-test: the deepest [RenderBox] that receives
/// the pointer is what the user actually touched.
class TopBarrierProbe {
  const TopBarrierProbe._();

  static const List<Offset> _fallbackFractions = <Offset>[
    Offset(0.03, 0.03),
    Offset(0.97, 0.03),
    Offset(0.03, 0.5),
    Offset(0.97, 0.5),
    Offset(0.5, 0.03),
    Offset(0.5, 0.97),
  ];

  /// True when the deepest render box touched at [logicalPos] is a full-screen
  /// scrim / empty page area, i.e. tapping there cannot press a real widget.
  static bool isEmptyScrimAt(Offset logicalPos) {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return false;
    final view = views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double screenArea =
        view.physicalSize.width / dpr * view.physicalSize.height / dpr;
    final HitTestResult result = HitTestResult();
    try {
      GestureBinding.instance.hitTestInView(result, logicalPos, view.viewId);
    } on Object {
      return false;
    }
    if (result.path.isEmpty) return false;
    final HitTestTarget deepest = result.path.first.target;
    if (deepest is! RenderBox || !deepest.hasSize) return false;
    return deepest.size.width * deepest.size.height >= screenArea * 0.72;
  }

  /// Picks a tap point that is guaranteed to land on an empty scrim: the
  /// recorded [preferred] point when safe, otherwise a screen edge/corner
  /// point. Returns `null` when no safe point exists (never tap blindly).
  static Offset? safeDismissPoint({required Offset? preferred, required Size screen}) {
    if (preferred != null && isEmptyScrimAt(preferred)) return preferred;
    for (final Offset f in _fallbackFractions) {
      final Offset p = Offset(screen.width * f.dx, screen.height * f.dy);
      if (isEmptyScrimAt(p)) return p;
    }
    return null;
  }

  /// Returns a synthetic route-container hit when the topmost touched render
  /// box is a full-screen scrim while [semanticHit] is a smaller widget that
  /// cannot actually have received the tap. Otherwise returns [semanticHit].
  static SemanticsHitResult? resolve({
    required Offset logicalPos,
    required SemanticsHitResult? semanticHit,
  }) {
    if (semanticHit == null || semanticHit.isRouteContainer) return semanticHit;
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return semanticHit;
    final view = views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final Size screen = Size(
      view.physicalSize.width / dpr,
      view.physicalSize.height / dpr,
    );
    final double screenArea = screen.width * screen.height;
    if (screenArea <= 0) return semanticHit;

    final HitTestResult result = HitTestResult();
    try {
      GestureBinding.instance.hitTestInView(result, logicalPos, view.viewId);
    } on Object {
      return semanticHit;
    }
    if (result.path.isEmpty) return semanticHit;

    final HitTestTarget deepest = result.path.first.target;
    if (deepest is! RenderBox || !deepest.hasSize || !deepest.attached) {
      return semanticHit;
    }
    final double boxArea = deepest.size.width * deepest.size.height;
    final bool deepestIsScrim = boxArea >= screenArea * 0.72;
    final bool semanticIsSmall = semanticHit.area / (dpr * dpr) < screenArea * 0.72;
    if (!deepestIsScrim || !semanticIsSmall) return semanticHit;

    final Offset topLeft = deepest.localToGlobal(Offset.zero);
    return SemanticsHitResult(
      identifier: '',
      label: '',
      value: '',
      bounds: RecordedBoundsModel(
        left: topLeft.dx,
        top: topLeft.dy,
        right: topLeft.dx + deepest.size.width,
        bottom: topLeft.dy + deepest.size.height,
      ),
      area: boxArea * dpr * dpr,
      isRouteContainer: true,
    );
  }
}
