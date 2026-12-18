import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';

/// Authentic Apple iOS (Human Interface Guidelines) design tokens for all
/// `autotest_kit` screens and floating controls.
class AutoTestColors {
  const AutoTestColors._();

  // iOS Grouped Light Surfaces
  static const Color canvas = Color(0xFFF2F2F7); // systemGroupedBackground
  static const Color surface = Color(0xFFFFFFFF); // secondarySystemGroupedBackground
  static const Color surfaceSubtle = Color(0xFFF2F2F7); // systemFill light
  static const Color navBar = Color(0xFFF9F9FB); // translucent iOS nav bar
  static const Color border = Color(0xFFE5E5EA); // opaqueSeparator light
  static const Color divider = Color(0xFFD1D1D6); // iOS hairline separator

  // iOS Labels
  static const Color ink = Color(0xFF000000);
  static const Color inkSecondary = Color(0xFF3C3C43);
  static const Color inkMuted = Color(0xFF8E8E93);

  // iOS System Accent Colors
  static const Color primary = Color(0xFF007AFF); // systemBlue
  static const Color primarySoft = Color(0xFFE5F1FF);

  static const Color success = Color(0xFF34C759); // systemGreen
  static const Color successSoft = Color(0xFFEAFBF0);

  static const Color warning = Color(0xFFFF9500); // systemOrange
  static const Color warningSoft = Color(0xFFFFF4E5);

  static const Color danger = Color(0xFFFF3B30); // systemRed
  static const Color dangerSoft = Color(0xFFFFECEB);

  static const Color violet = Color(0xFF5856D6); // systemIndigo
  static const Color violetSoft = Color(0xFFEEEEFC);

  // Brand accents tuned for iOS
  static const Color discord = Color(0xFF5865F2);
  static const Color discordSoft = Color(0xFFEEEEFF);

  static const Color jira = Color(0xFF007AFF);
  static const Color jiraSoft = Color(0xFFE5F1FF);

  static const Color webhook = Color(0xFF32ADE6); // systemCyan
  static const Color webhookSoft = Color(0xFFE8F7FD);

  // iOS Dark Glass / Code Surface
  static const Color darkGlass = Color(0xFF1C1C1E);
  static const Color darkSurface = Color(0xFF2C2C2E);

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
        return CupertinoIcons.chat_bubble_2_fill;
      case ReportChannelKind.jiraAutomation:
        return CupertinoIcons.bolt_fill;
      case ReportChannelKind.jiraRest:
        return CupertinoIcons.ant_fill;
      case ReportChannelKind.customWebhook:
        return CupertinoIcons.link;
    }
  }

  static String subtitleForChannel(ReportChannelKind kind) {
    switch (kind) {
      case ReportChannelKind.discord:
        return 'Ảnh khoanh, Excel & YAML';
      case ReportChannelKind.jiraAutomation:
        return 'Tự tạo ticket qua Webhook';
      case ReportChannelKind.jiraRest:
        return 'REST API tạo Bug & link';
      case ReportChannelKind.customWebhook:
        return 'Slack, Lark, Teams, Custom';
    }
  }
}
