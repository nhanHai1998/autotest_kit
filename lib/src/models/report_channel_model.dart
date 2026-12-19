/// Supported built-in reporting channel types that users/QA can bind directly
/// from the in-app Settings screen without rebuilding the app.
enum ReportChannelKind {
  discord('discord', 'Discord Webhook'),
  jiraAutomation('jira_automation', 'Jira Automation Webhook'),
  jiraRest('jira_rest', 'Jira REST API'),
  customWebhook('custom_webhook', 'Slack / Lark / Custom Webhook');

  const ReportChannelKind(this.value, this.label);

  final String value;
  final String label;

  static ReportChannelKind fromValue(String raw) {
    for (final ReportChannelKind item in values) {
      if (item.value == raw) return item;
    }
    return ReportChannelKind.customWebhook;
  }
}

/// One user-bound destination channel persisted locally on device.
class ReportChannelModel {
  const ReportChannelModel({
    required this.id,
    required this.kind,
    required this.name,
    this.url = '',
    this.projectKey = '',
    this.issueType = 'Bug',
    this.email = '',
    this.apiToken = '',
    this.authHeader = '',
    this.enabledByDefault = true,
    this.moduleTags = '',
  });

  factory ReportChannelModel.fromJson(Map<String, Object?> json) {
    String str(String key, [String fallback = '']) {
      final Object? v = json[key];
      return v is String ? v : fallback;
    }

    return ReportChannelModel(
      id: str('id'),
      kind: ReportChannelKind.fromValue(str('kind')),
      name: str('name'),
      url: str('url'),
      projectKey: str('projectKey'),
      issueType: str('issueType', 'Bug'),
      email: str('email'),
      apiToken: str('apiToken'),
      authHeader: str('authHeader'),
      enabledByDefault: json['enabledByDefault'] != false,
      moduleTags: str('moduleTags'),
    );
  }

  final String id;
  final ReportChannelKind kind;
  final String name;
  final String url;
  final String projectKey;
  final String issueType;
  final String email;
  final String apiToken;
  final String authHeader;
  final bool enabledByDefault;

  /// Optional comma-separated module/route keywords (e.g. `bill, order, payment`)
  /// so bug/session reports automatically pre-select the owning Dev's channel.
  final String moduleTags;

  /// Returns `true` when [route] matches any configured keyword in [moduleTags].
  bool matchesRoute(String route) {
    final String rawTags = moduleTags.trim().toLowerCase();
    final String cleanRoute = route.trim().toLowerCase();
    if (rawTags.isEmpty || cleanRoute.isEmpty) return false;
    for (final String tag in rawTags.split(',')) {
      final String t = tag.trim();
      if (t.isNotEmpty && cleanRoute.contains(t)) {
        return true;
      }
    }
    return false;
  }

  bool get isValid {
    if (url.trim().isEmpty) return false;
    if (kind == ReportChannelKind.jiraRest) {
      return projectKey.trim().isNotEmpty &&
          email.trim().isNotEmpty &&
          apiToken.trim().isNotEmpty;
    }
    return true;
  }

  /// Safe display summary (never reveals full secret token/URL).
  String get safeSummary {
    final String u = url.trim();
    final String tail = u.length >= 6 ? '...${u.substring(u.length - 6)}' : u;
    if (kind == ReportChannelKind.jiraRest) {
      return '${kind.label} · $projectKey ($tail)';
    }
    return '${kind.label} ($tail)';
  }

  ReportChannelModel copyWith({
    String? id,
    ReportChannelKind? kind,
    String? name,
    String? url,
    String? projectKey,
    String? issueType,
    String? email,
    String? apiToken,
    String? authHeader,
    bool? enabledByDefault,
    String? moduleTags,
  }) {
    return ReportChannelModel(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      url: url ?? this.url,
      projectKey: projectKey ?? this.projectKey,
      issueType: issueType ?? this.issueType,
      email: email ?? this.email,
      apiToken: apiToken ?? this.apiToken,
      authHeader: authHeader ?? this.authHeader,
      enabledByDefault: enabledByDefault ?? this.enabledByDefault,
      moduleTags: moduleTags ?? this.moduleTags,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.value,
        'name': name,
        'url': url,
        'projectKey': projectKey,
        'issueType': issueType,
        'email': email,
        'apiToken': apiToken,
        'authHeader': authHeader,
        'enabledByDefault': enabledByDefault,
        if (moduleTags.trim().isNotEmpty) 'moduleTags': moduleTags.trim(),
      };
}
