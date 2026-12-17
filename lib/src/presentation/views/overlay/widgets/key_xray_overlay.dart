import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../recorder/semantics_hit_tester.dart';
import '../../../theme/autotest_theme.dart';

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
  });

  final String route;
  final List<VisualKeyItem> items;
  final VoidCallback onRescan;
  final VoidCallback onClose;
  final ValueChanged<List<VisualKeyItem>> onReportMissingKeys;
  final bool isRecording;

  @override
  State<KeyXrayOverlay> createState() => _KeyXrayOverlayState();
}

class _KeyXrayOverlayState extends State<KeyXrayOverlay> {
  KeyXrayFilter _filter = KeyXrayFilter.all;
  VisualKeyItem? _selected;
  bool _showListSheet = false;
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
    final double maxY = math.max(minY, screen.height - pad.bottom - estHudH - 8.0);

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
              // Full-screen interactive X-Ray paint canvas.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (TapUpDetails details) =>
                      _handleCanvasTap(details.localPosition),
                  child: CustomPaint(
                    painter: _KeyXrayPainter(
                      items: visible,
                      selected: _selected,
                      topSafeInset: pad.top + 8,
                    ),
                  ),
                ),
              ),

              // Smart-positioned Detail Inspector Card (opposite side of tapped widget).
              if (_selected != null && !_showListSheet)
                Positioned(
                  left: 12,
                  right: 12,
                  top: selectedInLowerHalf ? pad.top + 12 : null,
                  bottom: selectedInLowerHalf ? null : math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: _SelectedKeyDetailCard(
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

              // Optional In-Overlay iOS List Sheet showing every keyed/missing item.
              if (_showListSheet)
                Positioned(
                  left: 12,
                  right: 12,
                  top: pad.top + 16,
                  bottom: math.max(12, pad.bottom + 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: _KeyListOverlayCard(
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
                        onCloseList: () => setState(() => _showListSheet = false),
                      ),
                    ),
                  ),
                ),

              // Draggable & Collapsible iOS Frosted HUD (drag anywhere so it never blocks UI).
              if (!_showListSheet)
                Positioned(
                  left: hudPos.dx,
                  top: hudPos.dy,
                  width: _hudCompact ? null : hudMaxW,
                  child: GestureDetector(
                    onPanUpdate: (DragUpdateDetails d) {
                      setState(() {
                        _hudOffset = Offset(
                          (hudPos.dx + d.delta.dx).clamp(minX, maxX),
                          (hudPos.dy + d.delta.dy).clamp(minY, maxY),
                        );
                      });
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        _hudCompact ? 99 : 18,
                      ),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: _hudCompact
                              ? const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                )
                              : const EdgeInsets.fromLTRB(12, 6, 12, 10),
                          decoration: BoxDecoration(
                            color: AutoTestColors.darkGlass.withValues(
                              alpha: 0.90,
                            ),
                            borderRadius: BorderRadius.circular(
                              _hudCompact ? 99 : 18,
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 0.8,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.30),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: _hudCompact
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(
                                      CupertinoIcons.move,
                                      color: Colors.white54,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 6),
                                    _HudCountPill(
                                      color: AutoTestColors.success,
                                      text: '$keyedCount có',
                                    ),
                                    const SizedBox(width: 4),
                                    _HudCountPill(
                                      color: AutoTestColors.danger,
                                      text: '$missingCount thiếu',
                                    ),
                                    if (missingCount > 0) ...<Widget>[
                                      const SizedBox(width: 6),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(99),
                                        onTap: () => widget.onReportMissingKeys(
                                          _missingItems,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AutoTestColors.danger,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: const Text(
                                            'Gửi Dev',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(width: 6),
                                    _HudIconAction(
                                      icon: CupertinoIcons.chevron_down,
                                      tooltip: 'Mở rộng bảng Soi Key',
                                      onTap: () => setState(
                                        () => _hudCompact = false,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    _HudIconAction(
                                      icon: CupertinoIcons.xmark,
                                      tooltip: 'Đóng Soi Key',
                                      color: const Color(0xFFFF453A),
                                      onTap: widget.onClose,
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    // Drag grabber pill so QA/Dev immediately see they can drag anywhere.
                                    Container(
                                      width: 36,
                                      height: 3.5,
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.32,
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                    Row(
                                      children: <Widget>[
                                        const Icon(
                                          CupertinoIcons.viewfinder,
                                          color: Color(0xFF64D2FF),
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: <Widget>[
                                                  const Text(
                                                    'Soi Key UI',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: -0.2,
                                                    ),
                                                  ),
                                                  _HudCountPill(
                                                    color:
                                                        AutoTestColors.success,
                                                    text: '$keyedCount có Key',
                                                  ),
                                                  _HudCountPill(
                                                    color:
                                                        AutoTestColors.danger,
                                                    text: '$missingCount thiếu',
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                widget.isRecording
                                                    ? '${widget.route} · Giữ kéo bảng này đi chỗ khác nếu bị che'
                                                    : '${widget.route} · Kéo bảng này đi bất kỳ đâu · Chạm ô để xem Key',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.68),
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (missingCount > 0) ...<Widget>[
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                            onTap: () =>
                                                widget.onReportMissingKeys(
                                              _missingItems,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AutoTestColors.danger,
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: <Widget>[
                                                  const Icon(
                                                    CupertinoIcons
                                                        .paperplane_fill,
                                                    size: 12,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'Gửi Dev ($missingCount)',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        _HudIconAction(
                                          icon: CupertinoIcons.list_bullet,
                                          tooltip: 'Danh sách Key',
                                          active: _showListSheet,
                                          onTap: () => setState(
                                            () =>
                                                _showListSheet = !_showListSheet,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        _HudIconAction(
                                          icon: CupertinoIcons.refresh,
                                          tooltip: 'Quét lại',
                                          onTap: () {
                                            setState(() => _selected = null);
                                            widget.onRescan();
                                          },
                                        ),
                                        const SizedBox(width: 5),
                                        _HudIconAction(
                                          icon: CupertinoIcons.chevron_up,
                                          tooltip: 'Thu gọn bảng',
                                          onTap: () => setState(
                                            () => _hudCompact = true,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        _HudIconAction(
                                          icon: CupertinoIcons.xmark,
                                          tooltip: 'Đóng Soi Key',
                                          color: const Color(0xFFFF453A),
                                          onTap: widget.onClose,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: CupertinoSlidingSegmentedControl<
                                          KeyXrayFilter>(
                                        groupValue: _filter,
                                        backgroundColor: Colors.white
                                            .withValues(alpha: 0.12),
                                        thumbColor: const Color(0xFF3A3A3C),
                                        onValueChanged: (KeyXrayFilter? next) {
                                          if (next == null) return;
                                          setState(() {
                                            _filter = next;
                                            if (_selected != null &&
                                                !_visibleItems.contains(
                                                  _selected,
                                                )) {
                                              _selected = null;
                                            }
                                          });
                                        },
                                        children: <KeyXrayFilter, Widget>{
                                          KeyXrayFilter.all: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 5,
                                            ),
                                            child: Text(
                                              'Tất cả (${widget.items.length})',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          KeyXrayFilter.missing: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 5,
                                            ),
                                            child: Text(
                                              'Thiếu Key ($missingCount)',
                                              style: const TextStyle(
                                                color: Color(0xFFFF6961),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          KeyXrayFilter.keyed: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 5,
                                            ),
                                            child: Text(
                                              'Có Key ($keyedCount)',
                                              style: const TextStyle(
                                                color: Color(0xFF30D158),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudCountPill extends StatelessWidget {
  const _HudCountPill({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 0.7),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HudIconAction extends StatelessWidget {
  const _HudIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = Colors.white,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: active
                ? AutoTestColors.primary
                : Colors.white.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: active ? Colors.white : color),
        ),
      ),
    );
  }
}

class _SelectedKeyDetailCard extends StatelessWidget {
  const _SelectedKeyDetailCard({
    required this.item,
    required this.route,
    required this.copiedNotice,
    required this.onCopy,
    required this.onDismiss,
    this.onSendToDev,
  });

  final VisualKeyItem item;
  final String route;
  final String copiedNotice;
  final Future<void> Function(String text, String label) onCopy;
  final VoidCallback onDismiss;
  final VoidCallback? onSendToDev;

  @override
  Widget build(BuildContext context) {
    final bool hasKey = item.hasKey;
    final Color accent =
        hasKey ? AutoTestColors.success : AutoTestColors.danger;
    final Color softBg =
        hasKey ? AutoTestColors.successSoft : AutoTestColors.dangerSoft;
    final String kindLabel = item.isTextField
        ? 'Ô nhập liệu'
        : (item.isInteractive ? 'Nút / Phần tử bấm' : 'Chữ hiển thị');
    final String suggested = item.suggestKey(route);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      hasKey
                          ? CupertinoIcons.checkmark_seal_fill
                          : CupertinoIcons.exclamationmark_triangle_fill,
                      size: 13,
                      color: accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasKey ? 'ĐÃ CÓ KEY · $kindLabel' : 'THIẾU KEY · $kindLabel',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (copiedNotice.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    copiedNotice,
                    style: const TextStyle(
                      color: AutoTestColors.success,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: onDismiss,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    CupertinoIcons.xmark_circle_fill,
                    size: 20,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasKey) ...<Widget>[
            const Text(
              'SEMANTICS KEY ID',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.inkMuted,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                item.identifier,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.ink,
                ),
              ),
            ),
            if (item.displayText.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'Nhãn hiển thị: ${item.displayText}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.primary,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(item.identifier, 'Key ID'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          CupertinoIcons.doc_on_doc,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Copy Key ID',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ] else ...<Widget>[
            Text(
              'Phần tử: ${item.displayText}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Vị trí: (${item.rect.left.round()}, ${item.rect.top.round()}) · '
              '${item.rect.width.round()}×${item.rect.height.round()}pt · Route: $route',
              style: const TextStyle(
                fontSize: 11.5,
                color: AutoTestColors.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'GỢI Ý TÊN KEY CHO DEV GẮN VÀO WIDGET',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.inkMuted,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                suggested,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.danger,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (onSendToDev != null) ...<Widget>[
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      minimumSize: const Size(0, 38),
                      color: AutoTestColors.danger,
                      borderRadius: BorderRadius.circular(11),
                      onPressed: onSendToDev,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            CupertinoIcons.paperplane_fill,
                            size: 13,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Gửi Dev',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.primary,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(suggested, 'gợi ý Key'),
                    child: const Text(
                      'Copy gợi ý',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(
                      "AutoTestKey(id: '$suggested', child: ...)",
                      'snippet AutoTestKey',
                    ),
                    child: const Text(
                      'Copy code',
                      style: TextStyle(
                        color: AutoTestColors.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KeyListOverlayCard extends StatelessWidget {
  const _KeyListOverlayCard({
    required this.items,
    required this.route,
    required this.searchQuery,
    required this.copiedNotice,
    required this.onSearchChanged,
    required this.onCopy,
    required this.onSelectOnScreen,
    required this.onCloseList,
  });

  final List<VisualKeyItem> items;
  final String route;
  final String searchQuery;
  final String copiedNotice;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function(String text, String label) onCopy;
  final ValueChanged<VisualKeyItem> onSelectOnScreen;
  final VoidCallback onCloseList;

  @override
  Widget build(BuildContext context) {
    final String q = searchQuery.trim().toLowerCase();
    final List<VisualKeyItem> filtered = q.isEmpty
        ? items
        : items.where((VisualKeyItem e) {
            return e.identifier.toLowerCase().contains(q) ||
                e.label.toLowerCase().contains(q) ||
                e.value.toLowerCase().contains(q) ||
                e.suggestKey(route).toLowerCase().contains(q);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.circular(18),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Danh sách phần tử (${filtered.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                ),
                if (copiedNotice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      copiedNotice,
                      style: const TextStyle(
                        color: AutoTestColors.success,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                  onPressed: onCloseList,
                  child: const Text(
                    'Xem trên UI',
                    style: TextStyle(
                      color: AutoTestColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: CupertinoSearchTextField(
              placeholder: 'Tìm theo tên Key hoặc chữ trên màn...',
              onChanged: onSearchChanged,
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Không tìm thấy phần tử phù hợp.',
                      style: TextStyle(
                        color: AutoTestColors.inkMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, int i) {
                      final VisualKeyItem item = filtered[i];
                      final bool hasKey = item.hasKey;
                      final String copyPayload =
                          hasKey ? item.identifier : item.suggestKey(route);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onSelectOnScreen(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AutoTestColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: hasKey
                                  ? AutoTestColors.success.withValues(alpha: 0.35)
                                  : AutoTestColors.danger.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                hasKey
                                    ? CupertinoIcons.checkmark_circle_fill
                                    : CupertinoIcons.exclamationmark_circle_fill,
                                size: 18,
                                color: hasKey
                                    ? AutoTestColors.success
                                    : AutoTestColors.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      hasKey
                                          ? item.identifier
                                          : 'Thiếu Key · ${item.displayText}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: hasKey ? 'monospace' : null,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: hasKey
                                            ? AutoTestColors.ink
                                            : AutoTestColors.danger,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hasKey
                                          ? item.displayText
                                          : 'Gợi ý: $copyPayload',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AutoTestColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => onCopy(
                                  copyPayload,
                                  hasKey ? 'Key ID' : 'gợi ý Key',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    CupertinoIcons.doc_on_doc,
                                    size: 16,
                                    color: AutoTestColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _KeyXrayPainter extends CustomPainter {
  const _KeyXrayPainter({
    required this.items,
    required this.selected,
    required this.topSafeInset,
  });

  final List<VisualKeyItem> items;
  final VisualKeyItem? selected;
  final double topSafeInset;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle dark scrim so colored green/red frames pop clearly on bright UIs.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    final List<Rect> placedTags = <Rect>[];

    // 1. Draw all boxes first (unselected first, selected last on top).
    for (final VisualKeyItem item in items) {
      if (item == selected) continue;
      _paintBox(canvas, item, isSelected: false);
    }
    if (selected != null && items.contains(selected)) {
      _paintBox(canvas, selected!, isSelected: true);
    }

    // 2. Draw compact readable pill tags with collision avoidance.
    if (selected != null && items.contains(selected)) {
      _paintTag(
        canvas,
        size,
        selected!,
        placedTags,
        forceDraw: true,
        isSelected: true,
      );
    }
    for (final VisualKeyItem item in items) {
      if (item == selected) continue;
      _paintTag(
        canvas,
        size,
        item,
        placedTags,
        forceDraw: false,
        isSelected: false,
      );
    }
  }

  void _paintBox(Canvas canvas, VisualKeyItem item, {required bool isSelected}) {
    final Rect r = item.rect;
    final RRect rr = RRect.fromRectAndRadius(r, const Radius.circular(6));
    final Color color =
        item.hasKey ? AutoTestColors.success : AutoTestColors.danger;

    final Paint fillPaint = Paint()
      ..color = color.withValues(
        alpha: isSelected
            ? 0.26
            : (item.hasKey ? 0.10 : (item.isInteractive ? 0.13 : 0.07)),
      )
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rr, fillPaint);

    if (item.hasKey || isSelected) {
      final Paint strokePaint = Paint()
        ..color = isSelected ? const Color(0xFF0A84FF) : color
        ..strokeWidth = isSelected ? 2.6 : 1.6
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(rr, strokePaint);
    } else {
      _drawDashedRRect(
        canvas,
        rr,
        Paint()
          ..color = color
          ..strokeWidth = item.isInteractive ? 1.8 : 1.3
          ..style = PaintingStyle.stroke,
      );
    }
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    final Path path = Path()..addRRect(rrect);
    const double dashLen = 5.0;
    const double gapLen = 3.5;
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final double next = math.min(distance + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLen + gapLen;
      }
    }
  }

  void _paintTag(
    Canvas canvas,
    Size size,
    VisualKeyItem item,
    List<Rect> placedTags, {
    required bool forceDraw,
    required bool isSelected,
  }) {
    final String rawTag = item.hasKey
        ? _shortenId(item.identifier)
        : (item.isTextField
            ? 'Thiếu Key · Ô nhập'
            : (item.isInteractive ? 'Thiếu Key' : 'Chưa có Key'));

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: rawTag,
        style: TextStyle(
          color: Colors.white,
          fontSize: isSelected ? 10.5 : 9.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: math.min(size.width * 0.65, 220));

    const double padH = 5.0;
    const double padV = 2.0;
    final double tagW = tp.width + padH * 2;
    final double tagH = tp.height + padV * 2;

    final double left = item.rect.left.clamp(4.0, math.max(4.0, size.width - tagW - 4));
    double top = item.rect.top - tagH + 2;
    if (top < topSafeInset) {
      top = item.rect.top + 2;
    }
    top = top.clamp(4.0, math.max(4.0, size.height - tagH - 4));

    Rect candidate = Rect.fromLTWH(left, top, tagW, tagH);
    if (!forceDraw) {
      final bool overlaps = placedTags.any(
        (Rect other) => other.inflate(1.5).overlaps(candidate),
      );
      if (overlaps) {
        // Try shifting inside bottom-left of the box once before skipping.
        final double altTop = (item.rect.bottom - tagH - 2).clamp(
          4.0,
          math.max(4.0, size.height - tagH - 4),
        );
        final Rect alt = Rect.fromLTWH(left, altTop, tagW, tagH);
        if (placedTags.any((Rect other) => other.inflate(1.5).overlaps(alt))) {
          return;
        }
        candidate = alt;
      }
    }

    placedTags.add(candidate);
    final Color bg = isSelected
        ? AutoTestColors.primary
        : (item.hasKey
            ? const Color(0xFF1E8E3E)
            : const Color(0xFFD93025));

    canvas.drawRRect(
      RRect.fromRectAndRadius(candidate, const Radius.circular(5)),
      Paint()..color = bg.withValues(alpha: 0.94),
    );
    tp.paint(canvas, Offset(candidate.left + padH, candidate.top + padV));
  }

  String _shortenId(String id) {
    if (id.length <= 22) return id;
    return '…${id.substring(id.length - 20)}';
  }

  @override
  bool shouldRepaint(covariant _KeyXrayPainter oldDelegate) {
    return oldDelegate.items != items || oldDelegate.selected != selected;
  }
}
