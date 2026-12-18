import 'package:autotest_kit/src/models/models_src.dart';

/// Input passed to each registered [AutoTestPayloadValidator].
class AutoTestPayloadContext {
  const AutoTestPayloadContext({
    required this.method,
    required this.path,
    required this.fullUrl,
    required this.requestBody,
    required this.statusCode,
    this.responseBody,
  });

  final String method;
  final String path;
  final String fullUrl;

  /// Decoded JSON object (`Map<String, Object?>` or `List<Object?>`) or raw value.
  final Object? requestBody;
  final int statusCode;
  final Object? responseBody;
}

/// Plug-in interface for domain-specific outgoing API payload validation.
///
/// Register app-specific validators via `AutoTestKitConfig.payloadValidators`
/// to detect wrong/missing request fields even when the backend returns HTTP 200.
abstract interface class AutoTestPayloadValidator {
  /// Short display name for logs/diagnostics.
  String get name;

  /// Returns `true` when this validator applies to [method] + [path].
  bool matches({required String method, required String path});

  /// Returns a list of detected payload violations (empty when valid).
  List<PayloadViolationModel> validate(AutoTestPayloadContext context);
}
