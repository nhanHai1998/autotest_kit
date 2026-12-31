import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Opens a lightweight Data-Driven Dataset editor sheet so QA can attach
/// multiple variable sets (e.g. `thue=0`, `thue=8`, `thue=10`) to a single case.
Future<List<Map<String, String>>?> showDatasetEditorSheet(
  BuildContext context, {
  required List<Map<String, String>> initialDataSets,
}) {
  return showModalBottomSheet<List<Map<String, String>>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AutoTestColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _DatasetEditorSheet(initialDataSets: initialDataSets),
  );
}

class _DatasetEditorSheet extends StatefulWidget {
  const _DatasetEditorSheet({required this.initialDataSets});

  final List<Map<String, String>> initialDataSets;

  @override
  State<_DatasetEditorSheet> createState() => _DatasetEditorSheetState();
}

class _DatasetEditorSheetState extends State<_DatasetEditorSheet> {
  late final List<Map<String, String>> _rows = widget.initialDataSets
      .map((Map<String, String> r) => Map<String, String>.from(r))
      .toList();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _pairsCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pairsCtrl.dispose();
    super.dispose();
  }

  void _addRow() {
    final String rawPairs = _pairsCtrl.text.trim();
    if (rawPairs.isEmpty) {
      AutoTestToast.show(context, 'Nhập ít nhất 1 cặp biến, vd: thue=8, sl=2');
      return;
    }
    final Map<String, String> row = <String, String>{};
    final String name = _nameCtrl.text.trim();
    if (name.isNotEmpty) {
      row['_name'] = name;
    }
    for (final String part in rawPairs.split(RegExp(r'[,;\n]'))) {
      final int eq = part.indexOf('=');
      if (eq <= 0) continue;
      final String k = part.substring(0, eq).trim();
      final String v = part.substring(eq + 1).trim();
      if (k.isNotEmpty) row[k] = v;
    }
    if (row.keys.where((String k) => k != '_name').isEmpty) {
      AutoTestToast.show(context, 'Sai cú pháp — hãy nhập dạng ten_bien=gia_tri');
      return;
    }
    setState(() {
      _rows.add(row);
      _nameCtrl.clear();
      _pairsCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AutoTestColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  const Icon(
                    CupertinoIcons.table,
                    color: AutoTestColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bộ dữ liệu chạy lặp (${_rows.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  AutoTestButton(
                    label: 'Lưu',
                    variant: AutoTestButtonVariant.primary,
                    size: AutoTestButtonSize.compact,
                    pill: true,
                    onPressed: () => Navigator.of(context).pop(_rows),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Dùng ${'{ten_bien}'} trong các bước nhập/kiểm tra. Khi bấm Chạy, tool sẽ tự lặp lần lượt qua từng bộ dữ liệu bên dưới.',
                style: TextStyle(fontSize: 12, color: AutoTestColors.inkMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AutoTestColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CupertinoTextField(
                      controller: _nameCtrl,
                      placeholder: 'Tên bộ (vd: Thuế 8% — tuỳ chọn)',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      controller: _pairsCtrl,
                      placeholder: 'Các biến: sp=Coca, thue=8, expected=10800',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: AutoTestButton(
                        label: '+ Thêm bộ dữ liệu',
                        variant: AutoTestButtonVariant.tonal,
                        color: AutoTestColors.primary,
                        size: AutoTestButtonSize.compact,
                        onPressed: _addRow,
                      ),
                    ),
                  ],
                ),
              ),
              if (_rows.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                ...List<Widget>.generate(_rows.length, (int i) {
                  final Map<String, String> row = _rows[i];
                  final String name = (row['_name'] ?? '').isNotEmpty
                      ? row['_name']!
                      : 'Bộ #${i + 1}';
                  final String summary = row.entries
                      .where((MapEntry<String, String> e) => e.key != '_name')
                      .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
                      .join(' · ');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AutoTestColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                summary,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                  color: AutoTestColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            CupertinoIcons.trash,
                            size: 18,
                            color: AutoTestColors.danger,
                          ),
                          onPressed: () => setState(() => _rows.removeAt(i)),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
