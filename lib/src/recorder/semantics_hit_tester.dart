import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../models/recorded_step_model.dart';

/// Result of hit-testing the live Flutter [SemanticsNode] tree at a tap point.
class SemanticsHitResult {
  const SemanticsHitResult({
    required this.identifier,
    required this.label,
    required this.value,
    required this.bounds,
    required this.area,
    this.isRouteContainer = false,
  });

  final String identifier;
  final String label;
  final String value;
  final RecordedBoundsModel bounds;
  final double area;

  /// True when this node is a full-screen route/dialog/modal-barrier wrapper
  /// (e.g. `"Hộp thoại"`, `"Dialog"`, `"Dismiss"`, `"Đóng"`) with no explicit ID.
  final bool isRouteContainer;
}

/// Walks Flutter's live [SemanticsOwner] tree in physical-pixel coordinates
/// (accounting for `devicePixelRatio`) and resolves the most specific node
/// under a logical tap coordinate.
class SemanticsHitTester {
  const SemanticsHitTester._();

  static const Set<String> _barrierLabels = <String>{
    'hộp thoại',
    'dialog',
    'alert',
    'dismiss',
    'đóng',
    'popup',
    'menu',
    'scrim',
  };

  static SemanticsHitResult? hitTest(Offset logicalPos) {
    final bool hasView = WidgetsBinding.instance.platformDispatcher.views.isNotEmpty;
    final double dpr = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
        : 1.0;
    final Size screenPhysical = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize
        : Size.zero;
    final double screenArea = screenPhysical.width * screenPhysical.height;
    final Offset physicalPos = Offset(
      logicalPos.dx * dpr,
      logicalPos.dy * dpr,
    );

    final PipelineOwner rootOwner = RendererBinding.instance.rootPipelineOwner;
    final List<SemanticsHitResult> candidates = <SemanticsHitResult>[];

    void walkOwner(PipelineOwner owner) {
      final SemanticsNode? root = owner.semanticsOwner?.rootSemanticsNode;
      if (root != null) {
        _collect(
          node: root,
          parentTransform: Matrix4.identity(),
          physicalPos: physicalPos,
          dpr: dpr,
          screenArea: screenArea,
          out: candidates,
        );
      }
      owner.visitChildren(walkOwner);
    }

    walkOwner(rootOwner);
    if (candidates.isEmpty) return null;

    candidates.sort((SemanticsHitResult a, SemanticsHitResult b) {
      // 1. Always prefer real interactive widgets over full-screen route/dialog containers.
      if (a.isRouteContainer != b.isRouteContainer) {
        return a.isRouteContainer ? 1 : -1;
      }
      // 2. Explicit Semantics identifier wins.
      final bool aHasId = a.identifier.isNotEmpty;
      final bool bHasId = b.identifier.isNotEmpty;
      if (aHasId != bHasId) return aHasId ? -1 : 1;
      // 3. Fallback label/value next.
      final bool aHasLabel = a.label.isNotEmpty || a.value.isNotEmpty;
      final bool bHasLabel = b.label.isNotEmpty || b.value.isNotEmpty;
      if (aHasLabel != bHasLabel) return aHasLabel ? -1 : 1;
      // 4. Smallest bounding box (most specific child).
      return a.area.compareTo(b.area);
    });
    return candidates.first;
  }

  static void _collect({
    required SemanticsNode node,
    required Matrix4 parentTransform,
    required Offset physicalPos,
    required double dpr,
    required double screenArea,
    required List<SemanticsHitResult> out,
  }) {
    if (node.isInvisible) return;
    final Matrix4 localTransform = parentTransform.clone();
    if (node.transform != null) {
      localTransform.multiply(node.transform!);
    }

    final Rect globalRect = MatrixUtils.transformRect(localTransform, node.rect);
    if (globalRect.contains(physicalPos) &&
        globalRect.width > 0 &&
        globalRect.height > 0) {
      final SemanticsData data = node.getSemanticsData();
      final String id = data.identifier.trim();
      final String label = data.label.trim();
      final String val = data.value.trim();
      final double area = globalRect.width * globalRect.height;
      final bool isFullScreenish =
          screenArea > 0 && area >= screenArea * 0.72;
      final bool isGenericBarrier =
          id.isEmpty &&
          isFullScreenish &&
          (label.isEmpty || _barrierLabels.contains(label.toLowerCase()));
      final bool isRouteScope =
          id.isEmpty &&
          isFullScreenish &&
          data.flagsCollection.scopesRoute;

      if (id.isNotEmpty || label.isNotEmpty || val.isNotEmpty || isGenericBarrier) {
        out.add(
          SemanticsHitResult(
            identifier: id,
            label: label,
            value: val,
            bounds: RecordedBoundsModel(
              left: globalRect.left / dpr,
              top: globalRect.top / dpr,
              right: globalRect.right / dpr,
              bottom: globalRect.bottom / dpr,
            ),
            area: area,
            isRouteContainer: isGenericBarrier || isRouteScope,
          ),
        );
      }
    }

    node.visitChildren((SemanticsNode child) {
      _collect(
        node: child,
        parentTransform: localTransform,
        physicalPos: physicalPos,
        dpr: dpr,
        screenArea: screenArea,
        out: out,
      );
      return true;
    });
  }
}
