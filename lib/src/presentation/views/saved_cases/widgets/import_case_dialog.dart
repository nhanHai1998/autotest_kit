import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Prompts QA to paste a Discord attachment URL (`https://...`), compact share
/// code (`autotestkit://casez/...`), or JSON payload to import saved cases.
Future<String?> showImportCaseDialog(
  BuildContext context, {
  String initialValue = '',
}) {
  var draft = initialValue;
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Nhập Case (Link / Mã ngắn / YAML)',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Dán Link Discord (_session.json / backup), mã autotestkit://casez/..., hoặc nội dung YAML do AI sinh. Nhiều file YAML: ngăn cách bằng dòng  # ===== file: flows/<module>/cases/TC_X.yaml =====  Sẽ có bước xem trước trước khi lưu.',
            style: TextStyle(
              fontSize: 12,
              color: AutoTestColors.inkMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            initialValue: initialValue,
            onChanged: (String v) => draft = v,
            maxLines: 8,
            autofocus: true,
            decoration: autoTestInputDecoration(
              label: 'Dán Link, Mã ngắn hoặc YAML',
              hint: 'https://cdn.discordapp.com/... hoặc autotestkit://casez/...',
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(draft.trim()),
          child: const Text('Tải & Nhập'),
        ),
      ],
    ),
  );
}
