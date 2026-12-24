part of 'maestro_yaml_case_parser.dart';

final RegExp _commentKeyValue = RegExp(
  r'^#\s*(title|case|case_code|route|start_route|expected|role|required_role)\s*:\s*(.+)$',
  caseSensitive: false,
);
final RegExp _inlineIdPattern = RegExp(
  r'''id\s*:\s*["']?([^"',}\s]+)["']?''',
);
final RegExp _inlineTextPattern = RegExp(
  r'''text\s*:\s*["']([^"']+)["']''',
);

void _emitInlineTarget({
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
      expectedValue: actionType == RecordedActionType.assertPin ? text : '',
    );
    return;
  }
  final String literal = _unquote(rest);
  if (literal.isNotEmpty) {
    emit(
      actionType: actionType,
      fallbackLabel: literal,
      assertRule: assertRule,
      expectedValue: actionType == RecordedActionType.assertPin ? literal : '',
    );
  }
}

String _normalizePath(String raw) =>
    raw.trim().replaceAll('\\', '/').replaceFirst(RegExp(r'^\./'), '');

String _unquote(String raw) {
  String s = raw.trim();
  if (s.length >= 2 &&
      ((s.startsWith('"') && s.endsWith('"')) ||
          (s.startsWith("'") && s.endsWith("'")))) {
    s = s.substring(1, s.length - 1);
  }
  return s.trim();
}

String _fileStem(String path) {
  final String name = _normalizePath(path).split('/').last;
  final int dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

String _humanizeName(String stem) {
  return stem
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _slug(String raw) =>
    raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
