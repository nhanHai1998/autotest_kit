import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

import 'visual_condition_api_picker.dart';
import 'visual_condition_clause_card.dart';
import 'visual_condition_config_picker.dart';
import 'visual_condition_connector_toggle.dart';
import 'visual_condition_custom_panel.dart';
import 'visual_condition_screen_ui_picker.dart';
import 'visual_condition_source_bar.dart';
import 'visual_condition_variable_picker.dart';

/// No-Code Visual `NẾU → THÌ` Builder for QA testers.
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
  VisualConditionSourceTab _activeTab = VisualConditionSourceTab.none;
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
    if (_isComplex) _showAdvancedRaw = true;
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
    _activeTab = VisualConditionSourceTab.none;
    _commitClauses();
  }

  void _toggleTab(VisualConditionSourceTab tab) {
    setState(() {
      _activeTab = _activeTab == tab ? VisualConditionSourceTab.none : tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<AppConfigConditionItem> liveConfigs =
        AutoTestKit.getCurrentAppConfigs();
    final String sentence = ConditionExpressionBuilder.toVietnameseSentence(
      clauses: _clauses,
      useOr: _useOr,
      rawFallback: widget.controller.text,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_clauses.isEmpty && !_isComplex)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AutoTestColors.primarySoft.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(AutoTestRadii.md),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Chọn tình huống bên dưới để máy biết khi nào cần kiểm tra:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.primaryDark,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'VD: Chỉ kiểm tra dòng "Thuế VAT" khi Cấu hình VAT đang BẬT. Nếu VAT đang TẮT, máy tự bỏ qua êm.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AutoTestColors.inkSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        if (_clauses.length >= 2) ...<Widget>[
          VisualConditionConnectorToggle(
            useOr: _useOr,
            onChanged: (bool nextOr) {
              _useOr = nextOr;
              _commitClauses();
            },
          ),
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
        VisualConditionSourceBar(
          activeTab: _activeTab,
          configCount: liveConfigs.length,
          variableCount: widget.availableVariables.length,
          onToggleTab: _toggleTab,
        ),
        if (_activeTab == VisualConditionSourceTab.config) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionConfigPicker(
            items: liveConfigs,
            onPickClause: _appendClause,
          ),
        ],
        if (_activeTab == VisualConditionSourceTab.screenUi) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionScreenUiPicker(onPickClause: _appendClause),
        ],
        if (_activeTab == VisualConditionSourceTab.custom) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionCustomPanel(onCreateClause: _appendClause),
        ],
        if (_activeTab == VisualConditionSourceTab.variable) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionVariablePicker(
            variables: widget.availableVariables,
            onPickClause: _appendClause,
          ),
        ],
        if (_activeTab == VisualConditionSourceTab.api) ...<Widget>[
          const SizedBox(height: 6),
          VisualConditionApiPicker(
            apiEntries: widget.apiEntries,
            onPickClause: _appendClause,
          ),
        ],
        if (sentence.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AutoTestColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AutoTestRadii.md),
              border: Border.all(
                color: AutoTestColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      size: 14,
                      color: AutoTestColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Đúng điều kiện: $sentence',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Row(
                  children: <Widget>[
                    Icon(
                      CupertinoIcons.forward_end_fill,
                      size: 13,
                      color: AutoTestColors.inkMuted,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Sai điều kiện: Tự bỏ qua bước này, không tính là lỗi.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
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
                const Expanded(
                  child: Text(
                    'Sửa công thức tay (Nâng cao)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.inkMuted,
                    ),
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
}
