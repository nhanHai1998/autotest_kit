part of 'maestro_yaml_case_parser.dart';

extension _MaestroFlowParserFlusher on _MaestroFlowParserState {
  void flushPending() {
    if (pendingCommand == null) return;
    final String cmd = pendingCommand!;
    final String id = pendingId.trim();
    final String text = pendingText.trim();
    final String refFile = pendingFile.trim();
    final String varName = pendingVarName.trim();
    final String expr = pendingExpr.trim();
    final String direction = pendingDirection.trim().toLowerCase();
    final String point = pendingPoint.trim();
    final int? matchIdx = pendingIndex;
    final String pane = pendingPane.trim().toLowerCase();
    final String swipePath = pendingSwipePath.trim();
    final String whenFilter = pendingWhen.trim().toLowerCase();
    final String endpoint = pendingEndpoint.trim();
    final String statusCode = pendingStatusCode.trim();
    final String notNullFields = pendingNotNull.trim();
    final String nonEmptyFields = pendingNonEmpty.trim();
    final int maxScrolls = pendingMaxScrolls;
    final bool isOptional = pendingOptional;
    final int timeoutMs = pendingTimeoutMs;
    final double tolerance = pendingTolerance;
    final Map<String, String> runFlowEnv =
        Map<String, String>.from(pendingRunFlowEnv);

    resetPending();

    if (cmd == 'runFlow') {
      if (refFile.isNotEmpty) inlineRunFlow(refFile, overrides: runFlowEnv);
      return;
    }
    if (cmd == 'assertApiResponse' && endpoint.isNotEmpty) {
      addStep(
        actionType: RecordedActionType.assertPin,
        semanticsId: endpoint,
        assertRule: AssertRuleType.apiResponse,
        expectedValue: statusCode,
        note: notNullFields.isNotEmpty ? 'notNull:$notNullFields' : '',
        optional: isOptional,
        timeoutMs: timeoutMs,
        deviceFilter: whenFilter,
      );
      return;
    }
    if (cmd == 'assertApiPayload' && endpoint.isNotEmpty) {
      final List<String> checks = <String>[
        if (notNullFields.isNotEmpty) 'notNull:$notNullFields',
        if (nonEmptyFields.isNotEmpty) 'nonEmpty:$nonEmptyFields',
      ];
      addStep(
        actionType: RecordedActionType.assertPin,
        semanticsId: endpoint,
        assertRule: AssertRuleType.apiPayload,
        expectedValue: checks.join(';'),
        optional: isOptional,
        timeoutMs: timeoutMs,
        deviceFilter: whenFilter,
      );
      return;
    }
    if (cmd == 'captureVar' && varName.isNotEmpty && id.isNotEmpty) {
      addStep(
        actionType: RecordedActionType.captureVar,
        semanticsId: id,
        fallbackLabel: text,
        variableName: varName,
        optional: isOptional,
        timeoutMs: timeoutMs,
        matchIndex: matchIdx,
        deviceFilter: whenFilter,
      );
      return;
    }
    if (cmd == 'assertFormula' && id.isNotEmpty && expr.isNotEmpty) {
      addStep(
        actionType: RecordedActionType.assertPin,
        semanticsId: id,
        fallbackLabel: text,
        assertRule: AssertRuleType.formula,
        expectedValue: expr,
        tolerance: tolerance,
        optional: isOptional,
        timeoutMs: timeoutMs,
        matchIndex: matchIdx,
        deviceFilter: whenFilter,
      );
      return;
    }
    _flushUiCommand(
      cmd: cmd,
      id: id,
      text: text,
      direction: direction,
      point: point,
      matchIdx: matchIdx,
      pane: pane,
      swipePath: swipePath,
      whenFilter: whenFilter,
      maxScrolls: maxScrolls,
      isOptional: isOptional,
      timeoutMs: timeoutMs,
    );
  }

  void _flushUiCommand({
    required String cmd,
    required String id,
    required String text,
    required String direction,
    required String point,
    required int? matchIdx,
    required String pane,
    required String swipePath,
    required String whenFilter,
    required int maxScrolls,
    required bool isOptional,
    required int timeoutMs,
  }) {
    if (cmd == 'tapOn' && (id.isNotEmpty || text.isNotEmpty || point.isNotEmpty)) {
      addStep(
        actionType: RecordedActionType.tap,
        semanticsId: id,
        fallbackLabel: text,
        tapPointPercent: point,
        optional: isOptional,
        timeoutMs: timeoutMs,
        matchIndex: matchIdx,
        deviceFilter: whenFilter,
      );
    } else if ((cmd == 'assertVisible' || cmd == 'extendedWaitUntil') &&
        (id.isNotEmpty || text.isNotEmpty)) {
      addStep(
        actionType: RecordedActionType.assertPin,
        semanticsId: id,
        fallbackLabel: text,
        assertRule: AssertRuleType.visible,
        expectedValue: text,
        optional: isOptional,
        timeoutMs: timeoutMs,
        matchIndex: matchIdx,
        deviceFilter: whenFilter,
      );
    } else if (cmd == 'scrollUntilVisible' &&
        (id.isNotEmpty || text.isNotEmpty)) {
      addStep(
        actionType: RecordedActionType.swipe,
        semanticsId: id,
        fallbackLabel: text,
        swipeDirection: direction.isNotEmpty ? direction : 'down',
        swipePane: pane,
        optional: isOptional,
        timeoutMs: timeoutMs,
        deviceFilter: whenFilter,
        note: 'scrollUntilVisible:${maxScrolls.clamp(1, 20)}',
      );
    } else if (cmd == 'swipe') {
      addStep(
        actionType: RecordedActionType.swipe,
        swipeDirection: direction.isNotEmpty ? direction : 'up',
        swipePane: pane,
        swipePath: swipePath,
        optional: isOptional,
        deviceFilter: whenFilter,
      );
    } else if (cmd == 'assertNotVisible' &&
        (id.isNotEmpty || text.isNotEmpty)) {
      addStep(
        actionType: RecordedActionType.assertPin,
        semanticsId: id,
        fallbackLabel: text,
        assertRule: AssertRuleType.notVisible,
        expectedValue: text,
        optional: isOptional,
        timeoutMs: timeoutMs,
        matchIndex: matchIdx,
        deviceFilter: whenFilter,
      );
    }
  }
}
