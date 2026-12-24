part of 'saved_case_steps_sheet.dart';

/// Splits the draft journey into several small cases (one new case per part).
extension _SavedCaseStepsSheetSplit on _SavedCaseStepsSheetState {
  Future<void> _splitIntoCases() async {
    if (_draftSteps.length < 2 || _saving) return;
    final SplitCaseResult? res = await showSplitCaseDialog(
      context: context,
      sourceTitle: _sourceCase.title,
      steps: _draftSteps,
    );
    if (res == null || !mounted) return;
    _updateState(() => _saving = true);
    try {
      final String group = _sourceCase.groupName.isNotEmpty
          ? _sourceCase.groupName
          : res.titlePrefix;
      for (var i = 0; i < res.parts.length; i++) {
        await widget.onForkCase(
          sourceCase: _sourceCase,
          steps: res.parts[i],
          title: '${res.titlePrefix} · phần ${i + 1}/${res.parts.length}',
          groupName: group,
        );
      }
      _updateState(() {
        _banner =
            '✂ Đã tách thành ${res.parts.length} case nhỏ (nhóm "$group"). '
            'Dùng "+ Ghép Case/Mẫu" để ghép lại thành hành trình hoàn chỉnh.';
      });
    } finally {
      _updateState(() => _saving = false);
    }
  }
}
