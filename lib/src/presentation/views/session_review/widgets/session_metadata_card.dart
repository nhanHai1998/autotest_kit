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
          'Điền Mã Test Case (EPM / TC), tên kịch bản & kết quả ĐÚNG mong muốn',
      icon: Icons.verified_outlined,
      iconColor: AutoTestColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: codeController,
            onChanged: (_) => onMetadataChanged(),
            textCapitalization: TextCapitalization.characters,
            decoration: autoTestInputDecoration(
              label: 'Mã Test Case *',
              hint: 'VD: EPM-5475 hoặc TC_SALES_015',
              prefixIcon: Icons.tag_rounded,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: nameController,
            onChanged: (_) => onMetadataChanged(),
            decoration: autoTestInputDecoration(
              label: 'Tên kịch bản',
              hint: 'VD: Bán hàng thanh toán tiền mặt có giảm giá',
              prefixIcon: Icons.edit_note_rounded,
            ),
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggleAdvanced,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AutoTestColors.border),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.tune_rounded,
                    size: 15,
                    color: AutoTestColors.inkSecondary,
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
                        color: AutoTestColors.inkSecondary,
                      ),
                    ),
                  ),
                  Text(
                    showAdvanced ? 'Thu gọn' : 'Nâng cao',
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
            const SizedBox(height: 10),
            TextField(
              controller: suiteController,
              onChanged: (_) => onMetadataChanged(),
              decoration: autoTestInputDecoration(
                label: 'Thư mục / Module (tự điền sẵn)',
                hint: 'sales, auth, product',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesController,
              decoration: autoTestInputDecoration(
                label: 'Ghi chú thêm (tuỳ chọn)',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
