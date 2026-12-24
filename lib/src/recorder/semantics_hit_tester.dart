import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'semantics_screen_scanner.dart';
import 'visual_key_item.dart';

export 'visual_key_item.dart';

/// Walks Flutter's live [SemanticsOwner] tree in physical-pixel coordinates
/// (accounting for root [SemanticsNode.transform] scale and active modal
/// z-order) and resolves the most specific node under a logical tap coordinate.
class SemanticsHitTester {
  const SemanticsHitTester._();

  /// Internal Semantics identifier attached to `autotest_kit`'s own floating
  /// overlay widgets so Key X-Ray & Screen Key Map snapshots NEVER scan or
  /// report the toolkit's own HUD / control bar.
  static const String internalOverlayId =
      SemanticsScreenScanner.internalOverlayId;

  /// Delegates screen contract map capture to [SemanticsScreenScanner].
  static ScreenSnapshotModel captureScreenSnapshot({
    required String route,
    String? screenKey,
    String trigger = 'auto_route',
  }) =>
      SemanticsScreenScanner.captureScreenSnapshot(
        route: route,
        screenKey: screenKey,
        trigger: trigger,
      );

  /// Delegates Key X-Ray bounding box capture to [SemanticsScreenScanner].
  static List<VisualKeyItem> captureVisualKeyItems({
    bool includeChildTexts = false,
  }) =>
      SemanticsScreenScanner.captureVisualKeyItems(
        includeChildTexts: includeChildTexts,
      );

  static SemanticsHitResult? hitTest(Offset logicalPos) {
    final bool hasView =
        WidgetsBinding.instance.platformDispatcher.views.isNotEmpty;
    final double fallbackDpr = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
        : 1.0;
    final double safeDpr = fallbackDpr > 0 ? fallbackDpr : 1.0;
    final Size screenPhysical = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize
        : Size.zero;
    final double screenArea = screenPhysical.width * screenPhysical.height;

    final PipelineOwner rootOwner = RendererBinding.instance.rootPipelineOwner;
    final List<SemanticsHitResult> candidates = <SemanticsHitResult>[];
    final _HitWalkCounter counter = _HitWalkCounter();

    void walkOwner(PipelineOwner owner) {
      final SemanticsNode? root = owner.semanticsOwner?.rootSemanticsNode;
      if (root != null) {
        final Matrix4? rt = root.transform;
        final double sx = (rt != null && rt.storage[0].abs() > 0.1)
            ? rt.storage[0].abs()
            : safeDpr;
        final double sy = (rt != null && rt.storage[5].abs() > 0.1)
            ? rt.storage[5].abs()
            : safeDpr;
        final Offset physicalPos = Offset(
          logicalPos.dx * sx,
          logicalPos.dy * sy,
        );
        _collect(
          node: root,
          parentTransform: Matrix4.identity(),
          physicalPos: physicalPos,
          scaleX: sx,
          scaleY: sy,
          screenArea: screenArea,
          currentRouteScopeId: 0,
          counter: counter,
          out: candidates,
        );
      }
      owner.visitChildren(walkOwner);
    }

    walkOwner(rootOwner);
    if (candidates.isEmpty) return null;

    // Respect Flutter route / modal z-order: when an active top route/dialog/
    // bottomSheet/dropdown covers [logicalPos], never punch through the scrim
    // and pick a hidden widget from a background route underneath.
    int maxRouteScope = 0;
    for (final SemanticsHitResult c in candidates) {
      if (c.routeScopeId > maxRouteScope) {
        maxRouteScope = c.routeScopeId;
      }
    }
    final List<SemanticsHitResult> scopedCandidates = maxRouteScope > 0
        ? candidates
            .where((SemanticsHitResult c) => c.routeScopeId == maxRouteScope)
            .toList()
        : candidates;

    scopedCandidates.sort((SemanticsHitResult a, SemanticsHitResult b) {
      if (a.isRouteContainer != b.isRouteContainer) {
        return a.isRouteContainer ? 1 : -1;
      }
      final bool aHasId = a.identifier.isNotEmpty;
      final bool bHasId = b.identifier.isNotEmpty;
      if (aHasId != bHasId) return aHasId ? -1 : 1;
      if (a.isInteractive != b.isInteractive) {
        return a.isInteractive ? -1 : 1;
      }
      final bool aHasLabel = a.label.isNotEmpty || a.value.isNotEmpty;
      final bool bHasLabel = b.label.isNotEmpty || b.value.isNotEmpty;
      if (aHasLabel != bHasLabel) return aHasLabel ? -1 : 1;
      final double areaRatio = a.area > 0 && b.area > 0
          ? (a.area > b.area ? a.area / b.area : b.area / a.area)
          : 2.0;
      if (areaRatio <= 1.15 && a.zOrder != b.zOrder) {
        return b.zOrder.compareTo(a.zOrder);
      }
      return a.area.compareTo(b.area);
    });
    return scopedCandidates.first;
  }

  static void _collect({
    required SemanticsNode node,
    required Matrix4 parentTransform,
    required Offset physicalPos,
    required double scaleX,
    required double scaleY,
    required double screenArea,
    required int currentRouteScopeId,
    required _HitWalkCounter counter,
    required List<SemanticsHitResult> out,
  }) {
    if (node.isInvisible) return;
    final SemanticsData data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) return;
    final String id = data.identifier.trim();
    if (id == internalOverlayId) return;

    final int nextRouteScopeId = data.flagsCollection.scopesRoute
        ? ++counter.routeScopeSeq
        : currentRouteScopeId;
    final int zOrder = ++counter.nodeSeq;

    final Matrix4 localTransform = parentTransform.clone();
    if (node.transform != null) {
      localTransform.multiply(node.transform!);
    }

    final Rect globalRect = MatrixUtils.transformRect(localTransform, node.rect);
    if (globalRect.contains(physicalPos) &&
        globalRect.width > 0 &&
        globalRect.height > 0) {
      final String directLabel = data.label.trim();
      final String val = data.value.trim();
      final String label = (id.isNotEmpty && directLabel.isEmpty && val.isEmpty)
          ? SemanticsScreenScanner.collectSubtreeLabel(node)
          : directLabel;
      final double area = globalRect.width * globalRect.height;
      final bool isFullScreenish =
          screenArea > 0 && area >= screenArea * 0.72;
      final bool isGenericBarrier =
          id.isEmpty &&
          isFullScreenish &&
          (label.isEmpty ||
              SemanticsScreenScanner.barrierLabels.contains(
                label.toLowerCase(),
              ));
      final bool isRouteScope =
          id.isEmpty &&
          isFullScreenish &&
          data.flagsCollection.scopesRoute;

      final bool isInteractive =
          data.flagsCollection.isTextField ||
          data.hasAction(SemanticsAction.setText) ||
          data.hasAction(SemanticsAction.tap) ||
          data.hasAction(SemanticsAction.longPress) ||
          data.flagsCollection.isButton ||
          data.flagsCollection.isLink;
      if (id.isNotEmpty || label.isNotEmpty || val.isNotEmpty || isGenericBarrier) {
        out.add(
          SemanticsHitResult(
            identifier: id,
            label: label,
            value: val,
            bounds: RecordedBoundsModel(
              left: globalRect.left / scaleX,
              top: globalRect.top / scaleY,
              right: globalRect.right / scaleX,
              bottom: globalRect.bottom / scaleY,
            ),
            area: area,
            isRouteContainer: isGenericBarrier || isRouteScope,
            isInteractive: isInteractive,
            routeScopeId: nextRouteScopeId,
            zOrder: zOrder,
          ),
        );
      }
    }

    node.visitChildren((SemanticsNode child) {
      _collect(
        node: child,
        parentTransform: localTransform,
        physicalPos: physicalPos,
        scaleX: scaleX,
        scaleY: scaleY,
        screenArea: screenArea,
        currentRouteScopeId: nextRouteScopeId,
        counter: counter,
        out: out,
      );
      return true;
    });
  }
}

class _HitWalkCounter {
  int routeScopeSeq = 0;
  int nodeSeq = 0;
}
