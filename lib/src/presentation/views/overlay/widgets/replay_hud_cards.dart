import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'replay_verdict_card.dart';

part 'replay_completed_card.dart';
part 'replay_failure_banner.dart';
part 'replay_input_prompt_banner.dart';
part 'replay_running_card.dart';
part 'replay_waiting_start_card.dart';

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
