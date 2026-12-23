import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_state.dart';

/// Result returned by [ReplayAuthGuard.prepareQueue].
class ReplayAuthPrepResult {
  const ReplayAuthPrepResult({
    required this.effectiveQueue,
    this.aborted = false,
    this.completedState,
    this.waitingLoginState,
  });

  final List<SavedTestCaseModel> effectiveQueue;
  final bool aborted;
  final ReplayState? completedState;
  final ReplayState? waitingLoginState;
}

/// Handles authentication preparation & login-first gating before
/// [InAppReplayEngine] runs a queue:
/// 1. Invokes host app's `onEnsureLoggedIn` when credentials are configured.
/// 2. Auto-prepends the saved `loginCaseId` flow if still logged out.
/// 3. Pauses cleanly (`waitingStartScreen` with [kLoginRequiredSentinel]) when
///    logged out with no login flow and auto-resumes once the Tester signs in.
class ReplayAuthGuard {
  const ReplayAuthGuard();

  static const String kLoginRequiredSentinel = '__LOGIN_REQUIRED__';

  /// Detects whether [testCase] performs its own login steps so the login
  /// guard never blocks dedicated auth/login flows.
  static bool caseIncludesLoginSteps(SavedTestCaseModel testCase) {
    final String meta =
        '${testCase.route} ${testCase.groupName} ${testCase.caseCode} ${testCase.title}'
            .toLowerCase();
    if (meta.contains('login') ||
        meta.contains('dang_nhap') ||
        meta.contains('đăng nhập') ||
        meta.contains('/auth')) {
      return true;
    }
    final int checkCount =
        testCase.steps.length < 6 ? testCase.steps.length : 6;
    for (var i = 0; i < checkCount; i++) {
      final RecordedStepModel s = testCase.steps[i];
      final String sig =
          '${s.route} ${s.semanticsId} ${s.fallbackLabel}'.toLowerCase();
      if (sig.contains('account_login') ||
          sig.contains('login_username') ||
          sig.contains('login_loginbtn') ||
          sig.contains('dang_nhap')) {
        return true;
      }
    }
    return false;
  }

  Future<ReplayAuthPrepResult> prepareQueue({
    required List<SavedTestCaseModel> cases,
    required AutoTestKitConfig? config,
    required AutoTestRuntimeSettings? settings,
    required TestAccountProfileModel? account,
    required List<SavedTestCaseModel> savedCases,
    required String currentRoute,
    required bool autoMode,
    required bool Function() isCancelled,
    required void Function(ReplayState next) onStateChange,
  }) async {
    final bool? isLoggedIn = config?.isLoggedInProvider?.call();

    // 1. Host-provided programmatic login / account switcher hook.
    if (config?.onEnsureLoggedIn != null &&
        account != null &&
        account.hasCredentials &&
        (isLoggedIn == null || !isLoggedIn)) {
      onStateChange(
        ReplayState(
          phase: ReplayPhase.running,
          queue: List<SavedTestCaseModel>.unmodifiable(cases),
          currentCaseIndex: 0,
          currentStepLabel: '🔐 Đang đảm bảo đăng nhập (${account.label})...',
          outcomes: const <ReplayCaseOutcome>[],
        ),
      );
      var loginOk = false;
      try {
        loginOk = await config!.onEnsureLoggedIn!(account);
      } on Object {
        loginOk = false;
      }
      if (isCancelled()) {
        return ReplayAuthPrepResult(effectiveQueue: cases, aborted: true);
      }
      final bool hasLoginFallback =
          (settings?.loginCaseId.trim() ?? '').isNotEmpty;
      if (!loginOk && !hasLoginFallback) {
        return ReplayAuthPrepResult(
          effectiveQueue: cases,
          aborted: true,
          completedState: ReplayState(
            phase: ReplayPhase.completed,
            queue: List<SavedTestCaseModel>.unmodifiable(cases),
            currentCaseIndex: 0,
            autoMode: autoMode,
            outcomes: <ReplayCaseOutcome>[
              ReplayCaseOutcome(
                testCase: cases.first,
                verdict: SavedCaseStatus.failed,
                stepsExecuted: 0,
                stepsFailed: 1,
                newApiErrors: 0,
                newPayloadErrors: 0,
                note:
                    'Đăng nhập tự động (${account.label}) thất bại — dừng sớm tránh chạy hụt ${cases.length} case',
              ),
            ],
          ),
        );
      }
    }

    // 2. Auto-prepend saved login case if still logged out & a loginCaseId is set.
    final bool stillLoggedOut = config?.isLoggedInProvider?.call() == false;
    final String loginId = settings?.loginCaseId.trim() ?? '';
    if (stillLoggedOut && loginId.isNotEmpty && cases.first.id != loginId) {
      for (final SavedTestCaseModel candidate in savedCases) {
        if (candidate.id == loginId) {
          return ReplayAuthPrepResult(
            effectiveQueue: <SavedTestCaseModel>[candidate, ...cases],
          );
        }
      }
    }

    // 3. Tester-safe Login Guard: pause cleanly & auto-resume once signed in.
    if (stillLoggedOut && !caseIncludesLoginSteps(cases.first)) {
      return ReplayAuthPrepResult(
        effectiveQueue: cases,
        aborted: true,
        waitingLoginState: ReplayState(
          phase: ReplayPhase.waitingStartScreen,
          queue: List<SavedTestCaseModel>.unmodifiable(cases),
          currentCaseIndex: 0,
          expectedStartRoute: kLoginRequiredSentinel,
          currentRoute: currentRoute,
          currentStepLabel:
              '🔐 Bạn chưa đăng nhập — hãy đăng nhập vào chi nhánh cần test (hoặc thêm Tài khoản trong ⚙ Kết nối). Vào Trang chủ là case tự chạy ngay!',
          outcomes: const <ReplayCaseOutcome>[],
          autoMode: autoMode,
        ),
      );
    }

    return ReplayAuthPrepResult(effectiveQueue: cases);
  }

  /// Polls up to 5 minutes until `isLoggedInProvider` turns `true`, then
  /// invokes [onLoggedIn] after a short settle delay.
  Future<void> watchForLoginThenStart({
    required bool Function() isCancelled,
    required bool Function() isStillWaiting,
    required bool? Function() readIsLoggedIn,
    required Future<void> Function() onLoggedIn,
  }) async {
    for (var i = 0; i < 750; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (isCancelled() || !isStillWaiting()) return;
      if (readIsLoggedIn() == true) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (isCancelled() || !isStillWaiting()) return;
        await onLoggedIn();
        return;
      }
    }
  }
}
