import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../models/recorded_api_entry_model.dart';
import '../../../../models/recorded_bug_model.dart';

/// Detail inspector for a single recorded API call: searchable Request/Response
/// JSON fields with tap-to-pin wrong fields, payload violations, and cURL copy.
class ApiEntryDetailPage extends StatefulWidget {
  const ApiEntryDetailPage({
    super.key,
    required this.entry,
    required this.existingHighlights,
  });

  final RecordedApiEntryModel entry;
  final List<HighlightedFieldModel> existingHighlights;

  @override
  State<ApiEntryDetailPage> createState() => _ApiEntryDetailPageState();
}

class _ApiEntryDetailPageState extends State<ApiEntryDetailPage> {
  late final List<HighlightedFieldModel> _highlights =
      <HighlightedFieldModel>[...widget.existingHighlights];
  String _fieldSearch = '';

  List<({String path, String value})> _flattenJson(String rawJson) {
    if (rawJson.trim().isEmpty) return const <({String path, String value})>[];
    try {
      final Object? decoded = jsonDecode(rawJson);
      final List<({String path, String value})> out =
          <({String path, String value})>[];
      void walk(Object? node, String prefix) {
        if (node is Map<Object?, Object?>) {
          node.forEach((Object? k, Object? v) {
            final String next = prefix.isEmpty ? '$k' : '$prefix.$k';
            if (v is Map<Object?, Object?> || v is List<Object?>) {
              walk(v, next);
            } else {
              out.add((path: next, value: '$v'));
            }
          });
        } else if (node is List<Object?>) {
          for (var i = 0; i < node.length; i++) {
            walk(node[i], '$prefix[$i]');
          }
        } else {
          out.add((path: prefix.isEmpty ? 'value' : prefix, value: '$node'));
        }
      }

      walk(decoded, '');
      return out;
    } on Object {
      return <({String path, String value})>[(path: 'raw', value: rawJson)];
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
      return;
    }
    final TextEditingController noteCtrl = TextEditingController();
    final String? expected = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Ghim trường dữ liệu sai'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '$section.$fieldPath = $actualValue',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Giá trị kỳ vọng đúng (tuỳ chọn)',
                hintText: 'VD: Phải là warehouseId = 2',
                border: OutlineInputBorder(),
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
            onPressed: () => Navigator.of(ctx).pop(noteCtrl.text.trim()),
            child: const Text('Ghim trường này'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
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
  }

  Widget _buildFieldsTab({required String section, required String rawJson}) {
    final List<({String path, String value})> items = _flattenJson(rawJson)
        .where((({String path, String value}) row) {
      if (_fieldSearch.isEmpty) return true;
      final String q = _fieldSearch.toLowerCase();
      return row.path.toLowerCase().contains(q) ||
          row.value.toLowerCase().contains(q);
    }).toList();

    if (items.isEmpty) {
      return const Center(
        child: Text('Không có dữ liệu hoặc không khớp tìm kiếm.'),
      );
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (BuildContext context, int index) {
        final ({String path, String value}) row = items[index];
        final bool pinned = _highlights.any(
          (HighlightedFieldModel h) =>
              h.section == section && h.fieldPath == row.path,
        );
        return ListTile(
          dense: true,
          tileColor: pinned ? const Color(0xFFFEF3C7) : null,
          title: Text(
            row.path,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            row.value,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          trailing: Icon(
            pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
            size: 18,
            color: pinned ? const Color(0xFFD97706) : Colors.black38,
          ),
          onTap: () => _togglePinField(
            section: section,
            fieldPath: row.path,
            actualValue: row.value,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final RecordedApiEntryModel e = widget.entry;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '${e.method} ${e.path}',
            style: const TextStyle(fontSize: 14),
          ),
          actions: <Widget>[
            IconButton(
              tooltip: 'Copy cURL',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: e.curlCommand));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Đã copy lệnh cURL (đã che token)'),
                  ),
                );
              },
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_highlights),
              child: Text('Lưu (${_highlights.length})'),
            ),
          ],
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'Request Data'),
              Tab(text: 'Response'),
              Tab(text: 'Cảnh báo & cURL'),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(10),
              child: TextField(
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                  hintText: 'Tìm nhanh tên trường (chạm vào dòng để ghim lỗi)...',
                  border: OutlineInputBorder(),
                ),
                onChanged: (String v) => setState(() => _fieldSearch = v.trim()),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: <Widget>[
                  _buildFieldsTab(section: 'request', rawJson: e.requestBodyJson),
                  _buildFieldsTab(
                    section: 'response',
                    rawJson: e.responseBodyJson,
                  ),
                  ListView(
                    padding: const EdgeInsets.all(12),
                    children: <Widget>[
                      if (e.hasPayloadViolation) ...<Widget>[
                        const Text(
                          'Vi phạm Payload tự động phát hiện:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF7C3AED),
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final PayloadViolationModel v in e.payloadViolations)
                          Card(
                            color: const Color(0xFFF5F3FF),
                            child: ListTile(
                              dense: true,
                              title: Text(v.fieldPath),
                              subtitle: Text(v.message),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      const Text(
                        'cURL (đã che token):',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SelectableText(
                          e.curlCommand,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
