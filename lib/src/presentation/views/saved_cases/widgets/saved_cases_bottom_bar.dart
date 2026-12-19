import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Compact Cupertino header button (`Sao lưu`, `Nhập`) for `SavedCasesPage`.
class SavedCasesHeaderAction extends StatelessWidget {
  const SavedCasesHeaderAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom replay CTA bar for `SavedCasesPage`.
class SavedCasesBottomBar extends StatelessWidget {
  const SavedCasesBottomBar({
    super.key,
    required this.allCount,
    required this.failedCount,
    required this.selectedCount,
    required this.onClearSelection,
    required this.onStartReplay,
    this.autoMode = false,
    this.onToggleAutoMode,
  });

  final int allCount;
  final int failedCount;
  final int selectedCount;
  final VoidCallback onClearSelection;
  final VoidCallback onStartReplay;
  final bool autoMode;
  final ValueChanged<bool>? onToggleAutoMode;

  @override
  Widget build(BuildContext context) {
    final Widget modeRow = onToggleAutoMode == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onToggleAutoMode!(!autoMode),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: autoMode
                      ? AutoTestColors.primarySoft
                      : AutoTestColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: autoMode
                        ? AutoTestColors.primary.withValues(alpha: 0.45)
                        : AutoTestColors.border,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      autoMode
                          ? CupertinoIcons.bolt_fill
                          : CupertinoIcons.hand_raised,
                      size: 16,
                      color: autoMode
                          ? AutoTestColors.primary
                          : AutoTestColors.inkMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        autoMode
                            ? 'Chạy thông suốt: Tự Đạt/Lỗi & chạy hết cả loạt'
                            : 'Chạy từng case: Dừng cuối mỗi case để hỏi tôi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: autoMode
                              ? AutoTestColors.primary
                              : AutoTestColors.inkSecondary,
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.78,
                      child: CupertinoSwitch(
                        value: autoMode,
                        activeTrackColor: AutoTestColors.primary,
                        onChanged: onToggleAutoMode,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    final Widget buttons;
    if (selectedCount > 0) {
      buttons = Row(
        children: <Widget>[
          SizedBox(
            height: 44,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.ink,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onClearSelection,
              child: const Text('Bỏ chọn'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: autoMode
                      ? AutoTestColors.primary
                      : AutoTestColors.success,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onStartReplay,
                icon: Icon(
                  autoMode
                      ? CupertinoIcons.bolt_fill
                      : CupertinoIcons.play_fill,
                  size: 17,
                ),
                label: Text(
                  autoMode
                      ? 'Chạy thông suốt ($selectedCount case)'
                      : 'Chạy lại & Hỏi tôi ($selectedCount case)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      buttons = SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: autoMode
                ? AutoTestColors.primary
                : (failedCount > 0
                    ? AutoTestColors.warning
                    : AutoTestColors.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: allCount == 0 ? null : onStartReplay,
          icon: Icon(
            autoMode ? CupertinoIcons.bolt_fill : CupertinoIcons.play_fill,
            size: 17,
          ),
          label: Text(
            allCount == 0
                ? 'Chưa có case nào — hãy Ghi 1 hành trình trước'
                : failedCount > 0
                    ? '${autoMode ? 'Chạy thông suốt' : 'Chạy lại ngay'} $failedCount case Đang lỗi'
                    : '${autoMode ? 'Chạy thông suốt' : 'Chạy lại'} tất cả ($allCount case)',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        modeRow,
        buttons,
      ],
    );
  }
}

/// Empty state card shown in `SavedCasesPage` when no cases match or exist.
class SavedCasesEmptyState extends StatelessWidget {
  const SavedCasesEmptyState({super.key, required this.hasAnyCases});

  final bool hasAnyCases;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        children: <Widget>[
          Icon(
            hasAnyCases
                ? CupertinoIcons.search
                : CupertinoIcons.square_stack_3d_up,
            size: 36,
            color: AutoTestColors.inkMuted,
          ),
          const SizedBox(height: 10),
          Text(
            hasAnyCases
                ? 'Không có case nào khớp bộ lọc'
                : 'Kho Case trên máy đang trống',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasAnyCases
                ? 'Thử chuyển về "Tất cả" hoặc xoá từ khoá tìm kiếm.'
                : 'Bấm "Ghi" trên thanh QA để ghi hành trình, hoặc bấm "Nhập" để dán Link Discord / Mã ngắn.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: AutoTestColors.inkMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
