part of 'saved_test_case_model.dart';

SavedTestCaseModel _savedTestCaseFromJson(Map<String, Object?> json) {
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

  final List<Map<String, String>> parsedDataSets = <Map<String, String>>[];
  final Object? rawDataSets = json['dataSets'];
  if (rawDataSets is List<Object?>) {
    for (final Object? row in rawDataSets) {
      if (row is! Map<Object?, Object?>) continue;
      final Map<String, String> parsedRow = <String, String>{};
      for (final MapEntry<Object?, Object?> e in row.entries) {
        final String k = e.key?.toString().trim() ?? '';
        final String v = e.value?.toString() ?? '';
        if (k.isNotEmpty) parsedRow[k] = v;
      }
      if (parsedRow.isNotEmpty) {
        parsedDataSets.add(Map<String, String>.unmodifiable(parsedRow));
      }
    }
  }

  final List<ApiFingerprintModel> parsedFingerprints = <ApiFingerprintModel>[];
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
    businessType: str('businessType'),
    squad: str('squad'),
    feature: str('feature'),
    testerCode: AutoTestTaxonomy.normalizeTesterCode(str('testerCode')),
    environment: SavedTestCaseModel.normalizeEnvironment(str('environment')),
    envVariables: Map<String, String>.unmodifiable(parsedEnv),
    dataSets: List<Map<String, String>>.unmodifiable(parsedDataSets),
    requiredRole: str('requiredRole'),
    apiFingerprints: List<ApiFingerprintModel>.unmodifiable(parsedFingerprints),
  );
}

String _exportShareCode(SavedTestCaseModel model) {
  final Map<String, Object?> slim = <String, Object?>{
    'c': model.caseCode,
    't': model.title,
    if (model.expectedResult.isNotEmpty) 'e': model.expectedResult,
    if (model.route.isNotEmpty && model.route != '/') 'r': model.route,
    if (model.businessType.isNotEmpty) 'bt': model.businessType,
    if (model.squad.isNotEmpty) 'sq': model.squad,
    if (model.feature.isNotEmpty) 'ft': model.feature,
    if (model.testerCode.isNotEmpty) 'tc': model.testerCode,
    if (model.environment.isNotEmpty) 'env': model.environment,
    's': model.steps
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
            if (st.swipePath.isNotEmpty) 'sp': st.swipePath,
            if (st.tapPointPercent.isNotEmpty) 'p': st.tapPointPercent,
            if (st.tapLocalPercent.isNotEmpty) 'lp': st.tapLocalPercent,
            if (st.actionType == RecordedActionType.assertPin)
              'ar': st.assertRule.value,
            if (st.expectedValue.isNotEmpty) 'ev': st.expectedValue,
            if (st.whenCondition.isNotEmpty) 'wc': st.whenCondition,
          },
        )
        .toList(),
  };
  final List<int> compressed = gzip.encode(utf8.encode(jsonEncode(slim)));
  return 'autotestkit://casez/${base64Url.encode(compressed)}';
}

List<SavedTestCaseModel> _tryImportMany(String raw) {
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
                swipePath: sVal('sp'),
                tapPointPercent: sVal('p'),
                tapLocalPercent: sVal('lp'),
                assertRule: AssertRuleType.fromValue(sVal('ar')),
                expectedValue: sVal('ev'),
                whenCondition: sVal('wc'),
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
            businessType: m['bt'] is String ? m['bt']! as String : '',
            squad: m['sq'] is String ? m['sq']! as String : '',
            feature: m['ft'] is String ? m['ft']! as String : '',
            testerCode: m['tc'] is String ? m['tc']! as String : '',
            environment: m['env'] is String ? m['env']! as String : '',
            steps: List<RecordedStepModel>.unmodifiable(steps),
          ),
        ];
      }
    }
    if (trimmed.startsWith('autotestkit://case/')) {
      final String encoded = trimmed.substring('autotestkit://case/'.length);
      final String jsonStr = utf8.decode(base64Url.decode(encoded));
      return _tryImportMany(jsonStr);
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

String _exportBundleJson(List<SavedTestCaseModel> list) {
  return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'type': 'autotest_cases_bundle',
    'exportedAtIso': DateTime.now().toIso8601String(),
    'count': list.length,
    'cases': list.map((SavedTestCaseModel c) => c.toJson()).toList(),
  });
}
