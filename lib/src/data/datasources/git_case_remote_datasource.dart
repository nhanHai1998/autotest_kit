import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:autotest_kit/src/models/models_src.dart';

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

  static const List<String> _ignoredFileNames = <String>[
    'config.yaml',
    'config.yml',
    'package.json',
    'tsconfig.json',
    'index.json',
  ];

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
        message: 'Đẩy lên ${config.provider.label} thất bại (${e.response?.statusCode ?? 'lỗi mạng'}): ${_extractErrorDetail(e)}',
      );
    } on Object catch (e) {
      return GitPushFileResult(
        success: false,
        message: 'Đẩy lên ${config.provider.label} thất bại: $e',
      );
    }
  }

  Future<List<GitRemoteFileEntry>> _listGitLabFiles(
    GitSuiteConfigModel config,
  ) async {
    final Dio dio = _client(config);
    final List<GitRemoteFileEntry> results = <GitRemoteFileEntry>[];
    var page = 1;

    while (page <= 10) {
      final String url =
          '${config.normalizedBaseUrl}/api/v4/projects/${config.encodedProjectPath}/repository/tree';
      final Map<String, Object?> params = <String, Object?>{
        'recursive': true,
        'ref': config.branch.trim(),
        'per_page': 100,
        'page': page,
      };
      if (config.normalizedDirectoryPath.isNotEmpty) {
        params['path'] = config.normalizedDirectoryPath;
      }

      final Response<Object?> res = await dio.get<Object?>(
        url,
        queryParameters: params,
      );
      final Object? body = res.data;
      if (body is List<Object?>) {
        for (final Object? raw in body) {
          if (raw is! Map<Object?, Object?>) continue;
          final String type = raw['type']?.toString() ?? '';
          final String path = raw['path']?.toString() ?? '';
          final String name = raw['name']?.toString() ?? '';
          if (type == 'blob' && _isSupportedCaseFile(name, path)) {
            results.add(GitRemoteFileEntry(path: path, name: name));
          }
        }
      }

      final String nextPage = res.headers.value('x-next-page') ?? '';
      final int? parsedNext = int.tryParse(nextPage);
      if (parsedNext == null || parsedNext <= page) break;
      page = parsedNext;
    }

    return results;
  }

  Future<List<GitRemoteFileEntry>> _listGitHubFiles(
    GitSuiteConfigModel config,
  ) async {
    final Dio dio = _client(config);
    final String branchEncoded = Uri.encodeComponent(config.branch.trim());
    final String url =
        '${config.normalizedBaseUrl}/repos/${config.projectPath.trim()}/git/trees/$branchEncoded';
    final Response<Object?> res = await dio.get<Object?>(
      url,
      queryParameters: <String, Object?>{'recursive': 1},
    );
    final List<GitRemoteFileEntry> results = <GitRemoteFileEntry>[];
    final String prefix = config.normalizedDirectoryPath;

    final Object? body = res.data;
    if (body is Map<Object?, Object?>) {
      final Object? tree = body['tree'];
      if (tree is List<Object?>) {
        for (final Object? raw in tree) {
          if (raw is! Map<Object?, Object?>) continue;
          final String type = raw['type']?.toString() ?? '';
          final String path = raw['path']?.toString() ?? '';
          if (type != 'blob') continue;
          if (prefix.isNotEmpty &&
              path != prefix &&
              !path.startsWith('$prefix/')) {
            continue;
          }
          final String name = path.split('/').last;
          if (_isSupportedCaseFile(name, path)) {
            results.add(GitRemoteFileEntry(path: path, name: name));
          }
        }
      }
    }
    return results;
  }

  Future<GitPushFileResult> _pushGitLabFile({
    required GitSuiteConfigModel config,
    required String filePath,
    required String content,
    required String commitMessage,
  }) async {
    final Dio dio = _client(config);
    final String encodedFile = Uri.encodeComponent(filePath);
    final String url =
        '${config.normalizedBaseUrl}/api/v4/projects/${config.encodedProjectPath}'
        '/repository/files/$encodedFile';
    final Map<String, Object?> payload = <String, Object?>{
      'branch': config.branch.trim(),
      'content': content,
      'commit_message': commitMessage,
    };

    bool exists = false;
    try {
      await dio.head<Object?>(
        url,
        queryParameters: <String, Object?>{'ref': config.branch.trim()},
      );
      exists = true;
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
    }

    if (exists) {
      await dio.put<Object?>(url, data: payload);
    } else {
      await dio.post<Object?>(url, data: payload);
    }
    return GitPushFileResult(
      success: true,
      message: 'Đã đẩy "$filePath" lên GitLab (${config.branch}).',
      filePath: filePath,
    );
  }

  Future<GitPushFileResult> _pushGitHubFile({
    required GitSuiteConfigModel config,
    required String filePath,
    required String content,
    required String commitMessage,
  }) async {
    final Dio dio = _client(config);
    final String encodedPath =
        filePath.split('/').map(Uri.encodeComponent).join('/');
    final String url =
        '${config.normalizedBaseUrl}/repos/${config.projectPath.trim()}/contents/$encodedPath';

    String? existingSha;
    try {
      final Response<Object?> meta = await dio.get<Object?>(
        url,
        queryParameters: <String, Object?>{'ref': config.branch.trim()},
      );
      if (meta.data is Map<Object?, Object?>) {
        existingSha = (meta.data! as Map<Object?, Object?>)['sha']?.toString();
      }
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
    }

    final Map<String, Object?> payload = <String, Object?>{
      'message': commitMessage,
      'branch': config.branch.trim(),
      'content': base64Encode(utf8.encode(content)),
      if (existingSha != null && existingSha.isNotEmpty) 'sha': existingSha,
    };
    await dio.put<Object?>(url, data: payload);
    return GitPushFileResult(
      success: true,
      message: 'Đã đẩy "$filePath" lên GitHub (${config.branch}).',
      filePath: filePath,
    );
  }

  static bool _isSupportedCaseFile(String name, String path) {
    final String lower = name.toLowerCase();
    if (lower.startsWith('.') || path.contains('/.')) return false;
    if (_ignoredFileNames.contains(lower)) return false;
    return lower.endsWith('.json') ||
        lower.endsWith('.yaml') ||
        lower.endsWith('.yml');
  }

  static String _extractErrorDetail(DioException e) {
    final Object? data = e.response?.data;
    if (data is Map<Object?, Object?>) {
      final Object? msg = data['message'] ?? data['error'];
      if (msg != null) return msg.toString();
    }
    return e.message ?? 'Không rõ lỗi';
  }
}
