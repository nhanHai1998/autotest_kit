import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// iOS grouped card for editing and saving the current tester's display name.
class TesterNameCard extends StatelessWidget {
  const TesterNameCard({
    super.key,
    required this.controller,
    required this.saving,
    required this.onSave,
  });

  final TextEditingController controller;
  final bool saving;
  final ValueChanged<String> onSave;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Người kiểm thử',
      subtitle: 'Tự gắn tên vào mọi báo cáo lỗi & file Excel',
      icon: CupertinoIcons.person_fill,
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.done,
              onSubmitted: onSave,
              decoration: autoTestInputDecoration(
                label: 'Tên Tester / Dev',
                hint: 'VD: Nguyễn Nhân Hải (QA), Lan Tester...',
                prefixIcon: CupertinoIcons.person_crop_circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          AutoTestButton(
            label: 'Lưu tên',
            icon: CupertinoIcons.checkmark,
            variant: AutoTestButtonVariant.primary,
            loading: saving,
            onPressed: saving ? null : () => onSave(controller.text),
          ),
        ],
      ),
    );
  }
}

/// iOS grouped card for exporting/importing 1-line personal or team settings
/// config codes.
class ConfigBackupShareCard extends StatelessWidget {
  const ConfigBackupShareCard({
    super.key,
    required this.copiedKind,
    required this.onCopyPersonal,
    required this.onImport,
    required this.onCopyTeam,
  });

  final String? copiedKind;
  final VoidCallback onCopyPersonal;
  final VoidCallback onImport;
  final VoidCallback onCopyTeam;

  @override
  Widget build(BuildContext context) {
    final bool personalCopied = copiedKind == 'personal';
    final bool teamCopied = copiedKind == 'team';
    return AutoTestCard(
      title: 'Chuyển máy / Chia sẻ nhanh cho Team',
      subtitle:
          'Sao lưu kết nối (Discord, Git, tài khoản test). Muốn gửi kho test case → vào Kho Case → Sao lưu.',
      icon: CupertinoIcons.arrow_2_circlepath,
      iconColor: AutoTestColors.violet,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: AutoTestButton(
                  label: personalCopied ? 'Đã copy!' : 'Sao lưu máy',
                  icon: personalCopied
                      ? CupertinoIcons.checkmark
                      : CupertinoIcons.doc_on_doc,
                  color: personalCopied
                      ? AutoTestColors.success
                      : AutoTestColors.ink,
                  variant: personalCopied
                      ? AutoTestButtonVariant.tonal
                      : AutoTestButtonVariant.secondary,
                  expanded: true,
                  onPressed: onCopyPersonal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AutoTestButton(
                  label: 'Dán khôi phục',
                  icon: CupertinoIcons.tray_arrow_down,
                  color: AutoTestColors.violet,
                  variant: AutoTestButtonVariant.tonal,
                  expanded: true,
                  onPressed: onImport,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AutoTestButton(
            label: teamCopied
                ? 'Đã copy mã Team!'
                : 'Copy mã chia sẻ Team (Discord & Git)',
            icon: teamCopied
                ? CupertinoIcons.checkmark
                : CupertinoIcons.person_2_fill,
            color: teamCopied ? AutoTestColors.success : AutoTestColors.primary,
            variant: AutoTestButtonVariant.tonal,
            expanded: true,
            onPressed: onCopyTeam,
          ),
        ],
      ),
    );
  }
}

/// iOS modal dialog prompting the user to paste an `autotestkit://cfg/...` string.
Future<String?> showImportConfigCodeDialog({
  required BuildContext context,
  required String initialInput,
}) {
  var draft = initialInput;
  return showAutoTestDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AutoTestDialog(
      title: 'Khôi phục từ mã cấu hình',
      subtitle: 'Dán mã autotestkit://cfg/... đã sao lưu',
      icon: CupertinoIcons.tray_arrow_down_fill,
      iconColor: AutoTestColors.violet,
      content: TextFormField(
        initialValue: initialInput,
        onChanged: (String v) => draft = v,
        maxLines: 3,
        autofocus: true,
        decoration: autoTestInputDecoration(
          label: 'Mã cấu hình',
          hint: 'autotestkit://cfg/...',
        ),
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        AutoTestButton(
          label: 'Áp dụng',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(draft.trim()),
        ),
      ],
    ),
  );
}
