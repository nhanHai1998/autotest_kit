import 'package:flutter/material.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';

/// Circular dark-glass icon button used in the iOS-style top markup bar.
class DarkCircleIconButton extends StatelessWidget {
  const DarkCircleIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white12),
          ),
          child: Icon(icon, size: 18, color: onPressed != null ? Colors.white : Colors.white30),
        ),
      ),
    );
  }
}

/// Compact iOS-style pill toggle for each drawing/annotation tool.
class IosToolPill extends StatelessWidget {
  const IosToolPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 16,
              color: selected ? const Color(0xFF090C12) : Colors.white70,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? const Color(0xFF090C12) : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating centered dark-glass iOS-style tool & color picker dock.
class IosMarkupToolDock extends StatelessWidget {
  const IosMarkupToolDock({
    super.key,
    required this.selectedTool,
    required this.selectedColor,
    required this.onSelectTool,
    required this.onSelectColor,
    this.hasSafeArea = false,
    this.showSafeArea = false,
    this.onToggleSafeArea,
  });

  final AnnotationTool selectedTool;
  final Color selectedColor;
  final ValueChanged<AnnotationTool> onSelectTool;
  final ValueChanged<Color> onSelectColor;
  final bool hasSafeArea;
  final bool showSafeArea;
  final VoidCallback? onToggleSafeArea;

  static IconData _iconForTool(AnnotationTool tool) {
    switch (tool) {
      case AnnotationTool.freehand:
        return Icons.edit_rounded;
      case AnnotationTool.textNote:
        return Icons.text_fields_rounded;
      case AnnotationTool.rectangle:
        return Icons.crop_square_rounded;
      case AnnotationTool.arrow:
        return Icons.north_east_rounded;
      case AnnotationTool.redact:
        return Icons.blur_on_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white12),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Colors.black45, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final AnnotationTool t in AnnotationTool.values)
              IosToolPill(
                icon: _iconForTool(t),
                label: t.labelVi,
                selected: selectedTool == t,
                onTap: () => onSelectTool(t),
              ),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: Colors.white24,
            ),
            for (final Color c in const <Color>[
              Color(0xFFFF3B30),
              Color(0xFF111827),
              Color(0xFF0A84FF),
              Color(0xFFFFCC00),
              Color(0xFF30D158),
            ])
              GestureDetector(
                onTap: () => onSelectColor(c),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selectedColor == c
                          ? Colors.white
                          : (c == const Color(0xFF111827)
                              ? Colors.white54
                              : Colors.white24),
                      width: selectedColor == c ? 2.5 : 1.2,
                    ),
                  ),
                ),
              ),
            if (hasSafeArea && onToggleSafeArea != null) ...<Widget>[
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: Colors.white24,
              ),
              GestureDetector(
                onTap: onToggleSafeArea,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: showSafeArea ? const Color(0xFFFF453A) : Colors.white10,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.layers_rounded,
                        size: 15,
                        color: showSafeArea ? Colors.white : Colors.white70,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Vùng Pin',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: showSafeArea ? FontWeight.w700 : FontWeight.w500,
                          color: showSafeArea ? Colors.white : Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bottom action buttons (`Mô tả →` + iOS blue `⚡ Gửi nhanh`) for thumb reach.
class IosMarkupActionButtons extends StatelessWidget {
  const IosMarkupActionButtons({
    super.key,
    required this.submitting,
    required this.expandButtons,
    required this.onContinue,
    required this.onQuickSend,
  });

  final bool submitting;
  final bool expandButtons;
  final VoidCallback onContinue;
  final VoidCallback onQuickSend;

  @override
  Widget build(BuildContext context) {
    final Widget descBtn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF1C1C1E),
        side: const BorderSide(color: Colors.white24),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        minimumSize: const Size(0, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: submitting ? null : onContinue,
      icon: const Icon(Icons.arrow_forward_rounded, size: 15),
      label: const Text(
        'Mô tả',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );

    final Widget sendBtn = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF0A84FF),
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        minimumSize: const Size(0, 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: submitting ? null : onQuickSend,
      icon: submitting
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.bolt_rounded, size: 16),
      label: Text(
        submitting ? 'Đang gửi...' : 'Gửi nhanh',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
    return expandButtons
        ? Row(children: <Widget>[Expanded(child: descBtn), const SizedBox(width: 8), Expanded(child: sendBtn)])
        : Row(mainAxisSize: MainAxisSize.min, children: <Widget>[descBtn, const SizedBox(width: 8), sendBtn]);
  }
}
