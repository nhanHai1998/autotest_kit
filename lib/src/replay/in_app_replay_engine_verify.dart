part of 'in_app_replay_engine.dart';

extension _InAppReplayEngineVerify on InAppReplayEngine {
  Future<void> _finalizeCaseRun({
    required int token,
    required ReplayState cur,
    required SavedTestCaseModel testCase,
    required int runnableCount,
    required int executed,
    required int apiSeqBefore,
    required List<String> failures,
  }) async {
    await _checkBaselineScreenMap(failures: failures);

    final List<RecordedApiEntryModel> newApis = apiInspector.entries
        .where((RecordedApiEntryModel e) => e.seq > apiSeqBefore)
        .toList();

    final List<ApiFingerprintModel> liveFingerprints = <ApiFingerprintModel>[];
    for (final RecordedApiEntryModel entry in newApis) {
      final ApiFingerprintModel? fp =
          ApiFingerprintModel.tryFromApiEntry(entry);
      if (fp != null) liveFingerprints.add(fp);
    }
    _lastCapturedFingerprints =
        List<ApiFingerprintModel>.unmodifiable(liveFingerprints);

    // Baseline API Payload Fingerprint comparison (catches false passes like
    // "bought 4 items -> run 2 bought only 3 items", AND validates negative
    // test cases expecting a specific 4xx / business error).
    final List<ApiFingerprintModel> baselineFps = testCase.apiFingerprints;
    if (baselineFps.isNotEmpty) {
      failures.addAll(
        ApiFingerprintModel.compareList(
          baseline: baselineFps,
          actual: liveFingerprints,
        ),
      );
    }

    final int newApiErrs = newApis
        .where(
          (RecordedApiEntryModel e) =>
              (e.isHttpError || e.isBusinessError) &&
              !_expectedNegativeApiSeqs.contains(e.seq) &&
              !ApiFingerprintModel.isExpectedNegativeError(
                entry: e,
                baseline: baselineFps,
              ),
        )
        .length;
    final int newPayloadErrs = newApis
        .where((RecordedApiEntryModel e) => e.hasPayloadViolation)
        .length;

    final _PendingForkRecord? forkReq = _pendingForkRecord;
    if (forkReq != null && cur.currentCaseIndex == cur.queue.length - 1) {
      _pendingForkRecord = null;
      _releaseResources();
      state.value = const ReplayState();
      recorder.startRecordingFromDraft(
        prefixSteps: forkReq.prefixSteps,
        suffixSteps: forkReq.suffixSteps,
        suggestedTitle: forkReq.suggestedTitle,
        suggestedExpected: forkReq.sourceCase.expectedResult,
        suggestedGroupName: forkReq.sourceCase.groupName,
        parentCaseCode: forkReq.sourceCase.caseCode,
      );
      return;
    }

    final ReplayState finishedCaseState = ReplayState(
      phase: ReplayPhase.waitingTester,
      queue: cur.queue,
      currentCaseIndex: cur.currentCaseIndex,
      currentStepIndex: executed,
      totalStepsInCase: runnableCount,
      currentStepLabel: runnableCount == 0
          ? 'Không có bước thao tác nào'
          : 'Hoàn tất $executed/$runnableCount bước',
      stepFailures: List<String>.unmodifiable(failures),
      newApiErrorCount: newApiErrs,
      newPayloadErrorCount: newPayloadErrs,
      outcomes: cur.outcomes,
      autoMode: _autoMode,
    );

    if (_autoMode) {
      final bool isClean = finishedCaseState.autoChecksClean;
      final SavedCaseStatus autoVerdict =
          isClean ? SavedCaseStatus.passed : SavedCaseStatus.failed;
      final String autoNote = isClean
          ? 'Tự động PASS ($executed/$runnableCount bước)'
          : ReplayApiAssertEvaluator.buildAutoFailureNote(
              failures: failures,
              newApiErrs: newApiErrs,
              newPayloadErrs: newPayloadErrs,
            );
      final Uint8List? failShot =
          isClean ? null : await _tryCaptureFailureScreenshot();
      await store.updateVerdict(
        id: testCase.id,
        status: autoVerdict,
        note: autoNote,
        appVersion: _readConfig?.call().appVersion ?? '',
        baselineFingerprints: isClean && testCase.apiFingerprints.isEmpty
            ? liveFingerprints
            : null,
      );
      if (token != _runToken) return;
      final List<ReplayCaseOutcome> nextOutcomes = <ReplayCaseOutcome>[
        ...cur.outcomes,
        ReplayCaseOutcome(
          testCase: testCase.copyWith(status: autoVerdict, lastNote: autoNote),
          verdict: autoVerdict,
          stepsExecuted: executed,
          stepsFailed: failures.length,
          newApiErrors: newApiErrs,
          newPayloadErrors: newPayloadErrs,
          note: autoNote,
          screenshotBytes: failShot,
        ),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (token != _runToken) return;
      await _advanceQueue(cur: finishedCaseState, nextOutcomes: nextOutcomes);
      return;
    }

    state.value = finishedCaseState;
  }

  /// Automatic Baseline Screen Map regression check on the final screen.
  /// If no baseline exists yet for this route and the run passed cleanly,
  /// auto-save the screen map so future runs automatically detect popup/UI drift.
  Future<void> _checkBaselineScreenMap({
    required List<String> failures,
  }) async {
    if (baselineStore == null) return;
    final String endRoute = recorder.currentRoute.trim();
    if (endRoute.isEmpty) return;
    final ScreenSnapshotModel? base = baselineStore!.getForRoute(endRoute);
    final ScreenSnapshotModel live = SemanticsHitTester.captureScreenSnapshot(
      route: endRoute,
      screenKey: endRoute,
      trigger: base == null ? 'auto_pass' : 'replay_verify',
    );
    if (base != null && base.trigger != 'auto_pass') {
      final ScreenMapDiffModel diff = ScreenMapDiffModel.compare(
        current: live,
        baseline: base,
      );
      if (diff.hasRegression) {
        if (diff.missingKeys.isNotEmpty) {
          final String preview = diff.missingKeys.take(4).join(', ');
          final String more = diff.missingKeys.length > 4
              ? ' (+${diff.missingKeys.length - 4})'
              : '';
          failures.add(
            'Map Key lệch Bản chuẩn ($endRoute): mất ${diff.missingKeys.length} Key ($preview$more)',
          );
        }
        if (diff.changedLabels.isNotEmpty) {
          final ScreenLabelChangeModel first = diff.changedLabels.first;
          failures.add(
            'Map Key lệch chữ ($endRoute): ${diff.changedLabels.length} mục (VD ${first.key}: "${first.baselineLabel}" -> "${first.currentLabel}")',
          );
        }
      }
    } else if (base == null && failures.isEmpty && live.keys.isNotEmpty) {
      await baselineStore!.saveBaseline(live);
    }
  }

  Future<Uint8List?> _tryCaptureFailureScreenshot() async {
    try {
      final ui.Image? img =
          await AutoTestScreenCapture.captureImage(pixelRatio: 1.5);
      if (img == null) return null;
      final ByteData? data =
          await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      return data?.buffer.asUint8List();
    } on Object {
      return null;
    }
  }
}
