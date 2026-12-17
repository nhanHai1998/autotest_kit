import 'package:flutter/material.dart';

import '../../models/report_channel_model.dart';

/// Unified modern design tokens for all `autotest_kit` in-app screens & overlay.
class AutoTestColors {
  const AutoTestColors._();

  static const Color canvas = Color(0xFFF4F6FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFEEF2F6);

  static const Color ink = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF475569);
  static const Color inkMuted = Color(0xFF64748B);

  static const Color primary = Color(0xFF2563EB);
  static const Color primarySoft = Color(0xFFEFF6FF);

  static const Color success = Color(0xFF059669);
  static const Color successSoft = Color(0xFFECFDF5);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFFFBEB);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEF2F2);

  static const Color violet = Color(0xFF7C3AED);
  static const Color violetSoft = Color(0xFFF5F3FF);

  static const Color discord = Color(0xFF5865F2);
  static const Color discordSoft = Color(0xFFEEF2FF);

  static const Color jira = Color(0xFF0052CC);
  static const Color jiraSoft = Color(0xFFEFF6FF);

  static const Color webhook = Color(0xFF0284C7);
  static const Color webhookSoft = Color(0xFFF0F9FF);

  static const Color darkGlass = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);

  static Color accentForChannel(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return discord;
      case ReportChannelKind.jiraAutomation:
      case ReportChannelKind.jiraRest:
        return jira;
      case ReportChannelKind.customWebhook:
        return webhook;
    }
  }

  static Color softBgForChannel(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return discordSoft;
      case ReportChannelKind.jiraAutomation:
      case ReportChannelKind.jiraRest:
        return jiraSoft;
      case ReportChannelKind.customWebhook:
        return webhookSoft;
    }
  }

  static IconData iconForChannel(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return Icons.forum_rounded;
      case ReportChannelKind.jiraAutomation:
        return Icons.bolt_rounded;
      case ReportChannelKind.jiraRest:
        return Icons.bug_report_rounded;
      case ReportChannelKind.customWebhook:
        return Icons.webhook_rounded;
    }
  }

  static String subtitleForChannel(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return 'Ảnh khoanh, CSV Excel & YAML';
      case ReportChannelKind.jiraAutomation:
        return 'Tự tạo ticket qua Webhook';
      case ReportChannelKind.jiraRest:
        return 'REST API tạo Bug & gắn link';
      case ReportChannelKind.customWebhook:
        return 'Slack, Lark, Teams, Custom';
    }
  }
}
