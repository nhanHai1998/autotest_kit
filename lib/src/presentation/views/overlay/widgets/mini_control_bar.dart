import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

part 'mini_control_bar_button.dart';

/// Compact Control-Center style frosted-glass Grid toolbar (`GridView`).
///
/// Renders as a neat **2×4 grid** on narrow mobile screens (`vertical: true`)
/// and a **4×2 grid** on tablets / wide screens so it never stretches into a
/// long horizontal bar or tall vertical strip.
class MiniControlBar extends StatelessWidget {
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
  final VoidCallback onScanScreen;
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;
  final bool vertical;
  final bool dockedOnRight;

  List<Widget> _buildGridTiles() {
    return <Widget>[
      _IosCapsuleButton(
        icon: recording
            ? CupertinoIcons.stop_circle_fill
            : CupertinoIcons.smallcircle_fill_circle,
        label: recording
            ? (pendingSuffixCount > 0
                ? 'Dừng ($steps+$pendingSuffixCount)'
                : 'Dừng ($steps)')
            : 'Ghi',
        color: recording ? const Color(0xFFFF453A) : const Color(0xFF30D158),
        highlighted: recording,
        compact: true,
        onTap: onToggleRecord,
      ),
      if (recording)
        _IosCapsuleButton(
          icon: CupertinoIcons.arrow_uturn_left,
          label: 'Undo',
          color: Colors.white.withValues(alpha: 0.88),
          compact: true,
          onTap: onUndo,
        )
      else
        _IosCapsuleButton(
          icon: CupertinoIcons.play_circle_fill,
          label: failedCaseCount > 0
              ? 'Chạy ($failedCaseCount)'
              : (savedCaseCount > 0 ? 'Chạy ($savedCaseCount)' : 'Chạy lại'),
          color: failedCaseCount > 0
              ? const Color(0xFFFFD60A)
              : const Color(0xFF30D158),
          highlighted: failedCaseCount > 0,
          compact: true,
          onTap: onOpenSavedCases,
        ),
      _IosCapsuleButton(
        icon: CupertinoIcons.checkmark_shield_fill,
        label: 'Kiểm tra',
        color: assertPinMode
            ? const Color(0xFFFFD60A)
            : const Color(0xFF30D158),
        highlighted: assertPinMode,
        compact: true,
        onTap: onToggleAssertPin,
      ),
      if (onOpenCondition != null)
        _IosCapsuleButton(
          icon: CupertinoIcons.arrow_branch,
          label: hasActiveCondition ? 'NẾU (Bật)' : 'Điều kiện',
          color: hasActiveCondition
              ? const Color(0xFF64D2FF)
              : const Color(0xFFBF5AF2),
          highlighted: hasActiveCondition,
          compact: true,
          onTap: onOpenCondition!,
        ),
      _IosCapsuleButton(
        icon: CupertinoIcons.ant_fill,
        label: 'Báo lỗi',
        color: const Color(0xFFFF9F0A),
        compact: true,
        onTap: onReportBug,
      ),
      _IosCapsuleButton(
        icon: CupertinoIcons.arrow_up_arrow_down_circle_fill,
        label: dataErrs > 0
            ? 'DATA!$dataErrs'
            : (apiErrs > 0 ? 'API!$apiErrs' : 'API'),
        color: dataErrs > 0
            ? const Color(0xFFBF5AF2)
            : (apiErrs > 0
                ? const Color(0xFFFF453A)
                : const Color(0xFF0A84FF)),
        highlighted: dataErrs > 0 || apiErrs > 0,
        compact: true,
        onTap: onOpenApiLog,
      ),
      _IosCapsuleButton(
        icon: CupertinoIcons.viewfinder,
        label: 'Soi Key',
        color: const Color(0xFF64D2FF),
        compact: true,
        onTap: onScanScreen,
      ),
      _IosCapsuleButton(
        icon: CupertinoIcons.slider_horizontal_3,
        label: 'Kết nối',
        color: Colors.white.withValues(alpha: 0.85),
        compact: true,
        onTap: onOpenSettings,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);
    final double maxHeight =
        (screen.height - pad.top - pad.bottom - 24).clamp(180.0, 520.0);
    final int cols = vertical ? 2 : 4;
    final double panelWidth =
        (vertical ? 168.0 : 320.0).clamp(150.0, screen.width - 24);
    final List<Widget> tiles = _buildGridTiles();

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: panelWidth,
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: AutoTestColors.darkGlass.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: recording
                  ? AutoTestColors.danger.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.16),
              width: 0.9,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        recording
                            ? CupertinoIcons.recordingtape
                            : CupertinoIcons.sparkles,
                        size: 13,
                        color: recording
                            ? const Color(0xFFFF453A)
                            : const Color(0xFF64D2FF),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          recording ? 'Đang ghi ($steps)' : 'AutoTest',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: onCollapse,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            dockedOnRight
                                ? CupertinoIcons.chevron_right
                                : CupertinoIcons.chevron_left,
                            color: Colors.white70,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: GridView.count(
                      crossAxisCount: cols,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 1.25,
                      children: tiles,
                    ),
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
