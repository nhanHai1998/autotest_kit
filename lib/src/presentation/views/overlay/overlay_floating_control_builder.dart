part of 'autotest_floating_overlay.dart';

extension _OverlayFloatingControlBuilder on _AutoTestFloatingOverlayState {
  Widget _buildAssertMapLayer() {
    return AssertPinMapOverlay(
      route: _assertMapRoute,
      items: _assertMapItems,
      isRecording: AutoTestKit.recorder.isRecording.value,
      pinnedCount: _assertPinnedCount,
      pinnedSignatures: _assertPinnedSignatures,
      failedSignatures: _assertFailedSignatures,
      activeCondition: _stickyWhenCondition,
      onOpenCondition: () => unawaited(_openConditionBuilder()),
      onClearCondition: () => _setState(() => _stickyWhenCondition = ''),
      recentToastCount: AutoTestKit.toastHistory.entries.length,
      onOpenToasts: () => unawaited(_openToastPicker()),
      formulaBadges: _formulaBadges,
      topOverlayOverride: _formulaTargetHit == null
          ? null
          : VisualFormulaBar(
              targetLabel: _formulaTargetHit!.identifier.isNotEmpty
                  ? _formulaTargetHit!.identifier
                  : _formulaTargetHit!.label,
              targetValue: _formulaTargetHit!.value.isNotEmpty
                  ? _formulaTargetHit!.value
                  : _formulaTargetHit!.label,
              tokens: _formulaTokens,
              onInsertOperator: (String op) {
                _setState(() {
                  _formulaTokens.add(
                    VisualFormulaToken(
                      exprToken: op,
                      displayLabel: switch (op) {
                        '*' => '×',
                        '/' => '÷',
                        '-' => '−',
                        _ => op,
                      },
                    ),
                  );
                });
              },
              onBackspace: () {
                if (_formulaTokens.isEmpty) return;
                _setState(() {
                  final VisualFormulaToken removed =
                      _formulaTokens.removeLast();
                  if (removed.isCell && removed.cellItem != null) {
                    _formulaBadges.remove(
                      AssertPinMapOverlay.signatureOf(removed.cellItem!),
                    );
                  }
                });
              },
              onCancel: _cancelVisualFormula,
              onSave: _saveVisualFormula,
            ),
      onPickItem: (VisualKeyItem item) =>
          unawaited(_pickAssertItemFromMap(item)),
      onRescan: () => unawaited(_rescanAssertPinMap()),
      onDone: _closeAssertPinMap,
    );
  }

  Widget _buildFloatingControl({
    required BuildContext context,
    required Size screen,
    required double minY,
    required double maxY,
    required double top,
    required double expandedTop,
    required bool isVerticalMobileBar,
  }) {
    return Positioned(
      top: expandedTop,
      left: _onRight ? null : (_isDocked ? 0 : 8),
      right: _onRight ? (_isDocked ? 0 : 8) : null,
      child: Semantics(
        container: true,
        identifier: SemanticsHitTester.internalOverlayId,
        child: Listener(
          onPointerDown: (PointerDownEvent e) =>
              _ignoredPointers.add(e.pointer),
          onPointerUp: (PointerUpEvent e) =>
              Future<void>.microtask(() => _ignoredPointers.remove(e.pointer)),
          onPointerCancel: (PointerCancelEvent e) =>
              Future<void>.microtask(() => _ignoredPointers.remove(e.pointer)),
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              AutoTestKit.recorder.isRecording,
              AutoTestKit.recorder.stepCount,
              AutoTestKit.recorder.isAssertPinMode,
              AutoTestKit.apiInspector.apiErrorCount,
              AutoTestKit.apiInspector.payloadViolationCount,
              AutoTestKit.networkChaos,
              AutoTestKit.textScaleOverride,
              AutoTestKit.savedCases.cases,
              AutoTestKit.replayer.state,
            ]),
            builder: (BuildContext context, _) {
              if (AutoTestKit.replayer.isActive) {
                return const SizedBox.shrink();
              }
              final bool recording = AutoTestKit.recorder.isRecording.value;
              final int steps = AutoTestKit.recorder.stepCount.value;
              final int apiErrs = AutoTestKit.apiInspector.apiErrorCount.value;
              final int dataErrs =
                  AutoTestKit.apiInspector.payloadViolationCount.value;
              final List<SavedTestCaseModel> saved =
                  AutoTestKit.savedCases.cases.value;
              final int failedCases = saved
                  .where(
                    (SavedTestCaseModel c) =>
                        c.status == SavedCaseStatus.failed,
                  )
                  .length;

              if (_isExpanded) {
                return MiniControlBar(
                  vertical: isVerticalMobileBar,
                  dockedOnRight: _onRight,
                  recording: recording,
                  steps: steps,
                  pendingSuffixCount: AutoTestKit.recorder.pendingSuffixCount,
                  apiErrs: apiErrs,
                  dataErrs: dataErrs,
                  savedCaseCount: saved.length,
                  failedCaseCount: failedCases,
                  assertPinMode: AutoTestKit.recorder.isAssertPinMode.value,
                  hasActiveCondition: _stickyWhenCondition.isNotEmpty,
                  onOpenCondition: () => unawaited(_openConditionBuilder()),
                  networkChaosSummary: AutoTestKit.networkChaos.summaryLabel,
                  onOpenNetworkChaos: () => unawaited(_openNetworkChaosSheet()),
                  textScaleOverride: AutoTestKit.textScaleOverride.value,
                  onCycleTextScale: () {
                    final double? next = AutoTestKit.cycleTextScaleOverride();
                    _showQuickToast(
                      next == null
                          ? '🔤 Đã đưa cỡ chữ UI về mặc định (1.0x)'
                          : '🔤 Đang giả lập cỡ chữ hệ thống ${next}x',
                    );
                  },
                  customInspectors: AutoTestKit.config.customInspectors,
                  onOpenCustomInspector: (AutoTestCustomInspector insp) =>
                      unawaited(_pushPage(insp.builder(context))),
                  onCollapse: () => _setState(() {
                    _isExpanded = false;
                    _isDocked = true;
                  }),
                  onToggleRecord: () => unawaited(_toggleRecording()),
                  onOpenSavedCases: () =>
                      unawaited(_openSavedCasesAndReplay()),
                  onReportBug: () => unawaited(_openBugReporter()),
                  onOpenApiLog: () => unawaited(
                    _pushPage(
                      ApiLogInspectorPage(
                        deviceSummary: _deviceSummary(context),
                      ),
                    ),
                  ),
                  onToggleAssertPin: () {
                    if (AutoTestKit.recorder.isAssertPinMode.value) {
                      _closeAssertPinMap();
                    } else {
                      unawaited(_openAssertPinMap());
                    }
                  },
                  onScanScreen: () => unawaited(_openKeyXray()),
                  onUndo: () {
                    final RecordedStepModel? removed =
                        AutoTestKit.recorder.undoLastActionStep();
                    if (removed == null) {
                      _showQuickToast('Chưa có bước nào để hoàn tác');
                    } else {
                      final int remaining = AutoTestKit.recorder.steps.length;
                      _showQuickToast(
                        '↩ Đã hoàn tác Bước #${removed.stepIndex}: '
                        '${removed.humanAction} (còn $remaining bước)',
                      );
                    }
                    _setState(() {});
                  },
                  onOpenSettings: () => unawaited(
                    _pushPage(const AutoTestSettingsPage()),
                  ),
                );
              }

              return GestureDetector(
                onTap: () => _setState(() {
                  _isDocked = false;
                  _isExpanded = true;
                }),
                onHorizontalDragEnd: (DragEndDetails d) {
                  final double vx = d.primaryVelocity ?? 0;
                  _setState(() {
                    if (_onRight) {
                      if (vx < -120) {
                        _isDocked = false;
                        _isExpanded = true;
                      } else if (vx > 120) {
                        _isDocked = true;
                        _isExpanded = false;
                      }
                    } else {
                      if (vx > 120) {
                        _isDocked = false;
                        _isExpanded = true;
                      } else if (vx < -120) {
                        _isDocked = true;
                        _isExpanded = false;
                      }
                    }
                  });
                },
                onPanUpdate: (DragUpdateDetails d) {
                  _setState(() {
                    final double nextY =
                        (top + d.delta.dy - minY) / math.max(1.0, maxY - minY);
                    _yFraction = nextY.clamp(0.0, 1.0);
                    if (!_isDocked) {
                      _onRight = d.globalPosition.dx > screen.width / 2;
                    }
                  });
                },
                child: _isDocked
                    ? DockedEdgeHandle(
                        width: _AutoTestFloatingOverlayState._dockedWidth,
                        height: _AutoTestFloatingOverlayState._dockedHeight,
                        isRightSide: _onRight,
                        recording: recording,
                        hasApiError: apiErrs > 0,
                        hasPayloadError: dataErrs > 0,
                      )
                    : FloatingBubbleBadge(
                        size: _AutoTestFloatingOverlayState._bubbleSize,
                        recording: recording,
                        steps: steps,
                        apiErrs: apiErrs,
                        dataErrs: dataErrs,
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}
