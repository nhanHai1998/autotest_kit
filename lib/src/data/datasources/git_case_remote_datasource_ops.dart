part of 'git_case_remote_datasource.dart';

const List<String> _ignoredGitCaseFileNames = <String>[
  'config.yaml',
  'config.yml',
  'package.json',
  'tsconfig.json',
  'index.json',
];

extension _GitCaseRemoteDatasourceOps on GitCaseRemoteDatasource {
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
          if (type == 'blob' && _isSupportedGitCaseFile(name, path)) {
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
          if (_isSupportedGitCaseFile(name, path)) {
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
}

bool _isSupportedGitCaseFile(String name, String path) {
  final String lower = name.toLowerCase();
  if (lower.startsWith('.') || path.contains('/.')) return false;
  if (_ignoredGitCaseFileNames.contains(lower)) return false;
  return lower.endsWith('.json') ||
      lower.endsWith('.yaml') ||
      lower.endsWith('.yml');
}

String _extractGitErrorDetail(DioException e) {
  final Object? data = e.response?.data;
  if (data is Map<Object?, Object?>) {
    final Object? msg = data['message'] ?? data['error'];
    if (msg != null) return msg.toString();
  }
  return e.message ?? 'Không rõ lỗi';
}
