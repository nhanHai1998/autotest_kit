import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Bottom action bar for `BugAnnotatorPage` handling submit, retry on delivery
/// error, and continue/stop recording choices after successful dispatch.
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
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.ink,
                    side: const BorderSide(color: AutoTestColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => onPop(false),
                  child: const Text('Đóng'),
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
                    backgroundColor: AutoTestColors.danger,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: submitting ? null : onSubmit,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Thử gửi lại',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      if (isRecording) {
        return Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    side: const BorderSide(color: AutoTestColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => onPop(true),
                  icon: const Icon(Icons.stop_circle_outlined, size: 17),
                  label: const Text(
                    'Dừng ghi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AutoTestColors.success,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => onPop(false),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'Tiếp tục ghi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      return SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AutoTestColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => onPop(false),
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Quay lại ứng dụng'),
        ),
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
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.ink,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onEditImage,
              icon: const Icon(Icons.brush_rounded, size: 17),
              label: const Text('Sửa ảnh'),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: chosenChannels.isEmpty
                    ? AutoTestColors.warning
                    : AutoTestColors.danger,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: submitting ? null : onSubmit,
              icon: submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      chosenChannels.isEmpty
                          ? Icons.add_link_rounded
                          : Icons.send_rounded,
                      size: 18,
                    ),
              label: Text(
                submitLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
