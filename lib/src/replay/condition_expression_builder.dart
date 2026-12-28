import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';
import 'condition_clause_draft.dart';

/// Bidirectional helper between raw `whenCondition` strings and visual
/// [ConditionClauseDraft] rows, plus Vietnamese sentence formatting and
/// request-parameter extraction for the No-Code `NẾU → THÌ` builder.
class ConditionExpressionBuilder {
  const ConditionExpressionBuilder._();

  static final RegExp _clauseRe = RegExp(
    r'^(.+?)\s*(==|!=|>=|<=|>|<|!contains|contains)\s*(.+)$',
    caseSensitive: false,
  );

  /// Parses [expression] into visual rows when it is a flat `&&` or `||`
  /// conjunction/disjunction. Complex expressions (parentheses, `!(...)`, or
  /// mixed `&&` and `||`) return `isComplex: true` so the UI keeps raw editing
  /// without losing anything.
  static ({
    List<ConditionClauseDraft> clauses,
    bool useOr,
    bool isComplex,
  }) parse(String expression) {
    final String trimmed = expression.trim();
    if (trimmed.isEmpty) {
      return (
        clauses: const <ConditionClauseDraft>[],
        useOr: false,
        isComplex: false,
      );
    }
    if (trimmed.startsWith('!(') || trimmed.startsWith('(')) {
      return (
        clauses: const <ConditionClauseDraft>[],
        useOr: false,
        isComplex: true,
      );
    }

    final bool hasAnd = _containsOutsideQuotesAndParens(trimmed, '&&');
    final bool hasOr = _containsOutsideQuotesAndParens(trimmed, '||');
    if (hasAnd && hasOr) {
      return (
        clauses: const <ConditionClauseDraft>[],
        useOr: false,
        isComplex: true,
      );
    }

    final bool useOr = hasOr && !hasAnd;
    final List<String> parts = useOr
        ? _splitTopLevel(trimmed, '||')
        : (hasAnd ? _splitTopLevel(trimmed, '&&') : <String>[trimmed]);

    final List<ConditionClauseDraft> out = <ConditionClauseDraft>[];
    for (final String part in parts) {
      final RegExpMatch? m = _clauseRe.firstMatch(part);
      if (m == null) {
        return (
          clauses: const <ConditionClauseDraft>[],
          useOr: false,
          isComplex: true,
        );
      }
      final String left = (m.group(1) ?? '').trim();
      final String op = (m.group(2) ?? '==').trim().toLowerCase();
      final String right = _stripQuotes((m.group(3) ?? '').trim());
      out.add(
        ConditionClauseDraft(
          leftExpr: left,
          operator: op,
          rightValue: right,
        ),
      );
    }

    return (clauses: out, useOr: useOr, isComplex: false);
  }

  /// Serializes visual rows back into a `StepConditionEvaluator` expression.
  static String serialize({
    required List<ConditionClauseDraft> clauses,
    required bool useOr,
  }) {
    final String sep = useOr ? ' || ' : ' && ';
    return clauses
        .where((ConditionClauseDraft c) => c.leftExpr.trim().isNotEmpty)
        .map((ConditionClauseDraft c) => c.toExpression())
        .join(sep);
  }

  /// Produces a plain-Vietnamese sentence explaining the `NẾU → THÌ` rule.
  static String toVietnameseSentence({
    required List<ConditionClauseDraft> clauses,
    required bool useOr,
    String rawFallback = '',
  }) {
    if (clauses.isEmpty) {
      final String raw = rawFallback.trim();
      if (raw.isEmpty) return '';
      return 'Nếu thỏa "$raw" → THÌ mới kiểm tra mục này (chưa thỏa sẽ tự bỏ qua).';
    }
    final String joiner = useOr ? ' HOẶC ' : ' VÀ ';
    final String body = clauses
        .map((ConditionClauseDraft c) => c.toVietnamesePhrase())
        .join(joiner);
    return 'Nếu $body → THÌ mới kiểm tra mục này (chưa thỏa sẽ tự bỏ qua).';
  }

  /// Extracts quick selectable `(path, value)` fields from an API entry's
  /// `queryParamsJson` and `requestBodyJson` so QA can build `apiReq(...)`
  /// filter conditions with 1 tap.
  static List<({String path, String value})> extractRequestFields(
    RecordedApiEntryModel entry, {
    int maxFields = 14,
  }) {
    final List<({String path, String value})> out =
        <({String path, String value})>[];
    final Set<String> seen = <String>{};

    void collectFromJson(String rawJson) {
      if (rawJson.trim().isEmpty || out.length >= maxFields) return;
      Object? decoded;
      try {
        decoded = jsonDecode(rawJson);
      } on Object {
        return;
      }
      void walk(Object? node, String prefix, int depth) {
        if (out.length >= maxFields || depth > 2 || node == null) return;
        if (node is! Map<Object?, Object?>) return;
        for (final MapEntry<Object?, Object?> e in node.entries) {
          if (out.length >= maxFields) break;
          final String key = e.key.toString();
          final String path = prefix.isEmpty ? key : '$prefix.$key';
          final Object? val = e.value;
          if (val is bool || val is num || val is String) {
            final String s = val.toString();
            if (s.length <= 60 && seen.add(path)) {
              out.add((path: path, value: s));
            }
          } else if (val is Map<Object?, Object?>) {
            walk(val, path, depth + 1);
          }
        }
      }

      walk(decoded, '', 0);
    }

    collectFromJson(entry.queryParamsJson);
    collectFromJson(entry.requestBodyJson);
    return out;
  }

  static bool _containsOutsideQuotesAndParens(String input, String token) {
    return _splitTopLevel(input, token).length > 1;
  }

  static List<String> _splitTopLevel(String input, String delimiter) {
    final List<String> out = <String>[];
    int depth = 0;
    bool inSingle = false;
    bool inDouble = false;
    int start = 0;
    for (var i = 0; i < input.length; i++) {
      final String ch = input[i];
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
      } else if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
      } else if (!inSingle && !inDouble) {
        if (ch == '(') {
          depth++;
        } else if (ch == ')') {
          if (depth > 0) depth--;
        } else if (depth == 0 &&
            i + delimiter.length <= input.length &&
            input.substring(i, i + delimiter.length) == delimiter) {
          final String seg = input.substring(start, i).trim();
          if (seg.isNotEmpty) out.add(seg);
          start = i + delimiter.length;
          i += delimiter.length - 1;
        }
      }
    }
    final String tail = input.substring(start).trim();
    if (tail.isNotEmpty) out.add(tail);
    return out;
  }

  static String _stripQuotes(String s) {
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      return s.substring(1, s.length - 1);
    }
    return s;
  }
}
