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
        'Nhập Case từ Link Discord / Mã ngắn',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Trên Discord: nhấn giữ file _session.json hoặc autotest_cases_backup.json → Copy Link rồi dán 1 dòng vào đây (không cần copy nội dung JSON).',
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
            maxLines: 3,
            autofocus: true,
            decoration: autoTestInputDecoration(
              label: 'Dán Link Discord (https://...) hoặc Mã ngắn',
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
