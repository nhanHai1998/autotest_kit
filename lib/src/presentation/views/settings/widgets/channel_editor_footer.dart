import 'package:flutter/cupertino.dart';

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
              child: AutoTestButton(
                label: pinging ? 'Đang thử...' : 'Gửi thử',
                icon: CupertinoIcons.antenna_radiowaves_left_right,
                variant: AutoTestButtonVariant.secondary,
                size: AutoTestButtonSize.large,
                loading: pinging,
                expanded: true,
                onPressed: pinging ? null : onTestConnection,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AutoTestButton(
                label: 'Lưu & Kết nối',
                icon: CupertinoIcons.checkmark,
                color: accent,
                variant: AutoTestButtonVariant.primary,
                size: AutoTestButtonSize.large,
                expanded: true,
                onPressed: onSave,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
