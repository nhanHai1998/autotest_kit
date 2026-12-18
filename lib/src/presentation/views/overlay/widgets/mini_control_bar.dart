import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// iOS Dynamic-Island / Frosted Glass capsule floating toolbar.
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
  });

  final bool recording;
  final int steps;
  final int apiErrs;
  final int dataErrs;
  final int savedCaseCount;
  final int failedCaseCount;
  final bool assertPinMode;
  final VoidCallback onCollapse;
  final VoidCallback onToggleRecord;
  final VoidCallback onOpenSavedCases;
  final VoidCallback onReportBug;
  final VoidCallback onOpenApiLog;
  final VoidCallback onToggleAssertPin;
  final VoidCallback onScanScreen;
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: AutoTestColors.darkGlass.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: recording
                  ? AutoTestColors.danger.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.16),
              width: 0.9,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _IosCapsuleButton(
                    icon: recording
                        ? CupertinoIcons.stop_circle_fill
                        : CupertinoIcons.smallcircle_fill_circle,
                    label: recording ? 'Dừng ($steps)' : 'Ghi',
                    color: recording
                        ? const Color(0xFFFF453A)
                        : const Color(0xFF30D158),
                    highlighted: recording,
                    onTap: onToggleRecord,
                  ),
                  if (!recording)
                    _IosCapsuleButton(
                      icon: CupertinoIcons.play_circle_fill,
                      label: failedCaseCount > 0
                          ? 'Chạy ($failedCaseCount lỗi)'
                          : (savedCaseCount > 0
                              ? 'Chạy ($savedCaseCount)'
                              : 'Chạy lại'),
                      color: failedCaseCount > 0
                          ? const Color(0xFFFFD60A)
                          : const Color(0xFF30D158),
                      highlighted: failedCaseCount > 0,
                      onTap: onOpenSavedCases,
                    ),
                  _IosCapsuleButton(
                    icon: CupertinoIcons.ant_fill,
                    label: 'Báo lỗi',
                    color: const Color(0xFFFF9F0A),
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
                    onTap: onOpenApiLog,
                  ),
                  _IosCapsuleButton(
                    icon: CupertinoIcons.viewfinder,
                    label: 'Soi Key',
                    color: const Color(0xFF64D2FF),
                    onTap: onScanScreen,
                  ),
                  if (recording) ...<Widget>[
                    Container(
                      width: 0.8,
                      height: 24,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    _IosCapsuleButton(
                      icon: CupertinoIcons.checkmark_shield_fill,
                      label: 'Kiểm tra',
                      color: assertPinMode
                          ? const Color(0xFFFFD60A)
                          : Colors.white.withValues(alpha: 0.85),
                      highlighted: assertPinMode,
                      onTap: onToggleAssertPin,
                    ),
                    _IosCapsuleButton(
                      icon: CupertinoIcons.arrow_uturn_left,
                      label: 'Undo',
                      color: Colors.white.withValues(alpha: 0.82),
                      onTap: onUndo,
                    ),
                  ],
                  Container(
                    width: 0.8,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  _IosCapsuleButton(
                    icon: CupertinoIcons.slider_horizontal_3,
                    label: 'Kết nối',
                    color: Colors.white.withValues(alpha: 0.85),
                    onTap: onOpenSettings,
                  ),
                  const SizedBox(width: 2),
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: onCollapse,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.chevron_right,
                        color: Colors.white70,
                        size: 16,
                      ),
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

class _IosCapsuleButton extends StatelessWidget {
  const _IosCapsuleButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: highlighted
              ? color.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: color, size: 19),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
