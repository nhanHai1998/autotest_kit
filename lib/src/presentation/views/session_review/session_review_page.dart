import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../domain/usecases/session_review/export_session_usecase.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import '../../widgets/channel_picker_section.dart';
import '../../widgets/missing_channel_dialog.dart';
import '../../widgets/recorded_step_tile.dart';
import '../settings/widgets/channel_editor_dialog.dart';
import 'controllers/session_review_controller.dart';
import 'widgets/recorded_steps_card.dart';
import 'widgets/session_metadata_card.dart';
import 'widgets/session_review_bottom_bar.dart';

/// Fast, zero-friction confirmation screen shown when QA stops recording.
///
/// Pure presentation View: state & dispatch live in [SessionReviewController]
/// and [ExportSessionUseCase]; UI sections live in page-scoped `widgets/`.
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

  late final TextEditingController _codeCtrl;
  late final TextEditingController _suiteCtrl;
  late final TextEditingController _nameCtrl;
  final TextEditingController _expectedCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    final SessionReviewController? injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
    } else {
      _controller = SessionReviewController(
        recorder: AutoTestKit.recorder,
        exportUseCase: ExportSessionUseCase(
          recorder: AutoTestKit.recorder,
          savedCasesRepository: AutoTestKit.savedCasesRepository,
          reporterHub: AutoTestKit.reporterHub,
          apiInspector: AutoTestKit.apiInspector,
        ),
        readConfig: () => AutoTestKit.config,
        readSettings: () => AutoTestKit.settings,
        saveSettings: AutoTestKit.saveSettings,
        deviceSummary: widget.deviceSummary,
      );
      _ownsController = true;
    }

    final String guessedModule = _controller.inferModuleFromSteps();
    final DateTime now = DateTime.now();
    final String shortSeq =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    _suiteCtrl = TextEditingController(text: guessedModule);
    _codeCtrl = TextEditingController(
      text: 'TC_${guessedModule.toUpperCase()}_$shortSeq',
    );
    _nameCtrl = TextEditingController(
      text: 'Hành trình $guessedModule (${_controller.steps.length} bước)',
    );
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    _codeCtrl.dispose();
    _suiteCtrl.dispose();
    _nameCtrl.dispose();
    _expectedCtrl.dispose();
    _notesCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectChannelInline() async {
    final ReportChannelModel? saved = await ChannelEditorDialog.show(
      context,
      initialKind: ReportChannelKind.discord,
      testerName: AutoTestKit.settings.testerName,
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

    await _controller.export(
      caseCode: _codeCtrl.text,
      suiteName: _suiteCtrl.text,
      expectedResult: _expectedCtrl.text,
      sessionName: _nameCtrl.text,
      notes: _notesCtrl.text,
      sendToRemoteChannels: sendToRemoteChannels,
    );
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
    if (!confirmed || !mounted) return;
    _controller.deleteSteps(indices);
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
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Bỏ qua',
                style: TextStyle(color: AutoTestColors.inkMuted),
              ),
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
              if (_controller.results.isNotEmpty) ...<Widget>[
                for (final AutoTestReportResult r in _controller.results)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AutoTestStatusBanner(
                      message: '[${r.reporterId}] ${r.message}',
                      isSuccess: r.success,
                    ),
                  ),
                const SizedBox(height: 6),
              ],
              if (_controller.warningNotice.isNotEmpty) ...<Widget>[
                AutoTestStatusBanner(
                  message: _controller.warningNotice,
                  isSuccess: false,
                  onClose: () => _controller.setWarningNotice(''),
                ),
                const SizedBox(height: 12),
              ],
              SessionMetadataCard(
                expectedController: _expectedCtrl,
                codeController: _codeCtrl,
                suiteController: _suiteCtrl,
                nameController: _nameCtrl,
                notesController: _notesCtrl,
                isBaseline: _controller.isBaseline,
                showAdvanced: _controller.showAdvanced,
                previewPath: _controller.previewYamlPath(
                  caseCode: _codeCtrl.text,
                  suiteName: _suiteCtrl.text,
                  sessionName: _nameCtrl.text,
                ),
                onQuickChipTap: (String quick) =>
                    setState(() => _expectedCtrl.text = quick),
                onBaselineChanged: _controller.setBaseline,
                onToggleAdvanced: _controller.toggleAdvanced,
                onMetadataChanged: () => setState(() {}),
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
              ),
            ],
          ),
        );
      },
    );
  }
}
