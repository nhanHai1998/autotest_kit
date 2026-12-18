import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// iOS-style grouped scaffold (`#F2F2F7` canvas, crisp `#F9F9FB` navigation bar
/// with `0.5px` hairline separator, and iOS back chevron).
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
        splashFactory: InkSparkle.splashFactory,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AutoTestColors.primary,
          primary: AutoTestColors.primary,
          surface: AutoTestColors.surface,
        ),
      ),
      child: Scaffold(
        backgroundColor: AutoTestColors.canvas,
        appBar: AppBar(
          backgroundColor: AutoTestColors.navBar,
          foregroundColor: AutoTestColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: Navigator.of(context).canPop()
              ? CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Icon(
                    CupertinoIcons.chevron_back,
                    color: AutoTestColors.primary,
                    size: 26,
                  ),
                )
              : null,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(0.6),
            child: Divider(
              height: 0.6,
              thickness: 0.6,
              color: AutoTestColors.divider,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.ink,
                  letterSpacing: -0.35,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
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
                  color: AutoTestColors.navBar,
                  border: Border(
                    top: BorderSide(color: AutoTestColors.divider, width: 0.6),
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
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                              child: bottomBar,
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                          child: bottomBar,
                        ),
                ),
              ),
      ),
    );
  }
}

/// iOS Inset Grouped section: crisp uppercase iOS header outside, pure `#FFFFFF`
/// rounded card (`14px`) inside with soft iOS elevation & no harsh borders.
class AutoTestCard extends StatelessWidget {
  const AutoTestCard({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AutoTestColors.primary,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(14),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (title != null && title!.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 4, 7),
            child: Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 15, color: iconColor),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title!.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.inkMuted,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            subtitle!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ],
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          padding: padding,
          child: child,
        ),
      ],
    );
  }
}

/// Compact iOS pill badge with optional leading dot or icon.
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
            const SizedBox(width: 5),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft iOS callout banner (success / error).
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isSuccess
                ? CupertinoIcons.check_mark_circled_solid
                : CupertinoIcons.exclamationmark_circle_fill,
            color: fg,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isSuccess
                    ? const Color(0xFF1B5E20)
                    : const Color(0xFFB71C1C),
                height: 1.35,
              ),
            ),
          ),
          if (onClose != null)
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(24, 24),
              onPressed: onClose,
              child: Icon(
                CupertinoIcons.xmark_circle_fill,
                size: 18,
                color: fg.withValues(alpha: 0.7),
              ),
            ),
        ],
      ),
    );
  }
}

/// Soft borderless iOS filled text field decoration (`#F2F2F7` fill, `10px`
/// corners, Apple Blue focus ring).
InputDecoration autoTestInputDecoration({
  required String label,
  String? hint,
  IconData? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 13.5, color: AutoTestColors.inkMuted),
    labelStyle: const TextStyle(
      fontSize: 13.5,
      color: AutoTestColors.inkMuted,
    ),
    floatingLabelStyle: const TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: AutoTestColors.primary,
    ),
    filled: true,
    fillColor: AutoTestColors.surfaceSubtle,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 18, color: AutoTestColors.inkMuted),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AutoTestColors.primary, width: 1.4),
    ),
  );
}
