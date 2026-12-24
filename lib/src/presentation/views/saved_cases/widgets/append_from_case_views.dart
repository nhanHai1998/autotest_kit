part of 'append_from_case_sheet.dart';

class _AppendCasePickerView extends StatelessWidget {
  const _AppendCasePickerView({
    required this.candidates,
    required this.onQueryChanged,
    required this.onSelectCase,
  });

  final List<SavedTestCaseModel> candidates;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<SavedTestCaseModel> onSelectCase;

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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: candidates.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, int i) {
                    final SavedTestCaseModel c = candidates[i];
                    final bool isTpl = c.groupName == kAutoTestTemplateGroup;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelectCase(c),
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
                              color: isTpl
                                  ? AutoTestColors.violet
                                  : AutoTestColors.primary,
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
                                    '${c.caseCode} · ${c.steps.length} bước${c.groupName.isNotEmpty ? ' · ${c.groupName}' : ''}',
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
                  },
                ),
        ),
      ],
    );
  }
}

class _AppendStepSliceView extends StatelessWidget {
  const _AppendStepSliceView({
    required this.picked,
    required this.fromIdx,
    required this.toIdx,
    required this.onSelectAll,
    required this.onRangeChanged,
    required this.onConfirm,
  });

  final SavedTestCaseModel picked;
  final int fromIdx;
  final int toIdx;
  final VoidCallback onSelectAll;
  final ValueChanged<RangeValues> onRangeChanged;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final int sliceCount = (toIdx - fromIdx + 1).clamp(0, picked.steps.length);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AutoTestColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AutoTestColors.border),
            ),
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Từ bước #$fromIdx → #$toIdx ($sliceCount bước)',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.ink,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 26),
                      onPressed: onSelectAll,
                      child: const Text(
                        'Lấy hết',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                if (picked.steps.length > 1)
                  RangeSlider(
                    values: RangeValues(fromIdx.toDouble(), toIdx.toDouble()),
                    min: 1,
                    max: picked.steps.length.toDouble(),
                    divisions: picked.steps.length - 1,
                    activeColor: AutoTestColors.primary,
                    labels: RangeLabels('#$fromIdx', '#$toIdx'),
                    onChanged: onRangeChanged,
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            itemCount: sliceCount,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (_, int i) {
              final RecordedStepModel s = picked.steps[fromIdx - 1 + i];
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AutoTestColors.border),
                ),
                child: Text(
                  '${s.stepIndex}. ${s.humanAction}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AutoTestColors.ink,
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onConfirm,
                style: FilledButton.styleFrom(
                  backgroundColor: AutoTestColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(CupertinoIcons.add_circled, size: 18),
                label: Text(
                  'Ghép $sliceCount bước vào bản nháp',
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
