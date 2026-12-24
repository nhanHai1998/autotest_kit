import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Quick team-channel preset chips shown at the top of [ChannelEditorDialog]
/// so QA can pick a built-in Dev/Team webhook without copying URLs manually.
class ChannelDiscordPresetsBar extends StatelessWidget {
  const ChannelDiscordPresetsBar({
    super.key,
    required this.presets,
    required this.currentUrl,
    required this.onSelectPreset,
  });

  final List<ReportChannelModel> presets;
  final String currentUrl;
  final ValueChanged<ReportChannelModel> onSelectPreset;

  @override
  Widget build(BuildContext context) {
    if (presets.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Chọn nhanh kênh team có sẵn (không cần dán lại Webhook)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AutoTestColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: presets.map((ReportChannelModel preset) {
            final bool isCurrent = currentUrl
                .trim()
                .startsWith(preset.url.split('?').first.trim());
            return ActionChip(
              avatar: Icon(
                Icons.forum_outlined,
                size: 15,
                color: isCurrent
                    ? AutoTestColors.discord
                    : AutoTestColors.inkMuted,
              ),
              label: Text(
                preset.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              backgroundColor: isCurrent
                  ? AutoTestColors.softBgForChannel(ReportChannelKind.discord)
                  : AutoTestColors.surfaceSubtle,
              side: BorderSide(
                color: isCurrent
                    ? AutoTestColors.discord
                    : AutoTestColors.border,
              ),
              onPressed: () => onSelectPreset(preset),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// Optional Discord Thread / Forum topic inputs inside [ChannelEditorDialog].
class ChannelDiscordThreadFields extends StatelessWidget {
  const ChannelDiscordThreadFields({
    super.key,
    required this.threadNameController,
    required this.threadIdController,
    required this.onPasteThread,
  });

  final TextEditingController threadNameController;
  final TextEditingController threadIdController;
  final VoidCallback onPasteThread;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 12),
        TextField(
          controller: threadNameController,
          decoration: autoTestInputDecoration(
            label: 'Tên chủ đề / Forum Thread (tuỳ chọn)',
            hint: 'VD: Vi ↔ Dev Hải, [EPM-5475] Kho hàng',
            prefixIcon: Icons.forum_outlined,
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: ActionChip(
            avatar: const Icon(Icons.person_outline, size: 16),
            label: const Text(
              'Mỗi tester 1 chủ đề (tên theo Tester)',
              style: TextStyle(fontSize: 12),
            ),
            onPressed: () {
              const String t = 'Tester {tester}';
              threadNameController.value = const TextEditingValue(
                text: t,
                selection: TextSelection.collapsed(offset: t.length),
              );
            },
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text(
            'Cần Webhook tạo trong kênh Forum. {tester} tự thay bằng tên Tester; '
            'chủ đề được tạo ở lần gửi đầu và các lần sau gửi vào đúng chủ đề đó '
            '(không cần bot). Kênh thường (không Forum) vẫn nhận báo cáo bình thường.',
            style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: threadIdController,
          onChanged: (String v) {
            final String extracted =
                ReportChannelModel.extractDiscordThreadId(v);
            if (extracted.isNotEmpty && extracted != v.trim()) {
              threadIdController.value = TextEditingValue(
                text: extracted,
                selection: TextSelection.collapsed(offset: extracted.length),
              );
            }
          },
          decoration: autoTestInputDecoration(
            label: 'Thread ID hoặc Link chủ đề Discord (tuỳ chọn)',
            hint: 'Dán link https://discord.com/channels/... hoặc để trống',
            prefixIcon: Icons.tag_rounded,
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AutoTestColors.discord,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                ),
                onPressed: onPasteThread,
                icon: const Icon(Icons.content_paste_rounded, size: 15),
                label: const Text(
                  'Dán',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
