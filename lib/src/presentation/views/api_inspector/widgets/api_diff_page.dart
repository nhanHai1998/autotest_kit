import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Displays field-by-field JSON differences between two recorded API calls.
class ApiDiffPage extends StatefulWidget {
  const ApiDiffPage({
    super.key,
    required this.before,
    required this.after,
  });

  final RecordedApiEntryModel before;
  final RecordedApiEntryModel after;

  @override
  State<ApiDiffPage> createState() => _ApiDiffPageState();
}

class _ApiDiffPageState extends State<ApiDiffPage> {
  late final ApiDiffResult _result = ApiDiffEngine.compare(
    before: widget.before,
    after: widget.after,
  );
  int _tab = 0; // 0 = Request, 1 = Response, 2 = Query

  @override
  Widget build(BuildContext context) {
    final List<ApiDiffItem> items = switch (_tab) {
      0 => _result.requestDiffs,
      1 => _result.responseDiffs,
      _ => _result.queryDiffs,
    };

    return AutoTestPageShell(
      title: 'So sánh 2 gói API',
      subtitle: _result.isIdentical
          ? 'Hai gói dữ liệu hoàn toàn giống nhau'
          : 'Phát hiện ${_result.totalDiffs} trường thay đổi',
      maxWidth: 820,
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _buildHeaderCard(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _tab,
                children: <int, Widget>{
                  0: Text('Request (${_result.requestDiffs.length})'),
                  1: Text('Response (${_result.responseDiffs.length})'),
                  2: Text('Query (${_result.queryDiffs.length})'),
                },
                onValueChanged: (int? v) {
                  if (v != null) setState(() => _tab = v);
                },
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const AutoTestEmptyState(
                    icon: CupertinoIcons.checkmark_seal_fill,
                    title: 'Không có khác biệt ở mục này',
                    subtitle: 'Tất cả các trường đều trùng khớp.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, int i) => _ApiDiffTile(item: items[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Trước (#${widget.before.seq}): ${widget.before.method} ${widget.before.path} [${widget.before.statusCode}]',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Sau (#${widget.after.seq}): ${widget.after.method} ${widget.after.path} [${widget.after.statusCode}]',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ApiDiffTile extends StatelessWidget {
  const _ApiDiffTile({required this.item});

  final ApiDiffItem item;

  @override
  Widget build(BuildContext context) {
    final (String badge, Color color, Color bg) = switch (item.kind) {
      ApiDiffKind.added => ('+ THÊM', AutoTestColors.success, AutoTestColors.successSoft),
      ApiDiffKind.removed => ('− XOÁ', AutoTestColors.danger, AutoTestColors.dangerSoft),
      ApiDiffKind.changed => ('≠ ĐỔI', AutoTestColors.warning, AutoTestColors.warningSoft),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.path,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (item.beforeValue != null)
            Text(
              'Trước: ${item.beforeValue}',
              style: const TextStyle(
                fontSize: 12,
                color: AutoTestColors.danger,
                fontFamily: 'monospace',
              ),
            ),
          if (item.afterValue != null)
            Text(
              'Sau:   ${item.afterValue}',
              style: const TextStyle(
                fontSize: 12,
                color: AutoTestColors.success,
                fontFamily: 'monospace',
              ),
            ),
        ],
      ),
    );
  }
}
