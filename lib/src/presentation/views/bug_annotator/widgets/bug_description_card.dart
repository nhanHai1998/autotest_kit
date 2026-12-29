import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// iOS grouped card for entering bug title, category, severity, actual
/// behavior, and expected behavior in `BugAnnotatorPage`.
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
      icon: CupertinoIcons.ant_fill,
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
            'PHÂN LOẠI',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkMuted,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: BugCategory.values.map((BugCategory cat) {
              return AutoTestChip(
                label: cat.labelVi,
                selected: category == cat,
                compact: true,
                onTap: () => onCategoryChanged(cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'MỨC ĐỘ',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkMuted,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: BugSeverity.values.map((BugSeverity sev) {
              return AutoTestChip(
                label: sev.labelVi,
                selected: severity == sev,
                color: AutoTestColors.danger,
                compact: true,
                onTap: () => onSeverityChanged(sev),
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
