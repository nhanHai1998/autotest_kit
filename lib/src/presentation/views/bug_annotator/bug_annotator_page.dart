import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../capture/screen_capture_service.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/recorded_api_entry_model.dart';
import '../../../models/recorded_bug_model.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../storage/saved_cases_store.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import '../../widgets/channel_picker_section.dart';
import '../api_inspector/api_log_inspector_page.dart';
import '../settings/widgets/channel_editor_dialog.dart';
import 'widgets/annotation_canvas_step.dart';

/// Full-screen interactive screenshot Bug Annotator + modern bug form + API /
/// Payload field picker + unified multi-channel submission.
class BugAnnotatorPage extends StatefulWidget {
  const BugAnnotatorPage({
    super.key,
    required this.capturedImage,
    required this.route,
    required this.deviceSummary,
    this.initialSelectedApiSeqs = const <int>{},
    this.initialHighlightedFields = const <HighlightedFieldModel>[],
    this.initialCategory,
    this.initialSeverity,
    this.initialTitle = '',
    this.initialDescription = '',
    this.initialExpectedBehavior = '',
    this.initialStep = 0,
  });

  final ui.Image? capturedImage;
  final String route;
  final String deviceSummary;
  final Set<int> initialSelectedApiSeqs;
  final List<HighlightedFieldModel> initialHighlightedFields;
  final BugCategory? initialCategory;
  final BugSeverity? initialSeverity;
  final String initialTitle;
  final String initialDescription;
  final String initialExpectedBehavior;
  final int initialStep;

  @override
  State<BugAnnotatorPage> createState() => _BugAnnotatorPageState();
}

class _BugAnnotatorPageState extends State<BugAnnotatorPage> {
  final List<AnnotationStroke> _strokes = <AnnotationStroke>[];
  AnnotationStroke? _activeStroke;
  AnnotationTool _tool = AnnotationTool.rectangle;
  Color _color = const Color(0xFFDC2626);
  bool _includeScreenshot = true;
  int _step = 0;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _expectedCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  BugCategory _category = BugCategory.uiLayout;
  BugSeverity _severity = BugSeverity.high;
  late Set<int> _selectedApiSeqs;
  List<HighlightedFieldModel> _highlightedFields = <HighlightedFieldModel>[];
  Set<String> _selectedChannelIds = <String>{};

  bool _submitting = false;
  String _warningNotice = '';
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];

  @override
  void initState() {
    super.initState();
    _includeScreenshot = widget.capturedImage != null;
    _step = widget.capturedImage == null ? 1 : widget.initialStep.clamp(0, 1);
    if (widget.initialTitle.isNotEmpty) {
      _titleCtrl.text = widget.initialTitle;
    }
    if (widget.initialDescription.isNotEmpty) {
      _descCtrl.text = widget.initialDescription;
    }
    if (widget.initialExpectedBehavior.isNotEmpty) {
      _expectedCtrl.text = widget.initialExpectedBehavior;
    }
    if (widget.initialSeverity != null) {
      _severity = widget.initialSeverity!;
    }

    final List<RecordedApiEntryModel> relevant =
        AutoTestKit.apiInspector.recentRelevantEntries();
    _selectedApiSeqs = <int>{
      ...relevant
          .where((RecordedApiEntryModel a) => a.hasAnyIssue)
          .map((RecordedApiEntryModel a) => a.seq),
      ...AutoTestKit.apiInspector.pinnedApiSeqs.value,
      ...widget.initialSelectedApiSeqs,
    };

    final List<HighlightedFieldModel> autoFields = <HighlightedFieldModel>[
      ...widget.initialHighlightedFields,
    ];
    for (final HighlightedFieldModel h
        in AutoTestKit.apiInspector.pinnedFields.value) {
      final bool exists = autoFields.any(
        (HighlightedFieldModel x) =>
            x.apiSeq == h.apiSeq &&
            x.section == h.section &&
            x.fieldPath == h.fieldPath,
      );
      if (!exists) autoFields.add(h);
    }
    for (final RecordedApiEntryModel api in relevant) {
      for (final PayloadViolationModel v in api.payloadViolations) {
        final bool alreadyAdded = autoFields.any(
          (HighlightedFieldModel h) =>
              h.apiSeq == api.seq && h.fieldPath == v.fieldPath,
        );
        if (!alreadyAdded) {
          autoFields.add(
            HighlightedFieldModel(
              apiSeq: api.seq,
              apiPath: api.path,
              section: 'request',
              fieldPath: v.fieldPath,
              actualValue: v.actualValue,
              expectedNote:
                  v.expectedValue.isNotEmpty ? v.expectedValue : v.message,
            ),
          );
        }
      }
    }
    _highlightedFields = autoFields;
    final bool openedFromApi =
        widget.initialSelectedApiSeqs.isNotEmpty ||
        widget.initialHighlightedFields.isNotEmpty ||
        AutoTestKit.apiInspector.pinnedFields.value.isNotEmpty;

    if (widget.initialCategory != null) {
      _category = widget.initialCategory!;
    } else if (openedFromApi && autoFields.isNotEmpty) {
      _category = BugCategory.wrongApiPayload;
      if (_titleCtrl.text.isEmpty && widget.initialHighlightedFields.isNotEmpty) {
        final HighlightedFieldModel first =
            widget.initialHighlightedFields.first;
        _titleCtrl.text =
            'Sai dữ liệu ${first.section}.${first.fieldPath} (${first.apiPath})';
      }
    } else if (openedFromApi && _selectedApiSeqs.isNotEmpty) {
      _category = BugCategory.apiServerError;
    } else {
      _category = BugCategory.uiLayout;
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
    _scrollCtrl.dispose();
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

  Future<void> _connectChannelInline() async {
    final ReportChannelModel? saved = await ChannelEditorDialog.show(
      context,
      initialKind: ReportChannelKind.discord,
      testerName: AutoTestKit.settings.testerName,
    );
    if (saved == null || !mounted) return;
    final List<ReportChannelModel> nextList = List<ReportChannelModel>.from(
      AutoTestKit.settings.effectiveChannels,
    )..add(saved);
    await AutoTestKit.saveSettings(
      AutoTestRuntimeSettings(
        testerName: AutoTestKit.settings.testerName,
        channels: List<ReportChannelModel>.unmodifiable(nextList),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedChannelIds.add(saved.id);
    });
  }

  Future<void> _submit({bool allowLocalOnly = false}) async {
    final List<ReportChannelModel> allChannels =
        AutoTestKit.settings.effectiveChannels;
    final List<ReportChannelModel> chosenChannels = allChannels
        .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
        .toList();

    if (!allowLocalOnly && chosenChannels.isEmpty) {
      if (allChannels.isEmpty) {
        final String? action = await showCupertinoDialog<String>(
          context: context,
          builder: (BuildContext ctx) => CupertinoAlertDialog(
            title: const Text('Chưa gắn kênh nhận báo cáo'),
            content: const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Bạn chưa kết nối Webhook Discord / Jira / Slack nào nên báo cáo chưa thể gửi đi cho Dev.\n\nBạn muốn gắn kênh ngay bây giờ không?',
              ),
            ),
            actions: <Widget>[
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(ctx).pop('connect'),
                child: const Text('Gắn Webhook ngay'),
              ),
              CupertinoDialogAction(
                onPressed: () => Navigator.of(ctx).pop('local'),
                child: const Text('Chỉ lưu trên máy'),
              ),
              CupertinoDialogAction(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Huỷ'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (action == 'connect') {
          await _connectChannelInline();
        } else if (action == 'local') {
          await _submit(allowLocalOnly: true);
        }
        return;
      }

      final String? action = await showCupertinoDialog<String>(
        context: context,
        builder: (BuildContext ctx) => CupertinoAlertDialog(
          title: const Text('Chưa chọn Dev / Kênh nhận'),
          content: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Bạn đã lưu ${allChannels.length} kênh nhưng chưa tick chọn người nhận nào. Hãy chọn ít nhất 1 Dev để gửi đi.',
            ),
          ),
          actions: <Widget>[
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(ctx).pop('pick'),
              child: const Text('Chọn kênh nhận'),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.of(ctx).pop('local'),
              child: const Text('Chỉ lưu trên máy'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (action == 'local') {
        await _submit(allowLocalOnly: true);
      } else if (action == 'pick') {
        setState(() {
          _warningNotice =
              'Vui lòng chọn ít nhất 1 Dev / Kênh nhận bên dưới rồi bấm Gửi lại.';
        });
        if (_scrollCtrl.hasClients) {
          await _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          );
        }
      }
      return;
    }

    final String title = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : '${_category.labelVi} tại ${widget.route}';

    setState(() {
      _submitting = true;
      _warningNotice = '';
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

      final List<RecordedApiEntryModel> attachedApis = AutoTestKit
          .apiInspector
          .entries
          .where((RecordedApiEntryModel a) => _selectedApiSeqs.contains(a.seq))
          .toList();

      final RecordedBugModel bug = RecordedBugModel(
        title: title,
        category: _category,
        severity: _severity,
        description: _descCtrl.text.trim(),
        expectedBehavior: _expectedCtrl.text.trim(),
        route: widget.route,
        timestampIso: DateTime.now().toIso8601String(),
        selectedApiSeqs: _selectedApiSeqs.toList()..sort(),
        highlightedFields: List<HighlightedFieldModel>.unmodifiable(
          _highlightedFields,
        ),
        flutterErrors: AutoTestKit.recorder.flutterErrors,
        hasAnnotatedImage: pngBytes != null && pngBytes.isNotEmpty,
      );

      AutoTestKit.recorder.addBugReport(bug);

      final RecordedSessionModel session = AutoTestKit.recorder.buildSession(
        sessionName: title,
        testerName: AutoTestKit.settings.testerName,
        deviceSummary: widget.deviceSummary,
        notes: _descCtrl.text.trim(),
        expectedResult: _expectedCtrl.text.trim(),
      );
      if (session.steps.isNotEmpty) {
        await AutoTestKit.savedCases.upsert(
          SavedTestCaseModel.fromSession(
            session,
            initialStatus: SavedCaseStatus.failed,
            note: _descCtrl.text.trim(),
          ),
        );
      }
      final String draftYaml = AutoTestKit.recorder.buildDraftYaml(
        appId: AutoTestKit.config.appId,
        apis: attachedApis,
      );
      final String screenMapsJson =
          SessionArtifactsBuilder.buildScreenMapsJson(session);

      final AutoTestReportBundle bundle = AutoTestReportBundle(
        kind: AutoTestReportKind.bugReport,
        session: session,
        draftYaml: draftYaml,
        screenMapsJson: screenMapsJson,
        settings: AutoTestKit.settings,
        bug: bug,
        annotatedScreenshotPng: pngBytes,
        attachedApis: attachedApis,
      );

      final List<AutoTestReportResult> results =
          await AutoTestKit.reporterHub.dispatchToChannels(
        bundle: bundle,
        channels: chosenChannels,
        sendLocal: true,
      );

      if (!mounted) return;
      final bool allRemoteOk = results
          .where((AutoTestReportResult r) => r.reporterId != 'local')
          .every((AutoTestReportResult r) => r.success);
      if (results.any((AutoTestReportResult r) => r.success) && allRemoteOk) {
        AutoTestKit.apiInspector.clearPinnedBugs();
        // Remember chosen dev/channels as active default for the next bug in this task.
        if (_selectedChannelIds.isNotEmpty) {
          final List<ReportChannelModel> updatedChannels = AutoTestKit
              .settings
              .effectiveChannels
              .map(
                (ReportChannelModel c) => c.copyWith(
                  enabledByDefault: _selectedChannelIds.contains(c.id),
                ),
              )
              .toList();
          await AutoTestKit.saveSettings(
            AutoTestRuntimeSettings(
              testerName: AutoTestKit.settings.testerName,
              channels: List<ReportChannelModel>.unmodifiable(updatedChannels),
            ),
          );
        }
      }
      setState(() => _results = results);
      if (_scrollCtrl.hasClients) {
        await _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildBottomBar() {
    final List<ReportChannelModel> allChannels =
        AutoTestKit.settings.effectiveChannels;
    final List<ReportChannelModel> chosenChannels = allChannels
        .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
        .toList();
    final bool hasFailure = _results.any((AutoTestReportResult r) => !r.success);

    if (_results.isNotEmpty) {
      if (hasFailure) {
        return Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.ink,
                    side: const BorderSide(color: AutoTestColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Đóng'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AutoTestColors.danger,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _submitting ? null : () => _submit(),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Thử gửi lại',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      if (AutoTestKit.recorder.isRecording.value) {
        return Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.ink,
                    side: const BorderSide(color: AutoTestColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: const Text('Dừng ghi'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AutoTestColors.success,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text(
                    'Tiếp tục chạy & ghi tiếp',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      return SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AutoTestColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(false),
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Quay lại ứng dụng'),
        ),
      );
    }

    final String submitLabel = _submitting
        ? 'Đang gửi báo cáo...'
        : allChannels.isEmpty
            ? 'Chưa gắn Webhook · Bấm để gắn'
            : chosenChannels.isEmpty
                ? 'Chọn Dev / Kênh để gửi'
                : chosenChannels.length == 1
                    ? 'Gửi tới ${chosenChannels.first.name}'
                    : 'Gửi tới ${chosenChannels.length} kênh';

    return Row(
      children: <Widget>[
        if (widget.capturedImage != null) ...<Widget>[
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.ink,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => setState(() => _step = 0),
              icon: const Icon(Icons.brush_rounded, size: 17),
              label: const Text('Sửa ảnh'),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: chosenChannels.isEmpty
                    ? AutoTestColors.warning
                    : AutoTestColors.danger,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _submitting ? null : () => _submit(),
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      chosenChannels.isEmpty
                          ? Icons.add_link_rounded
                          : Icons.send_rounded,
                      size: 18,
                    ),
              label: Text(
                submitLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormStep() {
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;
    final int flutterErrs = AutoTestKit.recorder.flutterErrors.length;

    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        if (_results.isNotEmpty) ...<Widget>[
          for (final AutoTestReportResult r in _results)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AutoTestStatusBanner(
                message: '[${r.reporterId}] ${r.message}'
                    '${r.referenceUrl.isNotEmpty ? '\n${r.referenceUrl}' : ''}',
                isSuccess: r.success,
              ),
            ),
          const SizedBox(height: 6),
        ],
        if (_warningNotice.isNotEmpty) ...<Widget>[
          AutoTestStatusBanner(
            message: _warningNotice,
            isSuccess: false,
            onClose: () => setState(() => _warningNotice = ''),
          ),
          const SizedBox(height: 12),
        ],
        // Context Pills
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            AutoTestBadge(
              label: widget.route,
              color: AutoTestColors.primary,
              backgroundColor: AutoTestColors.primarySoft,
              icon: Icons.route_rounded,
            ),
            AutoTestBadge(
              label: '${AutoTestKit.recorder.steps.length} bước tái hiện',
              color: AutoTestColors.inkSecondary,
              backgroundColor: AutoTestColors.surface,
              icon: Icons.touch_app_rounded,
            ),
            if (_includeScreenshot && widget.capturedImage != null)
              AutoTestBadge(
                label: 'Ảnh khoanh (${_strokes.length} nét)',
                color: AutoTestColors.success,
                backgroundColor: AutoTestColors.successSoft,
                icon: Icons.image_rounded,
              ),
            if (flutterErrs > 0)
              AutoTestBadge(
                label: '$flutterErrs lỗi Flutter UI',
                color: AutoTestColors.danger,
                backgroundColor: AutoTestColors.dangerSoft,
                icon: Icons.warning_amber_rounded,
              ),
          ],
        ),
        const SizedBox(height: 14),

        // 1. Classification & Description
        AutoTestCard(
          title: 'Mô tả lỗi',
          icon: Icons.bug_report_outlined,
          iconColor: AutoTestColors.danger,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _titleCtrl,
                decoration: autoTestInputDecoration(
                  label: 'Tiêu đề lỗi *',
                  hint: 'VD: Lệch chữ ở hộp thoại thanh toán / sai warehouseId',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Phân loại',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: BugCategory.values.map((BugCategory cat) {
                  final bool selected = _category == cat;
                  return ChoiceChip(
                    label: Text(cat.labelVi, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    selectedColor: AutoTestColors.primarySoft,
                    side: BorderSide(
                      color: selected
                          ? AutoTestColors.primary
                          : AutoTestColors.border,
                    ),
                    onSelected: (_) => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              const Text(
                'Mức độ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: BugSeverity.values.map((BugSeverity sev) {
                  final bool selected = _severity == sev;
                  return ChoiceChip(
                    label: Text(sev.labelVi, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    selectedColor: AutoTestColors.dangerSoft,
                    side: BorderSide(
                      color: selected
                          ? AutoTestColors.danger
                          : AutoTestColors.border,
                    ),
                    onSelected: (_) => setState(() => _severity = sev),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: autoTestInputDecoration(
                  label: 'Chi tiết thực tế xảy ra',
                  hint: 'Mô tả ngắn gọn lỗi bạn đang thấy...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _expectedCtrl,
                decoration: autoTestInputDecoration(
                  label: 'Kết quả kỳ vọng (tuỳ chọn)',
                  hint: 'Đáng lẽ phải hiển thị / gửi dữ liệu thế nào?',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. API & Payload Attachment
        AutoTestCard(
          title: 'Đính kèm API & Trường Data sai',
          subtitle:
              '${_selectedApiSeqs.length} API đã chọn · ${_highlightedFields.length} trường nghi sai',
          icon: Icons.api_rounded,
          iconColor: AutoTestColors.violet,
          trailing: FilledButton.tonalIcon(
            onPressed: _openApiPicker,
            icon: const Icon(Icons.data_object_rounded, size: 16),
            label: const Text('Chọn API', style: TextStyle(fontSize: 12)),
          ),
          child: _highlightedFields.isEmpty
              ? const Text(
                  'Bấm "Chọn API" nếu muốn đính kèm log Request/Response hoặc chạm thẳng vào field JSON sai.',
                  style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
                )
              : Column(
                  children: _highlightedFields.map((HighlightedFieldModel f) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AutoTestColors.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AutoTestColors.warning.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${f.fieldPath} = ${f.actualValue}'
                              '${f.expectedNote.isNotEmpty ? ' (kỳ vọng: ${f.expectedNote})' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: AutoTestColors.ink,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => setState(() {
                              _highlightedFields = _highlightedFields
                                  .where((HighlightedFieldModel x) => x != f)
                                  .toList();
                            }),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 14),

        // 3. Per-Dev / Multi-Channel Selector
        ChannelPickerSection(
          title: 'Gửi báo lỗi cho Dev / Kênh nào?',
          subtitle: 'Chọn nhanh đúng kênh Dev phụ trách task này (tự nhớ cho lần gửi sau)',
          channels: channels,
          selectedIds: _selectedChannelIds,
          onChanged: (Set<String> next) => setState(() {
            _selectedChannelIds = next;
            if (next.isNotEmpty) _warningNotice = '';
          }),
          onAddChannel: _connectChannelInline,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 0 && widget.capturedImage != null) {
      return Scaffold(
        backgroundColor: AutoTestColors.darkGlass,
        appBar: AppBar(
          backgroundColor: AutoTestColors.darkGlass,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'Khoanh vùng lỗi trên ảnh',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        body: AnnotationCanvasStep(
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
        ),
      );
    }

    return AutoTestPageShell(
      title: 'Báo cáo lỗi',
      subtitle: '${AutoTestKit.config.appName} · ${widget.deviceSummary}',
      bottomBar: _buildBottomBar(),
      body: _buildFormStep(),
    );
  }
}
