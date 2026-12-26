import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'assert_rule_evaluator.dart';
import 'replay_api_assert_evaluator.dart';
import 'replay_pointer_driver.dart';
import 'replay_target_resolver.dart';
import 'step_condition_evaluator.dart';

part 'replay_step_executor_actions.dart';

/// Executes individual [RecordedStepModel] actions during on-device replay
/// (`tap`, `input`, `swipe`/`scrollUntilVisible`, `dismissKeyboard`,
/// `dismissOverlay`, `captureVar`, `assertPin`) and diagnoses screen baseline
/// regressions when a step cannot find its target.
class ReplayStepExecutor {
  const ReplayStepExecutor({
    required this.driver,
    required this.resolver,
    required this.apiAssertEvaluator,
    this.baselineStore,
  });

  final ReplayPointerDriver driver;
  final ReplayTargetResolver resolver;
  final ReplayApiAssertEvaluator apiAssertEvaluator;
  final BaselineScreenMapStore? baselineStore;

  /// Resolves `${PASSWORD}`, `${USERNAME}`, `${RUN_ID}`, and case/runtime
  /// variables in [raw].
  ({String value, String? error}) resolveDynamicText({
    required String raw,
    required SavedTestCaseModel testCase,
    required Map<String, String> runtimeVars,
    TestAccountProfileModel? activeAccount,
    bool isMaskedPassword = false,
  }) {
    final TestAccountProfileModel account = activeAccount ??
        const TestAccountProfileModel(id: 'empty', label: '');

    if (isMaskedPassword &&
        (raw.isEmpty || raw == '***' || raw == r'${PASSWORD}')) {
      if (account.password.isNotEmpty) {
        return (value: account.password, error: null);
      }
      final String? envPass = testCase.envVariables['PASSWORD'] ??
          testCase.envVariables['password'];
      if (envPass != null && envPass.isNotEmpty) {
        return (value: envPass, error: null);
      }
      return (
        value: '',
        error:
            'Thiếu mật khẩu (\${PASSWORD}) — hãy thêm/chọn Tài khoản kiểm thử trong Cài đặt trước khi chạy lại',
      );
    }

    final Map<String, String> combinedFallback = <String, String>{
      ...testCase.envVariables,
      ...runtimeVars,
    };
    final ({String resolved, List<String> missingVariables}) res =
        account.resolveTemplate(
      raw,
      fallbackVariables: combinedFallback,
    );
    if (res.missingVariables.isNotEmpty) {
      final String missingList =
          res.missingVariables.map((String v) => '\${$v}').join(', ');
      return (
        value: '',
        error:
            'Thiếu biến đăng nhập/môi trường $missingList — hãy cấu hình Tài khoản kiểm thử trong Cài đặt',
      );
    }
    return (value: res.resolved, error: null);
  }

  Future<String?> executeStep({
    required SavedTestCaseModel testCase,
    required RecordedStepModel step,
    required Duration defaultStepTimeout,
    required Map<String, String> runtimeVars,
    required int caseApiSeqBefore,
    required Set<int> expectedNegativeApiSeqs,
    required bool Function() isCancelled,
    required void Function(String label) onHudStatus,
    TestAccountProfileModel? activeAccount,
    bool forceSemanticsTap = false,
    int caseToastSeqBefore = 0,
  }) async {
    final String devFilter = step.deviceFilter.trim().toLowerCase();
    if (devFilter.isNotEmpty) {
      final Size logical = driver.logicalScreenSize();
      final bool isTablet = logical.shortestSide >= 600;
      if ((devFilter == 'phone' && isTablet) ||
          (devFilter == 'tablet' && !isTablet)) {
        return null;
      }
    }

    final Duration effectiveTimeout = step.timeoutMs > 0
        ? Duration(milliseconds: step.timeoutMs.clamp(400, 30000))
        : (step.optional
            ? const Duration(milliseconds: 1600)
            : defaultStepTimeout);

    switch (step.actionType) {
      case RecordedActionType.tap:
        return _executeTap(
          testCase: testCase,
          step: step,
          effectiveTimeout: effectiveTimeout,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
          isCancelled: isCancelled,
          onHudStatus: onHudStatus,
          forceSemanticsTap: forceSemanticsTap,
        );

      case RecordedActionType.input:
        return _executeInput(
          testCase: testCase,
          step: step,
          effectiveTimeout: effectiveTimeout,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
          isCancelled: isCancelled,
          onHudStatus: onHudStatus,
        );

      case RecordedActionType.swipe:
        return _executeSwipe(
          testCase: testCase,
          step: step,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
          isCancelled: isCancelled,
        );

      case RecordedActionType.dismissKeyboard:
        FocusManager.instance.primaryFocus?.unfocus();
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        return null;

      case RecordedActionType.dismissOverlay:
        // Never tap a blind recorded coordinate: on another screen size it may
        // land on the popup itself or on a real widget underneath. Only tap a
        // point verified to be an empty scrim.
        final Offset? pt = TopBarrierProbe.safeDismissPoint(
          preferred: driver.parsePercentPoint(step.tapPointPercent),
          screen: driver.logicalScreenSize(),
        );
        if (pt != null) await driver.dispatchTap(pt);
        return null;

      case RecordedActionType.captureVar:
        final ({String? value, String? error}) captured =
            await resolver.captureKeyValue(
          step: step,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: onHudStatus,
        );
        if (captured.error != null) {
          return step.optional ? null : captured.error;
        }
        if (step.variableName.isNotEmpty && captured.value != null) {
          runtimeVars[step.variableName] = captured.value!;
        }
        return null;

      case RecordedActionType.assertPin:
        return _executeAssertPin(
          testCase: testCase,
          step: step,
          effectiveTimeout: effectiveTimeout,
          runtimeVars: runtimeVars,
          caseApiSeqBefore: caseApiSeqBefore,
          caseToastSeqBefore: caseToastSeqBefore,
          expectedNegativeApiSeqs: expectedNegativeApiSeqs,
          activeAccount: activeAccount,
          isCancelled: isCancelled,
          onHudStatus: onHudStatus,
        );

      case RecordedActionType.routeChange:
      case RecordedActionType.bugMark:
        return null;
    }
  }

  /// Compares the live screen's Key map against the saved baseline for [route]
  /// when a tap/input step fails, surfacing possible popup/overlay obstruction.
  String diagnoseRouteMapDiff(String route) {
    if (baselineStore == null || route.isEmpty) return '';
    final ScreenSnapshotModel? base = baselineStore!.getForRoute(route);
    if (base == null) return '';
    final ScreenSnapshotModel live = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'replay_diag',
    );
    final ScreenMapDiffModel diff = ScreenMapDiffModel.compare(
      current: live,
      baseline: base,
    );
    final List<String> parts = <String>[];
    if (diff.addedKeys.isNotEmpty) {
      final String preview = diff.addedKeys.take(3).join(', ');
      parts.add('+${diff.addedKeys.length} key lạ: $preview');
    }
    if (diff.missingKeys.isNotEmpty) {
      final String preview = diff.missingKeys.take(3).join(', ');
      parts.add('thiếu ${diff.missingKeys.length} key: $preview');
    }
    if (parts.isEmpty) return '';
    return 'nghi bị popup/màn khác che — ${parts.join(', ')}';
  }

  static String generateRunId() {
    final DateTime now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(now.month)}${two(now.day)}${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }
}
