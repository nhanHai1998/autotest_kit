import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Prompts QA for an optional custom note/message to prepend above the
/// `autotestkit://casez/...` share code so teammates know what case is being
/// shared when pasted in Zalo / Discord.
Future<String?> showShareCaseDialog({
  required BuildContext context,
  required SavedTestCaseModel item,
  required String shareCode,
}) {
  return showAutoTestDialog<String>(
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
    return AutoTestDialog(
      title: 'Chia sẻ Test Case',
      subtitle: '$codeTag${widget.item.title} · ${widget.item.actionableStepCount} bước',
      icon: CupertinoIcons.share,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Ghi chú gửi kèm (tuỳ chọn)',
              hint: 'VD: Chạy lại giúp mình case này...',
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Người nhận chỉ cần copy cả tin nhắn dán vào "Nhập" — app tự tách mã để nạp case.',
            style: TextStyle(
              fontSize: 12,
              color: AutoTestColors.inkMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AutoTestButton(
          label: 'Chỉ mã',
          variant: AutoTestButtonVariant.tonal,
          size: AutoTestButtonSize.compact,
          onPressed: () => _copy(includeHeader: false),
        ),
        AutoTestButton(
          label: 'Copy kèm tin',
          icon: CupertinoIcons.doc_on_doc,
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: () => _copy(includeHeader: true),
        ),
      ],
    );
  }
}
