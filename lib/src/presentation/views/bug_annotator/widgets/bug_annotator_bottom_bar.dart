import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// iOS bottom action bar for `BugAnnotatorPage` handling submit, retry on
/// delivery error, and continue/stop recording choices after dispatch.
class BugAnnotatorBottomBar extends StatelessWidget {
  const BugAnnotatorBottomBar({
    super.key,
    required this.results,
    required this.submitting,
    required this.isRecording,
    required this.hasCapturedImage,
    required this.allChannelsCount,
    required this.chosenChannels,
    required this.onEditImage,
    required this.onSubmit,
    required this.onPop,
  });

  final List<AutoTestReportResult> results;
  final bool submitting;
  final bool isRecording;
  final bool hasCapturedImage;
  final int allChannelsCount;
  final List<ReportChannelModel> chosenChannels;
  final VoidCallback onEditImage;
  final VoidCallback onSubmit;
  final ValueChanged<bool> onPop;

  @override
  Widget build(BuildContext context) {
    final bool hasFailure = results.any((AutoTestReportResult r) => !r.success);

    if (results.isNotEmpty) {
      if (hasFailure) {
        return Row(
          children: <Widget>[
            Expanded(
              child: AutoTestButton(
                label: 'Đóng',
                variant: AutoTestButtonVariant.secondary,
                size: AutoTestButtonSize.large,
                expanded: true,
                onPressed: () => onPop(false),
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
                onPressed: submitting ? null : onSubmit,
              ),
            ),
          ],
        );
      }
      if (isRecording) {
        return Row(
          children: <Widget>[
            Expanded(
              child: AutoTestButton(
                label: 'Dừng ghi',
                icon: CupertinoIcons.stop_circle,
                variant: AutoTestButtonVariant.secondary,
                size: AutoTestButtonSize.large,
                expanded: true,
                onPressed: () => onPop(true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: AutoTestButton(
                label: 'Tiếp tục ghi',
                icon: CupertinoIcons.play_fill,
                color: AutoTestColors.success,
                variant: AutoTestButtonVariant.primary,
                size: AutoTestButtonSize.large,
                expanded: true,
                onPressed: () => onPop(false),
              ),
            ),
          ],
        );
      }
      return AutoTestButton(
        label: 'Quay lại ứng dụng',
        icon: CupertinoIcons.chevron_back,
        variant: AutoTestButtonVariant.primary,
        size: AutoTestButtonSize.large,
        expanded: true,
        onPressed: () => onPop(false),
      );
    }

    final String submitLabel = submitting
        ? 'Đang gửi báo cáo...'
        : allChannelsCount == 0
            ? 'Chưa gắn Webhook · Bấm để gắn'
            : chosenChannels.isEmpty
                ? 'Chọn Dev / Kênh để gửi'
                : chosenChannels.length == 1
                    ? 'Gửi tới ${chosenChannels.first.name}'
                    : 'Gửi tới ${chosenChannels.length} kênh';

    return Row(
      children: <Widget>[
        if (hasCapturedImage) ...<Widget>[
          AutoTestButton(
            label: 'Sửa ảnh',
            icon: CupertinoIcons.paintbrush_fill,
            variant: AutoTestButtonVariant.secondary,
            size: AutoTestButtonSize.large,
            pill: true,
            onPressed: onEditImage,
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: AutoTestButton(
            label: submitLabel,
            icon: chosenChannels.isEmpty
                ? CupertinoIcons.link
                : CupertinoIcons.paperplane_fill,
            color: chosenChannels.isEmpty
                ? AutoTestColors.warning
                : AutoTestColors.danger,
            variant: AutoTestButtonVariant.primary,
            size: AutoTestButtonSize.large,
            pill: true,
            loading: submitting,
            expanded: true,
            onPressed: submitting ? null : onSubmit,
          ),
        ),
      ],
    );
  }
}
