import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Picker inside `VisualConditionBuilder` showing BOTH live visible UI elements
/// AND currently hidden elements from `AutoTestKit.screenCatalog` (code diff),
/// so QA can build `ui(<key>) == VISIBLE` or `ui(<key>) == HIDDEN` in 1 tap.
class VisualConditionScreenUiPicker extends StatefulWidget {
  const VisualConditionScreenUiPicker({
    super.key,
    required this.onPickClause,
    this.preCapturedItems = const <VisualKeyItem>[],
  });

  final ValueChanged<ConditionClauseDraft> onPickClause;
  final List<VisualKeyItem> preCapturedItems;

  @override
  State<VisualConditionScreenUiPicker> createState() =>
      _VisualConditionScreenUiPickerState();
}

class _VisualConditionScreenUiPickerState
    extends State<VisualConditionScreenUiPicker> {
  bool _showHiddenTab = false;
  String _query = '';
  late final List<VisualKeyItem> _visibleItems;
  late final List<ScreenCatalogEntry> _hiddenItems;
  late final String _route;

  @override
  void initState() {
    super.initState();
    _route = AutoTestKit.recorder.currentRoute.trim();
    final List<VisualKeyItem> raw = widget.preCapturedItems.isNotEmpty
        ? widget.preCapturedItems
        : SemanticsHitTester.captureVisualKeyItems(includeChildTexts: false);
    _visibleItems =
        raw.where((VisualKeyItem it) => it.identifier.isNotEmpty).toList();
    final Set<String> visibleIds = _visibleItems
        .map((VisualKeyItem it) => it.identifier)
        .toSet();
    _hiddenItems = AutoTestKit.screenCatalog.hiddenEntriesForRoute(
      route: _route,
      visibleIds: visibleIds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String q = _query.trim().toLowerCase();
    final List<VisualKeyItem> filteredVisible = q.isEmpty
        ? _visibleItems
        : _visibleItems
            .where(
              (VisualKeyItem it) =>
                  it.identifier.toLowerCase().contains(q) ||
                  it.label.toLowerCase().contains(q),
            )
            .toList();
    final List<ScreenCatalogEntry> filteredHidden = q.isEmpty
        ? _hiddenItems
        : _hiddenItems
            .where(
              (ScreenCatalogEntry e) =>
                  e.id.toLowerCase().contains(q) ||
                  e.label.toLowerCase().contains(q),
            )
            .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<bool>(
              groupValue: _showHiddenTab,
              backgroundColor: AutoTestColors.fillQuaternary,
              thumbColor: AutoTestColors.surface,
              onValueChanged: (bool? v) {
                if (v != null) setState(() => _showHiddenTab = v);
              },
              children: <bool, Widget>{
                false: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    'Đang thấy (${_visibleItems.length})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.ink,
                    ),
                  ),
                ),
                true: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    'Đang bị ẩn (${_hiddenItems.length})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.violet,
                    ),
                  ),
                ),
              },
            ),
          ),
          const SizedBox(height: 8),
          CupertinoSearchTextField(
            placeholder: 'Tìm theo tên nút hoặc Key...',
            onChanged: (String v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: _showHiddenTab
                ? (filteredHidden.isEmpty
                    ? Text(
                        _hiddenItems.isEmpty
                            ? 'Màn "$_route" hiện đủ hết Key theo code (không có nút nào bị ẩn).'
                            : 'Không tìm thấy phần tử ẩn nào khớp "$_query".',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkMuted,
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filteredHidden.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 5),
                        itemBuilder: (_, int i) {
                          final ScreenCatalogEntry e = filteredHidden[i];
                          return _UiConditionRow(
                            title: e.displayLabel,
                            keyId: e.id,
                            badgeLabel: 'Đang ẩn',
                            badgeColor: AutoTestColors.violet,
                            onTap: () => widget.onPickClause(
                              ConditionClauseDraft(
                                leftExpr: 'ui(${e.id})',
                                operator: '==',
                                rightValue: 'HIDDEN',
                              ),
                            ),
                          );
                        },
                      ))
                : (filteredVisible.isEmpty
                    ? const Text(
                        'Chưa thấy phần tử nào có Key đang hiện trên màn này.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkMuted,
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filteredVisible.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 5),
                        itemBuilder: (_, int i) {
                          final VisualKeyItem it = filteredVisible[i];
                          return _UiConditionRow(
                            title: it.label.isNotEmpty
                                ? it.label
                                : it.identifier,
                            keyId: it.identifier,
                            badgeLabel: 'Đang hiện',
                            badgeColor: AutoTestColors.success,
                            onTap: () => widget.onPickClause(
                              ConditionClauseDraft(
                                leftExpr: 'ui(${it.identifier})',
                                operator: '==',
                                rightValue: 'VISIBLE',
                              ),
                            ),
                          );
                        },
                      )),
          ),
        ],
      ),
    );
  }
}

class _UiConditionRow extends StatelessWidget {
  const _UiConditionRow({
    required this.title,
    required this.keyId,
    required this.badgeLabel,
    required this.badgeColor,
    required this.onTap,
  });

  final String title;
  final String keyId;
  final String badgeLabel;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AutoTestColors.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.ink,
                      ),
                    ),
                    Text(
                      keyId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontFamily: 'monospace',
                        color: AutoTestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
