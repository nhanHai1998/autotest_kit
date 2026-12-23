import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Shows what pasted YAML was understood as BEFORE anything is saved, with an
/// explicit warning list for every command / option / subflow that was
/// dropped. Returns `true` when QA confirms the import.
Future<bool> showYamlImportPreviewDialog(
  BuildContext context, {
  required YamlImportPreview preview,
}) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Xem trước ${preview.entries.length} case YAML',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            if (preview.unparsedBlocks > 0)
              _Banner(
                text:
                    '${preview.unparsedBlocks} khối không có bước nào chạy được, đã bỏ qua.',
              ),
            for (final YamlImportEntry e in preview.entries)
              _EntryTile(entry: e),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            preview.warningCount > 0 ? 'Vẫn nhập (có cảnh báo)' : 'Nhập',
          ),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: warnings.isEmpty
            ? AutoTestColors.successSoft
            : AutoTestColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${entry.caseModel.caseCode} · ${entry.caseModel.title}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            '${entry.caseModel.actionableStepCount} bước · nhóm ${entry.caseModel.groupName} · route ${entry.caseModel.route}',
            style: const TextStyle(
              fontSize: 11,
              color: AutoTestColors.inkMuted,
            ),
          ),
          for (final String w in warnings)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '⚠️ $w',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.dangerSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }
}
