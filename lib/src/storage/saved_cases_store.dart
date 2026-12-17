import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../config/autotest_kit_config.dart';
import '../models/recorded_session_model.dart';
import '../models/recorded_step_model.dart';

/// Verification status of a saved on-device test case.
enum SavedCaseStatus {
  untested('untested', 'Chưa chạy'),
  passed('passed', 'Đạt'),
  failed('failed', 'Đang lỗi');

  const SavedCaseStatus(this.value, this.labelVi);

  final String value;
  final String labelVi;

  static SavedCaseStatus fromValue(String raw) {
    for (final SavedCaseStatus s in values) {
      if (s.value == raw) return s;
    }
    return SavedCaseStatus.untested;
  }
}

/// Immutable on-device test case saved directly inside the app so QA can
/// replay & verify anytime on their phone/tablet without a PC or USB cable.
class SavedTestCaseModel {
  const SavedTestCaseModel({
    required this.id,
    required this.caseCode,
    required this.title,
    required this.expectedResult,
    required this.createdAtIso,
    required this.steps,
    this.status = SavedCaseStatus.untested,
    this.lastRunAtIso = '',
    this.lastNote = '',
    this.route = '/',
  });

  factory SavedTestCaseModel.fromSession(
    RecordedSessionModel session, {
    SavedCaseStatus initialStatus = SavedCaseStatus.untested,
    String note = '',
  }) {
    final String now = DateTime.now().toIso8601String();
    final String id = 'case_${DateTime.now().millisecondsSinceEpoch}';
    final String firstRoute = session.steps.isNotEmpty
        ? session.steps.first.route
        : '/';
    return SavedTestCaseModel(
      id: id,
      caseCode: session.caseCode.isNotEmpty
          ? session.caseCode
          : 'TC_${DateTime.now().millisecondsSinceEpoch % 10000}',
      title: session.sessionName.isNotEmpty ? session.sessionName : 'Case đã ghi',
      expectedResult: session.expectedResult,
      createdAtIso: now,
      steps: List<RecordedStepModel>.unmodifiable(session.steps),
      status: initialStatus,
      lastNote: note,
      route: firstRoute,
    );
  }

  factory SavedTestCaseModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    final List<RecordedStepModel> parsedSteps = <RecordedStepModel>[];
    final Object? rawSteps = json['steps'];
    if (rawSteps is List<Object?>) {
      for (final Object? item in rawSteps) {
        if (item is Map<Object?, Object?>) {
          parsedSteps.add(
            RecordedStepModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    return SavedTestCaseModel(
      id: str('id').isNotEmpty
          ? str('id')
          : 'case_${DateTime.now().millisecondsSinceEpoch}',
      caseCode: str('caseCode'),
      title: str('title'),
      expectedResult: str('expectedResult'),
      createdAtIso: str('createdAtIso'),
      steps: List<RecordedStepModel>.unmodifiable(parsedSteps),
      status: SavedCaseStatus.fromValue(str('status')),
      lastRunAtIso: str('lastRunAtIso'),
      lastNote: str('lastNote'),
      route: str('route').isNotEmpty ? str('route') : '/',
    );
  }

  final String id;
  final String caseCode;
  final String title;
  final String expectedResult;
  final String createdAtIso;
  final List<RecordedStepModel> steps;
  final SavedCaseStatus status;
  final String lastRunAtIso;
  final String lastNote;
  final String route;

  int get actionableStepCount => steps
      .where(
        (RecordedStepModel s) =>
            s.actionType != RecordedActionType.routeChange &&
            s.actionType != RecordedActionType.bugMark,
      )
      .length;

  SavedTestCaseModel copyWith({
    String? title,
    String? expectedResult,
    SavedCaseStatus? status,
    String? lastRunAtIso,
    String? lastNote,
  }) {
    return SavedTestCaseModel(
      id: id,
      caseCode: caseCode,
      title: title ?? this.title,
      expectedResult: expectedResult ?? this.expectedResult,
      createdAtIso: createdAtIso,
      steps: steps,
      status: status ?? this.status,
      lastRunAtIso: lastRunAtIso ?? this.lastRunAtIso,
      lastNote: lastNote ?? this.lastNote,
      route: route,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'caseCode': caseCode,
        'title': title,
        'expectedResult': expectedResult,
        'createdAtIso': createdAtIso,
        'status': status.value,
        'lastRunAtIso': lastRunAtIso,
        'lastNote': lastNote,
        'route': route,
        'steps': steps.map((RecordedStepModel s) => s.toJson()).toList(),
      };

  /// Compact 1-line shareable code so QA can send a saved case to another
  /// phone/tablet via chat without needing a PC.
  String exportShareCode() {
    final List<int> bytes = utf8.encode(jsonEncode(toJson()));
    return 'autotestkit://case/${base64Url.encode(bytes)}';
  }

  static SavedTestCaseModel? tryImportShareCode(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      if (trimmed.startsWith('autotestkit://case/')) {
        final String encoded = trimmed.substring('autotestkit://case/'.length);
        final String jsonStr = utf8.decode(base64Url.decode(encoded));
        final Object? decoded = jsonDecode(jsonStr);
        if (decoded is Map<Object?, Object?>) {
          return SavedTestCaseModel.fromJson(
            decoded.map(
              (Object? k, Object? v) =>
                  MapEntry<String, Object?>(k.toString(), v),
            ),
          );
        }
      }
      if (trimmed.startsWith('{')) {
        final Object? decoded = jsonDecode(trimmed);
        if (decoded is Map<Object?, Object?>) {
          final Map<String, Object?> map = decoded.map(
            (Object? k, Object? v) =>
                MapEntry<String, Object?>(k.toString(), v),
          );
          // Support importing either a SavedTestCaseModel JSON or a session.json.
          if (map.containsKey('sessionName') && map.containsKey('steps')) {
            return SavedTestCaseModel.fromJson(<String, Object?>{
              'id': 'case_${DateTime.now().millisecondsSinceEpoch}',
              'caseCode': map['caseCode'] ?? '',
              'title': map['sessionName'] ?? 'Case nhập từ JSON',
              'expectedResult': map['expectedResult'] ?? '',
              'createdAtIso':
                  map['endedAtIso'] ?? DateTime.now().toIso8601String(),
              'steps': map['steps'],
            });
          }
          if (map.containsKey('steps')) {
            return SavedTestCaseModel.fromJson(map);
          }
        }
      }
    } on Object {
      return null;
    }
    return null;
  }
}

/// Persists QA's saved test cases locally on the device (`saved_cases.json`).
class SavedCasesStore {
  SavedCasesStore(this._config);

  AutoTestKitConfig _config;

  final ValueNotifier<List<SavedTestCaseModel>> cases =
      ValueNotifier<List<SavedTestCaseModel>>(const <SavedTestCaseModel>[]);

  Future<void> init(AutoTestKitConfig config) async {
    _config = config;
    await load();
  }

  Future<File?> _resolveFile() async {
    if (kIsWeb) return null;
    final Directory dir = await _config.resolveStorageDirectory();
    return File('${dir.path}${Platform.pathSeparator}saved_cases.json');
  }

  Future<void> load() async {
    try {
      final File? file = await _resolveFile();
      if (file == null || !file.existsSync()) return;
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is List<Object?>) {
        final List<SavedTestCaseModel> loaded = <SavedTestCaseModel>[];
        for (final Object? item in decoded) {
          if (item is Map<Object?, Object?>) {
            loaded.add(
              SavedTestCaseModel.fromJson(
                item.map(
                  (Object? k, Object? v) =>
                      MapEntry<String, Object?>(k.toString(), v),
                ),
              ),
            );
          }
        }
        cases.value = List<SavedTestCaseModel>.unmodifiable(loaded);
      }
    } on Object {
      // Ignore corrupt cache gracefully.
    }
  }

  Future<void> _persist(List<SavedTestCaseModel> list) async {
    cases.value = List<SavedTestCaseModel>.unmodifiable(list);
    try {
      final File? file = await _resolveFile();
      if (file == null) return;
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(
          list.map((SavedTestCaseModel c) => c.toJson()).toList(),
        ),
      );
    } on Object {
      // Keep in-memory state even if disk write fails in restricted sandbox.
    }
  }

  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) async {
    final List<SavedTestCaseModel> next = List<SavedTestCaseModel>.from(
      cases.value,
    );
    final int idx = next.indexWhere((SavedTestCaseModel c) => c.id == item.id);
    if (idx >= 0) {
      next[idx] = item;
    } else {
      next.insert(0, item);
    }
    await _persist(next);
    return item;
  }

  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  }) async {
    final List<SavedTestCaseModel> next = cases.value.map((SavedTestCaseModel c) {
      if (c.id != id) return c;
      return c.copyWith(
        status: status,
        lastRunAtIso: DateTime.now().toIso8601String(),
        lastNote: note.trim().isNotEmpty ? note.trim() : c.lastNote,
      );
    }).toList();
    await _persist(next);
  }

  Future<void> delete(String id) async {
    final List<SavedTestCaseModel> next = cases.value
        .where((SavedTestCaseModel c) => c.id != id)
        .toList();
    await _persist(next);
  }

  Future<void> clearAll() async {
    await _persist(const <SavedTestCaseModel>[]);
  }
}
