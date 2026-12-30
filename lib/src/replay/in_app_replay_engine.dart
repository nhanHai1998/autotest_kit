import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_api_assert_evaluator.dart';
import 'replay_auth_guard.dart';
import 'replay_failure_choice.dart';
import 'replay_input_prompt.dart';
import 'replay_pace.dart';
import 'replay_prefs_store.dart';
import 'replay_pointer_driver.dart';
import 'replay_route_effect_guard.dart';
import 'replay_state.dart';
import 'replay_step_executor.dart';
import 'replay_target_resolver.dart';

export 'replay_state.dart';

part 'in_app_replay_engine_prefs.dart';
part 'in_app_replay_engine_queue.dart';
part 'in_app_replay_engine_route.dart';
part 'in_app_replay_engine_runner.dart';
part 'in_app_replay_engine_verify.dart';

/// Pure-Flutter on-device replay engine.
///
/// Orchestrates saved test-case queues, navigates automatically to the case's
/// starting screen (or guides QA cleanly if the route requires parameters),
/// delegates strict Semantics waiting & disambiguation to
/// [ReplayTargetResolver], and synthetic input injection to
/// [ReplayPointerDriver] — requiring ZERO PC, ZERO USB cable, and ZERO ADB.
class InAppReplayEngine {
  InAppReplayEngine({
    required this.recorder,
    required this.apiInspector,
    required this.store,
    this.baselineStore,
    AutoTestKitConfig Function()? readConfig,
    AutoTestRuntimeSettings Function()? readSettings,
  })  : _readConfig = readConfig,
        _readSettings = readSettings {
    _driver = ReplayPointerDriver(
      tapIndicator: tapIndicator,
      dispatchingPointer: dispatchingPointer,
    );
    _resolver = ReplayTargetResolver(driver: _driver);
    _wirePrefsPersistence();
    _apiAssertEvaluator = ReplayApiAssertEvaluator(apiInspector: apiInspector);
    _stepExecutor = ReplayStepExecutor(
      driver: _driver,
      resolver: _resolver,
      apiAssertEvaluator: _apiAssertEvaluator,
      baselineStore: baselineStore,
    );
  }

  final AutoTestActionRecorder recorder;
  final AutoTestApiInspector apiInspector;
  final SavedCasesStore store;
  final BaselineScreenMapStore? baselineStore;
  final AutoTestKitConfig Function()? _readConfig;
  final AutoTestRuntimeSettings Function()? _readSettings;

  final ValueNotifier<ReplayState> state =
      ValueNotifier<ReplayState>(const ReplayState());

  /// Current visual tap ripple coordinate painted on screen while replaying.
  final ValueNotifier<Offset?> tapIndicator = ValueNotifier<Offset?>(null);

  /// True while a synthetic pointer event is being dispatched so the Replay
  /// HUD automatically becomes pointer-transparent and never swallows taps.
  final ValueNotifier<bool> dispatchingPointer = ValueNotifier<bool>(false);

  /// Maximum duration to wait for a target Semantics Key / Label to appear
  /// before failing the step cleanly (never blindly tapping stale coordinates).
  Duration stepWaitTimeout = const Duration(seconds: 10);

  /// Extra pause after every step so testers can watch the run (`Nhanh` = 0).
  final ValueNotifier<ReplayPace> pace =
      ValueNotifier<ReplayPace>(ReplayPace.fast);

  /// When true the run freezes before the next step until resumed.
  final ValueNotifier<bool> paused = ValueNotifier<bool>(false);

  /// Freeze the run when a step fails so the tester can read the error and
  /// choose to retry, skip or stop (instead of the run racing past it).
  final ValueNotifier<bool> pauseOnFailure = ValueNotifier<bool>(true);

  /// Strict Key matching: act only when exactly one widget carries the Key.
  final ValueNotifier<bool> strictMatch = ValueNotifier<bool>(false);

  bool _prefsLoaded = false;
  bool _applyingPrefs = false;

  /// Non-empty while the run is frozen on a failed step (shown in the HUD).
  final ValueNotifier<String> failureNotice = ValueNotifier<String>('');

  /// Non-empty when a failed step's old item ID is gone, but live sibling items
  /// matching the generalized pattern exist on screen (enables 1-tap self-heal).
  final ValueNotifier<String> healSuggestionLabel = ValueNotifier<String>('');

  Completer<ReplayFailureChoice>? _failureCompleter;

  /// Non-null while replay is paused asking QA for an OTP / dynamic value.
  final ValueNotifier<ReplayInputPrompt?> pendingInputPrompt =
      ValueNotifier<ReplayInputPrompt?>(null);

  Completer<ReplayInputChoice>? _inputPromptCompleter;

  /// Completes the active manual-input prompt (called by the Replay HUD).
  void resolveInputPrompt(ReplayInputChoice choice) {
    final Completer<ReplayInputChoice>? c = _inputPromptCompleter;
    _inputPromptCompleter = null;
    pendingInputPrompt.value = null;
    if (c != null && !c.isCompleted) c.complete(choice);
  }

  late final ReplayPointerDriver _driver;
  late final ReplayTargetResolver _resolver;
  late final ReplayApiAssertEvaluator _apiAssertEvaluator;
  late final ReplayStepExecutor _stepExecutor;
  static const ReplayAuthGuard _authGuard = ReplayAuthGuard();

  SemanticsHandle? _semanticsHandle;
  int _runToken = 0;
  TestAccountProfileModel? _activeAccountOverride;
  bool _autoMode = false;
  final Map<String, String> _runtimeVars = <String, String>{};
  int _caseApiSeqBefore = 0;
  final Set<int> _expectedNegativeApiSeqs = <int>{};
  List<ApiFingerprintModel> _lastCapturedFingerprints =
      const <ApiFingerprintModel>[];
  bool _authAborted = false;
  _PendingForkRecord? _pendingForkRecord;

  /// Sentinel used in `ReplayState.expectedStartRoute` when the host app is
  /// currently logged out, no test account is configured, and the selected
  /// case does not include its own login steps.
  static const String kLoginRequiredSentinel =
      ReplayAuthGuard.kLoginRequiredSentinel;

  /// Remembers QA's last choice of unattended batch mode (`Chạy thông suốt`)
  /// inside `SavedCasesPage` without changing route return types.
  bool preferredAutoMode = false;

  bool get isActive => state.value.phase != ReplayPhase.idle;

  TestAccountProfileModel? get _currentAccount =>
      _activeAccountOverride ?? _readSettings?.call().activeTestAccount;

  /// Called by the HUD buttons to resolve a frozen failed step.
  void resolveFailure(ReplayFailureChoice choice) {
    final Completer<ReplayFailureChoice>? c = _failureCompleter;
    if (c != null && !c.isCompleted) c.complete(choice);
  }

  /// Starts replaying [cases] sequentially, pausing after each case to ask
  /// the Tester whether the feature behaves right or still has a bug.
  ///
  /// When the host app reports it is logged out (via `isLoggedInProvider`) or
  /// provides `onEnsureLoggedIn`, this automatically prepares the session
  /// using the selected [TestAccountProfileModel] (or prepends the saved
  /// `loginCaseId` flow) so batch suites run reliably across devices.
  Future<void> startQueue(
    List<SavedTestCaseModel> cases, {
    TestAccountProfileModel? accountOverride,
    bool? autoMode,
  }) =>
      _startQueue(
        cases,
        accountOverride: accountOverride,
        autoMode: autoMode,
      );

  /// Replays [prefixSteps] from [sourceCase] (step `1..N`), then automatically
  /// stops replay and starts live recording seeded with [prefixSteps] so QA
  /// can diverge from step N without repeating the opening actions.
  ///
  /// When [suffixSteps] is non-empty, stopping the recording automatically
  /// splices `[prefixSteps] + [newly recorded steps] + [suffixSteps]` into a
  /// single clean test case (Insert-Record mode).
  Future<void> replayUpToAndRecord({
    required SavedTestCaseModel sourceCase,
    required List<RecordedStepModel> prefixSteps,
    List<RecordedStepModel> suffixSteps = const <RecordedStepModel>[],
    String suggestedTitle = '',
    TestAccountProfileModel? accountOverride,
  }) =>
      _replayUpToAndRecord(
        sourceCase: sourceCase,
        prefixSteps: prefixSteps,
        suffixSteps: suffixSteps,
        suggestedTitle: suggestedTitle,
        accountOverride: accountOverride,
      );

  /// Re-runs the current case from step 1 (e.g. after Dev hot-reloads a fix).
  Future<void> rerunCurrent() => _rerunCurrent();

  /// Proceeds with running the current case immediately from whatever screen
  /// is open right now (used from `ReplayPhase.waitingStartScreen`).
  Future<void> continueFromCurrentScreen() => _continueFromCurrentScreen();

  /// Skips the current case while waiting for its starting screen.
  Future<void> skipWaitingCase() => _skipWaitingCase();

  /// Records Tester's verdict (`passed` / `failed` / `untested` for skip),
  /// persists it to [SavedCasesStore], and advances to the next case.
  Future<void> submitVerdict({
    required SavedCaseStatus verdict,
    String note = '',
  }) =>
      _submitVerdict(verdict: verdict, note: note);

  /// Stops replay immediately and hides the replay HUD.
  void stop() {
    _runToken++;
    paused.value = false;
    healSuggestionLabel.value = '';
    resolveFailure(ReplayFailureChoice.stop);
    resolveInputPrompt(const ReplayInputChoice.cancel());
    _activeAccountOverride = null;
    _pendingForkRecord = null;
    tapIndicator.value = null;
    dispatchingPointer.value = false;
    _releaseResources();
    state.value = const ReplayState();
  }

  /// Exposed for unit testing bracket & dot JSON path resolution
  /// (e.g. `vouchers[0].id`, `products[0].discountAmount`, `vouchers.0.id`).
  static Object? resolveJsonPath(Object? root, String path) =>
      ReplayApiAssertEvaluator.resolveJsonPath(root, path);

  void dispose() {
    stop();
    state.dispose();
    tapIndicator.dispose();
    dispatchingPointer.dispose();
    pendingInputPrompt.dispose();
  }
}

class _PendingForkRecord {
  const _PendingForkRecord({
    required this.sourceCase,
    required this.prefixSteps,
    required this.suffixSteps,
    required this.suggestedTitle,
  });

  final SavedTestCaseModel sourceCase;
  final List<RecordedStepModel> prefixSteps;
  final List<RecordedStepModel> suffixSteps;
  final String suggestedTitle;
}
