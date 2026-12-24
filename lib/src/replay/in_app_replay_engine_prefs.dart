part of 'in_app_replay_engine.dart';

extension _InAppReplayEnginePrefs on InAppReplayEngine {
  void _wirePrefsPersistence() {
    void save() {
      final AutoTestKitConfig? cfg = _readConfig?.call();
      if (cfg == null || _applyingPrefs) return;
      unawaited(
        ReplayPrefsStore(cfg).save(
          ReplayPrefs(
            pace: pace.value,
            pauseOnFailure: pauseOnFailure.value,
            strictMatch: strictMatch.value,
          ),
        ),
      );
    }

    pace.addListener(save);
    pauseOnFailure.addListener(save);
    strictMatch.addListener(save);
  }

  Future<void> _loadPrefsOnce() async {
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    final AutoTestKitConfig? cfg = _readConfig?.call();
    if (cfg == null) return;
    final ReplayPrefs? saved = await ReplayPrefsStore(cfg).load();
    if (saved == null) return;
    _applyingPrefs = true;
    pace.value = saved.pace;
    pauseOnFailure.value = saved.pauseOnFailure;
    strictMatch.value = saved.strictMatch;
    _applyingPrefs = false;
  }

  Future<ReplayFailureChoice> _awaitFailureChoice({
    required String message,
    required int token,
  }) async {
    final Completer<ReplayFailureChoice> completer =
        Completer<ReplayFailureChoice>();
    _failureCompleter = completer;
    failureNotice.value = message;
    // Release the wait if the run is cancelled meanwhile.
    final Timer watchdog = Timer.periodic(
      const Duration(milliseconds: 300),
      (Timer t) {
        if (token != _runToken && !completer.isCompleted) {
          completer.complete(ReplayFailureChoice.stop);
        }
      },
    );
    try {
      return await completer.future;
    } finally {
      watchdog.cancel();
      _failureCompleter = null;
      failureNotice.value = '';
    }
  }

  /// Endpoint patterns of the assert steps that directly follow index [from]
  /// and expect the API to be rejected (`error`, `4xx`, `reject`, `>=400`).
  List<String> _expectedErrorEndpoints(
    List<RecordedStepModel> steps,
    int from,
  ) {
    final List<String> out = <String>[];
    for (var j = from; j < steps.length; j++) {
      final RecordedStepModel s = steps[j];
      if (s.actionType != RecordedActionType.assertPin) break;
      if (s.assertRule != AssertRuleType.apiResponse) continue;
      final String v = s.expectedValue.trim().toLowerCase();
      final int? code = int.tryParse(v);
      final bool expectsError = v == 'error' ||
          v == '4xx' ||
          v == 'false' ||
          v == 'reject' ||
          (code != null && code >= 400);
      if (expectsError && s.semanticsId.trim().isNotEmpty) {
        out.add(s.semanticsId.trim());
      }
    }
    return out;
  }

  bool _matchesExpectedEndpoint(RecordedApiEntryModel e, List<String> pats) {
    final String target = '${e.path} ${e.fullUrl}';
    for (final String p in pats) {
      if (target.contains(p)) return true;
      try {
        if (RegExp(p).hasMatch(target)) return true;
      } on Object {
        // not a regex
      }
    }
    return false;
  }

  ({String? message, int maxSeq}) _newApiFailure({
    required int afterSeq,
    List<String> expectedErrorEndpoints = const <String>[],
  }) {
    var maxSeq = afterSeq;
    RecordedApiEntryModel? bad;
    for (final RecordedApiEntryModel e in apiInspector.chronologicalEntries) {
      if (e.seq > maxSeq) maxSeq = e.seq;
      if (e.seq <= afterSeq || !e.hasApiError) continue;
      if (_expectedNegativeApiSeqs.contains(e.seq)) continue;
      if (_matchesExpectedEndpoint(e, expectedErrorEndpoints)) continue;
      bad ??= e;
    }
    if (bad == null) return (message: null, maxSeq: maxSeq);
    final String summary =
        bad.errorSummary.isNotEmpty ? ' · ${bad.errorSummary}' : '';
    return (
      message:
          'API lỗi: ${bad.method} ${bad.path} → ${bad.statusCode}$summary',
      maxSeq: maxSeq,
    );
  }
}
