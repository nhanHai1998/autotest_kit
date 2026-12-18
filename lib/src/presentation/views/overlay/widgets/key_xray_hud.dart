import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'key_xray_overlay.dart';

/// Draggable & collapsible iOS frosted glass HUD for `KeyXrayOverlay`.
///
/// NOTE: Never uses `Tooltip` because this widget mounts above the host
/// `Navigator`'s `Overlay`.
class KeyXrayHud extends StatelessWidget {
  const KeyXrayHud({
    super.key,
    required this.route,
    required this.isRecording,
    required this.compact,
    required this.totalCount,
    required this.keyedCount,
    required this.missingCount,
    required this.filter,
    required this.showListSheet,
    required this.onPanUpdate,
    required this.onToggleCompact,
    required this.onReportMissing,
    required this.onToggleList,
    required this.onRescan,
    required this.onClose,
    required this.onFilterChanged,
    this.baselineDiff,
    this.onSaveBaseline,
    this.onOpenBaselineDiff,
  });

  final String route;
  final bool isRecording;
  final bool compact;
  final int totalCount;
  final int keyedCount;
  final int missingCount;
  final KeyXrayFilter filter;
  final bool showListSheet;
  final GestureDragUpdateCallback onPanUpdate;
  final VoidCallback onToggleCompact;
  final VoidCallback onReportMissing;
  final VoidCallback onToggleList;
  final VoidCallback onRescan;
  final VoidCallback onClose;
  final ValueChanged<KeyXrayFilter> onFilterChanged;
  final ScreenMapDiffModel? baselineDiff;
  final VoidCallback? onSaveBaseline;
  final VoidCallback? onOpenBaselineDiff;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanUpdate: onPanUpdate,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 99 : 18),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 7)
                : const EdgeInsets.fromLTRB(12, 6, 12, 10),
            decoration: BoxDecoration(
              color: AutoTestColors.darkGlass.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(compact ? 99 : 18),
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
            child: compact ? _buildCompact() : _buildExpanded(),
          ),
        ),
      ),
    );
  }

  Widget _buildCompact() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(CupertinoIcons.move, color: Colors.white54, size: 14),
        const SizedBox(width: 6),
        _HudCountPill(color: AutoTestColors.success, text: '$keyedCount có'),
        const SizedBox(width: 4),
        _HudCountPill(color: AutoTestColors.danger, text: '$missingCount thiếu'),
        if (missingCount > 0) ...<Widget>[
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onReportMissing,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AutoTestColors.danger,
                borderRadius: BorderRadius.circular(99),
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
          semanticLabel: 'Mở rộng bảng Soi Key',
          onTap: onToggleCompact,
        ),
        const SizedBox(width: 4),
        _HudIconAction(
          icon: CupertinoIcons.xmark,
          semanticLabel: 'Đóng Soi Key',
          color: const Color(0xFFFF453A),
          onTap: onClose,
        ),
      ],
    );
  }

  Widget _buildExpanded() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 36,
          height: 3.5,
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.32),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      const Text(
                        'Soi Key UI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      _HudCountPill(
                        color: AutoTestColors.success,
                        text: '$keyedCount có Key',
                      ),
                      _HudCountPill(
                        color: AutoTestColors.danger,
                        text: '$missingCount thiếu',
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isRecording
                        ? '$route · Giữ kéo bảng này đi chỗ khác nếu bị che'
                        : '$route · Kéo bảng này đi bất kỳ đâu · Chạm ô để xem Key',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (missingCount > 0) ...<Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: onReportMissing,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AutoTestColors.danger,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        CupertinoIcons.paperplane_fill,
                        size: 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Gửi Dev ($missingCount)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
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
              semanticLabel: 'Danh sách Key',
              active: showListSheet,
              onTap: onToggleList,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.refresh,
              semanticLabel: 'Quét lại',
              onTap: onRescan,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.chevron_up,
              semanticLabel: 'Thu gọn bảng',
              onTap: onToggleCompact,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Đóng Soi Key',
              color: const Color(0xFFFF453A),
              onTap: onClose,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<KeyXrayFilter>(
            groupValue: filter,
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            thumbColor: const Color(0xFF3A3A3C),
            onValueChanged: (KeyXrayFilter? next) {
              if (next != null) onFilterChanged(next);
            },
            children: <KeyXrayFilter, Widget>{
              KeyXrayFilter.all: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  'Tất cả ($totalCount)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              KeyXrayFilter.missing: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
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
                padding: const EdgeInsets.symmetric(vertical: 5),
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
        if (baselineDiff != null) ...<Widget>[
          const SizedBox(height: 7),
          _BaselineStatusBar(
            diff: baselineDiff!,
            onSaveBaseline: onSaveBaseline,
            onOpenDiff: onOpenBaselineDiff,
          ),
        ],
      ],
    );
  }
}

class _BaselineStatusBar extends StatelessWidget {
  const _BaselineStatusBar({
    required this.diff,
    this.onSaveBaseline,
    this.onOpenDiff,
  });

  final ScreenMapDiffModel diff;
  final VoidCallback? onSaveBaseline;
  final VoidCallback? onOpenDiff;

  @override
  Widget build(BuildContext context) {
    final Color tint = !diff.hasBaseline
        ? const Color(0xFFFFD60A)
        : (diff.hasRegression
            ? const Color(0xFFFF453A)
            : const Color(0xFF30D158));
    final IconData icon = !diff.hasBaseline
        ? CupertinoIcons.bookmark
        : (diff.hasRegression
            ? CupertinoIcons.exclamationmark_triangle_fill
            : CupertinoIcons.checkmark_shield_fill);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.45), width: 0.7),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              diff.summaryLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tint,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (diff.hasBaseline && onOpenDiff != null) ...<Widget>[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onOpenDiff,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  'So sánh',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          if (onSaveBaseline != null) ...<Widget>[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onSaveBaseline,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AutoTestColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  diff.hasBaseline ? 'Lưu chuẩn mới' : 'Lưu Bản chuẩn',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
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
    required this.semanticLabel,
    required this.onTap,
    this.color = Colors.white,
    this.active = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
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
