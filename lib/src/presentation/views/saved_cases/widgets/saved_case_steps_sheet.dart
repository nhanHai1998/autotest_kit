import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'fork_case_dialogs.dart';
import 'step_edit_dialog.dart';

/// Action emitted by [SavedCaseStepsSheet] when QA triggers live replay-to-step
/// followed by recording (either branching/forking at step N or inserting new
/// steps between N and N+1).
class CaseStudioForkRecordAction {
  const CaseStudioForkRecordAction({
    required this.sourceCase,
    required this.prefixSteps,
    this.suffixSteps = const <RecordedStepModel>[],
  });

  final SavedTestCaseModel sourceCase;
  final List<RecordedStepModel> prefixSteps;
  final List<RecordedStepModel> suffixSteps;

  bool get isInsertMode => suffixSteps.isNotEmpty;
}

/// Interactive **Case Studio** modal sheet showing all steps of a saved case
/// with full draft editing & branching capabilities:
/// 1. Safe draft editing with Undo + **Lưu thành Case mới** (never corrupts
///    bundled/Git originals) or **Cập nhật case gốc** (for local cases).
/// 2. Multi-select **Xoá**, **Chỉ giữ bước đã chọn**, and **Cắt từ bước N+1**.
/// 3. Inline **Sửa bước** (`textValue`, `expectedValue`, `when: phone/tablet`,
///    `optional`, `note`), **Nhân đôi bước**, and **Kéo thả đổi thứ tự**.
/// 4. **Chạy đến bước N & Ghi tiếp** (Fork & Record from step N).
/// 5. **Chạy đến bước N & Chèn ghi âm vào giữa** (Insert-Record N..N+1).
/// 6. **Ghép bước từ Case / Mẫu khác** & **Lưu thành Mẫu dùng chung**.
class SavedCaseStepsSheet extends StatefulWidget {
  const SavedCaseStepsSheet({
    super.key,
    required this.initialCase,
    required this.allCases,
    required this.onUpdateSteps,
    required this.onForkCase,
  });

  final SavedTestCaseModel initialCase;
  final List<SavedTestCaseModel> allCases;
  final Future<SavedTestCaseModel> Function({
    required SavedTestCaseModel testCase,
    required List<RecordedStepModel> steps,
  }) onUpdateSteps;
  final Future<SavedTestCaseModel> Function({
    required SavedTestCaseModel sourceCase,
    required List<RecordedStepModel> steps,
    required String title,
    String caseCode,
    String expectedResult,
    String groupName,
    bool asTemplate,
  }) onForkCase;

  static Future<CaseStudioForkRecordAction?> show(
    BuildContext context, {
    required SavedTestCaseModel initialCase,
    required List<SavedTestCaseModel> allCases,
    required Future<SavedTestCaseModel> Function({
      required SavedTestCaseModel testCase,
      required List<RecordedStepModel> steps,
    }) onUpdateSteps,
    required Future<SavedTestCaseModel> Function({
      required SavedTestCaseModel sourceCase,
      required List<RecordedStepModel> steps,
      required String title,
      String caseCode,
      String expectedResult,
      String groupName,
      bool asTemplate,
    }) onForkCase,
  }) {
    return showModalBottomSheet<CaseStudioForkRecordAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SavedCaseStepsSheet(
        initialCase: initialCase,
        allCases: allCases,
        onUpdateSteps: onUpdateSteps,
        onForkCase: onForkCase,
      ),
    );
  }

  @override
  State<SavedCaseStepsSheet> createState() => _SavedCaseStepsSheetState();
}

class _SavedCaseStepsSheetState extends State<SavedCaseStepsSheet> {
  late SavedTestCaseModel _sourceCase;
  late List<RecordedStepModel> _draftSteps;
  final List<({List<RecordedStepModel> steps, String label})> _undoStack =
      <({List<RecordedStepModel> steps, String label})>[];
  final Set<int> _selected = <int>{};
  bool _dirty = false;
  bool _saving = false;
  String _banner = '';

  @override
  void initState() {
    super.initState();
    _sourceCase = widget.initialCase;
    _draftSteps = _reindex(widget.initialCase.steps);
  }

  List<RecordedStepModel> _reindex(List<RecordedStepModel> raw) {
    return List<RecordedStepModel>.generate(
      raw.length,
      (int i) => raw[i].copyWith(stepIndex: i + 1),
    );
  }

  void _mutateDraft(
    List<RecordedStepModel> nextSteps, {
    String? notice,
  }) {
    _undoStack.add((
      steps: List<RecordedStepModel>.of(_draftSteps),
      label: (notice ?? '').trim(),
    ));
    if (_undoStack.length > 25) _undoStack.removeAt(0);
    setState(() {
      _draftSteps = _reindex(nextSteps);
      _selected.clear();
      _dirty = true;
      if (notice != null) _banner = notice;
    });
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final ({List<RecordedStepModel> steps, String label}) entry =
        _undoStack.removeLast();
    setState(() {
      _draftSteps = entry.steps;
      _selected.clear();
      _dirty = _undoStack.isNotEmpty;
      _banner = entry.label.isNotEmpty
          ? '↩ Đã hoàn tác: ${entry.label} (còn ${_draftSteps.length} bước)'
          : '↩ Đã hoàn tác thao tác vừa rồi (còn ${_draftSteps.length} bước)';
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selected.length == _draftSteps.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(List<int>.generate(_draftSteps.length, (int i) => i));
      }
    });
  }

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

  void _keepOnlySelected() {
    if (_selected.isEmpty) return;
    final List<RecordedStepModel> kept = <RecordedStepModel>[];
    for (var i = 0; i < _draftSteps.length; i++) {
      if (_selected.contains(i)) kept.add(_draftSteps[i]);
    }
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

  void _onReorder(int oldIndex, int newIndex) {
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (oldIndex == target) return;
    final List<RecordedStepModel> next = List<RecordedStepModel>.of(_draftSteps);
    final RecordedStepModel moved = next.removeAt(oldIndex);
    next.insert(target, moved);
    _mutateDraft(
      next,
      notice: 'Đã chuyển bước #${oldIndex + 1} sang vị trí #${target + 1}.',
    );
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

  Future<void> _saveAsNewCase({required bool asTemplate}) async {
    if (_draftSteps.isEmpty || _saving) return;
    final ForkCaseMetaResult? meta = await showForkCaseMetaDialog(
      context: context,
      sourceCase: _sourceCase,
      stepCount: _draftSteps.length,
      initialAsTemplate: asTemplate,
    );
    if (meta == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.onForkCase(
        sourceCase: _sourceCase,
        steps: _draftSteps,
        title: meta.title,
        caseCode: meta.caseCode,
        expectedResult: meta.expectedResult,
        groupName: meta.groupName,
        asTemplate: meta.asTemplate,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveOverwriteOriginal() async {
    if (_saving || !_dirty) return;
    setState(() => _saving = true);
    try {
      final SavedTestCaseModel updated = await widget.onUpdateSteps(
        testCase: _sourceCase,
        steps: _draftSteps,
      );
      if (!mounted) return;
      setState(() {
        _sourceCase = updated;
        _draftSteps = _reindex(updated.steps);
        _undoStack.clear();
        _dirty = false;
        _banner = '✅ Đã lưu đè vào "${updated.title}".';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int keyed = _draftSteps
        .where((RecordedStepModel s) => s.expectsWidgetKey && s.hasKey)
        .length;
    final int missing = _draftSteps
        .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
        .length;
    final bool canOverwrite = _dirty && !_sourceCase.isFromGit;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AutoTestColors.divider,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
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
          ),
          if (_banner.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: AutoTestStatusBanner(
                message: _banner,
                isSuccess: true,
                onClose: () => setState(() => _banner = ''),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 16, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                    onPressed: _draftSteps.isEmpty ? null : _toggleSelectAll,
                    child: Text(
                      _selected.length == _draftSteps.length &&
                              _draftSteps.isNotEmpty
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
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
          ),
          Expanded(
            child: _draftSteps.isEmpty
                ? const Center(
                    child: Text(
                      'Bản nháp đang trống — bấm "+ Ghép Case/Mẫu" hoặc Hoàn tác.',
                      style: TextStyle(color: AutoTestColors.inkMuted),
                    ),
                  )
                : ReorderableListView.builder(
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
                          onToggleSelect: () => setState(() {
                            if (!_selected.remove(i)) _selected.add(i);
                          }),
                          onDeleteSingle: () => _removeSingleStep(i),
                          onTapEdit: () => _editStepAt(i),
                          onMorePressed: () => _showStepActionSheet(i),
                        ),
                      );
                    },
                  ),
          ),
          Container(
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
          ),
        ],
      ),
    );
  }
}
