import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

import 'visual_condition_api_picker.dart';
import 'visual_condition_clause_card.dart';
import 'visual_condition_config_picker.dart';
import 'visual_condition_connector_toggle.dart';
import 'visual_condition_custom_panel.dart';
import 'visual_condition_screen_ui_picker.dart';
import 'visual_condition_source_bar.dart';
import 'visual_condition_variable_picker.dart';

/// Zero-learning-curve iOS 18+ `NẾU → THÌ` Condition Builder.
///
/// Hides all technical jargon (variables, raw API paths, boolean formulas)
/// behind a single large **`+ Thêm điều kiện`** iOS selector so anyone with
/// zero coding background can build conditions in 2 taps.
class VisualConditionBuilder extends StatefulWidget {
  const VisualConditionBuilder({
    super.key,
    required this.controller,
    required this.availableVariables,
    required this.apiEntries,
    required this.onChanged,
    this.preCapturedScreenItems = const <VisualKeyItem>[],
  });

  final TextEditingController controller;
  final Map<String, String> availableVariables;
  final List<RecordedApiEntryModel> apiEntries;
  final VoidCallback onChanged;
  final List<VisualKeyItem> preCapturedScreenItems;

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

  String _activeTabTitle(VisualConditionSourceTab tab) => switch (tab) {
        VisualConditionSourceTab.config => 'Theo cài đặt cửa hàng',
        VisualConditionSourceTab.screenUi => 'Theo nút / chữ trên màn hình',
        VisualConditionSourceTab.custom => 'Tự tạo điều kiện mới',
        VisualConditionSourceTab.variable => 'Theo biến đã nhớ',
        VisualConditionSourceTab.api => 'Theo dữ liệu API vừa gọi',
        VisualConditionSourceTab.none => '',
      };

  void _openConditionTypePicker(int configCount) {
    showAutoTestSheet<void>(
      context: context,
      builder: (BuildContext ctx) => AutoTestSheetContainer(
        title: 'Chọn kiểu điều kiện',
        subtitle: 'Chạm vào tình huống bạn muốn máy tự kiểm tra',
        leadingIcon: CupertinoIcons.sparkles,
        leadingColor: AutoTestColors.violet,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Primary plain-Vietnamese choices for every tester
              Container(
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(AutoTestRadii.lg),
                  border: Border.all(color: AutoTestColors.border, width: 0.6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (configCount > 0) ...<Widget>[
                      _ConditionChoiceTile(
                        icon: CupertinoIcons.slider_horizontal_3,
                        color: AutoTestColors.success,
                        title: 'Theo cài đặt cửa hàng ($configCount)',
                        subtitle:
                            'VD: Chỉ kiểm tra khi bật thuế VAT, hóa đơn 1 thuế...',
                        onTap: () {
                          Navigator.of(ctx).pop();
                          setState(
                            () => _activeTab = VisualConditionSourceTab.config,
                          );
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 64),
                        child: Divider(
                          height: 0.6,
                          thickness: 0.6,
                          color: AutoTestColors.border,
                        ),
                      ),
                    ],
                    _ConditionChoiceTile(
                      icon: CupertinoIcons.eye_fill,
                      color: AutoTestColors.teal,
                      title: 'Theo chữ / nút đang hiện trên màn hình',
                      subtitle:
                          'VD: Nếu thấy nút "Thanh toán" hoặc dòng "Giảm giá"...',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(
                          () => _activeTab = VisualConditionSourceTab.screenUi,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Secondary / Advanced choices tucked neatly below
              Container(
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(AutoTestRadii.lg),
                  border: Border.all(color: AutoTestColors.border, width: 0.6),
                ),
                child: _ConditionChoiceTile(
                  icon: CupertinoIcons.wand_stars,
                  color: AutoTestColors.inkSecondary,
                  title: 'Tùy chọn nâng cao',
                  subtitle: 'API vừa gọi, Biến đã nhớ, Tự tạo hoặc Công thức tay',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openAdvancedPicker();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAdvancedPicker() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: const Text('Tùy chọn điều kiện nâng cao'),
        message: const Text('Dành cho QA muốn kiểm tra sâu API hoặc biến'),
        actions: <Widget>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() => _activeTab = VisualConditionSourceTab.api);
            },
            child: const Text('Theo dữ liệu API vừa gọi'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() => _activeTab = VisualConditionSourceTab.variable);
            },
            child: Text('Theo biến đã nhớ (${widget.availableVariables.length})'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() => _activeTab = VisualConditionSourceTab.custom);
            },
            child: const Text('Tự tạo điều kiện mới'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _activeTab = VisualConditionSourceTab.none;
                _showAdvancedRaw = !_showAdvancedRaw;
              });
            },
            child: Text(
              _showAdvancedRaw
                  ? 'Ẩn ô gõ công thức tay'
                  : 'Gõ công thức tay (Nâng cao)',
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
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
        if (_clauses.isEmpty &&
            !_isComplex &&
            _activeTab == VisualConditionSourceTab.none)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AutoTestColors.primarySoft.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(AutoTestRadii.lg),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Khi nào cần dùng màn này?',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.primaryDark,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Khi một nút hoặc dòng chữ chỉ xuất hiện ở vài cửa hàng (VD: cửa hàng bật VAT). Nếu điều kiện sai, máy sẽ tự bỏ qua êm, không báo lỗi oan.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AutoTestColors.inkSecondary,
                    height: 1.4,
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
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < _clauses.length; i++) ...<Widget>[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Center(
                child: Text(
                  _useOr ? '— HOẶC —' : '— VÀ —',
                  style: const TextStyle(
                    fontSize: 11,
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
        const SizedBox(height: 10),
        if (_activeTab == VisualConditionSourceTab.none)
          AutoTestButton(
            label: _clauses.isEmpty
                ? 'Thêm điều kiện'
                : 'Thêm điều kiện khác',
            icon: CupertinoIcons.plus_circle_fill,
            color: AutoTestColors.violet,
            variant: AutoTestButtonVariant.tonal,
            size: AutoTestButtonSize.large,
            pill: true,
            expanded: true,
            onPressed: () => _openConditionTypePicker(liveConfigs.length),
          )
        else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _activeTabTitle(_activeTab),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              AutoTestButton(
                label: 'Đổi kiểu',
                variant: AutoTestButtonVariant.plain,
                size: AutoTestButtonSize.compact,
                onPressed: () => _openConditionTypePicker(liveConfigs.length),
              ),
              AutoTestButton(
                label: 'Đóng',
                variant: AutoTestButtonVariant.secondary,
                size: AutoTestButtonSize.compact,
                pill: true,
                onPressed: () =>
                    setState(() => _activeTab = VisualConditionSourceTab.none),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_activeTab == VisualConditionSourceTab.config)
            VisualConditionConfigPicker(
              items: liveConfigs,
              onPickClause: _appendClause,
            ),
          if (_activeTab == VisualConditionSourceTab.screenUi)
            VisualConditionScreenUiPicker(
              onPickClause: _appendClause,
              preCapturedItems: widget.preCapturedScreenItems,
            ),
          if (_activeTab == VisualConditionSourceTab.custom)
            VisualConditionCustomPanel(onCreateClause: _appendClause),
          if (_activeTab == VisualConditionSourceTab.variable)
            VisualConditionVariablePicker(
              variables: widget.availableVariables,
              onPickClause: _appendClause,
            ),
          if (_activeTab == VisualConditionSourceTab.api)
            VisualConditionApiPicker(
              apiEntries: widget.apiEntries,
              onPickClause: _appendClause,
            ),
        ],
        if (sentence.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AutoTestColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AutoTestRadii.lg),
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
                      size: 16,
                      color: AutoTestColors.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'NẾU đúng: $sentence → Máy sẽ kiểm tra.',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                const Row(
                  children: <Widget>[
                    Icon(
                      CupertinoIcons.forward_end_fill,
                      size: 14,
                      color: AutoTestColors.inkMuted,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'NẾU sai: Tự bỏ qua bước này, không báo lỗi.',
                        style: TextStyle(
                          fontSize: 12,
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
        if (_showAdvancedRaw) ...<Widget>[
          const SizedBox(height: 10),
          TextField(
            controller: widget.controller,
            onChanged: (_) {
              _syncFromController();
              setState(() {});
              widget.onChanged();
            },
            style: const TextStyle(fontSize: 12.5),
            decoration: autoTestInputDecoration(
              label: 'Công thức điều kiện gốc (Nâng cao)',
              hint: 'VD: cfg_vat == ON && api(/order).data[*].status == 1',
              prefixIcon: Icons.code_rounded,
            ),
          ),
        ],
      ],
    );
  }
}

class _ConditionChoiceTile extends StatelessWidget {
  const _ConditionChoiceTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AutoTestRadii.lg),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.ink,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AutoTestColors.inkMuted,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: AutoTestColors.inkPlaceholder,
            ),
          ],
        ),
      ),
    );
  }
}
