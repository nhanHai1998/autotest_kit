import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

part 'mini_control_bar_button.dart';

/// Modern iOS 18 / Liquid Glass Control-Center floating 2×2 toolbar.
///
/// Keeps only the **4 biggest, most-used actions** visible at all times so
/// non-technical testers never face a wall of tiny buttons. Tapping **`Thêm`**
/// morphs the same frosted-glass panel in-place into a clean iOS menu list
/// (so it works safely even above `MaterialApp`'s `Navigator`).
class MiniControlBar extends StatefulWidget {
  const MiniControlBar({
    super.key,
    required this.recording,
    required this.steps,
    required this.apiErrs,
    required this.dataErrs,
    required this.savedCaseCount,
    required this.failedCaseCount,
    required this.assertPinMode,
    required this.onCollapse,
    required this.onToggleRecord,
    required this.onOpenSavedCases,
    required this.onReportBug,
    required this.onOpenApiLog,
    required this.onToggleAssertPin,
    required this.onScanScreen,
    required this.onUndo,
    required this.onOpenSettings,
    this.hasActiveCondition = false,
    this.onOpenCondition,
    this.networkChaosSummary = '',
    this.onOpenNetworkChaos,
    this.textScaleOverride,
    this.onCycleTextScale,
    this.customInspectors = const <AutoTestCustomInspector>[],
    this.onOpenCustomInspector,
    this.vertical = false,
    this.dockedOnRight = true,
    this.pendingSuffixCount = 0,
  });

  final bool recording;
  final int steps;
  final int pendingSuffixCount;
  final int apiErrs;
  final int dataErrs;
  final int savedCaseCount;
  final int failedCaseCount;
  final bool assertPinMode;
  final bool hasActiveCondition;
  final VoidCallback onCollapse;
  final VoidCallback onToggleRecord;
  final VoidCallback onOpenSavedCases;
  final VoidCallback onReportBug;
  final VoidCallback onOpenApiLog;
  final VoidCallback onToggleAssertPin;
  final VoidCallback? onOpenCondition;
  final String networkChaosSummary;
  final VoidCallback? onOpenNetworkChaos;
  final double? textScaleOverride;
  final VoidCallback? onCycleTextScale;
  final List<AutoTestCustomInspector> customInspectors;
  final ValueChanged<AutoTestCustomInspector>? onOpenCustomInspector;
  final VoidCallback onScanScreen;
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;
  final bool vertical;
  final bool dockedOnRight;

  @override
  State<MiniControlBar> createState() => _MiniControlBarState();
}

class _MiniControlBarState extends State<MiniControlBar> {
  bool _showMore = false;

  void _runMoreAction(VoidCallback action) {
    setState(() => _showMore = false);
    action();
  }

  List<Widget> _buildPrimaryTiles() {
    final bool hasChaos = widget.networkChaosSummary.isNotEmpty;
    final bool hasScale = widget.textScaleOverride != null;
    final bool hasMoreBadge = widget.apiErrs > 0 ||
        widget.dataErrs > 0 ||
        widget.hasActiveCondition ||
        hasChaos ||
        hasScale;
    final Color moreBadgeColor = (widget.apiErrs > 0 || widget.dataErrs > 0)
        ? const Color(0xFFFF453A)
        : (hasChaos ? const Color(0xFFFF9F0A) : const Color(0xFF64D2FF));

    if (widget.recording) {
      return <Widget>[
        _IosControlTile(
          icon: CupertinoIcons.stop_circle_fill,
          label: widget.pendingSuffixCount > 0
              ? 'Dừng (${widget.steps}+${widget.pendingSuffixCount})'
              : 'Dừng (${widget.steps})',
          color: const Color(0xFFFF453A),
          highlighted: true,
          onTap: widget.onToggleRecord,
        ),
        _IosControlTile(
          icon: CupertinoIcons.checkmark_shield_fill,
          label: widget.assertPinMode ? 'Đang chốt' : 'Chốt KQ',
          color: widget.assertPinMode
              ? const Color(0xFFFFD60A)
              : const Color(0xFF30D158),
          highlighted: widget.assertPinMode,
          onTap: widget.onToggleAssertPin,
        ),
        _IosControlTile(
          icon: CupertinoIcons.arrow_uturn_left,
          label: 'Lùi 1 bước',
          color: Colors.white.withValues(alpha: 0.92),
          onTap: widget.onUndo,
        ),
        _IosControlTile(
          icon: CupertinoIcons.ellipsis_circle_fill,
          label: 'Thêm',
          color: Colors.white.withValues(alpha: 0.88),
          badgeColor: hasMoreBadge ? moreBadgeColor : null,
          onTap: () => setState(() => _showMore = true),
        ),
      ];
    }

    return <Widget>[
      _IosControlTile(
        icon: CupertinoIcons.smallcircle_fill_circle,
        label: 'Ghi test',
        color: const Color(0xFF30D158),
        onTap: widget.onToggleRecord,
      ),
      _IosControlTile(
        icon: CupertinoIcons.play_circle_fill,
        label: widget.failedCaseCount > 0
            ? 'Kho (${widget.failedCaseCount} lỗi)'
            : (widget.savedCaseCount > 0
                ? 'Kho (${widget.savedCaseCount})'
                : 'Kho Case'),
        color: widget.failedCaseCount > 0
            ? const Color(0xFFFFD60A)
            : const Color(0xFF0A84FF),
        highlighted: widget.failedCaseCount > 0,
        onTap: widget.onOpenSavedCases,
      ),
      _IosControlTile(
        icon: CupertinoIcons.ant_fill,
        label: 'Báo lỗi',
        color: const Color(0xFFFF9F0A),
        onTap: widget.onReportBug,
      ),
      _IosControlTile(
        icon: CupertinoIcons.ellipsis_circle_fill,
        label: 'Thêm',
        color: Colors.white.withValues(alpha: 0.88),
        badgeColor: hasMoreBadge ? moreBadgeColor : null,
        onTap: () => setState(() => _showMore = true),
      ),
    ];
  }

  Widget _buildMoreMenuList() {
    final int totalApiIssues = widget.apiErrs + widget.dataErrs;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!widget.recording)
          _IosGlassMenuRow(
            icon: CupertinoIcons.checkmark_shield_fill,
            color: const Color(0xFF30D158),
            title: 'Kiểm tra nhanh màn hình',
            subtitle: 'Chạm chữ hoặc ô nhập để kiểm tra',
            onTap: () => _runMoreAction(widget.onToggleAssertPin),
          ),
        if (widget.onOpenCondition != null)
          _IosGlassMenuRow(
            icon: CupertinoIcons.arrow_branch,
            color: const Color(0xFFBF5AF2),
            title: 'Đặt điều kiện NẾU → THÌ',
            subtitle: widget.hasActiveCondition
                ? 'Đang bật điều kiện lọc bước'
                : 'Bỏ qua nếu cửa hàng tắt tính năng',
            badge: widget.hasActiveCondition ? 'Bật' : null,
            onTap: () => _runMoreAction(widget.onOpenCondition!),
          ),
        if (widget.recording)
          _IosGlassMenuRow(
            icon: CupertinoIcons.ant_fill,
            color: const Color(0xFFFF9F0A),
            title: 'Báo lỗi ngay',
            subtitle: 'Chụp ảnh & gửi lỗi cho Dev',
            onTap: () => _runMoreAction(widget.onReportBug),
          ),
        _IosGlassMenuRow(
          icon: CupertinoIcons.arrow_up_arrow_down_circle_fill,
          color: totalApiIssues > 0
              ? const Color(0xFFFF453A)
              : const Color(0xFF0A84FF),
          title: 'Xem lịch sử gọi API',
          subtitle: totalApiIssues > 0
              ? 'Có $totalApiIssues lỗi mạng / dữ liệu'
              : 'Kiểm tra các API vừa gọi',
          badge: totalApiIssues > 0 ? '$totalApiIssues' : null,
          badgeColor: const Color(0xFFFF453A),
          onTap: () => _runMoreAction(widget.onOpenApiLog),
        ),
        if (widget.onOpenNetworkChaos != null)
          _IosGlassMenuRow(
            icon: CupertinoIcons.wifi_exclamationmark,
            color: const Color(0xFFFF9F0A),
            title: 'Giả lập Mạng & Ép lỗi API',
            subtitle: widget.networkChaosSummary.isNotEmpty
                ? widget.networkChaosSummary
                : 'Offline, mạng chậm 2s/5s, ép 500/401',
            badge: widget.networkChaosSummary.isNotEmpty ? 'Bật' : null,
            badgeColor: const Color(0xFFFF9F0A),
            onTap: () => _runMoreAction(widget.onOpenNetworkChaos!),
          ),
        if (widget.onCycleTextScale != null)
          _IosGlassMenuRow(
            icon: CupertinoIcons.textformat_size,
            color: const Color(0xFF5E5CE6),
            title: 'Cỡ chữ UI (Test tràn chữ)',
            subtitle: widget.textScaleOverride == null
                ? 'Đang 1.0x — chạm để tăng lên 1.25x'
                : 'Đang phóng ${widget.textScaleOverride}x — chạm để đổi',
            badge: widget.textScaleOverride == null
                ? null
                : '${widget.textScaleOverride}x',
            badgeColor: const Color(0xFF5E5CE6),
            onTap: widget.onCycleTextScale!,
          ),
        if (widget.onOpenCustomInspector != null)
          ...widget.customInspectors.map((AutoTestCustomInspector insp) {
            final int count = insp.badgeCountProvider?.call() ?? 0;
            return _IosGlassMenuRow(
              icon: insp.icon ?? CupertinoIcons.wrench_fill,
              color: const Color(0xFF32ADE6),
              title: insp.title,
              subtitle: insp.subtitle,
              badge: count > 0 ? '$count' : null,
              badgeColor: const Color(0xFF32ADE6),
              onTap: () => _runMoreAction(
                () => widget.onOpenCustomInspector!(insp),
              ),
            );
          }),
        _IosGlassMenuRow(
          icon: CupertinoIcons.viewfinder,
          color: const Color(0xFF64D2FF),
          title: 'Soi mã màn hình (Key)',
          subtitle: 'Xem nút nào đã gắn mã tự động',
          onTap: () => _runMoreAction(widget.onScanScreen),
        ),
        _IosGlassMenuRow(
          icon: CupertinoIcons.slider_horizontal_3,
          color: Colors.white.withValues(alpha: 0.85),
          title: 'Cài đặt & Kết nối',
          subtitle: 'Discord, kho Git & tài khoản test',
          onTap: () => _runMoreAction(widget.onOpenSettings),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);
    final double maxHeight =
        (screen.height - pad.top - pad.bottom - 24).clamp(220.0, 520.0);
    final double baseWidth = _showMore
        ? 272.0
        : (widget.vertical ? 228.0 : 252.0);
    final double panelWidth = baseWidth.clamp(200.0, screen.width - 24);

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: panelWidth,
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: AutoTestColors.darkGlass.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: widget.recording
                  ? AutoTestColors.darkDanger.withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.22),
              width: 1.0,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.34),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (_showMore)
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(34, 34),
                          onPressed: () => setState(() => _showMore = false),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.chevron_left,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: widget.recording
                                ? const Color(0xFFFF453A)
                                : const Color(0xFF30D158),
                            shape: BoxShape.circle,
                          ),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _showMore
                              ? 'Lựa chọn khác'
                              : (widget.recording
                                  ? 'Đang ghi (${widget.steps} bước)'
                                  : 'AutoTest'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(34, 34),
                        onPressed: widget.onCollapse,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            widget.dockedOnRight
                                ? CupertinoIcons.chevron_right
                                : CupertinoIcons.chevron_left,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_showMore)
                    Flexible(
                      child: SingleChildScrollView(
                        child: _buildMoreMenuList(),
                      ),
                    )
                  else
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.38,
                      children: _buildPrimaryTiles(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
