import 'dart:convert';

import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Single-responsibility UseCase: serializes an on-device [SavedTestCaseModel]
/// as clean JSON and pushes it directly to the configured GitLab/GitHub repo.
class PushCaseToGitUseCase {
  const PushCaseToGitUseCase({
    required SavedCasesRepository repository,
    GitCaseRemoteDatasource remoteDatasource = const GitCaseRemoteDatasource(),
  })  : _repository = repository,
        _remoteDatasource = remoteDatasource;

  final SavedCasesRepository _repository;
  final GitCaseRemoteDatasource _remoteDatasource;

  Future<GitPushFileResult> call({
    required SavedTestCaseModel testCase,
    required GitSuiteConfigModel config,
    String testerName = '',
    TestAccountProfileModel? activeAccount,
    bool sanitizeCredentials = true,
  }) async {
    final String filePath = testCase.sourcePath.isNotEmpty &&
            testCase.sourcePath.toLowerCase().endsWith('.json')
        ? testCase.sourcePath
        : _buildTargetPath(testCase: testCase, config: config);

    final SavedTestCaseModel prepared = sanitizeCredentials
        ? _sanitizeForGit(testCase: testCase, account: activeAccount)
        : testCase;

    final String prettyJson = const JsonEncoder.withIndent('  ').convert(
      prepared.copyWith(sourcePath: filePath).toJson(),
    );
    final String who = testerName.trim().isNotEmpty ? ' by $testerName' : '';
    final String commitMsg =
        'test(autotest): add/update ${testCase.caseCode} - ${testCase.title}$who';

    final GitPushFileResult result = await _remoteDatasource.pushCaseFile(
      config: config,
      filePath: filePath,
      content: '$prettyJson\n',
      commitMessage: commitMsg,
    );

    if (result.success) {
      final List<String> segs =
          filePath.split('/').where((String s) => s.isNotEmpty).toList();
      final String group = segs.length >= 2 ? segs[segs.length - 2] : 'git';
      await _repository.upsert(
        testCase.copyWith(sourcePath: filePath, groupName: group),
      );
    }
    return result;
  }

  static SavedTestCaseModel _sanitizeForGit({
    required SavedTestCaseModel testCase,
    TestAccountProfileModel? account,
  }) {
    final TestAccountProfileModel sanitizer = account ??
        const TestAccountProfileModel(id: 'default', label: 'default');
    final List<RecordedStepModel> cleanSteps = testCase.steps
        .map((RecordedStepModel step) {
          if (step.actionType != RecordedActionType.input) return step;
          final String nextVal = sanitizer.parameterizeValue(
            step.textValue,
            isMaskedPassword: step.masked,
          );
          if (nextVal == step.textValue) return step;
          return step.copyWith(textValue: nextVal);
        })
        .toList();
    return testCase.copyWith(steps: cleanSteps);
  }

  static String _buildTargetPath({
    required SavedTestCaseModel testCase,
    required GitSuiteConfigModel config,
  }) {
    final String dir = config.normalizedDirectoryPath;
    final String codeSlug = _slug(
      testCase.caseCode.isNotEmpty ? testCase.caseCode : testCase.title,
    );
    final String fileName = '${codeSlug.isEmpty ? 'case' : codeSlug}.json';
    return dir.isEmpty ? fileName : '$dir/$fileName';
  }

  static String _slug(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}
