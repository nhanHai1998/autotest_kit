import 'dart:async';

import 'package:flutter/widgets.dart';

import 'semantics_hit_tester.dart';

/// Immutable snapshot of a completed text-field edit ready to be emitted as
/// a [RecordedActionType.input] step.
class FlushedInputEvent {
  const FlushedInputEvent({
    required this.semanticsId,
    required this.label,
    required this.text,
    required this.masked,
    required this.route,
  });

  final String semanticsId;
  final String label;
  final String text;
  final bool masked;
  final String route;
}

/// Tracks focused [EditableTextState] edits with 0ms latency by listening
/// directly to [FocusManager.instance] and the active [TextEditingController].
///
/// Snapshots [_focusedInitialText] the instant focus enters a field so:
/// - Fast typing (<600ms) followed immediately by tapping Save NEVER drops text.
/// - Focusing a pre-filled field without changing its text NEVER emits a
///   phantom `inputText` step.
class RecorderInputTracker {
  RecorderInputTracker({
    required this.isActive,
    required this.currentRouteProvider,
    required this.onFlushInput,
  });

  final bool Function() isActive;
  final String Function() currentRouteProvider;
  final ValueChanged<FlushedInputEvent> onFlushInput;

  Timer? _pollTimer;
  bool _focusListenerAttached = false;
  EditableTextState? _observedEditable;
  TextEditingController? _observedController;
  String _focusedInitialText = '';
  bool _focusedTextChanged = false;
  String _latestText = '';
  String _targetId = '';
  String _targetLabel = '';
  String _targetRoute = '/';
  bool _isMasked = false;

  /// True while a mounted [EditableTextState] currently holds input focus.
  bool get hasFocusedField =>
      _observedEditable != null && _observedEditable!.mounted;

  void start() {
    stop();
    if (!_focusListenerAttached) {
      _focusListenerAttached = true;
      FocusManager.instance.addListener(_onFocusChanged);
    }
    observeNow();
    // Lightweight fallback poll for IME / programmatic updates.
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => observeNow(),
    );
  }

  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_focusListenerAttached) {
      _focusListenerAttached = false;
      FocusManager.instance.removeListener(_onFocusChanged);
    }
    _detachController();
  }

  void reset() {
    _detachController();
    _focusedInitialText = '';
    _focusedTextChanged = false;
    _latestText = '';
    _targetId = '';
    _targetLabel = '';
    _targetRoute = '/';
    _isMasked = false;
  }

  void _onFocusChanged() {
    if (!isActive()) return;
    observeNow();
  }

  void _detachController() {
    final TextEditingController? ctrl = _observedController;
    if (ctrl != null) {
      try {
        ctrl.removeListener(_onTextChanged);
      } on Object {
        // Controller may already be disposed when route popped.
      }
    }
    _observedController = null;
    _observedEditable = null;
  }

  void _onTextChanged() {
    if (!isActive()) return;
    final EditableTextState? editable = _observedEditable;
    final TextEditingController? ctrl = _observedController;
    if (editable == null || ctrl == null || !editable.mounted) return;
    final String currentText = ctrl.text;
    if (currentText != _focusedInitialText) {
      _focusedTextChanged = true;
      _latestText = currentText;
      _isMasked = editable.widget.obscureText;
    } else {
      _focusedTextChanged = false;
      _latestText = '';
    }
  }

  void observeNow() {
    if (!isActive()) return;
    final EditableTextState? editable = _findFocusedEditableText();
    if (editable == null || !editable.mounted) {
      _detachController();
      flush();
      return;
    }

    if (!identical(editable, _observedEditable)) {
      flush();
      _detachController();
      _observedEditable = editable;
      _observedController = editable.widget.controller;
      _focusedInitialText = editable.textEditingValue.text;
      _focusedTextChanged = false;
      _latestText = '';
      _targetId = _resolveEditableSemanticsId(editable);
      _targetLabel = _resolveEditableLabel(editable);
      _targetRoute = currentRouteProvider();
      _isMasked = editable.widget.obscureText;
      try {
        _observedController?.addListener(_onTextChanged);
      } on Object {
        // Ignore if controller is already disposed.
      }
      return;
    }

    final String currentText = editable.textEditingValue.text;
    if (currentText != _focusedInitialText) {
      _focusedTextChanged = true;
      _latestText = currentText;
      _isMasked = editable.widget.obscureText;
    }
  }

  void flush() {
    if (!_focusedTextChanged) return;
    final FlushedInputEvent event = FlushedInputEvent(
      semanticsId: _targetId,
      label: _targetLabel,
      text: _latestText,
      masked: _isMasked,
      route: _targetRoute.isNotEmpty ? _targetRoute : currentRouteProvider(),
    );
    _focusedInitialText = _latestText;
    _focusedTextChanged = false;
    _latestText = '';
    onFlushInput(event);
  }

  EditableTextState? _findFocusedEditableText() {
    final BuildContext? ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return null;
    if (ctx is StatefulElement && ctx.state is EditableTextState) {
      return ctx.state as EditableTextState;
    }
    return ctx.findAncestorStateOfType<EditableTextState>();
  }

  String _resolveEditableSemanticsId(EditableTextState state) {
    final RenderObject? ro = state.context.findRenderObject();
    if (ro is RenderBox && ro.hasSize) {
      final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
      final SemanticsHitResult? hit = SemanticsHitTester.hitTest(center);
      if (hit != null && hit.identifier.isNotEmpty) {
        return hit.identifier;
      }
    }
    return '';
  }

  String _resolveEditableLabel(EditableTextState state) {
    final RenderObject? ro = state.context.findRenderObject();
    if (ro is RenderBox && ro.hasSize) {
      final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
      final SemanticsHitResult? hit = SemanticsHitTester.hitTest(center);
      if (hit != null && hit.label.isNotEmpty) {
        return hit.label;
      }
    }
    return '';
  }
}
