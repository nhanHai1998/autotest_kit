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

/// Shared selection toolbar: select all, pick the Key-less steps, send the
/// picked Key-less steps to the Dev, or bulk-delete the selected ones.
class StepSelectionToolbar extends StatelessWidget {
  const StepSelectionToolbar({
    super.key,
    required this.totalCount,
    required this.selectedCount,
    required this.onToggleSelectAll,
    required this.onDeleteSelected,
    this.missingKeyCount = 0,
    this.selectedMissingCount = 0,
    this.onSelectMissing,
    this.onReportMissing,
    this.onReportSteps,
    this.onFillKeys,
  });

  final int totalCount;
  final int selectedCount;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onDeleteSelected;

  /// Steps lacking a Key in the whole list / inside the current selection.
  final int missingKeyCount;
  final int selectedMissingCount;
  final VoidCallback? onSelectMissing;
  final VoidCallback? onReportMissing;
  final VoidCallback? onReportSteps;
  final VoidCallback? onFillKeys;

  Widget _pill({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
    bool filled = true,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      minimumSize: const Size(0, 30),
      color: filled ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(9),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: filled ? Colors.white : color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: filled ? Colors.white : color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool allSelected = totalCount > 0 && selectedCount == totalCount;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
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
        if (missingKeyCount > 0 && onSelectMissing != null)
          _pill(
            icon: CupertinoIcons.checkmark_square,
            label: 'Chọn bước thiếu Key ($missingKeyCount)',
            color: AutoTestColors.warning,
            filled: false,
            onPressed: onSelectMissing!,
          ),
        if (missingKeyCount > 0 && onFillKeys != null)
          _pill(
            icon: CupertinoIcons.padlock,
            label: 'Bổ sung Key ($missingKeyCount)',
            color: AutoTestColors.violet,
            onPressed: onFillKeys!,
          ),
        if (selectedMissingCount > 0 && onReportMissing != null)
          _pill(
            icon: CupertinoIcons.paperplane_fill,
            label: 'Gửi Dev thiếu Key ($selectedMissingCount)',
            color: AutoTestColors.primary,
            onPressed: onReportMissing!,
          ),
        if (selectedCount > 0 && onReportSteps != null)
          _pill(
            icon: CupertinoIcons.ant_fill,
            label: 'Báo lỗi ($selectedCount bước)',
            color: AutoTestColors.warning,
            onPressed: onReportSteps!,
          ),
        if (selectedCount > 0)
          _pill(
            icon: CupertinoIcons.trash,
            label: 'Xoá ($selectedCount bước)',
            color: AutoTestColors.danger,
            onPressed: onDeleteSelected,
          ),
      ],
    );
  }
}
