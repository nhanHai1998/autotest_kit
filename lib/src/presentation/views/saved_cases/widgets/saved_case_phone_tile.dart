import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Dedicated compact 2-line iOS row for narrow phone screens (`width < 760`).
///
/// Designed for thumb ergonomics and high density: fits 6–7 cases per screen
/// while keeping 1-tap Play (`▶`), 1-tap multi-select checkbox, and a full
/// iOS action sheet (`⋯`).
class SavedCasePhoneTile extends StatelessWidget {
  const SavedCasePhoneTile({
    super.key,
    required this.item,
    required this.selected,
    required this.selectionMode,
    required this.onToggleSelect,
    required this.onRunSingle,
    required this.onInspectSteps,
    required this.onCopyShareCode,
    required this.onDelete,
    this.onDuplicate,
    this.onSendToDev,
    this.onPushToGit,
  });

  final SavedTestCaseModel item;
  final bool selected;

  /// When `true` (at least 1 case is selected), tapping anywhere on the row
  /// toggles selection; otherwise tapping opens step inspection.
  final bool selectionMode;
  final VoidCallback onToggleSelect;
  final VoidCallback onRunSingle;
  final VoidCallback onInspectSteps;
  final VoidCallback onCopyShareCode;
  final VoidCallback onDelete;
  final VoidCallback? onDuplicate;
  final VoidCallback? onSendToDev;
  final VoidCallback? onPushToGit;

  void _copyBugTicket(BuildContext context) {
    final StringBuffer buf = StringBuffer()
      ..writeln('### Phiếu lỗi QA — ${item.caseCode}')
      ..writeln('- **Tên case:** ${item.title}')
      ..writeln(
        '- **Build:** ${item.lastTestedVersion.isNotEmpty ? item.lastTestedVersion : 'N/A'}',
      )
      ..writeln('- **Màn hình:** ${item.route}')
      ..writeln(
        '- **Nhóm:** ${item.groupName.isNotEmpty ? item.groupName : 'local'}',
      )
      ..writeln(
        '- **Chi tiết lỗi:** ${item.lastNote.isNotEmpty ? item.lastNote : 'Chưa có ghi chú'}',
      );
    Clipboard.setData(ClipboardData(text: buf.toString()));
    AutoTestToast.show(context, 'Đã copy phiếu lỗi vào bộ nhớ tạm');
  }

  void _openActionSheet(BuildContext context) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        message: item.expectedResult.isNotEmpty
            ? Text('Mong đợi: ${item.expectedResult}')
            : null,
        actions: <Widget>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              onInspectSteps();
            },
            child: const Text('Xem / sửa các bước'),
          ),
          if (onSendToDev != null)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                onSendToDev!();
              },
              child: const Text('Gửi cho Dev (Discord / Git / 82-UAT)'),
            ),
          if (onDuplicate != null)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                onDuplicate!();
              },
              child: const Text('Nhân bản thành case mới'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              onCopyShareCode();
            },
            child: const Text('Copy mã chia sẻ'),
          ),
          if (item.status == SavedCaseStatus.failed)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _copyBugTicket(context);
              },
              child: const Text('Copy phiếu lỗi QA'),
            ),
          if (onPushToGit != null)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                onPushToGit!();
              },
              child: const Text('Đẩy lên Git'),
            ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              onDelete();
            },
            child: const Text('Xoá case này'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color statusColor = switch (item.status) {
      SavedCaseStatus.passed => AutoTestColors.success,
      SavedCaseStatus.failed => AutoTestColors.danger,
      SavedCaseStatus.untested => AutoTestColors.inkPlaceholder,
    };

    final List<String> meta = <String>[
      if (item.environment.isNotEmpty) '[${item.environment}]',
      if (item.caseCode.isNotEmpty) item.caseCode,
      '${item.actionableStepCount} bước',
      if (item.effectiveTesterCode.isNotEmpty) '@${item.effectiveTesterCode}',
      if (item.missingKeyStepCount > 0) '${item.missingKeyStepCount} thiếu Key',
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? AutoTestColors.primarySoft.withValues(alpha: 0.55)
            : AutoTestColors.surface,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AutoTestRadii.md),
          onTap: selectionMode ? onToggleSelect : onInspectSteps,
          onLongPress: onToggleSelect,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AutoTestRadii.md),
              border: Border.all(
                color:
                    selected ? AutoTestColors.primary : AutoTestColors.border,
                width: selected ? 1.4 : 0.6,
              ),
            ),
            child: Row(
              children: <Widget>[
                // Generous thumb hit target for multi-select checkbox
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggleSelect,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Icon(
                      selected
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      size: 20,
                      color: selected
                          ? AutoTestColors.primary
                          : AutoTestColors.inkPlaceholder,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // Line 1: Status dot + 1-line title
                      Row(
                        children: <Widget>[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AutoTestColors.ink,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      // Line 2: Compact metadata
                      Text(
                        meta.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: item.missingKeyStepCount > 0
                              ? AutoTestColors.warningDark
                              : AutoTestColors.inkMuted,
                        ),
                      ),
                      if (item.status == SavedCaseStatus.failed &&
                          item.lastNote.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          item.lastNote,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AutoTestColors.danger,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Large thumb-friendly 1-tap Play button (iOS 18 circular pill)
                AutoTestIconButton(
                  icon: CupertinoIcons.play_fill,
                  size: 40,
                  iconSize: 16,
                  color: AutoTestColors.primary,
                  backgroundColor: AutoTestColors.primarySoft,
                  tooltip: 'Chạy case này',
                  onPressed: onRunSingle,
                ),
                const SizedBox(width: 6),
                // Generous overflow menu button
                AutoTestIconButton(
                  icon: CupertinoIcons.ellipsis,
                  size: 38,
                  iconSize: 16,
                  color: AutoTestColors.inkSecondary,
                  backgroundColor: AutoTestColors.fillTertiary,
                  tooltip: 'Thêm thao tác',
                  onPressed: () => _openActionSheet(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
