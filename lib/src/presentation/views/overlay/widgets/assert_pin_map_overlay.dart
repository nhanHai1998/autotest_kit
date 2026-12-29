import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'key_xray_painter.dart';

part 'assert_picker_list_card.dart';
part 'assert_pin_hud_card.dart';

/// Full-screen Visual Map Overlay for continuous multi-field Assertion Pinning.
///
/// When QA activates `Kiểm tra` during recording, every visible keyed/unkeyed
/// UI element is highlighted on screen immediately so QA can tap fields
/// one after another (entering expected values continuously) without exiting
/// assert mode until tapping `Xong`.
class AssertPinMapOverlay extends StatefulWidget {
  const AssertPinMapOverlay({
    super.key,
    required this.route,
    required this.items,
    required this.pinnedCount,
    required this.pinnedSignatures,
    required this.onPickItem,
    required this.onRescan,
    required this.onDone,
    this.isRecording = true,
    this.failedSignatures = const <String>{},
    this.activeCondition = '',
    this.onOpenCondition,
    this.onClearCondition,
    this.recentToastCount = 0,
    this.onOpenToasts,
    this.topOverlayOverride,
    this.formulaBadges = const <String, String>{},
  });

  final String route;
  final List<VisualKeyItem> items;
  final int pinnedCount;
  final Set<String> pinnedSignatures;
  final Set<String> failedSignatures;
  final bool isRecording;
  final String activeCondition;
  final VoidCallback? onOpenCondition;
  final VoidCallback? onClearCondition;
  final int recentToastCount;
  final VoidCallback? onOpenToasts;
  final ValueChanged<VisualKeyItem> onPickItem;
  final VoidCallback onRescan;
  final VoidCallback onDone;
  final Widget? topOverlayOverride;
  final Map<String, String> formulaBadges;

  /// Canonical signature used to badge already-pinned elements during a pass.
  static String signatureOf(VisualKeyItem item) {
    if (item.hasKey) return 'id:${item.identifier}';
    return 'lbl:${item.displayText}@${item.rect.left.round()},${item.rect.top.round()}';
  }

  @override
  State<AssertPinMapOverlay> createState() => _AssertPinMapOverlayState();
}

class _AssertPinMapOverlayState extends State<AssertPinMapOverlay> {
  bool _onlyKeyed = false;
  bool _showList = false;
  bool _showHiddenTab = false;
  String _search = '';
  Offset? _hudOffset;

  List<ScreenCatalogEntry> get _hiddenCatalogItems {
    final List<ScreenCatalogEntry> allHidden =
        AutoTestKit.screenCatalog.hiddenEntriesForRoute(
      route: widget.route,
      visibleIds: widget.items
          .where((VisualKeyItem e) => e.hasKey)
          .map((VisualKeyItem e) => e.identifier),
    );
    final String q = _search.trim().toLowerCase();
    if (!_showList || q.isEmpty) return allHidden;
    return allHidden.where((ScreenCatalogEntry e) {
      return e.id.toLowerCase().contains(q) ||
          e.label.toLowerCase().contains(q) ||
          e.scope.toLowerCase().contains(q);
    }).toList();
  }

  @override
  void didUpdateWidget(covariant AssertPinMapOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topOverlayOverride == null &&
        widget.topOverlayOverride != null &&
        _showList) {
      _showList = false;
    }
  }

  List<VisualKeyItem> get _visibleItems {
    final List<VisualKeyItem> base = _onlyKeyed
        ? widget.items.where((VisualKeyItem e) => e.hasKey).toList()
        : widget.items;
    final String q = _search.trim().toLowerCase();
    if (!_showList || q.isEmpty) return base;
    return base.where((VisualKeyItem it) {
      return it.identifier.toLowerCase().contains(q) ||
          it.displayText.toLowerCase().contains(q) ||
          it.value.toLowerCase().contains(q);
    }).toList();
  }

  void _handleCanvasTap(Offset pos) {
    final List<VisualKeyItem> hits = _visibleItems
        .where((VisualKeyItem item) => item.rect.inflate(4).contains(pos))
        .toList();
    if (hits.isEmpty) return;
    hits.sort((VisualKeyItem a, VisualKeyItem b) {
      final double areaA = a.rect.width * a.rect.height;
      final double areaB = b.rect.width * b.rect.height;
      final int areaCmp = areaA.compareTo(areaB);
      if (areaCmp != 0) return areaCmp;
      if (a.hasKey != b.hasKey) return a.hasKey ? -1 : 1;
      return 0;
    });
    widget.onPickItem(hits.first);
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);
    final List<VisualKeyItem> visible = _visibleItems;

    final double hudW = math.min(560.0, screen.width - 20.0);
    final double minX = 8.0;
    final double maxX = math.max(minX, screen.width - hudW - 8.0);
    final double minY = pad.top + 6.0;
    final double maxY = math.max(minY, screen.height - pad.bottom - 120.0);
    final Offset defaultPos = Offset(
      ((screen.width - hudW) / 2.0).clamp(minX, maxX),
      minY,
    );
    final Offset hudPos = Offset(
      (_hudOffset?.dx ?? defaultPos.dx).clamp(minX, maxX),
      (_hudOffset?.dy ?? defaultPos.dy).clamp(minY, maxY),
    );

    return Positioned.fill(
      child: Semantics(
        container: true,
        identifier: SemanticsHitTester.internalOverlayId,
        child: Material(
          color: Colors.transparent,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (TapUpDetails d) =>
                      _handleCanvasTap(d.localPosition),
                  child: CustomPaint(
                    painter: KeyXrayPainter(
                      items: visible,
                      selected: null,
                      topSafeInset: pad.top + 8,
                    ),
                  ),
                ),
              ),
              if (!_showList)
                ...visible
                    .where(
                      (VisualKeyItem it) => widget.pinnedSignatures.contains(
                        AssertPinMapOverlay.signatureOf(it),
                      ),
                    )
                    .map(
                      (VisualKeyItem it) => Positioned(
                        left:
                            (it.rect.right - 16).clamp(4.0, screen.width - 24),
                        top: (it.rect.top - 6)
                            .clamp(pad.top + 4, screen.height - 24),
                        child: IgnorePointer(
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: AutoTestColors.success,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
              if (!_showList && widget.failedSignatures.isNotEmpty)
                ...visible
                    .where(
                      (VisualKeyItem it) => widget.failedSignatures.contains(
                        AssertPinMapOverlay.signatureOf(it),
                      ),
                    )
                    .map(
                      (VisualKeyItem it) => Positioned(
                        left:
                            (it.rect.right - 16).clamp(4.0, screen.width - 24),
                        top: (it.rect.top - 6)
                            .clamp(pad.top + 4, screen.height - 24),
                        child: IgnorePointer(
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: AutoTestColors.danger,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
              if (!_showList && widget.formulaBadges.isNotEmpty)
                ...visible
                    .where(
                      (VisualKeyItem it) => widget.formulaBadges.containsKey(
                        AssertPinMapOverlay.signatureOf(it),
                      ),
                    )
                    .map(
                      (VisualKeyItem it) => Positioned(
                        left: (it.rect.left - 4).clamp(4.0, screen.width - 36),
                        top: (it.rect.top - 10)
                            .clamp(pad.top + 4, screen.height - 28),
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFBF5AF2),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              widget.formulaBadges[
                                  AssertPinMapOverlay.signatureOf(it)]!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
              if (_showList && widget.topOverlayOverride == null)
                Positioned(
                  left: 12,
                  right: 12,
                  top: pad.top + 16,
                  bottom: math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _AssertPickerListCard(
                        route: widget.route,
                        items: visible,
                        hiddenItems: _hiddenCatalogItems,
                        showHiddenTab: _showHiddenTab,
                        onToggleHiddenTab: (bool v) =>
                            setState(() => _showHiddenTab = v),
                        pinnedCount: widget.pinnedCount,
                        pinnedSignatures: widget.pinnedSignatures,
                        onSearchChanged: (String v) =>
                            setState(() => _search = v),
                        onPickItem: widget.onPickItem,
                        onPickHiddenItem: (ScreenCatalogEntry entry) {
                          widget.onPickItem(
                            VisualKeyItem(
                              identifier: entry.id,
                              label: entry.displayLabel,
                              value: '',
                              rect: Rect.zero,
                              isInteractive: true,
                              isTextField: false,
                            ),
                          );
                        },
                        onBackToMap: () => setState(() => _showList = false),
                        onDone: widget.onDone,
                      ),
                    ),
                  ),
                ),
              if (widget.topOverlayOverride != null)
                Positioned(
                  left: hudPos.dx,
                  top: hudPos.dy,
                  width: hudW,
                  child: widget.topOverlayOverride!,
                )
              else if (!_showList)
                Positioned(
                  left: hudPos.dx,
                  top: hudPos.dy,
                  width: hudW,
                  child: _AssertPinHudCard(
                    isRecording: widget.isRecording,
                    pinnedCount: widget.pinnedCount,
                    failedCount: widget.failedSignatures.length,
                    totalCount: widget.items.length,
                    activeCondition: widget.activeCondition,
                    onOpenCondition: widget.onOpenCondition,
                    onClearCondition: widget.onClearCondition,
                    recentToastCount: widget.recentToastCount,
                    onOpenToasts: widget.onOpenToasts,
                    keyedCount: widget.items
                        .where((VisualKeyItem e) => e.hasKey)
                        .length,
                    onlyKeyed: _onlyKeyed,
                    onPanUpdate: (DragUpdateDetails d) {
                      setState(() {
                        _hudOffset = Offset(
                          (hudPos.dx + d.delta.dx).clamp(minX, maxX),
                          (hudPos.dy + d.delta.dy).clamp(minY, maxY),
                        );
                      });
                    },
                    onDone: widget.onDone,
                    onSelectAll: () => setState(() => _onlyKeyed = false),
                    onSelectKeyed: () => setState(() => _onlyKeyed = true),
                    onOpenList: () => setState(() => _showList = true),
                    onRescan: widget.onRescan,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
