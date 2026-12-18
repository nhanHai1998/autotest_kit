import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card for entering bug title, category, severity, actual behavior, and
/// expected behavior in `BugAnnotatorPage`.
class BugDescriptionCard extends StatelessWidget {
  const BugDescriptionCard({
    super.key,
    required this.titleController,
    required this.descriptionController,
    required this.expectedController,
    required this.category,
    required this.severity,
    required this.onCategoryChanged,
    required this.onSeverityChanged,
  });

  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final TextEditingController expectedController;
  final BugCategory category;
  final BugSeverity severity;
  final ValueChanged<BugCategory> onCategoryChanged;
  final ValueChanged<BugSeverity> onSeverityChanged;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Mô tả lỗi',
      icon: Icons.bug_report_outlined,
      iconColor: AutoTestColors.danger,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: titleController,
            decoration: autoTestInputDecoration(
              label: 'Tiêu đề lỗi *',
              hint: 'VD: Lệch chữ ở hộp thoại thanh toán / sai warehouseId',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Phân loại',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: BugCategory.values.map((BugCategory cat) {
              final bool selected = category == cat;
              return ChoiceChip(
                label: Text(cat.labelVi, style: const TextStyle(fontSize: 12)),
                selected: selected,
                selectedColor: AutoTestColors.primarySoft,
                side: BorderSide(
                  color: selected
                      ? AutoTestColors.primary
                      : AutoTestColors.border,
                ),
                onSelected: (_) => onCategoryChanged(cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          const Text(
            'Mức độ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: BugSeverity.values.map((BugSeverity sev) {
              final bool selected = severity == sev;
              return ChoiceChip(
                label: Text(sev.labelVi, style: const TextStyle(fontSize: 12)),
                selected: selected,
                selectedColor: AutoTestColors.dangerSoft,
                side: BorderSide(
                  color:
                      selected ? AutoTestColors.danger : AutoTestColors.border,
                ),
                onSelected: (_) => onSeverityChanged(sev),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: descriptionController,
            maxLines: 3,
            decoration: autoTestInputDecoration(
              label: 'Chi tiết thực tế xảy ra',
              hint: 'Mô tả ngắn gọn lỗi bạn đang thấy...',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: expectedController,
            decoration: autoTestInputDecoration(
              label: 'Kết quả kỳ vọng (tuỳ chọn)',
              hint: 'Đáng lẽ phải hiển thị / gửi dữ liệu thế nào?',
            ),
          ),
        ],
      ),
    );
  }
}
