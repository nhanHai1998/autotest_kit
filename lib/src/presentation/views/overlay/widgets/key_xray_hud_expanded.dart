part of 'key_xray_hud.dart';

extension _KeyXrayHudExpanded on KeyXrayHud {
  Widget _buildExpanded() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 36,
          height: 3.5,
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        Row(
          children: <Widget>[
            const Icon(
              CupertinoIcons.viewfinder,
              color: Color(0xFF64D2FF),
              size: 18,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      const Text(
                        'Soi Key UI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      _HudCountPill(
                        color: AutoTestColors.success,
                        text: '$keyedCount có Key',
                      ),
                      _HudCountPill(
                        color: AutoTestColors.danger,
                        text: '$missingCount thiếu',
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isRecording
                        ? '$route · Giữ kéo bảng này đi chỗ khác nếu bị che'
                        : '$route · Kéo bảng này đi bất kỳ đâu · Chạm ô để xem Key',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (missingCount > 0) ...<Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: onReportMissing,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AutoTestColors.danger,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        CupertinoIcons.paperplane_fill,
                        size: 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Gửi Dev ($missingCount)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
            ],
            _HudIconAction(
              icon: CupertinoIcons.list_bullet,
              semanticLabel: 'Danh sách Key',
              active: showListSheet,
              onTap: onToggleList,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.refresh,
              semanticLabel: 'Quét lại',
              onTap: onRescan,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.chevron_up,
              semanticLabel: 'Thu gọn bảng',
              onTap: onToggleCompact,
            ),
            const SizedBox(width: 5),
            _HudIconAction(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Đóng Soi Key',
              color: const Color(0xFFFF453A),
              onTap: onClose,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<KeyXrayFilter>(
            groupValue: filter,
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            thumbColor: const Color(0xFF3A3A3C),
            onValueChanged: (KeyXrayFilter? next) {
              if (next != null) onFilterChanged(next);
            },
            children: <KeyXrayFilter, Widget>{
              KeyXrayFilter.all: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  'Tất cả ($totalCount)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              KeyXrayFilter.missing: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  'Thiếu Key ($missingCount)',
                  style: const TextStyle(
                    color: Color(0xFFFF6961),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              KeyXrayFilter.keyed: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  'Có Key ($keyedCount)',
                  style: const TextStyle(
                    color: Color(0xFF30D158),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            },
          ),
        ),
        if (baselineDiff != null) ...<Widget>[
          const SizedBox(height: 7),
          _BaselineStatusBar(
            diff: baselineDiff!,
            onSaveBaseline: onSaveBaseline,
            onOpenDiff: onOpenBaselineDiff,
          ),
        ],
      ],
    );
  }
}
