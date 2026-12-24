import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Default-enabled toggle, feedback banner, and Test/Save action buttons.
class ChannelEditorFooter extends StatelessWidget {
  const ChannelEditorFooter({
    super.key,
    required this.accent,
    required this.enabledByDefault,
    required this.pinging,
    required this.feedback,
    required this.feedbackOk,
    required this.onToggleDefault,
    required this.onTestConnection,
    required this.onSave,
  });

  final Color accent;
  final bool enabledByDefault;
  final bool pinging;
  final String feedback;
  final bool feedbackOk;
  final ValueChanged<bool> onToggleDefault;
  final VoidCallback onTestConnection;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AutoTestColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AutoTestColors.border),
          ),
          child: Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tự động chọn kênh này khi gửi báo cáo',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              CupertinoSwitch(
                value: enabledByDefault,
                activeTrackColor: AutoTestColors.success,
                onChanged: onToggleDefault,
              ),
            ],
          ),
        ),
        if (feedback.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          AutoTestStatusBanner(message: feedback, isSuccess: feedbackOk),
        ],
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.ink,
                    side: const BorderSide(color: AutoTestColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: pinging ? null : onTestConnection,
                  icon: pinging
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded, size: 18),
                  label: Text(pinging ? 'Đang thử...' : 'Gửi thử'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onSave,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'Lưu & Kết nối',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
