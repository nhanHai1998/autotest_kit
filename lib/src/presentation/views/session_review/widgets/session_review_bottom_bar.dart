import 'package:flutter/material.dart';

import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Bottom action bar for `SessionReviewPage` handling save-local, send-remote,
/// retry-on-failure, and done states.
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
        return SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AutoTestColors.success,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onClose,
            icon: const Icon(Icons.check_rounded),
            label: const Text(
              'Hoàn tất & quay lại ứng dụng',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        );
      }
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
                onPressed: onClose,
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
                onPressed: submitting ? null : onSendRemote,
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

    return Row(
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
              onPressed: submitting ? null : onSaveLocal,
              icon: const Icon(Icons.save_alt_rounded, size: 18),
              label: const Text('Chỉ lưu máy'),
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
                backgroundColor: selectedChannelCount == 0
                    ? AutoTestColors.warning
                    : (isBaseline
                        ? AutoTestColors.success
                        : AutoTestColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: submitting ? null : onSendRemote,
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
                      selectedChannelCount == 0
                          ? Icons.add_link_rounded
                          : Icons.send_rounded,
                      size: 18,
                    ),
              label: Text(
                !hasAnyChannels
                    ? 'Gắn Webhook để gửi'
                    : selectedChannelCount == 0
                        ? 'Chọn Dev / Kênh để gửi'
                        : (isBaseline
                            ? 'Gửi & Chốt Bản Chuẩn'
                            : 'Gửi hành trình ($selectedChannelCount kênh)'),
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
