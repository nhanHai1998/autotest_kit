import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../autotest_kit.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../reporters/custom_webhook_reporter.dart';
import '../../../reporters/discord_webhook_reporter.dart';
import 'widgets/channel_editor_dialog.dart';

/// Multi-channel settings screen where each user / QA binds their own
/// reporting destinations (Discord, Jira, Slack/Lark/Custom Webhook).
class AutoTestSettingsPage extends StatefulWidget {
  const AutoTestSettingsPage({super.key});

  @override
  State<AutoTestSettingsPage> createState() => _AutoTestSettingsPageState();
}

class _AutoTestSettingsPageState extends State<AutoTestSettingsPage> {
  late final TextEditingController _testerCtrl;
  late List<ReportChannelModel> _channels;
  bool _saving = false;
  String _statusMessage = '';
  bool _statusOk = true;

  @override
  void initState() {
    super.initState();
    final AutoTestRuntimeSettings s = AutoTestKit.settings;
    _testerCtrl = TextEditingController(text: s.testerName);
    _channels = List<ReportChannelModel>.from(s.effectiveChannels);
  }

  @override
  void dispose() {
    _testerCtrl.dispose();
    super.dispose();
  }

  Future<void> _persist() async {
    setState(() => _saving = true);
    try {
      final AutoTestRuntimeSettings next = AutoTestRuntimeSettings(
        testerName: _testerCtrl.text.trim(),
        channels: List<ReportChannelModel>.unmodifiable(_channels),
      );
      await AutoTestKit.saveSettings(next);
      if (!mounted) return;
      setState(() {
        _statusOk = true;
        _statusMessage =
            'Đã lưu cấu hình (${_channels.length} kênh) trên máy này.';
      });
    } on Object catch (err) {
      if (!mounted) return;
      setState(() {
        _statusOk = false;
        _statusMessage = 'Lưu thất bại: $err';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addOrEditChannel({ReportChannelModel? existing}) async {
    final ReportChannelModel? saved = await showDialog<ReportChannelModel>(
      context: context,
      builder: (_) => ChannelEditorDialog(existing: existing),
    );
    if (saved == null || !mounted) return;
    setState(() {
      final int idx = _channels.indexWhere(
        (ReportChannelModel c) => c.id == saved.id,
      );
      if (idx >= 0) {
        _channels[idx] = saved;
      } else {
        _channels.add(saved);
      }
    });
    await _persist();
  }

  Future<void> _pingChannel(ReportChannelModel ch) async {
    setState(() {
      _statusOk = true;
      _statusMessage = 'Đang kiểm tra kết nối tới "${ch.name}"...';
    });
    AutoTestReportResult res;
    try {
      if (ch.kind == ReportChannelKind.discord) {
        res = await const DiscordWebhookReporter().sendPing(
          webhookUrl: ch.url,
          testerName: _testerCtrl.text.trim(),
          appName: AutoTestKit.config.appName,
        );
      } else if (ch.kind == ReportChannelKind.customWebhook) {
        res = await const CustomWebhookReporter().sendPing(
          target: ch,
          testerName: _testerCtrl.text.trim(),
          appName: AutoTestKit.config.appName,
        );
      } else {
        res = AutoTestReportResult(
          reporterId: ch.id,
          success: ch.isValid,
          message: ch.isValid
              ? 'Cấu hình "${ch.name}" hợp lệ (sẵn sàng gửi khi báo lỗi).'
              : 'Thiếu trường bắt buộc cho "${ch.name}".',
        );
      }
    } on Object catch (err) {
      res = AutoTestReportResult(
        reporterId: ch.id,
        success: false,
        message: 'Lỗi kết nối "${ch.name}": $err',
      );
    }
    if (!mounted) return;
    setState(() {
      _statusOk = res.success;
      _statusMessage = res.message;
    });
  }

  Future<void> _removeChannel(ReportChannelModel ch) async {
    setState(() {
      _channels.removeWhere((ReportChannelModel c) => c.id == ch.id);
    });
    await _persist();
  }

  Future<void> _copyConfigCode() async {
    final AutoTestRuntimeSettings current = AutoTestRuntimeSettings(
      testerName: _testerCtrl.text.trim(),
      channels: List<ReportChannelModel>.unmodifiable(_channels),
    );
    final String code = current.exportConfigCode();
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    setState(() {
      _statusOk = true;
      _statusMessage =
          'Đã copy mã sao lưu cấu hình! Cất mã này để dán lại 1 giây nếu xóa app hoặc đổi máy.';
    });
  }

  Future<void> _importConfigCode() async {
    final TextEditingController ctrl = TextEditingController();
    final String? pasted = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Dán mã cấu hình nhanh'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'autotestkit://cfg/...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (pasted == null || pasted.isEmpty || !mounted) return;
    final AutoTestRuntimeSettings? parsed =
        AutoTestRuntimeSettings.tryParseConfigCode(pasted);
    if (parsed == null) {
      setState(() {
        _statusOk = false;
        _statusMessage = 'Mã cấu hình không hợp lệ (phải bắt đầu bằng autotestkit://cfg/).';
      });
      return;
    }
    _testerCtrl.text = parsed.testerName;
    setState(() {
      _channels = List<ReportChannelModel>.from(parsed.effectiveChannels);
    });
    await _persist();
  }

  IconData _iconForKind(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return Icons.forum_rounded;
      case ReportChannelKind.jiraAutomation:
      case ReportChannelKind.jiraRest:
        return Icons.bug_report_rounded;
      case ReportChannelKind.customWebhook:
        return Icons.webhook_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt & Gán Kênh Báo Cáo'),
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : _persist,
            child: const Text('Lưu'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_statusMessage.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _statusOk
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMessage,
                style: TextStyle(
                  fontSize: 13,
                  color: _statusOk
                      ? const Color(0xFF166534)
                      : const Color(0xFF991B1B),
                ),
              ),
            ),
          const Text(
            '1. Định danh người test (lưu riêng trên máy này)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _testerCtrl,
            decoration: const InputDecoration(
              labelText: 'Tên Tester / Dev',
              hintText: 'VD: Lan QA',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '2. Các kênh báo cáo đã gán',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _addOrEditChannel(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Thêm kênh'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Mỗi người tự dán Webhook / Jira / Slack / Lark riêng của mình vào đây. Không bao giờ bắn nhầm vào kênh người khác.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _copyConfigCode,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy mã sao lưu'),
              ),
              OutlinedButton.icon(
                onPressed: _importConfigCode,
                icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                label: const Text('Dán mã cấu hình'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_channels.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Chưa gán kênh nào. Bấm "+ Thêm kênh" để dán Discord Webhook, Jira, Slack, Lark hoặc API Webhook nội bộ.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
            )
          else
            for (final ReportChannelModel ch in _channels)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(_iconForKind(ch.kind)),
                  title: Text(
                    ch.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    ch.safeSummary,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Ping kiểm tra',
                        icon: const Icon(Icons.send_rounded, size: 18),
                        onPressed: () => _pingChannel(ch),
                      ),
                      IconButton(
                        tooltip: 'Sửa kênh',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _addOrEditChannel(existing: ch),
                      ),
                      IconButton(
                        tooltip: 'Gỡ kênh',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: Color(0xFFDC2626),
                        ),
                        onPressed: () => _removeChannel(ch),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
