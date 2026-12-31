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
      _assertFailedSignatures.clear();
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
    final bool isRecording = AutoTestKit.recorder.isRecording.value;
    AutoTestKit.recorder.isAssertPinMode.value = false;
    AutoTestKit.recorder.setPaused(false);
    final int count = _assertPinnedCount;
    final int failed = _assertFailedSignatures.length;
    _setState(() {
      _isAssertMapOpen = false;
      _isOverlaySheetOpen = false;
    });
    if (isRecording && count > 0) {
      _showQuickToast('✅ Đã ghim $count bước kiểm tra vào hành trình!');
    } else if (!isRecording && (count > 0 || failed > 0)) {
      _showQuickToast(
        failed > 0
            ? '🔍 Kiểm tra nhanh: $count đạt, $failed lỗi'
            : '✅ Kiểm tra nhanh: $count/$count mục đều đạt!',
      );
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
      isTextField: item.isTextField,
      toggleState: item.toggleState,
    );
    final bool isRecording = AutoTestKit.recorder.isRecording.value;
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) {
      if (isRecording) {
        AutoTestKit.recorder.addAssertStep(hit: hit);
      }
      _setState(() {
        _assertPinnedCount++;
        _assertPinnedSignatures.add(AssertPinMapOverlay.signatureOf(item));
      });
      return;
    }

    // Temporarily hide map boxes while the bottom sheet is open, then return
    // straight back to the visual map so QA can pin/validate continuously!
    bool openingBugReporter = false;
    _setState(() => _isAssertMapOpen = false);
    try {
      final Map<String, String> availableVars = <String, String>{
        ..._standaloneVariables,
        ...AutoTestKit.recorder.capturedVariables,
      };
      final AssertRuleSelection? picked = await AssertRuleSheet.show(
        nav.context,
        hit: hit,
        route: _assertMapRoute,
        availableVariables: availableVars,
        apiEntries: AutoTestKit.apiInspector.entries,
        initialWhenCondition: _stickyWhenCondition,
        isRecording: isRecording,
      );
      if (picked != null) {
        if (picked.startInputBoundary) {
          if (!mounted) return;
          final InputBoundarySheetAction? boundaryRes =
              await InputBoundaryReportSheet.show(
            nav.context,
            targetItem: item,
          );
          if (boundaryRes != null && boundaryRes.reportAsBug && mounted) {
            openingBugReporter = true;
            _openValidationBugReport(
              title:
                  'Lỗi validate ô nhập: ${item.identifier.isNotEmpty ? item.identifier : item.displayText}',
              description: boundaryRes.bugNote,
            );
          }
          return;
        }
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
        final String sig = AssertPinMapOverlay.signatureOf(item);
        if (!picked.isCaptureVar) {
          _stickyWhenCondition = picked.whenCondition.trim();
        }
        if (isRecording) {
          if (picked.isCaptureVar) {
            AutoTestKit.recorder.addCaptureVarStep(
              hit: hit,
              variableName: picked.variableName,
              note: picked.note,
            );
            _standaloneVariables[picked.variableName] = picked.expectedValue;
          } else {
            AutoTestKit.recorder.addAssertStep(
              hit: hit,
              rule: picked.rule,
              expectedValue: picked.expectedValue,
              whenCondition: picked.whenCondition,
              note: picked.note,
            );
          }
          if (mounted) {
            _setState(() {
              _assertPinnedCount++;
              _assertPinnedSignatures.add(sig);
            });
          }
        } else {
          if (picked.isCaptureVar) {
            _standaloneVariables[picked.variableName] = picked.expectedValue;
            if (mounted) {
              _setState(() {
                _assertPinnedCount++;
                _assertPinnedSignatures.add(sig);
              });
              _showQuickToast(
                '📌 Đã nhớ ${picked.variableName} = "${picked.expectedValue}" (dùng xuyên màn / qua Logout)',
              );
            }
            return;
          }
          final bool passed = picked.liveEvaluation?.passed ?? true;
          final String msg = picked.liveEvaluation?.message ?? 'Đã kiểm tra';
          if (picked.reportAsBug && mounted) {
            openingBugReporter = true;
            _openValidationBugReport(
              title:
                  'Sai chỉ số/validate: ${item.identifier.isNotEmpty ? item.identifier : item.displayText}',
              description:
                  '${picked.whenCondition.isNotEmpty ? 'Điều kiện: ${picked.whenCondition}\n' : ''}'
                  'Quy tắc: ${picked.rule.labelVi} (${picked.expectedValue})\nKết quả: $msg',
            );
            return;
          }
          if (mounted) {
            _setState(() {
              if (passed) {
                _assertPinnedCount++;
                _assertPinnedSignatures.add(sig);
                _assertFailedSignatures.remove(sig);
              } else {
                _assertFailedSignatures.add(sig);
                _assertPinnedSignatures.remove(sig);
              }
            });
            _showQuickToast(passed ? '✅ $msg' : '❌ $msg');
          }
        }
      }
    } finally {
      if (!openingBugReporter &&
          mounted &&
          AutoTestKit.recorder.isAssertPinMode.value) {
        _setState(() => _isAssertMapOpen = true);
      }
    }
  }

  Future<void> _openToastPicker() async {
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) return;
    final bool isRecording = AutoTestKit.recorder.isRecording.value;
    _setState(() => _isAssertMapOpen = false);
    try {
      final AssertToastSelection? picked = await AssertToastPickerSheet.show(
        nav.context,
        toasts: AutoTestKit.toastHistory.entries,
        isRecording: isRecording,
        initialWhenCondition: _stickyWhenCondition,
      );
      if (picked != null && mounted) {
        if (isRecording) {
          final SemanticsHitResult toastHit = SemanticsHitResult(
            identifier: 'toast:${picked.toastType}',
            label: picked.expectedText,
            value: picked.expectedText,
            bounds: const RecordedBoundsModel(
              left: 0,
              top: 0,
              right: 0,
              bottom: 0,
            ),
            area: 0,
          );
          AutoTestKit.recorder.addAssertStep(
            hit: toastHit,
            rule: AssertRuleType.toast,
            expectedValue: picked.expectedText,
            whenCondition: picked.whenCondition,
            note: 'Kiểm tra Toast (${picked.toastType}): ${picked.expectedText}',
          );
        }
        _setState(() => _assertPinnedCount++);
        _showQuickToast(
          isRecording
              ? '🔔 Đã ghim kiểm tra Toast: "${picked.expectedText}"'
              : '✅ Đã xác nhận Toast: "${picked.expectedText}"',
        );
      }
    } finally {
      if (mounted && AutoTestKit.recorder.isAssertPinMode.value) {
        _setState(() => _isAssertMapOpen = true);
      }
    }
  }

  void _openValidationBugReport({
    required String title,
    required String description,
  }) {
    AutoTestKit.recorder.isAssertPinMode.value = false;
    AutoTestKit.recorder.setPaused(false);
    AutoTestKit.savePendingBugDraft(
      BugReportDraftModel(
        route: _assertMapRoute,
        title: title,
        description: description,
        expectedBehavior: '',
        category: BugCategory.wrongCalculation,
        severity: BugSeverity.medium,
        capturedImage: null,
        includeScreenshot: true,
        strokes: const <AnnotationStroke>[],
        selectedApiSeqs: const <int>{},
        highlightedFields: const <HighlightedFieldModel>[],
        step: 0,
      ),
    );
    _setState(() {
      _isAssertMapOpen = false;
      _isOverlaySheetOpen = false;
    });
    unawaited(_openBugReporter(preferFreshScreenshot: true));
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

  Future<void> _openConditionBuilder() async {
    final NavigatorState? nav = _resolveNavigator(context);
    if (nav == null) return;
    final bool wasAssertOpen = _isAssertMapOpen;
    AutoTestKit.recorder.setPaused(true);
    _setState(() {
      _isExpanded = false;
      _isDocked = true;
      _isOverlaySheetOpen = true;
      if (wasAssertOpen) _isAssertMapOpen = false;
    });
    try {
      final List<VisualKeyItem> snapshotItems =
          wasAssertOpen && _assertMapItems.isNotEmpty
              ? _assertMapItems
              : await AutoTestKit.recorder.captureVisualKeyItemsAsync();
      if (!mounted) return;
      final String? updated = await ConditionBuilderSheet.show(
        nav.context,
        initialCondition: _stickyWhenCondition,
        availableVariables: AutoTestKit.recorder.capturedVariables,
        apiEntries: AutoTestKit.apiInspector.entries,
        preCapturedScreenItems: snapshotItems,
      );
      if (updated != null && mounted) {
        _setState(() => _stickyWhenCondition = updated);
        _showQuickToast(
          updated.isEmpty
              ? 'Đã tắt điều kiện NẾU → THÌ'
              : '🔀 Đã bật điều kiện NẾU → THÌ (áp dụng cho các bước Kiểm tra tiếp theo)',
        );
      }
    } finally {
      if (!wasAssertOpen) AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          if (wasAssertOpen) {
            _isAssertMapOpen = true;
          } else {
            _isOverlaySheetOpen = false;
          }
        });
      }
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
