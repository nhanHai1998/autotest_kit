import 'dart:typed_data';

import 'package:autotest_kit/src/storage/storage_src.dart';

enum ReplayPhase { idle, waitingStartScreen, running, waitingTester, completed }

/// Summary of one replayed case in the current verification session.
class ReplayCaseOutcome {
  const ReplayCaseOutcome({
    required this.testCase,
    required this.verdict,
    required this.stepsExecuted,
    required this.stepsFailed,
    required this.newApiErrors,
    required this.newPayloadErrors,
    this.note = '',
    this.screenshotBytes,
  });

  final SavedTestCaseModel testCase;
  final SavedCaseStatus verdict;
  final int stepsExecuted;
  final int stepsFailed;
  final int newApiErrors;
  final int newPayloadErrors;
  final String note;

  /// Optional PNG screenshot captured automatically when an unattended run
  /// detects a failure so reports include visual evidence without re-running.
  final Uint8List? screenshotBytes;
}

/// Immutable snapshot of the live in-app replay state consumed by the HUD.
class ReplayState {
  const ReplayState({
    this.phase = ReplayPhase.idle,
    this.queue = const <SavedTestCaseModel>[],
    this.currentCaseIndex = 0,
    this.currentStepIndex = 0,
    this.totalStepsInCase = 0,
    this.currentStepLabel = '',
    this.expectedStartRoute = '',
    this.currentRoute = '',
    this.stepFailures = const <String>[],
    this.newApiErrorCount = 0,
    this.newPayloadErrorCount = 0,
    this.outcomes = const <ReplayCaseOutcome>[],
    this.autoMode = false,
  });

  final ReplayPhase phase;
  final List<SavedTestCaseModel> queue;
  final int currentCaseIndex;
  final int currentStepIndex;
  final int totalStepsInCase;
  final String currentStepLabel;
  final String expectedStartRoute;
  final String currentRoute;
  final List<String> stepFailures;
  final int newApiErrorCount;
  final int newPayloadErrorCount;
  final List<ReplayCaseOutcome> outcomes;
  final bool autoMode;

  SavedTestCaseModel? get currentCase =>
      (currentCaseIndex >= 0 && currentCaseIndex < queue.length)
          ? queue[currentCaseIndex]
          : null;

  bool get autoChecksClean =>
      stepFailures.isEmpty &&
      newApiErrorCount == 0 &&
      newPayloadErrorCount == 0;

  int get passedCount => outcomes
      .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.passed)
      .length;

  int get failedCount => outcomes
      .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.failed)
      .length;

  int get skippedCount => outcomes
      .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.untested)
      .length;
}
