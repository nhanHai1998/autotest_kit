import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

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
    final Color accent =
        hasKey ? AutoTestColors.success : AutoTestColors.danger;
    final Color softBg =
        hasKey ? AutoTestColors.successSoft : AutoTestColors.dangerSoft;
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
                      hasKey
                          ? CupertinoIcons.checkmark_seal_fill
                          : CupertinoIcons.exclamationmark_triangle_fill,
                      size: 13,
                      color: accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasKey ? 'ĐÃ CÓ KEY · $kindLabel' : 'THIẾU KEY · $kindLabel',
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
          if (hasKey) ...<Widget>[
            const Text(
              'SEMANTICS KEY ID',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.inkMuted,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                item.identifier,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.ink,
                ),
              ),
            ),
            if (item.displayText.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'Nhãn hiển thị: ${item.displayText}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.primary,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(item.identifier, 'Key ID'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          CupertinoIcons.doc_on_doc,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Copy Key ID',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ] else ...<Widget>[
            Text(
              'Phần tử: ${item.displayText}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Vị trí: (${item.rect.left.round()}, ${item.rect.top.round()}) · '
              '${item.rect.width.round()}×${item.rect.height.round()}pt · Route: $route',
              style: const TextStyle(
                fontSize: 11.5,
                color: AutoTestColors.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'GỢI Ý TÊN KEY CHO DEV GẮN VÀO WIDGET',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.inkMuted,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                suggested,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.danger,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (onSendToDev != null) ...<Widget>[
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      minimumSize: const Size(0, 38),
                      color: AutoTestColors.danger,
                      borderRadius: BorderRadius.circular(11),
                      onPressed: onSendToDev,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            CupertinoIcons.paperplane_fill,
                            size: 13,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Gửi Dev',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.primary,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(suggested, 'gợi ý Key'),
                    child: const Text(
                      'Copy gợi ý',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    minimumSize: const Size(0, 38),
                    color: AutoTestColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(11),
                    onPressed: () => onCopy(
                      "AutoTestKey(id: '$suggested', child: ...)",
                      'snippet AutoTestKey',
                    ),
                    child: const Text(
                      'Copy code',
                      style: TextStyle(
                        color: AutoTestColors.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
