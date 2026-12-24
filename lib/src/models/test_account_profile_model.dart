import 'dart:convert';

part 'test_account_profile_variables.dart';

/// Strongly-typed test account & environment variable profile stored locally
/// per device (or seeded via `--dart-define-from-file=.env.autotest.json`).
///
/// Enables safe, concurrent multi-tester execution against shared GitLab/GitHub
/// test suites: every tester binds their own isolated account/role/store on
/// device, and `InAppReplayEngine` dynamically substitutes `${USERNAME}`,
/// `${PASSWORD}`, `${TENANT_CODE}`, and custom `${KEY}` placeholders at runtime
/// while `PushCaseToGitUseCase` parameterizes credentials so real passwords are
/// never committed to Git.
class TestAccountProfileModel {
  const TestAccountProfileModel({
    required this.id,
    required this.label,
    this.environment = '',
    this.role = '',
    this.username = '',
    this.password = '',
    this.tenantCode = '',
    this.extraVariables = const <String, String>{},
  });

  factory TestAccountProfileModel.fromJson(Map<String, Object?> json) {
    String str(String key, [String fallback = '']) {
      final Object? v = json[key];
      return v is String ? v : fallback;
    }

    final Map<String, String> extras = <String, String>{};
    final Object? rawExtras = json['extraVariables'];
    if (rawExtras is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawExtras.entries) {
        final String k = e.key?.toString().trim() ?? '';
        final String v = e.value?.toString() ?? '';
        if (k.isNotEmpty) {
          extras[k] = v;
        }
      }
    }

    final String id = str('id').trim();
    final String label = str('label').trim();
    final String username = str('username').trim();
    return TestAccountProfileModel(
      id: id.isNotEmpty
          ? id
          : 'acc_${DateTime.now().microsecondsSinceEpoch}',
      label: label.isNotEmpty
          ? label
          : (username.isNotEmpty ? username : 'Tài khoản test'),
      environment: str('environment').trim(),
      role: str('role').trim(),
      username: username,
      password: str('password'),
      tenantCode: str('tenantCode').trim(),
      extraVariables: Map<String, String>.unmodifiable(extras),
    );
  }

  /// Reads pre-seeded test account profiles from `--dart-define` /
  /// `--dart-define-from-file=.env.autotest.json`.
  static List<TestAccountProfileModel> listFromEnvironment() {
    final List<TestAccountProfileModel> results = <TestAccountProfileModel>[];

    const String rawJson = String.fromEnvironment('AUTOTEST_ACCOUNTS_JSON');
    if (rawJson.trim().isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(rawJson);
        if (decoded is List<Object?>) {
          for (final Object? item in decoded) {
            if (item is Map<Object?, Object?>) {
              results.add(
                TestAccountProfileModel.fromJson(
                  item.map(
                    (Object? k, Object? v) =>
                        MapEntry<String, Object?>(k.toString(), v),
                  ),
                ),
              );
            }
          }
        }
      } on Object {
        // Ignore malformed build-time JSON array cleanly.
      }
    }

    const String envUser = String.fromEnvironment('AUTOTEST_LOGIN_USERNAME');
    const String envPass = String.fromEnvironment('AUTOTEST_LOGIN_PASSWORD');
    const String envTenant = String.fromEnvironment('AUTOTEST_LOGIN_TENANT');
    const String envLabel = String.fromEnvironment('AUTOTEST_LOGIN_LABEL');
    const String envRole = String.fromEnvironment('AUTOTEST_LOGIN_ROLE');
    const String envStage = String.fromEnvironment('AUTOTEST_LOGIN_ENV');

    if (envUser.trim().isNotEmpty || envPass.isNotEmpty) {
      final bool alreadyPresent = results.any(
        (TestAccountProfileModel a) =>
            a.username.trim() == envUser.trim() &&
            a.tenantCode.trim() == envTenant.trim(),
      );
      if (!alreadyPresent) {
        results.insert(
          0,
          TestAccountProfileModel(
            id: 'env_default_account',
            label: envLabel.trim().isNotEmpty
                ? envLabel.trim()
                : (envUser.trim().isNotEmpty
                    ? envUser.trim()
                    : 'Tài khoản mặc định'),
            environment: envStage.trim(),
            role: envRole.trim(),
            username: envUser.trim(),
            password: envPass,
            tenantCode: envTenant.trim(),
          ),
        );
      }
    }

    return List<TestAccountProfileModel>.unmodifiable(results);
  }

  static final RegExp placeholderPattern = RegExp(
    r'\$\{([A-Za-z0-9_.-]+)\}|\{\{([A-Za-z0-9_.-]+)\}\}',
  );

  final String id;
  final String label;
  final String environment;
  final String role;
  final String username;
  final String password;
  final String tenantCode;
  final Map<String, String> extraVariables;

  bool get hasCredentials =>
      username.trim().isNotEmpty || password.isNotEmpty;

  /// Human-readable masked username for safe display on cards/bars.
  String get maskedUsername {
    final String u = username.trim();
    if (u.isEmpty) return 'Chưa có tài khoản';
    if (u.length <= 4) return u;
    return '${u.substring(0, 3)}***${u.substring(u.length - 2)}';
  }

  /// Short subtitle combining role, environment, and masked username.
  String get summaryLine {
    final List<String> parts = <String>[];
    if (role.isNotEmpty) parts.add(role);
    if (environment.isNotEmpty) parts.add(environment);
    if (username.isNotEmpty) parts.add(maskedUsername);
    if (tenantCode.isNotEmpty) parts.add('Mã: $tenantCode');
    return parts.isEmpty ? 'Chưa có thông tin đăng nhập' : parts.join(' · ');
  }

  /// Builds a normalized uppercase variable lookup map for template
  /// substitution (`${USERNAME}`, `${PASSWORD}`, `${TENANT_CODE}`, etc.).
  Map<String, String> toVariableMap() => _buildAccountVariableMap(this);

  /// Resolves `${VAR}` / `{{VAR}}` placeholders in [raw] using this profile's
  /// variables (with optional [fallbackVariables] such as YAML `env:` defaults).
  ({String resolved, List<String> missingVariables}) resolveTemplate(
    String raw, {
    Map<String, String> fallbackVariables = const <String, String>{},
  }) =>
      _resolveAccountTemplate(
        this,
        raw,
        fallbackVariables: fallbackVariables,
      );

  /// Replaces literal credential values with `${USERNAME}`, `${PASSWORD}`,
  /// `${TENANT_CODE}`, or custom `${VAR}` placeholders so test cases pushed to
  /// GitLab/GitHub never leak real credentials and run safely across devices.
  String parameterizeValue(
    String raw, {
    bool isMaskedPassword = false,
  }) =>
      _parameterizeAccountValue(
        this,
        raw,
        isMaskedPassword: isMaskedPassword,
      );

  /// Formats [extraVariables] as `KEY=VALUE` lines for editing in forms.
  String formatExtraVariablesText() =>
      _formatAccountExtraVariables(extraVariables);

  /// Parses multi-line `KEY=VALUE` text into a clean variable map.
  static Map<String, String> parseExtraVariablesText(String raw) =>
      _parseAccountExtraVariables(raw);

  TestAccountProfileModel copyWith({
    String? id,
    String? label,
    String? environment,
    String? role,
    String? username,
    String? password,
    String? tenantCode,
    Map<String, String>? extraVariables,
  }) {
    return TestAccountProfileModel(
      id: id ?? this.id,
      label: label ?? this.label,
      environment: environment ?? this.environment,
      role: role ?? this.role,
      username: username ?? this.username,
      password: password ?? this.password,
      tenantCode: tenantCode ?? this.tenantCode,
      extraVariables: extraVariables ?? this.extraVariables,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'label': label,
        'environment': environment,
        'role': role,
        'username': username,
        'password': password,
        'tenantCode': tenantCode,
        if (extraVariables.isNotEmpty) 'extraVariables': extraVariables,
      };
}
