part of 'saved_case_steps_sheet.dart';

extension _SavedCaseStepsSheetSections on _SavedCaseStepsSheetState {
  Widget _buildHeader(
    BuildContext context, {
    required int keyed,
    required int missing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        _sourceCase.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.ink,
                        ),
                      ),
                    ),
                    if (_dirty) ...<Widget>[
                      const SizedBox(width: 6),
                      const AutoTestBadge(
                        label: 'Bản nháp',
                        color: AutoTestColors.warning,
                        backgroundColor: AutoTestColors.warningSoft,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${_draftSteps.length} bước · $keyed có Key · $missing thiếu Key · Kéo ☰ để đổi thứ tự, bấm ⋮ để Rẽ nhánh / Chèn / Cắt',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (_undoStack.isNotEmpty)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: _undo,
              child: const Icon(
                CupertinoIcons.arrow_uturn_left_circle,
                size: 20,
                color: AutoTestColors.primary,
              ),
            ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Đóng',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 16, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 30),
              onPressed: _draftSteps.isEmpty ? null : _toggleSelectAll,
              child: Text(
                _selected.length == _draftSteps.length && _draftSteps.isNotEmpty
                    ? 'Bỏ chọn'
                    : 'Chọn hết',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              minimumSize: const Size(0, 30),
              color: AutoTestColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(9),
              onPressed: () => _appendFromOtherCase(),
              child: const Text(
                '+ Ghép Case/Mẫu',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.violet,
                ),
              ),
            ),
            if (_selected.isNotEmpty) ...<Widget>[
              const SizedBox(width: 6),
              CupertinoButton(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                minimumSize: const Size(0, 30),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(9),
                onPressed: _keepOnlySelected,
                child: Text(
                  'Chỉ giữ (${_selected.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CupertinoButton(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                minimumSize: const Size(0, 30),
                color: AutoTestColors.danger,
                borderRadius: BorderRadius.circular(9),
                onPressed: _deleteSelected,
                child: Text(
                  'Xoá (${_selected.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStepsList() {
    if (_draftSteps.isEmpty) {
      return const Center(
        child: Text(
          'Bản nháp đang trống — bấm "+ Ghép Case/Mẫu" hoặc Hoàn tác.',
          style: TextStyle(color: AutoTestColors.inkMuted),
        ),
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      buildDefaultDragHandles: false,
      itemCount: _draftSteps.length,
      onReorder: _onReorder,
      itemBuilder: (_, int i) {
        final RecordedStepModel step = _draftSteps[i];
        return Padding(
          key: ValueKey<String>(
            'step_${i}_${step.stepIndex}_${step.semanticsId}_${step.timestampIso}',
          ),
          padding: const EdgeInsets.only(bottom: 8),
          child: RecordedStepTile(
            step: step,
            selected: _selected.contains(i),
            boxed: true,
            leadingWidget: ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.only(top: 2, right: 2),
                child: Icon(
                  CupertinoIcons.line_horizontal_3,
                  size: 17,
                  color: AutoTestColors.inkMuted,
                ),
              ),
            ),
            onToggleSelect: () => _updateState(() {
              if (!_selected.remove(i)) _selected.add(i);
            }),
            onDeleteSingle: () => _removeSingleStep(i),
            onTapEdit: () => _editStepAt(i),
            onMorePressed: () => _showStepActionSheet(i),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar({required bool canOverwrite}) {
    return Container(
      decoration: const BoxDecoration(
        color: AutoTestColors.surface,
        border: Border(top: BorderSide(color: AutoTestColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: _draftSteps.isEmpty || _saving
                      ? null
                      : () => _saveAsNewCase(asTemplate: false),
                  style: FilledButton.styleFrom(
                    backgroundColor: AutoTestColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  icon: const Icon(
                    CupertinoIcons.doc_on_doc_fill,
                    size: 16,
                  ),
                  label: const Text(
                    'Lưu Case mới',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _draftSteps.isEmpty || _saving
                    ? null
                    : () => _saveAsNewCase(asTemplate: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AutoTestColors.violet,
                  side: const BorderSide(color: AutoTestColors.violet),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 11,
                  ),
                ),
                icon: const Icon(
                  CupertinoIcons.square_stack_3d_up,
                  size: 15,
                ),
                label: const Text(
                  'Lưu Mẫu',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (canOverwrite) ...<Widget>[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _saving ? null : _saveOverwriteOriginal,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.success,
                    side: const BorderSide(color: AutoTestColors.success),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                  ),
                  child: const Text(
                    'Lưu gốc',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
