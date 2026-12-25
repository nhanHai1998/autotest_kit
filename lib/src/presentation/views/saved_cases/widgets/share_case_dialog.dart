import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Prompts QA for an optional custom note/message to prepend above the
/// `autotestkit://casez/...` share code so teammates know what case is being
/// shared when pasted in Zalo / Discord.
///
/// Returns the formatted share text (ready for clipboard), or `null` if cancelled.
Future<String?> showShareCaseDialog({
  required BuildContext context,
  required SavedTestCaseModel item,
  required String shareCode,
}) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => _ShareCaseDialog(
      item: item,
      shareCode: shareCode,
    ),
  );
}

class _ShareCaseDialog extends StatefulWidget {
  const _ShareCaseDialog({
    required this.item,
    required this.shareCode,
  });

  final SavedTestCaseModel item;
  final String shareCode;

  @override
  State<_ShareCaseDialog> createState() => _ShareCaseDialogState();
}

class _ShareCaseDialogState extends State<_ShareCaseDialog> {
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _copy({required bool includeHeader}) {
    if (!includeHeader) {
      Navigator.of(context).pop(widget.shareCode);
      return;
    }
    final String codeTag = widget.item.caseCode.isNotEmpty
        ? '[${widget.item.caseCode}] '
        : '';
    final String note = _noteCtrl.text.trim();
    final StringBuffer buf = StringBuffer()
      ..writeln(
        '📋 $codeTag${widget.item.title} (${widget.item.actionableStepCount} bước)',
      );
    if (note.isNotEmpty) {
      buf.writeln('💬 $note');
    }
    buf.write(widget.shareCode);
    Navigator.of(context).pop(buf.toString());
  }

  @override
  Widget build(BuildContext context) {
    final String codeTag = widget.item.caseCode.isNotEmpty
        ? '[${widget.item.caseCode}] '
        : '';
    return AlertDialog(
      backgroundColor: AutoTestColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Copy mã chia sẻ Test Case',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AutoTestColors.ink,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '📋 $codeTag${widget.item.title} (${widget.item.actionableStepCount} bước)',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.primary,
              ),
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _noteCtrl,
              placeholder:
                  'Nội dung / ghi chú gửi kèm (tuỳ chọn, VD: Chạy lại giúp mình)...',
              maxLines: 2,
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              'Người nhận chỉ cần copy cả tin nhắn dán vào "Nhập" — app tự tách mã để nạp case.',
              style: TextStyle(fontSize: 11.5, color: AutoTestColors.inkMuted),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        TextButton(
          onPressed: () => _copy(includeHeader: false),
          child: const Text('Chỉ mã'),
        ),
        FilledButton(
          onPressed: () => _copy(includeHeader: true),
          style: FilledButton.styleFrom(backgroundColor: AutoTestColors.primary),
          child: const Text('Copy kèm nội dung'),
        ),
      ],
    );
  }
}
