part of 'maestro_yaml_case_parser.dart';

_ParsedFlow _parseMaestroFlowInternal({
  required String yamlText,
  required String filePath,
  required Map<String, String> referencedFiles,
  required Set<String> visitedPaths,
  required int depth,
  required DateTime baseTime,
  required MaestroParseReport report,
}) {
  final List<String> lines = yamlText.split(RegExp(r'\r?\n'));
  final _MaestroFlowParserState state = _MaestroFlowParserState(
    filePath: filePath,
    referencedFiles: referencedFiles,
    visitedPaths: visitedPaths,
    depth: depth,
    baseTime: baseTime,
    report: report,
  );

  for (final String rawLine in lines) {
    final String trimmed = rawLine.trim();
    if (trimmed.isEmpty) continue;

    if (trimmed.startsWith('#')) {
      _handleCommentLine(state, trimmed);
      continue;
    }

    if (trimmed == '---') {
      state.inHeader = false;
      state.inEnvBlock = false;
      state.flushPending();
      continue;
    }

    if (state.inHeader && _handleHeaderLine(state, rawLine, trimmed)) {
      continue;
    }

    if (trimmed.startsWith('- ')) {
      _handleCommandLine(state, trimmed.substring(2).trim());
      continue;
    }

    if (state.pendingCommand != null) {
      _handlePendingOptionLine(state, rawLine, trimmed);
    }
  }
  state.flushPending();
  return state.toResult();
}

void _handleCommentLine(_MaestroFlowParserState state, String trimmed) {
  final RegExpMatch? meta = _commentKeyValue.firstMatch(trimmed);
  if (meta == null) return;
  final String k = meta.group(1)!.toLowerCase();
  final String v = meta.group(2)!.trim();
  if (k == 'title' && state.title.isEmpty) state.title = v;
  if ((k == 'case' || k == 'case_code') && state.caseCode.isEmpty) {
    state.caseCode = v;
  }
  if ((k == 'route' || k == 'start_route') && v.isNotEmpty) {
    state.startRoute = v;
  }
  if (k == 'expected' && state.expected.isEmpty) state.expected = v;
  if ((k == 'role' || k == 'required_role') && state.requiredRole.isEmpty) {
    state.requiredRole = v;
  }
}

bool _handleHeaderLine(
  _MaestroFlowParserState state,
  String rawLine,
  String trimmed,
) {
  if (trimmed == 'env:') {
    state.inEnvBlock = true;
    return true;
  }
  if (state.inEnvBlock) {
    final bool isIndented = rawLine.startsWith(' ') || rawLine.startsWith('\t');
    if (!isIndented) {
      state.inEnvBlock = false;
    } else {
      final int colonIdx = trimmed.indexOf(':');
      if (colonIdx > 0) {
        final String k = trimmed.substring(0, colonIdx).trim();
        final String v = _unquote(trimmed.substring(colonIdx + 1));
        if (k.isNotEmpty) {
          state.envVariables[k] = v;
        }
      }
      return true;
    }
  }
  return false;
}

void _handleCommandLine(_MaestroFlowParserState state, String body) {
  state.flushPending();
  state.blockIndent = null;

  if (body == 'back' || body == 'pressKey: back') {
    state.addStep(
      actionType: RecordedActionType.tap,
      semanticsId: 'back',
      fallbackLabel: 'Quay lại',
      note: 'back',
    );
    return;
  }
  if (body == 'hideKeyboard') {
    state.addStep(actionType: RecordedActionType.dismissKeyboard);
    return;
  }
  if (body == 'scroll' || body.startsWith('scroll:')) {
    state.addStep(actionType: RecordedActionType.swipe, swipeDirection: 'down');
    return;
  }
  if (body == 'scrollUntilVisible:') {
    state.pendingCommand = 'scrollUntilVisible';
    return;
  }
  if (body.startsWith('swipe:')) {
    state.pendingCommand = 'swipe';
    return;
  }
  if (body == 'eraseText' || body.startsWith('eraseText:')) {
    state.addStep(
      actionType: RecordedActionType.input,
      textValue: '',
      note: 'eraseText',
    );
    return;
  }
  if (body == 'stopApp' ||
      body == 'launchApp' ||
      body == 'waitForAnimationToEnd' ||
      body.startsWith('launchApp:') ||
      body.startsWith('stopApp:')) {
    return;
  }
  if (body.startsWith('runFlow:')) {
    final String rest = _unquote(body.substring('runFlow:'.length));
    if (rest.isNotEmpty) {
      state.inlineRunFlow(rest);
    } else {
      state.pendingCommand = 'runFlow';
    }
    return;
  }
  for (final String blockCmd in const <String>[
    'captureVar',
    'assertFormula',
    'assertApiResponse',
    'assertApiPayload',
    'extendedWaitUntil',
  ]) {
    if (body.startsWith('$blockCmd:')) {
      state.pendingCommand = blockCmd;
      return;
    }
  }
  if (body.startsWith('inputText:') || body.startsWith('clearAndInputText:')) {
    final String prefix = body.startsWith('clearAndInputText:')
        ? 'clearAndInputText:'
        : 'inputText:';
    final String val = _unquote(body.substring(prefix.length));
    if (val.isNotEmpty) {
      state.addStep(actionType: RecordedActionType.input, textValue: val);
    }
    return;
  }
  if (body.startsWith('tapOn:')) {
    final String rest = body.substring('tapOn:'.length).trim();
    if (rest.isEmpty) {
      state.pendingCommand = 'tapOn';
    } else {
      _emitInlineTarget(
        rest: rest,
        actionType: RecordedActionType.tap,
        emit: state.addStep,
      );
    }
    return;
  }
  if (body.startsWith('assertVisible:')) {
    final String rest = body.substring('assertVisible:'.length).trim();
    if (rest.isEmpty) {
      state.pendingCommand = 'assertVisible';
    } else {
      _emitInlineTarget(
        rest: rest,
        actionType: RecordedActionType.assertPin,
        assertRule: AssertRuleType.visible,
        emit: state.addStep,
      );
    }
    return;
  }
  if (body.startsWith('assertNotVisible:')) {
    final String rest = body.substring('assertNotVisible:'.length).trim();
    if (rest.isEmpty) {
      state.pendingCommand = 'assertNotVisible';
    } else {
      _emitInlineTarget(
        rest: rest,
        actionType: RecordedActionType.assertPin,
        assertRule: AssertRuleType.notVisible,
        emit: state.addStep,
      );
    }
    return;
  }
  final String unknown = body.split(':').first.trim();
  if (unknown.isNotEmpty) state.report.ignoredCommands.add(unknown);
}
