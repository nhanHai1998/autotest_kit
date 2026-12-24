part of 'session_review_controller.dart';

extension SessionReviewControllerActions on SessionReviewController {
  String inferModuleFromSteps() {
    for (int i = steps.length - 1; i >= 0; i--) {
      final String r = steps[i].route.trim();
      if (r.isEmpty || r == '/') continue;
      final List<String> segs = r
          .replaceAll('/~', '')
          .split('/')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      if (segs.isNotEmpty) {
        final String clean = segs.first
            .toLowerCase()
            .replaceAll(RegExp(r'^app_'), '')
            .replaceAll(RegExp(r'[^a-z0-9_]+'), '');
        if (clean.isNotEmpty) return clean;
      }
    }
    return 'recorded';
  }

  Future<void> addConnectedChannel(ReportChannelModel channel) async {
    final AutoTestRuntimeSettings current = _readSettings();
    final List<ReportChannelModel> nextList =
        List<ReportChannelModel>.from(current.effectiveChannels)..add(channel);
    await _saveSettings(
      current.copyWith(
        channels: List<ReportChannelModel>.unmodifiable(nextList),
      ),
    );
    _selectedChannelIds.add(channel.id);
    _warningNotice = '';
    _notify();
  }

  List<ReportChannelModel> resolveSelectedChannels({
    required bool sendToRemoteChannels,
  }) {
    if (!sendToRemoteChannels) return const <ReportChannelModel>[];
    return availableChannels
        .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
        .toList();
  }

  Future<List<AutoTestReportResult>> export({
    required bool sendToRemoteChannels,
  }) async {
    final List<ReportChannelModel> chosen = resolveSelectedChannels(
      sendToRemoteChannels: sendToRemoteChannels,
    );
    _submitting = true;
    _warningNotice = '';
    _results = const <AutoTestReportResult>[];
    _notify();

    try {
      final AutoTestRuntimeSettings settings = _readSettings();
      final List<AutoTestReportResult> res = await _exportUseCase(
        ExportSessionParam(
          caseCode: codeController.text.trim(),
          suiteName: suiteController.text.trim(),
          expectedResult: expectedController.text.trim(),
          sessionName: nameController.text.trim(),
          testerName: settings.testerName,
          deviceSummary: _deviceSummary,
          notes: notesController.text.trim(),
          isBaseline: _isBaseline,
          channels: chosen,
          settings: settings,
          config: _readConfig(),
        ),
      );

      // Keep the tester's forum topic id, and remember the channel selection.
      AutoTestRuntimeSettings next = _readSettings();
      final AutoTestRuntimeSettings? learned =
          next.learnForumThreads(sentTo: chosen, results: res);
      if (learned != null) next = learned;
      final bool rememberSelection =
          sendToRemoteChannels && _selectedChannelIds.isNotEmpty;
      if (rememberSelection) {
        final List<ReportChannelModel> base =
            next.channels.isNotEmpty ? next.channels : next.effectiveChannels;
        next = next.copyWith(
          channels: List<ReportChannelModel>.unmodifiable(
            base.map(
              (ReportChannelModel c) => c.copyWith(
                enabledByDefault: _selectedChannelIds.contains(c.id),
              ),
            ),
          ),
        );
      }
      if (learned != null || rememberSelection) await _saveSettings(next);

      _results = res;
      return res;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  void _syncDefaultChannels() {
    final String mod = inferModuleFromSteps();
    final List<ReportChannelModel> nonJira = availableChannels
        .where(
          (ReportChannelModel c) =>
              c.kind != ReportChannelKind.jiraAutomation &&
              c.kind != ReportChannelKind.jiraRest,
        )
        .toList();
    final List<ReportChannelModel> routed = nonJira
        .where((ReportChannelModel c) => c.matchesRoute(mod))
        .toList();
    if (routed.isNotEmpty) {
      _selectedChannelIds =
          routed.map((ReportChannelModel c) => c.id).toSet();
      return;
    }
    _selectedChannelIds = nonJira
        .where((ReportChannelModel c) => c.enabledByDefault)
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }
}
