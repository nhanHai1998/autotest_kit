import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../models/recorded_api_entry_model.dart';
import '../../../models/recorded_bug_model.dart';
import 'widgets/api_entry_detail_page.dart';
import 'widgets/api_status_badge.dart';

/// Interactive API log & JSON Request/Response field inspector page.
class ApiLogInspectorPage extends StatefulWidget {
  const ApiLogInspectorPage({
    super.key,
    this.initialSelectedSeqs = const <int>{},
    this.initialHighlightedFields = const <HighlightedFieldModel>[],
    this.pickerMode = false,
  });

  final Set<int> initialSelectedSeqs;
  final List<HighlightedFieldModel> initialHighlightedFields;
  final bool pickerMode;

  @override
  State<ApiLogInspectorPage> createState() => _ApiLogInspectorPageState();
}

class _ApiLogInspectorPageState extends State<ApiLogInspectorPage> {
  late final Set<int> _selectedSeqs = <int>{...widget.initialSelectedSeqs};
  late final List<HighlightedFieldModel> _highlighted =
      <HighlightedFieldModel>[...widget.initialHighlightedFields];
  String _search = '';
  bool _onlyIssues = false;

  void _finishSelection() {
    Navigator.of(context).pop(
      (
        selectedSeqs: Set<int>.unmodifiable(_selectedSeqs),
        highlightedFields: List<HighlightedFieldModel>.unmodifiable(_highlighted),
      ),
    );
  }

  Future<void> _openEntryDetail(RecordedApiEntryModel entry) async {
    final List<HighlightedFieldModel>? updated =
        await Navigator.of(context).push<List<HighlightedFieldModel>>(
      MaterialPageRoute<List<HighlightedFieldModel>>(
        builder: (_) => ApiEntryDetailPage(
          entry: entry,
          existingHighlights: _highlighted
              .where((HighlightedFieldModel h) => h.apiSeq == entry.seq)
              .toList(),
        ),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _highlighted.removeWhere(
        (HighlightedFieldModel h) => h.apiSeq == entry.seq,
      );
      _highlighted.addAll(updated);
      if (updated.isNotEmpty) {
        _selectedSeqs.add(entry.seq);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedApiEntryModel> all = AutoTestKit.apiInspector.entries;
    final List<RecordedApiEntryModel> filtered = all.where((
      RecordedApiEntryModel e,
    ) {
      if (_onlyIssues && !e.hasAnyIssue) return false;
      if (_search.isEmpty) return true;
      final String q = _search.toLowerCase();
      return e.path.toLowerCase().contains(q) ||
          e.method.toLowerCase().contains(q) ||
          e.requestBodyJson.toLowerCase().contains(q) ||
          e.responseBodyJson.toLowerCase().contains(q) ||
          e.errorSummary.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickerMode
              ? 'Chọn API & Trường Data Sai (${_selectedSeqs.length})'
              : 'API & Payload Inspector (${all.length})',
        ),
        actions: <Widget>[
          if (widget.pickerMode)
            TextButton(
              onPressed: _finishSelection,
              child: const Text('Xong'),
            )
          else
            IconButton(
              tooltip: 'Xóa log tạm',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () {
                AutoTestKit.apiInspector.clear();
                setState(() {});
              },
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      hintText: 'Tìm URL hoặc tên trường (VD: warehouseId)...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (String v) => setState(() => _search = v.trim()),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Chỉ lỗi'),
                  selected: _onlyIssues,
                  onSelected: (bool v) => setState(() => _onlyIssues = v),
                ),
              ],
            ),
          ),
          if (_highlighted.isNotEmpty)
            Container(
              width: double.infinity,
              color: const Color(0xFFFEF3C7),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                'Đã ghim ${_highlighted.length} trường nghi sai dữ liệu',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('Chưa ghi nhận API nào khớp bộ lọc.'),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (BuildContext context, int index) {
                      final RecordedApiEntryModel e = filtered[index];
                      final bool checked = _selectedSeqs.contains(e.seq);
                      final int pinnedForEntry = _highlighted
                          .where((HighlightedFieldModel h) => h.apiSeq == e.seq)
                          .length;
                      return ListTile(
                        leading: widget.pickerMode
                            ? Checkbox(
                                value: checked,
                                onChanged: (bool? v) {
                                  setState(() {
                                    if (v == true) {
                                      _selectedSeqs.add(e.seq);
                                    } else {
                                      _selectedSeqs.remove(e.seq);
                                    }
                                  });
                                },
                              )
                            : ApiStatusBadge(entry: e),
                        title: Text(
                          '${e.method} ${e.path}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'HTTP ${e.statusCode} · ${e.durationMs}ms'
                              '${e.isDuplicate ? ' · ⚠️ TRÙNG' : ''}'
                              '${e.isSlow ? ' · 🟠 CHẬM' : ''}'
                              '${pinnedForEntry > 0 ? ' · 📌 $pinnedForEntry trường' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (e.hasPayloadViolation)
                              Text(
                                '🟣 ${e.payloadViolations.length} lỗi Payload: ${e.payloadViolations.first.message}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF7C3AED),
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            else if (e.errorSummary.isNotEmpty)
                              Text(
                                '🔴 ${e.errorSummary}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openEntryDetail(e),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
