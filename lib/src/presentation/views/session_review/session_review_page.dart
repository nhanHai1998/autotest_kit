import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/widgets/fill_missing_keys_dialog.dart';
import 'package:autotest_kit/src/presentation/views/settings/settings_src.dart';
import 'package:autotest_kit/src/presentation/views/session_review/controllers/session_review_controller.dart';
import 'package:autotest_kit/src/presentation/views/session_review/widgets/widgets_src.dart';

/// Fast, zero-friction confirmation screen shown when QA stops recording.
///
/// Pure presentation View: owns zero business logic and zero form controllers.
class SessionReviewPage extends StatefulWidget {
  const SessionReviewPage({
    super.key,
    required this.deviceSummary,
    this.controller,
  });

  final String deviceSummary;
  final SessionReviewController? controller;

  @override
  State<SessionReviewPage> createState() => _SessionReviewPageState();
}

class _SessionReviewPageState extends State<SessionReviewPage> {
  late final SessionReviewController _controller;
  late final bool _ownsController;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        SessionReviewController.fromKit(deviceSummary: widget.deviceSummary);
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectChannelInline() async {
    final ReportChannelModel? saved = await ChannelEditorDialog.show(
      context,
      initialKind: ReportChannelKind.discord,
      testerName: _controller.testerName,
    );
    if (saved == null || !mounted) return;
    await _controller.addConnectedChannel(saved);
  }

  Future<void> _onExportPressed({required bool sendToRemoteChannels}) async {
    final List<ReportChannelModel> chosen = _controller.resolveSelectedChannels(
      sendToRemoteChannels: sendToRemoteChannels,
    );
    if (sendToRemoteChannels && chosen.isEmpty) {
      final MissingChannelAction action = await showMissingChannelDialog(
        context: context,
        savedChannelCount: _controller.availableChannels.length,
        subjectLabel: 'hành trình',
      );
      if (!mounted) return;
      switch (action) {
        case MissingChannelAction.connect:
          await _connectChannelInline();
        case MissingChannelAction.localOnly:
          await _onExportPressed(sendToRemoteChannels: false);
        case MissingChannelAction.pick:
          _controller.setWarningNotice(
            'Vui lòng chọn ít nhất 1 Dev / Kênh nhận bên dưới rồi bấm Gửi lại.',
          );
        case MissingChannelAction.cancel:
          break;
      }
      return;
    }

    await _controller.export(sendToRemoteChannels: sendToRemoteChannels);
    if (mounted && _scrollCtrl.hasClients) {
      await _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _confirmAndDeleteSteps(Set<int> indices) async {
    final bool confirmed = await showConfirmDeleteStepsDialog(
      context: context,
      steps: _controller.steps,
      indices: indices,
    );
    if (confirmed && mounted) _controller.deleteSteps(indices);
  }

  Future<void> _fillMissingKeys() async {
    final Set<int> missing = _controller.steps.missingKeyIndices;
    final Set<int> picked =
        _controller.selectedStepIndices.where(missing.contains).toSet();
    final List<int> targets = (picked.isNotEmpty ? picked : missing).toList()
      ..sort();
    if (targets.isEmpty) return;
    final FillKeysResult? res = await showFillMissingKeysDialog(
      context: context,
      entries: <int, RecordedStepModel>{
        for (final int i in targets) i: _controller.steps[i],
      },
      screens: KeyNamingRule.inferScreens(_controller.steps),
    );
    if (res == null || !mounted) return;
    _controller.applyKeys(res.keys);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        final List<ReportChannelModel> channels = _controller.availableChannels;
        return AutoTestPageShell(
          title: 'Gửi hành trình đã ghi',
          subtitle:
              '${_controller.steps.length} bước · ${_controller.assertStepCount} Assert · ${_controller.screenMapCount} Map màn',
          actions: <Widget>[
            AutoTestButton(
              label: 'Bỏ qua',
              color: AutoTestColors.inkMuted,
              variant: AutoTestButtonVariant.plain,
              size: AutoTestButtonSize.compact,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
          bottomBar: SessionReviewBottomBar(
            results: _controller.results,
            submitting: _controller.submitting,
            isBaseline: _controller.isBaseline,
            hasAnyChannels: channels.isNotEmpty,
            selectedChannelCount: _controller.selectedChannelIds.length,
            onClose: () => Navigator.of(context).pop(),
            onSaveLocal: () => _onExportPressed(sendToRemoteChannels: false),
            onSendRemote: () => _onExportPressed(sendToRemoteChannels: true),
          ),
          body: ListView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: <Widget>[
              ReportStatusBanners(
                results: _controller.results,
                warningNotice: _controller.warningNotice,
                onDismissWarning: () => _controller.setWarningNotice(''),
              ),
              SessionMetadataCard(
                expectedController: _controller.expectedController,
                codeController: _controller.codeController,
                suiteController: _controller.suiteController,
                nameController: _controller.nameController,
                notesController: _controller.notesController,
                isBaseline: _controller.isBaseline,
                showAdvanced: _controller.showAdvanced,
                previewPath: _controller.previewYamlPath,
                onQuickChipTap: _controller.applyQuickExpected,
                onBaselineChanged: _controller.setBaseline,
                onToggleAdvanced: _controller.toggleAdvanced,
                onMetadataChanged: _controller.onMetadataEdited,
              ),
              const SizedBox(height: 14),
              ChannelPickerSection(
                title: 'Gửi hành trình cho Dev / Kênh nào?',
                subtitle:
                    'Kèm Excel (.csv), AI Prompt (.md), Map màn (.json) & YAML',
                channels: channels,
                selectedIds: _controller.selectedChannelIds,
                onChanged: _controller.setSelectedChannelIds,
                onAddChannel: _connectChannelInline,
              ),
              const SizedBox(height: 14),
              RecordedStepsCard(
                steps: _controller.steps,
                keyedCount: _controller.keyedStepCount,
                missingKeyCount: _controller.missingKeyStepCount,
                assertCount: _controller.assertStepCount,
                screenMapCount: _controller.screenMapCount,
                selectedIndices: _controller.selectedStepIndices,
                onToggleSelectAll: _controller.toggleSelectAllSteps,
                onToggleStep: _controller.toggleStepSelection,
                onDeleteIndices: _confirmAndDeleteSteps,
                onMarkApiErrorExpected: _controller.markApiErrorExpected,
                onSelectMissingKeys: _controller.selectMissingKeySteps,
                onFillKeys: _fillMissingKeys,
                onReportMissingKeys: () => openMissingKeyReport(
                  context,
                  steps: _controller.selectedMissingKeySteps,
                  contextSteps: _controller.steps,
                ),
                onReportSelectedSteps: () => openSelectedStepsBugReport(
                  context,
                  steps: <RecordedStepModel>[
                    for (final int i
                        in (_controller.selectedStepIndices.toList()..sort()))
                      if (i < _controller.steps.length) _controller.steps[i],
                  ],
                  caseTitle: _controller.nameController.text.trim(),
                  caseCode: _controller.codeController.text.trim(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
