import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'baseline_diff_card.dart';
import 'key_xray_detail_card.dart';
import 'key_xray_hud.dart';
import 'key_xray_list_card.dart';
import 'key_xray_painter.dart';

enum KeyXrayFilter { all, missing, keyed }

/// Full-screen live Visual Key X-Ray Overlay painted directly over the host app
/// UI so QA & Dev immediately see green boxes (widgets with Semantics Key) and
/// red dashed boxes (widgets missing Key), and can tap any box to inspect/copy.
class KeyXrayOverlay extends StatefulWidget {
  const KeyXrayOverlay({
    super.key,
    required this.route,
    required this.items,
    required this.onRescan,
    required this.onClose,
    required this.onReportMissingKeys,
    this.isRecording = false,
    this.baselineDiff,
    this.onSaveBaseline,
  });

  final String route;
  final List<VisualKeyItem> items;
  final VoidCallback onRescan;
  final VoidCallback onClose;
  final ValueChanged<List<VisualKeyItem>> onReportMissingKeys;
  final bool isRecording;
  final ScreenMapDiffModel? baselineDiff;
  final VoidCallback? onSaveBaseline;

  @override
  State<KeyXrayOverlay> createState() => _KeyXrayOverlayState();
}

class _KeyXrayOverlayState extends State<KeyXrayOverlay> {
  KeyXrayFilter _filter = KeyXrayFilter.all;
  VisualKeyItem? _selected;
  bool _showListSheet = false;
  bool _showBaselineDiff = false;
  bool _hudCompact = false;
  Offset? _hudOffset;
  String _searchQuery = '';
  String _copiedNotice = '';

  List<VisualKeyItem> get _keyedItems =>
      widget.items.where((VisualKeyItem e) => e.hasKey).toList();

  List<VisualKeyItem> get _missingItems =>
      widget.items.where((VisualKeyItem e) => !e.hasKey).toList();

  List<VisualKeyItem> get _visibleItems {
    switch (_filter) {
      case KeyXrayFilter.all:
        return widget.items;
      case KeyXrayFilter.missing:
        return _missingItems;
      case KeyXrayFilter.keyed:
        return _keyedItems;
    }
  }

  void _handleCanvasTap(Offset pos) {
    final List<VisualKeyItem> hits = _visibleItems
        .where((VisualKeyItem item) => item.rect.inflate(4).contains(pos))
        .toList();
    if (hits.isEmpty) {
      setState(() => _selected = null);
      return;
    }
    hits.sort((VisualKeyItem a, VisualKeyItem b) {
      final double areaA = a.rect.width * a.rect.height;
      final double areaB = b.rect.width * b.rect.height;
      final int areaCmp = areaA.compareTo(areaB);
      if (areaCmp != 0) return areaCmp;
      if (a.hasKey != b.hasKey) return a.hasKey ? -1 : 1;
      if (a.isInteractive != b.isInteractive) return a.isInteractive ? -1 : 1;
      return 0;
    });
    setState(() {
      _selected = hits.first;
      _copiedNotice = '';
    });
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedNotice = 'Đã copy $label');
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted && _copiedNotice == 'Đã copy $label') {
        setState(() => _copiedNotice = '');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);
    final int keyedCount = _keyedItems.length;
    final int missingCount = _missingItems.length;
    final List<VisualKeyItem> visible = _visibleItems;

    final double expandedHudWidth = math.min(580.0, screen.width - 24.0);
    final double hudMaxW = _hudCompact
        ? math.min(340.0, screen.width - 24.0)
        : expandedHudWidth;
    final double minX = 8.0;
    final double maxX = math.max(minX, screen.width - hudMaxW - 8.0);
    final double minY = pad.top + 6.0;
    final double estHudH = _hudCompact ? 48.0 : 118.0;
    final double maxY =
        math.max(minY, screen.height - pad.bottom - estHudH - 8.0);

    final Offset defaultPos = Offset(
      ((screen.width - hudMaxW) / 2.0).clamp(minX, maxX),
      minY,
    );
    final Offset hudPos = Offset(
      (_hudOffset?.dx ?? defaultPos.dx).clamp(minX, maxX),
      (_hudOffset?.dy ?? defaultPos.dy).clamp(minY, maxY),
    );
    final bool selectedInLowerHalf =
        _selected != null && _selected!.rect.center.dy > screen.height * 0.55;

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
                  onTapUp: (TapUpDetails details) =>
                      _handleCanvasTap(details.localPosition),
                  child: CustomPaint(
                    painter: KeyXrayPainter(
                      items: visible,
                      selected: _selected,
                      topSafeInset: pad.top + 8,
                    ),
                  ),
                ),
              ),
              if (_selected != null && !_showListSheet && !_showBaselineDiff)
                Positioned(
                  left: 12,
                  right: 12,
                  top: selectedInLowerHalf ? pad.top + 12 : null,
                  bottom:
                      selectedInLowerHalf ? null : math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: KeyXrayDetailCard(
                        item: _selected!,
                        route: widget.route,
                        copiedNotice: _copiedNotice,
                        onCopy: _copyText,
                        onSendToDev: _selected!.hasKey
                            ? null
                            : () => widget.onReportMissingKeys(
                                  <VisualKeyItem>[_selected!],
                                ),
                        onDismiss: () => setState(() => _selected = null),
                      ),
                    ),
                  ),
                ),
              if (_showListSheet)
                Positioned(
                  left: 12,
                  right: 12,
                  top: pad.top + 16,
                  bottom: math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: KeyXrayListCard(
                        items: visible,
                        route: widget.route,
                        searchQuery: _searchQuery,
                        copiedNotice: _copiedNotice,
                        onSearchChanged: (String v) =>
                            setState(() => _searchQuery = v),
                        onCopy: _copyText,
                        onSelectOnScreen: (VisualKeyItem item) {
                          setState(() {
                            _selected = item;
                            _showListSheet = false;
                          });
                        },
                        onCloseList: () =>
                            setState(() => _showListSheet = false),
                      ),
                    ),
                  ),
                ),
              if (_showBaselineDiff && widget.baselineDiff != null)
                Positioned(
                  left: 12,
                  right: 12,
                  top: pad.top + 16,
                  bottom: math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: BaselineDiffCard(
                        diff: widget.baselineDiff!,
                        onUpdateBaseline: () {
                          widget.onSaveBaseline?.call();
                          setState(() => _showBaselineDiff = false);
                        },
                        onClose: () =>
                            setState(() => _showBaselineDiff = false),
                      ),
                    ),
                  ),
                ),
              if (!_showListSheet && !_showBaselineDiff)
                Positioned(
                  left: hudPos.dx,
                  top: hudPos.dy,
                  width: _hudCompact ? null : hudMaxW,
                  child: KeyXrayHud(
                    route: widget.route,
                    isRecording: widget.isRecording,
                    compact: _hudCompact,
                    totalCount: widget.items.length,
                    keyedCount: keyedCount,
                    missingCount: missingCount,
                    filter: _filter,
                    showListSheet: _showListSheet,
                    baselineDiff: widget.baselineDiff,
                    onSaveBaseline: widget.onSaveBaseline,
                    onOpenBaselineDiff: widget.baselineDiff == null
                        ? null
                        : () => setState(() {
                              _selected = null;
                              _showListSheet = false;
                              _showBaselineDiff = true;
                            }),
                    onPanUpdate: (DragUpdateDetails d) {
                      setState(() {
                        _hudOffset = Offset(
                          (hudPos.dx + d.delta.dx).clamp(minX, maxX),
                          (hudPos.dy + d.delta.dy).clamp(minY, maxY),
                        );
                      });
                    },
                    onToggleCompact: () =>
                        setState(() => _hudCompact = !_hudCompact),
                    onReportMissing: () =>
                        widget.onReportMissingKeys(_missingItems),
                    onToggleList: () =>
                        setState(() => _showListSheet = !_showListSheet),
                    onRescan: () {
                      setState(() => _selected = null);
                      widget.onRescan();
                    },
                    onClose: widget.onClose,
                    onFilterChanged: (KeyXrayFilter next) {
                      setState(() {
                        _filter = next;
                        if (_selected != null &&
                            !_visibleItems.contains(_selected)) {
                          _selected = null;
                        }
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
