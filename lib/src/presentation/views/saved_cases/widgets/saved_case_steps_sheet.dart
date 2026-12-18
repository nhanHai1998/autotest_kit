import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Interactive iOS modal sheet showing all steps of a saved case with plain
/// Vietnamese descriptions, `Có Key` / `Thiếu Key` badges, and multi-select
/// deletion with confirmation dialog.
class SavedCaseStepsSheet extends StatefulWidget {
  const SavedCaseStepsSheet({
    super.key,
    required this.initialCase,
    required this.onDeleteSteps,
  });

  final SavedTestCaseModel initialCase;
  final Future<SavedTestCaseModel> Function({
    required SavedTestCaseModel testCase,
    required Set<int> stepIndices,
  }) onDeleteSteps;

  static Future<void> show(
    BuildContext context, {
    required SavedTestCaseModel initialCase,
    required Future<SavedTestCaseModel> Function({
      required SavedTestCaseModel testCase,
      required Set<int> stepIndices,
    }) onDeleteSteps,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SavedCaseStepsSheet(
        initialCase: initialCase,
        onDeleteSteps: onDeleteSteps,
      ),
    );
  }

  @override
  State<SavedCaseStepsSheet> createState() => _SavedCaseStepsSheetState();
}

class _SavedCaseStepsSheetState extends State<SavedCaseStepsSheet> {
  late SavedTestCaseModel _item;
  final Set<int> _selected = <int>{};

  @override
  void initState() {
    super.initState();
    _item = widget.initialCase;
  }

  Future<void> _confirmAndDelete(Set<int> indices) async {
    final bool confirmed = await showConfirmDeleteStepsDialog(
      context: context,
      steps: _item.steps,
      indices: indices,
      caseTitle: _item.title,
    );
    if (!confirmed || !mounted) return;

    final SavedTestCaseModel updated = await widget.onDeleteSteps(
      testCase: _item,
      stepIndices: indices,
    );
    if (!mounted) return;
    setState(() {
      _item = updated;
      _selected.clear();
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selected.length == _item.steps.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(List<int>.generate(_item.steps.length, (int i) => i));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = _item.steps;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${steps.length} bước · ${_item.keyedStepCount} có Key · ${_item.missingKeyStepCount} thiếu Key',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Xong',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (steps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 16, 6),
              child: StepSelectionToolbar(
                totalCount: steps.length,
                selectedCount: _selected.length,
                onToggleSelectAll: _toggleSelectAll,
                onDeleteSelected: () =>
                    _confirmAndDelete(Set<int>.from(_selected)),
              ),
            ),
          Expanded(
            child: steps.isEmpty
                ? const Center(
                    child: Text(
                      'Case này chưa có bước thao tác nào.',
                      style: TextStyle(color: AutoTestColors.inkMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: steps.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, int i) => RecordedStepTile(
                      step: steps[i],
                      selected: _selected.contains(i),
                      boxed: true,
                      onToggleSelect: () {
                        setState(() {
                          if (!_selected.add(i)) _selected.remove(i);
                        });
                      },
                      onDeleteSingle: () => _confirmAndDelete(<int>{i}),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
