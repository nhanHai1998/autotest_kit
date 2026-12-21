import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'key_xray_painter.dart';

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
    this.topOverlayOverride,
    this.formulaBadges = const <String, String>{},
  });

  final String route;
  final List<VisualKeyItem> items;
  final int pinnedCount;
  final Set<String> pinnedSignatures;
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
  String _search = '';
  Offset? _hudOffset;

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
                        pinnedCount: widget.pinnedCount,
                        pinnedSignatures: widget.pinnedSignatures,
                        onSearchChanged: (String v) =>
                            setState(() => _search = v),
                        onPickItem: widget.onPickItem,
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
                      borderRadius: BorderRadius.circular(18),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF1C1C1E).withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFFFF9F0A)
                                  .withValues(alpha: 0.65),
                              width: 1,
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.32),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  const Icon(
                                    CupertinoIcons.checkmark_seal_fill,
                                    color: Color(0xFFFF9F0A),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Ghim Kiểm tra liên tục (${widget.pinnedCount})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(99),
                                    onTap: widget.onDone,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AutoTestColors.success,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        widget.pinnedCount > 0
                                            ? 'Xong (${widget.pinnedCount})'
                                            : 'Đóng',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Chạm lần lượt từng ô trên màn hình (hoặc mở Danh sách) để ghim nhiều trường liên tục',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _MiniChip(
                                    label: 'Tất cả (${widget.items.length})',
                                    active: !_onlyKeyed,
                                    onTap: () =>
                                        setState(() => _onlyKeyed = false),
                                  ),
                                  _MiniChip(
                                    label:
                                        'Có Key (${widget.items.where((VisualKeyItem e) => e.hasKey).length})',
                                    active: _onlyKeyed,
                                    onTap: () =>
                                        setState(() => _onlyKeyed = true),
                                  ),
                                  _MiniChip(
                                    icon: CupertinoIcons.list_bullet,
                                    label: 'Chọn dạng danh sách',
                                    active: false,
                                    onTap: () =>
                                        setState(() => _showList = true),
                                  ),
                                  _MiniChip(
                                    icon: CupertinoIcons.refresh,
                                    label: 'Quét lại',
                                    active: false,
                                    onTap: widget.onRescan,
                                  ),
                                ],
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

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFF9F0A)
              : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 12, color: Colors.white),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssertPickerListCard extends StatelessWidget {
  const _AssertPickerListCard({
    required this.route,
    required this.items,
    required this.pinnedCount,
    required this.pinnedSignatures,
    required this.onSearchChanged,
    required this.onPickItem,
    required this.onBackToMap,
    required this.onDone,
  });

  final String route;
  final List<VisualKeyItem> items;
  final int pinnedCount;
  final Set<String> pinnedSignatures;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<VisualKeyItem> onPickItem;
  final VoidCallback onBackToMap;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AutoTestColors.surface,
      borderRadius: BorderRadius.circular(18),
      elevation: 10,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Chọn trường cần kiểm tra (Đã ghim $pinnedCount)',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          '$route · Chạm từng dòng để nhập giá trị mong đợi liên tục',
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
                  TextButton(
                    onPressed: onBackToMap,
                    child: const Text('Xem Map'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.success,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    onPressed: onDone,
                    child: Text('Xong ($pinnedCount)'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: CupertinoSearchTextField(
                placeholder: 'Tìm theo Key hoặc chữ/giá trị đang hiển thị...',
                onChanged: onSearchChanged,
              ),
            ),
            const Divider(height: 1, color: AutoTestColors.border),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (BuildContext context, int i) {
                  final VisualKeyItem it = items[i];
                  final bool pinned = pinnedSignatures.contains(
                    AssertPinMapOverlay.signatureOf(it),
                  );
                  return InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => onPickItem(it),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: pinned
                            ? AutoTestColors.successSoft
                            : AutoTestColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: pinned
                              ? AutoTestColors.success.withValues(alpha: 0.45)
                              : AutoTestColors.border,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            pinned
                                ? CupertinoIcons.checkmark_circle_fill
                                : (it.hasKey
                                    ? CupertinoIcons.tag_fill
                                    : CupertinoIcons.exclamationmark_circle),
                            size: 18,
                            color: pinned
                                ? AutoTestColors.success
                                : (it.hasKey
                                    ? AutoTestColors.primary
                                    : AutoTestColors.warning),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  it.displayText.isNotEmpty
                                      ? it.displayText
                                      : it.identifier,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AutoTestColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  it.hasKey
                                      ? 'Key: ${it.identifier}'
                                      : 'Chưa có Key (bám theo chữ)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AutoTestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            pinned ? 'Ghim thêm' : 'Chọn',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: pinned
                                  ? AutoTestColors.success
                                  : AutoTestColors.primary,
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
      ),
    );
  }
}
