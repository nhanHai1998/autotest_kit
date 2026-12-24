import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card inside `BugAnnotatorPage` letting the tester tick which recorded
/// journey steps to attach to the bug report (instead of dumping all steps).
class BugJourneyStepsCard extends StatefulWidget {
  const BugJourneyStepsCard({
    super.key,
    required this.steps,
    required this.selectedIndices,
    required this.onToggleStep,
    required this.onToggleSelectAll,
  });

  final List<RecordedStepModel> steps;
  final Set<int> selectedIndices;
  final ValueChanged<int> onToggleStep;
  final VoidCallback onToggleSelectAll;

  @override
  State<BugJourneyStepsCard> createState() => _BugJourneyStepsCardState();
}

class _BugJourneyStepsCardState extends State<BugJourneyStepsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = widget.steps;
    if (steps.isEmpty) return const SizedBox.shrink();
    final int selectedCount = widget.selectedIndices.length;
    final bool allSelected = selectedCount == steps.length;
    final int visibleCount =
        _expanded || steps.length <= 6 ? steps.length : 6;

    return AutoTestCard(
      title: 'Bước hành trình đính kèm ($selectedCount/${steps.length})',
      subtitle: 'Tích chọn đúng các bước tái hiện lỗi sẽ gửi cho Dev',
      icon: Icons.checklist_rounded,
      iconColor: AutoTestColors.primary,
      trailing: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        minimumSize: const Size(0, 26),
        color: AutoTestColors.primarySoft,
        borderRadius: BorderRadius.circular(99),
        onPressed: widget.onToggleSelectAll,
        child: Text(
          allSelected ? 'Bỏ chọn hết' : 'Chọn tất cả',
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AutoTestColors.primary,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var i = 0; i < visibleCount; i++)
            _StepCheckRow(
              step: steps[i],
              selected: widget.selectedIndices.contains(i),
              onTap: () => widget.onToggleStep(i),
            ),
          if (steps.length > 6)
            Align(
              alignment: Alignment.centerLeft,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 4),
                minimumSize: const Size(0, 28),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? '▲ Thu gọn danh sách bước'
                      : '▼ Xem thêm ${steps.length - 6} bước nữa',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StepCheckRow extends StatelessWidget {
  const _StepCheckRow({
    required this.step,
    required this.selected,
    required this.onTap,
  });

  final RecordedStepModel step;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasWarn = step.note.startsWith('⚠️');
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                selected
                    ? CupertinoIcons.checkmark_circle_fill
                    : CupertinoIcons.circle,
                size: 19,
                color: selected
                    ? AutoTestColors.primary
                    : AutoTestColors.inkMuted,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${step.stepIndex}. ${step.humanAction}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AutoTestColors.ink
                          : AutoTestColors.inkMuted,
                    ),
                  ),
                  if (hasWarn)
                    Text(
                      step.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.danger,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
