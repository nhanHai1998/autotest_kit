import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Shared iOS confirmation dialog for deleting 1 or multiple recorded steps.
Future<bool> showConfirmDeleteStepsDialog({
  required BuildContext context,
  required List<RecordedStepModel> steps,
  required Set<int> indices,
  String? caseTitle,
}) async {
  final Set<int> valid =
      indices.where((int i) => i >= 0 && i < steps.length).toSet();
  if (valid.isEmpty) return false;

  final bool single = valid.length == 1;
  final RecordedStepModel? one = single ? steps[valid.first] : null;
  final String scope =
      (caseTitle != null && caseTitle.isNotEmpty) ? ' khỏi "$caseTitle"' : '';

  final bool? confirmed = await showCupertinoDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => CupertinoAlertDialog(
      title: Text(
        single
            ? 'Xoá bước #${one!.stepIndex}?'
            : 'Xoá ${valid.length} bước đã chọn?',
      ),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          single
              ? '${one!.humanAction}\n\nCác bước còn lại sẽ được tự đánh lại số thứ tự.'
              : 'Bạn có chắc chắn muốn xoá ${valid.length} bước đã chọn$scope? Các bước còn lại sẽ được tự đánh lại số thứ tự.',
        ),
      ),
      actions: <Widget>[
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Huỷ'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(single ? 'Xoá bước' : 'Xoá ${valid.length} bước'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Shared selection toolbar for choosing all steps or bulk-deleting selected ones.
class StepSelectionToolbar extends StatelessWidget {
  const StepSelectionToolbar({
    super.key,
    required this.totalCount,
    required this.selectedCount,
    required this.onToggleSelectAll,
    required this.onDeleteSelected,
  });

  final int totalCount;
  final int selectedCount;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onDeleteSelected;

  @override
  Widget build(BuildContext context) {
    final bool allSelected = totalCount > 0 && selectedCount == totalCount;
    return Row(
      children: <Widget>[
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          minimumSize: const Size(0, 30),
          onPressed: onToggleSelectAll,
          child: Text(
            allSelected ? 'Bỏ chọn tất cả' : 'Chọn tất cả',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.primary,
            ),
          ),
        ),
        if (selectedCount > 0) ...<Widget>[
          const Spacer(),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            minimumSize: const Size(0, 30),
            color: AutoTestColors.danger,
            borderRadius: BorderRadius.circular(9),
            onPressed: onDeleteSelected,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(CupertinoIcons.trash, size: 13, color: Colors.white),
                const SizedBox(width: 5),
                Text(
                  'Xoá ($selectedCount bước)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
