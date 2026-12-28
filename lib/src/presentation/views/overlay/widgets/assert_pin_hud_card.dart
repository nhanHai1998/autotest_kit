part of 'assert_pin_map_overlay.dart';

class _AssertPinHudCard extends StatelessWidget {
  const _AssertPinHudCard({
    required this.isRecording,
    required this.pinnedCount,
    required this.failedCount,
    required this.totalCount,
    required this.keyedCount,
    required this.onlyKeyed,
    required this.onPanUpdate,
    required this.onDone,
    required this.onSelectAll,
    required this.onSelectKeyed,
    required this.onOpenList,
    required this.onRescan,
    this.activeCondition = '',
    this.onOpenCondition,
    this.onClearCondition,
    this.recentToastCount = 0,
    this.onOpenToasts,
  });

  final bool isRecording;
  final int pinnedCount;
  final int failedCount;
  final int totalCount;
  final int keyedCount;
  final bool onlyKeyed;
  final String activeCondition;
  final VoidCallback? onOpenCondition;
  final VoidCallback? onClearCondition;
  final int recentToastCount;
  final VoidCallback? onOpenToasts;
  final GestureDragUpdateCallback onPanUpdate;
  final VoidCallback onDone;
  final VoidCallback onSelectAll;
  final VoidCallback onSelectKeyed;
  final VoidCallback onOpenList;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanUpdate: onPanUpdate,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E).withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFFF9F0A).withValues(alpha: 0.65),
                width: 1,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      CupertinoIcons.checkmark_seal_fill,
                      color: Color(0xFFFF9F0A),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isRecording
                            ? 'Ghim Kiểm tra liên tục ($pinnedCount)'
                            : (pinnedCount > 0 || failedCount > 0
                                ? 'Kiểm tra nhanh · $pinnedCount đạt${failedCount > 0 ? ', $failedCount lỗi' : ''}'
                                : 'Kiểm tra & Validate nhanh'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: onDone,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AutoTestColors.success,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          pinnedCount > 0 ? 'Xong ($pinnedCount)' : 'Đóng',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  isRecording
                      ? 'Chạm lần lượt từng ô trên màn hình (hoặc mở Danh sách) để ghim nhiều trường liên tục'
                      : 'Chạm vào ô nhập hoặc chỉ số bất kỳ để đặt điều kiện validate / chạy test biên ngay',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                if (activeCondition.isNotEmpty) ...<Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          CupertinoIcons.arrow_branch,
                          size: 12,
                          color: Color(0xFF64D2FF),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Đang giữ điều kiện: $activeCondition',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (onClearCondition != null)
                          InkWell(
                            onTap: onClearCondition,
                            child: const Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 14,
                              color: Colors.white70,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _MiniChip(
                      label: 'Tất cả ($totalCount)',
                      active: !onlyKeyed,
                      onTap: onSelectAll,
                    ),
                    _MiniChip(
                      label: 'Có Key ($keyedCount)',
                      active: onlyKeyed,
                      onTap: onSelectKeyed,
                    ),
                    if (onOpenCondition != null)
                      _MiniChip(
                        icon: CupertinoIcons.arrow_branch,
                        label: activeCondition.isNotEmpty
                            ? 'NẾU (Bật)'
                            : 'Điều kiện',
                        active: activeCondition.isNotEmpty,
                        onTap: onOpenCondition!,
                      ),
                    if (onOpenToasts != null)
                      _MiniChip(
                        icon: CupertinoIcons.bell_fill,
                        label: recentToastCount > 0
                            ? 'Toast ($recentToastCount)'
                            : 'Toast',
                        active: recentToastCount > 0,
                        onTap: onOpenToasts!,
                      ),
                    _MiniChip(
                      icon: CupertinoIcons.list_bullet,
                      label: 'Chọn dạng danh sách',
                      active: false,
                      onTap: onOpenList,
                    ),
                    _MiniChip(
                      icon: CupertinoIcons.refresh,
                      label: 'Quét lại',
                      active: false,
                      onTap: onRescan,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFF9F0A)
              : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 12, color: Colors.white),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
