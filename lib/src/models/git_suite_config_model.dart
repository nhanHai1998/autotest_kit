/// Supported Git hosting providers for syncing/pushing test case suites.
enum GitProviderType {
  gitlab('gitlab', 'GitLab'),
  github('github', 'GitHub');

  const GitProviderType(this.value, this.label);

  final String value;
  final String label;

  static GitProviderType fromValue(String raw) {
    final String lower = raw.trim().toLowerCase();
    for (final GitProviderType item in values) {
      if (item.value == lower) return item;
    }
    return GitProviderType.gitlab;
  }
}

/// Immutable configuration for connecting `autotest_kit` to a GitLab (self-hosted
/// or gitlab.com) or GitHub repository storing `.json` / `.yaml` test cases.
class GitSuiteConfigModel {
  const GitSuiteConfigModel({
    this.provider = GitProviderType.gitlab,
    this.baseUrl = 'https://gitlab.com',
    this.projectPath = '',
    this.branch = 'main',
    this.directoryPath = 'flows',
    this.accessToken = '',
  });

  /// Seeds defaults from `--dart-define` / `--dart-define-from-file` so QA never
  /// has to re-enter GitLab credentials on new builds.
  factory GitSuiteConfigModel.fromEnvironment() {
    const String rawProvider = String.fromEnvironment(
      'AUTOTEST_GIT_PROVIDER',
      defaultValue: 'gitlab',
    );
    const String rawBaseUrl = String.fromEnvironment('AUTOTEST_GIT_BASE_URL');
    const String rawProject = String.fromEnvironment('AUTOTEST_GIT_PROJECT');
    const String rawBranch = String.fromEnvironment(
      'AUTOTEST_GIT_BRANCH',
      defaultValue: 'main',
    );
    const String rawDir = String.fromEnvironment(
      'AUTOTEST_GIT_PATH',
      defaultValue: 'flows',
    );
    const String rawToken = String.fromEnvironment('AUTOTEST_GIT_TOKEN');

    final GitProviderType provider = GitProviderType.fromValue(rawProvider);
    final String fallbackHost = provider == GitProviderType.github
        ? 'https://api.github.com'
        : 'https://gitlab.com';

    return GitSuiteConfigModel(
      provider: provider,
      baseUrl: rawBaseUrl.trim().isNotEmpty ? rawBaseUrl.trim() : fallbackHost,
      projectPath: rawProject.trim(),
      branch: rawBranch.trim().isNotEmpty ? rawBranch.trim() : 'main',
      directoryPath: rawDir.trim(),
      accessToken: rawToken.trim(),
    );
  }

  factory GitSuiteConfigModel.fromJson(Map<String, Object?> json) {
    String str(String key, [String fallback = '']) {
      final Object? v = json[key];
      return v is String ? v : fallback;
    }

    final GitProviderType provider =
        GitProviderType.fromValue(str('provider', 'gitlab'));
    final String defaultHost = provider == GitProviderType.github
        ? 'https://api.github.com'
        : 'https://gitlab.com';

    return GitSuiteConfigModel(
      provider: provider,
      baseUrl: str('baseUrl', defaultHost),
      projectPath: str('projectPath'),
      branch: str('branch', 'main'),
      directoryPath: str('directoryPath', 'flows'),
      accessToken: str('accessToken'),
    );
  }

  final GitProviderType provider;
  final String baseUrl;

  /// GitLab: numeric project ID (e.g. `42`) or namespace path (`team/autotest`).
  /// GitHub: `owner/repo`.
  final String projectPath;
  final String branch;
  final String directoryPath;
  final String accessToken;

  bool get isConfigured =>
      normalizedBaseUrl.isNotEmpty &&
      projectPath.trim().isNotEmpty &&
      branch.trim().isNotEmpty;

  String get normalizedBaseUrl {
    String u = baseUrl.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  String get normalizedDirectoryPath {
    String d = directoryPath.trim();
    while (d.startsWith('/')) {
      d = d.substring(1);
    }
    while (d.endsWith('/')) {
      d = d.substring(0, d.length - 1);
    }
    return d;
  }

  String get encodedProjectPath => Uri.encodeComponent(projectPath.trim());

  String get shortSummary {
    if (!isConfigured) return 'Chưa kết nối kho Git';
    final String dir = normalizedDirectoryPath;
    final String pathPart = dir.isEmpty ? '' : '/$dir';
    return '${provider.label} · ${projectPath.trim()} (${branch.trim()})$pathPart';
  }

  GitSuiteConfigModel copyWith({
    GitProviderType? provider,
    String? baseUrl,
    String? projectPath,
    String? branch,
    String? directoryPath,
    String? accessToken,
  }) {
    return GitSuiteConfigModel(
      provider: provider ?? this.provider,
      baseUrl: baseUrl ?? this.baseUrl,
      projectPath: projectPath ?? this.projectPath,
      branch: branch ?? this.branch,
      directoryPath: directoryPath ?? this.directoryPath,
      accessToken: accessToken ?? this.accessToken,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'provider': provider.value,
        'baseUrl': normalizedBaseUrl,
        'projectPath': projectPath.trim(),
        'branch': branch.trim(),
        'directoryPath': normalizedDirectoryPath,
        'accessToken': accessToken.trim(),
      };
}
