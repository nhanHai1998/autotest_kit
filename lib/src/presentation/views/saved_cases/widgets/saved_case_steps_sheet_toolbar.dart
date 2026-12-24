part of 'saved_case_steps_sheet.dart';

extension _SavedCaseStepsSheetToolbar on _SavedCaseStepsSheetState {
  Widget _toolbarChip({
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback? onPressed,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      minimumSize: const Size(0, 30),
      color: bg,
      borderRadius: BorderRadius.circular(9),
      onPressed: onPressed,
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildToolbar() {
    final int sel = _selected.length;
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
                sel == _draftSteps.length && _draftSteps.isNotEmpty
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
            _toolbarChip(
              label: sel > 0 ? '▶ Chạy ($sel)' : '▶ Chạy thử',
              bg: AutoTestColors.success,
              fg: Colors.white,
              onPressed:
                  _draftSteps.isEmpty ? null : _runSelectedOrDraftSteps,
            ),
            if (_draftSteps.length > 1) ...<Widget>[
              const SizedBox(width: 6),
              _toolbarChip(
                label: '✂ Tách case',
                bg: AutoTestColors.surfaceSubtle,
                fg: AutoTestColors.ink,
                onPressed: _saving ? null : _splitIntoCases,
              ),
            ],
            if (_missingKeyIndices().isNotEmpty) ...<Widget>[
              const SizedBox(width: 6),
              _toolbarChip(
                label: '☑ Thiếu Key (${_missingKeyIndices().length})',
                bg: AutoTestColors.warningSoft,
                fg: AutoTestColors.warning,
                onPressed: _selectMissingKeySteps,
              ),
            ],
            if (_missingKeyIndices().isNotEmpty) ...<Widget>[
              const SizedBox(width: 6),
              _toolbarChip(
                label: '🔑 Bổ sung Key (${_missingKeyIndices().length})',
                bg: AutoTestColors.violet,
                fg: Colors.white,
                onPressed: _fillMissingKeys,
              ),
            ],
            if (_selectedMissingKeyCount() > 0) ...<Widget>[
              const SizedBox(width: 6),
              _toolbarChip(
                label: '📨 Gửi Dev (${_selectedMissingKeyCount()})',
                bg: AutoTestColors.primary,
                fg: Colors.white,
                onPressed: _reportSelectedMissingKeys,
              ),
            ],
            if (sel > 0) ...<Widget>[
              const SizedBox(width: 6),
              _toolbarChip(
                label: '🐞 Báo lỗi ($sel)',
                bg: AutoTestColors.warning,
                fg: Colors.white,
                onPressed: _reportSelectedSteps,
              ),
              const SizedBox(width: 6),
              _toolbarChip(
                label: '+ Tạo Case ($sel)',
                bg: AutoTestColors.primary,
                fg: Colors.white,
                onPressed: _saving
                    ? null
                    : () => _saveAsNewCase(
                          asTemplate: false,
                          overrideSteps: _selectedStepsSlice(),
                        ),
              ),
              const SizedBox(width: 6),
              _toolbarChip(
                label: 'Chỉ giữ ($sel)',
                bg: AutoTestColors.primarySoft,
                fg: AutoTestColors.primary,
                onPressed: _keepOnlySelected,
              ),
              const SizedBox(width: 6),
              _toolbarChip(
                label: 'Xoá ($sel)',
                bg: AutoTestColors.danger,
                fg: Colors.white,
                onPressed: _deleteSelected,
              ),
            ],
            const SizedBox(width: 6),
            _toolbarChip(
              label: '+ Ghép Case/Mẫu',
              bg: AutoTestColors.surfaceSubtle,
              fg: AutoTestColors.violet,
              onPressed: () => _appendFromOtherCase(),
            ),
          ],
        ),
      ),
    );
  }
}
