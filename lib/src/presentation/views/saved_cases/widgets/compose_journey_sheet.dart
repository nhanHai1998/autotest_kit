import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'compose_journey_views.dart';
part 'compose_journey_step_picker.dart';

/// Steps gathered by [showComposeJourneySheet] plus the case each step came
/// from (parallel lists), so callers can pick a sensible parent case.
class ComposeResult {
  const ComposeResult({required this.steps, required this.sources});

  final List<RecordedStepModel> steps;
  final List<SavedTestCaseModel> sources;

  SavedTestCaseModel? get firstSource =>
      sources.isEmpty ? null : sources.first;
}

/// Journey composer: build ONE journey out of ANY part of ANY case/template.
///
/// 1. Pick a case/template, tick the steps (or drag a range) and add them to
///    the basket - repeat for as many cases as needed (part of A + part of B).
/// 2. Drag the basket steps to reorder them, remove the ones not wanted.
/// 3. Confirm to get the final ordered list.
Future<ComposeResult?> showComposeJourneySheet({
  required BuildContext context,
  required List<SavedTestCaseModel> availableCases,
  List<SavedTestCaseModel> initialCases = const <SavedTestCaseModel>[],
  String excludeCaseId = '',
  String confirmLabel = 'Ghép',
}) {
  return showModalBottomSheet<ComposeResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ComposeJourneySheet(
      availableCases: availableCases,
      initialCases: initialCases,
      excludeCaseId: excludeCaseId,
      confirmLabel: confirmLabel,
    ),
  );
}

/// Backwards compatible entry used by Case Studio: returns just the steps.
Future<List<RecordedStepModel>?> showAppendFromCaseSheet({
  required BuildContext context,
  required List<SavedTestCaseModel> availableCases,
  required String excludeCaseId,
}) async {
  final ComposeResult? r = await showComposeJourneySheet(
    context: context,
    availableCases: availableCases,
    excludeCaseId: excludeCaseId,
    confirmLabel: 'Ghép vào bản nháp',
  );
  return r?.steps;
}

enum _ComposeView { basket, pickCase, pickSteps }

class _BasketItem {
  _BasketItem({required this.id, required this.step, required this.source});

  final int id;
  final RecordedStepModel step;
  final SavedTestCaseModel source;
}

class _ComposeJourneySheet extends StatefulWidget {
  const _ComposeJourneySheet({
    required this.availableCases,
    required this.initialCases,
    required this.excludeCaseId,
    required this.confirmLabel,
  });

  final List<SavedTestCaseModel> availableCases;
  final List<SavedTestCaseModel> initialCases;
  final String excludeCaseId;
  final String confirmLabel;

  @override
  State<_ComposeJourneySheet> createState() => _ComposeJourneySheetState();
}

class _ComposeJourneySheetState extends State<_ComposeJourneySheet> {
  _ComposeView _view = _ComposeView.pickCase;
  final List<_BasketItem> _basket = <_BasketItem>[];
  int _nextId = 1;
  String _query = '';
  SavedTestCaseModel? _picked;
  final Set<int> _ticked = <int>{};

  @override
  void initState() {
    super.initState();
    if (widget.initialCases.isNotEmpty) {
      for (final SavedTestCaseModel c in widget.initialCases) {
        for (final RecordedStepModel s in c.steps) {
          _basket.add(_BasketItem(id: _nextId++, step: s, source: c));
        }
      }
      if (_basket.isNotEmpty) {
        _view = _ComposeView.basket;
      }
    }
  }

  List<SavedTestCaseModel> get _candidates {
    final String q = _query.trim().toLowerCase();
    final List<SavedTestCaseModel> filtered = widget.availableCases
        .where((SavedTestCaseModel c) => c.steps.isNotEmpty)
        .where((SavedTestCaseModel c) {
          if (q.isEmpty) return true;
          return c.title.toLowerCase().contains(q) ||
              c.caseCode.toLowerCase().contains(q) ||
              c.groupName.toLowerCase().contains(q);
        })
        .toList();
    // Templates first, then the case being edited last.
    filtered.sort((SavedTestCaseModel a, SavedTestCaseModel b) {
      final bool aTpl = a.groupName == kAutoTestTemplateGroup;
      final bool bTpl = b.groupName == kAutoTestTemplateGroup;
      if (aTpl != bTpl) return aTpl ? -1 : 1;
      if (a.id == widget.excludeCaseId) return 1;
      if (b.id == widget.excludeCaseId) return -1;
      return a.title.compareTo(b.title);
    });
    return filtered;
  }

  void _openCase(SavedTestCaseModel c) {
    setState(() {
      _picked = c;
      _ticked
        ..clear()
        ..addAll(List<int>.generate(c.steps.length, (int i) => i));
      _view = _ComposeView.pickSteps;
    });
  }

  void _addTickedToBasket() {
    final SavedTestCaseModel? c = _picked;
    if (c == null || _ticked.isEmpty) return;
    final List<int> idx = _ticked.toList()..sort();
    setState(() {
      for (final int i in idx) {
        _basket.add(
          _BasketItem(id: _nextId++, step: c.steps[i], source: c),
        );
      }
      _picked = null;
      _ticked.clear();
      _view = _ComposeView.basket;
    });
  }

  void _reorder(int oldIndex, int newIndex) {
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target == oldIndex) return;
    setState(() {
      final _BasketItem moved = _basket.removeAt(oldIndex);
      _basket.insert(target, moved);
    });
  }

  void _confirm() {
    if (_basket.isEmpty) return;
    Navigator.of(context).pop(
      ComposeResult(
        steps: <RecordedStepModel>[
          for (var i = 0; i < _basket.length; i++)
            _basket[i].step.copyWith(stepIndex: i + 1),
        ],
        sources: <SavedTestCaseModel>[
          for (final _BasketItem b in _basket) b.source,
        ],
      ),
    );
  }

  String get _title => switch (_view) {
        _ComposeView.basket => 'Giỏ ghép (${_basket.length} bước)',
        _ComposeView.pickCase => 'Chọn Case / Mẫu để lấy bước',
        _ComposeView.pickSteps => 'Chọn bước từ "${_picked?.title ?? ''}"',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AutoTestColors.divider,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () {
                    if (_view == _ComposeView.pickSteps) {
                      setState(() => _view = _ComposeView.pickCase);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                  child: Text(
                    _view == _ComposeView.pickSteps ? 'Chọn lại' : 'Đóng',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_view) {
      case _ComposeView.pickCase:
        return _ComposeCasePicker(
          candidates: _candidates,
          basketCount: _basket.length,
          onQueryChanged: (String v) => setState(() => _query = v),
          onSelectCase: _openCase,
          onOpenBasket: () => setState(() => _view = _ComposeView.basket),
        );
      case _ComposeView.pickSteps:
        return _ComposeStepPicker(
          picked: _picked!,
          ticked: _ticked,
          onChanged: () => setState(() {}),
          onAdd: _addTickedToBasket,
        );
      case _ComposeView.basket:
        return _ComposeBasketView(
          items: _basket,
          confirmLabel: widget.confirmLabel,
          onReorder: _reorder,
          onRemove: (int i) => setState(() => _basket.removeAt(i)),
          onAddMore: () => setState(() => _view = _ComposeView.pickCase),
          onConfirm: _confirm,
        );
    }
  }
}
