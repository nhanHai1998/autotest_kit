part of 'key_xray_detail_card.dart';

class _KeyedDetailBody extends StatelessWidget {
  const _KeyedDetailBody({
    required this.item,
    required this.onCopy,
  });

  final VisualKeyItem item;
  final Future<void> Function(String text, String label) onCopy;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
      ],
    );
  }
}

class _MissingKeyDetailBody extends StatelessWidget {
  const _MissingKeyDetailBody({
    required this.item,
    required this.route,
    required this.suggested,
    required this.onCopy,
    this.onSendToDev,
  });

  final VisualKeyItem item;
  final String route;
  final String suggested;
  final Future<void> Function(String text, String label) onCopy;
  final VoidCallback? onSendToDev;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
    );
  }
}
