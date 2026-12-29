import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Shows what pasted YAML was understood as BEFORE anything is saved, with an
/// explicit warning list for every command / option / subflow that was
/// dropped. Returns `true` when QA confirms the import.
Future<bool> showYamlImportPreviewDialog(
  BuildContext context, {
  required YamlImportPreview preview,
}) async {
  final bool? ok = await showAutoTestDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AutoTestDialog(
      title: 'Xem trước ${preview.entries.length} case YAML',
      subtitle: preview.warningCount > 0
          ? '${preview.warningCount} cảnh báo cần lưu ý trước khi nhập'
          : 'Tất cả bước đều hợp lệ, sẵn sàng nhập',
      icon: CupertinoIcons.doc_text_search,
      iconColor: preview.warningCount > 0
          ? AutoTestColors.warning
          : AutoTestColors.success,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (preview.unparsedBlocks > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AutoTestStatusBanner(
                message:
                    '${preview.unparsedBlocks} khối không có bước nào chạy được, đã bỏ qua.',
                isSuccess: false,
              ),
            ),
          for (final YamlImportEntry e in preview.entries) _EntryTile(entry: e),
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        AutoTestButton(
          label: preview.warningCount > 0 ? 'Vẫn nhập' : 'Nhập ngay',
          color: preview.warningCount > 0
              ? AutoTestColors.warning
              : AutoTestColors.primary,
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final YamlImportEntry entry;

  @override
  Widget build(BuildContext context) {
    final List<String> warnings = entry.report.describe();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: warnings.isEmpty
            ? AutoTestColors.successSoft
            : AutoTestColors.warningSoft,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${entry.caseModel.caseCode} · ${entry.caseModel.title}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${entry.caseModel.actionableStepCount} bước · nhóm ${entry.caseModel.groupName} · route ${entry.caseModel.route}',
            style: const TextStyle(
              fontSize: 11.5,
              color: AutoTestColors.inkMuted,
            ),
          ),
          for (final String w in warnings)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '• $w',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AutoTestColors.warningDark,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
