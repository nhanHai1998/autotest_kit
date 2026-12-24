part of 'saved_case_steps_sheet.dart';

extension _SavedCaseStepsSheetActions on _SavedCaseStepsSheetState {
  Future<void> _deleteSelected() async {
    if (_selected.isEmpty) return;
    final bool confirmed = await showConfirmDeleteStepsDialog(
      context: context,
      steps: _draftSteps,
      indices: _selected,
      caseTitle: _sourceCase.title,
    );
    if (!confirmed || !mounted) return;
    final int removed = _selected.length;
    final List<RecordedStepModel> kept = <RecordedStepModel>[];
    for (var i = 0; i < _draftSteps.length; i++) {
      if (!_selected.contains(i)) kept.add(_draftSteps[i]);
    }
    _mutateDraft(
      kept,
      notice:
          'Đã xoá $removed bước khỏi bản nháp (bấm "Lưu Case mới" hoặc "Lưu gốc" để chốt).',
    );
  }

  List<RecordedStepModel> _selectedStepsSlice() {
    final List<RecordedStepModel> kept = <RecordedStepModel>[];
    for (var i = 0; i < _draftSteps.length; i++) {
      if (_selected.contains(i)) kept.add(_draftSteps[i]);
    }
    return _reindex(kept);
  }

  Set<int> _missingKeyIndices() => _draftSteps.missingKeyIndices;

  int _selectedMissingKeyCount() =>
      _selected.where(_missingKeyIndices().contains).length;

  void _selectMissingKeySteps() {
    _updateState(() {
      _selected
        ..clear()
        ..addAll(_missingKeyIndices());
    });
  }

  Future<void> _reportSelectedMissingKeys() async {
    final List<RecordedStepModel> picked = <RecordedStepModel>[
      for (final int i in (_selected.toList()..sort()))
        if (i < _draftSteps.length) _draftSteps[i],
    ];
    await openMissingKeyReport(
      context,
      steps: picked,
      caseTitle: _sourceCase.title,
      contextSteps: _draftSteps,
    );
  }

  void _runSelectedOrDraftSteps() {
    final List<RecordedStepModel> toRun =
        _selected.isNotEmpty ? _selectedStepsSlice() : _reindex(_draftSteps);
    if (toRun.isEmpty) return;
    Navigator.of(context).pop(
      CaseStudioForkRecordAction(
        sourceCase: _sourceCase,
        prefixSteps: toRun,
        replayOnly: true,
      ),
    );
  }

  void _keepOnlySelected() {
    if (_selected.isEmpty) return;
    final List<RecordedStepModel> kept = _selectedStepsSlice();
    _mutateDraft(
      kept,
      notice:
          'Đã giữ lại ${kept.length} bước đã chọn — bấm "Lưu Case mới" hoặc "Lưu Mẫu" để tạo bản mới.',
    );
  }

  Future<void> _editStepAt(int index) async {
    if (index < 0 || index >= _draftSteps.length) return;
    final RecordedStepModel? edited = await showEditStepDialog(
      context: context,
      step: _draftSteps[index],
    );
    if (edited == null || !mounted) return;
    final List<RecordedStepModel> next = List<RecordedStepModel>.of(_draftSteps);
    next[index] = edited;
    _mutateDraft(next, notice: 'Đã cập nhật bước #${index + 1}.');
  }

  void _duplicateStepAt(int index) {
    if (index < 0 || index >= _draftSteps.length) return;
    final List<RecordedStepModel> next = List<RecordedStepModel>.of(_draftSteps);
    next.insert(index + 1, _draftSteps[index]);
    _mutateDraft(next, notice: 'Đã nhân đôi bước #${index + 1}.');
  }

  void _cutAfterStep(int index) {
    if (index < 0 || index >= _draftSteps.length - 1) return;
    final int dropped = _draftSteps.length - (index + 1);
    final List<RecordedStepModel> kept = _draftSteps.sublist(0, index + 1);
    _mutateDraft(
      kept,
      notice: 'Đã cắt bỏ $dropped bước cuối (giữ lại bước 1..${index + 1}).',
    );
  }

  void _removeSingleStep(int index) {
    if (index < 0 || index >= _draftSteps.length) return;
    final List<RecordedStepModel> next = List<RecordedStepModel>.of(_draftSteps)
      ..removeAt(index);
    _mutateDraft(next, notice: 'Đã xoá bước #${index + 1} khỏi bản nháp.');
  }

  Future<void> _appendFromOtherCase({int? insertAfterIndex}) async {
    final List<RecordedStepModel>? slice = await showAppendFromCaseSheet(
      context: context,
      availableCases: widget.allCases,
      excludeCaseId: _sourceCase.id,
    );
    if (slice == null || slice.isEmpty || !mounted) return;
    final List<RecordedStepModel> next = List<RecordedStepModel>.of(_draftSteps);
    if (insertAfterIndex != null &&
        insertAfterIndex >= 0 &&
        insertAfterIndex < next.length) {
      next.insertAll(insertAfterIndex + 1, slice);
      _mutateDraft(
        next,
        notice: 'Đã chèn ${slice.length} bước sau bước #${insertAfterIndex + 1}.',
      );
    } else {
      next.addAll(slice);
      _mutateDraft(
        next,
        notice: 'Đã ghép thêm ${slice.length} bước vào cuối bản nháp.',
      );
    }
  }

  void _triggerForkRecord(int stepIndex, {required bool insertMode}) {
    final List<RecordedStepModel> prefix =
        _reindex(_draftSteps.sublist(0, stepIndex + 1));
    final List<RecordedStepModel> suffix = insertMode &&
            stepIndex + 1 < _draftSteps.length
        ? List<RecordedStepModel>.unmodifiable(_draftSteps.sublist(stepIndex + 1))
        : const <RecordedStepModel>[];
    Navigator.of(context).pop(
      CaseStudioForkRecordAction(
        sourceCase: _sourceCase,
        prefixSteps: prefix,
        suffixSteps: suffix,
      ),
    );
  }

  Future<void> _showStepActionSheet(int index) async {
    final RecordedStepModel step = _draftSteps[index];
    final bool hasTail = index + 1 < _draftSteps.length;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: Text('Bước #${step.stepIndex}'),
        message: Text(
          step.humanAction,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _editStepAt(index);
            },
            child: const Text('✏️ Sửa bước (Text / Phone-Tablet / Optional)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _triggerForkRecord(index, insertMode: false);
            },
            child: Text(
              '🔀 Chạy đến bước #${step.stepIndex} & Ghi tiếp (Rẽ nhánh)',
            ),
          ),
          if (hasTail)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _triggerForkRecord(index, insertMode: true);
              },
              child: Text(
                '➕ Chạy đến bước #${step.stepIndex} & Chèn ghi âm (+${_draftSteps.length - index - 1} bước đuôi)',
              ),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _appendFromOtherCase(insertAfterIndex: index);
            },
            child: Text('🧱 Chèn đoạn từ Case / Mẫu sau bước #${step.stepIndex}'),
          ),
          if (hasTail)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _cutAfterStep(index);
              },
              child: Text(
                '✂️ Cắt bỏ từ bước #${step.stepIndex + 1} trở đi (giữ 1..${step.stepIndex})',
              ),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _duplicateStepAt(index);
            },
            child: const Text('📋 Nhân đôi bước này'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _removeSingleStep(index);
            },
            child: Text('🗑 Xoá bước #${step.stepIndex}'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
  }

  Future<void> _saveAsNewCase({
    required bool asTemplate,
    List<RecordedStepModel>? overrideSteps,
  }) async {
    final List<RecordedStepModel> stepsToSave = overrideSteps ?? _draftSteps;
    if (stepsToSave.isEmpty || _saving) return;
    final ForkCaseMetaResult? meta = await showForkCaseMetaDialog(
      context: context,
      sourceCase: _sourceCase,
      stepCount: stepsToSave.length,
      initialAsTemplate: asTemplate,
    );
    if (meta == null || !mounted) return;
    _updateState(() => _saving = true);
    try {
      await widget.onForkCase(
        sourceCase: _sourceCase,
        steps: stepsToSave,
        title: meta.title,
        caseCode: meta.caseCode,
        expectedResult: meta.expectedResult,
        groupName: meta.groupName,
        asTemplate: meta.asTemplate,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      _updateState(() => _saving = false);
    }
  }

  Future<void> _saveOverwriteOriginal() async {
    if (_saving || !_dirty) return;
    _updateState(() => _saving = true);
    try {
      final SavedTestCaseModel updated = await widget.onUpdateSteps(
        testCase: _sourceCase,
        steps: _draftSteps,
      );
      if (!mounted) return;
      _updateState(() {
        _sourceCase = updated;
        _draftSteps = _reindex(updated.steps);
        _undoStack.clear();
        _dirty = false;
        _banner = '✅ Đã lưu đè vào "${updated.title}".';
      });
    } finally {
      _updateState(() => _saving = false);
    }
  }
}
