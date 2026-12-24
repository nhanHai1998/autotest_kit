import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/views/api_inspector/api_inspector_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/saved_cases_src.dart';
import 'package:autotest_kit/src/presentation/views/session_review/session_review_src.dart';
import 'package:autotest_kit/src/presentation/views/settings/settings_src.dart';
import 'package:autotest_kit/src/presentation/views/overlay/overlay_report_helpers.dart';
import 'package:autotest_kit/src/presentation/views/overlay/widgets/widgets_src.dart';

/// Root wrapper providing clean [RepaintBoundary] capture, root interaction
/// [Listener], and a draggable edge-docked control handle.
class AutoTestFloatingOverlay extends StatefulWidget {
  const AutoTestFloatingOverlay({
    super.key,
    required this.child,
    this.navigatorKey,
  });

  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<AutoTestFloatingOverlay> createState() =>
      _AutoTestFloatingOverlayState();
}

class _AutoTestFloatingOverlayState extends State<AutoTestFloatingOverlay> {
  static const double _bubbleSize = 46.0;
  static const double _dockedWidth = 20.0;
  static const double _dockedHeight = 56.0;

  double _yFraction = 0.24;
  bool _onRight = true;
  bool _isDocked = true;
  bool _isExpanded = false;
  bool _isOverlaySheetOpen = false;
  bool _isKeyXrayOpen = false;
  List<VisualKeyItem> _xrayItems = const <VisualKeyItem>[];
  String _xrayRoute = '/';
  ScreenMapDiffModel? _xrayBaselineDiff;
  bool _isAssertMapOpen = false;
  List<VisualKeyItem> _assertMapItems = const <VisualKeyItem>[];
  String _assertMapRoute = '/';
  int _assertPinnedCount = 0;
  final Set<String> _assertPinnedSignatures = <String>{};
  SemanticsHitResult? _formulaTargetHit;
  VisualKeyItem? _formulaTargetItem;
  final List<VisualFormulaToken> _formulaTokens = <VisualFormulaToken>[];
  final Map<String, String> _formulaBadges = <String, String>{};
  final Set<int> _ignoredPointers = <int>{};
  String _toastMessage = '';
  Timer? _toastTimer;
  RecordedStepModel? _liveStepToast;
  Timer? _liveStepTimer;

  @override
  void initState() {
    super.initState();
    AutoTestKit.recorder.lastRecordedStep.addListener(_onStepRecorded);
  }

  void _onStepRecorded() {
    final RecordedStepModel? step = AutoTestKit.recorder.lastRecordedStep.value;
    if (!mounted ||
        step == null ||
        !AutoTestKit.recorder.isRecording.value ||
        _isOverlaySheetOpen ||
        step.actionType == RecordedActionType.routeChange) {
      return;
    }
    _liveStepTimer?.cancel();
    setState(() => _liveStepToast = step);
    _liveStepTimer = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) setState(() => _liveStepToast = null);
    });
  }

  @override
  void dispose() {
    AutoTestKit.recorder.lastRecordedStep.removeListener(_onStepRecorded);
    _toastTimer?.cancel();
    _liveStepTimer?.cancel();
    super.dispose();
  }

  void _showQuickToast(String message) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _toastMessage = '');
    });
  }

  Future<void> _openKeyXray() async {
    setState(() {
      _isExpanded = false;
      _isDocked = true;
      _isOverlaySheetOpen = true;
    });
    AutoTestKit.recorder.setPaused(true);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final String route = AutoTestKit.recorder.currentRoute;
    final List<VisualKeyItem> items =
        await AutoTestKit.recorder.captureVisualKeyItemsAsync();
    final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'xray_compare',
    );
    final ScreenMapDiffModel diff = AutoTestKit.baselineMaps.compare(snap);
    if (!mounted) return;
    setState(() {
      _xrayRoute = route;
      _xrayItems = items;
      _xrayBaselineDiff = diff;
      _isKeyXrayOpen = true;
    });
  }

  Future<void> _rescanKeyXray() async {
    setState(() => _isKeyXrayOpen = false);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final String route = AutoTestKit.recorder.currentRoute;
    final List<VisualKeyItem> items =
        await AutoTestKit.recorder.captureVisualKeyItemsAsync();
    final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'xray_compare',
    );
    final ScreenMapDiffModel diff = AutoTestKit.baselineMaps.compare(snap);
    if (!mounted) return;
    setState(() {
      _xrayRoute = route;
      _xrayItems = items;
      _xrayBaselineDiff = diff;
      _isKeyXrayOpen = true;
    });
  }

  Future<void> _saveCurrentScreenAsBaseline() async {
    final String route = _xrayRoute;
    final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'baseline_save',
    );
    await AutoTestKit.baselineMaps.saveBaseline(snap);
    if (!mounted) return;
    final ScreenMapDiffModel refreshed = AutoTestKit.baselineMaps.compare(snap);
    setState(() => _xrayBaselineDiff = refreshed);
    _showQuickToast(
      '✅ Đã lưu Bản chuẩn cho $route (${snap.keys.length} Key)!',
    );
  }

  Future<void> _openAssertPinMap() async {
    AutoTestKit.recorder.isAssertPinMode.value = true;
    AutoTestKit.recorder.setPaused(true);
    setState(() {
      _isExpanded = false;
      _isDocked = true;
      _isOverlaySheetOpen = true;
      _assertPinnedCount = 0;
      _assertPinnedSignatures.clear();
    });
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final String route = AutoTestKit.recorder.currentRoute;
    final List<VisualKeyItem> items =
        await AutoTestKit.recorder.captureVisualKeyItemsAsync();
    if (!mounted) return;
    setState(() {
      _assertMapRoute = route;
      _assertMapItems = items;
      _isAssertMapOpen = true;
    });
  }

  Future<void> _rescanAssertPinMap() async {
    setState(() => _isAssertMapOpen = false);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final String route = AutoTestKit.recorder.currentRoute;
    final List<VisualKeyItem> items =
        await AutoTestKit.recorder.captureVisualKeyItemsAsync();
    if (!mounted) return;
    setState(() {
      _assertMapRoute = route;
      _assertMapItems = items;
      _isAssertMapOpen = true;
    });
  }

  void _closeAssertPinMap() {
    AutoTestKit.recorder.isAssertPinMode.value = false;
    AutoTestKit.recorder.setPaused(false);
    final int count = _assertPinnedCount;
    setState(() {
      _isAssertMapOpen = false;
      _isOverlaySheetOpen = false;
    });
    if (count > 0) {
      _showQuickToast('✅ Đã ghim $count bước kiểm tra vào hành trình!');
    }
  }

  Future<void> _pickAssertItemFromMap(VisualKeyItem item) async {
    // When Excel-style Visual Formula mode is active, tapping any cell appends
    // it straight into the expression as v1, v2, ... (zero modal sheet!).
    if (_formulaTargetHit != null) {
      final int cellIdx =
          _formulaTokens.where((VisualFormulaToken t) => t.isCell).length + 1;
      final String varName = 'v$cellIdx';
      final String shortVal =
          item.displayText.isNotEmpty ? item.displayText : varName;
      setState(() {
        _formulaTokens.add(
          VisualFormulaToken(
            exprToken: varName,
            displayLabel: '$varName ($shortVal)',
            cellItem: item,
            varName: varName,
          ),
        );
        _formulaBadges[AssertPinMapOverlay.signatureOf(item)] = varName;
      });
      return;
    }

    final SemanticsHitResult hit = SemanticsHitResult(
      identifier: item.identifier,
      label: item.label,
      value: item.value,
      bounds: RecordedBoundsModel(
        left: item.rect.left,
        top: item.rect.top,
        right: item.rect.right,
        bottom: item.rect.bottom,
      ),
      area: item.rect.width * item.rect.height,
      isInteractive: item.isInteractive,
    );
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) {
      AutoTestKit.recorder.addAssertStep(hit: hit);
      setState(() {
        _assertPinnedCount++;
        _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(item));
      });
      return;
    }

    // Temporarily hide map boxes while the bottom sheet is open, then return
    // straight back to the visual map so QA can pin multiple fields continuously!
    setState(() => _isAssertMapOpen = false);
    try {
      final AssertRuleSelection? picked = await AssertRuleSheet.show(
        nav.context,
        hit: hit,
        route: _assertMapRoute,
        availableVariables: AutoTestKit.recorder.capturedVariables,
      );
      if (picked != null) {
        if (picked.startVisualFormula) {
          if (mounted) {
            setState(() {
              _formulaTargetHit = hit;
              _formulaTargetItem = item;
              _formulaTokens.clear();
              _formulaBadges
                ..clear()
                ..[AssertPinMapOverlay.signatureOf(item)] = 'KQ';
            });
          }
          return;
        }
        if (picked.isCaptureVar) {
          AutoTestKit.recorder.addCaptureVarStep(
            hit: hit,
            variableName: picked.variableName,
            note: picked.note,
          );
        } else {
          AutoTestKit.recorder.addAssertStep(
            hit: hit,
            rule: picked.rule,
            expectedValue: picked.expectedValue,
            note: picked.note,
          );
        }
        if (mounted) {
          setState(() {
            _assertPinnedCount++;
            _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(item));
          });
        }
      }
    } finally {
      if (mounted && AutoTestKit.recorder.isAssertPinMode.value) {
        setState(() => _isAssertMapOpen = true);
      }
    }
  }

  void _cancelVisualFormula() {
    setState(() {
      _formulaTargetHit = null;
      _formulaTargetItem = null;
      _formulaTokens.clear();
      _formulaBadges.clear();
    });
  }

  void _saveVisualFormula(String expression) {
    final SemanticsHitResult? target = _formulaTargetHit;
    final VisualKeyItem? targetItem = _formulaTargetItem;
    if (target == null || expression.trim().isEmpty) return;

    // Auto-record `captureVar` steps for every tapped cell (`v1`, `v2`, ...)
    // so replay reads fresh live values before evaluating the formula!
    for (final VisualFormulaToken tok in _formulaTokens) {
      if (tok.isCell && tok.cellItem != null) {
        final VisualKeyItem c = tok.cellItem!;
        final SemanticsHitResult cHit = SemanticsHitResult(
          identifier: c.identifier,
          label: c.label,
          value: c.value,
          bounds: RecordedBoundsModel(
            left: c.rect.left,
            top: c.rect.top,
            right: c.rect.right,
            bottom: c.rect.bottom,
          ),
          area: c.rect.width * c.rect.height,
          isInteractive: c.isInteractive,
        );
        AutoTestKit.recorder.addCaptureVarStep(
          hit: cHit,
          variableName: tok.varName,
        );
      }
    }

    AutoTestKit.recorder.addAssertStep(
      hit: target,
      rule: AssertRuleType.formula,
      expectedValue: expression.trim(),
      note: 'Công thức trực quan: $expression',
    );

    setState(() {
      _assertPinnedCount++;
      if (targetItem != null) {
        _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(targetItem));
      }
      _formulaTargetHit = null;
      _formulaTargetItem = null;
      _formulaTokens.clear();
      _formulaBadges.clear();
    });
    _showQuickToast('✅ Đã lưu công thức: $expression');
  }

  void _closeKeyXray() {
    AutoTestKit.recorder.setPaused(false);
    setState(() {
      _isKeyXrayOpen = false;
      _isOverlaySheetOpen = false;
    });
  }

  Future<void> _reportMissingKeysToDev(
    List<VisualKeyItem> missingItems,
  ) async {
    if (missingItems.isEmpty) {
      _showQuickToast('Màn hình này chưa phát hiện phần tử thiếu Key.');
      return;
    }
    final Size logicalSize = MediaQuery.sizeOf(context);
    final String device = OverlayReportHelpers.deviceSummary(context);
    final String route = _xrayRoute;
    final List<VisualKeyItem> keyedItems =
        _xrayItems.where((VisualKeyItem e) => e.hasKey).toList();

    // Hide X-Ray HUD briefly so the base app screenshot is crisp & unobstructed.
    setState(() => _isKeyXrayOpen = false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;

    final BugAnnotatorPage page =
        await OverlayReportHelpers.buildMissingKeysBugPage(
      logicalSize: logicalSize,
      device: device,
      route: route,
      missingItems: missingItems,
      keyedItems: keyedItems,
    );
    if (!mounted) return;

    try {
      await _pushPage<bool>(page);
    } finally {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        setState(() {
          _isKeyXrayOpen = false;
          _isOverlaySheetOpen = false;
        });
      }
    }
  }

  NavigatorState? _resolveNavigator(BuildContext context) {
    final NavigatorState? direct =
        widget.navigatorKey?.currentState ??
        Navigator.maybeOf(context, rootNavigator: true);
    if (direct != null) return direct;
    NavigatorState? found;
    void visitor(Element el) {
      if (found != null) return;
      if (el is StatefulElement && el.state is NavigatorState) {
        found = el.state as NavigatorState;
        return;
      }
      el.visitChildren(visitor);
    }

    context.visitChildElements(visitor);
    return found;
  }

  String _deviceSummary(BuildContext context) =>
      OverlayReportHelpers.deviceSummary(context);

  Future<T?> _pushPage<T>(Widget page) async {
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) return null;
    AutoTestKit.recorder.setPaused(true);
    setState(() {
      _isExpanded = false;
      _isOverlaySheetOpen = true;
    });
    try {
      return await nav.push<T>(MaterialPageRoute<T>(builder: (_) => page));
    } finally {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        setState(() => _isOverlaySheetOpen = false);
      }
    }
  }

  Future<void> _openBugReporter() async {
    final String route = AutoTestKit.recorder.currentRoute;
    final String device = _deviceSummary(context);

    setState(() => _isExpanded = false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    AutoTestKit.recorder.captureCurrentScreen(trigger: 'bug_report');
    final ui.Image? captured = await AutoTestScreenCapture.captureImage();
    if (!mounted) return;

    final bool? stopSessionAfterBug = await _pushPage<bool>(
      BugAnnotatorPage(
        capturedImage: captured,
        route: route,
        deviceSummary: device,
      ),
    );
    if (!mounted) return;
    if (stopSessionAfterBug == true && AutoTestKit.recorder.isRecording.value) {
      AutoTestKit.recorder.stopRecording();
      await _pushPage<void>(
        SessionReviewPage(deviceSummary: _deviceSummary(context)),
      );
    }
  }

  Future<void> _openAssertRuleSheet(Offset globalPosition) async {
    AutoTestKit.recorder.isAssertPinMode.value = false;
    final SemanticsHitResult? hit = SemanticsHitTester.hitTest(globalPosition);
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) {
      AutoTestKit.recorder.addAssertStep(hit: hit);
      return;
    }
    AutoTestKit.recorder.setPaused(true);
    setState(() => _isOverlaySheetOpen = true);
    try {
      final AssertRuleSelection? picked = await AssertRuleSheet.show(
        nav.context,
        hit: hit,
        route: AutoTestKit.recorder.currentRoute,
        availableVariables: AutoTestKit.recorder.capturedVariables,
      );
      if (picked != null) {
        if (picked.isCaptureVar) {
          AutoTestKit.recorder.addCaptureVarStep(
            hit: hit,
            variableName: picked.variableName,
            note: picked.note,
          );
        } else {
          AutoTestKit.recorder.addAssertStep(
            hit: hit,
            rule: picked.rule,
            expectedValue: picked.expectedValue,
            note: picked.note,
          );
        }
      }
    } finally {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        setState(() => _isOverlaySheetOpen = false);
      }
    }
  }

  Future<void> _openSavedCasesAndReplay() async {
    final SavedCasesPageResult? result =
        await _pushPage<SavedCasesPageResult>(const SavedCasesPage());
    if (!mounted || result == null) return;
    final CaseStudioForkRecordAction? fork = result.forkRecord;
    if (fork != null) {
      setState(() {
        _isExpanded = false;
        _isDocked = true;
      });
      _showQuickToast(
        fork.isInsertMode
            ? '➕ Chạy ${fork.prefixSteps.length} bước đầu rồi bật Ghi chèn (+${fork.suffixSteps.length} bước đuôi)...'
            : '🔀 Chạy ${fork.prefixSteps.length} bước đầu rồi bật Ghi rẽ nhánh...',
      );
      unawaited(
        AutoTestKit.replayer.replayUpToAndRecord(
          sourceCase: fork.sourceCase,
          prefixSteps: fork.prefixSteps,
          suffixSteps: fork.suffixSteps,
        ),
      );
      return;
    }
    if (result.replayCases.isEmpty) return;
    setState(() {
      _isExpanded = false;
      _isDocked = true;
    });
    unawaited(AutoTestKit.replayer.startQueue(result.replayCases));
  }

  Future<void> _reportFailedReplayedCase(
    SavedTestCaseModel testCase,
    ReplayState replayState,
  ) async {
    final String route = AutoTestKit.recorder.currentRoute;
    final String device = _deviceSummary(context);
    final BugAnnotatorPage page =
        await OverlayReportHelpers.buildFailedReplayBugPage(
      testCase: testCase,
      replayState: replayState,
      route: route,
      device: device,
    );
    if (!mounted) return;

    await _pushPage<bool>(page);
    if (!mounted) return;
    await AutoTestKit.replayer.submitVerdict(
      verdict: SavedCaseStatus.failed,
      note: replayState.stepFailures.isNotEmpty
          ? replayState.stepFailures.first
          : 'Tester xác nhận vẫn lỗi khi chạy lại',
    );
  }

  Future<void> _sendReplaySummaryToDiscord(ReplayState state) async {
    final String toast =
        await OverlayReportHelpers.sendReplaySummaryToDiscord(state);
    _showQuickToast(toast);
  }

  Future<void> _toggleRecording() async {
    if (AutoTestKit.recorder.isRecording.value) {
      AutoTestKit.recorder.stopRecording();
      await _pushPage(
        SessionReviewPage(deviceSummary: _deviceSummary(context)),
      );
    } else {
      AutoTestKit.recorder.startRecording();
      setState(() {
        _isExpanded = false;
        _isDocked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final EdgeInsets pad = MediaQuery.paddingOf(context);
    final double minY = pad.top + 12;
    final double maxY = math.max(minY, screen.height - pad.bottom - 72);
    final double top = minY + (maxY - minY) * _yFraction.clamp(0.0, 1.0);

    final bool isVerticalMobileBar = screen.width < 600;
    final double expandedTop = isVerticalMobileBar && _isExpanded
        ? top.clamp(minY, math.max(minY, screen.height - pad.bottom - 360))
        : top;

    return Stack(
      children: <Widget>[
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (PointerDownEvent e) {
            if (_ignoredPointers.contains(e.pointer) || _isOverlaySheetOpen) {
              _ignoredPointers.add(e.pointer);
              return;
            }
            AutoTestKit.recorder.handlePointerDown(
              e.position,
              pointer: e.pointer,
            );
          },
          onPointerMove: (PointerMoveEvent e) {
            if (_ignoredPointers.contains(e.pointer) || _isOverlaySheetOpen) {
              return;
            }
            AutoTestKit.recorder.handlePointerMove(
              e.position,
              pointer: e.pointer,
            );
          },
          onPointerUp: (PointerUpEvent e) {
            if (_ignoredPointers.remove(e.pointer) || _isOverlaySheetOpen) {
              return;
            }
            if (AutoTestKit.recorder.isRecording.value &&
                AutoTestKit.recorder.isAssertPinMode.value) {
              unawaited(_openAssertRuleSheet(e.position));
              return;
            }
            AutoTestKit.recorder.handlePointerUp(
              e.position,
              pointer: e.pointer,
            );
          },
          onPointerCancel: (PointerCancelEvent e) {
            _ignoredPointers.remove(e.pointer);
            AutoTestKit.recorder.handlePointerCancel(pointer: e.pointer);
          },
          child: RepaintBoundary(
            key: AutoTestScreenCapture.boundaryKey,
            child: widget.child,
          ),
        ),
        if (_liveStepToast != null &&
            _toastMessage.isEmpty &&
            !_isOverlaySheetOpen)
          OverlayLiveStepBanner(
            step: _liveStepToast!,
            topOffset: pad.top + 8,
          ),
        if (_toastMessage.isNotEmpty)
          OverlayQuickToastBanner(
            message: _toastMessage,
            topOffset: pad.top + 8,
          ),
        ValueListenableBuilder<bool>(
          valueListenable: AutoTestKit.recorder.isAssertPinMode,
          builder: (_, bool pinMode, __) {
            if (!pinMode || _isAssertMapOpen || _isOverlaySheetOpen) {
              return const SizedBox.shrink();
            }
            return OverlayAssertPinHintBanner(topOffset: pad.top + 8);
          },
        ),
        if (_isAssertMapOpen)
          AssertPinMapOverlay(
            route: _assertMapRoute,
            items: _assertMapItems,
            pinnedCount: _assertPinnedCount,
            pinnedSignatures: _assertPinnedSignatures,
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
                      setState(() {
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
                      setState(() {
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
          ),
        ReplayHudOverlay(
          engine: AutoTestKit.replayer,
          onReportFailedCase: _reportFailedReplayedCase,
          onSendSummary: _sendReplaySummaryToDiscord,
        ),
        if (_isKeyXrayOpen)
          KeyXrayOverlay(
            route: _xrayRoute,
            items: _xrayItems,
            isRecording: AutoTestKit.recorder.isRecording.value,
            baselineDiff: _xrayBaselineDiff,
            onSaveBaseline: () => unawaited(_saveCurrentScreenAsBaseline()),
            onRescan: () => unawaited(_rescanKeyXray()),
            onClose: _closeKeyXray,
            onReportMissingKeys: (List<VisualKeyItem> missing) =>
                unawaited(_reportMissingKeysToDev(missing)),
          ),
        if (!_isOverlaySheetOpen)
          Positioned(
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
                  AutoTestKit.savedCases.cases,
                  AutoTestKit.replayer.state,
                ]),
                builder: (BuildContext context, _) {
                  if (AutoTestKit.replayer.isActive) {
                    return const SizedBox.shrink();
                  }
                  final bool recording = AutoTestKit.recorder.isRecording.value;
                  final int steps = AutoTestKit.recorder.stepCount.value;
                  final int apiErrs =
                      AutoTestKit.apiInspector.apiErrorCount.value;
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
                      onCollapse: () => setState(() {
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
                          final int remaining =
                              AutoTestKit.recorder.steps.length;
                          _showQuickToast(
                            '↩ Đã hoàn tác Bước #${removed.stepIndex}: '
                            '${removed.humanAction} (còn $remaining bước)',
                          );
                        }
                        setState(() {});
                      },
                      onOpenSettings: () => unawaited(
                        _pushPage(const AutoTestSettingsPage()),
                      ),
                    );
                  }

                  return GestureDetector(
                    onTap: () => setState(() {
                      _isDocked = false;
                      _isExpanded = true;
                    }),
                    onHorizontalDragEnd: (DragEndDetails d) {
                      final double vx = d.primaryVelocity ?? 0;
                      setState(() {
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
                      setState(() {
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
                            width: _dockedWidth,
                            height: _dockedHeight,
                            isRightSide: _onRight,
                            recording: recording,
                            hasApiError: apiErrs > 0,
                            hasPayloadError: dataErrs > 0,
                          )
                        : FloatingBubbleBadge(
                            size: _bubbleSize,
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
          ),
      ],
    );
  }
}
