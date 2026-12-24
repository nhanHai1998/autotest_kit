import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'key_xray_overlay.dart';

part 'key_xray_hud_components.dart';
part 'key_xray_hud_expanded.dart';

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
}
