import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/recorded_step_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import '../settings/widgets/channel_editor_dialog.dart';

/// Confirmation & export screen shown when QA stops recording a journey.
class SessionReviewPage extends StatefulWidget {
  const SessionReviewPage({super.key, required this.deviceSummary});

  final String deviceSummary;

  @override
  State<SessionReviewPage> createState() => _SessionReviewPageState();
}

class _SessionReviewPageState extends State<SessionReviewPage> {
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _suiteCtrl = TextEditingController(
    text: 'recorded',
  );
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _expectedCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  Set<String> _selectedChannelIds = <String>{};
  bool _submitting = false;
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];

  @override
  void initState() {
    super.initState();
    _syncChannels();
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
    setState(() {
      _submitting = true;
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
      );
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
      final List<ReportChannelModel> chosen = sendToRemoteChannels
          ? AutoTestKit.settings.effectiveChannels
              .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
              .toList()
          : const <ReportChannelModel>[];
      final List<AutoTestReportResult> res =
          await AutoTestKit.reporterHub.dispatchToChannels(
        bundle: bundle,
        channels: chosen,
        sendLocal: true,
      );
      if (!mounted) return;
      setState(() => _results = res);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
        return Icons.push_pin_rounded;
      case RecordedActionType.routeChange:
        return Icons.alt_route_rounded;
      case RecordedActionType.bugMark:
        return Icons.flag_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
    final int missingIds =
        steps.where((RecordedStepModel s) => s.missingTestId).length;
    final int assertCount = steps
        .where((RecordedStepModel s) => s.actionType == RecordedActionType.assertPin)
        .length;
    final int mapCount = AutoTestKit.recorder.screenSnapshots.length;
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;

    return AutoTestPageShell(
      title: 'Kết thúc hành trình',
      subtitle: '${steps.length} bước đã ghi · ${widget.deviceSummary}',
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
          ? SizedBox(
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
            )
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
                        backgroundColor: AutoTestColors.primary,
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
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        _selectedChannelIds.isEmpty
                            ? 'Lưu (chưa chọn kênh)'
                            : 'Gửi hành trình (${_selectedChannelIds.length} kênh)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          // 1. Metadata & Standard YAML Path
          AutoTestCard(
            title: 'Thông tin Test Case',
            subtitle: 'Tự sinh Excel (.csv), AI Prompt (.md) & Draft YAML',
            icon: Icons.assignment_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _codeCtrl,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.characters,
                        decoration: autoTestInputDecoration(
                          label: 'Mã Test Case *',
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
                    label: 'Tên kịch bản *',
                    hint: 'VD: Tạo đơn áp voucher & thanh toán VietQR',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _expectedCtrl,
                  decoration: autoTestInputDecoration(
                    label: 'Kết quả kỳ vọng (cột Kỳ vọng trong Excel)',
                    hint: 'VD: Thanh toán thành công, tổng tiền khớp',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: autoTestInputDecoration(
                    label: 'Ghi chú cho AI / Dev (tuỳ chọn)',
                    hint: 'VD: Cần tách bước đăng nhập dùng runFlow chung',
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AutoTestColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AutoTestColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.folder_outlined,
                        size: 16,
                        color: AutoTestColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _previewPath(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Channels Selector
          AutoTestCard(
            title: 'Kênh nhận hành trình',
            subtitle: 'Kèm sẵn _steps.csv (Excel), _ai_prompt.md, session.json & draft.yaml',
            icon: Icons.send_to_mobile_rounded,
            iconColor: AutoTestColors.discord,
            trailing: TextButton.icon(
              onPressed: _connectChannelInline,
              icon: const Icon(Icons.add_link_rounded, size: 16),
              label: const Text('Thêm kênh', style: TextStyle(fontSize: 12)),
            ),
            child: channels.isEmpty
                ? Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Chưa kết nối Discord / Webhook nào — bấm "Thêm kênh" để dán nhanh.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _connectChannelInline,
                        child: const Text('Gán ngay'),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: channels.map((ReportChannelModel ch) {
                      final bool selected = _selectedChannelIds.contains(ch.id);
                      final Color accent = AutoTestColors.accentForChannel(
                        ch.kind,
                      );
                      return FilterChip(
                        avatar: Icon(
                          AutoTestColors.iconForChannel(ch.kind),
                          size: 16,
                          color: selected ? accent : AutoTestColors.inkMuted,
                        ),
                        label: Text(ch.name),
                        selected: selected,
                        selectedColor: AutoTestColors.softBgForChannel(ch.kind),
                        checkmarkColor: accent,
                        side: BorderSide(
                          color: selected ? accent : AutoTestColors.border,
                        ),
                        onSelected: (bool v) => setState(() {
                          if (v) {
                            _selectedChannelIds.add(ch.id);
                          } else {
                            _selectedChannelIds.remove(ch.id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 14),

          // 3. Recorded Steps Preview
          AutoTestCard(
            title: 'Xem trước hành trình (${steps.length} bước)',
            subtitle: assertCount > 0
                ? 'Đã có $assertCount điểm kiểm tra Đúng/Sai (Assert)'
                : 'Chưa ghim Assert — hãy điền rõ "Kết quả kỳ vọng" ở trên',
            icon: Icons.format_list_numbered_rounded,
            iconColor: AutoTestColors.inkSecondary,
            trailing: Wrap(
              spacing: 6,
              children: <Widget>[
                AutoTestBadge(
                  label: '$assertCount Assert',
                  color: assertCount > 0
                      ? AutoTestColors.success
                      : AutoTestColors.warning,
                  backgroundColor: assertCount > 0
                      ? AutoTestColors.successSoft
                      : AutoTestColors.warningSoft,
                ),
                AutoTestBadge(
                  label: '$mapCount Map màn',
                  color: AutoTestColors.primary,
                  backgroundColor: AutoTestColors.primarySoft,
                ),
                if (missingIds > 0)
                  AutoTestBadge(
                    label: '$missingIds thiếu ID',
                    color: AutoTestColors.warning,
                    backgroundColor: AutoTestColors.warningSoft,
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
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: steps.length,
                    separatorBuilder: (_, __) => const Divider(
                      height: 1,
                      color: AutoTestColors.divider,
                    ),
                    itemBuilder: (BuildContext context, int i) {
                      final RecordedStepModel s = steps[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: s.missingTestId
                                    ? AutoTestColors.warningSoft
                                    : AutoTestColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: s.missingTestId
                                      ? AutoTestColors.warning
                                          .withValues(alpha: 0.4)
                                      : AutoTestColors.border,
                                ),
                              ),
                              child: Icon(
                                _iconForStep(s.actionType),
                                size: 14,
                                color: s.missingTestId
                                    ? AutoTestColors.warning
                                    : AutoTestColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${s.stepIndex}. ${s.describe()}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: AutoTestColors.ink,
                                    ),
                                  ),
                                  Text(
                                    s.route,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AutoTestColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: AutoTestColors.inkMuted,
                              ),
                              onPressed: () {
                                AutoTestKit.recorder.removeStepAt(i);
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          if (_results.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            for (final AutoTestReportResult r in _results)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AutoTestStatusBanner(
                  message: '[${r.reporterId}] ${r.message}',
                  isSuccess: r.success,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
