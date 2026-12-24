import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'replay_verdict_card.dart';

/// Compact pill, running progress row, and completed summary card for
/// `ReplayHudOverlay`.
class ReplayCompactPill extends StatelessWidget {
  const ReplayCompactPill({
    super.key,
    required this.state,
    required this.onExpand,
    required this.onStop,
  });

  final ReplayState state;
  final VoidCallback onExpand;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final bool waitingLogin =
        state.expectedStartRoute == InAppReplayEngine.kLoginRequiredSentinel;
    final String title = state.phase == ReplayPhase.running
        ? '▶ Bước ${state.currentStepIndex}/${state.totalStepsInCase}'
        : state.phase == ReplayPhase.waitingStartScreen
            ? (waitingLogin
                ? '🔐 Chờ đăng nhập...'
                : '📍 Chờ màn ${state.expectedStartRoute}')
            : state.phase == ReplayPhase.waitingTester
                ? '👀 Đúng chưa? (${state.currentCaseIndex + 1}/${state.queue.length})'
                : '🎉 Xong (${state.passedCount} Đạt · ${state.failedCount} Lỗi)';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(CupertinoIcons.move, size: 14, color: Colors.white54),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onExpand,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              CupertinoIcons.chevron_down,
              size: 13,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 5),
        InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onStop,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: AutoTestColors.danger.withValues(alpha: 0.28),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              CupertinoIcons.xmark,
              size: 13,
              color: Color(0xFFFF6961),
            ),
          ),
        ),
      ],
    );
  }
}

class ReplayRunningCard extends StatelessWidget {
  const ReplayRunningCard({
    super.key,
    required this.state,
    required this.onStop,
    this.pace,
    this.paused,
    this.pauseOnFailure,
    this.strictMatch,
    this.failureNotice,
    this.onFailureChoice,
  });

  final ReplayState state;
  final VoidCallback onStop;
  final ValueNotifier<ReplayPace>? pace;
  final ValueNotifier<bool>? paused;
  final ValueNotifier<bool>? pauseOnFailure;
  final ValueNotifier<bool>? strictMatch;
  final ValueNotifier<String>? failureNotice;
  final ValueChanged<ReplayFailureChoice>? onFailureChoice;

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? c = state.currentCase;
    final Widget header = Row(
      children: <Widget>[
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: Color(0xFF64D2FF),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Đang tự chạy Case ${state.currentCaseIndex + 1}/${state.queue.length}: ${c?.title ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Bước ${state.currentStepIndex}/${state.totalStepsInCase}: ${state.currentStepLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          minimumSize: const Size(0, 30),
          color: AutoTestColors.danger,
          borderRadius: BorderRadius.circular(99),
          onPressed: onStop,
          child: const Text(
            'Dừng',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    if (pace == null || paused == null) return header;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        header,
        const SizedBox(height: 8),
        if (failureNotice != null && onFailureChoice != null)
          ValueListenableBuilder<String>(
            valueListenable: failureNotice!,
            builder: (BuildContext context, String msg, _) {
              if (msg.isEmpty) return const SizedBox.shrink();
              return _ReplayFailureBanner(
                message: msg,
                onChoice: onFailureChoice!,
              );
            },
          ),
        _ReplayPaceBar(
          pace: pace!,
          paused: paused!,
          pauseOnFailure: pauseOnFailure,
          strictMatch: strictMatch,
        ),
      ],
    );
  }
}

/// `Nhanh / Vừa / Chậm` speed chips + pause toggle shown while replay runs.
class _ReplayPaceBar extends StatelessWidget {
  const _ReplayPaceBar({
    required this.pace,
    required this.paused,
    this.pauseOnFailure,
    this.strictMatch,
  });

  final ValueNotifier<ReplayPace> pace;
  final ValueNotifier<bool> paused;
  final ValueNotifier<bool>? pauseOnFailure;
  final ValueNotifier<bool>? strictMatch;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        pace,
        paused,
        if (pauseOnFailure != null) pauseOnFailure!,
        if (strictMatch != null) strictMatch!,
      ]),
      builder: (BuildContext context, _) {
        return Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final ReplayPace p in ReplayPace.values)
              _chip(
                label: p.labelVi,
                selected: pace.value == p,
                onTap: () => pace.value = p,
              ),
            _chip(
              label: paused.value ? '▶ Tiếp tục' : '⏸ Tạm dừng',
              selected: paused.value,
              onTap: () => paused.value = !paused.value,
            ),
            if (pauseOnFailure != null)
              _chip(
                label: pauseOnFailure!.value
                    ? '🛑 Dừng khi lỗi: Bật'
                    : '🛑 Dừng khi lỗi: Tắt',
                selected: pauseOnFailure!.value,
                onTap: () => pauseOnFailure!.value = !pauseOnFailure!.value,
              ),
            if (strictMatch != null)
              _chip(
                label: strictMatch!.value
                    ? '🎯 Khớp chặt: Bật'
                    : '🎯 Khớp chặt: Tắt',
                selected: strictMatch!.value,
                onTap: () => strictMatch!.value = !strictMatch!.value,
              ),
          ],
        );
      },
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      minimumSize: const Size(0, 26),
      color: selected
          ? AutoTestColors.primary
          : Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(99),
      onPressed: onTap,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Red banner shown while a failed step froze the run.
class _ReplayFailureBanner extends StatefulWidget {
  const _ReplayFailureBanner({required this.message, required this.onChoice});

  final String message;
  final ValueChanged<ReplayFailureChoice> onChoice;

  @override
  State<_ReplayFailureBanner> createState() => _ReplayFailureBannerState();
}

class _ReplayFailureBannerState extends State<_ReplayFailureBanner> {
  bool _expanded = false;

  /// Splits `Bước 4: lỗi chính (nghi bị popup... chi tiết)` into the short
  /// headline testers need and the long diagnosis that is behind "Xem thêm".
  ({String headline, String details}) _split(String message) {
    const String marker = ' (nghi bị';
    final int i = message.indexOf(marker);
    if (i < 0) return (headline: message, details: '');
    final String details = message.substring(i + 2, message.length - 1);
    return (headline: message.substring(0, i), details: details);
  }

  @override
  Widget build(BuildContext context) {
    final ValueChanged<ReplayFailureChoice> onChoice = widget.onChoice;
    final ({String headline, String details}) parts = _split(widget.message);
    Widget btn(String label, Color color, ReplayFailureChoice choice) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minimumSize: const Size(0, 30),
        color: color,
        borderRadius: BorderRadius.circular(99),
        onPressed: () => onChoice(choice),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.danger.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AutoTestColors.danger),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '⚠️ Đã dừng vì bước bị lỗi',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            parts.headline,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.95),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (parts.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded ? '▲ Ẩn chi tiết' : '▼ Xem thêm',
                style: const TextStyle(
                  color: Color(0xFF64D2FF),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_expanded)
              Text(
                parts.details,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 11,
                ),
              ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              btn('↻ Thử lại bước', AutoTestColors.primary,
                  ReplayFailureChoice.retry),
              btn('⏭ Bỏ qua, chạy tiếp', AutoTestColors.warning,
                  ReplayFailureChoice.skip),
              btn('⏹ Dừng case', AutoTestColors.danger,
                  ReplayFailureChoice.stop),
            ],
          ),
        ],
      ),
    );
  }
}

class ReplayWaitingStartCard extends StatelessWidget {
  const ReplayWaitingStartCard({
    super.key,
    required this.state,
    required this.onRunNow,
    required this.onSkip,
    required this.onStop,
  });

  final ReplayState state;
  final VoidCallback onRunNow;
  final VoidCallback onSkip;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? c = state.currentCase;
    final bool waitingLogin =
        state.expectedStartRoute == InAppReplayEngine.kLoginRequiredSentinel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              waitingLogin
                  ? CupertinoIcons.lock_shield_fill
                  : CupertinoIcons.location_fill,
              size: 15,
              color: const Color(0xFFFFD60A),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                waitingLogin
                    ? '🔐 Cần đăng nhập trước khi chạy (${state.currentCaseIndex + 1}/${state.queue.length})'
                    : 'Case ${state.currentCaseIndex + 1}/${state.queue.length}: Chưa ở màn bắt đầu',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onStop,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.xmark,
                  size: 13,
                  color: Color(0xFFFF6961),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          c?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFFD60A).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            waitingLogin
                ? 'Case này không có bước đăng nhập.\nHãy đăng nhập vào chi nhánh cần test (hoặc lưu Tài khoản trong ⚙ Kết nối) → vừa vào Trang chủ, máy sẽ TỰ CHẠY NGAY!'
                : 'Mở màn "${state.expectedStartRoute}" → app sẽ tự chạy ngay!\n(Đang ở: ${state.currentRoute})',
            style: const TextStyle(
              color: Color(0xFFFFE58F),
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 34),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(10),
                onPressed: onRunNow,
                child: const Text(
                  '▶ Chạy luôn từ màn này',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              onPressed: onSkip,
              child: const Text(
                'Bỏ qua',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ReplayCompletedCard extends StatelessWidget {
  const ReplayCompletedCard({
    super.key,
    required this.state,
    required this.onRerunFailed,
    required this.onClose,
    this.onSendSummary,
  });

  final ReplayState state;
  final ValueChanged<List<SavedTestCaseModel>> onRerunFailed;
  final VoidCallback onClose;
  final VoidCallback? onSendSummary;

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
        Text(
          '🎉 Hoàn tất ${state.autoMode ? 'chạy thông suốt' : 'kiểm tra'} ${state.outcomes.length} case',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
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
        if (onSendSummary != null) ...<Widget>[
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 8),
              minimumSize: const Size(0, 36),
              color: AutoTestColors.discord,
              borderRadius: BorderRadius.circular(10),
              onPressed: onSendSummary,
              child: const Text(
                '📤 Gửi báo cáo tổng kết lên Discord',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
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
