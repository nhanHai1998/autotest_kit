import 'package:flutter/cupertino.dart';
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
  bool _onlyCurrentScreen = false;
  bool _onlyRecent15s = false;
  bool _onlyMutations = false;

  @override
  void initState() {
    super.initState();
    // Auto-enable "Màn này" when the current screen already triggered APIs so
    // QA sees the 2–5 relevant APIs instead of 50 noisy calls from other screens.
    final String curRoute = AutoTestKit.recorder.currentRoute.trim();
    if (curRoute.isNotEmpty && curRoute != '/') {
      final bool hasForScreen = AutoTestKit.apiInspector.entries.any(
        (RecordedApiEntryModel e) => e.route == curRoute,
      );
      if (hasForScreen) _onlyCurrentScreen = true;
    }
  }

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
    final String curRoute = AutoTestKit.recorder.currentRoute.trim();
    final DateTime recentCutoff =
        DateTime.now().subtract(const Duration(seconds: 15));
    bool isRecent(RecordedApiEntryModel e) {
      final DateTime? ts = DateTime.tryParse(e.timestampIso);
      return ts != null && !ts.isBefore(recentCutoff);
    }

    final int screenCount = curRoute.isEmpty
        ? 0
        : all.where((RecordedApiEntryModel e) => e.route == curRoute).length;
    final int recentCount = all.where(isRecent).length;
    final int mutationCount =
        all.where((RecordedApiEntryModel e) => e.isMutation).length;
    final int issueCount =
        all.where((RecordedApiEntryModel e) => e.hasAnyIssue).length;

    final List<RecordedApiEntryModel> filtered = all.where((
      RecordedApiEntryModel e,
    ) {
      if (_onlyCurrentScreen &&
          curRoute.isNotEmpty &&
          e.route != curRoute) {
        return false;
      }
      if (_onlyRecent15s && !isRecent(e)) return false;
      if (_onlyMutations && !e.isMutation) return false;
      if (_onlyIssues && !e.hasAnyIssue) return false;
      if (_search.isEmpty) return true;
      final String q = _search.toLowerCase();
      return e.path.toLowerCase().contains(q) ||
          e.method.toLowerCase().contains(q) ||
          e.route.toLowerCase().contains(q) ||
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
            padding: const EdgeInsets.only(right: 10),
            child: AutoTestButton(
              label: 'Xong (${_selectedSeqs.length})',
              variant: AutoTestButtonVariant.primary,
              size: AutoTestButtonSize.compact,
              pill: true,
              onPressed: _finishSelection,
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AutoTestIconButton(
              tooltip: 'Xóa log tạm',
              icon: CupertinoIcons.trash,
              color: AutoTestColors.danger,
              backgroundColor: AutoTestColors.dangerSoft,
              onPressed: () {
                AutoTestKit.apiInspector.clear();
                setState(() {});
              },
            ),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: AutoTestSearchField(
              placeholder: 'Tìm URL hoặc trường JSON...',
              onChanged: (String v) => setState(() => _search = v.trim()),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              children: <Widget>[
                if (screenCount > 0) ...<Widget>[
                  AutoTestChip(
                    label: 'Màn này ($screenCount)',
                    icon: CupertinoIcons.location_fill,
                    selected: _onlyCurrentScreen,
                    color: AutoTestColors.primary,
                    compact: true,
                    onTap: () => setState(
                      () => _onlyCurrentScreen = !_onlyCurrentScreen,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (recentCount > 0) ...<Widget>[
                  AutoTestChip(
                    label: 'Vừa gọi 15s ($recentCount)',
                    icon: CupertinoIcons.clock_fill,
                    selected: _onlyRecent15s,
                    color: AutoTestColors.teal,
                    compact: true,
                    onTap: () =>
                        setState(() => _onlyRecent15s = !_onlyRecent15s),
                  ),
                  const SizedBox(width: 6),
                ],
                if (mutationCount > 0) ...<Widget>[
                  AutoTestChip(
                    label: 'Gửi lên POST/PUT ($mutationCount)',
                    icon: CupertinoIcons.arrow_up_circle_fill,
                    selected: _onlyMutations,
                    color: AutoTestColors.violet,
                    compact: true,
                    onTap: () =>
                        setState(() => _onlyMutations = !_onlyMutations),
                  ),
                  const SizedBox(width: 6),
                ],
                AutoTestChip(
                  label: issueCount > 0 ? 'Chỉ lỗi ($issueCount)' : 'Chỉ lỗi',
                  icon: CupertinoIcons.exclamationmark_circle_fill,
                  selected: _onlyIssues,
                  color: AutoTestColors.danger,
                  compact: true,
                  onTap: () => setState(() => _onlyIssues = !_onlyIssues),
                ),
                if (_onlyCurrentScreen ||
                    _onlyRecent15s ||
                    _onlyMutations ||
                    _onlyIssues) ...<Widget>[
                  const SizedBox(width: 6),
                  AutoTestChip(
                    label: 'Tất cả (${all.length})',
                    selected: false,
                    color: AutoTestColors.inkSecondary,
                    compact: true,
                    onTap: () => setState(() {
                      _onlyCurrentScreen = false;
                      _onlyRecent15s = false;
                      _onlyMutations = false;
                      _onlyIssues = false;
                    }),
                  ),
                ],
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
                ? const AutoTestEmptyState(
                    icon: CupertinoIcons.globe,
                    title: 'Chưa có API nào khớp bộ lọc',
                    subtitle:
                        'Thực hiện thao tác trong ứng dụng để ghi nhận các request API.',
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
