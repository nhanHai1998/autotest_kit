part of 'autotest_api_inspector.dart';

extension _ApiInspectorHelpers on AutoTestApiInspector {
  List<PayloadViolationModel> _runPayloadValidators(
    AutoTestPayloadContext ctx,
  ) {
    if (_config.payloadValidators.isEmpty) {
      return const <PayloadViolationModel>[];
    }
    final List<PayloadViolationModel> found = <PayloadViolationModel>[];
    for (final AutoTestPayloadValidator v in _config.payloadValidators) {
      try {
        if (v.matches(method: ctx.method, path: ctx.path)) {
          found.addAll(v.validate(ctx));
        }
      } on Object catch (err) {
        debugPrint('[AutoTestKit] PayloadValidator(${v.name}) error: $err');
      }
    }
    return found;
  }

  bool _isBenignPath(String path) {
    for (final String pattern in _config.benignApiErrorPatterns) {
      if (pattern.isNotEmpty && path.contains(pattern)) {
        return true;
      }
    }
    return false;
  }

  ({bool isError, String summary}) _detectBusinessError(Object? responseBody) {
    if (responseBody is! Map<Object?, Object?>) {
      return (isError: false, summary: '');
    }
    final Object? status = responseBody['status'];
    final Object? errorCode = responseBody['errorCode'];
    final Object? message = responseBody['message'];
    final bool hasErrCode =
        errorCode != null && errorCode != 0 && errorCode != '0' && errorCode != '';
    if (status == false || hasErrCode) {
      final String msg =
          message?.toString() ?? 'status=$status, errorCode=$errorCode';
      return (isError: true, summary: msg);
    }
    return (isError: false, summary: '');
  }

  String _buildErrorSummary({
    required int statusCode,
    required String errorMessage,
    required String businessSummary,
    required List<PayloadViolationModel> violations,
  }) {
    if (violations.isNotEmpty) {
      return 'Payload (${violations.length} lỗi): ${violations.first.message}';
    }
    if (errorMessage.isNotEmpty) {
      return errorMessage;
    }
    if (businessSummary.isNotEmpty) {
      return businessSummary;
    }
    if (statusCode >= 400) {
      return 'HTTP $statusCode';
    }
    return '';
  }

  bool _isSensitiveKey(String key) {
    final String lower = key.toLowerCase();
    // Split camelCase / PascalCase / snake_case / kebab-case into tokens so
    // short sensitive keywords like "pin", "otp", "key" never falsely redact
    // unrelated business fields such as "isTopping", "toppings", or "shipping".
    final List<String> tokens = key
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (Match m) => '${m.group(1)}_${m.group(2)}',
        )
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((String t) => t.isNotEmpty)
        .toList();
    for (final String s in _config.sensitiveFieldKeys) {
      final String needle = s.toLowerCase().trim();
      if (needle.isEmpty) continue;
      if (needle.length <= 4) {
        if (lower == needle || tokens.contains(needle)) {
          return true;
        }
      } else if (lower.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  Object? _sanitizeValue(Object? value, {int depth = 0}) {
    if (value == null || value is num || value is bool) {
      return value;
    }
    if (value is String) {
      final String trimmed = value.trim();
      if (depth == 0 &&
          ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
              (trimmed.startsWith('[') && trimmed.endsWith(']')))) {
        try {
          final Object? decoded = jsonDecode(trimmed);
          return _sanitizeValue(decoded, depth: depth + 1);
        } on Object {
          return value;
        }
      }
      if (value.length > 600) {
        return '${value.substring(0, 600)}… (${value.length} chars)';
      }
      return value;
    }
    if (value is FormData) {
      final Map<String, Object?> formMap = <String, Object?>{};
      for (final MapEntry<String, String> f in value.fields) {
        formMap[f.key] = _isSensitiveKey(f.key) ? '***REDACTED***' : f.value;
      }
      if (value.files.isNotEmpty) {
        formMap['_files'] = value.files
            .map(
              (MapEntry<String, MultipartFile> f) =>
                  '${f.key}: ${f.value.filename ?? 'file'} (${f.value.length} bytes)',
            )
            .toList();
      }
      return formMap;
    }
    if (depth >= 8) {
      return '<nested>';
    }
    if (value is Map<Object?, Object?>) {
      return _sanitizeMap(value, depth: depth + 1);
    }
    if (value is List<Object?>) {
      final int maxListItems = depth >= 2 ? 12 : 25;
      final List<Object?> items = value
          .take(maxListItems)
          .map((Object? item) => _sanitizeValue(item, depth: depth + 1))
          .toList();
      if (value.length > maxListItems) {
        items.add('... (+${value.length - maxListItems} mục nữa)');
      }
      return items;
    }
    return value.toString();
  }

  Map<String, Object?> _sanitizeMap(
    Map<Object?, Object?> raw, {
    int depth = 0,
  }) {
    final Map<String, Object?> out = <String, Object?>{};
    var count = 0;
    for (final MapEntry<Object?, Object?> entry in raw.entries) {
      if (count >= 80) {
        out['_truncatedKeys'] = '+${raw.length - count} more keys';
        break;
      }
      final String key = entry.key.toString();
      if (_isSensitiveKey(key)) {
        out[key] = '***REDACTED***';
      } else {
        out[key] = _sanitizeValue(entry.value, depth: depth + 1);
      }
      count++;
    }
    return out;
  }

  String _encodePrettyBounded(Object? value) {
    if (value == null) return '';
    if (value is Map<Object?, Object?> && value.isEmpty) return '';
    try {
      final String encoded = value is String
          ? value
          : const JsonEncoder.withIndent('  ').convert(value);
      if (encoded.length <= AutoTestApiInspector._maxStoredBodyChars) {
        return encoded;
      }
      // Re-encode compactly before hard-slicing so valid JSON stays parseable
      // for the interactive field inspector whenever possible.
      if (value is! String) {
        final String compact = jsonEncode(value);
        if (compact.length <= AutoTestApiInspector._maxStoredBodyChars) {
          return compact;
        }
        if (value is Map<String, Object?>) {
          final Map<String, Object?> trimmed = <String, Object?>{};
          for (final MapEntry<String, Object?> e in value.entries) {
            final Map<String, Object?> candidate = <String, Object?>{
              ...trimmed,
              e.key: e.value,
            };
            if (jsonEncode(candidate).length >
                AutoTestApiInspector._maxStoredBodyChars - 120) {
              trimmed['_truncated'] =
                  'Response too large (${compact.length} chars) — remaining keys omitted';
              break;
            }
            trimmed[e.key] = e.value;
          }
          return const JsonEncoder.withIndent('  ').convert(trimmed);
        }
      }
      return '${encoded.substring(0, AutoTestApiInspector._maxStoredBodyChars)}\n... [truncated ${encoded.length - AutoTestApiInspector._maxStoredBodyChars} chars]';
    } on Object {
      return value.toString();
    }
  }

  String _buildCurl({
    required String method,
    required String fullUrl,
    required Map<String, Object?> headers,
    required String requestBodyJson,
  }) {
    final StringBuffer sb = StringBuffer('curl -X $method "$fullUrl"');
    headers.forEach((String k, Object? v) {
      if (v == null) return;
      final String lower = k.toLowerCase();
      if (lower == 'content-length' || lower == 'host') return;
      sb.write(' \\\n  -H "$k: $v"');
    });
    if (requestBodyJson.isNotEmpty) {
      final String escaped = requestBodyJson.replaceAll("'", r"'\''");
      sb.write(" \\\n  -d '$escaped'");
    }
    return sb.toString();
  }
}
