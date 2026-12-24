part of 'maestro_yaml_case_parser.dart';

void _handlePendingOptionLine(
  _MaestroFlowParserState state,
  String rawLine,
  String trimmed,
) {
  if (state.pendingCommand == 'runFlow') {
    if (trimmed.startsWith('file:')) {
      state.pendingInRunFlowEnv = false;
      state.pendingFile = _unquote(trimmed.substring('file:'.length));
    } else if (trimmed == 'env:') {
      state.pendingInRunFlowEnv = true;
    } else if (state.pendingInRunFlowEnv) {
      final int colonIdx = trimmed.indexOf(':');
      if (colonIdx > 0) {
        final String k = trimmed.substring(0, colonIdx).trim();
        final String v = _unquote(trimmed.substring(colonIdx + 1));
        if (k.isNotEmpty) state.pendingRunFlowEnv[k] = v;
      }
    }
    return;
  }

  if (trimmed.startsWith('id:')) {
    state.pendingId = _unquote(trimmed.substring(3));
  } else if (trimmed.startsWith('text:')) {
    state.pendingText = _unquote(trimmed.substring(5));
  } else if (trimmed.startsWith('name:')) {
    state.pendingVarName = _unquote(trimmed.substring(5));
  } else if (trimmed.startsWith('expr:')) {
    state.pendingExpr = _unquote(trimmed.substring(5));
  } else if (trimmed.startsWith('optional:')) {
    final String val = _unquote(trimmed.substring(9)).toLowerCase();
    state.pendingOptional = val == 'true' || val == 'yes' || val == '1';
  } else if (trimmed.startsWith('timeout:')) {
    state.pendingTimeoutMs = int.tryParse(_unquote(trimmed.substring(8))) ?? 0;
  } else if (trimmed.startsWith('direction:')) {
    state.pendingDirection =
        _unquote(trimmed.substring('direction:'.length)).toLowerCase();
  } else if (trimmed.startsWith('point:')) {
    state.pendingPoint = _unquote(trimmed.substring('point:'.length));
  } else if (trimmed.startsWith('index:')) {
    state.pendingIndex = int.tryParse(_unquote(trimmed.substring('index:'.length)));
  } else if (trimmed.startsWith('path:')) {
    state.pendingSwipePath = _unquote(trimmed.substring('path:'.length));
  } else if (trimmed.startsWith('pane:')) {
    state.pendingPane = _unquote(trimmed.substring('pane:'.length)).toLowerCase();
  } else if (trimmed.startsWith('when:')) {
    state.pendingWhen = _unquote(trimmed.substring('when:'.length)).toLowerCase();
  } else if (trimmed.startsWith('endpoint:')) {
    state.pendingEndpoint = _unquote(trimmed.substring('endpoint:'.length));
  } else if (trimmed.startsWith('statusCode:')) {
    state.pendingStatusCode = _unquote(trimmed.substring('statusCode:'.length));
  } else if (trimmed.startsWith('notNull:')) {
    state.pendingNotNull = _unquote(trimmed.substring('notNull:'.length));
  } else if (trimmed.startsWith('nonEmpty:')) {
    state.pendingNonEmpty = _unquote(trimmed.substring('nonEmpty:'.length));
  } else if (trimmed.startsWith('maxScrolls:')) {
    state.pendingMaxScrolls =
        int.tryParse(_unquote(trimmed.substring('maxScrolls:'.length))) ?? 5;
  } else if (trimmed.startsWith('tolerance:')) {
    state.pendingTolerance =
        double.tryParse(_unquote(trimmed.substring(10))) ?? 0;
  } else if (trimmed.startsWith('visible:')) {
    final String rest = trimmed.substring('visible:'.length).trim();
    if (rest.isNotEmpty) {
      final RegExpMatch? idMatch = _inlineIdPattern.firstMatch(rest);
      if (idMatch != null) {
        state.pendingId = idMatch.group(1)!.trim();
      } else {
        state.pendingText = _unquote(rest);
      }
    }
  } else {
    final int indent = rawLine.length - rawLine.trimLeft().length;
    state.blockIndent ??= indent;
    final RegExpMatch? key =
        RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)\s*:').firstMatch(trimmed);
    final bool isApiAssert = state.pendingCommand == 'assertApiResponse' ||
        state.pendingCommand == 'assertApiPayload';
    if (isApiAssert && key != null && indent == state.blockIndent) {
      state.report.ignoredOptions.add('${state.pendingCommand!}.${key.group(1)}');
    }
  }
}
