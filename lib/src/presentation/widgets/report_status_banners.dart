import 'package:flutter/material.dart';

import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'autotest_ui_primitives.dart';

/// Shared delivery result & warning banner stack used by `SessionReviewPage`
/// and `BugAnnotatorPage`.
class ReportStatusBanners extends StatelessWidget {
  const ReportStatusBanners({
    super.key,
    required this.results,
    required this.warningNotice,
    required this.onDismissWarning,
    this.includeReferenceUrl = false,
  });

  final List<AutoTestReportResult> results;
  final String warningNotice;
  final VoidCallback onDismissWarning;
  final bool includeReferenceUrl;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty && warningNotice.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: <Widget>[
        if (results.isNotEmpty) ...<Widget>[
          for (final AutoTestReportResult r in results)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AutoTestStatusBanner(
                message: '[${r.reporterId}] ${r.message}'
                    '${includeReferenceUrl && r.referenceUrl.isNotEmpty ? '\n${r.referenceUrl}' : ''}',
                isSuccess: r.success,
              ),
            ),
          const SizedBox(height: 6),
        ],
        if (warningNotice.isNotEmpty) ...<Widget>[
          AutoTestStatusBanner(
            message: warningNotice,
            isSuccess: false,
            onClose: onDismissWarning,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
