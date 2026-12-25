import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

part 'key_xray_detail_sections.dart';

/// Smart-positioned detail card shown when QA taps a box in `KeyXrayOverlay`.
class KeyXrayDetailCard extends StatelessWidget {
  const KeyXrayDetailCard({
    super.key,
    required this.item,
    required this.route,
    required this.copiedNotice,
    required this.onCopy,
    required this.onDismiss,
    this.onSendToDev,
  });

  final VisualKeyItem item;
  final String route;
  final String copiedNotice;
  final Future<void> Function(String text, String label) onCopy;
  final VoidCallback onDismiss;
  final VoidCallback? onSendToDev;

  @override
  Widget build(BuildContext context) {
    final bool hasKey = item.hasKey;
    final bool isDynamicKey = item.hasDynamicKey;
    final Color accent = isDynamicKey
        ? const Color(0xFFD97706)
        : (hasKey ? AutoTestColors.success : AutoTestColors.danger);
    final Color softBg = isDynamicKey
        ? const Color(0xFFFEF3C7)
        : (hasKey ? AutoTestColors.successSoft : AutoTestColors.dangerSoft);
    final String kindLabel = item.isTextField
        ? 'Ô nhập liệu'
        : (item.isInteractive
            ? 'Nút / Phần tử bấm'
            : (item.isDynamicValue
                ? 'Kết quả động (số/tiền/ngày)'
                : 'Chữ hiển thị'));
    final String suggested = item.suggestKey(route);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      hasKey && !isDynamicKey
                          ? CupertinoIcons.checkmark_seal_fill
                          : CupertinoIcons.exclamationmark_triangle_fill,
                      size: 13,
                      color: accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isDynamicKey
                          ? 'KEY ĐỘNG (DỄ LỖI) · $kindLabel'
                          : (hasKey
                              ? 'ĐÃ CÓ KEY · $kindLabel'
                              : 'THIẾU KEY · $kindLabel'),
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (copiedNotice.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    copiedNotice,
                    style: const TextStyle(
                      color: AutoTestColors.success,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: onDismiss,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    CupertinoIcons.xmark_circle_fill,
                    size: 20,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasKey)
            _KeyedDetailBody(item: item, onCopy: onCopy)
          else
            _MissingKeyDetailBody(
              item: item,
              route: route,
              suggested: suggested,
              onCopy: onCopy,
              onSendToDev: onSendToDev,
            ),
        ],
      ),
    );
  }
}
