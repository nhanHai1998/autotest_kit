import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'saved_case_card_sections.dart';

/// Compact, 3-line iOS grouped card representing one saved test case.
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
    this.onDuplicate,
    this.onSendToDev,
    this.onPushToGit,
  });

  final SavedTestCaseModel item;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onRunSingle;
  final VoidCallback onInspectSteps;
  final VoidCallback onCopyShareCode;
  final VoidCallback onDelete;
  final VoidCallback? onDuplicate;
  final VoidCallback? onSendToDev;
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
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        onTap: onToggleSelect,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
          decoration: BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.circular(AutoTestRadii.md),
            border: Border.all(
              color: selected ? AutoTestColors.primary : AutoTestColors.border,
              width: selected ? 1.5 : 0.6,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  selected
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  size: 21,
                  color: selected
                      ? AutoTestColors.primary
                      : AutoTestColors.inkPlaceholder,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Line 1: Title + Status badge
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AutoTestColors.ink,
                              height: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AutoTestBadge(
                          label: item.status.labelVi,
                          color: statusColor,
                          backgroundColor: statusBg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // Line 2: Compact metadata + critical alerts only
                    _SavedCaseMetaBadges(item: item),
                    if (item.lastNote.isNotEmpty &&
                        item.status == SavedCaseStatus.failed) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        item.lastNote,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // Line 3: Primary actions (Chạy + Xem bước) + Overflow menu
                    _SavedCaseActionRow(
                      item: item,
                      onRunSingle: onRunSingle,
                      onInspectSteps: onInspectSteps,
                      onCopyShareCode: onCopyShareCode,
                      onDuplicate: onDuplicate,
                      onSendToDev: onSendToDev,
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
