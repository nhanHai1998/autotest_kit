import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../replay/in_app_replay_engine.dart';
import '../../../../recorder/semantics_hit_tester.dart';
import '../../../../storage/saved_cases_store.dart';
import '../../../theme/autotest_theme.dart';

/// Draggable, non-blocking iOS Replay HUD & Tester Verification Prompt rendered
/// directly over the running Flutter app while replaying saved test cases.
class ReplayHudOverlay extends StatefulWidget {
  const ReplayHudOverlay({
    super.key,
    required this.engine,
    required this.onReportFailedCase,
  });

  final InAppReplayEngine engine;
  final Future<void> Function(SavedTestCaseModel testCase, ReplayState state)
      onReportFailedCase;

  @override
  State<ReplayHudOverlay> createState() => _ReplayHudOverlayState();
}

class _ReplayHudOverlayState extends State<ReplayHudOverlay> {
  Offset? _hudOffset;
  bool _compact = false;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);

    return ValueListenableBuilder<ReplayState>(
      valueListenable: widget.engine.state,
      builder: (BuildContext context, ReplayState st, _) {
        if (st.phase == ReplayPhase.idle) return const SizedBox.shrink();

        final double cardW = _compact
            ? math.min(280.0, screen.width - 24.0)
            : math.min(460.0, screen.width - 24.0);
        final double minX = 8.0;
        final double maxX = math.max(minX, screen.width - cardW - 8.0);
        final double minY = pad.top + 8.0;
        final double estH = st.phase == ReplayPhase.running || _compact
            ? 64.0
            : 230.0;
        final double maxY =
            math.max(minY, screen.height - pad.bottom - estH - 8.0);

        final Offset defaultPos = Offset(
          ((screen.width - cardW) / 2.0).clamp(minX, maxX),
          st.phase == ReplayPhase.waitingTester
              ? math.max(minY, screen.height - pad.bottom - 260.0).clamp(minY, maxY)
              : minY,
        );
        final Offset pos = Offset(
          (_hudOffset?.dx ?? defaultPos.dx).clamp(minX, maxX),
          (_hudOffset?.dy ?? defaultPos.dy).clamp(minY, maxY),
        );

        return Positioned.fill(
          child: Semantics(
            container: true,
            identifier: SemanticsHitTester.internalOverlayId,
            child: Stack(
              children: <Widget>[
                // Glowing blue tap indicator showing where the auto-runner taps.
                ValueListenableBuilder<Offset?>(
                  valueListenable: widget.engine.tapIndicator,
                  builder: (_, Offset? tapPos, __) {
                    if (tapPos == null) return const SizedBox.shrink();
                    return Positioned(
                      left: tapPos.dx - 22,
                      top: tapPos.dy - 22,
                      child: IgnorePointer(
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AutoTestColors.primary.withValues(alpha: 0.25),
                            border: Border.all(
                              color: AutoTestColors.primary,
                              width: 2.5,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AutoTestColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Draggable iOS Frosted Replay / Verify Card.
                Positioned(
                  left: pos.dx,
                  top: pos.dy,
                  width: _compact ? null : cardW,
                  child: GestureDetector(
                    onPanUpdate: (DragUpdateDetails d) {
                      setState(() {
                        _hudOffset = Offset(
                          (pos.dx + d.delta.dx).clamp(minX, maxX),
                          (pos.dy + d.delta.dy).clamp(minY, maxY),
                        );
                      });
                    },
                    child: Material(
                      color: Colors.transparent,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_compact ? 99 : 18),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                          child: Container(
                            padding: _compact
                                ? const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  )
                                : const EdgeInsets.fromLTRB(14, 8, 14, 12),
                            decoration: BoxDecoration(
                              color: AutoTestColors.darkGlass.withValues(
                                alpha: 0.92,
                              ),
                              borderRadius: BorderRadius.circular(
                                _compact ? 99 : 18,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 0.9,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.34),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: _compact
                                ? _buildCompactPill(st)
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Center(
                                        child: Container(
                                          width: 36,
                                          height: 3.5,
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.32,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                        ),
                                      ),
                                      if (st.phase == ReplayPhase.running)
                                        _buildRunningBody(st)
                                      else if (st.phase ==
                                          ReplayPhase.waitingTester)
                                        _buildWaitingTesterBody(st)
                                      else
                                        _buildCompletedBody(st),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactPill(ReplayState st) {
    final String title = st.phase == ReplayPhase.running
        ? '▶ Bước ${st.currentStepIndex}/${st.totalStepsInCase}'
        : st.phase == ReplayPhase.waitingTester
            ? '👀 Đúng chưa? (${st.currentCaseIndex + 1}/${st.queue.length})'
            : '🎉 Xong (${st.passedCount} Đạt · ${st.failedCount} Lỗi)';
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
          onTap: () => setState(() => _compact = false),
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
          onTap: widget.engine.stop,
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

  Widget _buildRunningBody(ReplayState st) {
    final SavedTestCaseModel? c = st.currentCase;
    return Row(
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
                'Đang tự chạy Case ${st.currentCaseIndex + 1}/${st.queue.length}: ${c?.title ?? ''}',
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
                'Bước ${st.currentStepIndex}/${st.totalStepsInCase}: ${st.currentStepLabel}',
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
          onPressed: widget.engine.stop,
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
  }

  Widget _buildWaitingTesterBody(ReplayState st) {
    final SavedTestCaseModel? c = st.currentCase;
    final bool clean = st.autoChecksClean;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '👀 Case ${st.currentCaseIndex + 1}/${st.queue.length}: Dev đã làm ĐÚNG chưa?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => setState(() => _compact = true),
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
              onTap: widget.engine.stop,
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
            _StatusChip(
              color: clean ? AutoTestColors.success : AutoTestColors.warning,
              text:
                  'Bước ${st.currentStepIndex}/${st.totalStepsInCase}',
            ),
            _StatusChip(
              color: st.newApiErrorCount > 0
                  ? AutoTestColors.danger
                  : AutoTestColors.success,
              text: 'API lỗi: ${st.newApiErrorCount}',
            ),
            _StatusChip(
              color: st.newPayloadErrorCount > 0
                  ? const Color(0xFFBF5AF2)
                  : AutoTestColors.success,
              text: 'Data sai: ${st.newPayloadErrorCount}',
            ),
          ],
        ),
        if (st.stepFailures.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            '⚠ ${st.stepFailures.first}',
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
                onPressed: () => widget.engine.submitVerdict(
                  verdict: SavedCaseStatus.passed,
                ),
                child: const Text(
                  '✅ Đúng rồi',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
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
                onPressed: () async {
                  if (c != null) {
                    await widget.onReportFailedCase(c, st);
                  }
                },
                child: const Text(
                  '❌ Vẫn lỗi',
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
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 7),
                minimumSize: const Size(0, 32),
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                onPressed: widget.engine.rerunCurrent,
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
              onPressed: () => widget.engine.submitVerdict(
                verdict: SavedCaseStatus.untested,
              ),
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

  Widget _buildCompletedBody(ReplayState st) {
    final List<SavedTestCaseModel> failedCases = st.outcomes
        .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.failed)
        .map((ReplayCaseOutcome o) => o.testCase)
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '🎉 Hoàn tất kiểm tra ${st.outcomes.length} case',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: <Widget>[
            _StatusChip(
              color: AutoTestColors.success,
              text: '✅ ${st.passedCount} Đạt',
            ),
            _StatusChip(
              color: AutoTestColors.danger,
              text: '❌ ${st.failedCount} Đang lỗi',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            if (failedCases.isNotEmpty) ...<Widget>[
              Expanded(
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minimumSize: const Size(0, 36),
                  color: AutoTestColors.warning,
                  borderRadius: BorderRadius.circular(10),
                  onPressed: () => widget.engine.startQueue(failedCases),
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
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 36),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(10),
                onPressed: widget.engine.stop,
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.color, required this.text});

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
