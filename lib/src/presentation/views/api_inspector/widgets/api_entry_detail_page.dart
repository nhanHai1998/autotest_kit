import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'api_diagnostics_tab.dart';
import 'api_entry_detail_sections.dart';
import 'api_json_field_list.dart';
import 'network_chaos_sheet.dart';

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

  Future<void> _pinApiCallAssertion() async {
    final RecordedApiEntryModel e = widget.entry;
    if (!AutoTestKit.recorder.isRecording.value) {
      AutoTestToast.show(
        context,
        'Bấm "Ghi" trên thanh QA trước để ghim bước kiểm tra API vào Test Case.',
      );
      return;
    }
    final String? chosenRule = await showCupertinoModalPopup<String>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: Text('Ghim kiểm tra API ${e.method} ${e.path}'),
        message: Text('Lần gọi gần nhất: HTTP ${e.statusCode}'),
        actions: <Widget>[
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('2xx'),
            child: const Text('Kiểm tra API được gọi & thành công (HTTP 2xx)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('${e.statusCode}'),
            child: Text('Kiểm tra đúng mã HTTP ${e.statusCode}'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop('error'),
            child: const Text('Kiểm tra API trả lỗi / từ chối (4xx)'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Huỷ'),
        ),
      ),
    );
    if (chosenRule == null || !mounted) return;
    final String expected = chosenRule == '2xx' ? '' : chosenRule;
    AutoTestKit.recorder.addAssertStep(
      hit: SemanticsHitResult(
        identifier: e.path,
        label: '${e.method} ${e.path}',
        value: 'HTTP ${e.statusCode}',
        area: 0,
        bounds: const RecordedBoundsModel(left: 0, top: 0, right: 0, bottom: 0),
      ),
      rule: AssertRuleType.apiResponse,
      expectedValue: expected,
      note: 'Kiểm tra gọi API ${e.method} ${e.path} (${chosenRule.toUpperCase()})',
    );
    AutoTestToast.show(
      context,
      '✅ Đã ghim kiểm tra API ${e.path} vào Test Case!',
    );
  }

  Future<void> _pinFieldAsTestAssertion({
    required String section,
    required String fieldPath,
    required String actualValue,
  }) async {
    final RecordedApiEntryModel e = widget.entry;
    final bool isResponse = section.toLowerCase().contains('response');
    final TextEditingController expectedCtrl = TextEditingController(
      text: actualValue,
    );
    final ({String mode, String expected})? picked =
        await showAutoTestDialog<({String mode, String expected})>(
      context: context,
      builder: (BuildContext ctx) => AutoTestDialog(
        title: 'Ghim kiểm tra ${isResponse ? 'Response' : 'Request'}',
        subtitle: '${e.method} ${e.path}',
        icon: CupertinoIcons.checkmark_shield_fill,
        iconColor: AutoTestColors.success,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Trường: $fieldPath',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: AutoTestColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Giá trị PHẢI BẰNG để case Đạt (sửa được nếu muốn):',
              style: TextStyle(
                fontSize: 12,
                color: AutoTestColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            CupertinoTextField(
              controller: expectedCtrl,
              placeholder: 'VD: 1, true, 50000...',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13.5),
            ),
          ],
        ),
        actions: <Widget>[
          AutoTestButton(
            label: 'Chỉ cần không null',
            variant: AutoTestButtonVariant.secondary,
            size: AutoTestButtonSize.compact,
            onPressed: () => Navigator.of(ctx).pop(
              (mode: 'notNull', expected: ''),
            ),
          ),
          AutoTestButton(
            label: 'Ghim đúng giá trị',
            variant: AutoTestButtonVariant.primary,
            color: AutoTestColors.success,
            size: AutoTestButtonSize.compact,
            onPressed: () => Navigator.of(ctx).pop(
              (mode: 'eq', expected: expectedCtrl.text.trim()),
            ),
          ),
        ],
      ),
    );
    expectedCtrl.dispose();
    if (picked == null || !mounted) return;
    final String expr = switch ((isResponse, picked.mode)) {
      (true, 'eq') => 'resEq:$fieldPath=${picked.expected}',
      (true, _) => 'resNotNull:$fieldPath',
      (false, 'eq') => 'eq:$fieldPath=${picked.expected}',
      (false, _) => 'notNull:$fieldPath',
    };
    AutoTestKit.recorder.addAssertStep(
      hit: SemanticsHitResult(
        identifier: e.path,
        label: '${isResponse ? 'Response' : 'Request'} $fieldPath',
        value: picked.expected.isNotEmpty ? picked.expected : actualValue,
        area: 0,
        bounds: const RecordedBoundsModel(left: 0, top: 0, right: 0, bottom: 0),
      ),
      rule: AssertRuleType.apiPayload,
      expectedValue: expr,
      note: picked.mode == 'eq'
          ? 'Check ${isResponse ? 'Response' : 'Request'} $fieldPath == ${picked.expected}'
          : 'Check ${isResponse ? 'Response' : 'Request'} $fieldPath không null',
    );
    AutoTestToast.show(
      context,
      picked.mode == 'eq'
          ? '✅ Đã ghim: $fieldPath phải bằng "${picked.expected}"!'
          : '✅ Đã ghim: $fieldPath không được null!',
    );
  }

  Future<void> _togglePinField({
    required String section,
    required String fieldPath,
    required String actualValue,
  }) async {
    if (!widget.pickerMode && AutoTestKit.recorder.isRecording.value) {
      final String? action = await showCupertinoModalPopup<String>(
        context: context,
        builder: (BuildContext ctx) => CupertinoActionSheet(
          title: Text('$fieldPath = $actualValue'),
          actions: <Widget>[
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('assert'),
              child: const Text('Ghim kiểm tra trường này vào Test Case'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop('bug'),
              child: const Text('Ghim vào Phiếu báo lỗi'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
        ),
      );
      if (action == null || !mounted) return;
      if (action == 'assert') {
        await _pinFieldAsTestAssertion(
          section: section,
          fieldPath: fieldPath,
          actualValue: actualValue,
        );
        return;
      }
    }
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
        if (!widget.pickerMode) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: AutoTestIconButton(
              tooltip: 'Ép lỗi API này (Network Chaos)',
              icon: CupertinoIcons.wifi_exclamationmark,
              color: AutoTestColors.warning,
              backgroundColor: AutoTestColors.warningSoft,
              onPressed: () => showNetworkChaosSheet(
                context,
                prefillPath: e.path,
                prefillMethod: e.method,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: AutoTestButton(
              label: 'Ghim Case',
              icon: CupertinoIcons.checkmark_shield_fill,
              color: AutoTestColors.success,
              variant: AutoTestButtonVariant.tonal,
              size: AutoTestButtonSize.compact,
              pill: true,
              onPressed: _pinApiCallAssertion,
            ),
          ),
        ],
        if (widget.pickerMode)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: AutoTestButton(
              label: 'Chọn (${_highlights.length})',
              variant: AutoTestButtonVariant.primary,
              size: AutoTestButtonSize.compact,
              pill: true,
              onPressed: () => Navigator.of(context).pop(_highlights),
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
                        hint: 'Chạm dòng để ghim kiểm tra vào Case hoặc báo lỗi...',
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
