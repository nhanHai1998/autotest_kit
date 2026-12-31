part of 'saved_case_steps_sheet.dart';

extension _SavedCaseStepsSheetToolbar on _SavedCaseStepsSheetState {
  void _openStepActionsSheet() {
    final int sel = _selected.length;
    final int missingCount = _missingKeyIndices().length;
    final int selMissingCount = _selectedMissingKeyCount();

    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: Text(
          sel > 0 ? 'Thao tác với $sel bước đang chọn' : 'Thao tác danh sách bước',
        ),
        actions: <Widget>[
          if (sel > 0) ...<Widget>[
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _reportSelectedSteps();
              },
              child: Text('Báo lỗi $sel bước đang chọn'),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _saveAsNewCase(
                  asTemplate: false,
                  overrideSteps: _selectedStepsSlice(),
                );
              },
              child: Text('Tạo Case mới từ $sel bước này'),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _keepOnlySelected();
              },
              child: Text('Chỉ giữ lại $sel bước này'),
            ),
          ],
          if (_draftSteps.length > 1)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _splitIntoCases();
              },
              child: const Text('Tách thành nhiều Case nhỏ'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _editDataSets();
            },
            child: Text(
              _sourceCase.dataSets.isEmpty
                  ? 'Bộ dữ liệu chạy lặp (Data-Driven)'
                  : 'Bộ dữ liệu chạy lặp (${_sourceCase.dataSets.length} bộ)',
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _appendFromOtherCase();
            },
            child: const Text('Ghép thêm bước từ Case / Mẫu khác'),
          ),
          if (missingCount > 0) ...<Widget>[
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _selectMissingKeySteps();
              },
              child: Text('Chọn các bước thiếu Key ($missingCount)'),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _fillMissingKeys();
              },
              child: Text('Bổ sung Key còn thiếu ($missingCount)'),
            ),
          ],
          if (selMissingCount > 0)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _reportSelectedMissingKeys();
              },
              child: Text('Gửi Dev bổ sung Key ($selMissingCount)'),
            ),
          if (sel > 0)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                _deleteSelected();
              },
              child: Text('Xoá $sel bước đang chọn'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
  }

  Future<void> _editDataSets() async {
    final List<Map<String, String>>? updated = await showDatasetEditorSheet(
      context,
      initialDataSets: _sourceCase.dataSets,
    );
    if (updated == null || !mounted) return;
    final SavedTestCaseModel nextCase = _sourceCase.copyWith(dataSets: updated);
    await AutoTestKit.savedCases.upsert(nextCase);
    if (!mounted) return;
    _updateState(() => _sourceCase = nextCase);
    AutoTestToast.show(
      context,
      updated.isEmpty
          ? 'Đã xoá bộ dữ liệu chạy lặp'
          : '📋 Đã lưu ${updated.length} bộ dữ liệu cho case này!',
    );
  }

  /// Clean 3-button iOS 18 toolbar that never overflows on narrow phones:
  /// `[Chọn hết]` · `[▶ Chạy]` · `[Thao tác ⋯]`.
  Widget _buildToolbar() {
    final int sel = _selected.length;
    final bool allSelected =
        sel == _draftSteps.length && _draftSteps.isNotEmpty;
    final int missingCount = _missingKeyIndices().length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Row(
        children: <Widget>[
          AutoTestButton(
            label: allSelected ? 'Bỏ chọn' : 'Chọn hết',
            variant: AutoTestButtonVariant.secondary,
            size: AutoTestButtonSize.regular,
            pill: true,
            onPressed: _draftSteps.isEmpty ? null : _toggleSelectAll,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AutoTestButton(
              label: sel > 0 ? 'Chạy ($sel)' : 'Chạy thử',
              icon: CupertinoIcons.play_fill,
              color: AutoTestColors.success,
              variant: AutoTestButtonVariant.primary,
              size: AutoTestButtonSize.regular,
              pill: true,
              expanded: true,
              onPressed:
                  _draftSteps.isEmpty ? null : _runSelectedOrDraftSteps,
            ),
          ),
          const SizedBox(width: 8),
          AutoTestButton(
            label: sel > 0
                ? 'Thêm ($sel)'
                : (missingCount > 0 ? 'Thêm ($missingCount)' : 'Thêm'),
            icon: CupertinoIcons.ellipsis_circle,
            color: missingCount > 0
                ? AutoTestColors.warning
                : AutoTestColors.primary,
            variant: AutoTestButtonVariant.tonal,
            size: AutoTestButtonSize.regular,
            pill: true,
            onPressed: _saving ? null : _openStepActionsSheet,
          ),
        ],
      ),
    );
  }
}
