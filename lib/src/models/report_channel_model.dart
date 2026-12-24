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
    this.threadId = '',
    this.threadName = '',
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
      threadId: extractDiscordThreadId(str('threadId')),
      threadName: str('threadName'),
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

  /// Optional Discord Thread ID (numeric snowflake) so reports post directly
  /// into a dedicated Thread (`?thread_id=...`) instead of the main channel.
  final String threadId;

  /// Optional Discord Forum thread title (e.g. `Vi ↔ Dev Hải` or `[EPM-5475]`)
  /// used to auto-create a Forum topic when [threadId] is not yet bound.
  final String threadName;

  /// Extracts a numeric Discord Thread ID from a raw ID, a Discord thread link
  /// (`https://discord.com/channels/<guildId>/<threadId>`), or a webhook URL
  /// containing `?thread_id=<threadId>`. Returns `''` if nothing matches.
  static String extractDiscordThreadId(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^\d{15,22}$').hasMatch(trimmed)) {
      return trimmed;
    }
    final Uri? parsed = Uri.tryParse(trimmed);
    if (parsed != null) {
      final String? queryThread = parsed.queryParameters['thread_id']?.trim();
      if (queryThread != null && RegExp(r'^\d{15,22}$').hasMatch(queryThread)) {
        return queryThread;
      }
      final List<String> segs = parsed.pathSegments;
      final int chIdx = segs.indexOf('channels');
      if (chIdx >= 0 && segs.length >= chIdx + 3) {
        final String candidate = segs[chIdx + 2].trim();
        if (RegExp(r'^\d{15,22}$').hasMatch(candidate)) {
          return candidate;
        }
      }
    }
    return '';
  }

  /// Effective Discord webhook URL with `?thread_id=` attached when [threadId]
  /// is configured on a Discord channel.
  String get effectiveDiscordUrl {
    final String base = url.trim();
    final String tid = extractDiscordThreadId(threadId);
    if (kind != ReportChannelKind.discord || base.isEmpty || tid.isEmpty) {
      return base;
    }
    final Uri? uri = Uri.tryParse(base);
    if (uri == null) return base;
    return uri
        .replace(
          queryParameters: <String, String>{
            ...uri.queryParameters,
            'thread_id': tid,
          },
        )
        .toString();
  }

  /// Topic title with the `{tester}` placeholder replaced by [testerName], so
  /// ONE channel config gives every tester their own topic
  /// (`Tester {tester}` -> `Tester Tèo`).
  String resolvedThreadName(String testerName) {
    final String raw = threadName.trim();
    if (raw.isEmpty) return '';
    final String who = testerName.trim().isEmpty ? 'Tester' : testerName.trim();
    return raw.replaceAll(RegExp(r'\{tester\}', caseSensitive: false), who);
  }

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
    if (kind == ReportChannelKind.discord) {
      final String tn = threadName.trim();
      final String tid = extractDiscordThreadId(threadId);
      if (tn.isNotEmpty) {
        return 'Chủ đề: $tn ($tail)';
      }
      if (tid.isNotEmpty) {
        final String shortTid =
            tid.length > 6 ? '...${tid.substring(tid.length - 6)}' : tid;
        return 'Thread #$shortTid ($tail)';
      }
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
    String? threadId,
    String? threadName,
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
      threadId: threadId ?? this.threadId,
      threadName: threadName ?? this.threadName,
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
        if (threadId.trim().isNotEmpty) 'threadId': threadId.trim(),
        if (threadName.trim().isNotEmpty) 'threadName': threadName.trim(),
      };
}
