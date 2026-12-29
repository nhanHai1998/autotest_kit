import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

export 'compose_journey_sheet.dart';

/// Metadata returned when saving an edited/forked step draft as a new test case
/// or reusable step template.
class ForkCaseMetaResult {
  const ForkCaseMetaResult({
    required this.title,
    required this.caseCode,
    required this.expectedResult,
    required this.groupName,
    required this.asTemplate,
  });

  final String title;
  final String caseCode;
  final String expectedResult;
  final String groupName;
  final bool asTemplate;
}

/// Prompts QA for title, code, expected result, and template toggle when saving
/// a forked/composed test case from the Case Studio.
Future<ForkCaseMetaResult?> showForkCaseMetaDialog({
  required BuildContext context,
  required SavedTestCaseModel sourceCase,
  required int stepCount,
  bool initialAsTemplate = false,
}) {
  return showAutoTestDialog<ForkCaseMetaResult>(
    context: context,
    builder: (BuildContext ctx) => _ForkCaseMetaDialog(
      sourceCase: sourceCase,
      stepCount: stepCount,
      initialAsTemplate: initialAsTemplate,
    ),
  );
}

class _ForkCaseMetaDialog extends StatefulWidget {
  const _ForkCaseMetaDialog({
    required this.sourceCase,
    required this.stepCount,
    required this.initialAsTemplate,
  });

  final SavedTestCaseModel sourceCase;
  final int stepCount;
  final bool initialAsTemplate;

  @override
  State<_ForkCaseMetaDialog> createState() => _ForkCaseMetaDialogState();
}

class _ForkCaseMetaDialogState extends State<_ForkCaseMetaDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _expectedCtrl;
  late final TextEditingController _groupCtrl;
  late bool _asTemplate;

  @override
  void initState() {
    super.initState();
    _asTemplate = widget.initialAsTemplate;
    final DateTime now = DateTime.now();
    final String hhmm =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    _titleCtrl = TextEditingController(
      text: _asTemplate
          ? 'Mẫu: ${widget.sourceCase.title}'
          : '${widget.sourceCase.title} (Biến thể)',
    );
    _codeCtrl = TextEditingController(
      text: _asTemplate
          ? 'TPL_$hhmm'
          : (widget.sourceCase.caseCode.isNotEmpty
              ? '${widget.sourceCase.caseCode}_V$hhmm'
              : 'TC_$hhmm'),
    );
    _expectedCtrl = TextEditingController(
      text: widget.sourceCase.expectedResult,
    );
    _groupCtrl = TextEditingController(
      text: _asTemplate ? kAutoTestTemplateGroup : widget.sourceCase.groupName,
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _codeCtrl.dispose();
    _expectedCtrl.dispose();
    _groupCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final String title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    Navigator.of(context).pop(
      ForkCaseMetaResult(
        title: title,
        caseCode: _codeCtrl.text.trim(),
        expectedResult: _expectedCtrl.text.trim(),
        groupName: _asTemplate ? kAutoTestTemplateGroup : _groupCtrl.text.trim(),
        asTemplate: _asTemplate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AutoTestDialog(
      title: _asTemplate
          ? 'Lưu Mẫu dùng chung (${widget.stepCount} bước)'
          : 'Lưu thành Case mới (${widget.stepCount} bước)',
      subtitle: 'Case gốc được giữ nguyên 100%, không bị ghi đè',
      icon: _asTemplate
          ? CupertinoIcons.square_stack_3d_up_fill
          : CupertinoIcons.doc_on_doc_fill,
      iconColor: _asTemplate ? AutoTestColors.violet : AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _titleCtrl,
            style: const TextStyle(fontSize: 13.5),
            decoration: autoTestInputDecoration(
              label: 'Tên test case mới *',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _codeCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Mã test case',
              hint: 'VD: BH01_002',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _expectedCtrl,
            maxLines: 2,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Kết quả mong đợi',
            ),
          ),
          const SizedBox(height: 10),
          if (!_asTemplate) ...<Widget>[
            TextField(
              controller: _groupCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: autoTestInputDecoration(
                label: 'Nhóm tính năng',
                hint: 'VD: sales_core/baseline',
              ),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AutoTestColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AutoTestRadii.md),
            ),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Lưu vào Mẫu dùng chung',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      Text(
                        'Tái sử dụng để ghép nhanh vào các case khác',
                        style: TextStyle(
                          fontSize: 11,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _asTemplate,
                  activeTrackColor: AutoTestColors.violet,
                  onChanged: (bool v) => setState(() => _asTemplate = v),
                ),
              ],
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
          label: _asTemplate ? 'Lưu Mẫu' : 'Tạo Case mới',
          color: _asTemplate ? AutoTestColors.violet : AutoTestColors.primary,
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: _submit,
        ),
      ],
    );
  }
}
