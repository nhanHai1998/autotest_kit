import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';

/// Card điều khiển 1 máy in ảo chuẩn iOS 18 tiếng Việt 100%:
/// tên máy, khổ giấy (`80mm`/`50x30`), địa chỉ `IP:port` chạm copy, Switch
/// bật/tắt, chọn 7 chế độ `DLE EOT`, và thanh trượt Độ trễ in `0 – 8000ms`.
class VirtualPrinterCard extends StatelessWidget {
  const VirtualPrinterCard({
    super.key,
    required this.hub,
    required this.slot,
    required this.onToggle,
    required this.onTestSlot,
    this.onDeleteSlot,
  });

  final VirtualPrinterHub hub;
  final VirtualPrinterSlot slot;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTestSlot;
  final VoidCallback? onDeleteSlot;

  Future<void> _pickMode(BuildContext context) async {
    final VirtualPrinterMode? chosen =
        await showCupertinoModalPopup<VirtualPrinterMode>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: Text('${slot.name} (:${slot.port})'),
        message: const Text('Chọn trạng thái / lỗi DLE EOT giả lập'),
        actions: VirtualPrinterMode.values
            .map(
              (VirtualPrinterMode m) => CupertinoActionSheetAction(
                isDefaultAction: m == slot.mode,
                onPressed: () => Navigator.of(ctx).pop(m),
                child: Text(m.label),
              ),
            )
            .toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
    if (chosen != null) {
      hub.setSlotMode(slot: slot, mode: chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accent =
        slot.isLabel ? AutoTestColors.teal : AutoTestColors.primary;
    final Color accentSoft =
        slot.isLabel ? AutoTestColors.tealSoft : AutoTestColors.primarySoft;
    final String addr = '${hub.hostIp.value}:${slot.port}';
    final bool isFault = slot.mode != VirtualPrinterMode.ok;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: slot.enabled
              ? accent.withValues(alpha: 0.45)
              : AutoTestColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentSoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  slot.paperSize,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  slot.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              CupertinoSwitch(
                value: slot.enabled,
                activeTrackColor: accent,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              AutoTestButton(
                label: addr,
                icon: CupertinoIcons.doc_on_doc,
                variant: AutoTestButtonVariant.secondary,
                size: AutoTestButtonSize.compact,
                pill: true,
                onPressed: () {
                  unawaited(Clipboard.setData(ClipboardData(text: addr)));
                  AutoTestToast.show(context, 'Đã copy $addr');
                },
              ),
              AutoTestChip(
                label: slot.mode.label,
                selected: isFault,
                color: isFault ? AutoTestColors.warning : accent,
                compact: true,
                onTap: () => unawaited(_pickMode(context)),
              ),
              AutoTestButton(
                label: 'In thử',
                icon: CupertinoIcons.printer,
                variant: AutoTestButtonVariant.tonal,
                color: accent,
                size: AutoTestButtonSize.compact,
                pill: true,
                onPressed: onTestSlot,
              ),
              if (onDeleteSlot != null)
                AutoTestIconButton(
                  tooltip: 'Xoá máy in',
                  icon: CupertinoIcons.trash,
                  size: 28,
                  iconSize: 14,
                  color: AutoTestColors.danger,
                  backgroundColor: AutoTestColors.dangerSoft,
                  onPressed: onDeleteSlot,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Text(
                'Độ trễ: ${slot.delayMs}ms',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  color: AutoTestColors.inkSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CupertinoSlider(
                  value: slot.delayMs.toDouble(),
                  max: 8000,
                  divisions: 32,
                  activeColor: accent,
                  onChanged: (double v) =>
                      hub.setSlotDelay(slot: slot, delayMs: v.round()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

