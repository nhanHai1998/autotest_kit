part of 'autotest_floating_overlay.dart';

extension _OverlayAssertPinActions on _AutoTestFloatingOverlayState {
  Future<void> _openAssertPinMap() async {
    AutoTestKit.recorder.isAssertPinMode.value = true;
    AutoTestKit.recorder.setPaused(true);
    _setState(() {
      _isExpanded = false;
      _isDocked = true;
      _isOverlaySheetOpen = true;
      _assertPinnedCount = 0;
      _assertPinnedSignatures.clear();
    });
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      final String route = AutoTestKit.recorder.currentRoute;
      final List<VisualKeyItem> items =
          await AutoTestKit.recorder.captureVisualKeyItemsAsync();
      if (!mounted) return;
      _setState(() {
        _assertMapRoute = route;
        _assertMapItems = items;
        _isAssertMapOpen = true;
      });
    } catch (e) {
      AutoTestKit.recorder.isAssertPinMode.value = false;
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          _isAssertMapOpen = false;
          _isOverlaySheetOpen = false;
        });
        _showQuickToast('Không mở được Ghim kiểm tra: $e');
      }
    }
  }

  Future<void> _rescanAssertPinMap() async {
    _setState(() => _isAssertMapOpen = false);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      final String route = AutoTestKit.recorder.currentRoute;
      final List<VisualKeyItem> items =
          await AutoTestKit.recorder.captureVisualKeyItemsAsync();
      if (!mounted) return;
      _setState(() {
        _assertMapRoute = route;
        _assertMapItems = items;
        _isAssertMapOpen = true;
      });
    } catch (e) {
      AutoTestKit.recorder.isAssertPinMode.value = false;
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          _isAssertMapOpen = false;
          _isOverlaySheetOpen = false;
        });
        _showQuickToast('Quét lại Ghim kiểm tra thất bại: $e');
      }
    }
  }

  void _closeAssertPinMap() {
    AutoTestKit.recorder.isAssertPinMode.value = false;
    AutoTestKit.recorder.setPaused(false);
    final int count = _assertPinnedCount;
    _setState(() {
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
      _setState(() {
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
      _setState(() {
        _assertPinnedCount++;
        _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(item));
      });
      return;
    }

    // Temporarily hide map boxes while the bottom sheet is open, then return
    // straight back to the visual map so QA can pin multiple fields continuously!
    _setState(() => _isAssertMapOpen = false);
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
            _setState(() {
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
          _setState(() {
            _assertPinnedCount++;
            _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(item));
          });
        }
      }
    } finally {
      if (mounted && AutoTestKit.recorder.isAssertPinMode.value) {
        _setState(() => _isAssertMapOpen = true);
      }
    }
  }

  void _cancelVisualFormula() {
    _setState(() {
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

    _setState(() {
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

  Future<void> _openAssertRuleSheet(Offset globalPosition) async {
    AutoTestKit.recorder.isAssertPinMode.value = false;
    final SemanticsHitResult? hit = SemanticsHitTester.hitTest(globalPosition);
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) {
      AutoTestKit.recorder.addAssertStep(hit: hit);
      return;
    }
    AutoTestKit.recorder.setPaused(true);
    _setState(() => _isOverlaySheetOpen = true);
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
        _setState(() => _isOverlaySheetOpen = false);
      }
    }
  }
}
