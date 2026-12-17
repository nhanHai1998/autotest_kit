import 'package:flutter/material.dart';

import '../../../theme/autotest_theme.dart';

/// Sleek frosted dark-glass floating toolbar expanded from the edge handle.
class MiniControlBar extends StatelessWidget {
  const MiniControlBar({
    super.key,
    required this.recording,
    required this.steps,
    required this.apiErrs,
    required this.dataErrs,
    required this.assertPinMode,
    required this.onCollapse,
    required this.onToggleRecord,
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
  final bool assertPinMode;
  final VoidCallback onCollapse;
  final VoidCallback onToggleRecord;
  final VoidCallback onReportBug;
  final VoidCallback onOpenApiLog;
  final VoidCallback onToggleAssertPin;
  final VoidCallback onScanScreen;
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AutoTestColors.darkGlass.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: recording
              ? const Color(0xFFEF4444).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.14),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _BarPillButton(
                icon: recording
                    ? Icons.stop_circle_rounded
                    : Icons.fiber_manual_record_rounded,
                label: recording ? 'Dừng ($steps)' : 'Ghi',
                color: recording
                    ? const Color(0xFFF87171)
                    : const Color(0xFF4ADE80),
                highlighted: recording,
                onTap: onToggleRecord,
              ),
              _BarPillButton(
                icon: Icons.bug_report_rounded,
                label: 'Báo lỗi',
                color: const Color(0xFFFBBF24),
                onTap: onReportBug,
              ),
              _BarPillButton(
                icon: Icons.api_rounded,
                label: dataErrs > 0
                    ? 'DATA!$dataErrs'
                    : (apiErrs > 0 ? 'API!$apiErrs' : 'API'),
                color: dataErrs > 0
                    ? const Color(0xFFC4B5FD)
                    : (apiErrs > 0
                        ? const Color(0xFFF87171)
                        : const Color(0xFF60A5FA)),
                highlighted: dataErrs > 0 || apiErrs > 0,
                onTap: onOpenApiLog,
              ),
              if (recording) ...<Widget>[
                Container(
                  width: 1,
                  height: 26,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                _BarPillButton(
                  icon: Icons.push_pin_rounded,
                  label: 'Assert',
                  color: assertPinMode
                      ? const Color(0xFFFBBF24)
                      : Colors.white70,
                  highlighted: assertPinMode,
                  onTap: onToggleAssertPin,
                ),
                _BarPillButton(
                  icon: Icons.grid_view_rounded,
                  label: 'Quét màn',
                  color: const Color(0xFF38BDF8),
                  onTap: onScanScreen,
                ),
                _BarPillButton(
                  icon: Icons.undo_rounded,
                  label: 'Undo',
                  color: Colors.white70,
                  onTap: onUndo,
                ),
              ],
              Container(
                width: 1,
                height: 26,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: Colors.white.withValues(alpha: 0.12),
              ),
              _BarPillButton(
                icon: Icons.tune_rounded,
                label: 'Kết nối',
                color: Colors.white70,
                onTap: onOpenSettings,
              ),
              const SizedBox(width: 2),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onCollapse,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white70,
                    size: 18,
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

class _BarPillButton extends StatelessWidget {
  const _BarPillButton({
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
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: highlighted
              ? color.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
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
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
