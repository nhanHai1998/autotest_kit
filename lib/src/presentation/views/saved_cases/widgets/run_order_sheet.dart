import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Lets the tester choose the ORDER in which several journeys run or merge
/// (e.g. login first, then create product, then sell).
Future<List<SavedTestCaseModel>?> showRunOrderSheet({
  required BuildContext context,
  required List<SavedTestCaseModel> cases,
  String title = 'Thứ tự chạy các hành trình',
  String subtitle = 'Kéo ☰ để đổi thứ tự · Hành trình ở trên chạy trước',
  String? confirmLabel,
  IconData confirmIcon = CupertinoIcons.play_fill,
}) {
  return showAutoTestSheet<List<SavedTestCaseModel>>(
    context: context,
    builder: (_) => _RunOrderSheet(
      cases: cases,
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      confirmIcon: confirmIcon,
    ),
  );
}

class _RunOrderSheet extends StatefulWidget {
  const _RunOrderSheet({
    required this.cases,
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
    required this.confirmIcon,
  });

  final List<SavedTestCaseModel> cases;
  final String title;
  final String subtitle;
  final String? confirmLabel;
  final IconData confirmIcon;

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

  int get _totalSteps => _order.fold<int>(
        0,
        (int sum, SavedTestCaseModel c) => sum + c.steps.length,
      );

  @override
  Widget build(BuildContext context) {
    final String buttonText = widget.confirmLabel != null
        ? '${widget.confirmLabel} (${_order.length} case · $_totalSteps bước)'
        : 'Chạy ${_order.length} hành trình theo thứ tự';

    return AutoTestSheetContainer(
      title: widget.title,
      subtitle: widget.subtitle,
      leadingIcon: CupertinoIcons.list_number,
      leadingColor: AutoTestColors.primary,
      maxHeightFactor: 0.8,
      footer: Row(
        children: <Widget>[
          AutoTestButton(
            label: 'Huỷ',
            variant: AutoTestButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AutoTestButton(
              label: buttonText,
              icon: widget.confirmIcon,
              variant: AutoTestButtonVariant.primary,
              expanded: true,
              onPressed: _order.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(
                        List<SavedTestCaseModel>.of(_order),
                      ),
            ),
          ),
        ],
      ),
      child: ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        buildDefaultDragHandles: false,
        itemCount: _order.length,
        onReorder: _reorder,
        itemBuilder: (_, int i) {
          final SavedTestCaseModel c = _order[i];
          return Padding(
            key: ValueKey<String>(c.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              decoration: BoxDecoration(
                color: AutoTestColors.surface,
                borderRadius: BorderRadius.circular(AutoTestRadii.md),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: AutoTestColors.primary,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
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
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          '${c.caseCode} · ${c.steps.length} bước',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_order.length > 1)
                    AutoTestIconButton(
                      icon: CupertinoIcons.xmark,
                      size: 26,
                      iconSize: 13,
                      color: AutoTestColors.inkMuted,
                      backgroundColor: Colors.transparent,
                      tooltip: 'Bỏ khỏi danh sách',
                      onPressed: () => setState(() => _order.removeAt(i)),
                    ),
                  ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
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
    );
  }
}
