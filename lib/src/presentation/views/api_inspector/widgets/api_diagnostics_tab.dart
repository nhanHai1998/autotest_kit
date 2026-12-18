import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'api_status_badge.dart';

/// Diagnostics tab of `ApiEntryDetailPage`: full URL, latency/status badges,
/// payload violations, and redacted cURL command.
class ApiDiagnosticsTab extends StatelessWidget {
  const ApiDiagnosticsTab({
    super.key,
    required this.entry,
    required this.copiedCurl,
    required this.onCopyCurl,
  });

  final RecordedApiEntryModel entry;
  final bool copiedCurl;
  final VoidCallback onCopyCurl;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        AutoTestCard(
          title: 'Thông tin Request',
          icon: Icons.info_outline_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                entry.fullUrl,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: AutoTestColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ApiStatusBadge(entry: entry),
                  AutoTestBadge(
                    label: '${entry.durationMs} ms',
                    color: AutoTestColors.inkSecondary,
                    backgroundColor: AutoTestColors.surfaceSubtle,
                  ),
                  if (entry.isDuplicate)
                    const AutoTestBadge(
                      label: 'GỌI TRÙNG',
                      color: AutoTestColors.warning,
                      backgroundColor: AutoTestColors.warningSoft,
                    ),
                ],
              ),
              if (entry.errorSummary.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                AutoTestStatusBanner(
                  message: entry.errorSummary,
                  isSuccess: false,
                ),
              ],
            ],
          ),
        ),
        if (entry.hasPayloadViolation) ...<Widget>[
          const SizedBox(height: 12),
          AutoTestCard(
            title: 'Vi phạm Payload tự động (${entry.payloadViolations.length})',
            icon: Icons.gpp_bad_outlined,
            iconColor: AutoTestColors.violet,
            child: Column(
              children: entry.payloadViolations.map((PayloadViolationModel v) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AutoTestColors.violetSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AutoTestColors.violet.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        v.fieldPath,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.violet,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        v.message,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AutoTestColors.ink,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        AutoTestCard(
          title: 'Lệnh cURL (đã che token)',
          icon: Icons.terminal_rounded,
          iconColor: AutoTestColors.ink,
          trailing: TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: entry.curlCommand));
              onCopyCurl();
            },
            icon: Icon(
              copiedCurl ? Icons.check_rounded : Icons.copy_rounded,
              size: 16,
            ),
            label: Text(copiedCurl ? 'Đã copy' : 'Copy cURL'),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AutoTestColors.darkGlass,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              entry.curlCommand,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: Color(0xFFE2E8F0),
                height: 1.45,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
