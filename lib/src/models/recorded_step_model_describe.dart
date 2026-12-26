part of 'recorded_step_model.dart';

bool _stepExpectsWidgetKey(RecordedStepModel step) {
  if (step.optional) return false;
  if (step.actionType == RecordedActionType.assertPin &&
      (step.assertRule == AssertRuleType.apiResponse ||
          step.assertRule == AssertRuleType.apiPayload ||
          step.assertRule == AssertRuleType.toast)) {
    return false;
  }
  if (step.actionType == RecordedActionType.input &&
      !step.hasKey &&
      !step.missingTestId &&
      step.fallbackLabel.trim().isEmpty &&
      step.tapPointPercent.trim().isEmpty) {
    return false;
  }
  return step.actionType == RecordedActionType.tap ||
      step.actionType == RecordedActionType.input ||
      step.actionType == RecordedActionType.assertPin ||
      step.actionType == RecordedActionType.captureVar;
}

String _stepHumanAction(RecordedStepModel step) {
  final String visibleName = step.fallbackLabel.trim().isNotEmpty
      ? step.fallbackLabel.trim()
      : (step.actionType != RecordedActionType.input &&
              step.textValue.trim().isNotEmpty
          ? step.textValue.trim()
          : _humanizeStepKeyId(step.semanticsId));

  switch (step.actionType) {
    case RecordedActionType.tap:
      if (visibleName.isNotEmpty) {
        return 'Chạm "$visibleName"';
      }
      return step.tapPointPercent.isNotEmpty
          ? 'Chạm vào vị trí (${step.tapPointPercent})'
          : 'Chạm trên màn hình ${step.route}';
    case RecordedActionType.swipe:
      final String dirVi = switch (step.swipeDirection.toUpperCase()) {
        'UP' => 'lên',
        'DOWN' => 'xuống',
        'LEFT' => 'sang trái',
        'RIGHT' => 'sang phải',
        _ => 'lên',
      };
      return 'Vuốt $dirVi trên màn ${step.route}';
    case RecordedActionType.input:
      final String display =
          step.masked ? 'mật khẩu (***)' : '"${step.textValue}"';
      return visibleName.isNotEmpty
          ? 'Nhập $display vào ô "$visibleName"'
          : 'Nhập $display vào ô đang chọn';
    case RecordedActionType.dismissKeyboard:
      return 'Ẩn bàn phím (chạm vùng trống)';
    case RecordedActionType.dismissOverlay:
      return 'Đóng hộp thoại / popup (chạm nền mờ)';
    case RecordedActionType.assertPin:
      final String exp =
          step.expectedValue.isNotEmpty ? step.expectedValue : step.textValue;
      final String subject =
          visibleName.isNotEmpty ? '"$visibleName"' : 'mục trên màn';
      final String whenPrefix = step.whenCondition.trim().isNotEmpty
          ? '[Khi ${step.whenCondition.trim()}] '
          : '';
      return '${whenPrefix}Kiểm tra $subject (${step.assertRule.labelVi}${exp.isNotEmpty ? ': "$exp"' : ''})';
    case RecordedActionType.captureVar:
      final String vName =
          step.variableName.isNotEmpty ? step.variableName : 'var';
      return 'Chụp giá trị "$vName" từ ${visibleName.isNotEmpty ? '"$visibleName"' : step.semanticsId}';
    case RecordedActionType.routeChange:
      return 'Chuyển sang màn hình ${step.route}';
    case RecordedActionType.bugMark:
      return 'Đánh dấu lỗi: ${step.note.isNotEmpty ? step.note : step.route}';
  }
}

String _stepTechnicalSubtitle(RecordedStepModel step) {
  if (step.hasKey) {
    return 'Key: ${step.semanticsId} · ${step.route}';
  }
  if (step.expectsWidgetKey) {
    return step.fallbackLabel.trim().isNotEmpty
        ? 'Không có Key (bám theo chữ) · ${step.route}'
        : 'Không có Key (bám theo vị trí ${step.tapPointPercent.isNotEmpty ? step.tapPointPercent : 'tọa độ'}) · ${step.route}';
  }
  return step.route;
}

String _humanizeStepKeyId(String rawId) {
  final String clean = rawId.trim();
  if (clean.isEmpty) return '';
  final List<String> tokens = clean
      .split(RegExp(r'[._/\-]+'))
      .where((String t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return clean;
  final List<String> tail =
      tokens.length > 3 ? tokens.sublist(tokens.length - 3) : tokens;
  return tail.join(' ');
}

String _stepDescribe(RecordedStepModel step) {
  final String target = step.semanticsId.isNotEmpty
      ? 'id="${step.semanticsId}"'
      : (step.fallbackLabel.isNotEmpty
          ? '"${step.fallbackLabel}"'
          : (step.tapPointPercent.isNotEmpty
              ? 'point(${step.tapPointPercent})'
              : 'screen(${step.route})'));
  switch (step.actionType) {
    case RecordedActionType.tap:
      return 'Chạm $target${step.missingTestId ? ' [thiếu ID]' : ''}';
    case RecordedActionType.swipe:
      return 'Vuốt ${step.swipeDirection.isNotEmpty ? step.swipeDirection : 'UP'} trên ${step.route}';
    case RecordedActionType.input:
      final String display = step.masked ? '***' : step.textValue;
      return 'Nhập "$display" vào $target';
    case RecordedActionType.dismissKeyboard:
      return 'Ẩn bàn phím (chạm vùng trống${step.tapPointPercent.isNotEmpty ? ' ${step.tapPointPercent}' : ''})';
    case RecordedActionType.dismissOverlay:
      return 'Đóng hộp thoại / popup (chạm ngoài${step.tapPointPercent.isNotEmpty ? ' ${step.tapPointPercent}' : ''})';
    case RecordedActionType.assertPin:
      final String exp =
          step.expectedValue.isNotEmpty ? step.expectedValue : step.textValue;
      final String whenPrefix = step.whenCondition.trim().isNotEmpty
          ? '[Khi ${step.whenCondition.trim()}] '
          : '';
      return '${whenPrefix}Kiểm tra [${step.assertRule.labelVi}] $target${exp.isNotEmpty ? ' = "$exp"' : ''}';
    case RecordedActionType.captureVar:
      return 'Lưu biến ${step.variableName} từ $target';
    case RecordedActionType.routeChange:
      return 'Chuyển màn hình -> ${step.route}';
    case RecordedActionType.bugMark:
      return 'Đánh dấu lỗi: ${step.note.isNotEmpty ? step.note : step.route}';
  }
}
