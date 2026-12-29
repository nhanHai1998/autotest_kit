import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_taxonomy.dart';

part 'saved_test_case_codec.dart';
part 'saved_test_case_slug.dart';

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
    this.businessType = '',
    this.squad = '',
    this.feature = '',
    this.testerCode = '',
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
      testerCode: AutoTestTaxonomy.normalizeTesterCode(session.testerName),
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
    return _suggestCaseCode(
      title: title,
      existing: existing,
      taskKey: taskKey,
    );
  }

  factory SavedTestCaseModel.fromJson(Map<String, Object?> json) =>
      _savedTestCaseFromJson(json);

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
  final String businessType;
  final String squad;
  final String feature;
  final String testerCode;
  final Map<String, String> envVariables;

  /// Effective normalized tester code (explicit [testerCode], or extracted from
  /// [caseCode] when older cases embed it).
  String get effectiveTesterCode {
    final String explicit = AutoTestTaxonomy.normalizeTesterCode(testerCode);
    if (explicit.isNotEmpty) return explicit;
    return AutoTestTaxonomy.extractTesterCodeFromCaseCode(caseCode);
  }

  /// Effective squad key (explicit [squad] or inferred from [groupName]).
  String get effectiveSquad =>
      AutoTestTaxonomy.resolveSquad(squad: squad, groupName: groupName);

  /// Effective feature key (explicit [feature] or inferred from [groupName]).
  String get effectiveFeature =>
      AutoTestTaxonomy.resolveFeature(feature: feature, groupName: groupName);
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

  /// Number of steps flagged for interactive QA input at replay time (OTP,
  /// change-password, or dynamic data).
  int get manualInputStepCount =>
      steps.where((RecordedStepModel s) => s.requiresManualInput).length;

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
    String? caseCode,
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
    String? businessType,
    String? squad,
    String? feature,
    String? testerCode,
    Map<String, String>? envVariables,
    String? requiredRole,
    List<ApiFingerprintModel>? apiFingerprints,
  }) {
    return SavedTestCaseModel(
      id: id,
      caseCode: caseCode ?? this.caseCode,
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
      businessType: businessType ?? this.businessType,
      squad: squad ?? this.squad,
      feature: feature ?? this.feature,
      testerCode: testerCode ?? this.testerCode,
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
        if (businessType.isNotEmpty) 'businessType': businessType,
        if (squad.isNotEmpty) 'squad': squad,
        if (feature.isNotEmpty) 'feature': feature,
        if (testerCode.isNotEmpty) 'testerCode': testerCode,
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
  String exportShareCode() => _exportShareCode(this);

  static SavedTestCaseModel? tryImportShareCode(String raw) {
    final List<SavedTestCaseModel> many = tryImportMany(raw);
    return many.isEmpty ? null : many.first;
  }

  /// Parses 1 or multiple cases from:
  /// - GZIP short code (`autotestkit://casez/...`)
  /// - Legacy Base64 code (`autotestkit://case/...`)
  /// - Multi-case backup bundle JSON (`autotest_cases_bundle`)
  /// - Single `SavedTestCaseModel` JSON or Discord `_session.json`
  static List<SavedTestCaseModel> tryImportMany(String raw) =>
      _tryImportMany(raw);

  /// Exports a list of saved cases as a portable JSON backup bundle.
  static String exportBundleJson(List<SavedTestCaseModel> list) =>
      _exportBundleJson(list);
}
