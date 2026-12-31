import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// iOS bottom action bar for `SessionReviewPage` handling save-local,
/// send-remote, retry-on-failure, and done states.
class SessionReviewBottomBar extends StatelessWidget {
  const SessionReviewBottomBar({
    super.key,
    required this.results,
    required this.submitting,
    required this.isBaseline,
    required this.hasAnyChannels,
    required this.selectedChannelCount,
    required this.onClose,
    required this.onSaveLocal,
    required this.onSendRemote,
  });

  final List<AutoTestReportResult> results;
  final bool submitting;
  final bool isBaseline;
  final bool hasAnyChannels;
  final int selectedChannelCount;
  final VoidCallback onClose;
  final VoidCallback onSaveLocal;
  final VoidCallback onSendRemote;

  @override
  Widget build(BuildContext context) {
    if (results.isNotEmpty) {
      final bool hasError = results.any((AutoTestReportResult r) => !r.success);
      if (!hasError) {
        return AutoTestButton(
          label: 'Hoàn tất & quay lại ứng dụng',
          icon: CupertinoIcons.checkmark_alt,
          color: AutoTestColors.success,
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.large,
          pill: true,
          expanded: true,
          onPressed: onClose,
        );
      }
      return Row(
        children: <Widget>[
          Expanded(
            child: AutoTestButton(
              label: 'Đóng',
              variant: AutoTestButtonVariant.secondary,
              size: AutoTestButtonSize.large,
              expanded: true,
              onPressed: onClose,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: AutoTestButton(
              label: 'Thử gửi lại',
              icon: CupertinoIcons.refresh,
              variant: AutoTestButtonVariant.destructive,
              size: AutoTestButtonSize.large,
              loading: submitting,
              expanded: true,
              onPressed: submitting ? null : onSendRemote,
            ),
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: AutoTestButton(
            label: 'Chỉ lưu máy',
            icon: CupertinoIcons.arrow_down_doc,
            variant: AutoTestButtonVariant.secondary,
            size: AutoTestButtonSize.large,
            pill: true,
            expanded: true,
            onPressed: submitting ? null : onSaveLocal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: AutoTestButton(
            label: !hasAnyChannels
                ? 'Gắn Webhook để gửi'
                : selectedChannelCount == 0
                    ? 'Chọn Dev / Kênh để gửi'
                    : (isBaseline
                        ? 'Gửi & Chốt Bản Chuẩn'
                        : 'Gửi hành trình ($selectedChannelCount kênh)'),
            icon: selectedChannelCount == 0
                ? CupertinoIcons.link
                : CupertinoIcons.paperplane_fill,
            color: selectedChannelCount == 0
                ? AutoTestColors.warning
                : (isBaseline
                    ? AutoTestColors.success
                    : AutoTestColors.primary),
            variant: AutoTestButtonVariant.primary,
            size: AutoTestButtonSize.large,
            pill: true,
            loading: submitting,
            expanded: true,
            onPressed: submitting ? null : onSendRemote,
          ),
        ),
      ],
    );
  }
}
