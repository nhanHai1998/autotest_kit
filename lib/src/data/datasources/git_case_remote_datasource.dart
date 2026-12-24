import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:autotest_kit/src/models/models_src.dart';

part 'git_case_remote_datasource_ops.dart';

/// Descriptor of a single test case file discovered inside a Git repository.
class GitRemoteFileEntry {
  const GitRemoteFileEntry({required this.path, required this.name});

  final String path;
  final String name;

  bool get isYaml {
    final String lower = name.toLowerCase();
    return lower.endsWith('.yaml') || lower.endsWith('.yml');
  }

  bool get isJson => name.toLowerCase().endsWith('.json');
}

/// Result of pushing a test case file to GitLab / GitHub.
class GitPushFileResult {
  const GitPushFileResult({
    required this.success,
    required this.message,
    this.filePath = '',
  });

  final bool success;
  final String message;
  final String filePath;
}

/// Remote datasource talking directly to **GitLab REST API v4** (self-hosted or
/// gitlab.com) and **GitHub REST API v3** over HTTP/HTTPS via `Dio`.
///
/// Zero native git CLI required — works identically on Android, iOS, and desktop.
class GitCaseRemoteDatasource {
  const GitCaseRemoteDatasource();

  Dio _client(GitSuiteConfigModel config) {
    final Map<String, String> headers = <String, String>{};
    final String token = config.accessToken.trim();
    if (token.isNotEmpty) {
      if (config.provider == GitProviderType.gitlab) {
        headers['PRIVATE-TOKEN'] = token;
      } else {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: headers,
      ),
    );
  }

  /// Lists all `.json`, `.yaml`, and `.yml` case files under
  /// `config.directoryPath` on `config.branch`.
  Future<List<GitRemoteFileEntry>> listCaseFiles({
    required GitSuiteConfigModel config,
  }) async {
    if (!config.isConfigured) {
      throw StateError('Chưa cấu hình kho Git.');
    }
    return config.provider == GitProviderType.gitlab
        ? _listGitLabFiles(config)
        : _listGitHubFiles(config);
  }

  /// Downloads the raw UTF-8 text of a file at [filePath].
  Future<String> fetchFileContent({
    required GitSuiteConfigModel config,
    required String filePath,
  }) async {
    final Dio dio = _client(config);
    if (config.provider == GitProviderType.gitlab) {
      final String encodedFile = Uri.encodeComponent(filePath);
      final String url =
          '${config.normalizedBaseUrl}/api/v4/projects/${config.encodedProjectPath}'
          '/repository/files/$encodedFile/raw';
      final Response<String> res = await dio.get<String>(
        url,
        queryParameters: <String, Object?>{'ref': config.branch.trim()},
        options: Options(responseType: ResponseType.plain),
      );
      return res.data ?? '';
    }

    final String encodedPath =
        filePath.split('/').map(Uri.encodeComponent).join('/');
    final String url =
        '${config.normalizedBaseUrl}/repos/${config.projectPath.trim()}/contents/$encodedPath';
    final Response<String> res = await dio.get<String>(
      url,
      queryParameters: <String, Object?>{'ref': config.branch.trim()},
      options: Options(
        responseType: ResponseType.plain,
        headers: <String, String>{
          'Accept': 'application/vnd.github.raw+json',
        },
      ),
    );
    return res.data ?? '';
  }

  /// Creates or updates a case file directly in the remote Git repository.
  Future<GitPushFileResult> pushCaseFile({
    required GitSuiteConfigModel config,
    required String filePath,
    required String content,
    required String commitMessage,
  }) async {
    if (!config.isConfigured) {
      return const GitPushFileResult(
        success: false,
        message: 'Chưa cấu hình kho Git.',
      );
    }
    if (config.accessToken.trim().isEmpty) {
      return const GitPushFileResult(
        success: false,
        message: 'Cần nhập Access Token có quyền ghi (api / contents:write) để đẩy case lên Git.',
      );
    }
    try {
      return config.provider == GitProviderType.gitlab
          ? await _pushGitLabFile(
              config: config,
              filePath: filePath,
              content: content,
              commitMessage: commitMessage,
            )
          : await _pushGitHubFile(
              config: config,
              filePath: filePath,
              content: content,
              commitMessage: commitMessage,
            );
    } on DioException catch (e) {
      return GitPushFileResult(
        success: false,
        message: 'Đẩy lên ${config.provider.label} thất bại (${e.response?.statusCode ?? 'lỗi mạng'}): ${_extractGitErrorDetail(e)}',
      );
    } on Object catch (e) {
      return GitPushFileResult(
        success: false,
        message: 'Đẩy lên ${config.provider.label} thất bại: $e',
      );
    }
  }
}
