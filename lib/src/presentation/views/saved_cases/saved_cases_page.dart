import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../autotest_kit.dart';
import '../../../storage/saved_cases_store.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';

enum _SavedCaseFilter { all, failed, passed }

/// On-device Saved Test Cases library (Apple iOS grouped style).
///
/// Lets QA pick 1 or more recorded/bug cases right on their phone or tablet
/// and replay them automatically without a PC or USB cable.
class SavedCasesPage extends StatefulWidget {
  const SavedCasesPage({super.key});

  @override
  State<SavedCasesPage> createState() => _SavedCasesPageState();
}

class _SavedCasesPageState extends State<SavedCasesPage> {
  _SavedCaseFilter _filter = _SavedCaseFilter.all;
  final Set<String> _selectedIds = <String>{};
  String _search = '';
  String _notice = '';
  bool _noticeOk = true;

  List<SavedTestCaseModel> _filtered(List<SavedTestCaseModel> all) {
    final String q = _search.trim().toLowerCase();
    return all.where((SavedTestCaseModel c) {
      if (_filter == _SavedCaseFilter.failed &&
          c.status != SavedCaseStatus.failed) {
        return false;
      }
      if (_filter == _SavedCaseFilter.passed &&
          c.status != SavedCaseStatus.passed) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.caseCode.toLowerCase().contains(q) ||
          c.expectedResult.toLowerCase().contains(q) ||
          c.route.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _importFromClipboardOrDialog() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String clipText = clip?.text?.trim() ?? '';
    final SavedTestCaseModel? direct =
        SavedTestCaseModel.tryImportShareCode(clipText);
    if (direct != null && mounted) {
      await AutoTestKit.savedCases.upsert(direct);
      setState(() {
        _selectedIds.add(direct.id);
        _noticeOk = true;
        _notice = 'Đã nhập case "${direct.title}" (${direct.actionableStepCount} bước) từ Clipboard!';
      });
      return;
    }

    if (!mounted) return;
    var draft = clipText;
    final String? pasted = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Nhập Case từ mã chia sẻ / JSON',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextFormField(
          initialValue: clipText,
          onChanged: (String v) => draft = v,
          maxLines: 4,
          autofocus: true,
          decoration: autoTestInputDecoration(
            label: 'Dán mã autotestkit://case/... hoặc session.json',
            hint: 'autotestkit://case/...',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(draft.trim()),
            child: const Text('Nhập vào máy'),
          ),
        ],
      ),
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    final SavedTestCaseModel? parsed =
        SavedTestCaseModel.tryImportShareCode(pasted);
    if (parsed == null) {
      setState(() {
        _noticeOk = false;
        _notice = 'Mã Case hoặc JSON chưa đúng định dạng.';
      });
      return;
    }
    await AutoTestKit.savedCases.upsert(parsed);
    setState(() {
      _selectedIds.add(parsed.id);
      _noticeOk = true;
      _notice = 'Đã nhập case "${parsed.title}" thành công!';
    });
  }

  Future<void> _shareCase(SavedTestCaseModel item) async {
    await Clipboard.setData(ClipboardData(text: item.exportShareCode()));
    if (!mounted) return;
    setState(() {
      _noticeOk = true;
      _notice =
          'Đã copy mã chia sẻ "${item.title}"! Gửi qua Zalo/Discord để máy khác nhập & chạy lại.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<SavedTestCaseModel>>(
      valueListenable: AutoTestKit.savedCases.cases,
      builder: (BuildContext context, List<SavedTestCaseModel> all, _) {
        final List<SavedTestCaseModel> visible = _filtered(all);
        final int failedCount = all
            .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.failed)
            .length;
        final int passedCount = all
            .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.passed)
            .length;
        final List<SavedTestCaseModel> chosen = all
            .where((SavedTestCaseModel c) => _selectedIds.contains(c.id))
            .toList();

        return AutoTestPageShell(
          title: 'Kho Case & Chạy lại',
          subtitle: '${all.length} case lưu trên máy · Chạy ngay không cần PC',
          actions: <Widget>[
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: _importFromClipboardOrDialog,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    CupertinoIcons.tray_arrow_down_fill,
                    size: 16,
                    color: AutoTestColors.primary,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Nhập mã',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          bottomBar: chosen.isEmpty
              ? SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: failedCount > 0
                          ? AutoTestColors.warning
                          : AutoTestColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: all.isEmpty
                        ? null
                        : () {
                            if (failedCount > 0) {
                              final List<SavedTestCaseModel> fails = all
                                  .where(
                                    (SavedTestCaseModel c) =>
                                        c.status == SavedCaseStatus.failed,
                                  )
                                  .toList();
                              Navigator.of(context).pop(fails);
                            } else {
                              Navigator.of(context).pop(all);
                            }
                          },
                    icon: const Icon(CupertinoIcons.play_fill, size: 17),
                    label: Text(
                      all.isEmpty
                          ? 'Chưa có case nào — hãy Ghi 1 hành trình trước'
                          : failedCount > 0
                              ? 'Chạy lại ngay $failedCount case Đang lỗi'
                              : 'Chạy lại tất cả (${all.length} case)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                )
              : Row(
                  children: <Widget>[
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AutoTestColors.ink,
                          side: const BorderSide(color: AutoTestColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => setState(_selectedIds.clear),
                        child: const Text('Bỏ chọn'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AutoTestColors.success,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(chosen),
                          icon: const Icon(CupertinoIcons.play_fill, size: 17),
                          label: Text(
                            'Chạy lại & Hỏi tôi (${chosen.length} case)',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: <Widget>[
              if (_notice.isNotEmpty) ...<Widget>[
                AutoTestStatusBanner(
                  message: _notice,
                  isSuccess: _noticeOk,
                  onClose: () => setState(() => _notice = ''),
                ),
                const SizedBox(height: 12),
              ],
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<_SavedCaseFilter>(
                  groupValue: _filter,
                  backgroundColor: const Color(0xFFE5E5EA),
                  thumbColor: AutoTestColors.surface,
                  onValueChanged: (_SavedCaseFilter? v) {
                    if (v != null) setState(() => _filter = v);
                  },
                  children: <_SavedCaseFilter, Widget>{
                    _SavedCaseFilter.all: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Text(
                        'Tất cả (${all.length})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                        ),
                      ),
                    ),
                    _SavedCaseFilter.failed: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Text(
                        'Đang lỗi ($failedCount)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ),
                    _SavedCaseFilter.passed: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Text(
                        'Đã đạt ($passedCount)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.success,
                        ),
                      ),
                    ),
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CupertinoSearchTextField(
                      placeholder: 'Tìm theo tên case, mã TC hoặc màn hình...',
                      onChanged: (String v) => setState(() => _search = v),
                    ),
                  ),
                  if (failedCount > 0) ...<Widget>[
                    const SizedBox(width: 8),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                      color: AutoTestColors.dangerSoft,
                      borderRadius: BorderRadius.circular(10),
                      onPressed: () {
                        setState(() {
                          _selectedIds
                            ..clear()
                            ..addAll(
                              all
                                  .where(
                                    (SavedTestCaseModel c) =>
                                        c.status == SavedCaseStatus.failed,
                                  )
                                  .map((SavedTestCaseModel c) => c.id),
                            );
                        });
                      },
                      child: const Text(
                        'Chọn lỗi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                AutoTestCard(
                  title: 'Kho Case trên máy đang trống',
                  icon: CupertinoIcons.play_circle,
                  iconColor: AutoTestColors.primary,
                  child: const Text(
                    'Mỗi khi bạn bấm Ghi hành trình hoặc Báo lỗi trong app, bật lưu vào Kho Case là case sẽ xuất hiện ngay tại đây.\n\n'
                    'Lần sau Dev sửa xong, bạn chỉ cần tick chọn các case cần test lại rồi bấm "Chạy lại & Hỏi tôi" — máy tự bấm hộ hết các bước lặp lại ngay trên điện thoại này (không cần cắm máy tính)!',
                    style: TextStyle(
                      fontSize: 13,
                      color: AutoTestColors.inkSecondary,
                      height: 1.45,
                    ),
                  ),
                )
              else
                ...visible.map((SavedTestCaseModel item) {
                  final bool selected = _selectedIds.contains(item.id);
                  final Color statusColor = switch (item.status) {
                    SavedCaseStatus.passed => AutoTestColors.success,
                    SavedCaseStatus.failed => AutoTestColors.danger,
                    SavedCaseStatus.untested => AutoTestColors.inkMuted,
                  };
                  final Color statusBg = switch (item.status) {
                    SavedCaseStatus.passed => AutoTestColors.successSoft,
                    SavedCaseStatus.failed => AutoTestColors.dangerSoft,
                    SavedCaseStatus.untested => AutoTestColors.surfaceSubtle,
                  };

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        setState(() {
                          if (!selected) {
                            _selectedIds.add(item.id);
                          } else {
                            _selectedIds.remove(item.id);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: AutoTestColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? AutoTestColors.primary
                                : AutoTestColors.border,
                            width: selected ? 1.5 : 0.8,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                selected
                                    ? CupertinoIcons.checkmark_circle_fill
                                    : CupertinoIcons.circle,
                                size: 22,
                                color: selected
                                    ? AutoTestColors.primary
                                    : AutoTestColors.inkMuted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AutoTestColors.ink,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      AutoTestBadge(
                                        label: item.status.labelVi,
                                        color: statusColor,
                                        backgroundColor: statusBg,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${item.caseCode} · ${item.actionableStepCount} thao tác · Màn đầu: ${item.route}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AutoTestColors.inkMuted,
                                    ),
                                  ),
                                  if (item.expectedResult.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Mong đợi: ${item.expectedResult}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AutoTestColors.primary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                  if (item.lastNote.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Ghi chú: ${item.lastNote}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AutoTestColors.danger,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    children: <Widget>[
                                      CupertinoButton(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        minimumSize: const Size(0, 28),
                                        color: AutoTestColors.primarySoft,
                                        borderRadius: BorderRadius.circular(8),
                                        onPressed: () => Navigator.of(context)
                                            .pop(<SavedTestCaseModel>[item]),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              CupertinoIcons.play_fill,
                                              size: 12,
                                              color: AutoTestColors.primary,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Chạy case này',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: AutoTestColors.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      CupertinoButton(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: const Size(0, 28),
                                        color: AutoTestColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(8),
                                        onPressed: () => _shareCase(item),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              CupertinoIcons.share,
                                              size: 12,
                                              color: AutoTestColors.inkSecondary,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Copy mã',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    AutoTestColors.inkSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Spacer(),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () {
                                          _selectedIds.remove(item.id);
                                          AutoTestKit.savedCases.delete(item.id);
                                        },
                                        child: const Padding(
                                          padding: EdgeInsets.all(5),
                                          child: Icon(
                                            CupertinoIcons.trash,
                                            size: 16,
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
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
