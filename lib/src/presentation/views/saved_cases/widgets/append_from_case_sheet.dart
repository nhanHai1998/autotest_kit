import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'append_from_case_views.dart';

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
          if (picked == null)
            Expanded(
              child: _AppendCasePickerView(
                candidates: _candidates,
                onQueryChanged: (String v) => setState(() => _query = v),
                onSelectCase: _selectCase,
              ),
            )
          else
            Expanded(
              child: _AppendStepSliceView(
                picked: picked,
                fromIdx: _fromIdx,
                toIdx: _toIdx,
                onSelectAll: () => setState(() {
                  _fromIdx = 1;
                  _toIdx = picked.steps.length;
                }),
                onRangeChanged: (RangeValues v) => setState(() {
                  _fromIdx = v.start.round();
                  _toIdx = v.end.round();
                }),
                onConfirm: _confirmSlice,
              ),
            ),
        ],
      ),
    );
  }
}
