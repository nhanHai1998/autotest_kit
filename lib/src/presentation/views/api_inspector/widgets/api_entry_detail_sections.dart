import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'api_json_field_list.dart';

typedef ApiFieldPinCallback = Future<void> Function({
  required String section,
  required String fieldPath,
  required String actualValue,
});

/// Request Body / Query Parameters / Headers tab view for [ApiEntryDetailPage].
class ApiRequestTabView extends StatelessWidget {
  const ApiRequestTabView({
    super.key,
    required this.entry,
    required this.showRawJson,
    required this.fieldSearch,
    required this.highlights,
    required this.onTogglePin,
  });

  final RecordedApiEntryModel entry;
  final bool showRawJson;
  final String fieldSearch;
  final List<HighlightedFieldModel> highlights;
  final ApiFieldPinCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    if (showRawJson) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          if (entry.queryParamsJson.trim().isNotEmpty &&
              entry.queryParamsJson.trim() != '{}') ...<Widget>[
            ApiRawJsonCard(
              title: 'Query Parameters',
              rawJson: entry.queryParamsJson,
            ),
            const SizedBox(height: 12),
          ],
          ApiRawJsonCard(title: 'Request Body', rawJson: entry.requestBodyJson),
          if (entry.requestHeadersJson.trim().isNotEmpty &&
              entry.requestHeadersJson.trim() != '{}') ...<Widget>[
            const SizedBox(height: 12),
            ApiRawJsonCard(
              title: 'Request Headers (đã che token)',
              rawJson: entry.requestHeadersJson,
            ),
          ],
        ],
      );
    }

    final List<ApiJsonRow> bodyRows = filterApiJsonRows(
      rows: flattenApiJson(entry.requestBodyJson),
      query: fieldSearch,
    );
    final List<ApiJsonRow> queryRows = filterApiJsonRows(
      rows: flattenApiJson(entry.queryParamsJson),
      query: fieldSearch,
    );
    final List<ApiJsonRow> headerRows = filterApiJsonRows(
      rows: flattenApiJson(entry.requestHeadersJson),
      query: fieldSearch,
    );

    if (bodyRows.isEmpty && queryRows.isEmpty && headerRows.isEmpty) {
      return const Center(
        child: Text(
          'Request này không có Body hay Query Parameter.',
          style: TextStyle(color: AutoTestColors.inkMuted),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        if (bodyRows.isNotEmpty) ...<Widget>[
          ApiJsonSectionHeader(
            title: 'Request Body (${bodyRows.length} trường)',
            subtitle: 'Chạm vào dòng để ghim lỗi data gửi lên',
          ),
          const SizedBox(height: 8),
          ..._buildRows(rows: bodyRows, section: 'request'),
          const SizedBox(height: 8),
        ],
        if (queryRows.isNotEmpty) ...<Widget>[
          ApiJsonSectionHeader(
            title: 'Query Parameters (${queryRows.length})',
            subtitle: 'Tham số truyền trên URL',
          ),
          const SizedBox(height: 8),
          ..._buildRows(rows: queryRows, section: 'query'),
          const SizedBox(height: 8),
        ],
        if (headerRows.isNotEmpty) ...<Widget>[
          ApiJsonSectionHeader(
            title: 'Headers (${headerRows.length} · đã che token)',
          ),
          const SizedBox(height: 8),
          ..._buildRows(rows: headerRows, section: 'header'),
        ],
      ],
    );
  }

  List<Widget> _buildRows({
    required List<ApiJsonRow> rows,
    required String section,
  }) {
    return <Widget>[
      for (final ApiJsonRow row in rows) ...<Widget>[
        ApiJsonFieldTile(
          row: row,
          pinned: isApiFieldPinned(
            highlights: highlights,
            section: section,
            fieldPath: row.path,
          ),
          onTap: () => onTogglePin(
            section: section,
            fieldPath: row.path,
            actualValue: row.value,
          ),
        ),
        const SizedBox(height: 7),
      ],
    ];
  }
}

/// Response Body tab view for [ApiEntryDetailPage].
class ApiResponseTabView extends StatelessWidget {
  const ApiResponseTabView({
    super.key,
    required this.entry,
    required this.showRawJson,
    required this.fieldSearch,
    required this.highlights,
    required this.onTogglePin,
  });

  final RecordedApiEntryModel entry;
  final bool showRawJson;
  final String fieldSearch;
  final List<HighlightedFieldModel> highlights;
  final ApiFieldPinCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    if (showRawJson) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          ApiRawJsonCard(
            title: 'Response Body (HTTP ${entry.statusCode})',
            rawJson: entry.responseBodyJson,
          ),
        ],
      );
    }

    final List<ApiJsonRow> rows = filterApiJsonRows(
      rows: flattenApiJson(entry.responseBodyJson),
      query: fieldSearch,
    );
    if (rows.isEmpty) {
      return const Center(
        child: Text(
          'Không có dữ liệu Response hoặc không khớp tìm kiếm.',
          style: TextStyle(color: AutoTestColors.inkMuted),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 7),
      itemBuilder: (_, int i) => ApiJsonFieldTile(
        row: rows[i],
        pinned: isApiFieldPinned(
          highlights: highlights,
          section: 'response',
          fieldPath: rows[i].path,
        ),
        onTap: () => onTogglePin(
          section: 'response',
          fieldPath: rows[i].path,
          actualValue: rows[i].value,
        ),
      ),
    );
  }
}

/// Bottom action bar for [ApiEntryDetailPage] in standalone inspector mode.
class ApiDetailBottomBar extends StatelessWidget {
  const ApiDetailBottomBar({
    super.key,
    required this.totalPinned,
    required this.totalApis,
    required this.onPinMore,
    required this.onSendBugReport,
  });

  final int totalPinned;
  final int totalApis;
  final VoidCallback onPinMore;
  final VoidCallback onSendBugReport;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.ink,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onPinMore,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
              label: const Text(
                'Ghim thêm API khác',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: totalPinned > 0
                    ? AutoTestColors.danger
                    : AutoTestColors.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onSendBugReport,
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                totalPinned > 0
                    ? 'Gửi tất cả ($totalPinned lỗi · ${totalApis > 0 ? totalApis : 1} API)'
                    : 'Gửi báo lỗi API này',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
