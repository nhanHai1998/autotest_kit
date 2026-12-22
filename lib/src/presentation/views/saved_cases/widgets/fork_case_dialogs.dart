import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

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
  return showDialog<ForkCaseMetaResult>(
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
    return AlertDialog(
      backgroundColor: AutoTestColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        _asTemplate
            ? 'Lưu Mẫu dùng chung (${widget.stepCount} bước)'
            : 'Lưu thành Case mới (${widget.stepCount} bước)',
        style: const TextStyle(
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
              'Case gốc sẽ được giữ nguyên 100%, không bị ghi đè.',
              style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
            ),
            const SizedBox(height: 12),
            CupertinoTextField(
              controller: _titleCtrl,
              placeholder: 'Tên test case mới *',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _codeCtrl,
              placeholder: 'Mã test case (VD: BH01_002)',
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
            const SizedBox(height: 10),
            if (!_asTemplate) ...<Widget>[
              CupertinoTextField(
                controller: _groupCtrl,
                placeholder: 'Nhóm tính năng (VD: sales_core/baseline)',
                padding: const EdgeInsets.all(10),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
            ],
            Row(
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
          style: FilledButton.styleFrom(
            backgroundColor:
                _asTemplate ? AutoTestColors.violet : AutoTestColors.primary,
          ),
          child: Text(_asTemplate ? 'Lưu Mẫu' : 'Tạo Case mới'),
        ),
      ],
    );
  }
}

/// Bottom sheet allowing QA to pick any other saved case or reusable template
/// and select a step slice (`fromStep..toStep`) to splice/append into the
/// current Case Studio draft.
Future<List<RecordedStepModel>?> showAppendFromCaseSheet({
  required BuildContext context,
  required List<SavedTestCaseModel> availableCases,
  required String excludeCaseId,
}) {
  return showModalBottomSheet<List<RecordedStepModel>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AppendFromCaseSheet(
      availableCases: availableCases,
      excludeCaseId: excludeCaseId,
    ),
  );
}

class _AppendFromCaseSheet extends StatefulWidget {
  const _AppendFromCaseSheet({
    required this.availableCases,
    required this.excludeCaseId,
  });

  final List<SavedTestCaseModel> availableCases;
  final String excludeCaseId;

  @override
  State<_AppendFromCaseSheet> createState() => _AppendFromCaseSheetState();
}

class _AppendFromCaseSheetState extends State<_AppendFromCaseSheet> {
  String _query = '';
  SavedTestCaseModel? _picked;
  int _fromIdx = 1;
  int _toIdx = 1;

  List<SavedTestCaseModel> get _candidates {
    final String q = _query.trim().toLowerCase();
    final List<SavedTestCaseModel> filtered = widget.availableCases
        .where((SavedTestCaseModel c) => c.steps.isNotEmpty)
        .where((SavedTestCaseModel c) {
          if (q.isEmpty) return true;
          return c.title.toLowerCase().contains(q) ||
              c.caseCode.toLowerCase().contains(q) ||
              c.groupName.toLowerCase().contains(q);
        })
        .toList();
    // Pin Templates (`Mẫu dùng chung`) to the top so QA finds them immediately.
    filtered.sort((SavedTestCaseModel a, SavedTestCaseModel b) {
      final bool aTpl = a.groupName == kAutoTestTemplateGroup;
      final bool bTpl = b.groupName == kAutoTestTemplateGroup;
      if (aTpl != bTpl) return aTpl ? -1 : 1;
      if (a.id == widget.excludeCaseId) return 1;
      if (b.id == widget.excludeCaseId) return -1;
      return a.title.compareTo(b.title);
    });
    return filtered;
  }

  void _selectCase(SavedTestCaseModel c) {
    setState(() {
      _picked = c;
      _fromIdx = 1;
      _toIdx = c.steps.length;
    });
  }

  void _confirmSlice() {
    final SavedTestCaseModel? c = _picked;
    if (c == null || c.steps.isEmpty) return;
    final int start = (_fromIdx - 1).clamp(0, c.steps.length - 1);
    final int end = _toIdx.clamp(start + 1, c.steps.length);
    Navigator.of(context).pop(c.steps.sublist(start, end));
  }

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? picked = _picked;
    final List<SavedTestCaseModel> candidates = _candidates;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: const BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AutoTestColors.divider,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    picked == null
                        ? 'Ghép bước từ Case / Mẫu khác'
                        : 'Chọn đoạn bước từ "${picked.title}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () {
                    if (picked != null) {
                      setState(() => _picked = null);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                  child: Text(
                    picked != null ? 'Chọn lại' : 'Đóng',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (picked == null) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: CupertinoSearchTextField(
                placeholder: 'Tìm tên case, mã TC hoặc Mẫu dùng chung...',
                onChanged: (String v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: candidates.isEmpty
                  ? const Center(
                      child: Text(
                        'Không có case hoặc mẫu phù hợp.',
                        style: TextStyle(color: AutoTestColors.inkMuted),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: candidates.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, int i) {
                        final SavedTestCaseModel c = candidates[i];
                        final bool isTpl =
                            c.groupName == kAutoTestTemplateGroup;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _selectCase(c),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AutoTestColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isTpl
                                    ? AutoTestColors.violet
                                        .withValues(alpha: 0.45)
                                    : AutoTestColors.border,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  isTpl
                                      ? CupertinoIcons.square_stack_3d_up_fill
                                      : CupertinoIcons.doc_text,
                                  size: 18,
                                  color: isTpl
                                      ? AutoTestColors.violet
                                      : AutoTestColors.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        c.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AutoTestColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${c.caseCode} · ${c.steps.length} bước${c.groupName.isNotEmpty ? ' · ${c.groupName}' : ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AutoTestColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 16,
                                  color: AutoTestColors.inkMuted,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ] else ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AutoTestColors.border),
                ),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Từ bước #$_fromIdx → #$_toIdx (${_toIdx - _fromIdx + 1} bước)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 26),
                          onPressed: () => setState(() {
                            _fromIdx = 1;
                            _toIdx = picked.steps.length;
                          }),
                          child: const Text(
                            'Lấy hết',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    if (picked.steps.length > 1)
                      RangeSlider(
                        values: RangeValues(
                          _fromIdx.toDouble(),
                          _toIdx.toDouble(),
                        ),
                        min: 1,
                        max: picked.steps.length.toDouble(),
                        divisions: picked.steps.length - 1,
                        activeColor: AutoTestColors.primary,
                        labels: RangeLabels('#$_fromIdx', '#$_toIdx'),
                        onChanged: (RangeValues v) {
                          setState(() {
                            _fromIdx = v.start.round();
                            _toIdx = v.end.round();
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                itemCount: (_toIdx - _fromIdx + 1).clamp(0, picked.steps.length),
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, int i) {
                  final RecordedStepModel s = picked.steps[_fromIdx - 1 + i];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: Text(
                      '${s.stepIndex}. ${s.humanAction}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _confirmSlice,
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(CupertinoIcons.add_circled, size: 18),
                    label: Text(
                      'Ghép ${_toIdx - _fromIdx + 1} bước vào bản nháp',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
