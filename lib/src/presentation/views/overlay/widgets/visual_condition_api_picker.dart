import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// iOS picker panel that lets QA pick a recent API call and tap either a
/// response field (`api(...)` / `data[*]`) or a sent filter parameter
/// (`apiReq(...)`) to append a visual `NẾU` condition row in 1 tap.
class VisualConditionApiPicker extends StatefulWidget {
  const VisualConditionApiPicker({
    super.key,
    required this.apiEntries,
    required this.onPickClause,
  });

  final List<RecordedApiEntryModel> apiEntries;
  final ValueChanged<ConditionClauseDraft> onPickClause;

  @override
  State<VisualConditionApiPicker> createState() =>
      _VisualConditionApiPickerState();
}

class _VisualConditionApiPickerState extends State<VisualConditionApiPicker> {
  RecordedApiEntryModel? _selectedApi;
  bool _showRequestParams = false;

  List<RecordedApiEntryModel> _recentApis() {
    final Set<String> seenPaths = <String>{};
    final List<RecordedApiEntryModel> out = <RecordedApiEntryModel>[];
    for (final RecordedApiEntryModel e in widget.apiEntries) {
      final bool hasData = e.responseBodyJson.trim().isNotEmpty ||
          e.queryParamsJson.trim().isNotEmpty ||
          e.requestBodyJson.trim().isNotEmpty;
      if (!hasData) continue;
      if (seenPaths.add(e.path)) {
        out.add(e);
        if (out.length >= 6) break;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedApiEntryModel> apis = _recentApis();
    if (apis.isEmpty) {
      return const Text(
        'Chưa có API JSON nào vừa gọi gần đây.',
        style: TextStyle(fontSize: 11.5, color: AutoTestColors.inkMuted),
      );
    }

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
          const Text(
            'Bước 1: Chọn API vừa gọi:',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: apis.map((RecordedApiEntryModel api) {
              final bool picked = _selectedApi?.seq == api.seq;
              return AutoTestChip(
                label: api.path,
                selected: picked,
                color: AutoTestColors.violet,
                compact: true,
                onTap: () => setState(() {
                  _selectedApi = picked ? null : api;
                }),
              );
            }).toList(),
          ),
          if (_selectedApi != null) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: _showRequestParams,
                backgroundColor: AutoTestColors.fillQuaternary,
                thumbColor: AutoTestColors.surface,
                onValueChanged: (bool? v) {
                  if (v == null) return;
                  setState(() => _showRequestParams = v);
                },
                children: const <bool, Widget>{
                  false: Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: Text(
                      'Dữ liệu trả về',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  true: Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: Text(
                      'Tham số gửi đi',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                },
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bước 2: Chạm trường muốn thêm vào điều kiện NẾU:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AutoTestColors.inkMuted,
              ),
            ),
            const SizedBox(height: 6),
            if (_showRequestParams)
              _buildRequestChips(_selectedApi!)
            else
              _buildResponseChips(_selectedApi!),
          ],
        ],
      ),
    );
  }

  Widget _buildResponseChips(RecordedApiEntryModel api) {
    final List<({String path, String value, bool isList})> fields =
        StepConditionEvaluator.extractApiFields(api, maxFields: 14);
    if (fields.isEmpty) {
      return const Text(
        'API này không có trường JSON đơn giản để gợi ý.',
        style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
      );
    }
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: fields.map((({String path, String value, bool isList}) f) {
        final String left = 'api(${api.path}).${f.path}';
        final String op = f.isList ? 'contains' : '==';
        final String right =
            f.isList ? f.value.split(',').first.trim() : f.value;
        return AutoTestChip(
          label: '${f.path}: ${f.value}',
          selected: false,
          color: AutoTestColors.violet,
          compact: true,
          onTap: () => widget.onPickClause(
            ConditionClauseDraft(leftExpr: left, operator: op, rightValue: right),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRequestChips(RecordedApiEntryModel api) {
    final List<({String path, String value})> fields =
        ConditionExpressionBuilder.extractRequestFields(api, maxFields: 14);
    if (fields.isEmpty) {
      return const Text(
        'Request API này không có Query Params hoặc Body JSON.',
        style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
      );
    }
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: fields.map((({String path, String value}) f) {
        return AutoTestChip(
          label: '${f.path} = ${f.value}',
          selected: false,
          color: AutoTestColors.primary,
          compact: true,
          onTap: () => widget.onPickClause(
            ConditionClauseDraft(
              leftExpr: 'apiReq(${api.path}).${f.path}',
              operator: '==',
              rightValue: f.value,
            ),
          ),
        );
      }).toList(),
    );
  }
}
