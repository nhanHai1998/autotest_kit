import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'visual_key_item.dart';

part 'semantics_visual_key_helpers.dart';
part 'semantics_visual_key_scanner.dart';

/// Walks Flutter's live [SemanticsOwner] tree to build normalized screen key
/// contract maps and Key X-Ray visual bounding boxes.
class SemanticsScreenScanner {
  const SemanticsScreenScanner._();

  static const String internalOverlayId = '__autotest_kit_internal_overlay__';

  static const Set<String> barrierLabels = <String>{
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

  static String cleanText(String raw) {
    final String singleLine = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (singleLine.length > 120) {
      return '${singleLine.substring(0, 117)}...';
    }
    return singleLine;
  }

  static bool isDynamicNoiseText(String text) {
    return _pureNumberMoneyRe.hasMatch(text) || _dateTimeRe.hasMatch(text);
  }

  static String normalizeStaticValue(String text) {
    if (text.isEmpty) return '<EMPTY>';
    if (_pureNumberMoneyRe.hasMatch(text)) return '<NUMBER>';
    if (_dateTimeRe.hasMatch(text)) return '<DATETIME>';
    return text;
  }

  static String collectSubtreeLabel(SemanticsNode parent, {int maxParts = 3}) {
    final List<String> parts = <String>[];
    void collect(SemanticsNode n) {
      if (n.isInvisible || parts.length >= maxParts) return;
      final SemanticsData d = n.getSemanticsData();
      if (n != parent && d.identifier.trim().isNotEmpty) return;
      final String txt = cleanText(
        d.label.trim().isNotEmpty ? d.label : d.value,
      );
      if (txt.isNotEmpty &&
          !barrierLabels.contains(txt.toLowerCase()) &&
          !parts.contains(txt)) {
        parts.add(txt);
      }
      n.visitChildren((SemanticsNode c) {
        collect(c);
        return parts.length < maxParts;
      });
    }

    collect(parent);
    return cleanText(parts.join(' · '));
  }

  /// Walks the entire live [SemanticsOwner] tree and produces a normalized
  /// [ScreenSnapshotModel] mapping every visible Semantics ID to its static
  /// label plus deduplicated unkeyed static texts.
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

    void walkNode(
      SemanticsNode node,
      Matrix4 parentTransform, {
      required bool insideKeyedAncestor,
    }) {
      if (node.isInvisible) return;
      final SemanticsData data = node.getSemanticsData();
      final String rawId = data.identifier.trim();
      if (rawId == internalOverlayId) return;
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
        final String directLabel = cleanText(
          data.label.trim().isNotEmpty ? data.label : data.value,
        );
        final bool isFullScreenish =
            screenArea > 0 && area >= screenArea * 0.72;
        final bool isBarrier =
            rawId.isEmpty &&
            isFullScreenish &&
            (directLabel.isEmpty ||
                barrierLabels.contains(directLabel.toLowerCase()) ||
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
                : collectSubtreeLabel(node, maxParts: 4);
            final String normVal = isDynamicItem
                ? '<DYNAMIC_ITEM>'
                : normalizeStaticValue(effectiveLabel);
            final String prev = keys[normId] ?? '';
            if (prev.isEmpty || prev == '<EMPTY>') {
              keys[normId] = normVal;
            }
          } else if (!insideKeyedAncestor &&
              directLabel.isNotEmpty &&
              !isDynamicNoiseText(directLabel) &&
              !barrierLabels.contains(directLabel.toLowerCase())) {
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

  /// Captures visual bounding boxes (in logical pixels) for all meaningful
  /// keyed widgets (green) and unkeyed interactive/text widgets (red) currently
  /// visible on screen.
  static List<VisualKeyItem> captureVisualKeyItems({
    bool includeChildTexts = false,
  }) {
    return _captureVisualKeyItems(includeChildTexts: includeChildTexts);
  }
}
