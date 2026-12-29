import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Outcome of [showSplitCaseDialog]: consecutive parts of the journey.
class SplitCaseResult {
  const SplitCaseResult({required this.parts, required this.titlePrefix});

  final List<List<RecordedStepModel>> parts;
  final String titlePrefix;
}

/// Splits one long journey into several small, reusable cases.
Future<SplitCaseResult?> showSplitCaseDialog({
  required BuildContext context,
  required String sourceTitle,
  required List<RecordedStepModel> steps,
}) {
  return showAutoTestDialog<SplitCaseResult>(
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
    return AutoTestDialog(
      title: 'Tách thành nhiều case nhỏ',
      subtitle: 'Chạm đường kéo giữa 2 bước để cắt thành case riêng',
      icon: CupertinoIcons.scissors,
      iconColor: AutoTestColors.violet,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _prefix,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Tên chung của các case',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              AutoTestChip(
                label: 'Gợi ý theo màn',
                icon: CupertinoIcons.sparkles,
                selected: false,
                compact: true,
                onTap: _suggestByScreen,
              ),
              AutoTestChip(
                label: 'Bỏ hết điểm cắt',
                icon: CupertinoIcons.clear,
                selected: false,
                compact: true,
                onTap: () => setState(_cuts.clear),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * 0.42).clamp(180, 360),
            child: ListView.builder(
              itemCount: widget.steps.length,
              itemBuilder: (_, int i) {
                final RecordedStepModel s = widget.steps[i];
                final bool last = i == widget.steps.length - 1;
                final bool cut = _cuts.contains(i);
                return Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 26,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AutoTestColors.inkMuted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              s.humanAction,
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
                    if (!last)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 24),
                        onPressed: () => setState(() {
                          if (!_cuts.remove(i)) _cuts.add(i);
                        }),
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
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                cut
                                    ? CupertinoIcons.scissors_alt
                                    : CupertinoIcons.scissors,
                                size: 14,
                                color: cut
                                    ? AutoTestColors.primary
                                    : AutoTestColors.inkMuted,
                              ),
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
                  ],
                );
              },
            ),
          ),
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AutoTestButton(
          label:
              parts.length < 2 ? 'Chọn điểm cắt' : 'Tạo ${parts.length} case',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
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
        ),
      ],
    );
  }
}
