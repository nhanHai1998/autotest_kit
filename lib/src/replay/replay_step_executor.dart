import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_api_assert_evaluator.dart';
import 'replay_pointer_driver.dart';
import 'replay_target_resolver.dart';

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
        final ({String value, String? error}) labelRes = resolveDynamicText(
          raw: step.fallbackLabel,
          testCase: testCase,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
        );
        if (labelRes.error != null) {
          return step.optional ? null : labelRes.error;
        }
        final RecordedStepModel effectiveTap =
            labelRes.value == step.fallbackLabel
                ? step
                : step.copyWith(fallbackLabel: labelRes.value);
        final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
            await resolver.waitForStepPoint(
          step: effectiveTap,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: onHudStatus,
        );
        if (resolved.point == null) {
          if (step.optional) return null;
          return resolved.error ??
              'Không tìm thấy "${effectiveTap.semanticsId.isNotEmpty ? effectiveTap.semanticsId : effectiveTap.fallbackLabel}" trên màn hình';
        }
        onHudStatus(effectiveTap.humanAction);
        // Real pointer tap at the recorded in-widget spot (what the user did)
        // for local-% steps and explicit YAML `point:` steps.
        final bool useWidgetRelativeTap =
            effectiveTap.tapLocalPercent.isNotEmpty ||
            (effectiveTap.tapPointPercent.isNotEmpty &&
                effectiveTap.bounds == null);
        if (useWidgetRelativeTap) {
          await driver.dispatchTap(resolved.point!);
        } else {
          await driver.performTap(
            position: resolved.point!,
            semanticsOwner: resolved.item?.semanticsOwner,
            tapActionNodeId: resolved.item?.tapActionNodeId,
          );
        }
        return null;

      case RecordedActionType.input:
        final ({String value, String? error}) inputRes = resolveDynamicText(
          raw: step.textValue,
          testCase: testCase,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
          isMaskedPassword: step.masked,
        );
        if (inputRes.error != null) {
          return step.optional ? null : inputRes.error;
        }
        if (step.semanticsId.isNotEmpty || step.fallbackLabel.isNotEmpty) {
          final ({Offset? point, VisualKeyItem? item, String? error}) resolved =
              await resolver.waitForStepPoint(
            step: step,
            timeout: effectiveTimeout,
            isCancelled: isCancelled,
            onWaitingStatus: onHudStatus,
          );
          if (resolved.point == null) {
            if (step.optional) return null;
            return resolved.error ??
                'Không tìm thấy ô nhập "${step.semanticsId.isNotEmpty ? step.semanticsId : step.fallbackLabel}"';
          }
          onHudStatus(step.humanAction);
          await driver.performTap(
            position: resolved.point!,
            semanticsOwner: resolved.item?.semanticsOwner,
            tapActionNodeId: resolved.item?.tapActionNodeId,
          );
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        if (isCancelled()) return null;
        EditableTextState? editable = driver.findFocusedEditableText();
        for (var retry = 0; retry < 5 && editable == null; retry++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          if (isCancelled()) return null;
          editable = driver.findFocusedEditableText();
        }
        if (editable == null) {
          if (step.optional) return null;
          final String display = step.masked ? '***' : inputRes.value;
          return 'Không tìm thấy ô nhập đang focus cho "$display"';
        }
        final String text = inputRes.value;
        editable.userUpdateTextEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
          SelectionChangedCause.keyboard,
        );
        return null;

      case RecordedActionType.swipe:
        if (step.note.startsWith('scrollUntilVisible:')) {
          final int maxScrolls = int.tryParse(step.note.split(':').last) ?? 5;
          final ({String value, String? error}) lblRes = resolveDynamicText(
            raw: step.fallbackLabel,
            testCase: testCase,
            runtimeVars: runtimeVars,
            activeAccount: activeAccount,
          );
          final ({String value, String? error}) expRes = resolveDynamicText(
            raw: step.expectedValue,
            testCase: testCase,
            runtimeVars: runtimeVars,
            activeAccount: activeAccount,
          );
          final ({String value, String? error}) txtRes = resolveDynamicText(
            raw: step.textValue,
            testCase: testCase,
            runtimeVars: runtimeVars,
            activeAccount: activeAccount,
          );
          final RecordedStepModel resolvedScrollStep = step.copyWith(
            assertRule: AssertRuleType.visible,
            fallbackLabel:
                lblRes.error == null ? lblRes.value : step.fallbackLabel,
            expectedValue:
                expRes.error == null ? expRes.value : step.expectedValue,
            textValue: txtRes.error == null ? txtRes.value : step.textValue,
          );
          final String dir =
              step.swipeDirection.isNotEmpty ? step.swipeDirection : 'down';
          // Maestro direction DOWN means reveal lower content (swipe finger up).
          final String fingerDir = switch (dir.toLowerCase()) {
            'down' => 'up',
            'up' => 'down',
            'right' => 'left',
            'left' => 'right',
            _ => 'up',
          };
          for (var attempt = 0; attempt <= maxScrolls; attempt++) {
            final String? check = await resolver.verifyAssertStep(
              step: resolvedScrollStep,
              runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
                ...testCase.envVariables,
                ...runtimeVars,
              }),
              timeout: const Duration(milliseconds: 500),
              isCancelled: isCancelled,
              onWaitingStatus: (_) {},
            );
            if (check == null) return null;
            if (attempt < maxScrolls) {
              await driver.dispatchSwipe(
                fingerDir,
                pane: step.swipePane,
                verticalFraction: 0.24,
                preventFling: true,
              );
              await Future<void>.delayed(const Duration(milliseconds: 350));
            }
          }
          return step.optional
              ? null
              : 'Cuộn $maxScrolls lần vẫn không thấy "${resolvedScrollStep.semanticsId.isNotEmpty ? resolvedScrollStep.semanticsId : resolvedScrollStep.fallbackLabel}"';
        }
        await driver.dispatchSwipe(step.swipeDirection, pane: step.swipePane);
        return null;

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
        if (step.assertRule == AssertRuleType.apiResponse ||
            step.assertRule == AssertRuleType.apiPayload) {
          final String? apiErr = await apiAssertEvaluator.verifyApiAssertStep(
            step: step,
            timeout: effectiveTimeout,
            caseApiSeqBefore: caseApiSeqBefore,
            expectedNegativeApiSeqs: expectedNegativeApiSeqs,
            isCancelled: isCancelled,
          );
          return step.optional ? null : apiErr;
        }
        final ({String value, String? error}) expRes = resolveDynamicText(
          raw: step.expectedValue,
          testCase: testCase,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
        );
        if (expRes.error != null) return step.optional ? null : expRes.error;
        final ({String value, String? error}) txtRes = resolveDynamicText(
          raw: step.textValue,
          testCase: testCase,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
        );
        if (txtRes.error != null) return step.optional ? null : txtRes.error;
        final ({String value, String? error}) lblRes = resolveDynamicText(
          raw: step.fallbackLabel,
          testCase: testCase,
          runtimeVars: runtimeVars,
          activeAccount: activeAccount,
        );
        if (lblRes.error != null) return step.optional ? null : lblRes.error;
        final RecordedStepModel effectiveAssert = step.copyWith(
          expectedValue: expRes.value,
          textValue: txtRes.value,
          fallbackLabel: lblRes.value,
        );
        final String? assertErr = await resolver.verifyAssertStep(
          step: effectiveAssert,
          timeout: effectiveTimeout,
          isCancelled: isCancelled,
          onWaitingStatus: onHudStatus,
          runtimeVariables: Map<String, String>.unmodifiable(<String, String>{
            ...testCase.envVariables,
            ...runtimeVars,
          }),
        );
        return step.optional ? null : assertErr;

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
