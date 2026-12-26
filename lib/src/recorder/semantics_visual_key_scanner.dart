part of 'semantics_screen_scanner.dart';

bool? _extractToggleState(SemanticsData data) {
  final flags = data.flagsCollection;
  if (flags.isToggled != ui.Tristate.none) {
    return flags.isToggled == ui.Tristate.isTrue;
  }
  if (flags.isChecked != ui.CheckedState.none) {
    return flags.isChecked == ui.CheckedState.isTrue;
  }
  if (flags.isSelected != ui.Tristate.none) {
    return flags.isSelected == ui.Tristate.isTrue;
  }
  return null;
}

int? _resolveTapActionNodeId(SemanticsNode node) {
  final SemanticsData selfData = node.getSemanticsData();
  if (selfData.hasAction(SemanticsAction.tap)) return node.id;

  int? childMatch;
  void searchChildren(SemanticsNode cur) {
    if (childMatch != null) return;
    cur.visitChildren((SemanticsNode child) {
      if (childMatch != null || child.isInvisible) return false;
      final SemanticsData d = child.getSemanticsData();
      if (d.flagsCollection.isHidden) return true;
      if (d.identifier.trim().isNotEmpty &&
          d.identifier.trim() != selfData.identifier.trim()) {
        return true;
      }
      if (d.hasAction(SemanticsAction.tap)) {
        childMatch = child.id;
        return false;
      }
      searchChildren(child);
      return childMatch == null;
    });
  }

  searchChildren(node);
  if (childMatch != null) return childMatch;

  SemanticsNode? ancestor = node.parent;
  for (var depth = 0; depth < 2 && ancestor != null; depth++) {
    final SemanticsData ad = ancestor.getSemanticsData();
    if (ad.flagsCollection.scopesRoute) break;
    if (ad.hasAction(SemanticsAction.tap)) return ancestor.id;
    ancestor = ancestor.parent;
  }
  return null;
}

List<VisualKeyItem> _captureVisualKeyItems({
  bool includeChildTexts = false,
}) {
  final bool hasView =
      WidgetsBinding.instance.platformDispatcher.views.isNotEmpty;
  final double dpr = hasView
      ? WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio
      : 1.0;
  final double safeDpr = dpr > 0 ? dpr : 1.0;
  final Size screenPhysical = hasView
      ? WidgetsBinding.instance.platformDispatcher.views.first.physicalSize
      : Size.zero;
  final double screenArea = screenPhysical.width * screenPhysical.height;
  final Rect screenLogical = Rect.fromLTWH(
    0,
    0,
    screenPhysical.width / safeDpr,
    screenPhysical.height / safeDpr,
  );

  final List<VisualKeyItem> rawItems = <VisualKeyItem>[];

  void walkNode(
    SemanticsNode node,
    Matrix4 parentTransform, {
    required SemanticsOwner owner,
    required double scaleX,
    required double scaleY,
    required bool insideKeyedAncestor,
    required bool insideUnkeyedInteractive,
  }) {
    if (node.isInvisible) return;
    final SemanticsData data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) return;
    final String rawId = data.identifier.trim();
    if (rawId == SemanticsScreenScanner.internalOverlayId) return;
    final Matrix4 localTransform = parentTransform.clone();
    if (node.transform != null) {
      localTransform.multiply(node.transform!);
    }
    final Rect globalRect = MatrixUtils.transformRect(localTransform, node.rect);
    final Rect rawLogicalRect = Rect.fromLTRB(
      globalRect.left / scaleX,
      globalRect.top / scaleY,
      globalRect.right / scaleX,
      globalRect.bottom / scaleY,
    );
    final Rect logicalRect = screenLogical.isEmpty
        ? rawLogicalRect
        : rawLogicalRect.intersect(screenLogical);
    final double area = globalRect.width * globalRect.height;
    final bool visibleOnScreen =
        logicalRect.width >= 8 &&
        logicalRect.height >= 8 &&
        (screenLogical.isEmpty || rawLogicalRect.overlaps(screenLogical));
    final bool isFullScreenish =
        screenArea > 0 && area >= screenArea * 0.55;

    var nextInsideKeyed = insideKeyedAncestor;
    var nextInsideInteractive = insideUnkeyedInteractive;

    if (visibleOnScreen) {
      final String directLabel = SemanticsScreenScanner.cleanText(data.label);
      final String directValue = SemanticsScreenScanner.cleanText(data.value);
      final bool isTextField =
          data.flagsCollection.isTextField ||
          data.hasAction(SemanticsAction.setText);
      final bool? toggleState = _extractToggleState(data);
      final bool isInteractive =
          isTextField ||
          toggleState != null ||
          data.hasAction(SemanticsAction.tap) ||
          data.hasAction(SemanticsAction.longPress) ||
          data.flagsCollection.isButton ||
          data.flagsCollection.isLink;

      final bool isBarrier =
          rawId.isEmpty &&
          (isFullScreenish || data.flagsCollection.scopesRoute) &&
          (directLabel.isEmpty ||
              SemanticsScreenScanner.barrierLabels
                  .contains(directLabel.toLowerCase()) ||
              data.flagsCollection.scopesRoute);

      if (rawId.isNotEmpty) {
        if (!isFullScreenish) {
          nextInsideKeyed = true;
        }
        final String effectiveLabel = directLabel.isNotEmpty
            ? directLabel
            : (directValue.isNotEmpty
                ? directValue
                : SemanticsScreenScanner.collectSubtreeLabel(node));
        rawItems.add(
          VisualKeyItem(
            rect: logicalRect,
            identifier: rawId,
            label: effectiveLabel,
            value: directValue,
            isInteractive: isInteractive,
            isTextField: isTextField,
            toggleState: toggleState,
            isDynamicValue:
                SemanticsScreenScanner.isDynamicNoiseText(effectiveLabel),
            semanticsOwner: owner,
            tapActionNodeId: _resolveTapActionNodeId(node),
          ),
        );
      } else if (!isBarrier && !isFullScreenish) {
        if (!insideKeyedAncestor &&
            isInteractive &&
            !insideUnkeyedInteractive &&
            !_hasInteractiveOrKeyedDescendant(node)) {
          final String effectiveLabel = directLabel.isNotEmpty
              ? directLabel
              : (directValue.isNotEmpty
                  ? directValue
                  : SemanticsScreenScanner.collectSubtreeLabel(node));
          if (!SemanticsScreenScanner.barrierLabels
              .contains(effectiveLabel.toLowerCase())) {
            nextInsideInteractive = true;
            rawItems.add(
              VisualKeyItem(
                rect: logicalRect,
                identifier: '',
                label: effectiveLabel,
                value: directValue,
                isInteractive: true,
                isTextField: isTextField,
                toggleState: toggleState,
                isDynamicValue:
                    SemanticsScreenScanner.isDynamicNoiseText(effectiveLabel),
                semanticsOwner: owner,
                tapActionNodeId: _resolveTapActionNodeId(node),
              ),
            );
          }
        } else if (!isInteractive &&
            (!insideKeyedAncestor || includeChildTexts) &&
            (!insideUnkeyedInteractive || includeChildTexts) &&
            directLabel.isNotEmpty &&
            !SemanticsScreenScanner.barrierLabels
                .contains(directLabel.toLowerCase())) {
          rawItems.add(
            VisualKeyItem(
              rect: logicalRect,
              identifier: '',
              label: directLabel,
              value: directValue,
              isInteractive: false,
              isTextField: false,
              isDynamicValue:
                  SemanticsScreenScanner.isDynamicNoiseText(directLabel),
              semanticsOwner: owner,
              tapActionNodeId: _resolveTapActionNodeId(node),
            ),
          );
        }
      }
    }

    node.visitChildren((SemanticsNode child) {
      walkNode(
        child,
        localTransform,
        owner: owner,
        scaleX: scaleX,
        scaleY: scaleY,
        insideKeyedAncestor: nextInsideKeyed,
        insideUnkeyedInteractive: nextInsideInteractive,
      );
      return true;
    });
  }

  void walkOwner(PipelineOwner owner) {
    final SemanticsOwner? semOwner = owner.semanticsOwner;
    final SemanticsNode? root = semOwner?.rootSemanticsNode;
    if (semOwner != null && root != null) {
      final Matrix4? rt = root.transform;
      final double sx = (rt != null && rt.storage[0].abs() > 0.1)
          ? rt.storage[0].abs()
          : safeDpr;
      final double sy = (rt != null && rt.storage[5].abs() > 0.1)
          ? rt.storage[5].abs()
          : safeDpr;
      walkNode(
        root,
        Matrix4.identity(),
        owner: semOwner,
        scaleX: sx,
        scaleY: sy,
        insideKeyedAncestor: false,
        insideUnkeyedInteractive: false,
      );
    }
    owner.visitChildren(walkOwner);
  }

  walkOwner(RendererBinding.instance.rootPipelineOwner);
  return _dedupeAndSortVisualKeyItems(rawItems);
}
