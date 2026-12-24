part of 'saved_case_steps_sheet.dart';

/// "Bổ sung Key" & step bug reporting helpers for Case Studio.
extension _SavedCaseStepsSheetKeys on _SavedCaseStepsSheetState {
  Future<void> _reportSelectedSteps() async {
    final List<RecordedStepModel> picked = <RecordedStepModel>[
      for (final int i in (_selected.toList()..sort()))
        if (i < _draftSteps.length) _draftSteps[i],
    ];
    if (picked.isEmpty) return;
    await openSelectedStepsBugReport(
      context,
      steps: picked,
      caseTitle: _sourceCase.title,
      caseCode: _sourceCase.caseCode,
    );
  }

  Future<void> _fillMissingKeys() async {
    final Set<int> missing = _missingKeyIndices();
    final Set<int> picked = _selected.where(missing.contains).toSet();
    final List<int> targets = (picked.isNotEmpty ? picked : missing).toList()
      ..sort();
    if (targets.isEmpty) return;

    final FillKeysResult? res = await showFillMissingKeysDialog(
      context: context,
      entries: <int, RecordedStepModel>{
        for (final int i in targets) i: _draftSteps[i],
      },
      offerApplyToOthers: widget.allCases.length > 1,
      screens: KeyNamingRule.inferScreens(<RecordedStepModel>[
        ..._draftSteps,
        for (final SavedTestCaseModel c in widget.allCases) ...c.steps,
      ]),
    );
    if (res == null || !mounted) return;

    final List<RecordedStepModel> next =
        List<RecordedStepModel>.of(_draftSteps);
    final Map<String, String> byTarget = <String, String>{};
    for (final MapEntry<int, String> e in res.keys.entries) {
      final RecordedStepModel old = next[e.key];
      byTarget[_targetSig(old)] = e.value;
      next[e.key] = old.copyWith(semanticsId: e.value, missingTestId: false);
    }
    _mutateDraft(
      next,
      notice:
          '🔑 Đã bổ sung ${res.keys.length} Key — bấm "Lưu gốc" hoặc "Lưu Case mới" để chốt.',
    );
    if (res.applyToOthers) await _applyKeysToOtherCases(byTarget);
  }

  /// Same screen + same kind of widget + same label = same widget.
  String _targetSig(RecordedStepModel s) =>
      '${s.route}|${s.actionType.value}|${s.fallbackLabel.trim().toLowerCase()}';

  Future<void> _applyKeysToOtherCases(Map<String, String> byTarget) async {
    var casesTouched = 0;
    var stepsTouched = 0;
    for (final SavedTestCaseModel c in widget.allCases) {
      if (c.id == _sourceCase.id || c.isFromGit) continue;
      var changed = 0;
      final List<RecordedStepModel> steps = <RecordedStepModel>[
        for (final RecordedStepModel s in c.steps)
          if (s.expectsWidgetKey &&
              !s.hasKey &&
              s.fallbackLabel.trim().isNotEmpty &&
              byTarget.containsKey(_targetSig(s)))
            () {
              changed++;
              return s.copyWith(
                semanticsId: byTarget[_targetSig(s)],
                missingTestId: false,
              );
            }()
          else
            s,
      ];
      if (changed == 0) continue;
      await widget.onUpdateSteps(testCase: c, steps: steps);
      casesTouched++;
      stepsTouched += changed;
    }
    if (!mounted) return;
    _updateState(() {
      _banner = casesTouched == 0
          ? '${_banner.isEmpty ? '' : '$_banner\n'}Không có case nào khác cần bổ sung.'
          : '${_banner.isEmpty ? '' : '$_banner\n'}Đã bổ sung Key cho $stepsTouched bước ở $casesTouched case khác.';
    });
  }
}
