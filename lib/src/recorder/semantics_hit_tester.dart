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
  });

  final String identifier;
  final String label;
  final String value;
  final RecordedBoundsModel bounds;
  final double area;
}

/// Walks Flutter's live [SemanticsOwner] tree in physical-pixel coordinates
/// (accounting for `devicePixelRatio`) and resolves the most specific node
/// under a logical tap coordinate.
class SemanticsHitTester {
  const SemanticsHitTester._();

  static SemanticsHitResult? hitTest(Offset logicalPos) {
    final double dpr = WidgetsBinding.instance.platformDispatcher.views.isNotEmpty
        ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
        : 1.0;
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
          out: candidates,
        );
      }
      owner.visitChildren(walkOwner);
    }

    walkOwner(rootOwner);
    if (candidates.isEmpty) return null;

    candidates.sort((SemanticsHitResult a, SemanticsHitResult b) {
      final bool aHasId = a.identifier.isNotEmpty;
      final bool bHasId = b.identifier.isNotEmpty;
      if (aHasId != bHasId) return aHasId ? -1 : 1;
      final bool aHasLabel = a.label.isNotEmpty || a.value.isNotEmpty;
      final bool bHasLabel = b.label.isNotEmpty || b.value.isNotEmpty;
      if (aHasLabel != bHasLabel) return aHasLabel ? -1 : 1;
      return a.area.compareTo(b.area);
    });
    return candidates.first;
  }

  static void _collect({
    required SemanticsNode node,
    required Matrix4 parentTransform,
    required Offset physicalPos,
    required double dpr,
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
      if (id.isNotEmpty || label.isNotEmpty || val.isNotEmpty) {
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
            area: globalRect.width * globalRect.height,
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
        out: out,
      );
      return true;
    });
  }
}
