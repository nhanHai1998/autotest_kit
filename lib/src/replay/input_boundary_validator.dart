import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'formula_evaluator.dart';
import 'replay_pointer_driver.dart';

/// One boundary / negative test probe injected into a target [TextField].
class InputBoundaryProbe {
  const InputBoundaryProbe({
    required this.value,
    required this.label,
    required this.expectRejected,
  });

  final String value;
  final String label;

  /// True when the app should block this input (via formatter) or display a
  /// validation error; false when the input is expected to be accepted.
  final bool expectRejected;
}

/// Preset field validation profiles for POS / business forms.
enum InputValidationProfile {
  number('Số lượng / Số dương', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(value: '0', label: 'Số 0', expectRejected: true),
    InputBoundaryProbe(value: '-1', label: 'Số âm (-1)', expectRejected: true),
    InputBoundaryProbe(value: 'abc', label: 'Nhập chữ (abc)', expectRejected: true),
    InputBoundaryProbe(
      value: '999999999',
      label: 'Số quá lớn',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: '1',
      label: 'Giá trị hợp lệ (1)',
      expectRejected: false,
    ),
  ]),
  money('Tiền / Đơn giá', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(
      value: '-50000',
      label: 'Tiền âm (-50.000)',
      expectRejected: true,
    ),
    InputBoundaryProbe(value: 'abc', label: 'Nhập chữ (abc)', expectRejected: true),
    InputBoundaryProbe(
      value: '999999999999',
      label: 'Số quá lớn',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: '100000',
      label: 'Tiền hợp lệ (100.000)',
      expectRejected: false,
    ),
  ]),
  percent('Phần trăm (0–100%)', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(value: '-1', label: 'Số âm (-1)', expectRejected: true),
    InputBoundaryProbe(
      value: '101',
      label: 'Vượt 100% (101)',
      expectRejected: true,
    ),
    InputBoundaryProbe(value: 'abc', label: 'Nhập chữ (abc)', expectRejected: true),
    InputBoundaryProbe(
      value: '50',
      label: 'Hợp lệ (50%)',
      expectRejected: false,
    ),
  ]),
  phone('Số điện thoại', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(value: '123', label: 'Quá ngắn (123)', expectRejected: true),
    InputBoundaryProbe(
      value: '0987654321099',
      label: 'Quá dài (13 số)',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: '0987abc123',
      label: 'Chứa chữ cái',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: '0987654321',
      label: 'SĐT hợp lệ',
      expectRejected: false,
    ),
  ]),
  email('Email', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(value: 'abc', label: 'Thiếu @', expectRejected: true),
    InputBoundaryProbe(
      value: 'a@b',
      label: 'Thiếu tên miền',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: 'test@gmail.com',
      label: 'Email hợp lệ',
      expectRejected: false,
    ),
  ]),
  requiredText('Chữ bắt buộc', <InputBoundaryProbe>[
    InputBoundaryProbe(value: '', label: 'Để trống', expectRejected: true),
    InputBoundaryProbe(
      value: '   ',
      label: 'Chỉ khoảng trắng',
      expectRejected: true,
    ),
    InputBoundaryProbe(
      value: 'Test 123',
      label: 'Chữ hợp lệ',
      expectRejected: false,
    ),
  ]);

  const InputValidationProfile(this.labelVi, this.probes);

  final String labelVi;
  final List<InputBoundaryProbe> probes;
}

/// Outcome of a single boundary probe against a live [TextField].
class InputBoundaryProbeResult {
  const InputBoundaryProbeResult({
    required this.probe,
    required this.actualValue,
    required this.inputBlocked,
    required this.detectedErrorText,
    required this.passed,
    required this.summary,
  });

  final InputBoundaryProbe probe;
  final String actualValue;
  final bool inputBlocked;
  final String detectedErrorText;
  final bool passed;
  final String summary;
}

/// Aggregate result of running [InputBoundaryValidator.run].
class InputBoundaryReport {
  const InputBoundaryReport({
    required this.targetName,
    required this.profile,
    required this.results,
    this.setupError = '',
  });

  final String targetName;
  final InputValidationProfile profile;
  final List<InputBoundaryProbeResult> results;
  final String setupError;

  int get passedCount =>
      results.where((InputBoundaryProbeResult r) => r.passed).length;
  int get failedCount =>
      results.where((InputBoundaryProbeResult r) => !r.passed).length;
  bool get allPassed => setupError.isEmpty && failedCount == 0 && results.isNotEmpty;

  /// Plain-text summary suitable for pre-filling a bug report.
  String toBugSummary() {
    final StringBuffer sb = StringBuffer()
      ..writeln(
        'Test validate ô nhập "$targetName" (${profile.labelVi}): '
        '$passedCount/${results.length} đạt, $failedCount cảnh báo.',
      );
    for (final InputBoundaryProbeResult r in results) {
      final String icon = r.passed ? '✅' : '❌';
      sb.writeln(
        '$icon [${r.probe.label}] nhập "${r.probe.value}" → ô giữ "${r.actualValue}" — ${r.summary}',
      );
    }
    return sb.toString().trim();
  }
}

/// Automatically injects boundary/invalid values into a live [TextField] and
/// checks whether the app blocks them via `inputFormatters` or surfaces a
/// validation error message, then restores the original text.
class InputBoundaryValidator {
  const InputBoundaryValidator._();

  static final RegExp _errorKeywordRe = RegExp(
    r'(không hợp lệ|không được|bắt buộc|vui lòng|phải lớn hơn|phải nhỏ hơn|'
    r'sai định dạng|quá lớn|quá ngắn|quá dài|lỗi|invalid|required|error|must be)',
    caseSensitive: false,
  );

  /// Pure helper for evaluating a single probe outcome (also unit-testable).
  static InputBoundaryProbeResult evaluateProbe({
    required InputBoundaryProbe probe,
    required String actualValue,
    required String detectedErrorText,
  }) {
    final bool sameNormalized = _isEquivalentValue(probe.value, actualValue);
    final bool inputBlocked = !sameNormalized;
    final bool hasError = detectedErrorText.trim().isNotEmpty;

    if (probe.expectRejected) {
      if (inputBlocked && hasError) {
        return InputBoundaryProbeResult(
          probe: probe,
          actualValue: actualValue,
          inputBlocked: true,
          detectedErrorText: detectedErrorText,
          passed: true,
          summary: 'App đã chặn nhập & báo lỗi: "$detectedErrorText"',
        );
      }
      if (inputBlocked) {
        return InputBoundaryProbeResult(
          probe: probe,
          actualValue: actualValue,
          inputBlocked: true,
          detectedErrorText: detectedErrorText,
          passed: true,
          summary: 'App đã chặn/lọc ký tự sai (còn "$actualValue")',
        );
      }
      if (hasError) {
        return InputBoundaryProbeResult(
          probe: probe,
          actualValue: actualValue,
          inputBlocked: false,
          detectedErrorText: detectedErrorText,
          passed: true,
          summary: 'Hiện cảnh báo lỗi: "$detectedErrorText"',
        );
      }
      return InputBoundaryProbeResult(
        probe: probe,
        actualValue: actualValue,
        inputBlocked: false,
        detectedErrorText: '',
        passed: false,
        summary: 'Ô chấp nhận giá trị sai "${probe.value}" mà không báo lỗi',
      );
    }

    if (hasError) {
      return InputBoundaryProbeResult(
        probe: probe,
        actualValue: actualValue,
        inputBlocked: inputBlocked,
        detectedErrorText: detectedErrorText,
        passed: false,
        summary: 'Giá trị hợp lệ nhưng vẫn báo lỗi: "$detectedErrorText"',
      );
    }
    if (inputBlocked) {
      return InputBoundaryProbeResult(
        probe: probe,
        actualValue: actualValue,
        inputBlocked: true,
        detectedErrorText: '',
        passed: false,
        summary:
            'Giá trị hợp lệ "${probe.value}" bị sửa/chặn thành "$actualValue"',
      );
    }
    return InputBoundaryProbeResult(
      probe: probe,
      actualValue: actualValue,
      inputBlocked: false,
      detectedErrorText: '',
      passed: true,
      summary: 'Chấp nhận giá trị hợp lệ "$actualValue"',
    );
  }

  /// Parses optional comma-separated custom probe strings (treated as invalid
  /// boundary probes by default).
  static List<InputBoundaryProbe> parseCustomProbes(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return const <InputBoundaryProbe>[];
    return trimmed
        .split(',')
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .map(
          (String v) => InputBoundaryProbe(
            value: v,
            label: 'Tự thêm ($v)',
            expectRejected: true,
          ),
        )
        .toList();
  }

  /// Runs all probes for [profile] (plus optional [extraProbes]) against
  /// [targetItem] in the live Flutter widget tree.
  static Future<InputBoundaryReport> run({
    required VisualKeyItem targetItem,
    required InputValidationProfile profile,
    List<InputBoundaryProbe> extraProbes = const <InputBoundaryProbe>[],
    Duration settleDelay = const Duration(milliseconds: 220),
    bool Function()? isCancelled,
    void Function(int current, int total, InputBoundaryProbe probe)? onProgress,
  }) async {
    final String targetName = targetItem.identifier.isNotEmpty
        ? targetItem.identifier
        : targetItem.displayText;
    final List<InputBoundaryProbe> probes = <InputBoundaryProbe>[
      ...profile.probes,
      ...extraProbes,
    ];

    final ReplayPointerDriver driver = ReplayPointerDriver(
      tapIndicator: ValueNotifier<Offset?>(null),
      dispatchingPointer: ValueNotifier<bool>(false),
    );

    await driver.performTap(
      position: targetItem.rect.center,
      semanticsOwner: targetItem.semanticsOwner,
      tapActionNodeId: targetItem.tapActionNodeId,
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));

    EditableTextState? editable = driver.findFocusedEditableText();
    for (var retry = 0; retry < 5 && editable == null; retry++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      editable = driver.findFocusedEditableText();
    }
    if (editable == null) {
      return InputBoundaryReport(
        targetName: targetName,
        profile: profile,
        results: const <InputBoundaryProbeResult>[],
        setupError:
            'Không focus được ô nhập "$targetName". Hãy đảm bảo ô nhập không bị khóa (disabled).',
      );
    }

    final String originalText = editable.textEditingValue.text;
    final Set<String> baselineLabels = _snapshotScreenLabels();
    final List<InputBoundaryProbeResult> results = <InputBoundaryProbeResult>[];

    try {
      for (var i = 0; i < probes.length; i++) {
        if (isCancelled?.call() ?? false) break;
        final InputBoundaryProbe probe = probes[i];
        onProgress?.call(i + 1, probes.length, probe);
        final int toastSeqBefore = AutoTestKit.toastHistory.latestSeq;

        editable.userUpdateTextEditingValue(
          TextEditingValue(
            text: probe.value,
            selection: TextSelection.collapsed(offset: probe.value.length),
          ),
          SelectionChangedCause.keyboard,
        );
        SchedulerBinding.instance.scheduleFrame();
        await Future<void>.delayed(settleDelay);
        SchedulerBinding.instance.scheduleFrame();

        final String actualValue = editable.textEditingValue.text;
        String detectedErr = _detectNewErrorText(
          baselineLabels: baselineLabels,
          actualValue: actualValue,
          probeValue: probe.value,
        );
        if (detectedErr.isEmpty) {
          final List<RecordedToastEntryModel> newToasts =
              AutoTestKit.toastHistory.entriesAfter(toastSeqBefore);
          for (final RecordedToastEntryModel t in newToasts) {
            if (t.isErrorOrWarning) {
              detectedErr = '[Toast] ${t.message}';
              break;
            }
          }
        }
        results.add(
          evaluateProbe(
            probe: probe,
            actualValue: actualValue,
            detectedErrorText: detectedErr,
          ),
        );
      }
    } finally {
      // Restore the original text so the form is left clean.
      if (editable.mounted) {
        editable.userUpdateTextEditingValue(
          TextEditingValue(
            text: originalText,
            selection: TextSelection.collapsed(offset: originalText.length),
          ),
          SelectionChangedCause.keyboard,
        );
      }
    }

    return InputBoundaryReport(
      targetName: targetName,
      profile: profile,
      results: results,
    );
  }

  static bool _isEquivalentValue(String probeValue, String actualValue) {
    if (probeValue == actualValue) return true;
    // Allow currency / thousand formatting on valid numeric inputs
    // (e.g. "100000" formatted to "100.000" or "100,000").
    final double? pNum = FormulaEvaluator.extractNumber(probeValue);
    final double? aNum = FormulaEvaluator.extractNumber(actualValue);
    if (pNum != null &&
        aNum != null &&
        RegExp(r'^-?\d[\d.,]*$').hasMatch(probeValue.trim()) &&
        RegExp(r'^-?\d[\d.,\sđ₫%]*$').hasMatch(actualValue.trim()) &&
        (pNum - aNum).abs() <= 1e-9) {
      return true;
    }
    return false;
  }

  static Set<String> _snapshotScreenLabels() {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    final Set<String> out = <String>{};
    for (final VisualKeyItem it in items) {
      final String l = it.label.trim();
      if (l.isNotEmpty) out.add(l);
    }
    return out;
  }

  static String _detectNewErrorText({
    required Set<String> baselineLabels,
    required String actualValue,
    required String probeValue,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    String fallbackNew = '';
    for (final VisualKeyItem it in items) {
      final String l = it.label.trim();
      if (l.isEmpty ||
          l == actualValue.trim() ||
          l == probeValue.trim() ||
          baselineLabels.contains(l)) {
        continue;
      }
      if (_errorKeywordRe.hasMatch(l)) {
        return l;
      }
      if (!it.isInteractive && fallbackNew.isEmpty && l.length <= 120) {
        fallbackNew = l;
      }
    }
    return fallbackNew;
  }
}
