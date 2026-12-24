import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'channel_discord_fields.dart';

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

  ReportChannelModel _buildCandidate() {
    final String url = _urlCtrl.text.trim();
    final String defaultName = switch (_kind) {
      ReportChannelKind.discord => 'Discord QA',
      ReportChannelKind.jiraAutomation => 'Jira Automation',
      ReportChannelKind.jiraRest =>
        _projectCtrl.text.trim().isNotEmpty
            ? 'Jira ${_projectCtrl.text.trim().toUpperCase()}'
            : 'Jira Bug',
      ReportChannelKind.customWebhook => 'Webhook QA',
    };
    final String name = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : defaultName;
    final String id = widget.existing?.id ??
        'ch_${_kind.value}_${DateTime.now().millisecondsSinceEpoch}';
    return ReportChannelModel(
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
      moduleTags: _moduleTagsCtrl.text.trim(),
      threadId: ReportChannelModel.extractDiscordThreadId(_threadIdCtrl.text),
      threadName: _threadNameCtrl.text.trim(),
      enabledByDefault: _enabledByDefault,
    );
  }

  String get _effectiveTesterName {
    final String w = widget.testerName.trim();
    if (w.isNotEmpty) return w;
    return AutoTestKit.settings.testerName.trim();
  }

  List<ReportChannelModel> get _presetDiscordChannels {
    if (widget.existing != null || _kind != ReportChannelKind.discord) {
      return const <ReportChannelModel>[];
    }
    final List<ReportChannelModel> seen = <ReportChannelModel>[];
    final Set<String> urls = <String>{};
    for (final ReportChannelModel ch in AutoTestKit.settings.channels) {
      if (ch.kind != ReportChannelKind.discord || ch.url.trim().isEmpty) {
        continue;
      }
      final String baseUrl = ch.url.split('?').first.trim();
      if (urls.add(baseUrl)) {
        seen.add(ch);
      }
    }
    return seen;
  }

  void _applyTeamPreset(ReportChannelModel preset) {
    final String tester = _effectiveTesterName;
    final String baseUrl = preset.url.split('?').first.trim();
    final String topic = tester.isNotEmpty
        ? '$tester ↔ ${preset.name}'
        : preset.name;
    setState(() {
      _kind = ReportChannelKind.discord;
      _urlCtrl.text = baseUrl;
      _nameCtrl.text = topic;
      _threadNameCtrl.text = topic;
      _threadIdCtrl.text = preset.threadId;
      _feedbackOk = true;
      _feedback =
          'Đã chọn webhook "${preset.name}" — bạn có thể đổi tên chủ đề hoặc dán link Thread riêng.';
    });
  }

  Future<void> _pasteThreadFromClipboard() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String raw = data?.text?.trim() ?? '';
    final String extracted = ReportChannelModel.extractDiscordThreadId(raw);
    if (extracted.isEmpty || !mounted) {
      setState(() {
        _feedbackOk = false;
        _feedback =
            'Clipboard không chứa Thread ID hay link chủ đề Discord hợp lệ.';
      });
      return;
    }
    setState(() {
      _threadIdCtrl.text = extracted;
      _feedbackOk = true;
      _feedback = 'Đã tách Thread ID #$extracted từ Clipboard.';
    });
  }

  Future<void> _pasteUrlFromClipboard() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String raw = data?.text?.trim() ?? '';
    if (raw.isEmpty || !mounted) {
      setState(() {
        _feedbackOk = false;
        _feedback = 'Clipboard đang trống — hãy copy link Webhook trước.';
      });
      return;
    }
    _urlCtrl.text = raw;
    _autoDetectKind(raw);
    setState(() {
      _feedbackOk = true;
      _feedback = 'Đã dán URL từ Clipboard.';
    });
  }

  void _autoDetectKind(String rawUrl) {
    final String lower = rawUrl.toLowerCase();
    if (lower.contains('discord.com/api/webhooks/') ||
        lower.contains('discordapp.com/api/webhooks/')) {
      _kind = ReportChannelKind.discord;
    } else if (lower.contains('automation.atlassian.com')) {
      _kind = ReportChannelKind.jiraAutomation;
    } else if (lower.contains('.atlassian.net')) {
      _kind = ReportChannelKind.jiraRest;
    } else if (lower.contains('hooks.slack.com') ||
        lower.contains('open.larksuite.com') ||
        lower.contains('webhook.office.com')) {
      _kind = ReportChannelKind.customWebhook;
    }
  }

  Future<void> _testConnection() async {
    final ReportChannelModel candidate = _buildCandidate();
    if (!candidate.isValid) {
      setState(() {
        _feedbackOk = false;
        _feedback = 'Vui lòng nhập đầy đủ URL (và thông tin Jira nếu dùng REST API).';
      });
      return;
    }
    setState(() {
      _pinging = true;
      _feedback = '';
    });
    try {
      final String tester = widget.testerName.isNotEmpty
          ? widget.testerName
          : AutoTestKit.settings.testerName;
      AutoTestReportResult res;
      if (candidate.kind == ReportChannelKind.discord) {
        res = await const DiscordWebhookReporter().sendPing(
          webhookUrl: candidate.url,
          testerName: tester,
          appName: AutoTestKit.config.appName,
          threadId: candidate.threadId,
          threadName: candidate.threadName,
        );
        if (res.success &&
            candidate.threadId.isEmpty &&
            res.referenceKey.isNotEmpty) {
          _threadIdCtrl.text = res.referenceKey;
        }
      } else if (candidate.kind == ReportChannelKind.customWebhook) {
        res = await const CustomWebhookReporter().sendPing(
          target: candidate,
          testerName: tester,
          appName: AutoTestKit.config.appName,
        );
      } else {
        res = AutoTestReportResult(
          reporterId: candidate.id,
          success: candidate.isValid,
          message: 'Thông tin kênh Jira hợp lệ — sẵn sàng gửi báo cáo.',
        );
      }
      if (!mounted) return;
      setState(() {
        _feedbackOk = res.success;
        _feedback = res.message;
      });
    } on Object catch (err) {
      if (!mounted) return;
      setState(() {
        _feedbackOk = false;
        _feedback = 'Không kết nối được: $err';
      });
    } finally {
      if (mounted) setState(() => _pinging = false);
    }
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() {
        _feedbackOk = false;
        _feedback =
            'Hãy nhập tên Dev / Kênh nhận (VD: Dev Hải, Dev Nam) để Tester phân biệt khi gửi lỗi.';
      });
      _nameFocus.requestFocus();
      return;
    }
    final ReportChannelModel candidate = _buildCandidate();
    if (!candidate.isValid) {
      setState(() {
        _feedbackOk = false;
        _feedback = 'URL chưa hợp lệ (phải bắt đầu bằng http:// hoặc https://).';
      });
      return;
    }
    Navigator.of(context).pop(candidate);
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
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AutoTestColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AutoTestColors.softBgForChannel(_kind),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          AutoTestColors.iconForChannel(_kind),
                          color: accent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              widget.existing == null
                                  ? 'Kết nối kênh nhận báo cáo'
                                  : 'Chỉnh sửa kênh báo cáo',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            Text(
                              AutoTestColors.subtitleForChannel(_kind),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AutoTestColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ReportChannelKind.values.map((
                      ReportChannelKind k,
                    ) {
                      final bool selected = _kind == k;
                      final Color c = AutoTestColors.accentForChannel(k);
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _kind = k),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AutoTestColors.softBgForChannel(k)
                                : AutoTestColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? c : AutoTestColors.border,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                AutoTestColors.iconForChannel(k),
                                size: 15,
                                color: selected ? c : AutoTestColors.inkMuted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                k.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? c
                                      : AutoTestColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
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
                          icon: const Icon(Icons.content_paste_rounded, size: 15),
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
                  if (_kind == ReportChannelKind.jiraRest) ...<Widget>[
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _projectCtrl,
                            decoration: autoTestInputDecoration(
                              label: 'Project Key',
                              hint: 'VD: EPM',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _issueTypeCtrl,
                            decoration: autoTestInputDecoration(
                              label: 'Issue Type',
                              hint: 'Bug',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailCtrl,
                      decoration: autoTestInputDecoration(
                        label: 'Jira Email',
                        prefixIcon: Icons.email_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tokenCtrl,
                      obscureText: true,
                      decoration: autoTestInputDecoration(
                        label: 'Jira API Token',
                        prefixIcon: Icons.key_rounded,
                      ),
                    ),
                  ],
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Tự động chọn kênh này khi gửi báo cáo',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AutoTestColors.ink,
                            ),
                          ),
                        ),
                        CupertinoSwitch(
                          value: _enabledByDefault,
                          activeTrackColor: AutoTestColors.success,
                          onChanged: (bool v) =>
                              setState(() => _enabledByDefault = v),
                        ),
                      ],
                    ),
                  ),
                  if (_feedback.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    AutoTestStatusBanner(
                      message: _feedback,
                      isSuccess: _feedbackOk,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AutoTestColors.ink,
                              side: const BorderSide(
                                color: AutoTestColors.border,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _pinging ? null : _testConnection,
                            icon: _pinging
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.wifi_tethering_rounded, size: 18),
                            label: Text(_pinging ? 'Đang thử...' : 'Gửi thử'),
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
                              backgroundColor: accent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _save,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text(
                              'Lưu & Kết nối',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ],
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
