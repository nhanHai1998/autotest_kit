import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card displaying attached API count and pinned/suspicious JSON fields inside
/// `BugAnnotatorPage`.
class BugApiAttachmentCard extends StatelessWidget {
  const BugApiAttachmentCard({
    super.key,
    required this.selectedApiCount,
    required this.highlightedFields,
    required this.onOpenPicker,
    required this.onRemoveField,
  });

  final int selectedApiCount;
  final List<HighlightedFieldModel> highlightedFields;
  final VoidCallback onOpenPicker;
  final ValueChanged<HighlightedFieldModel> onRemoveField;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Đính kèm API & Trường Data sai',
      subtitle:
          '$selectedApiCount API đã chọn · ${highlightedFields.length} trường nghi sai',
      icon: Icons.api_rounded,
      iconColor: AutoTestColors.violet,
      trailing: FilledButton.tonalIcon(
        onPressed: onOpenPicker,
        icon: const Icon(Icons.data_object_rounded, size: 16),
        label: const Text('Chọn API', style: TextStyle(fontSize: 12)),
      ),
      child: highlightedFields.isEmpty
          ? const Text(
              'Bấm "Chọn API" nếu muốn đính kèm log Request/Response hoặc chạm thẳng vào field JSON sai.',
              style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
            )
          : Column(
              children: highlightedFields.map((HighlightedFieldModel f) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AutoTestColors.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AutoTestColors.warning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${f.fieldPath} = ${f.actualValue}'
                          '${f.expectedNote.isNotEmpty ? ' (kỳ vọng: ${f.expectedNote})' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            color: AutoTestColors.ink,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => onRemoveField(f),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}
