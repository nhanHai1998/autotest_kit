part of 'compose_journey_sheet.dart';

/// Tick ANY steps of one case (not just a contiguous range). A range slider is
/// kept as a quick way to tick a block.
class _ComposeStepPicker extends StatelessWidget {
  const _ComposeStepPicker({
    required this.picked,
    required this.ticked,
    required this.onChanged,
    required this.onAdd,
  });

  final SavedTestCaseModel picked;
  final Set<int> ticked;
  final VoidCallback onChanged;
  final VoidCallback onAdd;

  void _setRange(RangeValues v) {
    ticked
      ..clear()
      ..addAll(
        List<int>.generate(
          (v.end - v.start).round() + 1,
          (int i) => v.start.round() - 1 + i,
        ),
      );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final int total = picked.steps.length;
    final List<int> sorted = ticked.toList()..sort();
    final int lo = sorted.isEmpty ? 1 : sorted.first + 1;
    final int hi = sorted.isEmpty ? 1 : sorted.last + 1;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Row(
            children: <Widget>[
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 28),
                onPressed: () {
                  if (ticked.length == total) {
                    ticked.clear();
                  } else {
                    ticked
                      ..clear()
                      ..addAll(List<int>.generate(total, (int i) => i));
                  }
                  onChanged();
                },
                child: Text(
                  ticked.length == total ? 'Bỏ chọn hết' : 'Chọn hết',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              Expanded(
                child: Text(
                  'Đã chọn ${ticked.length}/$total bước',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (total > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: RangeSlider(
              values: RangeValues(lo.toDouble(), hi.toDouble()),
              min: 1,
              max: total.toDouble(),
              divisions: total - 1,
              activeColor: AutoTestColors.primary,
              labels: RangeLabels('#$lo', '#$hi'),
              onChanged: _setRange,
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            itemCount: total,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (_, int i) {
              final RecordedStepModel s = picked.steps[i];
              final bool on = ticked.contains(i);
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  if (!ticked.remove(i)) ticked.add(i);
                  onChanged();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: on ? AutoTestColors.primarySoft : AutoTestColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: on ? AutoTestColors.primary : AutoTestColors.border,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        on
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.circle,
                        size: 19,
                        color:
                            on ? AutoTestColors.primary : AutoTestColors.inkMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${s.stepIndex}. ${s.humanAction}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AutoTestColors.ink,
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
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ticked.isEmpty ? null : onAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: AutoTestColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(CupertinoIcons.cart_badge_plus, size: 18),
                label: Text(
                  'Thêm ${ticked.length} bước vào giỏ',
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
