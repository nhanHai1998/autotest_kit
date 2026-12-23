import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// What the parser could NOT turn into replayable steps. Surfaced to QA so a
/// case never looks "passed" while silently missing assertions.
class MaestroParseReport {
  MaestroParseReport();

  /// Top-level commands that are not supported (e.g. `captureId`, `repeat`).
  final Set<String> ignoredCommands = <String>{};

  /// Unsupported options of supported commands (e.g. `assertApiResponse.equalsText`).
  final Set<String> ignoredOptions = <String>{};

  /// `runFlow` targets whose file content was not available (not inlined).
  final Set<String> missingSubflows = <String>{};

  bool get hasWarnings =>
      ignoredCommands.isNotEmpty ||
      ignoredOptions.isNotEmpty ||
      missingSubflows.isNotEmpty;

  /// Human readable (Vietnamese) one-line-per-issue summary.
  List<String> describe() => <String>[
        for (final String c in ignoredCommands) 'Lệnh chưa hỗ trợ, bị bỏ qua: $c',
        for (final String o in ignoredOptions) 'Tuỳ chọn chưa hỗ trợ, bị bỏ qua: $o',
        for (final String f in missingSubflows)
          'Thiếu file subflow (runFlow không được chạy): $f',
      ];
}

/// Result of [MaestroYamlCaseParser.parseWithReport].
class MaestroParseResult {
  const MaestroParseResult({required this.caseModel, required this.report});

  final SavedTestCaseModel? caseModel;
  final MaestroParseReport report;
}

/// Lightweight zero-dependency parser that turns Maestro `.yaml`/`.yml` flow
/// files (from GitLab/GitHub or build-time bundles) into executable
/// [SavedTestCaseModel] instances for the on-device `InAppReplayEngine`.
///
/// Supports:
/// - Metadata comments: `# Title:`, `# Case:`, `# Route:`, `# Expected:`, `# Role:`
/// - Header `env:` default variables
/// - Recursive `runFlow:` inlining via [referencedFiles] (e.g. `../../subflows/...`)
/// - `tapOn`, `inputText`, `assertVisible`, `assertNotVisible`, `extendedWaitUntil`
/// - `captureVar` (`name`, `id`) & `assertFormula` (`id`, `expr`, `tolerance`)
/// - `optional: true`, `timeout: <ms>`, `back` / `pressKey: back`, `scroll`, `hideKeyboard`
/// - 2-level group extraction (`flows/<submodule>/<feature>/file.yaml` -> `<submodule>/<feature>`)
class MaestroYamlCaseParser {
  const MaestroYamlCaseParser._();

  static final RegExp _commentKeyValue = RegExp(
    r'^#\s*(title|case|case_code|route|start_route|expected|role|required_role)\s*:\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp _inlineIdPattern = RegExp(
    r'''id\s*:\s*["']?([^"',}\s]+)["']?''',
  );
  static final RegExp _inlineTextPattern = RegExp(
    r'''text\s*:\s*["']([^"']+)["']''',
  );

  /// Parses a Maestro YAML flow string into a [SavedTestCaseModel].
  /// Returns `null` if no replayable actions are found.
  ///
  /// Pass [referencedFiles] (normalized repo-relative path -> YAML content) to
  /// automatically inline nested `runFlow:` calls (such as `../../subflows/...`).
  static SavedTestCaseModel? parse({
    required String yamlText,
    required String filePath,
    Map<String, String> referencedFiles = const <String, String>{},
  }) {
    return parseWithReport(
      yamlText: yamlText,
      filePath: filePath,
      referencedFiles: referencedFiles,
    ).caseModel;
  }

  /// Same as [parse] but also reports every command / option / subflow that
  /// was dropped, so callers can warn QA instead of failing silently.
  static MaestroParseResult parseWithReport({
    required String yamlText,
    required String filePath,
    Map<String, String> referencedFiles = const <String, String>{},
  }) {
    final MaestroParseReport report = MaestroParseReport();
    final DateTime baseTime = DateTime.now();
    final Map<String, String> normalizedRefs = <String, String>{};
    for (final MapEntry<String, String> e in referencedFiles.entries) {
      normalizedRefs[_normalizePath(e.key)] = e.value;
    }

    final _ParsedFlow parsed = _parseInternal(
      yamlText: yamlText,
      filePath: _normalizePath(filePath),
      referencedFiles: normalizedRefs,
      visitedPaths: <String>{_normalizePath(filePath)},
      depth: 0,
      baseTime: baseTime,
      report: report,
    );

    if (parsed.steps.isEmpty) {
      return MaestroParseResult(caseModel: null, report: report);
    }

    // Re-index steps sequentially 1..N after inlining any runFlow subflows.
    final List<RecordedStepModel> indexedSteps = <RecordedStepModel>[];
    for (var i = 0; i < parsed.steps.length; i++) {
      indexedSteps.add(parsed.steps[i].copyWith(stepIndex: i + 1));
    }

    final String fileName = _fileStem(filePath);
    final String groupName = extractGroupName(filePath);
    final SavedTestCaseModel model = SavedTestCaseModel(
      id: 'git_${_slug(filePath)}',
      caseCode: parsed.caseCode.isNotEmpty
          ? parsed.caseCode
          : fileName.toUpperCase(),
      title: parsed.title.isNotEmpty ? parsed.title : _humanizeName(fileName),
      expectedResult: parsed.expected,
      createdAtIso: baseTime.toIso8601String(),
      steps: List<RecordedStepModel>.unmodifiable(indexedSteps),
      route: parsed.startRoute,
      sourcePath: filePath,
      groupName: groupName,
      envVariables: Map<String, String>.unmodifiable(parsed.envVariables),
      requiredRole: parsed.requiredRole,
    );
    return MaestroParseResult(caseModel: model, report: report);
  }

  /// Resolves a relative path (e.g. `../../subflows/dismiss.yaml`) against
  /// [baseFilePath] (e.g. `flows/product/product_management/01.yaml`).
  static String resolveRelativePath({
    required String baseFilePath,
    required String relativePath,
  }) {
    final String rel = relativePath.trim().replaceAll('\\', '/');
    if (rel.startsWith('/')) {
      return _normalizePath(rel.substring(1));
    }
    final List<String> baseParts = _normalizePath(baseFilePath).split('/');
    if (baseParts.isNotEmpty) {
      baseParts.removeLast(); // Drop file name, keep directory segments.
    }
    final List<String> combined = <String>[...baseParts, ...rel.split('/')];
    final List<String> stack = <String>[];
    for (final String seg in combined) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (stack.isNotEmpty) stack.removeLast();
      } else {
        stack.add(seg);
      }
    }
    return stack.join('/');
  }

  /// Extracts a clean group label from a flow path:
  /// - `flows/product/product_management/01.yaml` -> `product/product_management`
  /// - `flows/voucher/01.yaml` -> `voucher`
  /// - `01.yaml` -> `git`
  static String extractGroupName(String path) {
    final List<String> segs = _normalizePath(path)
        .split('/')
        .where((String s) => s.isNotEmpty)
        .toList();
    if (segs.length <= 1) return 'git';
    // Drop filename.
    final List<String> dirs = segs.sublist(0, segs.length - 1);
    // Drop leading 'flows' root container if present.
    final List<String> trimmed =
        dirs.isNotEmpty && dirs.first.toLowerCase() == 'flows'
            ? dirs.sublist(1)
            : dirs;
    if (trimmed.isEmpty) return 'git';
    if (trimmed.length >= 2) {
      return '${trimmed[trimmed.length - 2]}/${trimmed.last}';
    }
    return trimmed.last;
  }

  static _ParsedFlow _parseInternal({
    required String yamlText,
    required String filePath,
    required Map<String, String> referencedFiles,
    required Set<String> visitedPaths,
    required int depth,
    required DateTime baseTime,
    required MaestroParseReport report,
  }) {
    final List<String> lines = yamlText.split(RegExp(r'\r?\n'));
    String title = '';
    String caseCode = '';
    String startRoute = '/';
    String expected = '';
    String requiredRole = '';
    final Map<String, String> envVariables = <String, String>{};
    var inHeader = true;
    var inEnvBlock = false;
    int? blockIndent;

    final List<RecordedStepModel> steps = <RecordedStepModel>[];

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
        ),
      );
    }

    void inlineRunFlow(
      String targetRelPath, {
      Map<String, String> overrides = const <String, String>{},
    }) {
      if (targetRelPath.trim().isEmpty || depth >= 8) return;
      final String resolved = resolveRelativePath(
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
      final _ParsedFlow sub = _parseInternal(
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

      if (cmd == 'runFlow') {
        if (refFile.isNotEmpty) {
          inlineRunFlow(refFile, overrides: runFlowEnv);
        }
        return;
      }
      if (cmd == 'assertApiResponse') {
        if (endpoint.isNotEmpty) {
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
        }
        return;
      }
      if (cmd == 'assertApiPayload') {
        if (endpoint.isNotEmpty) {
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
        }
        return;
      }
      if (cmd == 'captureVar') {
        if (varName.isNotEmpty && id.isNotEmpty) {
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
        }
        return;
      }
      if (cmd == 'assertFormula') {
        if (id.isNotEmpty && expr.isNotEmpty) {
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
        }
        return;
      }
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

    for (final String rawLine in lines) {
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      if (trimmed.startsWith('#')) {
        final RegExpMatch? meta = _commentKeyValue.firstMatch(trimmed);
        if (meta != null) {
          final String k = meta.group(1)!.toLowerCase();
          final String v = meta.group(2)!.trim();
          if (k == 'title' && title.isEmpty) title = v;
          if ((k == 'case' || k == 'case_code') && caseCode.isEmpty) {
            caseCode = v;
          }
          if ((k == 'route' || k == 'start_route') && v.isNotEmpty) {
            startRoute = v;
          }
          if (k == 'expected' && expected.isEmpty) expected = v;
          if ((k == 'role' || k == 'required_role') && requiredRole.isEmpty) {
            requiredRole = v;
          }
        }
        continue;
      }

      if (trimmed == '---') {
        inHeader = false;
        inEnvBlock = false;
        flushPending();
        continue;
      }

      if (inHeader) {
        if (trimmed == 'env:') {
          inEnvBlock = true;
          continue;
        }
        if (inEnvBlock) {
          final bool isIndented =
              rawLine.startsWith(' ') || rawLine.startsWith('\t');
          if (!isIndented) {
            inEnvBlock = false;
          } else {
            final int colonIdx = trimmed.indexOf(':');
            if (colonIdx > 0) {
              final String k = trimmed.substring(0, colonIdx).trim();
              final String v = _unquote(trimmed.substring(colonIdx + 1));
              if (k.isNotEmpty) {
                envVariables[k] = v;
              }
            }
            continue;
          }
        }
      }

      if (trimmed.startsWith('- ')) {
        flushPending();
        blockIndent = null;
        final String body = trimmed.substring(2).trim();

        if (body == 'back' || body == 'pressKey: back') {
          addStep(
            actionType: RecordedActionType.tap,
            semanticsId: 'back',
            fallbackLabel: 'Quay lại',
            note: 'back',
          );
          continue;
        }
        if (body == 'hideKeyboard') {
          addStep(actionType: RecordedActionType.dismissKeyboard);
          continue;
        }
        if (body == 'scroll' || body.startsWith('scroll:')) {
          addStep(
            actionType: RecordedActionType.swipe,
            swipeDirection: 'down',
          );
          continue;
        }
        if (body == 'scrollUntilVisible:') {
          pendingCommand = 'scrollUntilVisible';
          continue;
        }
        if (body.startsWith('swipe:')) {
          pendingCommand = 'swipe';
          continue;
        }
        if (body == 'eraseText' || body.startsWith('eraseText:')) {
          addStep(
            actionType: RecordedActionType.input,
            textValue: '',
            note: 'eraseText',
          );
          continue;
        }
        if (body == 'stopApp' ||
            body == 'launchApp' ||
            body == 'waitForAnimationToEnd' ||
            body.startsWith('launchApp:') ||
            body.startsWith('stopApp:')) {
          continue;
        }
        if (body.startsWith('runFlow:')) {
          final String rest = _unquote(body.substring('runFlow:'.length));
          if (rest.isNotEmpty) {
            inlineRunFlow(rest);
          } else {
            pendingCommand = 'runFlow';
          }
          continue;
        }
        if (body.startsWith('captureVar:')) {
          pendingCommand = 'captureVar';
          continue;
        }
        if (body.startsWith('assertFormula:')) {
          pendingCommand = 'assertFormula';
          continue;
        }
        if (body.startsWith('assertApiResponse:')) {
          pendingCommand = 'assertApiResponse';
          continue;
        }
        if (body.startsWith('assertApiPayload:')) {
          pendingCommand = 'assertApiPayload';
          continue;
        }
        if (body.startsWith('inputText:') ||
            body.startsWith('clearAndInputText:')) {
          final String prefix = body.startsWith('clearAndInputText:')
              ? 'clearAndInputText:'
              : 'inputText:';
          final String val = _unquote(body.substring(prefix.length));
          if (val.isNotEmpty) {
            addStep(
              actionType: RecordedActionType.input,
              textValue: val,
            );
          }
          continue;
        }
        if (body.startsWith('tapOn:')) {
          final String rest = body.substring('tapOn:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'tapOn';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.tap,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('assertVisible:')) {
          final String rest = body.substring('assertVisible:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'assertVisible';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.assertPin,
              assertRule: AssertRuleType.visible,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('assertNotVisible:')) {
          final String rest =
              body.substring('assertNotVisible:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'assertNotVisible';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.assertPin,
              assertRule: AssertRuleType.notVisible,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('extendedWaitUntil:')) {
          pendingCommand = 'extendedWaitUntil';
          continue;
        }
        final String unknown = body.split(':').first.trim();
        if (unknown.isNotEmpty) report.ignoredCommands.add(unknown);
        continue;
      }

      if (pendingCommand != null) {
        if (pendingCommand == 'runFlow') {
          if (trimmed.startsWith('file:')) {
            pendingInRunFlowEnv = false;
            pendingFile = _unquote(trimmed.substring('file:'.length));
          } else if (trimmed == 'env:') {
            pendingInRunFlowEnv = true;
          } else if (pendingInRunFlowEnv) {
            final int colonIdx = trimmed.indexOf(':');
            if (colonIdx > 0) {
              final String k = trimmed.substring(0, colonIdx).trim();
              final String v = _unquote(trimmed.substring(colonIdx + 1));
              if (k.isNotEmpty) pendingRunFlowEnv[k] = v;
            }
          }
          continue;
        }

        if (trimmed.startsWith('id:')) {
          pendingId = _unquote(trimmed.substring(3));
        } else if (trimmed.startsWith('text:')) {
          pendingText = _unquote(trimmed.substring(5));
        } else if (trimmed.startsWith('name:')) {
          pendingVarName = _unquote(trimmed.substring(5));
        } else if (trimmed.startsWith('expr:')) {
          pendingExpr = _unquote(trimmed.substring(5));
        } else if (trimmed.startsWith('optional:')) {
          final String val = _unquote(trimmed.substring(9)).toLowerCase();
          pendingOptional = val == 'true' || val == 'yes' || val == '1';
        } else if (trimmed.startsWith('timeout:')) {
          pendingTimeoutMs = int.tryParse(_unquote(trimmed.substring(8))) ?? 0;
        } else if (trimmed.startsWith('direction:')) {
          pendingDirection =
              _unquote(trimmed.substring('direction:'.length)).toLowerCase();
        } else if (trimmed.startsWith('point:')) {
          pendingPoint = _unquote(trimmed.substring('point:'.length));
        } else if (trimmed.startsWith('index:')) {
          pendingIndex = int.tryParse(_unquote(trimmed.substring('index:'.length)));
        } else if (trimmed.startsWith('pane:')) {
          pendingPane = _unquote(trimmed.substring('pane:'.length)).toLowerCase();
        } else if (trimmed.startsWith('when:')) {
          pendingWhen = _unquote(trimmed.substring('when:'.length)).toLowerCase();
        } else if (trimmed.startsWith('endpoint:')) {
          pendingEndpoint = _unquote(trimmed.substring('endpoint:'.length));
        } else if (trimmed.startsWith('statusCode:')) {
          pendingStatusCode = _unquote(trimmed.substring('statusCode:'.length));
        } else if (trimmed.startsWith('notNull:')) {
          pendingNotNull = _unquote(trimmed.substring('notNull:'.length));
        } else if (trimmed.startsWith('nonEmpty:')) {
          pendingNonEmpty = _unquote(trimmed.substring('nonEmpty:'.length));
        } else if (trimmed.startsWith('maxScrolls:')) {
          pendingMaxScrolls =
              int.tryParse(_unquote(trimmed.substring('maxScrolls:'.length))) ??
                  5;
        } else if (trimmed.startsWith('tolerance:')) {
          pendingTolerance =
              double.tryParse(_unquote(trimmed.substring(10))) ?? 0;
        } else if (trimmed.startsWith('visible:')) {
          final String rest = trimmed.substring('visible:'.length).trim();
          if (rest.isNotEmpty) {
            final RegExpMatch? idMatch = _inlineIdPattern.firstMatch(rest);
            if (idMatch != null) {
              pendingId = idMatch.group(1)!.trim();
            } else {
              pendingText = _unquote(rest);
            }
          }
        } else {
          final int indent = rawLine.length - rawLine.trimLeft().length;
          blockIndent ??= indent;
          final RegExpMatch? key =
              RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:').firstMatch(trimmed);
          final bool isApiAssert = pendingCommand == 'assertApiResponse' ||
              pendingCommand == 'assertApiPayload';
          if (isApiAssert && key != null && indent == blockIndent) {
            report.ignoredOptions.add('${pendingCommand!}.${key.group(1)}');
          }
        }
      }
    }
    flushPending();

    return _ParsedFlow(
      title: title,
      caseCode: caseCode,
      startRoute: startRoute,
      expected: expected,
      requiredRole: requiredRole,
      envVariables: envVariables,
      steps: steps,
    );
  }

  static void _emitInlineTarget({
    required String rest,
    required RecordedActionType actionType,
    AssertRuleType assertRule = AssertRuleType.visible,
    required void Function({
      required RecordedActionType actionType,
      String semanticsId,
      String fallbackLabel,
      String textValue,
      String swipeDirection,
      AssertRuleType assertRule,
      String expectedValue,
      String note,
      bool optional,
      String variableName,
      int timeoutMs,
      double tolerance,
    }) emit,
  }) {
    final RegExpMatch? idMatch = _inlineIdPattern.firstMatch(rest);
    final RegExpMatch? textMatch = _inlineTextPattern.firstMatch(rest);
    if (idMatch != null || textMatch != null) {
      final String id = idMatch?.group(1)?.trim() ?? '';
      final String text = textMatch?.group(1)?.trim() ?? '';
      emit(
        actionType: actionType,
        semanticsId: id,
        fallbackLabel: text,
        assertRule: assertRule,
        expectedValue:
            actionType == RecordedActionType.assertPin ? text : '',
      );
      return;
    }
    final String literal = _unquote(rest);
    if (literal.isNotEmpty) {
      emit(
        actionType: actionType,
        fallbackLabel: literal,
        assertRule: assertRule,
        expectedValue:
            actionType == RecordedActionType.assertPin ? literal : '',
      );
    }
  }

  static String _normalizePath(String raw) =>
      raw.trim().replaceAll('\\', '/').replaceFirst(RegExp(r'^\./'), '');

  static String _unquote(String raw) {
    String s = raw.trim();
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      s = s.substring(1, s.length - 1);
    }
    return s.trim();
  }

  static String _fileStem(String path) {
    final String name = _normalizePath(path).split('/').last;
    final int dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  static String _humanizeName(String stem) {
    return stem
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _slug(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}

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
