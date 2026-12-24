import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'api_diagnostics_tab.dart';
import 'api_entry_detail_sections.dart';
import 'api_json_field_list.dart';

/// Detailed API Request / Response / Payload inspector with iOS segmented
/// control, JSON field search, raw JSON viewer, and tap-to-pin fields.
class ApiEntryDetailPage extends StatefulWidget {
  const ApiEntryDetailPage({
    super.key,
    required this.entry,
    required this.existingHighlights,
    this.pickerMode = false,
    this.deviceSummary = '',
  });

  final RecordedApiEntryModel entry;
  final List<HighlightedFieldModel> existingHighlights;
  final bool pickerMode;
  final String deviceSummary;

  @override
  State<ApiEntryDetailPage> createState() => _ApiEntryDetailPageState();
}

class _ApiEntryDetailPageState extends State<ApiEntryDetailPage> {
  late final List<HighlightedFieldModel> _highlights =
      <HighlightedFieldModel>[...widget.existingHighlights];
  String _fieldSearch = '';
  int _activeTab = 0; // 0 = Request, 1 = Response, 2 = cURL & Diagnostics
  bool _showRawJson = false;
  bool _copiedCurl = false;

  Future<void> _togglePinField({
    required String section,
    required String fieldPath,
    required String actualValue,
  }) async {
    final int idx = _highlights.indexWhere(
      (HighlightedFieldModel h) =>
          h.section == section && h.fieldPath == fieldPath,
    );
    if (idx >= 0) {
      setState(() => _highlights.removeAt(idx));
      _syncToSharedTray();
      return;
    }
    final String? expected = await showPinApiFieldDialog(
      context: context,
      section: section,
      fieldPath: fieldPath,
      actualValue: actualValue,
    );
    if (expected == null || !mounted) return;
    setState(() {
      _highlights.add(
        HighlightedFieldModel(
          apiSeq: widget.entry.seq,
          apiPath: widget.entry.path,
          section: section,
          fieldPath: fieldPath,
          actualValue: actualValue,
          expectedNote: expected,
        ),
      );
    });
    _syncToSharedTray();
  }

  void _syncToSharedTray() {
    if (widget.pickerMode) return;
    AutoTestKit.apiInspector.setPinnedFieldsForApi(
      apiSeq: widget.entry.seq,
      fields: _highlights,
    );
  }

  Future<void> _openBugReportNow() async {
    _syncToSharedTray();
    final Set<int> allSeqs = <int>{
      ...AutoTestKit.apiInspector.pinnedApiSeqs.value,
      widget.entry.seq,
    };
    final List<HighlightedFieldModel> allFields =
        AutoTestKit.apiInspector.pinnedFields.value.isNotEmpty
            ? AutoTestKit.apiInspector.pinnedFields.value
            : List<HighlightedFieldModel>.unmodifiable(_highlights);
    final bool? sentAndClose = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BugAnnotatorPage(
          capturedImage: null,
          route: AutoTestKit.recorder.currentRoute,
          deviceSummary: widget.deviceSummary,
          initialSelectedApiSeqs: allSeqs,
          initialHighlightedFields: allFields,
        ),
      ),
    );
    if (!mounted) return;
    if (sentAndClose == false &&
        AutoTestKit.apiInspector.pinnedFields.value.isEmpty) {
      Navigator.of(context).pop(null);
      return;
    }
    setState(() {
      _highlights
        ..clear()
        ..addAll(
          AutoTestKit.apiInspector.pinnedFields.value.where(
            (HighlightedFieldModel h) => h.apiSeq == widget.entry.seq,
          ),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    final RecordedApiEntryModel e = widget.entry;
    final int reqCount = flattenApiJson(e.requestBodyJson).length +
        flattenApiJson(e.queryParamsJson).length;
    final int resCount = flattenApiJson(e.responseBodyJson).length;
    final int totalPinned = widget.pickerMode
        ? _highlights.length
        : AutoTestKit.apiInspector.pinnedFields.value.length;
    final int totalApis = widget.pickerMode
        ? 1
        : AutoTestKit.apiInspector.pinnedApiSeqs.value.length;

    return AutoTestPageShell(
      title: '${e.method} ${e.path}',
      subtitle: 'HTTP ${e.statusCode} · ${e.durationMs}ms',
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
              onPressed: () => Navigator.of(context).pop(_highlights),
              child: Text('Chọn (${_highlights.length})'),
            ),
          ),
      ],
      bottomBar: widget.pickerMode
          ? null
          : ApiDetailBottomBar(
              totalPinned: totalPinned,
              totalApis: totalApis,
              onPinMore: () {
                _syncToSharedTray();
                Navigator.of(context).pop(_highlights);
              },
              onSendBugReport: _openBugReportNow,
            ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _activeTab,
                backgroundColor: const Color(0xFFE5E5EA),
                thumbColor: AutoTestColors.surface,
                onValueChanged: (int? v) {
                  if (v != null) setState(() => _activeTab = v);
                },
                children: <int, Widget>{
                  0: _buildTabLabel('Request ($reqCount)'),
                  1: _buildTabLabel('Response ($resCount)'),
                  2: _buildTabLabel(
                    e.hasPayloadViolation
                        ? 'cURL & Lỗi (${e.payloadViolations.length})'
                        : 'cURL & Chi tiết',
                    color: e.hasPayloadViolation
                        ? AutoTestColors.violet
                        : AutoTestColors.ink,
                  ),
                },
              ),
            ),
          ),
          if (_activeTab != 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      decoration: autoTestInputDecoration(
                        label: 'Tìm tên trường hoặc giá trị',
                        hint: 'Chạm vào dòng để ghim lỗi...',
                        prefixIcon: Icons.search_rounded,
                      ),
                      onChanged: (String v) =>
                          setState(() => _fieldSearch = v.trim()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('JSON gốc'),
                    selected: _showRawJson,
                    selectedColor: AutoTestColors.primarySoft,
                    checkmarkColor: AutoTestColors.primary,
                    side: BorderSide(
                      color: _showRawJson
                          ? AutoTestColors.primary
                          : AutoTestColors.border,
                    ),
                    onSelected: (bool v) => setState(() => _showRawJson = v),
                  ),
                ],
              ),
            ),
          Expanded(
            child: switch (_activeTab) {
              0 => ApiRequestTabView(
                  entry: e,
                  showRawJson: _showRawJson,
                  fieldSearch: _fieldSearch,
                  highlights: _highlights,
                  onTogglePin: _togglePinField,
                ),
              1 => ApiResponseTabView(
                  entry: e,
                  showRawJson: _showRawJson,
                  fieldSearch: _fieldSearch,
                  highlights: _highlights,
                  onTogglePin: _togglePinField,
                ),
              _ => ApiDiagnosticsTab(
                  entry: e,
                  copiedCurl: _copiedCurl,
                  onCopyCurl: () => setState(() => _copiedCurl = true),
                ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTabLabel(String text, {Color color = AutoTestColors.ink}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
