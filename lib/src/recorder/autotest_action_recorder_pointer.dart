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
    _pointerDownAt = DateTime.now();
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
    final int heldMs = _pointerDownAt == null
        ? 0
        : DateTime.now().difference(_pointerDownAt!).inMilliseconds;
    _clearPointerSnapshot();

    if (alreadyCommitted) return;

    final Offset delta = globalPosition - down;
    final double distance = delta.distance;
    final double peakMove = distance > maxDisp ? distance : maxDisp;

    _inputTracker.observeNow();

    if (isAssertPinMode.value) {
      _inputTracker.flush();
      isAssertPinMode.value = false;
      pinAssertAt(globalPosition);
      return;
    }

    // Any drag >= 24px (fast or slow) is a real scroll/swipe, NEVER a tap.
    // The exact finger path (start/end % + duration) is stored so replay
    // scrolls the SAME list by the SAME amount instead of a fixed
    // screen-center swipe.
    if (distance >= 24) {
      _inputTracker.flush();
      _addStep(
        RecordedStepModel(
          stepIndex: _steps.length + 1,
          timestampIso: DateTime.now().toIso8601String(),
          actionType: RecordedActionType.swipe,
          route: downRoute,
          swipeDirection: _resolveSwipeDirection(delta),
          swipePane: _resolveSwipePane(down),
          swipePath: _buildSwipePath(
            from: down,
            to: globalPosition,
            durationMs: heldMs,
          ),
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
    final bool isUnlabeledArea = hit == null ||
        (hit.identifier.isEmpty && (hit.isRouteContainer || hit.label.isEmpty));
    // Taps on an in-app custom numeric keypad / overlay while an EditableText
    // remains focused must NOT flush intermediate keystrokes ("", "3", "30"...)
    // nor emit phantom `dismiss_overlay` steps. Wait until focus leaves or a
    // real semantic control is tapped to emit the single final input value.
    if (isUnlabeledArea && _inputTracker.hasFocusedField) {
      return;
    }

    _inputTracker.flush();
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
    final int? recordedIdx = _detectRecordedSiblingIndex(
      hit: hit,
      tapPosition: position,
    );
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
        recordedIndex: recordedIdx,
        bounds: hit?.bounds,
      ),
    );
  }

  /// Detects the 0-based visual index of [hit] among visible sibling widgets
  /// sharing the same generalized key pattern (e.g. `app_product_item_.*`).
  int? _detectRecordedSiblingIndex({
    required SemanticsHitResult? hit,
    required Offset? tapPosition,
  }) {
    final String id = hit?.identifier.trim() ?? '';
    if (id.isEmpty) return null;
    final String pattern = RecordedStepModel.generalizeItemKey(id);
    final bool isDynamic = pattern != id;
    final List<VisualKeyItem> allItems =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: false);
    final RegExp? regex = isDynamic
        ? RegExp('^(?:$pattern)\$', dotAll: true)
        : null;
    final List<VisualKeyItem> siblings = allItems.where((VisualKeyItem it) {
      if (it.identifier.isEmpty) return false;
      return regex != null ? regex.hasMatch(it.identifier) : it.identifier == id;
    }).toList();
    if (!isDynamic && siblings.length <= 1) return null;
    if (siblings.isEmpty) return null;
    siblings.sort((VisualKeyItem a, VisualKeyItem b) {
      final double dy = a.rect.top - b.rect.top;
      if (dy.abs() > 12.0) return dy.compareTo(0);
      return a.rect.left.compareTo(b.rect.left);
    });
    if (isDynamic) {
      final int exactIdx = siblings.indexWhere((VisualKeyItem s) => s.identifier == id);
      if (exactIdx >= 0) return exactIdx;
    }
    if (tapPosition == null) return 0;
    // For identical repeated keys, pick the sibling whose rect is closest to tapPosition.
    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < siblings.length; i++) {
      final double d = (siblings[i].rect.center - tapPosition).distance;
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  void _clearPointerSnapshot() {
    _activePointerId = null;
    _pointerDownPos = null;
    _pointerDownAt = null;
    _pointerMaxDisplacement = 0;
    _pointerDownHit = null;
    _pointerDownRoute = '';
    _pointerDownPointPct = '';
    _pointerDownKeyboardOpen = false;
    _tapCommittedDuringPointer = false;
  }
}
