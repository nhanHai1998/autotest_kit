part of 'replay_hud_cards.dart';

class ReplayCompletedCard extends StatelessWidget {
  const ReplayCompletedCard({
    super.key,
    required this.state,
    required this.onRerunFailed,
    required this.onClose,
    this.onCollapse,
    this.onSendSummary,
    this.onExportCsv,
  });

  final ReplayState state;
  final ValueChanged<List<SavedTestCaseModel>> onRerunFailed;
  final VoidCallback onClose;
  final VoidCallback? onCollapse;
  final VoidCallback? onSendSummary;
  final VoidCallback? onExportCsv;

  @override
  Widget build(BuildContext context) {
    final List<ReplayCaseOutcome> failedOutcomes = state.outcomes
        .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.failed)
        .toList();
    final List<SavedTestCaseModel> failedCases =
        failedOutcomes.map((ReplayCaseOutcome o) => o.testCase).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '🎉 Hoàn tất ${state.autoMode ? 'chạy thông suốt' : 'kiểm tra'} ${state.outcomes.length} case',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (onCollapse != null)
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                minimumSize: const Size(0, 26),
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
                onPressed: onCollapse,
                child: const Icon(
                  CupertinoIcons.chevron_up,
                  size: 13,
                  color: Colors.white,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            ReplayStatusChip(
              color: AutoTestColors.success,
              text: '✅ ${state.passedCount} Đạt',
            ),
            ReplayStatusChip(
              color: AutoTestColors.danger,
              text: '❌ ${state.failedCount} Đang lỗi',
            ),
            if (state.skippedCount > 0)
              ReplayStatusChip(
                color: AutoTestColors.warning,
                text: '⏭ ${state.skippedCount} Bỏ qua',
              ),
          ],
        ),
        if (failedOutcomes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: AutoTestColors.danger.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AutoTestColors.danger.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ...failedOutcomes.take(4).map(
                      (ReplayCaseOutcome o) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• ${o.testCase.title}${o.note.trim().isNotEmpty ? ' — ${o.note.trim()}' : ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFB4AB),
                            fontSize: 11,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                if (failedOutcomes.length > 4)
                  Text(
                    '+${failedOutcomes.length - 4} case lỗi khác…',
                    style: const TextStyle(
                      color: Color(0xFFFFDAD6),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (onSendSummary != null || onExportCsv != null) ...<Widget>[
          Row(
            children: <Widget>[
              if (onSendSummary != null)
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    minimumSize: const Size(0, 36),
                    color: AutoTestColors.discord,
                    borderRadius: BorderRadius.circular(10),
                    onPressed: onSendSummary,
                    child: const Text(
                      '📤 Gửi Discord',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (onSendSummary != null && onExportCsv != null)
                const SizedBox(width: 8),
              if (onExportCsv != null)
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    minimumSize: const Size(0, 36),
                    color: AutoTestColors.teal,
                    borderRadius: BorderRadius.circular(10),
                    onPressed: onExportCsv,
                    child: const Text(
                      '📊 Xuất CSV',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: <Widget>[
            if (failedCases.isNotEmpty) ...<Widget>[
              Expanded(
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minimumSize: const Size(0, 36),
                  color: AutoTestColors.warning,
                  borderRadius: BorderRadius.circular(10),
                  onPressed: () => onRerunFailed(failedCases),
                  child: Text(
                    '🔄 Chạy lại ${failedCases.length} lỗi',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (state.outcomes.isNotEmpty) ...<Widget>[
              Expanded(
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minimumSize: const Size(0, 36),
                  color: AutoTestColors.violet,
                  borderRadius: BorderRadius.circular(10),
                  onPressed: () => onRerunFailed(
                    state.outcomes
                        .map((ReplayCaseOutcome o) => o.testCase)
                        .toList(),
                  ),
                  child: Text(
                    '🔁 Chạy lại ${state.outcomes.length} case',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 36),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(10),
                onPressed: onClose,
                child: const Text(
                  'Đóng',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
