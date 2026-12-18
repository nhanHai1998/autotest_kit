import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../autotest_kit.dart';
import '../../../domain/repositories/saved_cases_repository.dart';
import '../../../domain/usecases/saved_cases/backup_saved_cases_usecase.dart';
import '../../../domain/usecases/saved_cases/delete_saved_case_steps_usecase.dart';
import '../../../domain/usecases/saved_cases/import_saved_cases_usecase.dart';
import '../../../domain/usecases/saved_cases/share_saved_case_usecase.dart';
import '../../../models/report_channel_model.dart';
import '../../../storage/saved_cases_store.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import 'controllers/saved_cases_controller.dart';
import 'widgets/import_case_dialog.dart';
import 'widgets/saved_case_card.dart';
import 'widgets/saved_case_steps_sheet.dart';
import 'widgets/saved_cases_bottom_bar.dart';
import 'widgets/saved_cases_filter_bar.dart';

/// On-device Saved Test Cases library (Apple iOS grouped style).
///
/// Pure presentation layer: delegates all state & business rules to
/// [SavedCasesController] and composes modular page-scoped widgets.
class SavedCasesPage extends StatefulWidget {
  const SavedCasesPage({super.key, this.controller});

  /// Optional injected controller for unit/widget testing.
  final SavedCasesController? controller;

  @override
  State<SavedCasesPage> createState() => _SavedCasesPageState();
}

class _SavedCasesPageState extends State<SavedCasesPage> {
  late final SavedCasesController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final SavedCasesController? injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
    } else {
      final SavedCasesRepository repo = AutoTestKit.savedCasesRepository;
      _controller = SavedCasesController(
        repository: repo,
        importUseCase: ImportSavedCasesUseCase(repo),
        backupUseCase: const BackupSavedCasesUseCase(),
        deleteStepsUseCase: DeleteSavedCaseStepsUseCase(repo),
        shareUseCase: const ShareSavedCaseUseCase(),
      );
      _ownsController = true;
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _onImportPressed() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String clipText = clip?.text?.trim() ?? '';

    if (_controller.isAutoImportableText(clipText) && mounted) {
      final bool ok = await _controller.importCases(clipText);
      if (ok || !mounted) return;
    }
    if (!mounted) return;

    final String initialInput =
        _controller.looksRelevantForImportInput(clipText) ? clipText : '';
    final String? pasted = await showImportCaseDialog(
      context,
      initialValue: initialInput,
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    await _controller.importCases(pasted);
  }

  Future<void> _onBackupPressed() async {
    final List<SavedTestCaseModel> all = _controller.allCases;
    if (all.isEmpty) {
      _controller.setNotice('Chưa có case nào để sao lưu.', ok: false);
      return;
    }
    final List<ReportChannelModel> discordChannels = AutoTestKit
        .settings
        .effectiveChannels
        .where((ReportChannelModel c) => c.kind == ReportChannelKind.discord)
        .toList();
    if (discordChannels.isEmpty) {
      _controller.setNotice(
        'Chưa gắn kênh Discord nào — vào Kết nối để gắn Webhook trước khi sao lưu.',
        ok: false,
      );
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

    await _controller.backupAllToDiscord(
      targetChannel: target,
      testerName: AutoTestKit.settings.testerName,
      appName: AutoTestKit.config.appName,
    );
  }

  Future<void> _onDeleteCasePressed(SavedTestCaseModel item) async {
    final bool? confirmed = await showCupertinoDialog<bool>(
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
    if (confirmed == true && mounted) {
      await _controller.deleteCase(item.id);
    }
  }

  Future<void> _onShareCasePressed(SavedTestCaseModel item) async {
    final String code = _controller.generateShareCode(item);
    await Clipboard.setData(ClipboardData(text: code));
  }

  Future<void> _onInspectStepsPressed(SavedTestCaseModel item) {
    return SavedCaseStepsSheet.show(
      context,
      initialCase: item,
      onDeleteSteps: _controller.deleteStepsFromCase,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        final List<SavedTestCaseModel> all = _controller.allCases;
        final List<SavedTestCaseModel> visible = _controller.filteredCases;
        final List<SavedTestCaseModel> chosen = _controller.selectedCases;

        return AutoTestPageShell(
          title: 'Kho Case & Chạy lại',
          subtitle: '${all.length} case lưu trên máy · Chạy ngay không cần PC',
          actions: <Widget>[
            SavedCasesHeaderAction(
              icon: CupertinoIcons.cloud_upload_fill,
              label: 'Sao lưu',
              color: AutoTestColors.discord,
              onPressed: _controller.busy ? null : _onBackupPressed,
            ),
            SavedCasesHeaderAction(
              icon: CupertinoIcons.tray_arrow_down_fill,
              label: 'Nhập',
              color: AutoTestColors.primary,
              onPressed: _controller.busy ? null : _onImportPressed,
            ),
          ],
          bottomBar: SavedCasesBottomBar(
            allCount: all.length,
            failedCount: _controller.failedCount,
            selectedCount: chosen.length,
            onClearSelection: _controller.clearSelection,
            onStartReplay: () =>
                Navigator.of(context).pop(_controller.resolveReplayTargets()),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: <Widget>[
              if (_controller.notice.isNotEmpty) ...<Widget>[
                AutoTestStatusBanner(
                  message: _controller.notice,
                  isSuccess: _controller.noticeOk,
                  onClose: _controller.dismissNotice,
                ),
                const SizedBox(height: 12),
              ],
              SavedCasesFilterBar(
                filter: _controller.filter,
                totalCount: all.length,
                failedCount: _controller.failedCount,
                passedCount: _controller.passedCount,
                onFilterChanged: _controller.setFilter,
                onSearchChanged: _controller.setSearchQuery,
                onSelectOnlyFailed: _controller.selectOnlyFailed,
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                SavedCasesEmptyState(hasAnyCases: all.isNotEmpty)
              else
                ...visible.map(
                  (SavedTestCaseModel item) => SavedCaseCard(
                    item: item,
                    selected: _controller.selectedIds.contains(item.id),
                    onToggleSelect: () => _controller.toggleSelection(item.id),
                    onRunSingle: () =>
                        Navigator.of(context).pop(<SavedTestCaseModel>[item]),
                    onInspectSteps: () => _onInspectStepsPressed(item),
                    onCopyShareCode: () => _onShareCasePressed(item),
                    onDelete: () => _onDeleteCasePressed(item),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
