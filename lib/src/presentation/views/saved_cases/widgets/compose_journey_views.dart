part of 'compose_journey_sheet.dart';

class _ComposeCasePicker extends StatelessWidget {
  const _ComposeCasePicker({
    required this.candidates,
    required this.basketCount,
    required this.onQueryChanged,
    required this.onSelectCase,
    required this.onOpenBasket,
  });

  final List<SavedTestCaseModel> candidates;
  final int basketCount;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<SavedTestCaseModel> onSelectCase;
  final VoidCallback onOpenBasket;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: CupertinoSearchTextField(
            placeholder: 'Tìm tên case, mã TC hoặc Mẫu dùng chung...',
            onChanged: onQueryChanged,
          ),
        ),
        Expanded(
          child: candidates.isEmpty
              ? const Center(
                  child: Text(
                    'Không có case hoặc mẫu phù hợp.',
                    style: TextStyle(color: AutoTestColors.inkMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  itemCount: candidates.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, int i) => _CaseRow(
                    c: candidates[i],
                    onTap: () => onSelectCase(candidates[i]),
                  ),
                ),
        ),
        if (basketCount > 0)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenBasket,
                  style: FilledButton.styleFrom(
                    backgroundColor: AutoTestColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(CupertinoIcons.cart_fill, size: 18),
                  label: Text(
                    'Xem giỏ & sắp xếp ($basketCount bước)',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CaseRow extends StatelessWidget {
  const _CaseRow({required this.c, required this.onTap});

  final SavedTestCaseModel c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isTpl = c.groupName == kAutoTestTemplateGroup;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isTpl
                ? AutoTestColors.violet.withValues(alpha: 0.45)
                : AutoTestColors.border,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              isTpl
                  ? CupertinoIcons.square_stack_3d_up_fill
                  : CupertinoIcons.doc_text,
              size: 18,
              color: isTpl ? AutoTestColors.violet : AutoTestColors.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.caseCode} · ${c.steps.length} bước'
                    '${c.groupName.isNotEmpty ? ' · ${c.groupName}' : ''}',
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
            const Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: AutoTestColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// The basket: every collected step, drag to reorder, swipe-free delete.
class _ComposeBasketView extends StatelessWidget {
  const _ComposeBasketView({
    required this.items,
    required this.confirmLabel,
    required this.onReorder,
    required this.onRemove,
    required this.onAddMore,
    required this.onConfirm,
  });

  final List<_BasketItem> items;
  final String confirmLabel;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<int> onRemove;
  final VoidCallback onAddMore;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            items.isEmpty
                ? 'Giỏ đang trống — bấm "+ Thêm từ Case / Mẫu" để lấy bước.'
                : 'Kéo ☰ để đổi thứ tự chạy, bấm × để bỏ bước. Có thể lấy một phần '
                    'của nhiều Case khác nhau.',
            style: const TextStyle(
              fontSize: 12,
              color: AutoTestColors.inkMuted,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            buildDefaultDragHandles: false,
            itemCount: items.length,
            onReorder: onReorder,
            itemBuilder: (_, int i) {
              final _BasketItem it = items[i];
              return Padding(
                key: ValueKey<int>(it.id),
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  decoration: BoxDecoration(
                    color: AutoTestColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AutoTestColors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(
                            CupertinoIcons.line_horizontal_3,
                            size: 18,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${i + 1}. ${it.step.humanAction}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            Text(
                              'từ ${it.source.title} · bước #${it.step.stepIndex}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AutoTestColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onRemove(i),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            CupertinoIcons.xmark_circle_fill,
                            size: 18,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onAddMore,
                  icon: const Icon(CupertinoIcons.add, size: 16),
                  label: const Text('Thêm từ Case / Mẫu'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: items.isEmpty ? null : onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: AutoTestColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      '$confirmLabel (${items.length} bước)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
