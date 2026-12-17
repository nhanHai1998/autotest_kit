import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/recorded_step_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../settings/autotest_settings_page.dart';

/// Confirmation & export screen shown when QA stops recording a journey.
///
/// Asks for Case Code (`TC_...`), Module/Folder (`suiteName`), Journey Title,
/// Expected Result, and whether to send the Excel CSV + JSON + Draft YAML +
/// ready-to-paste AI Prompt to bound channels (Discord / Jira / Custom Webhook).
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

  Future<void> _openSettingsToBind() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AutoTestSettingsPage()),
    );
    if (!mounted) return;
    setState(_syncChannels);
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

      final AutoTestReportBundle bundle = AutoTestReportBundle(
        kind: AutoTestReportKind.recordedFlow,
        session: session,
        draftYaml: draftYaml,
        excelStepsCsv: excelCsv,
        aiPromptMarkdown: aiPrompt,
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

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
    final int missingIds =
        steps.where((RecordedStepModel s) => s.missingTestId).length;
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;

    return Scaffold(
      appBar: AppBar(
        title: Text('Kết thúc hành trình (${steps.length} bước)'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Bỏ qua'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Text(
            'Bạn có muốn xuất & gửi hành trình này để sinh Auto Test Case + file Excel?',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Mã Test Case',
                    hintText: 'VD: TC_SALES_001',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _suiteCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Thư mục / Module',
                    hintText: 'VD: sales, voucher, auth',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Tên mô tả hành trình',
              hintText: 'VD: Ban hang ap voucher giam 10%',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'File YAML đích theo quy chuẩn: ${_previewPath()}',
            style: const TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              color: Color(0xFF1D4ED8),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _expectedCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Kết quả kỳ vọng (ghi vào Excel & Prompt cho AI)',
              hintText: 'VD: Tổng tiền giảm đúng 10%, tạo đơn thành công, trừ tồn kho đúng',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            decoration: const InputDecoration(
              labelText: 'Ghi chú thêm (tuỳ chọn)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          if (missingIds > 0)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '⚠️ Có $missingIds bước chưa có Semantics ID (đã đánh dấu cột Thieu_ID=CO trong file Excel CSV để Dev bổ sung key).',
                style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
              ),
            ),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Gửi lên kênh đã gán (kèm Excel CSV + JSON + YAML + AI Prompt):',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              TextButton.icon(
                onPressed: _openSettingsToBind,
                icon: const Icon(Icons.add_link_rounded, size: 18),
                label: Text(channels.isEmpty ? 'Gán kênh' : 'Đổi kênh'),
              ),
            ],
          ),
          if (channels.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Chưa gán kênh Discord/Webhook nào. Bạn có thể bấm "Gán kênh" hoặc bấm "Chỉ lưu máy".',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            )
          else
            for (final ReportChannelModel ch in channels)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(ch.name),
                subtitle:
                    Text(ch.safeSummary, style: const TextStyle(fontSize: 12)),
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
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _submitting
                    ? null
                    : () => _export(sendToRemoteChannels: false),
                icon: const Icon(Icons.save_alt_rounded, size: 18),
                label: const Text('Chỉ lưu máy'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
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
                    _submitting ? 'Đang gửi...' : 'Gửi hành trình lên kênh',
                  ),
                ),
              ),
            ],
          ),
          if (_results.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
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
                  '${r.success ? '✅' : '❌'} [${r.reporterId}] ${r.message}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
          const Divider(height: 24),
          const Text(
            'Danh sách thao tác đã ghi (xóa bước bấm nhầm trước khi gửi):',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < steps.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 12,
                backgroundColor: steps[i].missingTestId
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF2563EB),
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
              title: Text(
                steps[i].describe(),
                style: const TextStyle(fontSize: 13),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  AutoTestKit.recorder.removeStepAt(i);
                  setState(() {});
                },
              ),
            ),
        ],
      ),
    );
  }
}
