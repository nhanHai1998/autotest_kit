import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'channel_discord_fields.dart';
import 'channel_editor_sections.dart';

part 'channel_editor_actions.dart';

/// Unified BottomSheet/Dialog to connect, test (Ping), and save any report
/// channel (Discord, Jira Automation, Jira REST, Slack/Lark/Custom Webhook)
/// in one single place.
class ChannelEditorDialog extends StatefulWidget {
  const ChannelEditorDialog({
    super.key,
    this.existing,
    this.initialKind,
    this.testerName = '',
  });

  final ReportChannelModel? existing;
  final ReportChannelKind? initialKind;
  final String testerName;

  /// Opens the channel connector as a sleek responsive modal bottom sheet.
  static Future<ReportChannelModel?> show(
    BuildContext context, {
    ReportChannelModel? existing,
    ReportChannelKind? initialKind,
    String testerName = '',
  }) {
    return showModalBottomSheet<ReportChannelModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChannelEditorDialog(
        existing: existing,
        initialKind: initialKind,
        testerName: testerName,
      ),
    );
  }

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
  late final TextEditingController _moduleTagsCtrl;
  late final TextEditingController _threadNameCtrl;
  late final TextEditingController _threadIdCtrl;
  final FocusNode _nameFocus = FocusNode();
  bool _enabledByDefault = true;
  bool _pinging = false;
  String _feedback = '';
  bool _feedbackOk = true;

  void _updateState(VoidCallback fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    final ReportChannelModel? e = widget.existing;
    _kind = e?.kind ?? widget.initialKind ?? ReportChannelKind.discord;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlCtrl = TextEditingController(text: e?.url ?? '');
    _projectCtrl = TextEditingController(text: e?.projectKey ?? '');
    _issueTypeCtrl = TextEditingController(text: e?.issueType ?? 'Bug');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _tokenCtrl = TextEditingController(text: e?.apiToken ?? '');
    _authCtrl = TextEditingController(text: e?.authHeader ?? '');
    _moduleTagsCtrl = TextEditingController(text: e?.moduleTags ?? '');
    _threadNameCtrl = TextEditingController(text: e?.threadName ?? '');
    _threadIdCtrl = TextEditingController(text: e?.threadId ?? '');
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
    _moduleTagsCtrl.dispose();
    _threadNameCtrl.dispose();
    _threadIdCtrl.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final Color accent = AutoTestColors.accentForChannel(_kind);

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          margin: const EdgeInsets.fromLTRB(8, 24, 8, 0),
          decoration: const BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ChannelEditorHeader(
                    kind: _kind,
                    isEditing: widget.existing != null,
                    onClose: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 16),
                  ChannelKindSelector(
                    selectedKind: _kind,
                    onSelected: (ReportChannelKind k) =>
                        setState(() => _kind = k),
                  ),
                  const SizedBox(height: 16),
                  ChannelDiscordPresetsBar(
                    presets: _presetDiscordChannels,
                    currentUrl: _urlCtrl.text,
                    onSelectPreset: _applyTeamPreset,
                  ),
                  TextField(
                    controller: _nameCtrl,
                    focusNode: _nameFocus,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    decoration: autoTestInputDecoration(
                      label: 'Tên Dev / Kênh nhận *',
                      hint: _kind == ReportChannelKind.discord
                          ? 'VD: Dev Hải (Order), Dev Tùng (Kho)...'
                          : 'VD: Jira Mobile, Slack Dev Nam',
                      prefixIcon: CupertinoIcons.person_crop_circle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    onChanged: (String v) {
                      final ReportChannelKind prev = _kind;
                      _autoDetectKind(v);
                      if (_kind != prev) setState(() {});
                    },
                    decoration: autoTestInputDecoration(
                      label: _kind == ReportChannelKind.jiraRest
                          ? 'Jira Base URL *'
                          : 'Link Webhook *',
                      hint: _kind == ReportChannelKind.discord
                          ? 'https://discord.com/api/webhooks/...'
                          : (_kind == ReportChannelKind.jiraRest
                              ? 'https://company.atlassian.net'
                              : 'https://...'),
                      prefixIcon: Icons.link_rounded,
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AutoTestColors.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(0, 32),
                          ),
                          onPressed: _pasteUrlFromClipboard,
                          icon:
                              const Icon(Icons.content_paste_rounded, size: 15),
                          label: const Text(
                            'Dán',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_kind == ReportChannelKind.discord)
                    ChannelDiscordThreadFields(
                      threadNameController: _threadNameCtrl,
                      threadIdController: _threadIdCtrl,
                      onPasteThread: _pasteThreadFromClipboard,
                    ),
                  if (_kind == ReportChannelKind.jiraRest)
                    ChannelJiraRestFields(
                      projectController: _projectCtrl,
                      issueTypeController: _issueTypeCtrl,
                      emailController: _emailCtrl,
                      tokenController: _tokenCtrl,
                    ),
                  if (_kind == ReportChannelKind.customWebhook) ...<Widget>[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _authCtrl,
                      obscureText: true,
                      decoration: autoTestInputDecoration(
                        label: 'Authorization Header (tuỳ chọn)',
                        hint: 'VD: Bearer xxx',
                        prefixIcon: Icons.lock_outline_rounded,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _moduleTagsCtrl,
                    decoration: autoTestInputDecoration(
                      label: 'Tự chọn cho module / màn hình (tuỳ chọn)',
                      hint: 'VD: bill, order, payment (cách nhau dấu phẩy)',
                      prefixIcon: Icons.alt_route_rounded,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ChannelEditorFooter(
                    accent: accent,
                    enabledByDefault: _enabledByDefault,
                    pinging: _pinging,
                    feedback: _feedback,
                    feedbackOk: _feedbackOk,
                    onToggleDefault: (bool v) =>
                        setState(() => _enabledByDefault = v),
                    onTestConnection: _testConnection,
                    onSave: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
