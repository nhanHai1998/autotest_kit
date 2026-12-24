import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';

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
    this.lastTestedVersion = '',
    this.previousStatus,
    this.route = '/',
    this.sourcePath = '',
    this.groupName = '',
    this.envVariables = const <String, String>{},
    this.requiredRole = '',
    this.apiFingerprints = const <ApiFingerprintModel>[],
  });

  factory SavedTestCaseModel.fromSession(
    RecordedSessionModel session, {
    SavedCaseStatus initialStatus = SavedCaseStatus.untested,
    String note = '',
    String taskKey = '',
    List<SavedTestCaseModel> existing = const <SavedTestCaseModel>[],
  }) {
    final String now = DateTime.now().toIso8601String();
    final String id = 'case_${DateTime.now().millisecondsSinceEpoch}';
    final String firstRoute =
        session.steps.isNotEmpty ? session.steps.first.route : '/';
    final String resolvedTitle =
        session.sessionName.isNotEmpty ? session.sessionName : 'Case đã ghi';
    return SavedTestCaseModel(
      id: id,
      caseCode: session.caseCode.isNotEmpty
          ? session.caseCode
          : suggestCaseCode(
              title: resolvedTitle,
              existing: existing,
              taskKey: taskKey,
            ),
      title: resolvedTitle,
      expectedResult: session.expectedResult,
      createdAtIso: now,
      steps: List<RecordedStepModel>.unmodifiable(session.steps),
      status: initialStatus,
      lastNote: note,
      route: firstRoute,
    );
  }

  /// Generates a clean, collision-resistant case code formatted as
  /// `<TASK>_<NN>_<slug>` (e.g. `EPM-1234_01_ap_voucher_giam_10`), falling back
  /// to `TC_<NN>_<slug>` when no [taskKey] is injected at build time.
  static String suggestCaseCode({
    required String title,
    List<SavedTestCaseModel> existing = const <SavedTestCaseModel>[],
    String taskKey = '',
  }) {
    final String prefix = taskKey.trim().isNotEmpty
        ? taskKey.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9-]+'), '-')
        : 'TC';
    var maxSeq = 0;
    final RegExp seqRe = RegExp('^${RegExp.escape(prefix)}_(\\d+)');
    for (final SavedTestCaseModel c in existing) {
      final RegExpMatch? m = seqRe.firstMatch(c.caseCode.toUpperCase());
      if (m != null) {
        final int n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxSeq) maxSeq = n;
      }
    }
    final String seq = (maxSeq + 1).toString().padLeft(2, '0');
    final String slug = _slugifyCaseTitle(title);
    return slug.isNotEmpty ? '${prefix}_${seq}_$slug' : '${prefix}_$seq';
  }

  static String _slugifyCaseTitle(String raw) {
    const Map<String, String> vn = <String, String>{
      'à': 'a',
      'á': 'a',
      'ả': 'a',
      'ã': 'a',
      'ạ': 'a',
      'ă': 'a',
      'ằ': 'a',
      'ắ': 'a',
      'ẳ': 'a',
      'ẵ': 'a',
      'ặ': 'a',
      'â': 'a',
      'ầ': 'a',
      'ấ': 'a',
      'ẩ': 'a',
      'ẫ': 'a',
      'ậ': 'a',
      'đ': 'd',
      'è': 'e',
      'é': 'e',
      'ẻ': 'e',
      'ẽ': 'e',
      'ẹ': 'e',
      'ê': 'e',
      'ề': 'e',
      'ế': 'e',
      'ể': 'e',
      'ễ': 'e',
      'ệ': 'e',
      'ì': 'i',
      'í': 'i',
      'ỉ': 'i',
      'ĩ': 'i',
      'ị': 'i',
      'ò': 'o',
      'ó': 'o',
      'ỏ': 'o',
      'õ': 'o',
      'ọ': 'o',
      'ô': 'o',
      'ồ': 'o',
      'ố': 'o',
      'ổ': 'o',
      'ỗ': 'o',
      'ộ': 'o',
      'ơ': 'o',
      'ờ': 'o',
      'ớ': 'o',
      'ở': 'o',
      'ỡ': 'o',
      'ợ': 'o',
      'ù': 'u',
      'ú': 'u',
      'ủ': 'u',
      'ũ': 'u',
      'ụ': 'u',
      'ư': 'u',
      'ừ': 'u',
      'ứ': 'u',
      'ử': 'u',
      'ữ': 'u',
      'ự': 'u',
      'ỳ': 'y',
      'ý': 'y',
      'ỷ': 'y',
      'ỹ': 'y',
      'ỵ': 'y',
    };
    final StringBuffer buf = StringBuffer();
    for (final String ch in raw.toLowerCase().split('')) {
      buf.write(vn[ch] ?? ch);
    }
    var slug = buf
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (slug.length > 28) {
      slug = slug.substring(0, 28).replaceAll(RegExp(r'_+$'), '');
    }
    return slug;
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

    final Map<String, String> parsedEnv = <String, String>{};
    final Object? rawEnv = json['envVariables'];
    if (rawEnv is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawEnv.entries) {
        final String k = e.key?.toString().trim() ?? '';
        final String v = e.value?.toString() ?? '';
        if (k.isNotEmpty) parsedEnv[k] = v;
      }
    }

    final List<ApiFingerprintModel> parsedFingerprints =
        <ApiFingerprintModel>[];
    final Object? rawFps = json['apiFingerprints'];
    if (rawFps is List<Object?>) {
      for (final Object? item in rawFps) {
        if (item is Map<Object?, Object?>) {
          parsedFingerprints.add(
            ApiFingerprintModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    final String prevStatusRaw = str('previousStatus');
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
      lastTestedVersion: str('lastTestedVersion'),
      previousStatus: prevStatusRaw.isNotEmpty
          ? SavedCaseStatus.fromValue(prevStatusRaw)
          : null,
      route: str('route').isNotEmpty ? str('route') : '/',
      sourcePath: str('sourcePath'),
      groupName: str('groupName'),
      envVariables: Map<String, String>.unmodifiable(parsedEnv),
      requiredRole: str('requiredRole'),
      apiFingerprints:
          List<ApiFingerprintModel>.unmodifiable(parsedFingerprints),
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
  final String lastTestedVersion;
  final SavedCaseStatus? previousStatus;
  final String route;
  final String sourcePath;
  final String groupName;
  final Map<String, String> envVariables;
  final String requiredRole;
  final List<ApiFingerprintModel> apiFingerprints;

  bool get isNewRegression =>
      previousStatus == SavedCaseStatus.passed &&
      status == SavedCaseStatus.failed;

  bool get isNewlyFixed =>
      previousStatus == SavedCaseStatus.failed &&
      status == SavedCaseStatus.passed;

  bool get isBundled => sourcePath.startsWith('bundle:');

  bool get isFromGit => sourcePath.isNotEmpty && !isBundled;

  int get actionableStepCount => steps
      .where(
        (RecordedStepModel s) =>
            s.actionType != RecordedActionType.routeChange &&
            s.actionType != RecordedActionType.bugMark,
      )
      .length;

  int get keyedStepCount => steps
      .where((RecordedStepModel s) => s.expectsWidgetKey && s.hasKey)
      .length;

  int get missingKeyStepCount => steps
      .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
      .length;

  SavedTestCaseModel copyWith({
    String? title,
    String? expectedResult,
    SavedCaseStatus? status,
    String? lastRunAtIso,
    String? lastNote,
    String? lastTestedVersion,
    SavedCaseStatus? previousStatus,
    List<RecordedStepModel>? steps,
    String? sourcePath,
    String? groupName,
    Map<String, String>? envVariables,
    String? requiredRole,
    List<ApiFingerprintModel>? apiFingerprints,
  }) {
    return SavedTestCaseModel(
      id: id,
      caseCode: caseCode,
      title: title ?? this.title,
      expectedResult: expectedResult ?? this.expectedResult,
      createdAtIso: createdAtIso,
      steps: steps != null
          ? List<RecordedStepModel>.unmodifiable(steps)
          : this.steps,
      status: status ?? this.status,
      lastRunAtIso: lastRunAtIso ?? this.lastRunAtIso,
      lastNote: lastNote ?? this.lastNote,
      lastTestedVersion: lastTestedVersion ?? this.lastTestedVersion,
      previousStatus: previousStatus ?? this.previousStatus,
      route: route,
      sourcePath: sourcePath ?? this.sourcePath,
      groupName: groupName ?? this.groupName,
      envVariables: envVariables != null
          ? Map<String, String>.unmodifiable(envVariables)
          : this.envVariables,
      requiredRole: requiredRole ?? this.requiredRole,
      apiFingerprints: apiFingerprints != null
          ? List<ApiFingerprintModel>.unmodifiable(apiFingerprints)
          : this.apiFingerprints,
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
        if (lastTestedVersion.isNotEmpty)
          'lastTestedVersion': lastTestedVersion,
        if (previousStatus != null) 'previousStatus': previousStatus!.value,
        'route': route,
        if (sourcePath.isNotEmpty) 'sourcePath': sourcePath,
        if (groupName.isNotEmpty) 'groupName': groupName,
        if (envVariables.isNotEmpty) 'envVariables': envVariables,
        if (requiredRole.isNotEmpty) 'requiredRole': requiredRole,
        if (apiFingerprints.isNotEmpty)
          'apiFingerprints': apiFingerprints
              .map((ApiFingerprintModel f) => f.toJson())
              .toList(),
        'steps': steps.map((RecordedStepModel s) => s.toJson()).toList(),
      };

  /// Ultra-compact GZIP-compressed 1-line shareable code (`autotestkit://casez/...`)
  /// so QA can send a case via chat without long JSON walls.
  String exportShareCode() {
    final Map<String, Object?> slim = <String, Object?>{
      'c': caseCode,
      't': title,
      if (expectedResult.isNotEmpty) 'e': expectedResult,
      if (route.isNotEmpty && route != '/') 'r': route,
      's': steps
          .where(
            (RecordedStepModel st) =>
                st.actionType != RecordedActionType.routeChange &&
                st.actionType != RecordedActionType.bugMark,
          )
          .map(
            (RecordedStepModel st) => <String, Object?>{
              'a': st.actionType.value,
              if (st.semanticsId.isNotEmpty) 'i': st.semanticsId,
              if (st.fallbackLabel.isNotEmpty) 'l': st.fallbackLabel,
              if (st.textValue.isNotEmpty) 'v': st.textValue,
              if (st.masked) 'm': 1,
              if (st.swipeDirection.isNotEmpty) 'd': st.swipeDirection,
              if (st.tapPointPercent.isNotEmpty) 'p': st.tapPointPercent,
              if (st.tapLocalPercent.isNotEmpty) 'lp': st.tapLocalPercent,
              if (st.actionType == RecordedActionType.assertPin)
                'ar': st.assertRule.value,
              if (st.expectedValue.isNotEmpty) 'ev': st.expectedValue,
            },
          )
          .toList(),
    };
    final List<int> compressed = gzip.encode(utf8.encode(jsonEncode(slim)));
    return 'autotestkit://casez/${base64Url.encode(compressed)}';
  }

  static SavedTestCaseModel? tryImportShareCode(String raw) {
    final List<SavedTestCaseModel> many = tryImportMany(raw);
    return many.isEmpty ? null : many.first;
  }

  /// Parses 1 or multiple cases from:
  /// - GZIP short code (`autotestkit://casez/...`)
  /// - Legacy Base64 code (`autotestkit://case/...`)
  /// - Multi-case backup bundle JSON (`autotest_cases_bundle`)
  /// - Single `SavedTestCaseModel` JSON or Discord `_session.json`
  static List<SavedTestCaseModel> tryImportMany(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return const <SavedTestCaseModel>[];
    try {
      if (trimmed.startsWith('autotestkit://casez/')) {
        final String encoded = trimmed.substring('autotestkit://casez/'.length);
        final List<int> inflated = gzip.decode(base64Url.decode(encoded));
        final Object? decoded = jsonDecode(utf8.decode(inflated));
        if (decoded is Map<Object?, Object?>) {
          final Map<String, Object?> m = decoded.map(
            (Object? k, Object? v) =>
                MapEntry<String, Object?>(k.toString(), v),
          );
          final List<RecordedStepModel> steps = <RecordedStepModel>[];
          final Object? rawSteps = m['s'];
          if (rawSteps is List<Object?>) {
            for (var i = 0; i < rawSteps.length; i++) {
              final Object? item = rawSteps[i];
              if (item is! Map<Object?, Object?>) continue;
              String sVal(String key) {
                final Object? v = item[key];
                return v is String ? v : '';
              }

              steps.add(
                RecordedStepModel(
                  stepIndex: i + 1,
                  timestampIso: '',
                  actionType: RecordedActionType.fromValue(sVal('a')),
                  route: m['r'] is String ? m['r']! as String : '/',
                  semanticsId: sVal('i'),
                  fallbackLabel: sVal('l'),
                  textValue: sVal('v'),
                  masked: item['m'] == 1,
                  swipeDirection: sVal('d'),
                  tapPointPercent: sVal('p'),
                  tapLocalPercent: sVal('lp'),
                  assertRule: AssertRuleType.fromValue(sVal('ar')),
                  expectedValue: sVal('ev'),
                ),
              );
            }
          }
          return <SavedTestCaseModel>[
            SavedTestCaseModel(
              id: 'case_${DateTime.now().millisecondsSinceEpoch}',
              caseCode: m['c'] is String ? m['c']! as String : '',
              title: m['t'] is String && (m['t']! as String).isNotEmpty
                  ? m['t']! as String
                  : 'Case nhập từ mã',
              expectedResult: m['e'] is String ? m['e']! as String : '',
              createdAtIso: DateTime.now().toIso8601String(),
              route: m['r'] is String ? m['r']! as String : '/',
              steps: List<RecordedStepModel>.unmodifiable(steps),
            ),
          ];
        }
      }
      if (trimmed.startsWith('autotestkit://case/')) {
        final String encoded = trimmed.substring('autotestkit://case/'.length);
        final String jsonStr = utf8.decode(base64Url.decode(encoded));
        return tryImportMany(jsonStr);
      }
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        final Object? decoded = jsonDecode(trimmed);
        if (decoded is List<Object?>) {
          return decoded
              .whereType<Map<Object?, Object?>>()
              .map(
                (Map<Object?, Object?> x) => SavedTestCaseModel.fromJson(
                  x.map(
                    (Object? k, Object? v) =>
                        MapEntry<String, Object?>(k.toString(), v),
                  ),
                ),
              )
              .toList();
        }
        if (decoded is Map<Object?, Object?>) {
          final Map<String, Object?> map = decoded.map(
            (Object? k, Object? v) =>
                MapEntry<String, Object?>(k.toString(), v),
          );
          // Multi-case backup bundle
          if (map['cases'] is List<Object?>) {
            final List<Object?> list = map['cases']! as List<Object?>;
            return list
                .whereType<Map<Object?, Object?>>()
                .map(
                  (Map<Object?, Object?> x) => SavedTestCaseModel.fromJson(
                    x.map(
                      (Object? k, Object? v) =>
                          MapEntry<String, Object?>(k.toString(), v),
                    ),
                  ),
                )
                .toList();
          }
          // Discord / local session.json
          if (map.containsKey('sessionName') && map.containsKey('steps')) {
            return <SavedTestCaseModel>[
              SavedTestCaseModel.fromJson(<String, Object?>{
                'id': 'case_${DateTime.now().millisecondsSinceEpoch}',
                'caseCode': map['caseCode'] ?? '',
                'title': map['sessionName'] ?? 'Case nhập từ Discord',
                'expectedResult': map['expectedResult'] ?? '',
                'createdAtIso':
                    map['endedAtIso'] ?? DateTime.now().toIso8601String(),
                'status':
                    (map['bugs'] is List && (map['bugs']! as List).isNotEmpty)
                        ? SavedCaseStatus.failed.value
                        : SavedCaseStatus.untested.value,
                'steps': map['steps'],
              }),
            ];
          }
          if (map.containsKey('steps')) {
            return <SavedTestCaseModel>[SavedTestCaseModel.fromJson(map)];
          }
        }
      }
    } on Object {
      return const <SavedTestCaseModel>[];
    }
    return const <SavedTestCaseModel>[];
  }

  /// Exports a list of saved cases as a portable JSON backup bundle.
  static String exportBundleJson(List<SavedTestCaseModel> list) {
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'type': 'autotest_cases_bundle',
      'exportedAtIso': DateTime.now().toIso8601String(),
      'count': list.length,
      'cases': list.map((SavedTestCaseModel c) => c.toJson()).toList(),
    });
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

  /// Releases in-memory cached cases without deleting persisted files on disk.
  void releaseMemory() {
    cases.value = const <SavedTestCaseModel>[];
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
    String appVersion = '',
    List<ApiFingerprintModel>? baselineFingerprints,
  }) async {
    final String cleanVer = appVersion.trim();
    final List<SavedTestCaseModel> next =
        cases.value.map((SavedTestCaseModel c) {
      if (c.id != id) return c;
      final SavedCaseStatus? prev =
          c.status != SavedCaseStatus.untested && c.status != status
              ? c.status
              : c.previousStatus;
      return c.copyWith(
        status: status,
        previousStatus: prev,
        lastTestedVersion: cleanVer.isNotEmpty ? cleanVer : c.lastTestedVersion,
        lastRunAtIso: DateTime.now().toIso8601String(),
        lastNote: note.trim().isNotEmpty ? note.trim() : c.lastNote,
        apiFingerprints: baselineFingerprints ?? c.apiFingerprints,
      );
    }).toList();
    await _persist(next);
  }

  Future<void> delete(String id) async {
    final List<SavedTestCaseModel> next =
        cases.value.where((SavedTestCaseModel c) => c.id != id).toList();
    await _persist(next);
  }

  Future<void> clearAll() async {
    await _persist(const <SavedTestCaseModel>[]);
  }

  /// Synchronizes build-time bundled test cases into local storage:
  /// - Preserves any prior `passed` / `failed` / `lastNote` verdict on matching IDs.
  /// - Removes stale `bundle:*` cases from earlier builds that are no longer
  ///   included in the current build's selected features.
  /// - Never deletes QA's locally recorded or Git-synced cases.
  Future<int> syncBundledCases(List<SavedTestCaseModel> bundledCases) async {
    final Map<String, SavedTestCaseModel> existingById =
        <String, SavedTestCaseModel>{
      for (final SavedTestCaseModel c in cases.value) c.id: c,
    };

    // Keep all non-bundled cases (QA local recordings + GitLab synced cases).
    final List<SavedTestCaseModel> kept =
        cases.value.where((SavedTestCaseModel c) => !c.isBundled).toList();

    final List<SavedTestCaseModel> mergedBundled = <SavedTestCaseModel>[];
    for (final SavedTestCaseModel incoming in bundledCases) {
      final SavedTestCaseModel? prev = existingById[incoming.id];
      if (prev != null) {
        mergedBundled.add(
          incoming.copyWith(
            status: prev.status,
            lastRunAtIso: prev.lastRunAtIso,
            lastNote: prev.lastNote,
          ),
        );
      } else {
        mergedBundled.add(incoming);
      }
    }

    final List<SavedTestCaseModel> next = <SavedTestCaseModel>[
      ...mergedBundled,
      ...kept,
    ];
    await _persist(next);
    return mergedBundled.length;
  }

  /// Downloads a Discord attachment link (`https://cdn.discordapp.com/...`)
  /// or any HTTPS JSON / bundle / share-code URL and imports all cases cleanly.
  Future<({List<SavedTestCaseModel> imported, String? error})> importFromInput(
    String input,
  ) async {
    final String trimmed = input.trim();
    if (trimmed.isEmpty) {
      return (
        imported: const <SavedTestCaseModel>[],
        error: 'Chưa có dữ liệu để nhập.'
      );
    }
    String payload = trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      try {
        final Response<String> res = await Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            responseType: ResponseType.plain,
          ),
        ).get<String>(trimmed);
        payload = res.data ?? '';
      } on Object catch (err) {
        return (
          imported: const <SavedTestCaseModel>[],
          error: 'Không tải được file từ link: $err',
        );
      }
    }

    final List<SavedTestCaseModel> parsed =
        SavedTestCaseModel.tryImportMany(payload);
    if (parsed.isEmpty) {
      return (
        imported: const <SavedTestCaseModel>[],
        error:
            'Không nhận diện được định dạng Case. Hãy dán Link file _session.json / _backup.json từ Discord hoặc mã autotestkit://casez/...',
      );
    }
    for (final SavedTestCaseModel c in parsed) {
      await upsert(c);
    }
    return (imported: parsed, error: null);
  }
}
