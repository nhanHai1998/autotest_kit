import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Result returned when QA finishes reviewing an [InputBoundaryReport].
class InputBoundarySheetAction {
  const InputBoundarySheetAction({
    this.reportAsBug = false,
    this.bugNote = '',
  });

  final bool reportAsBug;
  final String bugNote;
}

/// Interactive bottom sheet allowing QA to pick a validation profile (Số, Tiền,
/// %, SĐT, Email, Chữ bắt buộc), optionally add custom test values, and run
/// [InputBoundaryValidator] against a tapped [TextField].
class InputBoundaryReportSheet extends StatefulWidget {
  const InputBoundaryReportSheet({
    super.key,
    required this.targetItem,
    this.initialProfile = InputValidationProfile.number,
  });

  final VisualKeyItem targetItem;
  final InputValidationProfile initialProfile;

  static Future<InputBoundarySheetAction?> show(
    BuildContext context, {
    required VisualKeyItem targetItem,
    InputValidationProfile initialProfile = InputValidationProfile.number,
  }) {
    return showModalBottomSheet<InputBoundarySheetAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InputBoundaryReportSheet(
        targetItem: targetItem,
        initialProfile: initialProfile,
      ),
    );
  }

  @override
  State<InputBoundaryReportSheet> createState() =>
      _InputBoundaryReportSheetState();
}

class _InputBoundaryReportSheetState extends State<InputBoundaryReportSheet> {
  late InputValidationProfile _profile;
  late final TextEditingController _customCtrl;
  bool _running = false;
  bool _cancelled = false;
  String _progressText = '';
  InputBoundaryReport? _report;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    _customCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _cancelled = true;
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _runTest() async {
    setState(() {
      _running = true;
      _cancelled = false;
      _report = null;
      _progressText = 'Đang focus vào ô nhập...';
    });
    final List<InputBoundaryProbe> extras =
        InputBoundaryValidator.parseCustomProbes(_customCtrl.text);
    final InputBoundaryReport report = await InputBoundaryValidator.run(
      targetItem: widget.targetItem,
      profile: _profile,
      extraProbes: extras,
      isCancelled: () => _cancelled || !mounted,
      onProgress: (int cur, int total, InputBoundaryProbe probe) {
        if (!mounted) return;
        setState(() {
          _progressText =
              'Đang thử ($cur/$total): ${probe.label} ("${probe.value}")...';
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _running = false;
      _report = report;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final String name = widget.targetItem.identifier.isNotEmpty
        ? widget.targetItem.identifier
        : widget.targetItem.displayText;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: const EdgeInsets.fromLTRB(8, 24, 8, 0),
          decoration: const BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AutoTestColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AutoTestColors.violetSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.science_rounded,
                          color: AutoTestColors.violet,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Tự động test validate ô nhập',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            Text(
                              'Ô chọn: $name (tự khôi phục giá trị cũ sau khi test)',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AutoTestColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          _cancelled = true;
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Chọn loại dữ liệu ô nhập:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: InputValidationProfile.values.map(
                      (InputValidationProfile p) {
                        final bool selected = _profile == p;
                        return ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            p.labelVi,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? AutoTestColors.violet
                                  : AutoTestColors.inkSecondary,
                            ),
                          ),
                          selected: selected,
                          selectedColor: AutoTestColors.violetSoft,
                          side: BorderSide(
                            color: selected
                                ? AutoTestColors.violet
                                : AutoTestColors.border,
                          ),
                          onSelected: _running
                              ? null
                              : (_) => setState(() => _profile = p),
                        );
                      },
                    ).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _customCtrl,
                    enabled: !_running,
                    decoration: autoTestInputDecoration(
                      label: 'Giá trị test thêm (tùy chọn, cách nhau dấu phẩy)',
                      hint: 'VD: -5, 1000, @#\$%',
                      prefixIcon: Icons.add_circle_outline_rounded,
                    ),
                  ),
                  if (_running) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AutoTestColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _progressText,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AutoTestColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_report != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _buildReportCard(_report!),
                  ],
                  const SizedBox(height: 16),
                  _buildActions(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReportCard(InputBoundaryReport report) {
    if (report.setupError.isNotEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AutoTestColors.dangerSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '⚠ ${report.setupError}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AutoTestColors.danger,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: report.allPassed
              ? AutoTestColors.success.withValues(alpha: 0.45)
              : AutoTestColors.danger.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                report.allPassed
                    ? Icons.verified_rounded
                    : Icons.warning_amber_rounded,
                size: 18,
                color: report.allPassed
                    ? AutoTestColors.success
                    : AutoTestColors.danger,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  report.allPassed
                      ? 'Đạt toàn bộ ${report.passedCount}/${report.results.length} case validate!'
                      : 'Đạt ${report.passedCount}/${report.results.length} · ${report.failedCount} case cần kiểm tra',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: report.allPassed
                        ? AutoTestColors.success
                        : AutoTestColors.danger,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...report.results.map(
            (InputBoundaryProbeResult r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    r.passed
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    size: 15,
                    color: r.passed
                        ? AutoTestColors.success
                        : AutoTestColors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${r.probe.label} (nhập "${r.probe.value}")',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          r.summary,
                          style: TextStyle(
                            fontSize: 11,
                            color: r.passed
                                ? AutoTestColors.inkSecondary
                                : AutoTestColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    final bool hasFailures = _report != null && _report!.failedCount > 0;
    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.inkSecondary,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                _cancelled = true;
                Navigator.of(context).pop();
              },
              child: Text(_running ? 'Dừng' : 'Đóng'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (hasFailures && !_running) ...<Widget>[
          Expanded(
            child: SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AutoTestColors.danger,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop(
                    InputBoundarySheetAction(
                      reportAsBug: true,
                      bugNote: _report!.toBugSummary(),
                    ),
                  );
                },
                icon: const Icon(Icons.bug_report_rounded, size: 17),
                label: const Text(
                  'Báo lỗi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: hasFailures ? 1 : 2,
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AutoTestColors.violet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _running ? null : _runTest,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(
                _report == null ? 'Chạy test biên' : 'Chạy lại',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
