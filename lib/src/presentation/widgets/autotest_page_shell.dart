import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
          systemOverlayStyle: SystemUiOverlayStyle.dark,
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
