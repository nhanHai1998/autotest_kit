import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Khung Nhật ký giao thức nền tối (`#1C1C1E`) giống Terminal, có màu phân biệt.
class VirtualPrinterConsoleView extends StatelessWidget {
  const VirtualPrinterConsoleView({
    super.key,
    required this.logs,
    required this.onCopied,
  });

  final List<String> logs;
  final VoidCallback onCopied;

  Color _lineColor(String line) {
    if (line.contains('RÁC') ||
        line.contains('LỖI') ||
        line.contains('ĐỨT') ||
        line.contains('TỪ CHỐI')) {
      return AutoTestColors.darkDanger;
    }
    if (line.contains('SẠCH') || line.contains('ĐANG NGHE')) {
      return AutoTestColors.darkSuccess;
    }
    if (line.contains('TRÙNG') ||
        line.contains('STRESS') ||
        line.contains('KHÔNG TRẢ LỜI')) {
      return AutoTestColors.darkWarning;
    }
    return AutoTestColors.darkCyan;
  }

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const AutoTestEmptyState(
        icon: CupertinoIcons.chevron_left_slash_chevron_right,
        title: 'Chưa có nhật ký giao thức',
        subtitle: 'Bật 1 máy in ảo để bắt đầu ghi log TCP / ESC-POS.',
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AutoTestColors.darkGlass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AutoTestColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: <Widget>[
                const Icon(
                  CupertinoIcons.chevron_left_slash_chevron_right,
                  size: 16,
                  color: AutoTestColors.darkSuccess,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nhật ký ESC/POS (${logs.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AutoTestColors.surface,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                AutoTestButton(
                  label: 'Copy Log',
                  icon: CupertinoIcons.doc_on_doc,
                  variant: AutoTestButtonVariant.tonal,
                  color: AutoTestColors.darkPrimary,
                  size: AutoTestButtonSize.compact,
                  pill: true,
                  onPressed: () {
                    unawaited(
                      Clipboard.setData(ClipboardData(text: logs.join('\n'))),
                    );
                    onCopied();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              itemCount: logs.length,
              itemBuilder: (_, int i) {
                final String line = logs[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    line,
                    style: TextStyle(
                      color: _lineColor(line),
                      fontSize: 11.5,
                      height: 1.35,
                      fontFamily: 'monospace',
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

