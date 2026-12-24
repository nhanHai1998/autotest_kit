import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card for editing and saving the current tester's display name.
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
      icon: Icons.person_outline_rounded,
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
                prefixIcon: Icons.badge_outlined,
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AutoTestColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: saving ? null : () => onSave(controller.text),
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text(
              'Lưu tên',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card for exporting/importing 1-line personal or team settings config codes.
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
          'Chỉ sao lưu kết nối (Discord, Git, tài khoản test). Muốn gửi kho test case đang test dở → vào Kho Case → Sao lưu.',
      icon: Icons.sync_alt_rounded,
      iconColor: AutoTestColors.violet,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: personalCopied
                          ? AutoTestColors.success
                          : AutoTestColors.ink,
                      side: BorderSide(
                        color: personalCopied
                            ? AutoTestColors.success
                            : AutoTestColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onCopyPersonal,
                    icon: Icon(
                      personalCopied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 16,
                    ),
                    label: Text(
                      personalCopied ? 'Đã copy!' : 'Sao lưu máy',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AutoTestColors.violet,
                      side: BorderSide(
                        color: AutoTestColors.violet.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onImport,
                    icon: const Icon(
                      Icons.content_paste_go_rounded,
                      size: 16,
                    ),
                    label: const Text(
                      'Dán khôi phục',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    teamCopied ? AutoTestColors.success : AutoTestColors.primary,
                side: BorderSide(
                  color: teamCopied
                      ? AutoTestColors.success
                      : AutoTestColors.primary.withValues(alpha: 0.4),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onCopyTeam,
              icon: Icon(
                teamCopied ? Icons.check_rounded : Icons.group_add_outlined,
                size: 17,
              ),
              label: Text(
                teamCopied
                    ? 'Đã copy mã Team!'
                    : 'Copy mã chia sẻ Team (chỉ kênh Discord & Git)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog prompting the user to paste an `autotestkit://cfg/...` string.
Future<String?> showImportConfigCodeDialog({
  required BuildContext context,
  required String initialInput,
}) {
  var draft = initialInput;
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Khôi phục từ mã cấu hình',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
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
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(draft.trim()),
          child: const Text('Áp dụng'),
        ),
      ],
    ),
  );
}
