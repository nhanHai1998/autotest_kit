import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'dataset_editor_sheet.dart';
import 'edit_case_meta_dialog.dart';
import 'fill_missing_keys_dialog.dart';
import 'fork_case_dialogs.dart';
import 'notify_case_updated_helper.dart';
import 'split_case_dialog.dart';
import 'step_edit_dialog.dart';

part 'saved_case_steps_sheet_actions.dart';
part 'saved_case_steps_sheet_keys.dart';
part 'saved_case_steps_sheet_sections.dart';
part 'saved_case_steps_sheet_split.dart';
part 'saved_case_steps_sheet_toolbar.dart';

/// Action emitted by [SavedCaseStepsSheet] when QA triggers either:
/// - live replay-only of selected/draft steps ([replayOnly] == `true`), or
/// - live replay-to-step followed by recording (branching/forking at step N or
///   inserting new steps between N and N+1).
class CaseStudioForkRecordAction {
  const CaseStudioForkRecordAction({
    required this.sourceCase,
    required this.prefixSteps,
    this.suffixSteps = const <RecordedStepModel>[],
    this.replayOnly = false,
  });

  final SavedTestCaseModel sourceCase;
  final List<RecordedStepModel> prefixSteps;
  final List<RecordedStepModel> suffixSteps;
  final bool replayOnly;

  bool get isInsertMode => !replayOnly && suffixSteps.isNotEmpty;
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

  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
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

  @override
  Widget build(BuildContext context) {
    final int keyed = _draftSteps
        .where((RecordedStepModel s) => s.expectsWidgetKey && s.hasKey)
        .length;
    final int missing = _draftSteps
        .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
        .length;
    final bool canOverwrite = _dirty;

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
          _buildHeader(context, keyed: keyed, missing: missing),
          if (_banner.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: AutoTestStatusBanner(
                message: _banner,
                isSuccess: true,
                onClose: () => setState(() => _banner = ''),
              ),
            ),
          _buildToolbar(),
          Expanded(child: _buildStepsList()),
          _buildBottomBar(canOverwrite: canOverwrite),
        ],
      ),
    );
  }
}
