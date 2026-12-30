import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

enum SendToDevTargetKind { discord, git, copyShareCode }

class SendCasesToDevSelection {
  const SendCasesToDevSelection({
    required this.environment,
    required this.targetKind,
    this.channel,
  });

  final String environment;
  final SendToDevTargetKind targetKind;
  final ReportChannelModel? channel;
}

/// 1-tap sheet letting QA send 1 or multiple saved cases from Kho Case to Dev
/// (Discord channel, Git repo, or Copy share code) while stamping `[82]` /
/// `[UAT]` / `Dùng chung` clearly so Dev never mixes environments.
Future<SendCasesToDevSelection?> showSendCasesToDevSheet({
  required BuildContext context,
  required List<SavedTestCaseModel> cases,
  required String defaultEnvironment,
  required List<ReportChannelModel> discordChannels,
  required bool gitConfigured,
}) {
  return showAutoTestSheet<SendCasesToDevSelection>(
    context: context,
    builder: (_) => _SendCasesToDevSheet(
      cases: cases,
      defaultEnvironment: defaultEnvironment,
      discordChannels: discordChannels,
      gitConfigured: gitConfigured,
    ),
  );
}

class _SendCasesToDevSheet extends StatefulWidget {
  const _SendCasesToDevSheet({
    required this.cases,
    required this.defaultEnvironment,
    required this.discordChannels,
    required this.gitConfigured,
  });

  final List<SavedTestCaseModel> cases;
  final String defaultEnvironment;
  final List<ReportChannelModel> discordChannels;
  final bool gitConfigured;

  @override
  State<_SendCasesToDevSheet> createState() => _SendCasesToDevSheetState();
}

class _SendCasesToDevSheetState extends State<_SendCasesToDevSheet> {
  late String _env;

  @override
  void initState() {
    super.initState();
    final String firstCaseEnv =
        widget.cases.isNotEmpty ? widget.cases.first.environment : '';
    _env = firstCaseEnv.isNotEmpty
        ? firstCaseEnv
        : SavedTestCaseModel.normalizeEnvironment(widget.defaultEnvironment);
  }

  @override
  Widget build(BuildContext context) {
    final int count = widget.cases.length;
    final String envPrefix = _env.isNotEmpty ? '[$_env] ' : '';

    return AutoTestSheetContainer(
      title: count == 1 ? 'Gửi Case cho Dev' : 'Gửi $count Case cho Dev',
      subtitle: count == 1
          ? '$envPrefix${widget.cases.first.title}'
          : '${envPrefix}Gửi cả bộ $count case đã chọn (giữ nguyên các bước & kết quả)',
      leadingIcon: CupertinoIcons.paperplane_fill,
      leadingColor: AutoTestColors.primary,
      maxHeightFactor: 0.78,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        children: <Widget>[
          const Text(
            '1. CHỌN MÔI TRƯỜNG TEST',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.inkMuted,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (String label, String val) in const <(String, String)>[
                ('Môi trường 82', '82'),
                ('Môi trường UAT', 'UAT'),
                ('Dùng chung', ''),
              ])
                AutoTestChip(
                  label: label,
                  selected: _env == val,
                  color: val == 'UAT'
                      ? AutoTestColors.violet
                      : (val == '82'
                          ? AutoTestColors.primary
                          : AutoTestColors.teal),
                  onTap: () => setState(() => _env = val),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _env.isNotEmpty
                ? 'Sẽ tự đóng dấu [$_env] vào case và tin nhắn gửi Dev để không bị lẫn môi trường.'
                : 'Case dùng chung — không gắn nhãn môi trường riêng.',
            style: const TextStyle(
              fontSize: 11.5,
              color: AutoTestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '2. CHỌN NƠI GỬI CHO DEV',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.inkMuted,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 8),
          for (final ReportChannelModel ch in widget.discordChannels)
            _TargetTile(
              icon: CupertinoIcons.chat_bubble_2_fill,
              iconColor: AutoTestColors.primary,
              title: 'Gửi lên kênh Discord: ${ch.name}',
              subtitle: 'Đính kèm file bộ case ${envPrefix.trim()} cho Dev & QA nhập 1 chạm',
              onTap: () => Navigator.of(context).pop(
                SendCasesToDevSelection(
                  environment: _env,
                  targetKind: SendToDevTargetKind.discord,
                  channel: ch,
                ),
              ),
            ),
          if (widget.gitConfigured)
            _TargetTile(
              icon: CupertinoIcons.arrow_up_doc_fill,
              iconColor: AutoTestColors.violet,
              title: count == 1
                  ? 'Đẩy thẳng lên kho Git'
                  : 'Đẩy $count case lên kho Git',
              subtitle: 'Tự tạo file YAML kèm thẻ # env: ${_env.isEmpty ? 'all' : _env}',
              onTap: () => Navigator.of(context).pop(
                SendCasesToDevSelection(
                  environment: _env,
                  targetKind: SendToDevTargetKind.git,
                ),
              ),
            ),
          _TargetTile(
            icon: CupertinoIcons.doc_on_clipboard_fill,
            iconColor: AutoTestColors.teal,
            title: count == 1
                ? 'Copy mã chia sẻ nhanh'
                : 'Copy JSON bộ $count case',
            subtitle: 'Dán trực tiếp vào Zalo / Telegram / Slack cho Dev',
            onTap: () => Navigator.of(context).pop(
              SendCasesToDevSelection(
                environment: _env,
                targetKind: SendToDevTargetKind.copyShareCode,
              ),
            ),
          ),
          if (widget.discordChannels.isEmpty && !widget.gitConfigured)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                '💡 Mẹo: Vào Cài đặt → Kết nối để gắn Webhook Discord hoặc kho Git giúp gửi 1 chạm nhanh hơn.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AutoTestColors.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TargetTile extends StatelessWidget {
  const _TargetTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AutoTestRadii.md),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AutoTestRadii.md),
              border: Border.all(color: AutoTestColors.border, width: 0.6),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  CupertinoIcons.chevron_right,
                  size: 15,
                  color: AutoTestColors.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
