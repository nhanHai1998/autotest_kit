import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

export 'channel_editor_footer.dart';

/// Header section for [ChannelEditorDialog] with drag handle, icon & close button.
class ChannelEditorHeader extends StatelessWidget {
  const ChannelEditorHeader({
    super.key,
    required this.kind,
    required this.isEditing,
    required this.onClose,
  });

  final ReportChannelKind kind;
  final bool isEditing;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Color accent = AutoTestColors.accentForChannel(kind);
    return Column(
      mainAxisSize: MainAxisSize.min,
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
                color: AutoTestColors.softBgForChannel(kind),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                AutoTestColors.iconForChannel(kind),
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
                    isEditing
                        ? 'Chỉnh sửa kênh báo cáo'
                        : 'Kết nối kênh nhận báo cáo',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                  Text(
                    AutoTestColors.subtitleForChannel(kind),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(
                Icons.close_rounded,
                color: AutoTestColors.inkMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Interactive chip selector for picking [ReportChannelKind].
class ChannelKindSelector extends StatelessWidget {
  const ChannelKindSelector({
    super.key,
    required this.selectedKind,
    required this.onSelected,
  });

  final ReportChannelKind selectedKind;
  final ValueChanged<ReportChannelKind> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: ReportChannelKind.values.map((ReportChannelKind k) {
        final bool selected = selectedKind == k;
        final Color c = AutoTestColors.accentForChannel(k);
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelected(k),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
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
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? c : AutoTestColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Jira REST API credential fields for [ChannelEditorDialog].
class ChannelJiraRestFields extends StatelessWidget {
  const ChannelJiraRestFields({
    super.key,
    required this.projectController,
    required this.issueTypeController,
    required this.emailController,
    required this.tokenController,
  });

  final TextEditingController projectController;
  final TextEditingController issueTypeController;
  final TextEditingController emailController;
  final TextEditingController tokenController;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: projectController,
                decoration: autoTestInputDecoration(
                  label: 'Project Key',
                  hint: 'VD: EPM',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: issueTypeController,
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
          controller: emailController,
          decoration: autoTestInputDecoration(
            label: 'Jira Email',
            prefixIcon: Icons.email_outlined,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: tokenController,
          obscureText: true,
          decoration: autoTestInputDecoration(
            label: 'Jira API Token',
            prefixIcon: Icons.key_rounded,
          ),
        ),
      ],
    );
  }
}


