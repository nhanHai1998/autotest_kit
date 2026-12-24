part of 'assert_pin_map_overlay.dart';

class _AssertPickerListCard extends StatelessWidget {
  const _AssertPickerListCard({
    required this.route,
    required this.items,
    required this.pinnedCount,
    required this.pinnedSignatures,
    required this.onSearchChanged,
    required this.onPickItem,
    required this.onBackToMap,
    required this.onDone,
  });

  final String route;
  final List<VisualKeyItem> items;
  final int pinnedCount;
  final Set<String> pinnedSignatures;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<VisualKeyItem> onPickItem;
  final VoidCallback onBackToMap;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AutoTestColors.surface,
      borderRadius: BorderRadius.circular(18),
      elevation: 10,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Chọn trường cần kiểm tra (Đã ghim $pinnedCount)',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          '$route · Chạm từng dòng để nhập giá trị mong đợi liên tục',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onBackToMap,
                    child: const Text('Xem Map'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.success,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                    ),
                    onPressed: onDone,
                    child: Text('Xong ($pinnedCount)'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: CupertinoSearchTextField(
                placeholder: 'Tìm theo Key hoặc chữ/giá trị đang hiển thị...',
                onChanged: onSearchChanged,
              ),
            ),
            const Divider(height: 1, color: AutoTestColors.border),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (BuildContext context, int i) {
                  final VisualKeyItem it = items[i];
                  final bool pinned = pinnedSignatures.contains(
                    AssertPinMapOverlay.signatureOf(it),
                  );
                  return InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => onPickItem(it),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: pinned
                            ? AutoTestColors.successSoft
                            : AutoTestColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: pinned
                              ? AutoTestColors.success.withValues(alpha: 0.45)
                              : AutoTestColors.border,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            pinned
                                ? CupertinoIcons.checkmark_circle_fill
                                : (it.hasKey
                                    ? CupertinoIcons.tag_fill
                                    : CupertinoIcons.exclamationmark_circle),
                            size: 18,
                            color: pinned
                                ? AutoTestColors.success
                                : (it.hasKey
                                    ? AutoTestColors.primary
                                    : AutoTestColors.warning),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  it.displayText.isNotEmpty
                                      ? it.displayText
                                      : it.identifier,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AutoTestColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  it.hasKey
                                      ? 'Key: ${it.identifier}'
                                      : 'Chưa có Key (bám theo chữ)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AutoTestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            pinned ? 'Ghim thêm' : 'Chọn',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: pinned
                                  ? AutoTestColors.success
                                  : AutoTestColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
