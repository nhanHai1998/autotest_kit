import 'package:flutter/cupertino.dart';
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

/// Interactive iOS bottom sheet allowing QA to pick a validation profile (Số,
/// Tiền, %, SĐT, Email, Chữ bắt buộc), optionally add custom test values, and
/// run [InputBoundaryValidator] against a tapped [TextField].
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
    return showAutoTestSheet<InputBoundarySheetAction>(
      context: context,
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

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: AutoTestSheetContainer(
        title: 'Tự động test validate ô nhập',
        subtitle: 'Ô chọn: $name (tự khôi phục giá trị cũ sau khi test)',
        leadingIcon: CupertinoIcons.lab_flask_solid,
        leadingColor: AutoTestColors.violet,
        backgroundColor: AutoTestColors.surface,
        onClose: () {
          _cancelled = true;
          Navigator.of(context).pop();
        },
        footer: _buildActions(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'LOẠI DỮ LIỆU Ô NHẬP',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkMuted,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: InputValidationProfile.values.map(
                  (InputValidationProfile p) {
                    return AutoTestChip(
                      label: p.labelVi,
                      selected: _profile == p,
                      color: AutoTestColors.violet,
                      compact: true,
                      onTap: _running
                          ? null
                          : () => setState(() => _profile = p),
                    );
                  },
                ).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customCtrl,
                enabled: !_running,
                decoration: autoTestInputDecoration(
                  label: 'Giá trị test thêm (tùy chọn, cách nhau dấu phẩy)',
                  hint: 'VD: -5, 1000, @#\$%',
                  prefixIcon: CupertinoIcons.plus_circle,
                ),
              ),
              if (_running) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AutoTestColors.primarySoft,
                    borderRadius: BorderRadius.circular(AutoTestRadii.md),
                  ),
                  child: Row(
                    children: <Widget>[
                      const CupertinoActivityIndicator(
                        radius: 8,
                        color: AutoTestColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _progressText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.primaryDark,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportCard(InputBoundaryReport report) {
    if (report.setupError.isNotEmpty) {
      return AutoTestStatusBanner(
        message: report.setupError,
        isSuccess: false,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        border: Border.all(
          color: report.allPassed
              ? AutoTestColors.success.withValues(alpha: 0.4)
              : AutoTestColors.danger.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                report.allPassed
                    ? CupertinoIcons.checkmark_shield_fill
                    : CupertinoIcons.exclamationmark_triangle_fill,
                size: 18,
                color: report.allPassed
                    ? AutoTestColors.success
                    : AutoTestColors.danger,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  report.allPassed
                      ? 'Đạt toàn bộ ${report.passedCount}/${report.results.length} case validate!'
                      : 'Đạt ${report.passedCount}/${report.results.length} · ${report.failedCount} case cần kiểm tra',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: report.allPassed
                        ? AutoTestColors.successDark
                        : AutoTestColors.dangerDark,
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
                        ? CupertinoIcons.check_mark_circled_solid
                        : CupertinoIcons.xmark_circle_fill,
                    size: 15,
                    color: r.passed
                        ? AutoTestColors.success
                        : AutoTestColors.danger,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${r.probe.label} (nhập "${r.probe.value}")',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          r.summary,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: r.passed
                                ? AutoTestColors.inkSecondary
                                : AutoTestColors.dangerDark,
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
          child: AutoTestButton(
            label: _running ? 'Dừng' : 'Đóng',
            variant: AutoTestButtonVariant.secondary,
            expanded: true,
            onPressed: () {
              _cancelled = true;
              Navigator.of(context).pop();
            },
          ),
        ),
        const SizedBox(width: 8),
        if (hasFailures && !_running) ...<Widget>[
          Expanded(
            child: AutoTestButton(
              label: 'Báo lỗi',
              icon: CupertinoIcons.ant_fill,
              variant: AutoTestButtonVariant.destructive,
              expanded: true,
              onPressed: () {
                Navigator.of(context).pop(
                  InputBoundarySheetAction(
                    reportAsBug: true,
                    bugNote: _report!.toBugSummary(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: hasFailures ? 1 : 2,
          child: AutoTestButton(
            label: _report == null ? 'Chạy test biên' : 'Chạy lại',
            icon: CupertinoIcons.play_fill,
            color: AutoTestColors.violet,
            variant: AutoTestButtonVariant.primary,
            loading: _running,
            expanded: true,
            onPressed: _running ? null : _runTest,
          ),
        ),
      ],
    );
  }
}
