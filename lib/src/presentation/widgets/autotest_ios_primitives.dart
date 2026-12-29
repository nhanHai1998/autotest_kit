import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Visual hierarchy of an iOS-styled [AutoTestButton].
enum AutoTestButtonVariant {
  /// Solid Apple accent fill with white label (primary CTA).
  primary,

  /// Soft tinted pill/squircle with colored label (secondary CTA).
  tonal,

  /// Subtle neutral gray surface (`#EFEFF4`) with dark ink label (cancel/neutral).
  secondary,

  /// Solid or tinted destructive red action.
  destructive,

  /// Borderless iOS text/icon button.
  plain,
}

/// Height & density presets for [AutoTestButton].
enum AutoTestButtonSize { compact, regular, large }

/// Authentic iOS button primitive built on [CupertinoButton] with smooth press
/// opacity, rounded corners, optional leading icon, and inline loading spinner.
class AutoTestButton extends StatelessWidget {
  const AutoTestButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AutoTestButtonVariant.primary,
    this.size = AutoTestButtonSize.regular,
    this.color,
    this.loading = false,
    this.expanded = false,
    this.pill = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AutoTestButtonVariant variant;
  final AutoTestButtonSize size;
  final Color? color;
  final bool loading;
  final bool expanded;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !loading;
    final Color accent = color ??
        (variant == AutoTestButtonVariant.destructive
            ? AutoTestColors.danger
            : AutoTestColors.primary);

    final (Color bg, Color fg) = switch (variant) {
      AutoTestButtonVariant.primary => (accent, Colors.white),
      AutoTestButtonVariant.destructive => (accent, Colors.white),
      AutoTestButtonVariant.tonal => (
          accent.withValues(alpha: 0.13),
          accent,
        ),
      AutoTestButtonVariant.secondary => (
          AutoTestColors.fillTertiary,
          AutoTestColors.ink,
        ),
      AutoTestButtonVariant.plain => (Colors.transparent, accent),
    };

    final (double minH, EdgeInsets pad, double fontSize, double iconSize) =
        switch (size) {
      AutoTestButtonSize.compact => (
          32.0,
          const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          12.5,
          14.5,
        ),
      AutoTestButtonSize.regular => (
          40.0,
          const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          13.5,
          16.0,
        ),
      AutoTestButtonSize.large => (
          46.0,
          const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          15.0,
          18.0,
        ),
    };

    final double radius = pill
        ? AutoTestRadii.pill
        : (size == AutoTestButtonSize.compact
            ? AutoTestRadii.sm
            : AutoTestRadii.md);

    final Widget content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (loading) ...<Widget>[
          CupertinoActivityIndicator(
            radius: size == AutoTestButtonSize.compact ? 6.5 : 8,
            color: fg,
          ),
          const SizedBox(width: 7),
        ] else if (icon != null) ...<Widget>[
          Icon(icon, size: iconSize, color: fg),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: fg,
              letterSpacing: -0.2,
              height: 1.15,
            ),
          ),
        ),
      ],
    );

    final Widget btn = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(0, minH),
      onPressed: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: enabled ? 1.0 : 0.45,
        child: Container(
          height: minH,
          padding: variant == AutoTestButtonVariant.plain
              ? const EdgeInsets.symmetric(horizontal: 8)
              : EdgeInsets.symmetric(horizontal: pad.horizontal / 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
          ),
          alignment: Alignment.center,
          child: content,
        ),
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

/// Circular iOS-style icon button (used in headers, cards, sheets, toolbars).
class AutoTestIconButton extends StatelessWidget {
  const AutoTestIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.color = AutoTestColors.inkSecondary,
    this.backgroundColor,
    this.size = 32,
    this.iconSize = 16,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final Color? backgroundColor;
  final double size;
  final double iconSize;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final Widget button = CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(size, size),
      onPressed: onPressed,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor ?? AutoTestColors.fillTertiary,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: iconSize,
          color: onPressed == null ? color.withValues(alpha: 0.4) : color,
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Compact iOS-style selectable pill chip replacing Material `ChoiceChip` /
/// `FilterChip` / `ActionChip`.
class AutoTestChip extends StatelessWidget {
  const AutoTestChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.color = AutoTestColors.primary,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 5 : 7,
        ),
        decoration: BoxDecoration(
          color: selected ? color : AutoTestColors.fillTertiary,
          borderRadius: BorderRadius.circular(AutoTestRadii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(
                icon,
                size: compact ? 13 : 14,
                color: selected ? Colors.white : AutoTestColors.inkSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? Colors.white : AutoTestColors.inkSecondary,
                  letterSpacing: -0.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// iOS-style compact search bar with clear button.
class AutoTestSearchField extends StatelessWidget {
  const AutoTestSearchField({
    super.key,
    this.controller,
    this.placeholder = 'Tìm kiếm...',
    this.onChanged,
    this.onClear,
  });

  final TextEditingController? controller;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return CupertinoSearchTextField(
      controller: controller,
      placeholder: placeholder,
      onChanged: onChanged,
      onSuffixTap: () {
        controller?.clear();
        onChanged?.call('');
        onClear?.call();
      },
      backgroundColor: AutoTestColors.fillQuaternary.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(AutoTestRadii.sm),
      style: const TextStyle(
        fontSize: 14,
        color: AutoTestColors.ink,
        letterSpacing: -0.15,
      ),
      placeholderStyle: const TextStyle(
        fontSize: 14,
        color: AutoTestColors.inkMuted,
      ),
      prefixInsets: const EdgeInsetsDirectional.fromSTEB(9, 0, 4, 0),
      suffixInsets: const EdgeInsetsDirectional.fromSTEB(0, 0, 8, 0),
    );
  }
}

/// Clean iOS-style empty state view with soft circular icon badge.
class AutoTestEmptyState extends StatelessWidget {
  const AutoTestEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.accent = AutoTestColors.primary,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color accent;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 26, color: accent),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.ink,
                letterSpacing: -0.25,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AutoTestColors.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Authentic iOS sheet container with top grabber pill, clean title bar with
/// circular `xmark` close button, hairline separator, and safe bottom inset.
class AutoTestSheetContainer extends StatelessWidget {
  const AutoTestSheetContainer({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingColor = AutoTestColors.primary,
    this.trailing,
    required this.child,
    this.footer,
    this.backgroundColor = AutoTestColors.canvas,
    this.maxHeightFactor = 0.88,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color leadingColor;
  final Widget? trailing;
  final Widget child;
  final Widget? footer;
  final Color backgroundColor;
  final double maxHeightFactor;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final double maxH = MediaQuery.sizeOf(context).height * maxHeightFactor;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AutoTestRadii.sheet),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4.5,
                decoration: BoxDecoration(
                  color: AutoTestColors.grabber,
                  borderRadius: BorderRadius.circular(AutoTestRadii.pill),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                child: Row(
                  children: <Widget>[
                    if (leadingIcon != null) ...<Widget>[
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: leadingColor.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          leadingIcon,
                          size: 17,
                          color: leadingColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: AutoTestColors.ink,
                              letterSpacing: -0.35,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AutoTestColors.inkMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (trailing != null) ...<Widget>[
                      trailing!,
                      const SizedBox(width: 6),
                    ],
                    AutoTestIconButton(
                      icon: CupertinoIcons.xmark,
                      size: 30,
                      iconSize: 14,
                      color: AutoTestColors.inkSecondary,
                      backgroundColor: AutoTestColors.fillQuaternary,
                      onPressed: onClose ?? () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(
                height: 0.5,
                thickness: 0.5,
                color: AutoTestColors.divider,
              ),
              Flexible(child: child),
              if (footer != null) ...<Widget>[
                const Divider(
                  height: 0.5,
                  thickness: 0.5,
                  color: AutoTestColors.divider,
                ),
                Container(
                  color: AutoTestColors.navBar,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: footer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Presents an iOS-styled modal bottom sheet with rounded top corners and soft
/// dimmed backdrop.
Future<T?> showAutoTestSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.36),
    builder: builder,
  );
}

/// Authentic iOS-styled modal dialog (`20px` rounded card, crisp header with
/// optional tinted icon badge and circular close button, scrollable body, and
/// iOS-styled footer buttons).
class AutoTestDialog extends StatelessWidget {
  const AutoTestDialog({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor = AutoTestColors.primary,
    required this.content,
    this.actions = const <Widget>[],
    this.maxWidth = 460,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color iconColor;
  final Widget content;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AutoTestColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AutoTestRadii.xl),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
              child: Row(
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, size: 18, color: iconColor),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AutoTestColors.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AutoTestIconButton(
                    icon: CupertinoIcons.xmark,
                    size: 28,
                    iconSize: 13.5,
                    color: AutoTestColors.inkSecondary,
                    backgroundColor: AutoTestColors.fillTertiary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(
              height: 0.5,
              thickness: 0.5,
              color: AutoTestColors.divider,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: content,
              ),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const Divider(
                height: 0.5,
                thickness: 0.5,
                color: AutoTestColors.divider,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    for (int i = 0; i < actions.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 8),
                      Flexible(child: actions[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Presents an [AutoTestDialog] with iOS-style subtle backdrop blur.
Future<T?> showAutoTestDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.36),
    transitionDuration: const Duration(milliseconds: 190),
    pageBuilder: (BuildContext ctx, _, __) => builder(ctx),
    transitionBuilder: (
      BuildContext ctx,
      Animation<double> anim,
      _,
      Widget child,
    ) {
      final CurvedAnimation curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// iOS Dynamic-Island-style floating frosted pill toast (replaces Material
/// `SnackBar` inside `autotest_kit` screens).
class AutoTestToast {
  const AutoTestToast._();

  static OverlayEntry? _activeEntry;

  static void show(
    BuildContext context,
    String message, {
    bool isSuccess = true,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    if (message.isEmpty) return;
    _activeEntry?.remove();
    _activeEntry = null;

    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final Color accent =
        isSuccess ? AutoTestColors.darkSuccess : AutoTestColors.darkDanger;
    final IconData icon = isSuccess
        ? CupertinoIcons.check_mark_circled_solid
        : CupertinoIcons.exclamationmark_circle_fill;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext ctx) => Positioned(
        top: MediaQuery.paddingOf(ctx).top + 12,
        left: 20,
        right: 20,
        child: IgnorePointer(
          child: Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AutoTestRadii.pill),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AutoTestColors.darkGlass.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(AutoTestRadii.pill),
                      border: Border.all(
                        color: AutoTestColors.darkBorder,
                        width: 0.6,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(icon, size: 17, color: accent),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: -0.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    Future<void>.delayed(duration, () {
      if (_activeEntry == entry) {
        entry.remove();
        _activeEntry = null;
      }
    });
  }
}
