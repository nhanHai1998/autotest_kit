part of 'assert_pin_map_overlay.dart';

class _AssertPickerListCard extends StatelessWidget {
  const _AssertPickerListCard({
    required this.route,
    required this.items,
    required this.hiddenItems,
    required this.showHiddenTab,
    required this.onToggleHiddenTab,
    required this.pinnedCount,
    required this.pinnedSignatures,
    required this.onSearchChanged,
    required this.onPickItem,
    required this.onPickHiddenItem,
    required this.onBackToMap,
    required this.onDone,
  });

  final String route;
  final List<VisualKeyItem> items;
  final List<ScreenCatalogEntry> hiddenItems;
  final bool showHiddenTab;
  final ValueChanged<bool> onToggleHiddenTab;
  final int pinnedCount;
  final Set<String> pinnedSignatures;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<VisualKeyItem> onPickItem;
  final ValueChanged<ScreenCatalogEntry> onPickHiddenItem;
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
                  AutoTestButton(
                    label: 'Xem Map',
                    variant: AutoTestButtonVariant.plain,
                    size: AutoTestButtonSize.compact,
                    onPressed: onBackToMap,
                  ),
                  const SizedBox(width: 4),
                  AutoTestButton(
                    label: 'Xong ($pinnedCount)',
                    color: AutoTestColors.success,
                    variant: AutoTestButtonVariant.primary,
                    size: AutoTestButtonSize.compact,
                    pill: true,
                    onPressed: onDone,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: CupertinoSearchTextField(
                placeholder: 'Tìm theo Key hoặc chữ/giá trị...',
                onChanged: onSearchChanged,
              ),
            ),
            if (hiddenItems.isNotEmpty || showHiddenTab)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<bool>(
                    groupValue: showHiddenTab,
                    backgroundColor: AutoTestColors.fillQuaternary,
                    thumbColor: AutoTestColors.surface,
                    onValueChanged: (bool? v) {
                      if (v != null) onToggleHiddenTab(v);
                    },
                    children: <bool, Widget>{
                      false: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          'Đang hiện (${items.length})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.ink,
                          ),
                        ),
                      ),
                      true: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          'Đang ẩn theo code (${hiddenItems.length})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.violet,
                          ),
                        ),
                      ),
                    },
                  ),
                ),
              ),
            const Divider(height: 0.5, thickness: 0.5, color: AutoTestColors.divider),
            Expanded(
              child: showHiddenTab
                  ? (hiddenItems.isEmpty
                      ? const AutoTestEmptyState(
                          icon: CupertinoIcons.eye_slash,
                          title: 'Không còn mục nào bị ẩn',
                          subtitle:
                              'Mọi Key trong map của màn này đều đang hiển thị.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(10),
                          itemCount: hiddenItems.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (BuildContext context, int i) {
                            final ScreenCatalogEntry e = hiddenItems[i];
                            final bool pinned = pinnedSignatures.contains(
                              'id:${e.id}',
                            );
                            return InkWell(
                              borderRadius: BorderRadius.circular(11),
                              onTap: () => onPickHiddenItem(e),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: pinned
                                      ? AutoTestColors.successSoft
                                      : AutoTestColors.violetSoft
                                          .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: pinned
                                        ? AutoTestColors.success
                                            .withValues(alpha: 0.45)
                                        : AutoTestColors.violet
                                            .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      pinned
                                          ? CupertinoIcons.checkmark_circle_fill
                                          : CupertinoIcons.eye_slash_fill,
                                      size: 17,
                                      color: pinned
                                          ? AutoTestColors.success
                                          : AutoTestColors.violet,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              Flexible(
                                                child: Text(
                                                  e.displayLabel,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: AutoTestColors.ink,
                                                  ),
                                                ),
                                              ),
                                              if (e.scope.isNotEmpty) ...<Widget>[
                                                const SizedBox(width: 6),
                                                AutoTestBadge(
                                                  label: e.scope,
                                                  color: AutoTestColors.violet,
                                                  backgroundColor:
                                                      AutoTestColors.violetSoft,
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Key: ${e.id}',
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
                                    const Text(
                                      'Ghim ẩn',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AutoTestColors.violet,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ))
                  : ListView.separated(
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
