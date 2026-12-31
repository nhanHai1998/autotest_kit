import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'api_status_badge.dart';

/// List tile displaying one recorded API request/response entry.
class ApiLogEntryTile extends StatelessWidget {
  const ApiLogEntryTile({
    super.key,
    required this.entry,
    required this.pickerMode,
    required this.checked,
    required this.pinnedCount,
    required this.onTap,
    required this.onCheckChanged,
  });

  final RecordedApiEntryModel entry;
  final bool pickerMode;
  final bool checked;
  final int pinnedCount;
  final VoidCallback onTap;
  final ValueChanged<bool?> onCheckChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AutoTestColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: entry.hasAnyIssue
              ? AutoTestColors.danger.withValues(alpha: 0.35)
              : AutoTestColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: <Widget>[
              if (pickerMode)
                Checkbox(value: checked, onChanged: onCheckChanged),
              ApiStatusBadge(entry: entry),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${entry.method} ${entry.path}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.durationMs}ms'
                      '${entry.isSlow ? ' · ⏱ CHẬM' : ''}'
                      '${entry.hasPayloadViolation ? ' · ${entry.payloadViolations.length} lỗi payload' : ''}'
                      '${pinnedCount > 0 ? ' · 📌 $pinnedCount trường' : ''}'
                      '${entry.isDuplicate ? ' · GỌI TRÙNG' : ''}'
                      '${entry.errorSummary.isNotEmpty ? ' · ${entry.errorSummary}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: entry.hasAnyIssue
                            ? AutoTestColors.danger
                            : AutoTestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AutoTestColors.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom bar for [ApiLogInspectorPage] showing pinned count & Send/Clear actions.
class ApiLogPinnedBottomBar extends StatelessWidget {
  const ApiLogPinnedBottomBar({
    super.key,
    required this.highlightedCount,
    required this.selectedApiCount,
    required this.onClearPins,
    required this.onSendAll,
  });

  final int highlightedCount;
  final int selectedApiCount;
  final VoidCallback onClearPins;
  final VoidCallback onSendAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          height: 44,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AutoTestColors.inkSecondary,
              side: const BorderSide(color: AutoTestColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onClearPins,
            icon: const Icon(Icons.clear_all_rounded, size: 18),
            label: const Text('Xoá ghim'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AutoTestColors.danger,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onSendAll,
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                'Gửi tất cả ($highlightedCount lỗi · $selectedApiCount API)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
