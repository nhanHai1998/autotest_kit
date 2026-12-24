import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Outcome of [showSplitCaseDialog]: consecutive parts of the journey.
class SplitCaseResult {
  const SplitCaseResult({required this.parts, required this.titlePrefix});

  final List<List<RecordedStepModel>> parts;
  final String titlePrefix;
}

/// Splits one long journey into several small, reusable cases.
///
/// The tester taps the scissors line between two steps to cut there; "Gợi ý
/// theo màn" cuts automatically whenever the screen (route) changes.
Future<SplitCaseResult?> showSplitCaseDialog({
  required BuildContext context,
  required String sourceTitle,
  required List<RecordedStepModel> steps,
}) {
  return showDialog<SplitCaseResult>(
    context: context,
    builder: (_) => _SplitCaseDialog(sourceTitle: sourceTitle, steps: steps),
  );
}

class _SplitCaseDialog extends StatefulWidget {
  const _SplitCaseDialog({required this.sourceTitle, required this.steps});

  final String sourceTitle;
  final List<RecordedStepModel> steps;

  @override
  State<_SplitCaseDialog> createState() => _SplitCaseDialogState();
}

class _SplitCaseDialogState extends State<_SplitCaseDialog> {
  /// A cut after the step at this (0-based) index.
  final Set<int> _cuts = <int>{};
  late final TextEditingController _prefix =
      TextEditingController(text: widget.sourceTitle);

  @override
  void dispose() {
    _prefix.dispose();
    super.dispose();
  }

  void _suggestByScreen() {
    setState(() {
      _cuts.clear();
      for (var i = 0; i < widget.steps.length - 1; i++) {
        final String a = widget.steps[i].route;
        final String b = widget.steps[i + 1].route;
        if (a.isNotEmpty && b.isNotEmpty && a != b) _cuts.add(i);
      }
    });
  }

  List<List<RecordedStepModel>> _parts() {
    final List<List<RecordedStepModel>> out = <List<RecordedStepModel>>[];
    var current = <RecordedStepModel>[];
    for (var i = 0; i < widget.steps.length; i++) {
      current.add(widget.steps[i]);
      if (_cuts.contains(i) || i == widget.steps.length - 1) {
        out.add(current);
        current = <RecordedStepModel>[];
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final List<List<RecordedStepModel>> parts = _parts();
    return AlertDialog(
      backgroundColor: AutoTestColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Tách thành nhiều case nhỏ',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 460,
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Chạm vào đường ✂ giữa hai bước để cắt. Mỗi đoạn thành một case riêng.',
              style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: _prefix,
              placeholder: 'Tên chung của các case',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: <Widget>[
                ActionChip(
                  label: const Text('Gợi ý theo màn', style: TextStyle(fontSize: 12)),
                  onPressed: _suggestByScreen,
                ),
                ActionChip(
                  label: const Text('Bỏ hết điểm cắt', style: TextStyle(fontSize: 12)),
                  onPressed: () => setState(_cuts.clear),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.builder(
                itemCount: widget.steps.length,
                itemBuilder: (_, int i) {
                  final RecordedStepModel s = widget.steps[i];
                  final bool last = i == widget.steps.length - 1;
                  final bool cut = _cuts.contains(i);
                  return Column(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 26,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AutoTestColors.inkMuted,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                s.humanAction,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!last)
                        InkWell(
                          onTap: () => setState(() {
                            if (!_cuts.remove(i)) _cuts.add(i);
                          }),
                          child: Container(
                            height: 24,
                            alignment: Alignment.center,
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Divider(
                                    thickness: cut ? 2 : 0.6,
                                    color: cut
                                        ? AutoTestColors.primary
                                        : AutoTestColors.divider,
                                  ),
                                ),
                                Icon(
                                  cut
                                      ? CupertinoIcons.scissors_alt
                                      : CupertinoIcons.scissors,
                                  size: 14,
                                  color: cut
                                      ? AutoTestColors.primary
                                      : AutoTestColors.inkMuted,
                                ),
                                Expanded(
                                  child: Divider(
                                    thickness: cut ? 2 : 0.6,
                                    color: cut
                                        ? AutoTestColors.primary
                                        : AutoTestColors.divider,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: parts.length < 2
              ? null
              : () => Navigator.of(context).pop(
                    SplitCaseResult(
                      parts: parts,
                      titlePrefix: _prefix.text.trim().isEmpty
                          ? widget.sourceTitle
                          : _prefix.text.trim(),
                    ),
                  ),
          child: Text(parts.length < 2 ? 'Chọn điểm cắt' : 'Tạo ${parts.length} case'),
        ),
      ],
    );
  }
}
