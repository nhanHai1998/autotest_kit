import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'visual_key_item.dart';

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
    final bool hasView =
        WidgetsBinding.instance.platformDispatcher.views.isNotEmpty;
    final double dpr = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
        : 1.0;
    final double safeDpr = dpr > 0 ? dpr : 1.0;
    final Size screenPhysical = hasView
        ? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize
        : Size.zero;
    final double screenArea = screenPhysical.width * screenPhysical.height;
    final Rect screenLogical = Rect.fromLTWH(
      0,
      0,
      screenPhysical.width / safeDpr,
      screenPhysical.height / safeDpr,
    );

    final List<VisualKeyItem> rawItems = <VisualKeyItem>[];

    int? resolveTapActionNodeId(SemanticsNode node) {
      final SemanticsData selfData = node.getSemanticsData();
      if (selfData.hasAction(SemanticsAction.tap)) return node.id;

      int? childMatch;
      void searchChildren(SemanticsNode cur) {
        if (childMatch != null) return;
        cur.visitChildren((SemanticsNode child) {
          if (childMatch != null || child.isInvisible) return false;
          final SemanticsData d = child.getSemanticsData();
          if (d.flagsCollection.isHidden) return true;
          if (d.identifier.trim().isNotEmpty &&
              d.identifier.trim() != selfData.identifier.trim()) {
            return true;
          }
          if (d.hasAction(SemanticsAction.tap)) {
            childMatch = child.id;
            return false;
          }
          searchChildren(child);
          return childMatch == null;
        });
      }

      searchChildren(node);
      if (childMatch != null) return childMatch;

      SemanticsNode? ancestor = node.parent;
      for (var depth = 0; depth < 2 && ancestor != null; depth++) {
        final SemanticsData ad = ancestor.getSemanticsData();
        if (ad.flagsCollection.scopesRoute) break;
        if (ad.hasAction(SemanticsAction.tap)) return ancestor.id;
        ancestor = ancestor.parent;
      }
      return null;
    }

    void walkNode(
      SemanticsNode node,
      Matrix4 parentTransform, {
      required SemanticsOwner owner,
      required double scaleX,
      required double scaleY,
      required bool insideKeyedAncestor,
      required bool insideUnkeyedInteractive,
    }) {
      if (node.isInvisible) return;
      final SemanticsData data = node.getSemanticsData();
      if (data.flagsCollection.isHidden) return;
      final String rawId = data.identifier.trim();
      if (rawId == internalOverlayId) return;
      final Matrix4 localTransform = parentTransform.clone();
      if (node.transform != null) {
        localTransform.multiply(node.transform!);
      }
      final Rect globalRect =
          MatrixUtils.transformRect(localTransform, node.rect);
      final Rect rawLogicalRect = Rect.fromLTRB(
        globalRect.left / scaleX,
        globalRect.top / scaleY,
        globalRect.right / scaleX,
        globalRect.bottom / scaleY,
      );
      final Rect logicalRect = screenLogical.isEmpty
          ? rawLogicalRect
          : rawLogicalRect.intersect(screenLogical);
      final double area = globalRect.width * globalRect.height;
      final bool visibleOnScreen =
          logicalRect.width >= 8 &&
          logicalRect.height >= 8 &&
          (screenLogical.isEmpty || rawLogicalRect.overlaps(screenLogical));
      final bool isFullScreenish =
          screenArea > 0 && area >= screenArea * 0.55;

      var nextInsideKeyed = insideKeyedAncestor;
      var nextInsideInteractive = insideUnkeyedInteractive;

      if (visibleOnScreen) {
        final String directLabel = cleanText(data.label);
        final String directValue = cleanText(data.value);
        final bool isTextField =
            data.flagsCollection.isTextField ||
            data.hasAction(SemanticsAction.setText);
        final bool isInteractive =
            isTextField ||
            data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.longPress) ||
            data.flagsCollection.isButton ||
            data.flagsCollection.isLink;

        final bool isBarrier =
            rawId.isEmpty &&
            (isFullScreenish || data.flagsCollection.scopesRoute) &&
            (directLabel.isEmpty ||
                barrierLabels.contains(directLabel.toLowerCase()) ||
                data.flagsCollection.scopesRoute);

        if (rawId.isNotEmpty) {
          if (!isFullScreenish) {
            nextInsideKeyed = true;
          }
          final String effectiveLabel = directLabel.isNotEmpty
              ? directLabel
              : (directValue.isNotEmpty
                  ? directValue
                  : collectSubtreeLabel(node));
          rawItems.add(
            VisualKeyItem(
              rect: logicalRect,
              identifier: rawId,
              label: effectiveLabel,
              value: directValue,
              isInteractive: isInteractive,
              isTextField: isTextField,
              isDynamicValue: isDynamicNoiseText(effectiveLabel),
              semanticsOwner: owner,
              tapActionNodeId: resolveTapActionNodeId(node),
            ),
          );
        } else if (!isBarrier && !isFullScreenish) {
          if (!insideKeyedAncestor && isInteractive && !insideUnkeyedInteractive) {
            final String effectiveLabel = directLabel.isNotEmpty
                ? directLabel
                : (directValue.isNotEmpty
                    ? directValue
                    : collectSubtreeLabel(node));
            if (!barrierLabels.contains(effectiveLabel.toLowerCase())) {
              nextInsideInteractive = true;
              rawItems.add(
                VisualKeyItem(
                  rect: logicalRect,
                  identifier: '',
                  label: effectiveLabel,
                  value: directValue,
                  isInteractive: true,
                  isTextField: isTextField,
                  isDynamicValue: isDynamicNoiseText(effectiveLabel),
                  semanticsOwner: owner,
                  tapActionNodeId: resolveTapActionNodeId(node),
                ),
              );
            }
          } else if (!isInteractive &&
              (!insideKeyedAncestor || includeChildTexts) &&
              (!insideUnkeyedInteractive || includeChildTexts) &&
              directLabel.isNotEmpty &&
              !barrierLabels.contains(directLabel.toLowerCase())) {
            rawItems.add(
              VisualKeyItem(
                rect: logicalRect,
                identifier: '',
                label: directLabel,
                value: directValue,
                isInteractive: false,
                isTextField: false,
                isDynamicValue: isDynamicNoiseText(directLabel),
                semanticsOwner: owner,
                tapActionNodeId: resolveTapActionNodeId(node),
              ),
            );
          }
        }
      }

      node.visitChildren((SemanticsNode child) {
        walkNode(
          child,
          localTransform,
          owner: owner,
          scaleX: scaleX,
          scaleY: scaleY,
          insideKeyedAncestor: nextInsideKeyed,
          insideUnkeyedInteractive: nextInsideInteractive,
        );
        return true;
      });
    }

    void walkOwner(PipelineOwner owner) {
      final SemanticsOwner? semOwner = owner.semanticsOwner;
      final SemanticsNode? root = semOwner?.rootSemanticsNode;
      if (semOwner != null && root != null) {
        final Matrix4? rt = root.transform;
        final double sx = (rt != null && rt.storage[0].abs() > 0.1)
            ? rt.storage[0].abs()
            : safeDpr;
        final double sy = (rt != null && rt.storage[5].abs() > 0.1)
            ? rt.storage[5].abs()
            : safeDpr;
        walkNode(
          root,
          Matrix4.identity(),
          owner: semOwner,
          scaleX: sx,
          scaleY: sy,
          insideKeyedAncestor: false,
          insideUnkeyedInteractive: false,
        );
      }
      owner.visitChildren(walkOwner);
    }

    walkOwner(RendererBinding.instance.rootPipelineOwner);

    final List<VisualKeyItem> deduped = <VisualKeyItem>[];
    for (final VisualKeyItem item in rawItems) {
      final int idx = deduped.indexWhere(
        (VisualKeyItem other) =>
            (other.rect.left - item.rect.left).abs() <= 4 &&
            (other.rect.top - item.rect.top).abs() <= 4 &&
            (other.rect.width - item.rect.width).abs() <= 6 &&
            (other.rect.height - item.rect.height).abs() <= 6,
      );
      if (idx < 0) {
        deduped.add(item);
      } else {
        final VisualKeyItem existing = deduped[idx];
        final bool itemWins =
            (item.hasKey && !existing.hasKey) ||
            (item.hasKey == existing.hasKey &&
                item.isInteractive &&
                !existing.isInteractive) ||
            (item.hasKey == existing.hasKey &&
                item.isInteractive == existing.isInteractive &&
                existing.label.isEmpty &&
                item.label.isNotEmpty);
        if (itemWins) {
          deduped[idx] = item;
        }
      }
    }

    deduped.sort((VisualKeyItem a, VisualKeyItem b) {
      final int dy = (a.rect.top - b.rect.top).round();
      if (dy.abs() > 10) return dy;
      return a.rect.left.compareTo(b.rect.left);
    });
    return List<VisualKeyItem>.unmodifiable(deduped);
  }
}
