import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../models/recorded_step_model.dart';
import '../models/screen_snapshot_model.dart';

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

  static final RegExp _dynamicIdSuffixRe = RegExp(
    r'(_sp|_item_|_row_|_index_|_id_)\d+$',
  );
  static final RegExp _pureNumberMoneyRe = RegExp(
    r'^[-+]?\s*[\d.,]+(\s*(₫|đ|vnd|vnđ|%))?$',
    caseSensitive: false,
  );
  static final RegExp _dateTimeRe = RegExp(
    r'^(\d{1,2}[/-]\d{1,2}([/-]\d{2,4})?|\d{1,2}:\d{2}(:\d{2})?)$',
  );

  /// Walks the entire live [SemanticsOwner] tree and produces a normalized
  /// [ScreenSnapshotModel] mapping every visible Semantics ID to its static
  /// label (normalizing dynamic item IDs, money, and dates to prevent false
  /// diffs) plus deduplicated unkeyed static texts.
  static ScreenSnapshotModel captureScreenSnapshot({
    required String route,
    String? screenKey,
    String trigger = 'auto_route',
  }) {
    final bool hasView =
        WidgetsBinding.instance.platformDispatcher.views.isNotEmpty;
    final Size screenPhysical = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize
        : Size.zero;
    final double screenArea = screenPhysical.width * screenPhysical.height;

    final Map<String, String> keys = <String, String>{};
    final Set<String> unkeyed = <String>{};
    var rawNodes = 0;

    String collectSubtreeLabel(SemanticsNode parent) {
      final List<String> parts = <String>[];
      void collect(SemanticsNode n) {
        if (n.isInvisible || parts.length >= 4) return;
        final SemanticsData d = n.getSemanticsData();
        // Do not steal text from a nested child that has its own explicit ID.
        if (n != parent && d.identifier.trim().isNotEmpty) return;
        final String txt = _cleanText(
          d.label.trim().isNotEmpty ? d.label : d.value,
        );
        if (txt.isNotEmpty &&
            !_barrierLabels.contains(txt.toLowerCase()) &&
            !parts.contains(txt)) {
          parts.add(txt);
        }
        n.visitChildren((SemanticsNode c) {
          collect(c);
          return parts.length < 4;
        });
      }

      collect(parent);
      return _cleanText(parts.join(' · '));
    }

    void walkNode(
      SemanticsNode node,
      Matrix4 parentTransform, {
      required bool insideKeyedAncestor,
    }) {
      if (node.isInvisible) return;
      final Matrix4 localTransform = parentTransform.clone();
      if (node.transform != null) {
        localTransform.multiply(node.transform!);
      }
      final Rect globalRect =
          MatrixUtils.transformRect(localTransform, node.rect);
      final double area = globalRect.width * globalRect.height;
      final bool visibleSize = globalRect.width > 0 && globalRect.height > 0;
      var ownsKey = insideKeyedAncestor;

      if (visibleSize) {
        final SemanticsData data = node.getSemanticsData();
        final String rawId = data.identifier.trim();
        final String directLabel = _cleanText(
          data.label.trim().isNotEmpty ? data.label : data.value,
        );
        final bool isFullScreenish =
            screenArea > 0 && area >= screenArea * 0.72;
        final bool isBarrier =
            rawId.isEmpty &&
            isFullScreenish &&
            (directLabel.isEmpty ||
                _barrierLabels.contains(directLabel.toLowerCase()) ||
                data.flagsCollection.scopesRoute);

        if (!isBarrier && (rawId.isNotEmpty || directLabel.isNotEmpty)) {
          rawNodes++;
          if (rawId.isNotEmpty) {
            ownsKey = true;
            final bool isDynamicItem = _dynamicIdSuffixRe.hasMatch(rawId);
            final String normId = isDynamicItem
                ? rawId.replaceFirstMapped(
                    _dynamicIdSuffixRe,
                    (Match m) => '${m.group(1)}.*',
                  )
                : rawId;
            final String effectiveLabel = directLabel.isNotEmpty
                ? directLabel
                : collectSubtreeLabel(node);
            final String normVal = isDynamicItem
                ? '<DYNAMIC_ITEM>'
                : _normalizeStaticValue(effectiveLabel);
            final String prev = keys[normId] ?? '';
            if (prev.isEmpty || prev == '<EMPTY>') {
              keys[normId] = normVal;
            }
          } else if (!insideKeyedAncestor &&
              directLabel.isNotEmpty &&
              !_isDynamicNoiseText(directLabel) &&
              !_barrierLabels.contains(directLabel.toLowerCase())) {
            unkeyed.add(directLabel);
          }
        }
      }

      node.visitChildren((SemanticsNode child) {
        walkNode(child, localTransform, insideKeyedAncestor: ownsKey);
        return true;
      });
    }

    void walkOwner(PipelineOwner owner) {
      final SemanticsNode? root = owner.semanticsOwner?.rootSemanticsNode;
      if (root != null) {
        walkNode(root, Matrix4.identity(), insideKeyedAncestor: false);
      }
      owner.visitChildren(walkOwner);
    }

    walkOwner(RendererBinding.instance.rootPipelineOwner);

    final List<String> sortedUnkeyed = unkeyed.toList()..sort();
    final String effectiveRoute = route.trim().isEmpty ? '/' : route.trim();
    final String effectiveKey =
        (screenKey == null || screenKey.trim().isEmpty)
            ? effectiveRoute
            : screenKey.trim();

    return ScreenSnapshotModel(
      screenKey: effectiveKey,
      route: effectiveRoute,
      capturedAtIso: DateTime.now().toIso8601String(),
      trigger: trigger,
      keys: Map<String, String>.unmodifiable(keys),
      unkeyedTexts: List<String>.unmodifiable(sortedUnkeyed),
      rawNodeCount: rawNodes,
    );
  }

  static String _cleanText(String raw) {
    final String singleLine =
        raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (singleLine.length > 120) {
      return '${singleLine.substring(0, 117)}...';
    }
    return singleLine;
  }

  static bool _isDynamicNoiseText(String text) {
    return _pureNumberMoneyRe.hasMatch(text) || _dateTimeRe.hasMatch(text);
  }

  static String _normalizeStaticValue(String text) {
    if (text.isEmpty) return '<EMPTY>';
    if (_pureNumberMoneyRe.hasMatch(text)) return '<NUMBER>';
    if (_dateTimeRe.hasMatch(text)) return '<DATETIME>';
    return text;
  }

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
