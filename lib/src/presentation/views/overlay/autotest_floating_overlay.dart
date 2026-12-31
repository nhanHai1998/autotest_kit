import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/config/config_src.dart';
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

part 'overlay_assert_pin_actions.dart';
part 'overlay_floating_control_builder.dart';
part 'overlay_navigation_actions.dart';
part 'overlay_xray_actions.dart';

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
  final Set<String> _assertFailedSignatures = <String>{};
  final Map<String, String> _standaloneVariables = <String, String>{};
  String _stickyWhenCondition = '';
  SemanticsHitResult? _formulaTargetHit;
  VisualKeyItem? _formulaTargetItem;
  final List<VisualFormulaToken> _formulaTokens = <VisualFormulaToken>[];
  final Map<String, String> _formulaBadges = <String, String>{};
  final Set<int> _ignoredPointers = <int>{};
  String _toastMessage = '';
  Timer? _toastTimer;
  RecordedStepModel? _liveStepToast;
  Timer? _liveStepTimer;
  bool _showScreenshotBanner = false;
  Timer? _screenshotBannerTimer;

  @override
  void initState() {
    super.initState();
    AutoTestKit.recorder.lastRecordedStep.addListener(_onStepRecorded);
    AutoTestKit.screenshotSignal.addListener(_onOsScreenshotCaptured);
  }

  void _setState(VoidCallback fn) => setState(fn);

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
    AutoTestKit.screenshotSignal.removeListener(_onOsScreenshotCaptured);
    _toastTimer?.cancel();
    _liveStepTimer?.cancel();
    _screenshotBannerTimer?.cancel();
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
            child: ValueListenableBuilder<double?>(
              valueListenable: AutoTestKit.textScaleOverride,
              builder: (BuildContext ctx, double? scale, Widget? child) {
                if (scale == null) return child!;
                final MediaQueryData mq = MediaQuery.of(ctx);
                return MediaQuery(
                  data: mq.copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                );
              },
              child: widget.child,
            ),
          ),
        ),
        if (_showScreenshotBanner && !_isOverlaySheetOpen)
          ScreenshotReportBanner(
            topOffset: pad.top + 8,
            onAnnotateAndSend: () {
              _dismissScreenshotBanner();
              unawaited(_openBugReporter(preferFreshScreenshot: true));
            },
            onDismiss: _dismissScreenshotBanner,
          ),
        if (_liveStepToast != null &&
            _toastMessage.isEmpty &&
            !_showScreenshotBanner &&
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
        if (_isAssertMapOpen) _buildAssertMapLayer(),
        ReplayHudOverlay(
          engine: AutoTestKit.replayer,
          onReportFailedCase: _reportFailedReplayedCase,
          onSendSummary: _sendReplaySummaryToDiscord,
          onExportCsv: _exportReplaySummaryCsv,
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
          _buildFloatingControl(
            context: context,
            screen: screen,
            minY: minY,
            maxY: maxY,
            top: top,
            expandedTop: expandedTop,
            isVerticalMobileBar: isVerticalMobileBar,
          ),
      ],
    );
  }
}
