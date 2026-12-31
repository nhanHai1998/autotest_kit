import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'replay_hud_cards.dart';
import 'replay_verdict_card.dart';

/// Draggable, non-blocking iOS Replay HUD & Tester Verification Prompt rendered
/// directly over the running Flutter app while replaying saved test cases.
class ReplayHudOverlay extends StatefulWidget {
  const ReplayHudOverlay({
    super.key,
    required this.engine,
    required this.onReportFailedCase,
    this.onSendSummary,
    this.onExportCsv,
  });

  final InAppReplayEngine engine;
  final Future<void> Function(SavedTestCaseModel testCase, ReplayState state)
      onReportFailedCase;
  final Future<void> Function(ReplayState state)? onSendSummary;
  final Future<void> Function(ReplayState state)? onExportCsv;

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
            ? math.min(240.0, screen.width - 24.0)
            : math.min(360.0, screen.width - 24.0);
        final double minX = 8.0;
        final double maxX = math.max(minX, screen.width - cardW - 8.0);
        final double minY = pad.top + 8.0;
        final double estH =
            st.phase == ReplayPhase.running || _compact ? 64.0 : 320.0;
        final double maxY =
            math.max(minY, screen.height - pad.bottom - estH - 12.0);

        final Offset defaultPos = Offset(
          ((screen.width - cardW) / 2.0).clamp(minX, maxX),
          st.phase == ReplayPhase.waitingTester
              ? math.max(minY, screen.height - pad.bottom - 336.0)
                  .clamp(minY, maxY)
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
                Positioned(
                  left: pos.dx,
                  top: pos.dy,
                  width: _compact ? null : cardW,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: widget.engine.dispatchingPointer,
                    builder: (_, bool dispatching, Widget? child) {
                      return IgnorePointer(
                        ignoring: dispatching,
                        child: child,
                      );
                    },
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
                                    horizontal: 10,
                                    vertical: 6,
                                  )
                                : const EdgeInsets.fromLTRB(11, 6, 11, 9),
                            decoration: BoxDecoration(
                              color: AutoTestColors.darkGlass
                                  .withValues(alpha: 0.92),
                              borderRadius:
                                  BorderRadius.circular(_compact ? 99 : 18),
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
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: math.max(
                                  120.0,
                                  screen.height - pad.top - pad.bottom - 24.0,
                                ),
                              ),
                              child: _compact
                                  ? ReplayCompactPill(
                                      state: st,
                                      onExpand: () =>
                                          setState(() => _compact = false),
                                      onStop: widget.engine.stop,
                                    )
                                  : SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                      Center(
                                        child: Container(
                                          width: 36,
                                          height: 3.5,
                                          margin:
                                              const EdgeInsets.only(bottom: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.32),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                        ),
                                      ),
                                      if (st.phase == ReplayPhase.running)
                                        ReplayRunningCard(
                                          state: st,
                                          onCollapse: () =>
                                              setState(() => _compact = true),
                                          onStop: widget.engine.stop,
                                          pace: widget.engine.pace,
                                          paused: widget.engine.paused,
                                          pauseOnFailure:
                                              widget.engine.pauseOnFailure,
                                          strictMatch:
                                              widget.engine.strictMatch,
                                          failureNotice:
                                              widget.engine.failureNotice,
                                          healSuggestionLabel:
                                              widget.engine.healSuggestionLabel,
                                          onFailureChoice:
                                              widget.engine.resolveFailure,
                                          pendingInputPrompt:
                                              widget.engine.pendingInputPrompt,
                                          onInputPromptChoice:
                                              widget.engine.resolveInputPrompt,
                                        )
                                      else if (st.phase ==
                                          ReplayPhase.waitingStartScreen)
                                        ReplayWaitingStartCard(
                                          state: st,
                                          onRunNow: widget
                                              .engine.continueFromCurrentScreen,
                                          onSkip: widget.engine.skipWaitingCase,
                                          onStop: widget.engine.stop,
                                        )
                                      else if (st.phase ==
                                          ReplayPhase.waitingTester)
                                        ReplayVerdictCard(
                                          state: st,
                                          onCollapse: () =>
                                              setState(() => _compact = true),
                                          onStop: widget.engine.stop,
                                          onPassed: () =>
                                              widget.engine.submitVerdict(
                                            verdict: SavedCaseStatus.passed,
                                          ),
                                          onFailed: () async {
                                            final SavedTestCaseModel? c =
                                                st.currentCase;
                                            if (c != null) {
                                              await widget.onReportFailedCase(
                                                c,
                                                st,
                                              );
                                            }
                                          },
                                          onRerun: widget.engine.rerunCurrent,
                                          onSkip: () =>
                                              widget.engine.submitVerdict(
                                            verdict: SavedCaseStatus.untested,
                                          ),
                                        )
                                      else
                                        ReplayCompletedCard(
                                          state: st,
                                          onCollapse: () =>
                                              setState(() => _compact = true),
                                          onRerunFailed:
                                              widget.engine.startQueue,
                                          onSendSummary:
                                              widget.onSendSummary == null
                                                  ? null
                                                  : () =>
                                                      widget.onSendSummary!(st),
                                          onExportCsv:
                                              widget.onExportCsv == null
                                                  ? null
                                                  : () =>
                                                      widget.onExportCsv!(st),
                                          onClose: widget.engine.stop,
                                        ),
                                      ],
                                    ),
                                  ),
                            ),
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
}
