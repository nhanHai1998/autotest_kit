import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/recorded_step_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../storage/saved_cases_store.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import '../../widgets/channel_picker_section.dart';
import '../settings/widgets/channel_editor_dialog.dart';

/// Fast, zero-friction confirmation screen shown when QA stops recording.
///
/// Auto-fills Case Code, Module, and Title from the recorded journey so QA
/// ONLY needs to fill 1 box ("Kết quả đúng mong muốn") — or pick a 1-tap quick
/// chip — and optionally mark the run as an approved Golden Baseline.
class SessionReviewPage extends StatefulWidget {
  const SessionReviewPage({super.key, required this.deviceSummary});

  final String deviceSummary;

  @override
  State<SessionReviewPage> createState() => _SessionReviewPageState();
}

class _SessionReviewPageState extends State<SessionReviewPage> {
  static const List<String> _quickExpectedChips = <String>[
    'Đúng hết như vừa thao tác',
    'Thanh toán / Lưu thành công, số tiền khớp',
    'Hiển thị đủ dữ liệu, không lỗi API',
  ];

  late final TextEditingController _codeCtrl;
  late final TextEditingController _suiteCtrl;
  late final TextEditingController _nameCtrl;
  final TextEditingController _expectedCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _isBaseline = false;
  bool _showAdvanced = false;
  Set<String> _selectedChannelIds = <String>{};
  final Set<int> _selectedStepIndices = <int>{};
  bool _submitting = false;
  String _warningNotice = '';
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];

  @override
  void initState() {
    super.initState();
    final String guessedModule = _inferModuleFromSteps();
    final DateTime now = DateTime.now();
    final String shortSeq =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    _suiteCtrl = TextEditingController(text: guessedModule);
    _codeCtrl = TextEditingController(
      text: 'TC_${guessedModule.toUpperCase()}_$shortSeq',
    );
    _nameCtrl = TextEditingController(
      text: 'Hành trình $guessedModule (${AutoTestKit.recorder.steps.length} bước)',
    );
    _syncChannels();
  }

  String _inferModuleFromSteps() {
    final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
    for (int i = steps.length - 1; i >= 0; i--) {
      final String r = steps[i].route.trim();
      if (r.isEmpty || r == '/') continue;
      final List<String> segs = r
          .replaceAll('/~', '')
          .split('/')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      if (segs.isNotEmpty) {
        final String clean = segs.first
            .toLowerCase()
            .replaceAll(RegExp(r'^app_'), '')
            .replaceAll(RegExp(r'[^a-z0-9_]+'), '');
        if (clean.isNotEmpty) return clean;
      }
    }
    return 'recorded';
  }

  void _syncChannels() {
    _selectedChannelIds = AutoTestKit.settings.effectiveChannels
        .where(
          (ReportChannelModel c) =>
              c.enabledByDefault &&
              c.kind != ReportChannelKind.jiraAutomation &&
              c.kind != ReportChannelKind.jiraRest,
        )
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _suiteCtrl.dispose();
    _nameCtrl.dispose();
    _expectedCtrl.dispose();
    _notesCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _previewPath() {
    final RecordedSessionModel preview = RecordedSessionModel(
      caseCode: _codeCtrl.text.trim(),
      suiteName: _suiteCtrl.text.trim(),
      sessionName: _nameCtrl.text.trim(),
      appId: AutoTestKit.config.appId,
      appName: AutoTestKit.config.appName,
      environment: AutoTestKit.config.environment,
      startedAtIso: '',
      endedAtIso: '',
    );
    return preview.recommendedYamlPath;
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

  Future<void> _export({required bool sendToRemoteChannels}) async {
    final List<ReportChannelModel> allChannels =
        AutoTestKit.settings.effectiveChannels;
    final List<ReportChannelModel> chosen = sendToRemoteChannels
        ? allChannels
            .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
            .toList()
        : const <ReportChannelModel>[];

    if (sendToRemoteChannels && chosen.isEmpty) {
      if (allChannels.isEmpty) {
        final String? action = await showCupertinoDialog<String>(
          context: context,
          builder: (BuildContext ctx) => CupertinoAlertDialog(
            title: const Text('Chưa gắn kênh nhận hành trình'),
            content: const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Bạn chưa kết nối Webhook Discord / Slack / Custom nào nên chưa thể gửi hành trình đi.\n\nBạn muốn gắn kênh ngay không?',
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
                child: const Text('Chỉ lưu máy'),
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
          await _export(sendToRemoteChannels: false);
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
              'Bạn đã lưu ${allChannels.length} kênh nhưng chưa tick chọn người nhận nào. Hãy chọn ít nhất 1 Dev rồi bấm Gửi lại.',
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
              child: const Text('Chỉ lưu máy'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (action == 'local') {
        await _export(sendToRemoteChannels: false);
      } else if (action == 'pick') {
        setState(() {
          _warningNotice =
              'Vui lòng chọn ít nhất 1 Dev / Kênh nhận bên dưới rồi bấm Gửi lại.';
        });
      }
      return;
    }

    setState(() {
      _submitting = true;
      _warningNotice = '';
      _results = const <AutoTestReportResult>[];
    });
    try {
      final RecordedSessionModel session = AutoTestKit.recorder.buildSession(
        caseCode: _codeCtrl.text.trim(),
        suiteName: _suiteCtrl.text.trim(),
        expectedResult: _expectedCtrl.text.trim(),
        sessionName: _nameCtrl.text.trim(),
        testerName: AutoTestKit.settings.testerName,
        deviceSummary: widget.deviceSummary,
        notes: _notesCtrl.text.trim(),
        isBaseline: _isBaseline,
      );
      if (session.steps.isNotEmpty) {
        await AutoTestKit.savedCases.upsert(
          SavedTestCaseModel.fromSession(
            session,
            initialStatus: _isBaseline
                ? SavedCaseStatus.passed
                : (session.bugs.isNotEmpty
                    ? SavedCaseStatus.failed
                    : SavedCaseStatus.untested),
          ),
        );
      }
      final String draftYaml = AutoTestKit.recorder.buildDraftYaml(
        appId: AutoTestKit.config.appId,
      );
      final String excelCsv = SessionArtifactsBuilder.buildExcelCsv(session);
      final String aiPrompt = SessionArtifactsBuilder.buildAiPrompt(session);
      final String screenMapsJson =
          SessionArtifactsBuilder.buildScreenMapsJson(session);

      final AutoTestReportBundle bundle = AutoTestReportBundle(
        kind: AutoTestReportKind.recordedFlow,
        session: session,
        draftYaml: draftYaml,
        excelStepsCsv: excelCsv,
        aiPromptMarkdown: aiPrompt,
        screenMapsJson: screenMapsJson,
        settings: AutoTestKit.settings,
        attachedApis: AutoTestKit.apiInspector.recentRelevantEntries(),
      );
      final List<AutoTestReportResult> res =
          await AutoTestKit.reporterHub.dispatchToChannels(
        bundle: bundle,
        channels: chosen,
        sendLocal: true,
      );
      if (!mounted) return;
      if (sendToRemoteChannels && _selectedChannelIds.isNotEmpty) {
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
      setState(() => _results = res);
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

  Future<void> _confirmAndDeleteSteps(Set<int> indices) async {
    final List<RecordedStepModel> currentSteps = AutoTestKit.recorder.steps;
    final Set<int> valid = indices
        .where((int i) => i >= 0 && i < currentSteps.length)
        .toSet();
    if (valid.isEmpty) return;

    final bool single = valid.length == 1;
    final RecordedStepModel? singleStep =
        single ? currentSteps[valid.first] : null;

    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: Text(
          single
              ? 'Xoá bước #${singleStep!.stepIndex}?'
              : 'Xoá ${valid.length} bước đã chọn?',
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            single
                ? '${singleStep!.humanAction}\n\nCác bước còn lại sẽ được tự đánh lại số thứ tự.'
                : 'Bạn có chắc chắn muốn xoá ${valid.length} bước đã chọn khỏi hành trình này? Các bước còn lại sẽ được tự đánh lại số thứ tự.',
          ),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(single ? 'Xoá bước' : 'Xoá ${valid.length} bước'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    AutoTestKit.recorder.removeStepsAt(valid);
    setState(() {
      _selectedStepIndices.clear();
    });
  }

  IconData _iconForStep(RecordedActionType type) {
    switch (type) {
      case RecordedActionType.tap:
        return Icons.touch_app_rounded;
      case RecordedActionType.input:
        return Icons.keyboard_alt_outlined;
      case RecordedActionType.swipe:
        return Icons.swipe_vertical_rounded;
      case RecordedActionType.dismissKeyboard:
        return Icons.keyboard_hide_rounded;
      case RecordedActionType.dismissOverlay:
        return Icons.layers_clear_rounded;
      case RecordedActionType.assertPin:
        return Icons.verified_rounded;
      case RecordedActionType.routeChange:
        return Icons.alt_route_rounded;
      case RecordedActionType.bugMark:
        return Icons.flag_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
    final int keyedCount = steps
        .where((RecordedStepModel s) => s.expectsWidgetKey && s.hasKey)
        .length;
    final int missingIds = steps
        .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
        .length;
    final int assertCount = steps
        .where((RecordedStepModel s) => s.actionType == RecordedActionType.assertPin)
        .length;
    final int mapCount = AutoTestKit.recorder.screenSnapshots.length;
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;

    return AutoTestPageShell(
      title: 'Gửi hành trình đã ghi',
      subtitle: '${steps.length} bước · $assertCount Assert · $mapCount Map màn',
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Bỏ qua',
            style: TextStyle(color: AutoTestColors.inkMuted),
          ),
        ),
      ],
      bottomBar: _results.isNotEmpty
          ? (_results.any((AutoTestReportResult r) => !r.success)
              ? Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AutoTestColors.ink,
                            side: const BorderSide(
                              color: AutoTestColors.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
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
                          onPressed: _submitting
                              ? null
                              : () => _export(sendToRemoteChannels: true),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text(
                            'Thử gửi lại',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.success,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text(
                      'Hoàn tất & quay lại ứng dụng',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ))
          : Row(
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
                      onPressed: _submitting
                          ? null
                          : () => _export(sendToRemoteChannels: false),
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('Chỉ lưu máy'),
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
                        backgroundColor: _selectedChannelIds.isEmpty
                            ? AutoTestColors.warning
                            : (_isBaseline
                                ? AutoTestColors.success
                                : AutoTestColors.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _submitting
                          ? null
                          : () => _export(sendToRemoteChannels: true),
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
                              _selectedChannelIds.isEmpty
                                  ? Icons.add_link_rounded
                                  : Icons.send_rounded,
                              size: 18,
                            ),
                      label: Text(
                        channels.isEmpty
                            ? 'Gắn Webhook để gửi'
                            : _selectedChannelIds.isEmpty
                                ? 'Chọn Dev / Kênh để gửi'
                                : (_isBaseline
                                    ? 'Gửi & Chốt Bản Chuẩn'
                                    : 'Gửi hành trình (${_selectedChannelIds.length} kênh)'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
      body: ListView(
        controller: _scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          if (_results.isNotEmpty) ...<Widget>[
            for (final AutoTestReportResult r in _results)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AutoTestStatusBanner(
                  message: '[${r.reporterId}] ${r.message}',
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
          // 1. Single Hero Box: Only type what is RIGHT (everything else auto-filled!)
          AutoTestCard(
            title: 'Chỉ cần điền kết quả ĐÚNG mong muốn',
            subtitle: 'Mã TC, thư mục & tên kịch bản đã tự điền sẵn — không cần gõ từ đầu',
            icon: Icons.verified_outlined,
            iconColor: AutoTestColors.success,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: _expectedCtrl,
                  maxLines: 2,
                  decoration: autoTestInputDecoration(
                    label: 'Kết quả ĐÚNG là gì?',
                    hint: 'VD: Thanh toán xong trừ tồn kho 1, tổng tiền khớp giảm 10%',
                    prefixIcon: Icons.check_circle_outline_rounded,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _quickExpectedChips.map((String quick) {
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AutoTestColors.surfaceSubtle,
                      side: const BorderSide(color: AutoTestColors.border),
                      label: Text(
                        quick,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkSecondary,
                        ),
                      ),
                      onPressed: () => setState(() {
                        _expectedCtrl.text = quick;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                // 1-Tap Golden Baseline Switch
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _isBaseline
                        ? AutoTestColors.successSoft
                        : AutoTestColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isBaseline
                          ? AutoTestColors.success.withValues(alpha: 0.45)
                          : AutoTestColors.border,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '⭐ Đánh dấu lần chạy này là BẢN CHUẨN (Baseline)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _isBaseline
                                      ? AutoTestColors.success
                                      : AutoTestColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Bật khi bạn đã kiểm tra bằng mắt thấy app chạy đúng 100% để làm mốc so sánh sau này',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AutoTestColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        CupertinoSwitch(
                          value: _isBaseline,
                          activeTrackColor: AutoTestColors.success,
                          onChanged: (bool v) =>
                              setState(() => _isBaseline = v),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Compact auto-filled path + optional expand toggle
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.folder_outlined,
                          size: 15,
                          color: AutoTestColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _previewPath(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              color: AutoTestColors.primary,
                            ),
                          ),
                        ),
                        Text(
                          _showAdvanced ? 'Thu gọn' : 'Sửa mã TC',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.primary,
                          ),
                        ),
                        Icon(
                          _showAdvanced
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: AutoTestColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showAdvanced) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          onChanged: (_) => setState(() {}),
                          textCapitalization: TextCapitalization.characters,
                          decoration: autoTestInputDecoration(
                            label: 'Mã Test Case',
                            hint: 'VD: TC_SALES_015',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _suiteCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: autoTestInputDecoration(
                            label: 'Thư mục / Module',
                            hint: 'sales, auth, product',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: autoTestInputDecoration(
                      label: 'Tên kịch bản',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesCtrl,
                    decoration: autoTestInputDecoration(
                      label: 'Ghi chú thêm (tuỳ chọn)',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Per-Dev / Multi-Channel Selector
          ChannelPickerSection(
            title: 'Gửi hành trình cho Dev / Kênh nào?',
            subtitle: 'Kèm Excel (.csv), AI Prompt (.md), Map màn (.json) & YAML',
            channels: channels,
            selectedIds: _selectedChannelIds,
            onChanged: (Set<String> next) => setState(() {
              _selectedChannelIds = next;
              if (next.isNotEmpty) _warningNotice = '';
            }),
            onAddChannel: _connectChannelInline,
          ),
          const SizedBox(height: 14),

          // 3. Recorded Steps Preview (human-readable + Key status + multi-select delete)
          AutoTestCard(
            title: 'Hành trình đã ghi (${steps.length} bước)',
            subtitle: 'Chạm vào bước để chọn xoá 1 hoặc nhiều bước cùng lúc',
            icon: Icons.format_list_numbered_rounded,
            iconColor: AutoTestColors.inkSecondary,
            trailing: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                if (keyedCount > 0)
                  AutoTestBadge(
                    label: '$keyedCount có Key',
                    color: AutoTestColors.success,
                    backgroundColor: AutoTestColors.successSoft,
                  ),
                if (missingIds > 0)
                  AutoTestBadge(
                    label: '$missingIds thiếu Key',
                    color: AutoTestColors.warning,
                    backgroundColor: AutoTestColors.warningSoft,
                  ),
                AutoTestBadge(
                  label: '$assertCount Kiểm tra',
                  color: assertCount > 0
                      ? AutoTestColors.primary
                      : AutoTestColors.inkMuted,
                  backgroundColor: assertCount > 0
                      ? AutoTestColors.primarySoft
                      : AutoTestColors.surfaceSubtle,
                ),
                AutoTestBadge(
                  label: '$mapCount Map màn',
                  color: AutoTestColors.primary,
                  backgroundColor: AutoTestColors.primarySoft,
                ),
              ],
            ),
            child: steps.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Chưa ghi nhận thao tác nào.',
                      style: TextStyle(color: AutoTestColors.inkMuted),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Multi-select bulk action bar
                      Row(
                        children: <Widget>[
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 30),
                            onPressed: () {
                              setState(() {
                                if (_selectedStepIndices.length == steps.length) {
                                  _selectedStepIndices.clear();
                                } else {
                                  _selectedStepIndices
                                    ..clear()
                                    ..addAll(
                                      List<int>.generate(
                                        steps.length,
                                        (int idx) => idx,
                                      ),
                                    );
                                }
                              });
                            },
                            child: Text(
                              _selectedStepIndices.length == steps.length
                                  ? 'Bỏ chọn tất cả'
                                  : 'Chọn tất cả',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AutoTestColors.primary,
                              ),
                            ),
                          ),
                          if (_selectedStepIndices.isNotEmpty) ...<Widget>[
                            const Spacer(),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              minimumSize: const Size(0, 30),
                              color: AutoTestColors.danger,
                              borderRadius: BorderRadius.circular(9),
                              onPressed: () => _confirmAndDeleteSteps(
                                Set<int>.from(_selectedStepIndices),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    CupertinoIcons.trash,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Xoá (${_selectedStepIndices.length} bước)',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const Divider(height: 1, color: AutoTestColors.divider),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: steps.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: AutoTestColors.divider,
                        ),
                        itemBuilder: (BuildContext context, int i) {
                          final RecordedStepModel s = steps[i];
                          final bool selected =
                              _selectedStepIndices.contains(i);
                          return InkWell(
                            onTap: () {
                              setState(() {
                                if (selected) {
                                  _selectedStepIndices.remove(i);
                                } else {
                                  _selectedStepIndices.add(i);
                                }
                              });
                            },
                            child: Container(
                              color: selected
                                  ? AutoTestColors.dangerSoft.withValues(
                                      alpha: 0.45,
                                    )
                                  : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                vertical: 9,
                                horizontal: 4,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      selected
                                          ? CupertinoIcons.checkmark_circle_fill
                                          : CupertinoIcons.circle,
                                      size: 20,
                                      color: selected
                                          ? AutoTestColors.danger
                                          : AutoTestColors.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: s.expectsWidgetKey
                                          ? (s.hasKey
                                              ? AutoTestColors.successSoft
                                              : AutoTestColors.warningSoft)
                                          : AutoTestColors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: s.expectsWidgetKey
                                            ? (s.hasKey
                                                ? AutoTestColors.success
                                                    .withValues(alpha: 0.4)
                                                : AutoTestColors.warning
                                                    .withValues(alpha: 0.4))
                                            : AutoTestColors.border,
                                      ),
                                    ),
                                    child: Icon(
                                      _iconForStep(s.actionType),
                                      size: 14,
                                      color: s.expectsWidgetKey
                                          ? (s.hasKey
                                              ? AutoTestColors.success
                                              : AutoTestColors.warning)
                                          : AutoTestColors.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${s.stepIndex}. ${s.humanAction}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AutoTestColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 3,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: <Widget>[
                                            if (s.expectsWidgetKey)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 1.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: s.hasKey
                                                      ? AutoTestColors
                                                          .successSoft
                                                      : AutoTestColors
                                                          .warningSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  s.hasKey
                                                      ? 'Có Key'
                                                      : 'Thiếu Key',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: s.hasKey
                                                        ? AutoTestColors.success
                                                        : AutoTestColors
                                                            .warning,
                                                  ),
                                                ),
                                              ),
                                            Text(
                                              s.technicalSubtitle,
                                              style: TextStyle(
                                                fontFamily:
                                                    s.hasKey ? 'monospace' : null,
                                                fontSize: 11,
                                                color: AutoTestColors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      CupertinoIcons.trash,
                                      size: 16,
                                      color: AutoTestColors.inkMuted,
                                    ),
                                    onPressed: () =>
                                        _confirmAndDeleteSteps(<int>{i}),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
