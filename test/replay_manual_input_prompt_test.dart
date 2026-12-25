import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';

void main() {
  test('RecordedStepModel promptBeforeInput & dynamic input helpers work and serialize', () {
    const RecordedStepModel otpStep = RecordedStepModel(
      stepIndex: 1,
      timestampIso: '2026-12-25T10:00:00Z',
      actionType: RecordedActionType.input,
      route: '/otp',
      semanticsId: 'auth_inp_otp_code',
      fallbackLabel: 'Nhập mã OTP',
      textValue: r'${OTP}',
      promptBeforeInput: true,
    );

    expect(otpStep.requiresManualInput, isTrue);
    expect(
      RecordedStepModel.looksLikeDynamicInput(
        semanticsId: otpStep.semanticsId,
        label: otpStep.fallbackLabel,
      ),
      isTrue,
    );

    final Map<String, Object?> json = otpStep.toJson();
    expect(json['promptBeforeInput'], isTrue);
    final RecordedStepModel roundTripped = RecordedStepModel.fromJson(json);
    expect(roundTripped.promptBeforeInput, isTrue);
    expect(roundTripped.requiresManualInput, isTrue);

    final SavedTestCaseModel tc = SavedTestCaseModel(
      id: 'tc_otp',
      caseCode: 'TC_OTP_01',
      title: 'Đổi mật khẩu có OTP',
      expectedResult: 'Đổi mật khẩu thành công',
      createdAtIso: '2026-12-25T10:00:00Z',
      steps: <RecordedStepModel>[otpStep],
    );
    expect(tc.manualInputStepCount, 1);
  });
}
