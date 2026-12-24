part of 'channel_editor_dialog.dart';

extension _ChannelEditorActions on _ChannelEditorDialogState {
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
    _updateState(() {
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
      _updateState(() {
        _feedbackOk = false;
        _feedback =
            'Clipboard không chứa Thread ID hay link chủ đề Discord hợp lệ.';
      });
      return;
    }
    _updateState(() {
      _threadIdCtrl.text = extracted;
      _feedbackOk = true;
      _feedback = 'Đã tách Thread ID #$extracted từ Clipboard.';
    });
  }

  Future<void> _pasteUrlFromClipboard() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String raw = data?.text?.trim() ?? '';
    if (raw.isEmpty || !mounted) {
      _updateState(() {
        _feedbackOk = false;
        _feedback = 'Clipboard đang trống — hãy copy link Webhook trước.';
      });
      return;
    }
    _urlCtrl.text = raw;
    _autoDetectKind(raw);
    _updateState(() {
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
      _updateState(() {
        _feedbackOk = false;
        _feedback =
            'Vui lòng nhập đầy đủ URL (và thông tin Jira nếu dùng REST API).';
      });
      return;
    }
    _updateState(() {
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
      _updateState(() {
        _feedbackOk = res.success;
        _feedback = res.message;
      });
    } on Object catch (err) {
      if (!mounted) return;
      _updateState(() {
        _feedbackOk = false;
        _feedback = 'Không kết nối được: $err';
      });
    } finally {
      if (mounted) _updateState(() => _pinging = false);
    }
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      _updateState(() {
        _feedbackOk = false;
        _feedback =
            'Hãy nhập tên Dev / Kênh nhận (VD: Dev Hải, Dev Nam) để Tester phân biệt khi gửi lỗi.';
      });
      _nameFocus.requestFocus();
      return;
    }
    final ReportChannelModel candidate = _buildCandidate();
    if (!candidate.isValid) {
      _updateState(() {
        _feedbackOk = false;
        _feedback =
            'URL chưa hợp lệ (phải bắt đầu bằng http:// hoặc https://).';
      });
      return;
    }
    Navigator.of(context).pop(candidate);
  }
}
