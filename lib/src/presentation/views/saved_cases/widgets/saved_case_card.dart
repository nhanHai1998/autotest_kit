import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'saved_case_card_sections.dart';

/// Single iOS grouped card representing one saved on-device test case.
class SavedCaseCard extends StatelessWidget {
  const SavedCaseCard({
    super.key,
    required this.item,
    required this.selected,
    required this.onToggleSelect,
    required this.onRunSingle,
    required this.onInspectSteps,
    required this.onCopyShareCode,
    required this.onDelete,
    this.onPushToGit,
  });

  final SavedTestCaseModel item;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onRunSingle;
  final VoidCallback onInspectSteps;
  final VoidCallback onCopyShareCode;
  final VoidCallback onDelete;
  final VoidCallback? onPushToGit;

  @override
  Widget build(BuildContext context) {
    final Color statusColor = switch (item.status) {
      SavedCaseStatus.passed => AutoTestColors.success,
      SavedCaseStatus.failed => AutoTestColors.danger,
      SavedCaseStatus.untested => AutoTestColors.inkMuted,
    };
    final Color statusBg = switch (item.status) {
      SavedCaseStatus.passed => AutoTestColors.successSoft,
      SavedCaseStatus.failed => AutoTestColors.dangerSoft,
      SavedCaseStatus.untested => AutoTestColors.surfaceSubtle,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onToggleSelect,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AutoTestColors.primary : AutoTestColors.border,
              width: selected ? 1.5 : 0.8,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  selected
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  size: 22,
                  color: selected
                      ? AutoTestColors.primary
                      : AutoTestColors.inkMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AutoTestColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AutoTestBadge(
                          label: item.status.labelVi,
                          color: statusColor,
                          backgroundColor: statusBg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _SavedCaseMetaBadges(item: item),
                    const SizedBox(height: 4),
                    Text(
                      _timeLine(item),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AutoTestColors.inkMuted,
                      ),
                    ),
                    if (item.expectedResult.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Mong đợi: ${item.expectedResult}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (item.lastNote.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        'Ghi chú: ${item.lastNote}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _SavedCaseActionRow(
                      item: item,
                      onRunSingle: onRunSingle,
                      onInspectSteps: onInspectSteps,
                      onCopyShareCode: onCopyShareCode,
                      onPushToGit: onPushToGit,
                      onDelete: onDelete,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
