import 'recorded_api_entry_model.dart';
import 'recorded_bug_model.dart';
import 'recorded_step_model.dart';
import 'screen_snapshot_model.dart';

/// Complete recorded QA session combining metadata, user steps, API traces,
/// and bugs.
class RecordedSessionModel {
  const RecordedSessionModel({
    required this.sessionName,
    required this.appId,
    required this.appName,
    required this.environment,
    required this.startedAtIso,
    required this.endedAtIso,
    this.caseCode = '',
    this.suiteName = '',
    this.expectedResult = '',
    this.isBaseline = false,
    this.testerName = '',
    this.appVersion = '',
    this.deviceSummary = '',
    this.notes = '',
    this.metadata = const <String, String>{},
    this.steps = const <RecordedStepModel>[],
    this.apiEntries = const <RecordedApiEntryModel>[],
    this.bugs = const <RecordedBugModel>[],
    this.flutterErrors = const <String>[],
    this.screenSnapshots = const <String, ScreenSnapshotModel>{},
  });

  final String caseCode;
  final String suiteName;
  final String expectedResult;
  final bool isBaseline;
  final String sessionName;
  final String appId;
  final String appName;
  final String environment;
  final String startedAtIso;
  final String endedAtIso;
  final String testerName;
  final String appVersion;
  final String deviceSummary;
  final String notes;
  final Map<String, String> metadata;
  final List<RecordedStepModel> steps;
  final List<RecordedApiEntryModel> apiEntries;
  final List<RecordedBugModel> bugs;
  final List<String> flutterErrors;
  final Map<String, ScreenSnapshotModel> screenSnapshots;

  /// Canonical file stem, e.g. `TC_SALES_001_ban_hang_voucher`.
  String get fileStem {
    final String code = _slugifyAscii(caseCode).toUpperCase();
    final String name = _slugifyAscii(sessionName).toLowerCase();
    if (code.isNotEmpty && name.isNotEmpty) {
      final String combined = '${code}_$name';
      return combined.length > 60 ? combined.substring(0, 60) : combined;
    }
    if (code.isNotEmpty) return code;
    if (name.isNotEmpty) {
      return name.length > 50 ? name.substring(0, 50) : name;
    }
    return 'TC_RECORDED';
  }

  /// Target folder following the 4-level standard
  /// `flows/<submodule>/<feature>/baseline/<fileStem>.yaml` when [suiteName]
  /// includes a feature path (e.g. `product/product_crud`), or falls back to
  /// `flows/<suite>/baseline/<fileStem>.yaml`.
  String get recommendedYamlPath {
    final List<String> segments = suiteName
        .trim()
        .split('/')
        .map((String s) => _slugifyAscii(s).toLowerCase())
        .where((String s) => s.isNotEmpty)
        .toList();
    if (segments.isEmpty) {
      return 'flows/recorded/baseline/$fileStem.yaml';
    }
    if (segments.length >= 3) {
      return 'flows/${segments.join('/')}/$fileStem.yaml';
    }
    return 'flows/${segments.join('/')}/baseline/$fileStem.yaml';
  }

  static String _slugifyAscii(String raw) {
    final String folded = _foldVietnamese(raw.trim());
    return folded
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static String _foldVietnamese(String input) {
    const Map<String, String> map = <String, String>{
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
      'À': 'A', 'Á': 'A', 'Ạ': 'A', 'Ả': 'A', 'Ã': 'A',
      'Â': 'A', 'Ầ': 'A', 'Ấ': 'A', 'Ậ': 'A', 'Ẩ': 'A', 'Ẫ': 'A',
      'Ă': 'A', 'Ằ': 'A', 'Ắ': 'A', 'Ặ': 'A', 'Ẳ': 'A', 'Ẵ': 'A',
      'È': 'E', 'É': 'E', 'Ẹ': 'E', 'Ẻ': 'E', 'Ẽ': 'E',
      'Ê': 'E', 'Ề': 'E', 'Ế': 'E', 'Ệ': 'E', 'Ể': 'E', 'Ễ': 'E',
      'Ì': 'I', 'Í': 'I', 'Ị': 'I', 'Ỉ': 'I', 'Ĩ': 'I',
      'Ò': 'O', 'Ó': 'O', 'Ọ': 'O', 'Ỏ': 'O', 'Õ': 'O',
      'Ô': 'O', 'Ồ': 'O', 'Ố': 'O', 'Ộ': 'O', 'Ổ': 'O', 'Ỗ': 'O',
      'Ơ': 'O', 'Ờ': 'O', 'Ớ': 'O', 'Ợ': 'O', 'Ở': 'O', 'Ỡ': 'O',
      'Ù': 'U', 'Ú': 'U', 'Ụ': 'U', 'Ủ': 'U', 'Ũ': 'U',
      'Ư': 'U', 'Ừ': 'U', 'Ứ': 'U', 'Ự': 'U', 'Ử': 'U', 'Ữ': 'U',
      'Ỳ': 'Y', 'Ý': 'Y', 'Ỵ': 'Y', 'Ỷ': 'Y', 'Ỹ': 'Y',
      'Đ': 'D',
    };
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final String ch = input[i];
      out.write(map[ch] ?? ch);
    }
    return out.toString();
  }

  int get missingTestIdCount =>
      steps.where((RecordedStepModel s) => s.missingTestId).length;

  int get apiErrorCount =>
      apiEntries.where((RecordedApiEntryModel a) => a.hasApiError).length;

  int get payloadViolationCount => apiEntries.fold<int>(
        0,
        (int sum, RecordedApiEntryModel a) => sum + a.payloadViolations.length,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'schemaVersion': 1,
        'caseCode': caseCode,
        'suiteName': suiteName,
        'recommendedYamlPath': recommendedYamlPath,
        'sessionName': sessionName,
        'expectedResult': expectedResult,
        'isBaseline': isBaseline,
        'appId': appId,
        'appName': appName,
        'environment': environment,
        'startedAtIso': startedAtIso,
        'endedAtIso': endedAtIso,
        'testerName': testerName,
        'appVersion': appVersion,
        'deviceSummary': deviceSummary,
        'notes': notes,
        'metadata': metadata,
        'summary': <String, Object?>{
          'stepCount': steps.length,
          'missingTestIdCount': missingTestIdCount,
          'apiCount': apiEntries.length,
          'apiErrorCount': apiErrorCount,
          'payloadViolationCount': payloadViolationCount,
          'bugCount': bugs.length,
          'flutterErrorCount': flutterErrors.length,
          'screenSnapshotCount': screenSnapshots.length,
        },
        'bugs': bugs.map((RecordedBugModel b) => b.toJson()).toList(),
        'flutterErrors': flutterErrors,
        'steps': steps.map((RecordedStepModel s) => s.toJson()).toList(),
        // Compact API index (full request/response payloads live in api_trace.json
        // so session.json stays small and previewable directly on Discord).
        'apiSummary': apiEntries
            .map(
              (RecordedApiEntryModel a) => <String, Object?>{
                'seq': a.seq,
                'method': a.method,
                'path': a.path,
                'statusCode': a.statusCode,
                'durationMs': a.durationMs,
                'hasApiError': a.hasApiError,
                'hasPayloadViolation': a.hasPayloadViolation,
                if (a.errorSummary.isNotEmpty) 'errorSummary': a.errorSummary,
                if (a.payloadViolations.isNotEmpty)
                  'payloadViolations': a.payloadViolations
                      .map((PayloadViolationModel v) => v.toJson())
                      .toList(),
              },
            )
            .toList(),
      };
}
