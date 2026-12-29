import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Prompts QA to paste a Discord attachment URL (`https://...`), compact share
/// code (`autotestkit://casez/...`), or JSON/YAML payload to import saved cases.
Future<String?> showImportCaseDialog(
  BuildContext context, {
  String initialValue = '',
}) {
  var draft = initialValue;
  return showAutoTestDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AutoTestDialog(
      title: 'Nhập Case',
      subtitle: 'Link Discord · Mã ngắn · YAML',
      icon: CupertinoIcons.tray_arrow_down_fill,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Dán Link Discord (_session.json / backup), mã autotestkit://casez/..., hoặc nội dung YAML do AI sinh. Có bước xem trước trước khi lưu.',
            style: TextStyle(
              fontSize: 12,
              color: AutoTestColors.inkMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: initialValue,
            onChanged: (String v) => draft = v,
            maxLines: 7,
            autofocus: true,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Dán Link, Mã ngắn hoặc YAML',
              hint: 'https://cdn.discordapp.com/... hoặc autotestkit://casez/...',
            ),
          ),
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        AutoTestButton(
          label: 'Tải & Nhập',
          icon: CupertinoIcons.arrow_down_circle_fill,
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(draft.trim()),
        ),
      ],
    ),
  );
}
