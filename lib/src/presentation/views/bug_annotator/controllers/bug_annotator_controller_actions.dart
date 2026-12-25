part of 'bug_annotator_controller.dart';

extension BugAnnotatorControllerActions on BugAnnotatorController {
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

  Future<List<AutoTestReportResult>> submit({
    required String rawTitle,
    required String description,
    required String expectedBehavior,
    required bool allowLocalOnly,
  }) async {
    final String title = rawTitle.trim().isNotEmpty
        ? rawTitle.trim()
        : '${_category.labelVi} tại $route';
    final List<ReportChannelModel> targetChannels =
        allowLocalOnly ? const <ReportChannelModel>[] : chosenChannels;

    _submitting = true;
    _warningNotice = '';
    _results = const <AutoTestReportResult>[];
    _notify();

    try {
      final AutoTestRuntimeSettings settings = _readSettings();
      final List<RecordedStepModel> allSteps = _recorder.steps;
      final List<RecordedStepModel>? pickedSteps = allSteps.isEmpty
          ? null
          : <RecordedStepModel>[
              for (var i = 0; i < allSteps.length; i++)
                if (_selectedStepIndices.contains(i)) allSteps[i],
            ];
      final List<AutoTestReportResult> res = await _submitUseCase(
        SubmitBugReportParam(
          title: title,
          category: _category,
          severity: _severity,
          description: description.trim(),
          expectedBehavior: expectedBehavior.trim(),
          route: route,
          deviceSummary: deviceSummary,
          includeScreenshot: _includeScreenshot,
          capturedImage: capturedImage,
          strokes: List<AnnotationStroke>.unmodifiable(_strokes),
          selectedApiSeqs: _selectedApiSeqs,
          highlightedFields: _highlightedFields,
          channels: targetChannels,
          settings: settings,
          config: _readConfig(),
          selectedSteps: pickedSteps,
          safeAreaOverlay: activeSafeAreaOverlay,
        ),
      );

      final bool allRemoteOk = res
          .where((AutoTestReportResult r) => r.reporterId != 'local')
          .every((AutoTestReportResult r) => r.success);
      if (res.any((AutoTestReportResult r) => r.success) && allRemoteOk) {
        _apiInspector.clearPinnedBugs();
      }
      // Keep the tester's forum topic id, and remember the channel selection.
      AutoTestRuntimeSettings next = _readSettings();
      final AutoTestRuntimeSettings? learned =
          next.learnForumThreads(sentTo: targetChannels, results: res);
      if (learned != null) next = learned;
      final bool rememberSelection = res.any(
            (AutoTestReportResult r) => r.success,
          ) &&
          allRemoteOk &&
          _selectedChannelIds.isNotEmpty;
      if (rememberSelection) {
        final List<ReportChannelModel> base =
            next.channels.isNotEmpty ? next.channels : next.effectiveChannels;
        next = next.copyWith(
          hasPickedChannel: true,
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
    } catch (e, st) {
      // Never let an internal error (screenshot render, session build, ...)
      // make the Send button look dead: surface it as a visible failure.
      debugPrint('[AUTOTEST] bug report submit failed: $e\n$st');
      _results = <AutoTestReportResult>[
        AutoTestReportResult(
          reporterId: 'internal',
          success: false,
          message: 'Gửi báo lỗi thất bại: $e',
        ),
      ];
      return _results;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  void _bootstrapAttachments({
    required Set<int> initialSelectedApiSeqs,
    required List<HighlightedFieldModel> initialHighlightedFields,
    required BugCategory? initialCategory,
  }) {
    final List<RecordedApiEntryModel> relevant =
        _apiInspector.recentRelevantEntries();
    _selectedApiSeqs = <int>{
      ...relevant
          .where((RecordedApiEntryModel a) => a.hasAnyIssue)
          .map((RecordedApiEntryModel a) => a.seq),
      ..._apiInspector.pinnedApiSeqs.value,
      ...initialSelectedApiSeqs,
    };

    final List<HighlightedFieldModel> autoFields = <HighlightedFieldModel>[
      ...initialHighlightedFields,
    ];
    for (final HighlightedFieldModel h in _apiInspector.pinnedFields.value) {
      final bool exists = autoFields.any(
        (HighlightedFieldModel x) =>
            x.apiSeq == h.apiSeq &&
            x.section == h.section &&
            x.fieldPath == h.fieldPath,
      );
      if (!exists) autoFields.add(h);
    }
    for (final RecordedApiEntryModel api in relevant) {
      for (final PayloadViolationModel v in api.payloadViolations) {
        final bool alreadyAdded = autoFields.any(
          (HighlightedFieldModel h) =>
              h.apiSeq == api.seq && h.fieldPath == v.fieldPath,
        );
        if (!alreadyAdded) {
          autoFields.add(
            HighlightedFieldModel(
              apiSeq: api.seq,
              apiPath: api.path,
              section: 'request',
              fieldPath: v.fieldPath,
              actualValue: v.actualValue,
              expectedNote:
                  v.expectedValue.isNotEmpty ? v.expectedValue : v.message,
            ),
          );
        }
      }
    }
    _highlightedFields = autoFields;

    final bool openedFromApi = initialSelectedApiSeqs.isNotEmpty ||
        initialHighlightedFields.isNotEmpty ||
        _apiInspector.pinnedFields.value.isNotEmpty;

    if (initialCategory != null) {
      _category = initialCategory;
    } else if (openedFromApi && autoFields.isNotEmpty) {
      _category = BugCategory.wrongApiPayload;
      if (initialHighlightedFields.isNotEmpty) {
        final HighlightedFieldModel first = initialHighlightedFields.first;
        _suggestedInitialTitle =
            'Sai dữ liệu ${first.section}.${first.fieldPath} (${first.apiPath})';
      }
    } else if (openedFromApi && _selectedApiSeqs.isNotEmpty) {
      _category = BugCategory.apiServerError;
    } else {
      _category = BugCategory.uiLayout;
    }
  }

  void _syncDefaultChannels() {
    if (!_readSettings().hasPickedChannel && availableChannels.length > 1) {
      _selectedChannelIds = <String>{};
      return;
    }
    final List<ReportChannelModel> routed = availableChannels
        .where((ReportChannelModel c) => c.matchesRoute(route))
        .toList();
    if (routed.isNotEmpty) {
      _selectedChannelIds =
          routed.map((ReportChannelModel c) => c.id).toSet();
      return;
    }
    _selectedChannelIds = availableChannels
        .where((ReportChannelModel c) => c.enabledByDefault)
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }
}
