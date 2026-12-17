import 'package:flutter/material.dart';

import '../../../../models/report_channel_model.dart';

/// Dialog for adding or editing any user-bound report channel (Discord, Jira
/// Automation, Jira REST, Slack/Lark/Custom Webhook).
class ChannelEditorDialog extends StatefulWidget {
  const ChannelEditorDialog({super.key, this.existing});

  final ReportChannelModel? existing;

  @override
  State<ChannelEditorDialog> createState() => _ChannelEditorDialogState();
}

class _ChannelEditorDialogState extends State<ChannelEditorDialog> {
  late ReportChannelKind _kind;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _projectCtrl;
  late final TextEditingController _issueTypeCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _tokenCtrl;
  late final TextEditingController _authCtrl;
  bool _enabledByDefault = true;

  @override
  void initState() {
    super.initState();
    final ReportChannelModel? e = widget.existing;
    _kind = e?.kind ?? ReportChannelKind.discord;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlCtrl = TextEditingController(text: e?.url ?? '');
    _projectCtrl = TextEditingController(text: e?.projectKey ?? '');
    _issueTypeCtrl = TextEditingController(text: e?.issueType ?? 'Bug');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _tokenCtrl = TextEditingController(text: e?.apiToken ?? '');
    _authCtrl = TextEditingController(text: e?.authHeader ?? '');
    _enabledByDefault = e?.enabledByDefault ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _projectCtrl.dispose();
    _issueTypeCtrl.dispose();
    _emailCtrl.dispose();
    _tokenCtrl.dispose();
    _authCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final String url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    final String name = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : _kind.label;
    final String id = widget.existing?.id ??
        'ch_${_kind.value}_${DateTime.now().millisecondsSinceEpoch}';
    Navigator.of(context).pop(
      ReportChannelModel(
        id: id,
        kind: _kind,
        name: name,
        url: url,
        projectKey: _projectCtrl.text.trim(),
        issueType: _issueTypeCtrl.text.trim().isEmpty
            ? 'Bug'
            : _issueTypeCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        apiToken: _tokenCtrl.text.trim(),
        authHeader: _authCtrl.text.trim(),
        enabledByDefault: _enabledByDefault,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Thêm kênh báo cáo' : 'Sửa kênh'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DropdownButtonFormField<ReportChannelKind>(
              initialValue: _kind,
              decoration: const InputDecoration(
                labelText: 'Loại kênh',
                border: OutlineInputBorder(),
              ),
              items: ReportChannelKind.values
                  .map(
                    (ReportChannelKind k) => DropdownMenuItem<ReportChannelKind>(
                      value: k,
                      child: Text(k.label),
                    ),
                  )
                  .toList(),
              onChanged: (ReportChannelKind? v) {
                if (v != null) setState(() => _kind = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên gợi nhớ',
                hintText: 'VD: #autotest-lan, Jira EPM, Slack QA',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              decoration: InputDecoration(
                labelText: _kind == ReportChannelKind.jiraRest
                    ? 'Jira Base URL'
                    : 'Webhook URL',
                hintText: _kind == ReportChannelKind.discord
                    ? 'https://discord.com/api/webhooks/...'
                    : (_kind == ReportChannelKind.jiraRest
                        ? 'https://company.atlassian.net'
                        : 'https://...'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_kind == ReportChannelKind.jiraRest) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _projectCtrl,
                decoration: const InputDecoration(
                  labelText: 'Project Key (VD: EPM)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _issueTypeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Issue Type (mặc định: Bug)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Jira Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tokenCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Jira API Token',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_kind == ReportChannelKind.customWebhook) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _authCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Authorization Header (tuỳ chọn)',
                  hintText: 'VD: Bearer xxx',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 6),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Tự động chọn khi báo lỗi'),
              value: _enabledByDefault,
              onChanged: (bool? v) =>
                  setState(() => _enabledByDefault = v ?? true),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Gán kênh'),
        ),
      ],
    );
  }
}
