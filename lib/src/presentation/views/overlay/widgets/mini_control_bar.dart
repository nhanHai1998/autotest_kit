import 'package:flutter/material.dart';

/// Compact floating toolbar expanded when QA pulls out the edge handle.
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
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      color: const Color(0xFF111827),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _BarButton(
              icon: recording
                  ? Icons.stop_circle_rounded
                  : Icons.fiber_manual_record_rounded,
              label: recording ? 'Dừng ($steps)' : 'Ghi',
              color: recording
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF22C55E),
              onTap: onToggleRecord,
            ),
            _BarButton(
              icon: Icons.bug_report_rounded,
              label: 'Báo lỗi',
              color: const Color(0xFFF59E0B),
              onTap: onReportBug,
            ),
            _BarButton(
              icon: Icons.api_rounded,
              label: dataErrs > 0
                  ? 'DATA!$dataErrs'
                  : (apiErrs > 0 ? 'API!$apiErrs' : 'API'),
              color: dataErrs > 0
                  ? const Color(0xFFA78BFA)
                  : (apiErrs > 0
                      ? const Color(0xFFF87171)
                      : const Color(0xFF60A5FA)),
              onTap: onOpenApiLog,
            ),
            if (recording) ...<Widget>[
              _BarButton(
                icon: Icons.push_pin_rounded,
                label: 'Assert',
                color: assertPinMode
                    ? const Color(0xFFFBBF24)
                    : Colors.white70,
                onTap: onToggleAssertPin,
              ),
              _BarButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                color: Colors.white70,
                onTap: onUndo,
              ),
            ],
            _BarButton(
              icon: Icons.settings_rounded,
              label: 'Cài đặt',
              color: Colors.white70,
              onTap: onOpenSettings,
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onCollapse,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.close_fullscreen_rounded,
                  color: Colors.white60,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
