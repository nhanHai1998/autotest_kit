import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

import 'visual_condition_api_picker.dart';
import 'visual_condition_clause_card.dart';
import 'visual_condition_config_picker.dart';
import 'visual_condition_custom_panel.dart';

/// No-Code Visual `NẾU → THÌ` Builder for QA testers:
/// - Displays each condition as a plain-Vietnamese card (no `&&`/`==`/`api(...)`
///   typing required).
/// - Appends new conditions from remembered UI variables or recent API calls
///   (both Response `api(...)` / `data[*]` and Request `apiReq(...)`).
/// - Shows a natural Vietnamese sentence preview and keeps a collapsible
///   "Sửa công thức tay (Nâng cao)" fallback for power users.
class VisualConditionBuilder extends StatefulWidget {
  const VisualConditionBuilder({
    super.key,
    required this.controller,
    required this.availableVariables,
    required this.apiEntries,
    required this.onChanged,
  });

  final TextEditingController controller;
  final Map<String, String> availableVariables;
  final List<RecordedApiEntryModel> apiEntries;
  final VoidCallback onChanged;

  @override
  State<VisualConditionBuilder> createState() => _VisualConditionBuilderState();
}

class _VisualConditionBuilderState extends State<VisualConditionBuilder> {
  List<ConditionClauseDraft> _clauses = <ConditionClauseDraft>[];
  bool _useOr = false;
  bool _isComplex = false;
  bool _showConfigPicker = false;
  bool _showCustomPanel = false;
  bool _showVarPicker = false;
  bool _showApiPicker = false;
  bool _showAdvancedRaw = false;
  bool _internalUpdate = false;

  @override
  void initState() {
    super.initState();
    _syncFromController();
    widget.controller.addListener(_onExternalControllerChange);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onExternalControllerChange);
    super.dispose();
  }

  void _onExternalControllerChange() {
    if (_internalUpdate || !mounted) return;
    _syncFromController();
    setState(() {});
  }

  void _syncFromController() {
    final ({
      List<ConditionClauseDraft> clauses,
      bool useOr,
      bool isComplex,
    }) parsed = ConditionExpressionBuilder.parse(widget.controller.text);
    _clauses = List<ConditionClauseDraft>.from(parsed.clauses);
    _useOr = parsed.useOr;
    _isComplex = parsed.isComplex;
    if (_isComplex) {
      _showAdvancedRaw = true;
    }
  }

  void _commitClauses() {
    final String expr = ConditionExpressionBuilder.serialize(
      clauses: _clauses,
      useOr: _useOr,
    );
    _isComplex = false;
    _internalUpdate = true;
    widget.controller.text = expr;
    _internalUpdate = false;
    setState(() {});
    widget.onChanged();
  }

  void _appendClause(ConditionClauseDraft draft) {
    _clauses.add(draft);
    _showConfigPicker = false;
    _showCustomPanel = false;
    _showVarPicker = false;
    _showApiPicker = false;
    _commitClauses();
  }

  @override
  Widget build(BuildContext context) {
    final String sentence = ConditionExpressionBuilder.toVietnameseSentence(
      clauses: _clauses,
      useOr: _useOr,
      rawFallback: widget.controller.text,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_clauses.isEmpty && !_isComplex)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Chọn 1 hoặc nhiều điều kiện bên dưới — không cần gõ cú pháp:',
              style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
            ),
          ),
        if (_clauses.length >= 2) ...<Widget>[
          _buildConnectorToggle(),
          const SizedBox(height: 6),
        ],
        for (var i = 0; i < _clauses.length; i++) ...<Widget>[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Center(
                child: Text(
                  _useOr ? '— HOẶC —' : '— VÀ —',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AutoTestColors.primary,
                  ),
                ),
              ),
            ),
          VisualConditionClauseCard(
            index: i,
            clause: _clauses[i],
            onChanged: (ConditionClauseDraft updated) {
              _clauses[i] = updated;
              _commitClauses();
            },
            onRemove: () {
              _clauses.removeAt(i);
              _commitClauses();
            },
          ),
        ],
        const SizedBox(height: 8),
        _buildAddButtons(),
        if (_showConfigPicker) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionConfigPicker(
            items: AutoTestKit.getCurrentAppConfigs(),
            onPickClause: _appendClause,
          ),
        ],
        if (_showCustomPanel) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionCustomPanel(onCreateClause: _appendClause),
        ],
        if (_showVarPicker) ...<Widget>[
          const SizedBox(height: 6),
          _buildVariablePicker(),
        ],
        if (_showApiPicker) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionApiPicker(
            apiEntries: widget.apiEntries,
            onPickClause: _appendClause,
          ),
        ],
        if (sentence.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AutoTestColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AutoTestColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              '📖 $sentence',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.ink,
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => setState(() => _showAdvancedRaw = !_showAdvancedRaw),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: <Widget>[
                Icon(
                  _showAdvancedRaw
                      ? Icons.expand_less_rounded
                      : Icons.tune_rounded,
                  size: 14,
                  color: AutoTestColors.inkMuted,
                ),
                const SizedBox(width: 4),
                const Text(
                  'Sửa công thức tay (Nâng cao)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showAdvancedRaw) ...<Widget>[
          const SizedBox(height: 4),
          TextField(
            controller: widget.controller,
            onChanged: (_) {
              _syncFromController();
              setState(() {});
              widget.onChanged();
            },
            style: const TextStyle(fontSize: 12),
            decoration: autoTestInputDecoration(
              label: 'Công thức điều kiện gốc (hỗ trợ &&, ||, (...))',
              hint: 'VD: cfg_vat == ON && api(/order).data[*].status == 1',
              prefixIcon: Icons.code_rounded,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildConnectorToggle() {
    return Row(
      children: <Widget>[
        Expanded(
          child: ChoiceChip(
            visualDensity: VisualDensity.compact,
            selected: !_useOr,
            selectedColor: AutoTestColors.primarySoft,
            label: Text(
              'VÀ (đúng tất cả)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: !_useOr
                    ? AutoTestColors.primary
                    : AutoTestColors.inkSecondary,
              ),
            ),
            onSelected: (_) {
              _useOr = false;
              _commitClauses();
            },
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: ChoiceChip(
            visualDensity: VisualDensity.compact,
            selected: _useOr,
            selectedColor: AutoTestColors.violetSoft,
            label: Text(
              'HOẶC (đúng 1 cái)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: _useOr
                    ? AutoTestColors.violet
                    : AutoTestColors.inkSecondary,
              ),
            ),
            onSelected: (_) {
              _useOr = true;
              _commitClauses();
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAddButtons() {
    final List<AppConfigConditionItem> liveConfigs =
        AutoTestKit.getCurrentAppConfigs();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        if (liveConfigs.isNotEmpty)
          ActionChip(
            visualDensity: VisualDensity.compact,
            backgroundColor: _showConfigPicker
                ? AutoTestColors.successSoft
                : AutoTestColors.surface,
            avatar: const Icon(
              Icons.settings_suggest_rounded,
              size: 15,
              color: AutoTestColors.success,
            ),
            label: Text(
              '⚙ Cấu hình & Quyền (${liveConfigs.length})',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.success,
              ),
            ),
            onPressed: () => setState(() {
              _showConfigPicker = !_showConfigPicker;
              if (_showConfigPicker) {
                _showCustomPanel = false;
                _showVarPicker = false;
                _showApiPicker = false;
              }
            }),
          ),
        ActionChip(
          visualDensity: VisualDensity.compact,
          backgroundColor: _showCustomPanel
              ? AutoTestColors.warningSoft
              : AutoTestColors.surface,
          avatar: const Icon(
            Icons.edit_note_rounded,
            size: 15,
            color: AutoTestColors.warning,
          ),
          label: const Text(
            '✏ Tự tạo mới',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.warning,
            ),
          ),
          onPressed: () => setState(() {
            _showCustomPanel = !_showCustomPanel;
            if (_showCustomPanel) {
              _showConfigPicker = false;
              _showVarPicker = false;
              _showApiPicker = false;
            }
          }),
        ),
        ActionChip(
          visualDensity: VisualDensity.compact,
          backgroundColor: _showVarPicker
              ? AutoTestColors.primarySoft
              : AutoTestColors.surface,
          avatar: const Icon(
            Icons.bookmark_add_outlined,
            size: 14,
            color: AutoTestColors.primary,
          ),
          label: Text(
            '+ Biến đã nhớ (${widget.availableVariables.length})',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.primary,
            ),
          ),
          onPressed: () => setState(() {
            _showVarPicker = !_showVarPicker;
            if (_showVarPicker) {
              _showConfigPicker = false;
              _showCustomPanel = false;
              _showApiPicker = false;
            }
          }),
        ),
        ActionChip(
          visualDensity: VisualDensity.compact,
          backgroundColor: _showApiPicker
              ? AutoTestColors.violetSoft
              : AutoTestColors.surface,
          avatar: const Icon(
            Icons.http_rounded,
            size: 15,
            color: AutoTestColors.violet,
          ),
          label: const Text(
            '+ API vừa gọi',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.violet,
            ),
          ),
          onPressed: () => setState(() {
            _showApiPicker = !_showApiPicker;
            if (_showApiPicker) {
              _showConfigPicker = false;
              _showCustomPanel = false;
              _showVarPicker = false;
            }
          }),
        ),
      ],
    );
  }

  Widget _buildVariablePicker() {
    if (widget.availableVariables.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: const Text(
          'Chưa có biến nào. Ở màn Cấu hình/Phân quyền, hãy bấm 🛡 Kiểm tra → chạm công tắc → chọn "Nhớ trạng thái (ON/OFF)" trước nhé!',
          style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AutoTestColors.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        children: widget.availableVariables.entries.map(
          (MapEntry<String, String> e) {
            final bool isOn = e.value.toUpperCase() == 'ON';
            final bool isOff = e.value.toUpperCase() == 'OFF';
            final String label = isOn
                ? '${e.key}: 🟢 Đang BẬT'
                : (isOff ? '${e.key}: ⚪ Đang TẮT' : '${e.key} = ${e.value}');
            return ActionChip(
              visualDensity: VisualDensity.compact,
              backgroundColor: AutoTestColors.primarySoft,
              label: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.primary,
                ),
              ),
              onPressed: () => _appendClause(
                ConditionClauseDraft(
                  leftExpr: e.key,
                  operator: '==',
                  rightValue: e.value,
                ),
              ),
            );
          },
        ).toList(),
      ),
    );
  }
}
