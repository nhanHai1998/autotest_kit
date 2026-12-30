import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'autotest_ui_primitives.dart';

export 'step_selection_controls.dart';

/// Shared step row displaying a plain-Vietnamese [RecordedStepModel.humanAction]
/// line, a clear `Có Key` / `Thiếu Key` status badge, technical key/route info,
/// selection checkbox, and single-row delete action.
class RecordedStepTile extends StatelessWidget {
  const RecordedStepTile({
    super.key,
    required this.step,
    required this.selected,
    required this.onToggleSelect,
    required this.onDeleteSingle,
    this.boxed = false,
    this.leadingWidget,
    this.onMorePressed,
    this.onTapEdit,
    this.onMarkApiErrorExpected,
  });

  /// Shown on steps tagged with an API error: marks that error as expected.
  final VoidCallback? onMarkApiErrorExpected;

  final RecordedStepModel step;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onDeleteSingle;
  final bool boxed;
  final Widget? leadingWidget;
  final VoidCallback? onMorePressed;
  final VoidCallback? onTapEdit;

  static IconData iconForAction(RecordedActionType type) {
    switch (type) {
      case RecordedActionType.tap:
        return Icons.touch_app_rounded;
      case RecordedActionType.input:
        return Icons.keyboard_alt_outlined;
      case RecordedActionType.swipe:
        return Icons.swipe_vertical_rounded;
      case RecordedActionType.dismissKeyboard:
        return Icons.keyboard_hide_rounded;
      case RecordedActionType.dismissOverlay:
        return Icons.layers_clear_rounded;
      case RecordedActionType.assertPin:
        return Icons.verified_rounded;
      case RecordedActionType.captureVar:
        return Icons.data_object_rounded;
      case RecordedActionType.routeChange:
        return Icons.alt_route_rounded;
      case RecordedActionType.bugMark:
        return Icons.flag_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color iconAccent = step.expectsWidgetKey
        ? (step.hasKey ? AutoTestColors.success : AutoTestColors.warning)
        : AutoTestColors.inkSecondary;
    final Color iconBg = step.expectsWidgetKey
        ? (step.hasKey ? AutoTestColors.successSoft : AutoTestColors.warningSoft)
        : AutoTestColors.surfaceSubtle;

    final Widget rowContent = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (leadingWidget != null) ...<Widget>[
          leadingWidget!,
          const SizedBox(width: 4),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            selected
                ? CupertinoIcons.checkmark_circle_fill
                : CupertinoIcons.circle,
            size: 20,
            color: selected ? AutoTestColors.primary : AutoTestColors.inkMuted,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: step.expectsWidgetKey
                  ? iconAccent.withValues(alpha: 0.4)
                  : AutoTestColors.border,
            ),
          ),
          child: Icon(iconForAction(step.actionType), size: 14, color: iconAccent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${step.stepIndex}. ${step.humanAction}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.ink,
                ),
              ),
              if (step.note.startsWith('⚠️')) ...<Widget>[
                const SizedBox(height: 3),
                Text(
                  step.note,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.danger,
                  ),
                ),
                if (onMarkApiErrorExpected != null &&
                    step.note.startsWith('⚠️ API lỗi'))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onMarkApiErrorExpected,
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(
                          '✅ Lỗi này là ĐÚNG (kỳ vọng bị từ chối)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 3),
              Wrap(
                spacing: 6,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (step.expectsWidgetKey)
                    AutoTestBadge(
                      label: step.hasKey ? 'Có Key' : 'Thiếu Key',
                      color: iconAccent,
                      backgroundColor: iconBg,
                    ),
                  if (step.matchIndex != null)
                    AutoTestBadge(
                      label: 'Thứ tự ${step.matchIndexBadgeLabel}',
                      color: AutoTestColors.primary,
                      backgroundColor: AutoTestColors.primarySoft,
                    ),
                  if (step.deviceFilter.trim().isNotEmpty)
                    AutoTestBadge(
                      label: step.deviceFilter.trim().toLowerCase() == 'phone'
                          ? 'Chỉ Phone'
                          : 'Chỉ Tablet',
                      color: AutoTestColors.violet,
                      backgroundColor: AutoTestColors.violetSoft,
                    ),
                  if (step.optional)
                    const AutoTestBadge(
                      label: 'Tuỳ chọn',
                      color: AutoTestColors.inkSecondary,
                      backgroundColor: AutoTestColors.surfaceSubtle,
                    ),
                  Text(
                    step.technicalSubtitle,
                    style: TextStyle(
                      fontFamily: step.hasKey ? 'monospace' : null,
                      fontSize: 11,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (onTapEdit != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTapEdit,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                CupertinoIcons.pencil,
                size: 16,
                color: AutoTestColors.primary,
              ),
            ),
          ),
        if (onMorePressed != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onMorePressed,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                CupertinoIcons.ellipsis_vertical,
                size: 16,
                color: AutoTestColors.inkSecondary,
              ),
            ),
          )
        else
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onDeleteSingle,
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(
                CupertinoIcons.trash,
                size: 16,
                color: AutoTestColors.inkMuted,
              ),
            ),
          ),
      ],
    );

    if (boxed) {
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onToggleSelect,
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: selected ? AutoTestColors.primarySoft : AutoTestColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AutoTestColors.primary : AutoTestColors.border,
              width: selected ? 1.2 : 0.7,
            ),
          ),
          child: rowContent,
        ),
      );
    }

    return InkWell(
      onTap: onToggleSelect,
      child: Container(
        color: selected
            ? AutoTestColors.primarySoft.withValues(alpha: 0.7)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: rowContent,
      ),
    );
  }
}
