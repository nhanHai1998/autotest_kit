part of 'saved_case_card.dart';

class _SavedCaseMetaBadges extends StatelessWidget {
  const _SavedCaseMetaBadges({required this.item});

  final SavedTestCaseModel item;

  @override
  Widget build(BuildContext context) {
    final List<String> metaParts = <String>[
      if (item.environment.isNotEmpty) '[${item.environment}]',
      if (item.caseCode.isNotEmpty) item.caseCode,
      '${item.actionableStepCount} bước',
      if (item.businessType.isNotEmpty) item.businessType,
      if (item.effectiveTesterCode.isNotEmpty) '@${item.effectiveTesterCode}',
    ];

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          metaParts.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            color: AutoTestColors.inkMuted,
          ),
        ),
        if (item.isNewRegression)
          const AutoTestBadge(
            label: 'Lỗi mới',
            color: AutoTestColors.danger,
            backgroundColor: AutoTestColors.dangerSoft,
          )
        else if (item.isNewlyFixed)
          const AutoTestBadge(
            label: 'Đã fix',
            color: AutoTestColors.success,
            backgroundColor: AutoTestColors.successSoft,
          ),
        if (item.missingKeyStepCount > 0)
          AutoTestBadge(
            label: '${item.missingKeyStepCount} thiếu Key',
            color: AutoTestColors.warningDark,
            backgroundColor: AutoTestColors.warningSoft,
          ),
        if (item.manualInputStepCount > 0)
          AutoTestBadge(
            label: '${item.manualInputStepCount} nhập tay',
            color: AutoTestColors.violet,
            backgroundColor: AutoTestColors.violetSoft,
          ),
      ],
    );
  }
}

class _SavedCaseActionRow extends StatelessWidget {
  const _SavedCaseActionRow({
    required this.item,
    required this.onRunSingle,
    required this.onInspectSteps,
    required this.onCopyShareCode,
    required this.onDelete,
    this.onDuplicate,
    this.onSendToDev,
    this.onPushToGit,
  });

  final SavedTestCaseModel item;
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

  void _openMoreSheet(BuildContext context) {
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
    return Row(
      children: <Widget>[
        _CompactActionChip(
          icon: CupertinoIcons.play_fill,
          label: 'Chạy',
          color: AutoTestColors.primary,
          backgroundColor: AutoTestColors.primarySoft,
          bold: true,
          onTap: onRunSingle,
        ),
        const SizedBox(width: 6),
        _CompactActionChip(
          icon: CupertinoIcons.list_bullet,
          label: 'Xem bước',
          color: AutoTestColors.inkSecondary,
          backgroundColor: AutoTestColors.surfaceSubtle,
          onTap: onInspectSteps,
        ),
        const Spacer(),
        AutoTestIconButton(
          icon: CupertinoIcons.ellipsis,
          size: 28,
          iconSize: 14,
          color: AutoTestColors.inkSecondary,
          backgroundColor: AutoTestColors.surfaceSubtle,
          tooltip: 'Thêm thao tác',
          onPressed: () => _openMoreSheet(context),
        ),
      ],
    );
  }
}

class _CompactActionChip extends StatelessWidget {
  const _CompactActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.onTap,
    this.bold = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      minimumSize: const Size(0, 28),
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AutoTestRadii.xs),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
