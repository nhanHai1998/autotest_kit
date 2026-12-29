import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';

/// Authentic Apple iOS (Human Interface Guidelines — iOS 18+ Inset Grouped &
/// Translucent Glass) design tokens for all `autotest_kit` screens and overlays.
class AutoTestColors {
  const AutoTestColors._();

  // iOS Grouped Light Surfaces
  static const Color canvas = Color(0xFFF2F2F7); // systemGroupedBackground
  static const Color surface = Color(0xFFFFFFFF); // secondarySystemGroupedBackground
  static const Color surfaceSubtle = Color(0xFFF2F2F7); // tertiarySystemFill
  static const Color fillTertiary = Color(0xFFEFEFF4);
  static const Color fillQuaternary = Color(0xFFE5E5EA);
  static const Color navBar = Color(0xFFF9F9FB); // translucent iOS nav bar
  static const Color border = Color(0xFFE5E5EA); // opaqueSeparator light
  static const Color divider = Color(0xFFD1D1D6); // iOS hairline separator
  static const Color grabber = Color(0xFFC7C7CC); // iOS sheet grabber pill

  // iOS Labels
  static const Color ink = Color(0xFF000000);
  static const Color inkSecondary = Color(0xFF3C3C43);
  static const Color inkMuted = Color(0xFF8E8E93);
  static const Color inkPlaceholder = Color(0xFFAEAEB2);

  // iOS System Accent Colors (Light)
  static const Color primary = Color(0xFF007AFF); // systemBlue
  static const Color primarySoft = Color(0xFFE8F2FF);
  static const Color primaryDark = Color(0xFF0055B8);

  static const Color success = Color(0xFF34C759); // systemGreen
  static const Color successSoft = Color(0xFFEAFBF0);
  static const Color successDark = Color(0xFF1E7E34);

  static const Color warning = Color(0xFFFF9500); // systemOrange
  static const Color warningSoft = Color(0xFFFFF4E5);
  static const Color warningDark = Color(0xFFB25000);

  static const Color danger = Color(0xFFFF3B30); // systemRed
  static const Color dangerSoft = Color(0xFFFFECEB);
  static const Color dangerDark = Color(0xFFC62828);

  static const Color violet = Color(0xFF5856D6); // systemIndigo
  static const Color violetSoft = Color(0xFFEEEEFC);
  static const Color violetDark = Color(0xFF3D3BB5);

  static const Color purple = Color(0xFFAF52DE); // systemPurple
  static const Color purpleSoft = Color(0xFFF6ECFC);

  static const Color teal = Color(0xFF30B0C7); // systemTeal
  static const Color tealSoft = Color(0xFFE6F7FA);

  static const Color pink = Color(0xFFFF2D55); // systemPink
  static const Color pinkSoft = Color(0xFFFFEBF0);

  // Brand accents tuned for iOS
  static const Color discord = Color(0xFF5865F2);
  static const Color discordSoft = Color(0xFFEEEEFF);

  static const Color jira = Color(0xFF007AFF);
  static const Color jiraSoft = Color(0xFFE8F2FF);

  static const Color webhook = Color(0xFF32ADE6); // systemCyan
  static const Color webhookSoft = Color(0xFFE8F7FD);

  // iOS Dark Glass / Control Center / Code Surface
  static const Color darkGlass = Color(0xFF1C1C1E);
  static const Color darkSurface = Color(0xFF2C2C2E);
  static const Color darkElevated = Color(0xFF3A3A3C);
  static const Color darkBorder = Color(0x26FFFFFF);
  static const Color darkPrimary = Color(0xFF0A84FF);
  static const Color darkSuccess = Color(0xFF30D158);
  static const Color darkWarning = Color(0xFFFFD60A);
  static const Color darkDanger = Color(0xFFFF453A);
  static const Color darkViolet = Color(0xFFBF5AF2);
  static const Color darkCyan = Color(0xFF64D2FF);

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

/// Consistent iOS corner radius scale across all `autotest_kit` surfaces.
class AutoTestRadii {
  const AutoTestRadii._();

  static const double xs = 8;
  static const double sm = 10;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Consistent iOS spacing scale.
class AutoTestSpacing {
  const AutoTestSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}
