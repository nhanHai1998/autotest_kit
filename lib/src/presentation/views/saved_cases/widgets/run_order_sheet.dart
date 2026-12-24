import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Lets the tester choose the ORDER in which several journeys run (e.g. login
/// first, then create product, then sell) before the batch starts.
/// Returns the cases in the chosen order, or `null` if cancelled.
Future<List<SavedTestCaseModel>?> showRunOrderSheet({
  required BuildContext context,
  required List<SavedTestCaseModel> cases,
}) {
  return showModalBottomSheet<List<SavedTestCaseModel>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _RunOrderSheet(cases: cases),
  );
}

class _RunOrderSheet extends StatefulWidget {
  const _RunOrderSheet({required this.cases});

  final List<SavedTestCaseModel> cases;

  @override
  State<_RunOrderSheet> createState() => _RunOrderSheetState();
}

class _RunOrderSheetState extends State<_RunOrderSheet> {
  late final List<SavedTestCaseModel> _order =
      List<SavedTestCaseModel>.of(widget.cases);

  void _reorder(int oldIndex, int newIndex) {
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target == oldIndex) return;
    setState(() {
      final SavedTestCaseModel moved = _order.removeAt(oldIndex);
      _order.insert(target, moved);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      decoration: const BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 12),
          const Text(
            'Thứ tự chạy các hành trình',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'Kéo ☰ để đổi thứ tự. Hành trình ở trên chạy trước.',
              style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              buildDefaultDragHandles: false,
              itemCount: _order.length,
              onReorder: _reorder,
              itemBuilder: (_, int i) {
                final SavedTestCaseModel c = _order[i];
                return Padding(
                  key: ValueKey<String>(c.id),
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: AutoTestColors.primary,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${c.caseCode} · ${c.steps.length} bước',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AutoTestColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(
                              CupertinoIcons.line_horizontal_3,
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
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Huỷ'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () =>
                          Navigator.of(context).pop(List<SavedTestCaseModel>.of(_order)),
                      style: FilledButton.styleFrom(
                        backgroundColor: AutoTestColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(CupertinoIcons.play_fill, size: 16),
                      label: Text(
                        'Chạy ${_order.length} hành trình theo thứ tự',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
