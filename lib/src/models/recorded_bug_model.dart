/// Bug category selected by QA in the Bug Annotator form.
enum BugCategory {
  uiLayout('ui_layout', 'UI vỡ / lệch'),
  missingTestId('missing_test_id', 'Thiếu Key Autotest'),
  wrongCalculation('wrong_calculation', 'Sai tiền / tính toán'),
  wrongApiPayload('wrong_api_payload', 'Sai data gửi lên (Payload)'),
  apiServerError('api_server_error', 'Lỗi API / Server'),
  unresponsive('unresponsive', 'Bấm không ăn / treo'),
  other('other', 'Khác');

  const BugCategory(this.value, this.labelVi);

  final String value;
  final String labelVi;

  static BugCategory fromValue(String raw) {
    for (final BugCategory c in values) {
      if (c.value == raw) return c;
    }
    return BugCategory.other;
  }
}

/// Bug severity selected by QA (also mapped to Jira priority).
enum BugSeverity {
  high('high', 'Cao', 'High'),
  medium('medium', 'Trung bình', 'Medium'),
  low('low', 'Nhẹ', 'Low');

  const BugSeverity(this.value, this.labelVi, this.jiraPriority);

  final String value;
  final String labelVi;
  final String jiraPriority;

  static BugSeverity fromValue(String raw) {
    for (final BugSeverity s in values) {
      if (s.value == raw) return s;
    }
    return BugSeverity.medium;
  }
}

/// Specific JSON request/response field flagged by QA (or PayloadValidator).
class HighlightedFieldModel {
  const HighlightedFieldModel({
    required this.apiSeq,
    required this.apiPath,
    required this.section,
    required this.fieldPath,
    required this.actualValue,
    this.expectedNote = '',
  });

  factory HighlightedFieldModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    int intVal(String key) {
      final Object? v = json[key];
      return v is int ? v : (v is num ? v.toInt() : 0);
    }

    return HighlightedFieldModel(
      apiSeq: intVal('apiSeq'),
      apiPath: str('apiPath'),
      section: str('section'),
      fieldPath: str('fieldPath'),
      actualValue: str('actualValue'),
      expectedNote: str('expectedNote'),
    );
  }

  final int apiSeq;
  final String apiPath;

  /// `'request'` or `'response'`.
  final String section;
  final String fieldPath;
  final String actualValue;
  final String expectedNote;

  Map<String, Object?> toJson() => <String, Object?>{
        'apiSeq': apiSeq,
        'apiPath': apiPath,
        'section': section,
        'fieldPath': fieldPath,
        'actualValue': actualValue,
        'expectedNote': expectedNote,
      };
}

/// Complete structured bug report authored via the in-app Bug Annotator.
class RecordedBugModel {
  const RecordedBugModel({
    required this.title,
    required this.category,
    required this.severity,
    required this.description,
    required this.route,
    required this.timestampIso,
    this.expectedBehavior = '',
    this.selectedApiSeqs = const <int>[],
    this.highlightedFields = const <HighlightedFieldModel>[],
    this.flutterErrors = const <String>[],
    this.hasAnnotatedImage = false,
  });

  factory RecordedBugModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    final List<int> seqs = <int>[];
    final Object? rawSeqs = json['selectedApiSeqs'];
    if (rawSeqs is List<Object?>) {
      for (final Object? item in rawSeqs) {
        if (item is num) seqs.add(item.toInt());
      }
    }

    final List<HighlightedFieldModel> fields = <HighlightedFieldModel>[];
    final Object? rawFields = json['highlightedFields'];
    if (rawFields is List<Object?>) {
      for (final Object? item in rawFields) {
        if (item is Map<Object?, Object?>) {
          fields.add(
            HighlightedFieldModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    final List<String> errors = <String>[];
    final Object? rawErrors = json['flutterErrors'];
    if (rawErrors is List<Object?>) {
      for (final Object? item in rawErrors) {
        if (item is String) errors.add(item);
      }
    }

    return RecordedBugModel(
      title: str('title'),
      category: BugCategory.fromValue(str('category')),
      severity: BugSeverity.fromValue(str('severity')),
      description: str('description'),
      expectedBehavior: str('expectedBehavior'),
      route: str('route'),
      timestampIso: str('timestampIso'),
      selectedApiSeqs: seqs,
      highlightedFields: fields,
      flutterErrors: errors,
      hasAnnotatedImage: json['hasAnnotatedImage'] == true,
    );
  }

  final String title;
  final BugCategory category;
  final BugSeverity severity;
  final String description;
  final String expectedBehavior;
  final String route;
  final String timestampIso;
  final List<int> selectedApiSeqs;
  final List<HighlightedFieldModel> highlightedFields;
  final List<String> flutterErrors;
  final bool hasAnnotatedImage;

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'category': category.value,
        'severity': severity.value,
        'description': description,
        'expectedBehavior': expectedBehavior,
        'route': route,
        'timestampIso': timestampIso,
        'selectedApiSeqs': selectedApiSeqs,
        'highlightedFields':
            highlightedFields.map((HighlightedFieldModel f) => f.toJson()).toList(),
        'flutterErrors': flutterErrors,
        'hasAnnotatedImage': hasAnnotatedImage,
      };
}
