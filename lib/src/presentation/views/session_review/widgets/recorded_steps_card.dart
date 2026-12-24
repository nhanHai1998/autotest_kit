import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card listing recorded journey steps with Key status badges, human-readable
/// Vietnamese actions, and single/multi-select deletion.
class RecordedStepsCard extends StatelessWidget {
  const RecordedStepsCard({
    super.key,
    required this.steps,
    required this.keyedCount,
    required this.missingKeyCount,
    required this.assertCount,
    required this.screenMapCount,
    required this.selectedIndices,
    required this.onToggleSelectAll,
    required this.onToggleStep,
    required this.onDeleteIndices,
    this.onMarkApiErrorExpected,
  });

  final ValueChanged<int>? onMarkApiErrorExpected;

  final List<RecordedStepModel> steps;
  final int keyedCount;
  final int missingKeyCount;
  final int assertCount;
  final int screenMapCount;
  final Set<int> selectedIndices;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<int> onToggleStep;
  final ValueChanged<Set<int>> onDeleteIndices;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Hành trình đã ghi (${steps.length} bước)',
      subtitle: 'Chạm vào bước để chọn xoá 1 hoặc nhiều bước cùng lúc',
      icon: Icons.format_list_numbered_rounded,
      iconColor: AutoTestColors.inkSecondary,
      trailing: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: <Widget>[
          if (keyedCount > 0)
            AutoTestBadge(
              label: '$keyedCount có Key',
              color: AutoTestColors.success,
              backgroundColor: AutoTestColors.successSoft,
            ),
          if (missingKeyCount > 0)
            AutoTestBadge(
              label: '$missingKeyCount thiếu Key',
              color: AutoTestColors.warning,
              backgroundColor: AutoTestColors.warningSoft,
            ),
          AutoTestBadge(
            label: '$assertCount Kiểm tra',
            color: assertCount > 0
                ? AutoTestColors.primary
                : AutoTestColors.inkMuted,
            backgroundColor: assertCount > 0
                ? AutoTestColors.primarySoft
                : AutoTestColors.surfaceSubtle,
          ),
          AutoTestBadge(
            label: '$screenMapCount Map màn',
            color: AutoTestColors.primary,
            backgroundColor: AutoTestColors.primarySoft,
          ),
        ],
      ),
      child: steps.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Chưa ghi nhận thao tác nào.',
                style: TextStyle(color: AutoTestColors.inkMuted),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                StepSelectionToolbar(
                  totalCount: steps.length,
                  selectedCount: selectedIndices.length,
                  onToggleSelectAll: onToggleSelectAll,
                  onDeleteSelected: () =>
                      onDeleteIndices(Set<int>.from(selectedIndices)),
                ),
                const Divider(height: 12, color: AutoTestColors.divider),
                ...List<Widget>.generate(steps.length, (int i) {
                  return RecordedStepTile(
                    step: steps[i],
                    selected: selectedIndices.contains(i),
                    onToggleSelect: () => onToggleStep(i),
                    onDeleteSingle: () => onDeleteIndices(<int>{i}),
                    onMarkApiErrorExpected: onMarkApiErrorExpected == null
                        ? null
                        : () => onMarkApiErrorExpected!(i),
                  );
                }),
              ],
            ),
    );
  }
}
