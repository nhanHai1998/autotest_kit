import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../capture/screen_capture_service.dart';
import '../../../models/recorded_api_entry_model.dart';
import '../../../models/recorded_bug_model.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../api_inspector/api_log_inspector_page.dart';
import '../settings/autotest_settings_page.dart';
import 'widgets/annotation_canvas_step.dart';

/// Full-screen interactive screenshot Bug Annotator + quick bug form + API /
/// Payload field picker + dynamic multi-channel submission.
class BugAnnotatorPage extends StatefulWidget {
  const BugAnnotatorPage({
    super.key,
    required this.capturedImage,
    required this.route,
    required this.deviceSummary,
  });

  final ui.Image? capturedImage;
  final String route;
  final String deviceSummary;

  @override
  State<BugAnnotatorPage> createState() => _BugAnnotatorPageState();
}

class _BugAnnotatorPageState extends State<BugAnnotatorPage> {
  final List<AnnotationStroke> _strokes = <AnnotationStroke>[];
  AnnotationStroke? _activeStroke;
  AnnotationTool _tool = AnnotationTool.rectangle;
  Color _color = const Color(0xFFDF0000);
  bool _includeScreenshot = true;
  int _step = 0;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _expectedCtrl = TextEditingController();

  BugCategory _category = BugCategory.uiLayout;
  BugSeverity _severity = BugSeverity.high;
  late Set<int> _selectedApiSeqs;
  List<HighlightedFieldModel> _highlightedFields = <HighlightedFieldModel>[];
  Set<String> _selectedChannelIds = <String>{};

  bool _submitting = false;
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];

  @override
  void initState() {
    super.initState();
    _includeScreenshot = widget.capturedImage != null;
    if (widget.capturedImage == null) _step = 1;

    final List<RecordedApiEntryModel> relevant =
        AutoTestKit.apiInspector.recentRelevantEntries();
    _selectedApiSeqs = relevant
        .where((RecordedApiEntryModel a) => a.hasAnyIssue)
        .map((RecordedApiEntryModel a) => a.seq)
        .toSet();

    final List<HighlightedFieldModel> autoFields = <HighlightedFieldModel>[];
    for (final RecordedApiEntryModel api in relevant) {
      for (final PayloadViolationModel v in api.payloadViolations) {
        autoFields.add(
          HighlightedFieldModel(
            apiSeq: api.seq,
            apiPath: api.path,
            section: 'request',
            fieldPath: v.fieldPath,
            actualValue: v.actualValue,
            expectedNote: v.expectedValue.isNotEmpty ? v.expectedValue : v.message,
          ),
        );
      }
    }
    _highlightedFields = autoFields;
    if (autoFields.isNotEmpty) {
      _category = BugCategory.wrongApiPayload;
    } else if (_selectedApiSeqs.isNotEmpty) {
      _category = BugCategory.apiServerError;
    }
    _syncDefaultChannels();
  }

  void _syncDefaultChannels() {
    _selectedChannelIds = AutoTestKit.settings.effectiveChannels
        .where((ReportChannelModel c) => c.enabledByDefault)
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _expectedCtrl.dispose();
    super.dispose();
  }

  Future<void> _openApiPicker() async {
    final ({
      Set<int> selectedSeqs,
      List<HighlightedFieldModel> highlightedFields,
    })? res = await Navigator.of(context).push<
        ({
          Set<int> selectedSeqs,
          List<HighlightedFieldModel> highlightedFields,
        })>(
      MaterialPageRoute(
        builder: (_) => ApiLogInspectorPage(
          pickerMode: true,
          initialSelectedSeqs: _selectedApiSeqs,
          initialHighlightedFields: _highlightedFields,
        ),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _selectedApiSeqs = Set<int>.from(res.selectedSeqs);
      _highlightedFields = List<HighlightedFieldModel>.from(
        res.highlightedFields,
      );
      if (_highlightedFields.isNotEmpty && _category == BugCategory.uiLayout) {
        _category = BugCategory.wrongApiPayload;
      }
    });
  }

  Future<void> _openSettingsToBind() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AutoTestSettingsPage()),
    );
    if (!mounted) return;
    setState(_syncDefaultChannels);
  }

  Future<void> _submit() async {
    final String rawTitle = _titleCtrl.text.trim();
    final String title = rawTitle.isNotEmpty
        ? rawTitle
        : '${_category.labelVi} (${widget.route})';

    setState(() {
      _submitting = true;
      _results = const <AutoTestReportResult>[];
    });

    try {
      Uint8List? pngBytes;
      if (_includeScreenshot && widget.capturedImage != null) {
        pngBytes = await AutoTestScreenCapture.renderAnnotatedPng(
          baseImage: widget.capturedImage!,
          strokes: _strokes,
        );
      }

      final List<RecordedApiEntryModel> attachedApis = _selectedApiSeqs.isNotEmpty
          ? AutoTestKit.apiInspector.entriesBySeqs(_selectedApiSeqs)
          : AutoTestKit.apiInspector.recentRelevantEntries();

      final RecordedBugModel bug = RecordedBugModel(
        title: title,
        category: _category,
        severity: _severity,
        description: _descCtrl.text.trim(),
        expectedBehavior: _expectedCtrl.text.trim(),
        route: widget.route,
        timestampIso: DateTime.now().toIso8601String(),
        selectedApiSeqs:
            attachedApis.map((RecordedApiEntryModel a) => a.seq).toList(),
        highlightedFields: _highlightedFields,
        flutterErrors: AutoTestKit.recorder.flutterErrors,
        hasAnnotatedImage: pngBytes != null && pngBytes.isNotEmpty,
      );

      AutoTestKit.recorder.addBugReport(bug);

      final RecordedSessionModel session = AutoTestKit.recorder.buildSession(
        sessionName: title,
        testerName: AutoTestKit.settings.testerName,
        deviceSummary: widget.deviceSummary,
        notes: _descCtrl.text.trim(),
      );
      final String draftYaml = AutoTestKit.recorder.buildDraftYaml(
        appId: AutoTestKit.config.appId,
        apis: attachedApis,
      );

      final AutoTestReportBundle bundle = AutoTestReportBundle(
        kind: AutoTestReportKind.bugReport,
        session: session,
        draftYaml: draftYaml,
        settings: AutoTestKit.settings,
        bug: bug,
        annotatedScreenshotPng: pngBytes,
        attachedApis: attachedApis,
      );

      final List<ReportChannelModel> chosenChannels = AutoTestKit
          .settings
          .effectiveChannels
          .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
          .toList();

      final List<AutoTestReportResult> results =
          await AutoTestKit.reporterHub.dispatchToChannels(
        bundle: bundle,
        channels: chosenChannels,
        sendLocal: true,
      );

      if (!mounted) return;
      setState(() => _results = results);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildFormStep() {
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;
    final int flutterErrs = AutoTestKit.recorder.flutterErrors.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            Chip(
              avatar: const Icon(Icons.route_rounded, size: 16),
              label: Text(widget.route, style: const TextStyle(fontSize: 12)),
            ),
            Chip(
              avatar: const Icon(Icons.touch_app_rounded, size: 16),
              label: Text(
                '${AutoTestKit.recorder.steps.length} bước tái hiện',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            if (_includeScreenshot && widget.capturedImage != null)
              Chip(
                avatar: const Icon(Icons.image_rounded, size: 16),
                label: Text(
                  'Ảnh khoanh (${_strokes.length} nét)',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            if (flutterErrs > 0)
              Chip(
                backgroundColor: const Color(0xFFFEE2E2),
                label: Text(
                  '$flutterErrs lỗi UI/Overflow',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Loại lỗi:',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final BugCategory c in BugCategory.values)
              ChoiceChip(
                label: Text(c.labelVi, style: const TextStyle(fontSize: 12)),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Mức độ:',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            for (final BugSeverity s in BugSeverity.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(s.labelVi),
                  selected: _severity == s,
                  onSelected: (_) => setState(() => _severity = s),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Tiêu đề ngắn',
            hintText: 'VD: Thanh toán gửi thiếu warehouseId ở topping',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _descCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Mô tả lỗi gặp phải',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _expectedCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Kỳ vọng đúng (tuỳ chọn)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          color: const Color(0xFFF3F4F6),
          child: ListTile(
            leading: const Icon(Icons.api_rounded, color: Color(0xFF7C3AED)),
            title: Text(
              'API & Trường Data đính kèm (${_selectedApiSeqs.length} API, ${_highlightedFields.length} trường)',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Chạm để chọn API gửi sai payload hoặc ghim đúng dòng JSON bị sai',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openApiPicker,
          ),
        ),
        if (_highlightedFields.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          for (final HighlightedFieldModel f in _highlightedFields)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '📌 ${f.apiPath} → ${f.section}.${f.fieldPath} = ${f.actualValue}'
                '${f.expectedNote.isNotEmpty ? ' (kỳ vọng: ${f.expectedNote})' : ''}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5B21B6)),
              ),
            ),
        ],
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Kênh gửi báo cáo:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
            TextButton.icon(
              onPressed: _openSettingsToBind,
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: Text(channels.isEmpty ? 'Gán kênh ngay' : 'Quản lý kênh'),
            ),
          ],
        ),
        if (channels.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Chưa gán kênh Discord / Jira / Slack nào. Bạn vẫn có thể lưu local, hoặc bấm "Gán kênh ngay" để dán Webhook của riêng bạn.',
              style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
            ),
          )
        else
          for (final ReportChannelModel ch in channels)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(ch.name),
              subtitle: Text(ch.safeSummary, style: const TextStyle(fontSize: 12)),
              value: _selectedChannelIds.contains(ch.id),
              onChanged: (bool? v) {
                setState(() {
                  if (v == true) {
                    _selectedChannelIds.add(ch.id);
                  } else {
                    _selectedChannelIds.remove(ch.id);
                  }
                });
              },
            ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            if (widget.capturedImage != null)
              OutlinedButton.icon(
                onPressed: _submitting ? null : () => setState(() => _step = 0),
                icon: const Icon(Icons.brush_rounded, size: 18),
                label: const Text('Khoanh lại'),
              ),
            const Spacer(),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(_submitting ? 'Đang gửi...' : 'Gửi báo cáo lỗi'),
            ),
          ],
        ),
        if (_results.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          for (final AutoTestReportResult r in _results)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: r.success
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${r.success ? '✅' : '❌'} [${r.reporterId}] ${r.message}'
                '${r.referenceUrl.isNotEmpty ? '\n${r.referenceUrl}' : ''}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          if (AutoTestKit.recorder.isRecording.value) ...<Widget>[
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Tiếp tục chạy & ghi tiếp test case'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('Dừng ghi & gửi hành trình ngay'),
              ),
            ),
          ] else
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Quay lại ứng dụng'),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _step == 0 ? 'Khoanh vùng lỗi trên ảnh' : 'Mô tả & Gửi báo cáo lỗi',
        ),
      ),
      body: _step == 0 && widget.capturedImage != null
          ? AnnotationCanvasStep(
              image: widget.capturedImage!,
              strokes: _strokes,
              activeStroke: _activeStroke,
              selectedTool: _tool,
              selectedColor: _color,
              onSelectTool: (AnnotationTool t) => setState(() => _tool = t),
              onSelectColor: (Color c) => setState(() => _color = c),
              onPanStart: (Offset norm) => setState(() {
                _activeStroke = AnnotationStroke(
                  tool: _tool,
                  points: <Offset>[norm],
                  color: _color,
                );
              }),
              onPanUpdate: (Offset norm) {
                if (_activeStroke == null) return;
                setState(() {
                  final List<Offset> pts = _tool == AnnotationTool.freehand
                      ? <Offset>[..._activeStroke!.points, norm]
                      : <Offset>[_activeStroke!.points.first, norm];
                  _activeStroke = AnnotationStroke(
                    tool: _activeStroke!.tool,
                    points: pts,
                    color: _activeStroke!.color,
                  );
                });
              },
              onPanEnd: () {
                if (_activeStroke == null) return;
                setState(() {
                  _strokes.add(_activeStroke!);
                  _activeStroke = null;
                });
              },
              onUndo: () => setState(() => _strokes.removeLast()),
              onClear: () => setState(_strokes.clear),
              onSkipScreenshot: () => setState(() {
                _includeScreenshot = false;
                _step = 1;
              }),
              onContinue: () => setState(() {
                _includeScreenshot = true;
                _step = 1;
              }),
            )
          : _buildFormStep(),
    );
  }
}
