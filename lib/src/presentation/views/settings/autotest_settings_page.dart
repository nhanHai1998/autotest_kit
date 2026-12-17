import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../autotest_kit.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../reporters/custom_webhook_reporter.dart';
import '../../../reporters/discord_webhook_reporter.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import 'widgets/channel_editor_dialog.dart';

/// Unified Connection Hub & Settings page where QA binds Discord, Jira, or
/// Slack/Lark/Custom Webhooks once and persists them on-device.
class AutoTestSettingsPage extends StatefulWidget {
  const AutoTestSettingsPage({super.key});

  @override
  State<AutoTestSettingsPage> createState() => _AutoTestSettingsPageState();
}

class _AutoTestSettingsPageState extends State<AutoTestSettingsPage> {
  late final TextEditingController _testerCtrl;
  late List<ReportChannelModel> _channels;
  bool _saving = false;
  String? _pingingChannelId;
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

  Future<void> _persist({String? customSuccessMessage}) async {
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
        _statusMessage = customSuccessMessage ??
            'Đã lưu cấu hình (${_channels.length} kênh) vào máy.';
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
    await _persist(
      customSuccessMessage: 'Đã kết nối và lưu kênh "${saved.name}".',
    );
  }

  Future<void> _activateOnlyChannel(ReportChannelModel target) async {
    setState(() {
      _channels = _channels
          .map(
            (ReportChannelModel c) =>
                c.copyWith(enabledByDefault: c.id == target.id),
          )
          .toList();
    });
    await _persist(
      customSuccessMessage:
          'Đã chuyển sang chỉ gửi cho "${target.name}" (các kênh khác tạm tắt).',
    );
  }

  Future<void> _toggleDefault(ReportChannelModel ch, bool enabled) async {
    final int idx = _channels.indexWhere((ReportChannelModel c) => c.id == ch.id);
    if (idx < 0) return;
    setState(() {
      _channels[idx] = ch.copyWith(enabledByDefault: enabled);
    });
    await _persist(
      customSuccessMessage: enabled
          ? 'Đã bật mặc định cho "${ch.name}".'
          : 'Đã tắt mặc định cho "${ch.name}".',
    );
  }

  Future<void> _pingChannel(ReportChannelModel ch) async {
    setState(() {
      _pingingChannelId = ch.id;
      _statusMessage = '';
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
              ? 'Cấu hình "${ch.name}" hợp lệ và sẵn sàng gửi.'
              : 'Thiếu thông tin bắt buộc cho "${ch.name}".',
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
      _pingingChannelId = null;
      _statusOk = res.success;
      _statusMessage = res.message;
    });
  }

  Future<void> _removeChannel(ReportChannelModel ch) async {
    setState(() {
      _channels.removeWhere((ReportChannelModel c) => c.id == ch.id);
    });
    await _persist(customSuccessMessage: 'Đã gỡ kênh "${ch.name}".');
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
          'Đã copy mã sao lưu 1 dòng! Dán lại trong 1 giây nếu đổi máy hoặc cài lại app.';
    });
  }

  Future<void> _importFromClipboardOrDialog() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String clipText = clip?.text?.trim() ?? '';
    if (clipText.startsWith('autotestkit://cfg/')) {
      final AutoTestRuntimeSettings? parsed =
          AutoTestRuntimeSettings.tryParseConfigCode(clipText);
      if (parsed != null && mounted) {
        _testerCtrl.text = parsed.testerName;
        setState(() {
          _channels = List<ReportChannelModel>.from(parsed.effectiveChannels);
        });
        await _persist(
          customSuccessMessage:
              'Đã khôi phục ngay ${parsed.effectiveChannels.length} kênh từ Clipboard!',
        );
        return;
      }
    }
    if (!mounted) return;
    var draft = clipText;
    final String? pasted = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Khôi phục từ mã cấu hình',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextFormField(
          initialValue: clipText,
          onChanged: (String v) => draft = v,
          maxLines: 3,
          autofocus: true,
          decoration: autoTestInputDecoration(
            label: 'Mã cấu hình',
            hint: 'autotestkit://cfg/...',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(draft.trim()),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    final AutoTestRuntimeSettings? parsed =
        AutoTestRuntimeSettings.tryParseConfigCode(pasted);
    if (parsed == null) {
      setState(() {
        _statusOk = false;
        _statusMessage =
            'Mã cấu hình chưa đúng định dạng (bắt đầu bằng autotestkit://cfg/).';
      });
      return;
    }
    _testerCtrl.text = parsed.testerName;
    setState(() {
      _channels = List<ReportChannelModel>.from(parsed.effectiveChannels);
    });
    await _persist(
      customSuccessMessage:
          'Đã khôi phục ${parsed.effectiveChannels.length} kênh thành công!',
    );
  }

  String _initials(String name) {
    final String t = name.trim();
    if (t.isEmpty) return 'QA';
    final List<String> parts = t.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final int activeCount =
        _channels.where((ReportChannelModel c) => c.enabledByDefault).length;

    return AutoTestPageShell(
      title: 'Trung tâm kết nối & Cài đặt',
      subtitle: '${AutoTestKit.config.appName} · ${AutoTestKit.config.environment}',
      actions: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: AutoTestBadge(
            label: _channels.isEmpty
                ? 'Chưa gắn kênh'
                : '$activeCount/${_channels.length} kênh bật',
            color: _channels.isEmpty
                ? AutoTestColors.warning
                : AutoTestColors.success,
            backgroundColor: _channels.isEmpty
                ? AutoTestColors.warningSoft
                : AutoTestColors.successSoft,
            showDot: true,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          if (_statusMessage.isNotEmpty) ...<Widget>[
            AutoTestStatusBanner(
              message: _statusMessage,
              isSuccess: _statusOk,
              onClose: () => setState(() => _statusMessage = ''),
            ),
            const SizedBox(height: 14),
          ],

          // 1. Tester Identity Card
          AutoTestCard(
            title: 'Người kiểm thử',
            subtitle: 'Tự gắn tên vào mọi báo cáo lỗi & file Excel',
            icon: Icons.person_outline_rounded,
            trailing: CircleAvatar(
              radius: 17,
              backgroundColor: AutoTestColors.primarySoft,
              child: Text(
                _initials(_testerCtrl.text),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AutoTestColors.primary,
                ),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _testerCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: autoTestInputDecoration(
                      label: 'Tên Tester / Dev',
                      hint: 'VD: Hải QA, Lan Tester',
                      prefixIcon: Icons.badge_outlined,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saving
                        ? null
                        : () => _persist(
                              customSuccessMessage:
                                  'Đã lưu tên người test "${_testerCtrl.text.trim()}".',
                            ),
                    child: const Text(
                      'Lưu',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Unified Quick Connect Grid (1 tap -> bottom sheet with Paste + Ping + Save)
          AutoTestCard(
            title: 'Kết nối nhanh kênh nhận báo cáo',
            subtitle: 'Chạm để dán Webhook, gửi thử & lưu trong 1 bước',
            icon: Icons.add_link_rounded,
            iconColor: AutoTestColors.discord,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool wide = constraints.maxWidth >= 520;
                final double itemWidth = wide
                    ? (constraints.maxWidth - 30) / 4
                    : (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: ReportChannelKind.values.map((ReportChannelKind k) {
                    final Color accent = AutoTestColors.accentForChannel(k);
                    final Color soft = AutoTestColors.softBgForChannel(k);
                    return SizedBox(
                      width: itemWidth,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openConnector(initialKind: k),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AutoTestColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AutoTestColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: soft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      AutoTestColors.iconForChannel(k),
                                      size: 18,
                                      color: accent,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 18,
                                    color: accent.withValues(alpha: 0.7),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                k.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AutoTestColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AutoTestColors.subtitleForChannel(k),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AutoTestColors.inkMuted,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // 3. Connected Channels List
          AutoTestCard(
            title: 'Kênh đã kết nối (${_channels.length})',
            subtitle: 'Lưu cục bộ trên thiết bị — tự khôi phục mỗi lần mở app',
            icon: Icons.hub_outlined,
            iconColor: AutoTestColors.success,
            child: _channels.isEmpty
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: const Column(
                      children: <Widget>[
                        Icon(
                          Icons.link_off_rounded,
                          size: 28,
                          color: AutoTestColors.inkMuted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Chưa có kênh nào được kết nối',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Chạm vào Discord hoặc Jira ở khung trên để dán Webhook.\nBáo cáo vẫn luôn được lưu dự phòng trên máy.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AutoTestColors.inkMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: _channels.asMap().entries.map((
                      MapEntry<int, ReportChannelModel> entry,
                    ) {
                      final ReportChannelModel ch = entry.value;
                      final bool isLast = entry.key == _channels.length - 1;
                      final Color accent = AutoTestColors.accentForChannel(
                        ch.kind,
                      );
                      final bool pinging = _pingingChannelId == ch.id;
                      return Container(
                        margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AutoTestColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: ch.enabledByDefault
                                ? accent.withValues(alpha: 0.35)
                                : AutoTestColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AutoTestColors.softBgForChannel(
                                      ch.kind,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    AutoTestColors.iconForChannel(ch.kind),
                                    color: accent,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        ch.name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AutoTestColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${ch.kind.label} · ${ch.safeSummary}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AutoTestColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: ch.enabledByDefault,
                                  activeThumbColor: accent,
                                  onChanged: (bool v) => _toggleDefault(ch, v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Divider(
                              height: 1,
                              color: AutoTestColors.divider,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: accent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  onPressed: pinging
                                      ? null
                                      : () => _pingChannel(ch),
                                  icon: pinging
                                      ? SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: accent,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.wifi_tethering_rounded,
                                          size: 16,
                                        ),
                                  label: Text(
                                    pinging ? 'Đang thử...' : 'Gửi thử',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                if (_channels.length > 1)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: AutoTestColors.success,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    onPressed: () => _activateOnlyChannel(ch),
                                    icon: const Icon(
                                      Icons.person_pin_circle_outlined,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Chỉ chọn kênh này',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        AutoTestColors.inkSecondary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  onPressed: () =>
                                      _openConnector(existing: ch),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Sửa',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: AutoTestColors.danger,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  onPressed: () => _removeChannel(ch),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Gỡ',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 14),

          // 4. Quick 1-Line Config Backup / Restore
          AutoTestCard(
            title: 'Chuyển máy / Sao lưu nhanh',
            subtitle: '1 dòng mã khôi phục toàn bộ kênh khi cài lại app',
            icon: Icons.sync_alt_rounded,
            iconColor: AutoTestColors.violet,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AutoTestColors.ink,
                        side: const BorderSide(color: AutoTestColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _copyConfigCode,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text(
                        'Copy mã cấu hình',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AutoTestColors.violet,
                        side: BorderSide(
                          color: AutoTestColors.violet.withValues(alpha: 0.4),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _importFromClipboardOrDialog,
                      icon: const Icon(Icons.content_paste_go_rounded, size: 16),
                      label: const Text(
                        'Dán khôi phục',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
