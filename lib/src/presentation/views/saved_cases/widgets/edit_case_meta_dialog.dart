import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Result of editing a saved test case's metadata inside Case Studio.
class EditCaseMetaResult {
  const EditCaseMetaResult({
    required this.title,
    required this.caseCode,
    required this.groupName,
    required this.expectedResult,
  });

  final String title;
  final String caseCode;
  final String groupName;
  final String expectedResult;
}

/// Dialog allowing QA to rename a test case and update its TC code, module
/// group, and expected result right inside Case Studio.
Future<EditCaseMetaResult?> showEditCaseMetaDialog({
  required BuildContext context,
  required SavedTestCaseModel sourceCase,
}) {
  return showDialog<EditCaseMetaResult>(
    context: context,
    builder: (BuildContext ctx) => _EditCaseMetaDialog(sourceCase: sourceCase),
  );
}

class _EditCaseMetaDialog extends StatefulWidget {
  const _EditCaseMetaDialog({required this.sourceCase});

  final SavedTestCaseModel sourceCase;

  @override
  State<_EditCaseMetaDialog> createState() => _EditCaseMetaDialogState();
}

class _EditCaseMetaDialogState extends State<_EditCaseMetaDialog> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _groupCtrl;
  late final TextEditingController _expectedCtrl;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: widget.sourceCase.caseCode);
    _titleCtrl = TextEditingController(text: widget.sourceCase.title);
    _groupCtrl = TextEditingController(text: widget.sourceCase.groupName);
    _expectedCtrl = TextEditingController(
      text: widget.sourceCase.expectedResult,
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _titleCtrl.dispose();
    _groupCtrl.dispose();
    _expectedCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final String title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    Navigator.of(context).pop(
      EditCaseMetaResult(
        title: title,
        caseCode: _codeCtrl.text.trim(),
        groupName: _groupCtrl.text.trim(),
        expectedResult: _expectedCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AutoTestColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Sửa thông tin Test Case',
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
            const Text(
              'Sau khi lưu, hệ thống sẽ gửi thông báo kèm file cập nhật lên Discord để Dev đồng bộ lại YAML.',
              style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
            ),
            const SizedBox(height: 12),
            CupertinoTextField(
              controller: _codeCtrl,
              placeholder: 'Mã Test Case (VD: EPM-5475, TC_SALES_015)',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _titleCtrl,
              placeholder: 'Tên Test Case *',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _groupCtrl,
              placeholder: 'Nhóm / Module (VD: sales, order, payment)',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _expectedCtrl,
              placeholder: 'Kết quả mong đợi',
              maxLines: 2,
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AutoTestColors.primary),
          child: const Text('Áp dụng'),
        ),
      ],
    );
  }
}
