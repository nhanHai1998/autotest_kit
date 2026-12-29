import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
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

/// iOS modal dialog allowing QA to rename a test case and update its TC code,
/// module group, and expected result right inside Case Studio.
Future<EditCaseMetaResult?> showEditCaseMetaDialog({
  required BuildContext context,
  required SavedTestCaseModel sourceCase,
}) {
  return showAutoTestDialog<EditCaseMetaResult>(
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
    return AutoTestDialog(
      title: 'Sửa thông tin Test Case',
      subtitle: 'Tự đồng bộ thông báo & file YAML sau khi lưu',
      icon: CupertinoIcons.pencil_ellipsis_rectangle,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _codeCtrl,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            decoration: autoTestInputDecoration(
              label: 'Mã Test Case',
              hint: 'VD: EPM-5475, TC_SALES_015',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            style: const TextStyle(fontSize: 13.5),
            decoration: autoTestInputDecoration(
              label: 'Tên Test Case *',
              hint: 'Nhập tên dễ hiểu cho case',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _groupCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Nhóm / Module',
              hint: 'VD: sales, order, payment',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _expectedCtrl,
            maxLines: 2,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Kết quả mong đợi',
              hint: 'Mô tả ngắn kết quả kỳ vọng',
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
          label: 'Áp dụng',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: _submit,
        ),
      ],
    );
  }
}
