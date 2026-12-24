import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/settings/controllers/autotest_settings_controller.dart';
import 'package:autotest_kit/src/presentation/views/settings/widgets/widgets_src.dart';

/// Unified Connection Hub & Settings page where QA binds Discord, Jira, or
/// Slack/Lark/Custom Webhooks once and persists them on-device.
///
/// Pure presentation View wired to [AutoTestSettingsController].
class AutoTestSettingsPage extends StatefulWidget {
  const AutoTestSettingsPage({super.key, this.controller});

  final AutoTestSettingsController? controller;

  @override
  State<AutoTestSettingsPage> createState() => _AutoTestSettingsPageState();
}

class _AutoTestSettingsPageState extends State<AutoTestSettingsPage> {
  late final AutoTestSettingsController _controller;
  late final bool _ownsController;
  late final TextEditingController _testerCtrl;
  String? _copiedKind;
  Timer? _copiedTimer;

  @override
  void initState() {
    super.initState();
    final AutoTestSettingsController? injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
    } else {
      _controller = AutoTestSettingsController(
        readConfig: () => AutoTestKit.config,
        readSettings: () => AutoTestKit.settings,
        saveSettings: AutoTestKit.saveSettings,
      );
      _ownsController = true;
    }
    _testerCtrl = TextEditingController(text: _controller.testerName);
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    if (_ownsController) _controller.dispose();
    _testerCtrl.dispose();
    super.dispose();
  }

  void _markCopied(String kind) {
    _copiedTimer?.cancel();
    if (!mounted) return;
    setState(() => _copiedKind = kind);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedKind = null);
    });
  }

  void _showToast(String message, {required bool isSuccess}) {
    if (!mounted || message.isEmpty) return;
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        backgroundColor:
            isSuccess ? AutoTestColors.success : AutoTestColors.danger,
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _openConnector({
    ReportChannelModel? existing,
    ReportChannelKind? initialKind,
  }) async {
    final ReportChannelModel? saved = await ChannelEditorDialog.show(
      context,
      existing: existing,
      initialKind: initialKind,
      testerName: _testerCtrl.text.trim(),
    );
    if (saved == null || !mounted) return;
    await _controller.upsertChannel(saved);
  }

  Future<void> _openGitEditor() async {
    final GitSuiteConfigModel? saved = await GitRepoEditorDialog.show(
      context,
      initial: _controller.gitConfig,
    );
    if (saved == null || !mounted) return;
    await _controller.saveGitConfig(saved);
  }

  Future<void> _openTestAccountEditor({
    TestAccountProfileModel? existing,
  }) async {
    final TestAccountProfileModel? saved = await TestAccountEditorDialog.show(
      context,
      initial: existing,
    );
    if (saved == null || !mounted) return;
    await _controller.upsertTestAccount(saved);
  }

  Future<void> _copyConfigCode() async {
    final String code = _controller.exportConfigCode(_testerCtrl.text);
    await Clipboard.setData(ClipboardData(text: code));
    await HapticFeedback.lightImpact();
    _markCopied('personal');
    _showToast(_controller.statusMessage, isSuccess: true);
  }

  Future<void> _copyTeamConfigCode() async {
    final String code = _controller.exportTeamConfigCode();
    await Clipboard.setData(ClipboardData(text: code));
    await HapticFeedback.lightImpact();
    _markCopied('team');
    _showToast(_controller.statusMessage, isSuccess: true);
  }

  Future<void> _importFromClipboardOrDialog() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String clipText = clip?.text?.trim() ?? '';
    if (clipText.startsWith('autotestkit://cfg/') && mounted) {
      final String? restoredName = await _controller.importConfigCode(clipText);
      if (restoredName != null && mounted) {
        _testerCtrl.text = restoredName;
        await HapticFeedback.lightImpact();
        _showToast(_controller.statusMessage, isSuccess: _controller.statusOk);
        return;
      }
      if (mounted) {
        _showToast(_controller.statusMessage, isSuccess: false);
      }
    }
    if (!mounted) return;

    final String initialInput =
        clipText.startsWith('autotestkit://cfg/') ? clipText : '';
    final String? pasted = await showImportConfigCodeDialog(
      context: context,
      initialInput: initialInput,
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    final String? restoredName = await _controller.importConfigCode(pasted);
    if (restoredName != null && mounted) {
      _testerCtrl.text = restoredName;
      await HapticFeedback.lightImpact();
    }
    if (mounted) {
      _showToast(_controller.statusMessage, isSuccess: _controller.statusOk);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        final List<ReportChannelModel> channels = _controller.channels;
        return AutoTestPageShell(
          title: 'Trung tâm kết nối & Cài đặt',
          subtitle: '${_controller.appName} · ${_controller.environment}',
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AutoTestBadge(
                label: channels.isEmpty
                    ? 'Chưa gắn kênh'
                    : '${_controller.activeCount}/${channels.length} kênh bật',
                color: channels.isEmpty
                    ? AutoTestColors.warning
                    : AutoTestColors.success,
                backgroundColor: channels.isEmpty
                    ? AutoTestColors.warningSoft
                    : AutoTestColors.successSoft,
                showDot: true,
              ),
            ),
          ],
          body: Column(
            children: <Widget>[
              if (_controller.statusMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: AutoTestStatusBanner(
                    message: _controller.statusMessage,
                    isSuccess: _controller.statusOk,
                    onClose: _controller.dismissStatus,
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: <Widget>[
                    TesterNameCard(
                      controller: _testerCtrl,
                      saving: _controller.saving,
                      onSave: _controller.saveTesterName,
                    ),
                    const SizedBox(height: 14),
                    GitRepoCard(
                      config: _controller.gitConfig,
                      testing: _controller.testingGit,
                      onConfigure: _openGitEditor,
                      onTestConnection: _controller.testGitConnection,
                      onClear: _controller.clearGitConfig,
                    ),
                    const SizedBox(height: 14),
                    TestAccountsCard(
                      accounts: _controller.testAccounts,
                      activeAccountId: _controller.activeAccountId,
                      onAdd: _openTestAccountEditor,
                      onSelect: _controller.selectTestAccount,
                      onEdit: (TestAccountProfileModel acc) =>
                          _openTestAccountEditor(existing: acc),
                      onRemove: _controller.removeTestAccount,
                    ),
                    const SizedBox(height: 14),
                    QuickConnectGridCard(
                      onSelectKind: (ReportChannelKind k) =>
                          _openConnector(initialKind: k),
                    ),
                    const SizedBox(height: 14),
                    ConnectedChannelsCard(
                      channels: channels,
                      pingingChannelId: _controller.pingingChannelId,
                      onToggleDefault: (ReportChannelModel ch, bool v) =>
                          _controller.toggleChannelDefault(
                              channel: ch, enabled: v),
                      onPing: _controller.pingChannel,
                      onActivateOnly: _controller.activateOnlyChannel,
                      onEdit: (ReportChannelModel ch) =>
                          _openConnector(existing: ch),
                      onRemove: _controller.removeChannel,
                    ),
                    const SizedBox(height: 14),
                    ConfigBackupShareCard(
                      copiedKind: _copiedKind,
                      onCopyPersonal: _copyConfigCode,
                      onImport: _importFromClipboardOrDialog,
                      onCopyTeam: _copyTeamConfigCode,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
