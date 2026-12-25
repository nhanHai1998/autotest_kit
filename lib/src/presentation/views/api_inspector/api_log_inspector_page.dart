import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'package:autotest_kit/src/presentation/views/api_inspector/widgets/widgets_src.dart';

/// Interactive API log & JSON Request/Response field inspector page.
class ApiLogInspectorPage extends StatefulWidget {
  const ApiLogInspectorPage({
    super.key,
    this.initialSelectedSeqs = const <int>{},
    this.initialHighlightedFields = const <HighlightedFieldModel>[],
    this.pickerMode = false,
    this.deviceSummary = '',
  });

  final Set<int> initialSelectedSeqs;
  final List<HighlightedFieldModel> initialHighlightedFields;
  final bool pickerMode;
  final String deviceSummary;

  @override
  State<ApiLogInspectorPage> createState() => _ApiLogInspectorPageState();
}

class _ApiLogInspectorPageState extends State<ApiLogInspectorPage> {
  late final Set<int> _selectedSeqs = <int>{
    ...widget.initialSelectedSeqs,
    if (!widget.pickerMode) ...AutoTestKit.apiInspector.pinnedApiSeqs.value,
  };
  late final List<HighlightedFieldModel> _highlighted =
      <HighlightedFieldModel>[
    ...widget.initialHighlightedFields,
    if (!widget.pickerMode) ...AutoTestKit.apiInspector.pinnedFields.value,
  ];
  String _search = '';
  bool _onlyIssues = false;

  void _syncFromSharedTray() {
    if (widget.pickerMode) return;
    _selectedSeqs
      ..clear()
      ..addAll(AutoTestKit.apiInspector.pinnedApiSeqs.value);
    _highlighted
      ..clear()
      ..addAll(AutoTestKit.apiInspector.pinnedFields.value);
  }

  void _finishSelection() {
    Navigator.of(context).pop(
      (
        selectedSeqs: Set<int>.unmodifiable(_selectedSeqs),
        highlightedFields:
            List<HighlightedFieldModel>.unmodifiable(_highlighted),
      ),
    );
  }

  Future<void> _openBugReportFromPins() async {
    final BugReportDraftModel? draft = AutoTestKit.pendingBugDraft;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BugAnnotatorPage(
          capturedImage: draft?.capturedImage,
          route: draft?.route ?? AutoTestKit.recorder.currentRoute,
          deviceSummary: widget.deviceSummary,
          initialDraft: draft,
          initialStep: 1,
          initialSelectedApiSeqs: Set<int>.unmodifiable(_selectedSeqs),
          initialHighlightedFields:
              List<HighlightedFieldModel>.unmodifiable(_highlighted),
        ),
      ),
    );
    if (!mounted) return;
    setState(_syncFromSharedTray);
  }

  Future<void> _openEntryDetail(RecordedApiEntryModel entry) async {
    final List<HighlightedFieldModel>? updated =
        await Navigator.of(context).push<List<HighlightedFieldModel>>(
      MaterialPageRoute<List<HighlightedFieldModel>>(
        builder: (_) => ApiEntryDetailPage(
          entry: entry,
          pickerMode: widget.pickerMode,
          deviceSummary: widget.deviceSummary,
          existingHighlights: _highlighted
              .where((HighlightedFieldModel h) => h.apiSeq == entry.seq)
              .toList(),
        ),
      ),
    );
    if (!mounted) return;
    if (!widget.pickerMode) {
      setState(_syncFromSharedTray);
      return;
    }
    if (updated == null) return;
    setState(() {
      _highlighted.removeWhere(
        (HighlightedFieldModel h) => h.apiSeq == entry.seq,
      );
      _highlighted.addAll(updated);
      if (updated.isNotEmpty) {
        _selectedSeqs.add(entry.seq);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedApiEntryModel> all = AutoTestKit.apiInspector.entries;
    final List<RecordedApiEntryModel> filtered = all.where((
      RecordedApiEntryModel e,
    ) {
      if (_onlyIssues && !e.hasAnyIssue) return false;
      if (_search.isEmpty) return true;
      final String q = _search.toLowerCase();
      return e.path.toLowerCase().contains(q) ||
          e.method.toLowerCase().contains(q) ||
          e.requestBodyJson.toLowerCase().contains(q) ||
          e.responseBodyJson.toLowerCase().contains(q) ||
          e.errorSummary.toLowerCase().contains(q);
    }).toList();

    return AutoTestPageShell(
      title: widget.pickerMode
          ? 'Chọn API & Trường Data Sai'
          : 'API & Payload Inspector',
      subtitle: '${all.length} request đã ghi · chạm vào dòng để soi JSON',
      maxWidth: 820,
      actions: <Widget>[
        if (widget.pickerMode)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AutoTestColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _finishSelection,
              child: Text('Xong (${_selectedSeqs.length})'),
            ),
          )
        else
          IconButton(
            tooltip: 'Xóa log tạm',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              AutoTestKit.apiInspector.clear();
              setState(() {});
            },
          ),
      ],
      bottomBar: (!widget.pickerMode &&
              (_highlighted.isNotEmpty || _selectedSeqs.isNotEmpty))
          ? ApiLogPinnedBottomBar(
              highlightedCount: _highlighted.length,
              selectedApiCount: _selectedSeqs.length,
              onClearPins: () {
                AutoTestKit.apiInspector.clearPinnedBugs();
                setState(_syncFromSharedTray);
              },
              onSendAll: _openBugReportFromPins,
            )
          : null,
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    decoration: autoTestInputDecoration(
                      label: 'Tìm URL hoặc tên trường JSON',
                      hint: 'VD: /bill/create, warehouseId...',
                      prefixIcon: Icons.search_rounded,
                    ),
                    onChanged: (String v) => setState(() => _search = v.trim()),
                  ),
                ),
                const SizedBox(width: 10),
                FilterChip(
                  label: const Text('Chỉ lỗi'),
                  selected: _onlyIssues,
                  selectedColor: AutoTestColors.dangerSoft,
                  checkmarkColor: AutoTestColors.danger,
                  side: BorderSide(
                    color: _onlyIssues
                        ? AutoTestColors.danger
                        : AutoTestColors.border,
                  ),
                  onSelected: (bool v) => setState(() => _onlyIssues = v),
                ),
              ],
            ),
          ),
          if (_highlighted.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: AutoTestStatusBanner(
                message: 'Đã ghim ${_highlighted.length} trường nghi sai dữ liệu',
                isSuccess: true,
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.api_rounded,
                          size: 32,
                          color: AutoTestColors.inkMuted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Chưa ghi nhận API nào khớp bộ lọc.',
                          style: TextStyle(color: AutoTestColors.inkMuted),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final RecordedApiEntryModel e = filtered[index];
                      final int pinnedForEntry = _highlighted
                          .where((HighlightedFieldModel h) => h.apiSeq == e.seq)
                          .length;
                      return ApiLogEntryTile(
                        entry: e,
                        pickerMode: widget.pickerMode,
                        checked: _selectedSeqs.contains(e.seq),
                        pinnedCount: pinnedForEntry,
                        onTap: () => _openEntryDetail(e),
                        onCheckChanged: (bool? v) => setState(() {
                          if (v == true) {
                            _selectedSeqs.add(e.seq);
                          } else {
                            _selectedSeqs.remove(e.seq);
                          }
                        }),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
