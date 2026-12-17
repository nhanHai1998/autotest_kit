import 'package:flutter/material.dart';

import '../theme/autotest_theme.dart';

/// Responsive light scaffold shared across all `autotest_kit` screens.
/// Centers content cleanly on tablets (`maxWidth: 720`) so forms never stretch.
class AutoTestPageShell extends StatelessWidget {
  const AutoTestPageShell({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    required this.body,
    this.bottomBar,
    this.maxWidth = 1200,
    this.constrainBody = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Widget? bottomBar;
  final double maxWidth;
  final bool constrainBody;

  @override
  Widget build(BuildContext context) {
    final Widget content = constrainBody
        ? Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: body,
            ),
          )
        : body;

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: AutoTestColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AutoTestColors.primary,
          surface: AutoTestColors.surface,
        ),
      ),
      child: Scaffold(
        backgroundColor: AutoTestColors.canvas,
        appBar: AppBar(
          backgroundColor: AutoTestColors.surface,
          foregroundColor: AutoTestColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: AutoTestColors.border),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.ink,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
            ],
          ),
          actions: actions,
        ),
        body: content,
        bottomNavigationBar: bottomBar == null
            ? null
            : Container(
                decoration: const BoxDecoration(
                  color: AutoTestColors.surface,
                  border: Border(
                    top: BorderSide(color: AutoTestColors.border),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: constrainBody
                      ? Align(
                          heightFactor: 1,
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                              child: bottomBar,
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          child: bottomBar,
                        ),
                ),
              ),
      ),
    );
  }
}

/// Crisp white rounded container with subtle 1px hairline border.
class AutoTestCard extends StatelessWidget {
  const AutoTestCard({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AutoTestColors.primary,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AutoTestColors.border),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (title != null && title!.isNotEmpty) ...<Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 17, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title!,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Compact pill badge with optional leading status dot or icon.
class AutoTestBadge extends StatelessWidget {
  const AutoTestBadge({
    super.key,
    required this.label,
    required this.color,
    required this.backgroundColor,
    this.icon,
    this.showDot = false,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData? icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showDot) ...<Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft feedback banner (success / error / info).
class AutoTestStatusBanner extends StatelessWidget {
  const AutoTestStatusBanner({
    super.key,
    required this.message,
    required this.isSuccess,
    this.onClose,
  });

  final String message;
  final bool isSuccess;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final Color fg = isSuccess ? AutoTestColors.success : AutoTestColors.danger;
    final Color bg =
        isSuccess ? AutoTestColors.successSoft : AutoTestColors.dangerSoft;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isSuccess
                ? Icons.check_circle_rounded
                : Icons.error_outline_rounded,
            color: fg,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: fg,
                height: 1.35,
              ),
            ),
          ),
          if (onClose != null)
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onClose,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.close_rounded, size: 16, color: fg),
              ),
            ),
        ],
      ),
    );
  }
}

/// Clean filled input style shared across all forms.
InputDecoration autoTestInputDecoration({
  required String label,
  String? hint,
  IconData? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 13, color: AutoTestColors.inkMuted),
    labelStyle: const TextStyle(fontSize: 13, color: AutoTestColors.inkSecondary),
    filled: true,
    fillColor: AutoTestColors.surfaceSubtle,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 18, color: AutoTestColors.inkMuted),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AutoTestColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AutoTestColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AutoTestColors.primary, width: 1.6),
    ),
  );
}
