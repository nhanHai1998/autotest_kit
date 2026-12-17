import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../autotest_kit.dart';
import '../../../../models/recorded_api_entry_model.dart';
import '../../../../models/recorded_bug_model.dart';
import '../../../theme/autotest_theme.dart';
import '../../../widgets/autotest_ui_primitives.dart';
import '../../bug_annotator/bug_annotator_page.dart';
import 'api_status_badge.dart';

/// Detailed API Request / Response / Payload inspector with crisp high-contrast
/// segmented tabs, JSON field search, raw JSON viewer, and tap-to-pin fields.
class ApiEntryDetailPage extends StatefulWidget {
  const ApiEntryDetailPage({
    super.key,
    required this.entry,
    required this.existingHighlights,
    this.pickerMode = false,
    this.deviceSummary = '',
  });

  final RecordedApiEntryModel entry;
  final List<HighlightedFieldModel> existingHighlights;
  final bool pickerMode;
  final String deviceSummary;

  @override
  State<ApiEntryDetailPage> createState() => _ApiEntryDetailPageState();
}

class _ApiEntryDetailPageState extends State<ApiEntryDetailPage> {
  late final List<HighlightedFieldModel> _highlights =
      <HighlightedFieldModel>[...widget.existingHighlights];
  String _fieldSearch = '';
  int _activeTab = 0; // 0 = Request, 1 = Response, 2 = Cảnh báo & cURL
  bool _showRawJson = false;
  bool _copiedCurl = false;

  List<({String path, String value})> _flattenJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == '{}') {
      return const <({String path, String value})>[];
    }
    try {
      final Object? decoded = jsonDecode(trimmed);
      final List<({String path, String value})> rows =
          <({String path, String value})>[];
      void walk(String prefix, Object? node) {
        if (rows.length >= 250) return;
        if (node is Map<Object?, Object?>) {
          if (node.isEmpty && prefix.isNotEmpty) {
            rows.add((path: prefix, value: '{}'));
            return;
          }
          for (final MapEntry<Object?, Object?> e in node.entries) {
            final String next = prefix.isEmpty ? '${e.key}' : '$prefix.${e.key}';
            walk(next, e.value);
          }
        } else if (node is List<Object?>) {
          if (node.isEmpty && prefix.isNotEmpty) {
            rows.add((path: prefix, value: '[]'));
            return;
          }
          for (var i = 0; i < node.length && rows.length < 250; i++) {
            walk('$prefix[$i]', node[i]);
          }
        } else {
          rows.add((path: prefix.isEmpty ? 'value' : prefix, value: '$node'));
        }
      }

      walk('', decoded);
      return rows;
    } on Object {
      return <({String path, String value})>[
        (path: 'raw', value: trimmed),
      ];
    }
  }

  Future<void> _togglePinField({
    required String section,
    required String fieldPath,
    required String actualValue,
  }) async {
    final int idx = _highlights.indexWhere(
      (HighlightedFieldModel h) =>
          h.section == section && h.fieldPath == fieldPath,
    );
    if (idx >= 0) {
      setState(() => _highlights.removeAt(idx));
      _syncToSharedTray();
      return;
    }
    var draftExpected = '';
    final String? expected = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: AutoTestColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Ghim trường dữ liệu sai',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AutoTestColors.ink,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AutoTestColors.border),
              ),
              child: Text(
                '$section.$fieldPath = $actualValue',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              onChanged: (String v) => draftExpected = v,
              autofocus: true,
              decoration: autoTestInputDecoration(
                label: 'Giá trị ĐÚNG phải là (tuỳ chọn)',
                hint: 'VD: Phải là warehouseId = 2',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AutoTestColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(draftExpected.trim()),
            child: const Text('Ghim trường này'),
          ),
        ],
      ),
    );
    if (expected == null || !mounted) return;
    setState(() {
      _highlights.add(
        HighlightedFieldModel(
          apiSeq: widget.entry.seq,
          apiPath: widget.entry.path,
          section: section,
          fieldPath: fieldPath,
          actualValue: actualValue,
          expectedNote: expected,
        ),
      );
    });
    _syncToSharedTray();
  }

  void _syncToSharedTray() {
    if (widget.pickerMode) return;
    AutoTestKit.apiInspector.setPinnedFieldsForApi(
      apiSeq: widget.entry.seq,
      fields: _highlights,
    );
  }

  List<({String path, String value})> _filterRows(
    List<({String path, String value})> rows,
  ) {
    if (_fieldSearch.isEmpty) return rows;
    final String q = _fieldSearch.toLowerCase();
    return rows
        .where(
          (({String path, String value}) row) =>
              row.path.toLowerCase().contains(q) ||
              row.value.toLowerCase().contains(q),
        )
        .toList();
  }

  Widget _buildFieldTile({
    required String section,
    required ({String path, String value}) row,
  }) {
    final bool pinned = _highlights.any(
      (HighlightedFieldModel h) =>
          h.section == section && h.fieldPath == row.path,
    );
    return Material(
      color: pinned ? AutoTestColors.warningSoft : AutoTestColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: pinned
              ? AutoTestColors.warning.withValues(alpha: 0.6)
              : AutoTestColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _togglePinField(
          section: section,
          fieldPath: row.path,
          actualValue: row.value,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      row.path,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      row.value,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        color: AutoTestColors.ink,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: pinned
                      ? AutoTestColors.warning.withValues(alpha: 0.16)
                      : AutoTestColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  size: 16,
                  color: pinned
                      ? AutoTestColors.warning
                      : AutoTestColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRawJsonBox({required String title, required String rawJson}) {
    final String text = rawJson.trim().isEmpty ? '(Trống)' : rawJson.trim();
    return AutoTestCard(
      title: title,
      icon: Icons.data_object_rounded,
      trailing: TextButton.icon(
        onPressed: () {
          Clipboard.setData(ClipboardData(text: text));
        },
        icon: const Icon(Icons.copy_rounded, size: 15),
        label: const Text('Copy', style: TextStyle(fontSize: 12)),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AutoTestColors.darkGlass,
          borderRadius: BorderRadius.circular(12),
        ),
        child: SelectableText(
          text,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: Color(0xFFE2E8F0),
            height: 1.45,
          ),
        ),
      ),
    );
  }

  Widget _buildRequestTab(RecordedApiEntryModel e) {
    if (_showRawJson) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          if (e.queryParamsJson.trim().isNotEmpty &&
              e.queryParamsJson.trim() != '{}') ...<Widget>[
            _buildRawJsonBox(title: 'Query Parameters', rawJson: e.queryParamsJson),
            const SizedBox(height: 12),
          ],
          _buildRawJsonBox(title: 'Request Body', rawJson: e.requestBodyJson),
          if (e.requestHeadersJson.trim().isNotEmpty &&
              e.requestHeadersJson.trim() != '{}') ...<Widget>[
            const SizedBox(height: 12),
            _buildRawJsonBox(
              title: 'Request Headers (đã che token)',
              rawJson: e.requestHeadersJson,
            ),
          ],
        ],
      );
    }

    final List<({String path, String value})> bodyRows =
        _filterRows(_flattenJson(e.requestBodyJson));
    final List<({String path, String value})> queryRows =
        _filterRows(_flattenJson(e.queryParamsJson));
    final List<({String path, String value})> headerRows =
        _filterRows(_flattenJson(e.requestHeadersJson));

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
          _SectionLabel(
            title: 'Request Body (${bodyRows.length} trường)',
            subtitle: 'Chạm vào dòng để ghim lỗi data gửi lên',
          ),
          const SizedBox(height: 8),
          for (final ({String path, String value}) row in bodyRows) ...<Widget>[
            _buildFieldTile(section: 'request', row: row),
            const SizedBox(height: 7),
          ],
          const SizedBox(height: 8),
        ],
        if (queryRows.isNotEmpty) ...<Widget>[
          _SectionLabel(
            title: 'Query Parameters (${queryRows.length})',
            subtitle: 'Tham số truyền trên URL',
          ),
          const SizedBox(height: 8),
          for (final ({String path, String value}) row in queryRows) ...<Widget>[
            _buildFieldTile(section: 'query', row: row),
            const SizedBox(height: 7),
          ],
          const SizedBox(height: 8),
        ],
        if (headerRows.isNotEmpty) ...<Widget>[
          _SectionLabel(
            title: 'Headers (${headerRows.length} · đã che token)',
          ),
          const SizedBox(height: 8),
          for (final ({String path, String value}) row in headerRows) ...<Widget>[
            _buildFieldTile(section: 'header', row: row),
            const SizedBox(height: 7),
          ],
        ],
      ],
    );
  }

  Widget _buildResponseTab(RecordedApiEntryModel e) {
    if (_showRawJson) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          _buildRawJsonBox(
            title: 'Response Body (HTTP ${e.statusCode})',
            rawJson: e.responseBodyJson,
          ),
        ],
      );
    }

    final List<({String path, String value})> rows =
        _filterRows(_flattenJson(e.responseBodyJson));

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
      itemBuilder: (BuildContext context, int i) {
        return _buildFieldTile(section: 'response', row: rows[i]);
      },
    );
  }

  Widget _buildDiagnosticsTab(RecordedApiEntryModel e) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        AutoTestCard(
          title: 'Thông tin Request',
          icon: Icons.info_outline_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                e.fullUrl,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AutoTestColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ApiStatusBadge(entry: e),
                  AutoTestBadge(
                    label: '${e.durationMs} ms',
                    color: AutoTestColors.inkSecondary,
                    backgroundColor: AutoTestColors.surfaceSubtle,
                  ),
                  if (e.isDuplicate)
                    const AutoTestBadge(
                      label: 'GỌI TRÙNG',
                      color: AutoTestColors.warning,
                      backgroundColor: AutoTestColors.warningSoft,
                    ),
                ],
              ),
              if (e.errorSummary.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                AutoTestStatusBanner(
                  message: e.errorSummary,
                  isSuccess: false,
                ),
              ],
            ],
          ),
        ),
        if (e.hasPayloadViolation) ...<Widget>[
          const SizedBox(height: 12),
          AutoTestCard(
            title: 'Vi phạm Payload tự động (${e.payloadViolations.length})',
            icon: Icons.gpp_bad_outlined,
            iconColor: AutoTestColors.violet,
            child: Column(
              children: e.payloadViolations.map((PayloadViolationModel v) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AutoTestColors.violetSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AutoTestColors.violet.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        v.fieldPath,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.violet,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        v.message,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AutoTestColors.ink,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        AutoTestCard(
          title: 'Lệnh cURL (đã che token)',
          icon: Icons.terminal_rounded,
          iconColor: AutoTestColors.ink,
          trailing: TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: e.curlCommand));
              setState(() => _copiedCurl = true);
            },
            icon: Icon(
              _copiedCurl ? Icons.check_rounded : Icons.copy_rounded,
              size: 16,
            ),
            label: Text(_copiedCurl ? 'Đã copy' : 'Copy cURL'),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AutoTestColors.darkGlass,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              e.curlCommand,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: Color(0xFFE2E8F0),
                height: 1.45,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openBugReportNow() async {
    _syncToSharedTray();
    final Set<int> allSeqs = <int>{
      ...AutoTestKit.apiInspector.pinnedApiSeqs.value,
      widget.entry.seq,
    };
    final List<HighlightedFieldModel> allFields =
        AutoTestKit.apiInspector.pinnedFields.value.isNotEmpty
            ? AutoTestKit.apiInspector.pinnedFields.value
            : List<HighlightedFieldModel>.unmodifiable(_highlights);
    final bool? sentAndClose = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BugAnnotatorPage(
          capturedImage: null,
          route: AutoTestKit.recorder.currentRoute,
          deviceSummary: widget.deviceSummary,
          initialSelectedApiSeqs: allSeqs,
          initialHighlightedFields: allFields,
        ),
      ),
    );
    if (!mounted) return;
    if (sentAndClose == false &&
        AutoTestKit.apiInspector.pinnedFields.value.isEmpty) {
      // Bug was just submitted and user tapped "Quay lại ứng dụng" -> pop straight back!
      Navigator.of(context).pop(null);
      return;
    }
    // Refresh local highlights if cart was cleared after sending.
    setState(() {
      _highlights
        ..clear()
        ..addAll(
          AutoTestKit.apiInspector.pinnedFields.value.where(
            (HighlightedFieldModel h) => h.apiSeq == widget.entry.seq,
          ),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    final RecordedApiEntryModel e = widget.entry;
    final int reqCount =
        _flattenJson(e.requestBodyJson).length + _flattenJson(e.queryParamsJson).length;
    final int resCount = _flattenJson(e.responseBodyJson).length;
    final int totalPinned = widget.pickerMode
        ? _highlights.length
        : AutoTestKit.apiInspector.pinnedFields.value.length;
    final int totalApis = widget.pickerMode
        ? 1
        : AutoTestKit.apiInspector.pinnedApiSeqs.value.length;

    return AutoTestPageShell(
      title: '${e.method} ${e.path}',
      subtitle: 'HTTP ${e.statusCode} · ${e.durationMs}ms',
      maxWidth: 820,
      actions: <Widget>[
        if (widget.pickerMode)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AutoTestColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(_highlights),
              child: Text('Chọn (${_highlights.length})'),
            ),
          ),
      ],
      bottomBar: widget.pickerMode
          ? null
          : Row(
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
                      onPressed: () {
                        _syncToSharedTray();
                        Navigator.of(context).pop(_highlights);
                      },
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
                      onPressed: _openBugReportNow,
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
            ),
      body: Column(
        children: <Widget>[
          // Authentic Apple iOS Sliding Segmented Control
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<int>(
                groupValue: _activeTab,
                backgroundColor: const Color(0xFFE5E5EA),
                thumbColor: AutoTestColors.surface,
                onValueChanged: (int? v) {
                  if (v != null) setState(() => _activeTab = v);
                },
                children: <int, Widget>{
                  0: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Request ($reqCount)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  1: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Response ($resCount)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  2: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      e.hasPayloadViolation
                          ? 'cURL & Lỗi (${e.payloadViolations.length})'
                          : 'cURL & Chi tiết',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: e.hasPayloadViolation
                            ? AutoTestColors.violet
                            : AutoTestColors.ink,
                      ),
                    ),
                  ),
                },
              ),
            ),
          ),
          if (_activeTab != 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      decoration: autoTestInputDecoration(
                        label: 'Tìm tên trường hoặc giá trị',
                        hint: 'Chạm vào dòng để ghim lỗi...',
                        prefixIcon: Icons.search_rounded,
                      ),
                      onChanged: (String v) =>
                          setState(() => _fieldSearch = v.trim()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('JSON gốc'),
                    selected: _showRawJson,
                    selectedColor: AutoTestColors.primarySoft,
                    checkmarkColor: AutoTestColors.primary,
                    side: BorderSide(
                      color: _showRawJson
                          ? AutoTestColors.primary
                          : AutoTestColors.border,
                    ),
                    onSelected: (bool v) => setState(() => _showRawJson = v),
                  ),
                ],
              ),
            ),
          Expanded(
            child: switch (_activeTab) {
              0 => _buildRequestTab(e),
              1 => _buildResponseTab(e),
              _ => _buildDiagnosticsTab(e),
            },
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AutoTestColors.inkSecondary,
          ),
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AutoTestColors.inkMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
