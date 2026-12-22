import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';

/// Visual element captured from Flutter's live [SemanticsOwner] tree for
/// on-screen Key X-Ray inspection.
class VisualKeyItem {
  const VisualKeyItem({
    required this.rect,
    required this.identifier,
    required this.label,
    required this.value,
    required this.isInteractive,
    required this.isTextField,
    this.isDynamicValue = false,
    this.semanticsOwner,
    this.tapActionNodeId,
  });

  /// Logical-pixel bounding box matching Flutter's root [Stack] coordinates.
  final Rect rect;
  final String identifier;
  final String label;
  final String value;
  final bool isInteractive;
  final bool isTextField;

  /// True when the node displays dynamic numeric, currency, or date/time output
  /// (e.g. `125.000đ`, `3`, `18/12/2026`) that should carry an explicit result
  /// key for assertion & regression verification.
  final bool isDynamicValue;

  /// Live [SemanticsOwner] owning this node (used by on-device replay to
  /// invoke [SemanticsAction.tap] directly with zero coordinate/overlay miss).
  final SemanticsOwner? semanticsOwner;

  /// [SemanticsNode.id] of this node (or its tappable child/parent) that
  /// handles [SemanticsAction.tap].
  final int? tapActionNodeId;

  bool get hasKey => identifier.isNotEmpty;

  String get displayText {
    if (label.isNotEmpty) return label;
    if (value.isNotEmpty) return value;
    return isInteractive ? '(Nút không chữ / Icon)' : '(Không có chữ)';
  }

  /// Auto-generates a clean snake_case key suggestion for Dev based on route
  /// and visible label.
  String suggestKey(String route) {
    final String routeSlug = _slugify(route);
    final String head = routeSlug.isEmpty ? 'screen' : routeSlug;
    final String rawLabel = label.isNotEmpty ? label : value;
    if (isDynamicValue && !isInteractive && !isTextField) {
      final String lower = rawLabel.toLowerCase();
      if (lower.contains('đ') || lower.contains('vnd') || lower.contains('₫')) {
        return '${head}_result_amount';
      }
      if (rawLabel.contains('/') || rawLabel.contains(':')) {
        return '${head}_result_datetime';
      }
      return '${head}_result_value';
    }
    final String prefix = isTextField
        ? 'input'
        : (isInteractive ? 'tap' : 'text');
    final String labelSlug = _slugify(rawLabel);
    final String tail = labelSlug.isEmpty
        ? (isTextField ? 'field' : (isInteractive ? 'button' : 'label'))
        : labelSlug;
    return '${head}_${prefix}_$tail';
  }

  static String _slugify(String raw) {
    final String folded = _foldVietnamese(raw).toLowerCase();
    final String cleaned = folded
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.length > 32) {
      return cleaned.substring(0, 32).replaceAll(RegExp(r'_+$'), '');
    }
    return cleaned;
  }

  static String _foldVietnamese(String input) {
    const Map<String, String> map = <String, String>{
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final StringBuffer out = StringBuffer();
    for (final int rune in input.toLowerCase().runes) {
      final String ch = String.fromCharCode(rune);
      out.write(map[ch] ?? ch);
    }
    return out.toString();
  }
}

/// Result of hit-testing the live Flutter [SemanticsNode] tree at a tap point.
class SemanticsHitResult {
  const SemanticsHitResult({
    required this.identifier,
    required this.label,
    required this.value,
    required this.bounds,
    required this.area,
    this.isRouteContainer = false,
    this.isInteractive = false,
  });

  final String identifier;
  final String label;
  final String value;
  final RecordedBoundsModel bounds;
  final double area;

  /// True when this node is a full-screen route/dialog/modal-barrier wrapper
  /// (e.g. `"Hộp thoại"`, `"Dialog"`, `"Dismiss"`, `"Đóng"`) with no explicit ID.
  final bool isRouteContainer;

  /// True when this node accepts tap/longPress/text input or is flagged as a
  /// button/link.
  final bool isInteractive;
}

/// Walks Flutter's live [SemanticsOwner] tree in physical-pixel coordinates
/// (accounting for `devicePixelRatio`) and resolves the most specific node
/// under a logical tap coordinate.
class SemanticsHitTester {
  const SemanticsHitTester._();

  /// Internal Semantics identifier attached to `autotest_kit`'s own floating
  /// overlay widgets so Key X-Ray & Screen Key Map snapshots NEVER scan or
  /// report the toolkit's own HUD / control bar.
  static const String internalOverlayId = '__autotest_kit_internal_overlay__';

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

    String collectSubtreeLabel(SemanticsNode parent) {
      final List<String> parts = <String>[];
      void collect(SemanticsNode n) {
        if (n.isInvisible || parts.length >= 3) return;
        final SemanticsData d = n.getSemanticsData();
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
          return parts.length < 3;
        });
      }

      collect(parent);
      return _cleanText(parts.join(' · '));
    }

    int? resolveTapActionNodeId(SemanticsNode node) {
      final SemanticsData selfData = node.getSemanticsData();
      if (selfData.hasAction(SemanticsAction.tap)) return node.id;

      // Check descendants belonging to this same widget (stop at nested
      // elements that declare a different explicit identifier).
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

      // Check up to 2 immediate parents (e.g. keyed AppText inside InkWell),
      // avoiding full-screen barriers/route containers.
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
        final String directLabel = _cleanText(data.label);
        final String directValue = _cleanText(data.value);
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
                _barrierLabels.contains(directLabel.toLowerCase()) ||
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
              isDynamicValue: _isDynamicNoiseText(effectiveLabel),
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
            if (!_barrierLabels.contains(effectiveLabel.toLowerCase())) {
              nextInsideInteractive = true;
              rawItems.add(
                VisualKeyItem(
                  rect: logicalRect,
                  identifier: '',
                  label: effectiveLabel,
                  value: directValue,
                  isInteractive: true,
                  isTextField: isTextField,
                  isDynamicValue: _isDynamicNoiseText(effectiveLabel),
                  semanticsOwner: owner,
                  tapActionNodeId: resolveTapActionNodeId(node),
                ),
              );
            }
          } else if (!isInteractive &&
              (!insideKeyedAncestor || includeChildTexts) &&
              (!insideUnkeyedInteractive || includeChildTexts) &&
              directLabel.isNotEmpty &&
              !_barrierLabels.contains(directLabel.toLowerCase())) {
            rawItems.add(
              VisualKeyItem(
                rect: logicalRect,
                identifier: '',
                label: directLabel,
                value: directValue,
                isInteractive: false,
                isTextField: false,
                isDynamicValue: _isDynamicNoiseText(directLabel),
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
        // Read exact root scale directly from RenderView's semantics transform
        // so logicalRect matches GestureBinding coordinates to 0.0px even under
        // Display Zoom or custom ViewConfiguration DPR.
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

    // Deduplicate overlapping identical rectangles while preserving keyed first.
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

    // Sort top-to-bottom, left-to-right for natural list & label ordering.
    deduped.sort((VisualKeyItem a, VisualKeyItem b) {
      final int dy = (a.rect.top - b.rect.top).round();
      if (dy.abs() > 10) return dy;
      return a.rect.left.compareTo(b.rect.left);
    });
    return List<VisualKeyItem>.unmodifiable(deduped);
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
      // 3. Prefer interactive nodes (buttons/taps/inputs) over passive text children.
      if (a.isInteractive != b.isInteractive) {
        return a.isInteractive ? -1 : 1;
      }
      // 4. Fallback label/value next.
      final bool aHasLabel = a.label.isNotEmpty || a.value.isNotEmpty;
      final bool bHasLabel = b.label.isNotEmpty || b.value.isNotEmpty;
      if (aHasLabel != bHasLabel) return aHasLabel ? -1 : 1;
      // 5. Smallest bounding box (most specific child).
      return a.area.compareTo(b.area);
    });
    return candidates.first;
  }

  static String _collectSubtreeLabel(SemanticsNode parent) {
    final List<String> parts = <String>[];
    void collect(SemanticsNode n) {
      if (n.isInvisible || parts.length >= 3) return;
      final SemanticsData d = n.getSemanticsData();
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
        return parts.length < 3;
      });
    }

    collect(parent);
    return _cleanText(parts.join(' · '));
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
    final SemanticsData data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) return;
    final String id = data.identifier.trim();
    if (id == internalOverlayId) return;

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
          ? _collectSubtreeLabel(node)
          : directLabel;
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
              left: globalRect.left / dpr,
              top: globalRect.top / dpr,
              right: globalRect.right / dpr,
              bottom: globalRect.bottom / dpr,
            ),
            area: area,
            isRouteContainer: isGenericBarrier || isRouteScope,
            isInteractive: isInteractive,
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
