import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Searchable picker for live host-app configurations & permissions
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
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AutoTestColors.success.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            onChanged: (String v) => setState(() => _query = v),
            style: const TextStyle(fontSize: 11.5),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 16),
              hintText: 'Tìm nhanh cấu hình hoặc mã quyền...',
              hintStyle: const TextStyle(
                fontSize: 11,
                color: AutoTestColors.inkMuted,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              filled: true,
              fillColor: AutoTestColors.surfaceSubtle,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AutoTestColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AutoTestColors.border),
              ),
            ),
          ),
          if (cats.length > 2) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              children: cats.map((String c) {
                final bool active = c == _selectedCategory;
                return ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  selected: active,
                  selectedColor: AutoTestColors.successSoft,
                  label: Text(
                    c,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: active
                          ? AutoTestColors.success
                          : AutoTestColors.inkSecondary,
                    ),
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = c),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 6),
          if (filtered.isEmpty)
            const Text(
              'Không tìm thấy cấu hình/quyền khớp từ khóa.',
              style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
            )
          else
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: filtered.map((AppConfigConditionItem item) {
                final bool isOn = item.isBoolean &&
                    item.value.trim().toUpperCase() == 'ON';
                final String badge = item.isBoolean
                    ? (isOn ? '🟢 BẬT' : '⚪ TẮT')
                    : item.value;
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: isOn
                      ? AutoTestColors.successSoft
                      : AutoTestColors.surfaceSubtle,
                  label: Text(
                    '${item.label} ($badge)',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isOn
                          ? AutoTestColors.success
                          : AutoTestColors.inkSecondary,
                    ),
                  ),
                  onPressed: () => widget.onPickClause(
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
