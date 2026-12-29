import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Searchable iOS picker for live host-app configurations & permissions
/// (`AutoTestKit.appConfigProvider`) so QA can attach `NẾU → THÌ` conditions
/// from any screen without leaving to visit Settings first.
class VisualConditionConfigPicker extends StatefulWidget {
  const VisualConditionConfigPicker({
    super.key,
    required this.items,
    required this.onPickClause,
  });

  final List<AppConfigConditionItem> items;
  final ValueChanged<ConditionClauseDraft> onPickClause;

  @override
  State<VisualConditionConfigPicker> createState() =>
      _VisualConditionConfigPickerState();
}

class _VisualConditionConfigPickerState
    extends State<VisualConditionConfigPicker> {
  String _query = '';
  String _selectedCategory = 'Tất cả';

  List<String> _categories() {
    final Set<String> set = <String>{'Tất cả'};
    for (final AppConfigConditionItem item in widget.items) {
      if (item.category.trim().isNotEmpty) set.add(item.category.trim());
    }
    return set.toList();
  }

  List<AppConfigConditionItem> _filtered() {
    final String q = _query.trim().toLowerCase();
    return widget.items.where((AppConfigConditionItem item) {
      if (_selectedCategory != 'Tất cả' && item.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.label.toLowerCase().contains(q) ||
          item.key.toLowerCase().contains(q);
    }).take(18).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> cats = _categories();
    final List<AppConfigConditionItem> filtered = _filtered();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AutoTestSearchField(
            placeholder: 'Tìm nhanh cấu hình hoặc mã quyền...',
            onChanged: (String v) => setState(() => _query = v),
          ),
          if (cats.length > 2) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: cats.map((String c) {
                return AutoTestChip(
                  label: c,
                  selected: c == _selectedCategory,
                  color: AutoTestColors.success,
                  compact: true,
                  onTap: () => setState(() => _selectedCategory = c),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            const Text(
              'Không tìm thấy cấu hình/quyền khớp từ khóa.',
              style: TextStyle(fontSize: 11.5, color: AutoTestColors.inkMuted),
            )
          else
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: filtered.map((AppConfigConditionItem item) {
                final bool isOn = item.isBoolean &&
                    item.value.trim().toUpperCase() == 'ON';
                final String badge = item.isBoolean
                    ? (isOn ? 'BẬT' : 'TẮT')
                    : item.value;
                return AutoTestChip(
                  label: '${item.label} ($badge)',
                  selected: isOn,
                  color: AutoTestColors.success,
                  compact: true,
                  onTap: () => widget.onPickClause(
                    ConditionClauseDraft(
                      leftExpr: item.key,
                      operator: '==',
                      rightValue: item.value,
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
