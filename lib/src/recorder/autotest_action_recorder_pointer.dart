part of 'autotest_action_recorder.dart';

extension _ActionRecorderPointer on AutoTestActionRecorder {
  void _recordRouteChange(String routeName) {
    if (routeName.isEmpty) return;
    if (isPaused.value) return;
    final String previousRoute = _currentRoute;
    _currentRoute = routeName;
    _routeChangeSeq++;
    if (!isRecording.value) return;
    _inputTracker.observeNow();
    _inputTracker.flush();
    // Commit pending pointerDown tap BEFORE recording routeChange so
    // navigation steps stay strictly chronological: [tap] -> [routeChange].
    if (_pointerDownPos != null &&
        _pointerMaxDisplacement < 18.0 &&
        !_tapCommittedDuringPointer &&
        !isAssertPinMode.value) {
      _commitTapStep(
        hit: _pointerDownHit,
        route: _pointerDownRoute.isNotEmpty ? _pointerDownRoute : previousRoute,
        pointPct: _pointerDownPointPct,
        keyboardOpen: _pointerDownKeyboardOpen,
        position: _pointerDownPos,
      );
      _tapCommittedDuringPointer = true;
    }
    if (_steps.isNotEmpty &&
        _steps.last.actionType == RecordedActionType.routeChange &&
        _steps.last.route == routeName) {
      return;
    }
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.routeChange,
        route: routeName,
      ),
    );
    _scheduleAutoScreenSnapshot(trigger: 'auto_route');
  }

  void _handlePointerDown(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    if (_activePointerId != null &&
        pointer != null &&
        pointer != _activePointerId) {
      return;
    }
    _inputTracker.observeNow();
    _activePointerId = pointer;
    _pointerDownPos = globalPosition;
    _pointerMaxDisplacement = 0;
    _pointerDownRoute = currentRoute;
    _pointerDownPointPct = _toPercentPoint(globalPosition);
    _pointerDownKeyboardOpen = _isKeyboardOpen();
    _pointerDownHit = SemanticsHitTester.hitTest(globalPosition);
    _tapCommittedDuringPointer = false;
  }

  void _handlePointerMove(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    final Offset? down = _pointerDownPos;
    if (down == null) return;
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    final double disp = (globalPosition - down).distance;
    if (disp > _pointerMaxDisplacement) {
      _pointerMaxDisplacement = disp;
    }
  }

  void _handlePointerCancel({int? pointer}) {
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    _clearPointerSnapshot();
  }

  void _handlePointerUp(Offset globalPosition, {int? pointer}) {
    if (!isRecording.value || isPaused.value) return;
    if (pointer != null &&
        _activePointerId != null &&
        pointer != _activePointerId) {
      return;
    }
    final Offset? down = _pointerDownPos;
    if (down == null) {
      // Never fabricate a phantom tap from an orphan PointerUp (e.g. a touch
      // that started on the floating AutoTest overlay or before recording).
      _clearPointerSnapshot();
      return;
    }
    final SemanticsHitResult? downHit = _pointerDownHit;
    final String downRoute =
        _pointerDownRoute.isNotEmpty ? _pointerDownRoute : currentRoute;
    final String downPointPct = _pointerDownPointPct.isNotEmpty
        ? _pointerDownPointPct
        : _toPercentPoint(globalPosition);
    final bool downKeyboardOpen = _pointerDownKeyboardOpen;
    final bool alreadyCommitted = _tapCommittedDuringPointer;
    final double maxDisp = _pointerMaxDisplacement;
    _clearPointerSnapshot();

    if (alreadyCommitted) return;

    final Offset delta = globalPosition - down;
    final double distance = delta.distance;
    final double peakMove = distance > maxDisp ? distance : maxDisp;

    _inputTracker.observeNow();
    _inputTracker.flush();

    if (isAssertPinMode.value) {
      isAssertPinMode.value = false;
      pinAssertAt(globalPosition);
      return;
    }

    // Any drag >= 48px (fast or slow) is a scroll/swipe, NEVER a tap.
    if (distance >= 48) {
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: DateTime.now().toIso8601String(),
          actionType: RecordedActionType.swipe,
          route: downRoute,
          swipeDirection: _resolveSwipeDirection(delta),
          swipePane: _resolveSwipePane(down),
        ),
      );
      return;
    }

    // Flutter cancels taps once pointer displacement crosses kTouchSlop (18px).
    // Short scroll nudges (18..47px) or drag-and-return gestures never trigger
    // InkWell/BaseTap onTap, so never record them as phantom taps!
    if (peakMove >= 18.0) {
      return;
    }

    final SemanticsHitResult? hit =
        downHit ?? SemanticsHitTester.hitTest(globalPosition);
    _commitTapStep(
      hit: hit,
      route: downRoute,
      pointPct: downPointPct,
      keyboardOpen: downKeyboardOpen,
      position: down,
    );
  }

  void _commitTapStep({
    required SemanticsHitResult? hit,
    required String route,
    required String pointPct,
    required bool keyboardOpen,
    Offset? position,
  }) {
    if (hit == null ||
        (hit.identifier.isEmpty &&
            (hit.isRouteContainer || hit.label.isEmpty))) {
      if (keyboardOpen) {
        _addStep(
          RecordedStepModel(
            stepIndex: _steps.length + 1,
            timestampIso: DateTime.now().toIso8601String(),
            actionType: RecordedActionType.dismissKeyboard,
            route: route,
            tapPointPercent: pointPct,
            note: 'Chạm vùng trống ẩn bàn phím',
          ),
        );
        return;
      }
      if (hit?.isRouteContainer == true) {
        _addStep(
          RecordedStepModel(
            stepIndex: _steps.length + 1,
            timestampIso: DateTime.now().toIso8601String(),
            actionType: RecordedActionType.dismissOverlay,
            route: route,
            fallbackLabel: hit!.label,
            tapPointPercent: pointPct,
            note: 'Chạm nền mờ / vùng trống đóng hộp thoại',
          ),
        );
        return;
      }
    }

    // Only keep screen-relative `tapPointPercent` for pure coordinate-only
    // steps (unkeyed icon with no text label). When a semantic key or text
    // target was matched, leave `tapPointPercent` empty so replay taps the
    // widget's own center / SemanticsAction instead of misinterpreting a
    // screen percentage as a widget-local relative point!
    final bool hasSemanticTarget =
        hit != null && (hit.identifier.isNotEmpty || hit.label.isNotEmpty);
    _addStep(
      RecordedStepModel(
        stepIndex: _steps.length + 1,
        timestampIso: DateTime.now().toIso8601String(),
        actionType: RecordedActionType.tap,
        route: route,
        semanticsId: hit?.identifier ?? '',
        fallbackLabel: hit?.label ?? '',
        textValue: hit?.value ?? '',
        missingTestId: hit == null || hit.identifier.isEmpty,
        tapPointPercent: hasSemanticTarget ? '' : pointPct,
        tapLocalPercent: hasSemanticTarget
            ? _toLocalPercent(position: position, bounds: hit.bounds)
            : '',
        bounds: hit?.bounds,
      ),
    );
  }

  String _toLocalPercent({
    required Offset? position,
    required RecordedBoundsModel bounds,
  }) {
    if (position == null || bounds.width <= 0 || bounds.height <= 0) return '';
    final double x =
        ((position.dx - bounds.left) / bounds.width * 100).clamp(0.0, 100.0);
    final double y =
        ((position.dy - bounds.top) / bounds.height * 100).clamp(0.0, 100.0);
    return '${x.toStringAsFixed(1)}%,${y.toStringAsFixed(1)}%';
  }

  void _clearPointerSnapshot() {
    _activePointerId = null;
    _pointerDownPos = null;
    _pointerMaxDisplacement = 0;
    _pointerDownHit = null;
    _pointerDownRoute = '';
    _pointerDownPointPct = '';
    _pointerDownKeyboardOpen = false;
    _tapCommittedDuringPointer = false;
  }

  String _resolveSwipePane(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    if (w < 600) return '';
    return logicalPos.dx < w * 0.5 ? 'left' : 'right';
  }

  String _toPercentPoint(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    final double h = view.physicalSize.height / dpr;
    if (w <= 0 || h <= 0) return '';
    final int xPct = ((logicalPos.dx / w) * 100).round().clamp(0, 100);
    final int yPct = ((logicalPos.dy / h) * 100).round().clamp(0, 100);
    return '$xPct%,$yPct%';
  }

  bool _isKeyboardOpen() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return false;
    return WidgetsBinding
            .instance.platformDispatcher.views.first.viewInsets.bottom >
        0;
  }

  String _resolveSwipeDirection(Offset delta) {
    if (delta.dx.abs() > delta.dy.abs()) {
      return delta.dx > 0 ? 'RIGHT' : 'LEFT';
    }
    return delta.dy > 0 ? 'DOWN' : 'UP';
  }
}
