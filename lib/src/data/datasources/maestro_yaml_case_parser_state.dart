part of 'maestro_yaml_case_parser.dart';

class _ParsedFlow {
  const _ParsedFlow({
    required this.title,
    required this.caseCode,
    required this.startRoute,
    required this.expected,
    required this.requiredRole,
    required this.envVariables,
    required this.steps,
  });

  final String title;
  final String caseCode;
  final String startRoute;
  final String expected;
  final String requiredRole;
  final Map<String, String> envVariables;
  final List<RecordedStepModel> steps;
}

class _MaestroFlowParserState {
  _MaestroFlowParserState({
    required this.filePath,
    required this.referencedFiles,
    required this.visitedPaths,
    required this.depth,
    required this.baseTime,
    required this.report,
  });

  final String filePath;
  final Map<String, String> referencedFiles;
  final Set<String> visitedPaths;
  final int depth;
  final DateTime baseTime;
  final MaestroParseReport report;

  String title = '';
  String caseCode = '';
  String startRoute = '/';
  String expected = '';
  String requiredRole = '';
  final Map<String, String> envVariables = <String, String>{};
  bool inHeader = true;
  bool inEnvBlock = false;
  int? blockIndent;
  final List<RecordedStepModel> steps = <RecordedStepModel>[];

  String? pendingCommand;
  String pendingId = '';
  String pendingText = '';
  String pendingFile = '';
  String pendingVarName = '';
  String pendingExpr = '';
  String pendingDirection = 'down';
  String pendingPoint = '';
  int? pendingIndex;
  String pendingPane = '';
  String pendingSwipePath = '';
  String pendingWhen = '';
  String pendingEndpoint = '';
  String pendingStatusCode = '';
  String pendingNotNull = '';
  String pendingNonEmpty = '';
  int pendingMaxScrolls = 5;
  bool pendingOptional = false;
  int pendingTimeoutMs = 0;
  double pendingTolerance = 0;
  bool pendingInRunFlowEnv = false;
  final Map<String, String> pendingRunFlowEnv = <String, String>{};

  void addStep({
    required RecordedActionType actionType,
    String semanticsId = '',
    String fallbackLabel = '',
    String textValue = '',
    String swipeDirection = '',
    String tapPointPercent = '',
    AssertRuleType assertRule = AssertRuleType.visible,
    String expectedValue = '',
    String note = '',
    bool optional = false,
    String variableName = '',
    int timeoutMs = 0,
    double tolerance = 0,
    int? matchIndex,
    String swipePane = '',
    String deviceFilter = '',
    String swipePath = '',
  }) {
    final int idx = steps.length + 1;
    steps.add(
      RecordedStepModel(
        stepIndex: idx,
        timestampIso:
            baseTime.add(Duration(milliseconds: idx * 100)).toIso8601String(),
        actionType: actionType,
        route: startRoute,
        semanticsId: semanticsId,
        fallbackLabel: fallbackLabel,
        textValue: textValue,
        missingTestId: !optional &&
            actionType == RecordedActionType.tap &&
            semanticsId.isEmpty,
        swipeDirection: swipeDirection,
        tapPointPercent: tapPointPercent,
        assertRule: assertRule,
        expectedValue: expectedValue,
        note: note,
        optional: optional,
        variableName: variableName,
        timeoutMs: timeoutMs,
        tolerance: tolerance,
        matchIndex: matchIndex,
        swipePane: swipePane,
        deviceFilter: deviceFilter,
        swipePath: swipePath,
      ),
    );
  }

  void inlineRunFlow(
    String targetRelPath, {
    Map<String, String> overrides = const <String, String>{},
  }) {
    if (targetRelPath.trim().isEmpty || depth >= 8) return;
    final String resolved = MaestroYamlCaseParser.resolveRelativePath(
      baseFilePath: filePath,
      relativePath: targetRelPath,
    );
    if (visitedPaths.contains(resolved)) return;
    final String? subContent = referencedFiles[resolved];
    if (subContent == null || subContent.trim().isEmpty) {
      report.missingSubflows.add(resolved);
      return;
    }

    final Set<String> nextVisited = <String>{...visitedPaths, resolved};
    final _ParsedFlow sub = _parseMaestroFlowInternal(
      yamlText: subContent,
      filePath: resolved,
      referencedFiles: referencedFiles,
      visitedPaths: nextVisited,
      depth: depth + 1,
      baseTime: baseTime,
      report: report,
    );
    for (final MapEntry<String, String> e in sub.envVariables.entries) {
      envVariables.putIfAbsent(e.key, () => e.value);
    }
    for (final MapEntry<String, String> e in overrides.entries) {
      envVariables[e.key] = e.value;
    }
    steps.addAll(sub.steps);
  }

  void resetPending() {
    pendingCommand = null;
    pendingId = '';
    pendingText = '';
    pendingFile = '';
    pendingVarName = '';
    pendingExpr = '';
    pendingDirection = 'down';
    pendingPoint = '';
    pendingIndex = null;
    pendingPane = '';
    pendingSwipePath = '';
    pendingWhen = '';
    pendingEndpoint = '';
    pendingStatusCode = '';
    pendingNotNull = '';
    pendingNonEmpty = '';
    pendingMaxScrolls = 5;
    pendingOptional = false;
    pendingTimeoutMs = 0;
    pendingTolerance = 0;
    pendingInRunFlowEnv = false;
    pendingRunFlowEnv.clear();
  }

  _ParsedFlow toResult() => _ParsedFlow(
        title: title,
        caseCode: caseCode,
        startRoute: startRoute,
        expected: expected,
        requiredRole: requiredRole,
        envVariables: envVariables,
        steps: steps,
      );
}
