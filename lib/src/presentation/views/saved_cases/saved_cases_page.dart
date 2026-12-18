import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../autotest_kit.dart';
import '../../../models/recorded_step_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../reporters/discord_webhook_reporter.dart';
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
  bool _busy = false;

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
    final bool looksAutoImportable =
        clipText.startsWith('autotestkit://case') ||
        clipText.startsWith('https://cdn.discordapp.com/') ||
        clipText.startsWith('https://media.discordapp.net/');

    if (looksAutoImportable && mounted) {
      setState(() {
        _busy = true;
        _noticeOk = true;
        _notice = 'Đang nhập Case từ Clipboard...';
      });
      final ({List<SavedTestCaseModel> imported, String? error}) res =
          await AutoTestKit.savedCases.importFromInput(clipText);
      if (!mounted) return;
      setState(() => _busy = false);
      if (res.error == null && res.imported.isNotEmpty) {
        setState(() {
          for (final SavedTestCaseModel c in res.imported) {
            _selectedIds.add(c.id);
          }
          _noticeOk = true;
          _notice = res.imported.length == 1
              ? '✅ Đã nhập "${res.imported.first.title}" (${res.imported.first.actionableStepCount} bước)!'
              : '✅ Đã khôi phục ${res.imported.length} test case vào máy!';
        });
        return;
      }
    }

    if (!mounted) return;
    final bool clipLooksRelevant =
        clipText.startsWith('http://') ||
        clipText.startsWith('https://') ||
        clipText.startsWith('autotestkit://') ||
        clipText.startsWith('{') ||
        clipText.startsWith('[');
    final String initialInput = clipLooksRelevant ? clipText : '';
    var draft = initialInput;
    final String? pasted = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Nhập Case từ Link Discord / Mã ngắn',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Trên Discord: nhấn giữ file _session.json hoặc autotest_cases_backup.json → Copy Link rồi dán 1 dòng vào đây (không cần copy nội dung JSON).',
              style: TextStyle(
                fontSize: 12,
                color: AutoTestColors.inkMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: initialInput,
              onChanged: (String v) => draft = v,
              maxLines: 3,
              autofocus: true,
              decoration: autoTestInputDecoration(
                label: 'Dán Link Discord (https://...) hoặc Mã ngắn',
                hint: 'https://cdn.discordapp.com/... hoặc autotestkit://casez/...',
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
            onPressed: () => Navigator.of(ctx).pop(draft.trim()),
            child: const Text('Tải & Nhập'),
          ),
        ],
      ),
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _noticeOk = true;
      _notice = 'Đang tải & nhập Case...';
    });
    final ({List<SavedTestCaseModel> imported, String? error}) res =
        await AutoTestKit.savedCases.importFromInput(pasted);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.error != null) {
        _noticeOk = false;
        _notice = res.error!;
      } else {
        for (final SavedTestCaseModel c in res.imported) {
          _selectedIds.add(c.id);
        }
        _noticeOk = true;
        _notice = res.imported.length == 1
            ? '✅ Đã nhập "${res.imported.first.title}" thành công!'
            : '✅ Đã khôi phục ${res.imported.length} test case vào máy!';
      }
    });
  }

  Future<void> _backupAllToDiscord(List<SavedTestCaseModel> all) async {
    if (all.isEmpty) {
      setState(() {
        _noticeOk = false;
        _notice = 'Chưa có case nào để sao lưu.';
      });
      return;
    }
    final List<ReportChannelModel> discordChannels = AutoTestKit
        .settings
        .effectiveChannels
        .where((ReportChannelModel c) => c.kind == ReportChannelKind.discord)
        .toList();
    if (discordChannels.isEmpty) {
      setState(() {
        _noticeOk = false;
        _notice =
            'Chưa gắn kênh Discord nào — vào Kết nối để gắn Webhook trước khi sao lưu.';
      });
      return;
    }

    ReportChannelModel? target = discordChannels.first;
    if (discordChannels.length > 1) {
      target = await showCupertinoModalPopup<ReportChannelModel>(
        context: context,
        builder: (BuildContext ctx) => CupertinoActionSheet(
          title: Text('Sao lưu ${all.length} case lên kênh Discord nào?'),
          actions: discordChannels
              .map(
                (ReportChannelModel ch) => CupertinoActionSheetAction(
                  onPressed: () => Navigator.of(ctx).pop(ch),
                  child: Text(ch.name),
                ),
              )
              .toList(),
          cancelButton: CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
        ),
      );
      if (target == null || !mounted) return;
    }

    setState(() {
      _busy = true;
      _noticeOk = true;
      _notice = 'Đang gửi file sao lưu ${all.length} case lên "${target!.name}"...';
    });
    final AutoTestReportResult res =
        await const DiscordWebhookReporter().sendSavedCasesBackup(
      webhookUrl: target.url,
      testerName: AutoTestKit.settings.testerName,
      appName: AutoTestKit.config.appName,
      bundleJson: SavedTestCaseModel.exportBundleJson(all),
      caseCount: all.length,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _noticeOk = res.success;
      _notice = res.success
          ? '☁️ Đã sao lưu đủ ${all.length} case lên "${target!.name}"! Hỏng/đổi máy chỉ cần Copy Link file đó dán vào "Nhập".'
          : 'Lỗi sao lưu: ${res.message}';
    });
  }

  Future<void> _confirmDeleteCase(SavedTestCaseModel item) async {
    final bool? ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: const Text('Xoá test case này?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Xoá "${item.title}" khỏi Kho Case trên máy này?'),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _selectedIds.remove(item.id);
    await AutoTestKit.savedCases.delete(item.id);
  }

  Future<void> _openCaseStepsEditor(SavedTestCaseModel item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SavedCaseStepsSheet(initialCase: item),
    );
  }

  Future<void> _shareCase(SavedTestCaseModel item) async {
    final String code = item.exportShareCode();
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    setState(() {
      _noticeOk = true;
      _notice =
          'Đã copy mã ngắn (${code.length} ký tự) của "${item.title}"! Gửi chat để máy khác dán vào "Nhập".';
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
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onPressed: _busy ? null : () => _backupAllToDiscord(all),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    CupertinoIcons.cloud_upload_fill,
                    size: 16,
                    color: AutoTestColors.discord,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Sao lưu',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.discord,
                    ),
                  ),
                ],
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              onPressed: _busy ? null : _importFromClipboardOrDialog,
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
                    'Nhập',
                    style: TextStyle(
                      fontSize: 13,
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
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: <Widget>[
                                      Text(
                                        '${item.caseCode} · ${item.actionableStepCount} bước · ${item.route}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AutoTestColors.inkMuted,
                                        ),
                                      ),
                                      if (item.keyedStepCount > 0)
                                        AutoTestBadge(
                                          label: '${item.keyedStepCount} có Key',
                                          color: AutoTestColors.success,
                                          backgroundColor:
                                              AutoTestColors.successSoft,
                                        ),
                                      if (item.missingKeyStepCount > 0)
                                        AutoTestBadge(
                                          label:
                                              '${item.missingKeyStepCount} thiếu Key',
                                          color: AutoTestColors.warning,
                                          backgroundColor:
                                              AutoTestColors.warningSoft,
                                        ),
                                    ],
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
                                      const SizedBox(width: 6),
                                      CupertinoButton(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: const Size(0, 28),
                                        color: AutoTestColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(8),
                                        onPressed: () =>
                                            _openCaseStepsEditor(item),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              CupertinoIcons.list_bullet,
                                              size: 12,
                                              color: AutoTestColors.inkSecondary,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Xem bước',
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
                                      const SizedBox(width: 6),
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
                                        onTap: () => _confirmDeleteCase(item),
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

/// Interactive iOS modal sheet showing all steps of a saved case with plain
/// Vietnamese descriptions, Có Key / Thiếu Key badges, and multi-select delete
/// with confirmation dialog.
class _SavedCaseStepsSheet extends StatefulWidget {
  const _SavedCaseStepsSheet({required this.initialCase});

  final SavedTestCaseModel initialCase;

  @override
  State<_SavedCaseStepsSheet> createState() => _SavedCaseStepsSheetState();
}

class _SavedCaseStepsSheetState extends State<_SavedCaseStepsSheet> {
  late SavedTestCaseModel _item;
  final Set<int> _selected = <int>{};

  @override
  void initState() {
    super.initState();
    _item = widget.initialCase;
  }

  Future<void> _confirmAndDelete(Set<int> indices) async {
    final Set<int> valid = indices
        .where((int i) => i >= 0 && i < _item.steps.length)
        .toSet();
    if (valid.isEmpty) return;
    final bool single = valid.length == 1;
    final RecordedStepModel? one = single ? _item.steps[valid.first] : null;

    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: Text(
          single
              ? 'Xoá bước #${one!.stepIndex}?'
              : 'Xoá ${valid.length} bước đã chọn?',
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            single
                ? '${one!.humanAction}\n\nCác bước còn lại sẽ được tự đánh lại số thứ tự.'
                : 'Xoá ${valid.length} bước khỏi case "${_item.title}"?',
          ),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(single ? 'Xoá bước' : 'Xoá ${valid.length} bước'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final List<RecordedStepModel> nextSteps = <RecordedStepModel>[];
    for (var i = 0; i < _item.steps.length; i++) {
      if (!valid.contains(i)) {
        nextSteps.add(_item.steps[i].copyWith(stepIndex: nextSteps.length + 1));
      }
    }
    final SavedTestCaseModel updated = _item.copyWith(steps: nextSteps);
    await AutoTestKit.savedCases.upsert(updated);
    if (!mounted) return;
    setState(() {
      _item = updated;
      _selected.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<RecordedStepModel> steps = _item.steps;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: const BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AutoTestColors.divider,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${steps.length} bước · ${_item.keyedStepCount} có Key · ${_item.missingKeyStepCount} thiếu Key',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Xong',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (steps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 16, 6),
              child: Row(
                children: <Widget>[
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                    onPressed: () {
                      setState(() {
                        if (_selected.length == steps.length) {
                          _selected.clear();
                        } else {
                          _selected
                            ..clear()
                            ..addAll(
                              List<int>.generate(steps.length, (int i) => i),
                            );
                        }
                      });
                    },
                    child: Text(
                      _selected.length == steps.length
                          ? 'Bỏ chọn tất cả'
                          : 'Chọn tất cả',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.primary,
                      ),
                    ),
                  ),
                  if (_selected.isNotEmpty) ...<Widget>[
                    const Spacer(),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      minimumSize: const Size(0, 30),
                      color: AutoTestColors.danger,
                      borderRadius: BorderRadius.circular(9),
                      onPressed: () =>
                          _confirmAndDelete(Set<int>.from(_selected)),
                      child: Text(
                        'Xoá (${_selected.length} bước)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
            child: steps.isEmpty
                ? const Center(
                    child: Text(
                      'Case này chưa có bước thao tác nào.',
                      style: TextStyle(color: AutoTestColors.inkMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: steps.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, int i) {
                      final RecordedStepModel s = steps[i];
                      final bool checked = _selected.contains(i);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() {
                            if (checked) {
                              _selected.remove(i);
                            } else {
                              _selected.add(i);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: checked
                                ? AutoTestColors.dangerSoft
                                : AutoTestColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: checked
                                  ? AutoTestColors.danger
                                  : AutoTestColors.border,
                              width: checked ? 1.2 : 0.7,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  checked
                                      ? CupertinoIcons.checkmark_circle_fill
                                      : CupertinoIcons.circle,
                                  size: 20,
                                  color: checked
                                      ? AutoTestColors.danger
                                      : AutoTestColors.inkMuted,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${s.stepIndex}. ${s.humanAction}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AutoTestColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 3,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: <Widget>[
                                        if (s.expectsWidgetKey)
                                          AutoTestBadge(
                                            label: s.hasKey
                                                ? 'Có Key'
                                                : 'Thiếu Key',
                                            color: s.hasKey
                                                ? AutoTestColors.success
                                                : AutoTestColors.warning,
                                            backgroundColor: s.hasKey
                                                ? AutoTestColors.successSoft
                                                : AutoTestColors.warningSoft,
                                          ),
                                        Text(
                                          s.technicalSubtitle,
                                          style: TextStyle(
                                            fontFamily:
                                                s.hasKey ? 'monospace' : null,
                                            fontSize: 11,
                                            color: AutoTestColors.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _confirmAndDelete(<int>{i}),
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
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
