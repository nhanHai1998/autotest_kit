import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Hero form card for `SessionReviewPage`: expected result input, 1-tap quick
/// chips, Golden Baseline toggle, and collapsible advanced TC metadata fields.
class SessionMetadataCard extends StatelessWidget {
  const SessionMetadataCard({
    super.key,
    required this.expectedController,
    required this.codeController,
    required this.suiteController,
    required this.nameController,
    required this.notesController,
    required this.isBaseline,
    required this.showAdvanced,
    required this.previewPath,
    required this.onQuickChipTap,
    required this.onBaselineChanged,
    required this.onToggleAdvanced,
    required this.onMetadataChanged,
  });

  static const List<String> quickExpectedChips = <String>[
    'Đúng hết như vừa thao tác',
    'Thanh toán / Lưu thành công, số tiền khớp',
    'Hiển thị đủ dữ liệu, không lỗi API',
  ];

  final TextEditingController expectedController;
  final TextEditingController codeController;
  final TextEditingController suiteController;
  final TextEditingController nameController;
  final TextEditingController notesController;
  final bool isBaseline;
  final bool showAdvanced;
  final String previewPath;
  final ValueChanged<String> onQuickChipTap;
  final ValueChanged<bool> onBaselineChanged;
  final VoidCallback onToggleAdvanced;
  final VoidCallback onMetadataChanged;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Thông tin Test Case & Kết quả mong muốn',
      subtitle:
          'Kiểm tra Mã Test Case (EPM / TC) để khớp YAML & điền kết quả ĐÚNG mong muốn',
      icon: Icons.verified_outlined,
      iconColor: AutoTestColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggleAdvanced,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.folder_outlined,
                    size: 15,
                    color: AutoTestColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      previewPath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.primary,
                      ),
                    ),
                  ),
                  Text(
                    showAdvanced ? 'Thu gọn' : 'Mở mã TC',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.primary,
                    ),
                  ),
                  Icon(
                    showAdvanced
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: AutoTestColors.primary,
                  ),
                ],
              ),
            ),
          ),
          if (showAdvanced) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: codeController,
                    onChanged: (_) => onMetadataChanged(),
                    textCapitalization: TextCapitalization.characters,
                    decoration: autoTestInputDecoration(
                      label: 'Mã Test Case *',
                      hint: 'VD: EPM-5475 hoặc TC_SALES_015',
                      prefixIcon: Icons.tag_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: suiteController,
                    onChanged: (_) => onMetadataChanged(),
                    decoration: autoTestInputDecoration(
                      label: 'Thư mục / Module',
                      hint: 'sales, auth, product',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameController,
              onChanged: (_) => onMetadataChanged(),
              decoration: autoTestInputDecoration(label: 'Tên kịch bản'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesController,
              decoration: autoTestInputDecoration(
                label: 'Ghi chú thêm (tuỳ chọn)',
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: expectedController,
            maxLines: 2,
            decoration: autoTestInputDecoration(
              label: 'Kết quả ĐÚNG là gì?',
              hint:
                  'VD: Thanh toán xong trừ tồn kho 1, tổng tiền khớp giảm 10%',
              prefixIcon: Icons.check_circle_outline_rounded,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: quickExpectedChips.map((String quick) {
              return ActionChip(
                visualDensity: VisualDensity.compact,
                backgroundColor: AutoTestColors.surfaceSubtle,
                side: const BorderSide(color: AutoTestColors.border),
                label: Text(
                  quick,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AutoTestColors.inkSecondary,
                  ),
                ),
                onPressed: () => onQuickChipTap(quick),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isBaseline
                  ? AutoTestColors.successSoft
                  : AutoTestColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isBaseline
                    ? AutoTestColors.success.withValues(alpha: 0.45)
                    : AutoTestColors.border,
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '⭐ Đánh dấu lần chạy này là BẢN CHUẨN (Baseline)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isBaseline
                              ? AutoTestColors.success
                              : AutoTestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Bật khi bạn đã kiểm tra bằng mắt thấy app chạy đúng 100% để làm mốc so sánh sau này',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CupertinoSwitch(
                  value: isBaseline,
                  activeTrackColor: AutoTestColors.success,
                  onChanged: onBaselineChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
