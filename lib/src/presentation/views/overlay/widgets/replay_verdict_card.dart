import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Tester verification card inside `ReplayHudOverlay` asking
/// "Dev đã làm ĐÚNG chưa?" with pass/fail/rerun/skip actions.
class ReplayVerdictCard extends StatelessWidget {
  const ReplayVerdictCard({
    super.key,
    required this.state,
    required this.onCollapse,
    required this.onStop,
    required this.onPassed,
    required this.onFailed,
    required this.onRerun,
    required this.onSkip,
  });

  final ReplayState state;
  final VoidCallback onCollapse;
  final VoidCallback onStop;
  final VoidCallback onPassed;
  final VoidCallback onFailed;
  final VoidCallback onRerun;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? c = state.currentCase;
    final bool clean = state.autoChecksClean;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '👀 Case ${state.currentCaseIndex + 1}/${state.queue.length}: Dev đã làm ĐÚNG chưa?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onCollapse,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.chevron_up,
                  size: 14,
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
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.xmark,
                  size: 14,
                  color: Color(0xFFFF6961),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          c?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (c != null && c.expectedResult.isNotEmpty) ...<Widget>[
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF0A84FF).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '🎯 Mong đợi: ${c.expectedResult}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF93C5FD),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            ReplayStatusChip(
              color: clean ? AutoTestColors.success : AutoTestColors.warning,
              text: 'Bước ${state.currentStepIndex}/${state.totalStepsInCase}',
            ),
            ReplayStatusChip(
              color: state.newApiErrorCount > 0
                  ? AutoTestColors.danger
                  : AutoTestColors.success,
              text: 'API lỗi: ${state.newApiErrorCount}',
            ),
            ReplayStatusChip(
              color: state.newPayloadErrorCount > 0
                  ? const Color(0xFFBF5AF2)
                  : AutoTestColors.success,
              text: 'Data sai: ${state.newPayloadErrorCount}',
            ),
          ],
        ),
        if (state.stepFailures.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            '⚠ ${state.stepFailures.first}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFF6961),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 36),
                color: AutoTestColors.success,
                borderRadius: BorderRadius.circular(10),
                onPressed: onPassed,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      size: 15,
                      color: Colors.white,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Đúng rồi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 36),
                color: AutoTestColors.danger,
                borderRadius: BorderRadius.circular(10),
                onPressed: onFailed,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 15,
                      color: Colors.white,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Vẫn lỗi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 7),
                minimumSize: const Size(0, 32),
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                onPressed: onRerun,
                child: const Text(
                  '🔄 Chạy lại case này',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              minimumSize: const Size(0, 32),
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              onPressed: onSkip,
              child: const Text(
                'Bỏ qua',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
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

class ReplayStatusChip extends StatelessWidget {
  const ReplayStatusChip({super.key, required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 0.7),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
