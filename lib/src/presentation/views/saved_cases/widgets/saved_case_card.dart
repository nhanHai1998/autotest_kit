import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Single iOS grouped card representing one saved on-device test case.
class SavedCaseCard extends StatelessWidget {
  const SavedCaseCard({
    super.key,
    required this.item,
    required this.selected,
    required this.onToggleSelect,
    required this.onRunSingle,
    required this.onInspectSteps,
    required this.onCopyShareCode,
    required this.onDelete,
    this.onPushToGit,
  });

  final SavedTestCaseModel item;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onRunSingle;
  final VoidCallback onInspectSteps;
  final VoidCallback onCopyShareCode;
  final VoidCallback onDelete;
  final VoidCallback? onPushToGit;

  @override
  Widget build(BuildContext context) {
    final Color statusColor = switch (item.status) {
      SavedCaseStatus.passed => AutoTestColors.success,
      SavedCaseStatus.failed => AutoTestColors.danger,
      SavedCaseStatus.untested => AutoTestColors.inkMuted,
    };
    final Color statusBg = switch (item.status) {
      SavedCaseStatus.passed => AutoTestColors.successSoft,
      SavedCaseStatus.failed => AutoTestColors.dangerSoft,
      SavedCaseStatus.untested => AutoTestColors.surfaceSubtle,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onToggleSelect,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AutoTestColors.primary : AutoTestColors.border,
              width: selected ? 1.5 : 0.8,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  selected
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  size: 22,
                  color: selected
                      ? AutoTestColors.primary
                      : AutoTestColors.inkMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AutoTestColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AutoTestBadge(
                          label: item.status.labelVi,
                          color: statusColor,
                          backgroundColor: statusBg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          '${item.caseCode} · ${item.actionableStepCount} bước · ${item.route}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AutoTestColors.inkMuted,
                          ),
                        ),
                        if (item.isBundled)
                          AutoTestBadge(
                            label: item.groupName.isNotEmpty
                                ? 'Gói sẵn · ${item.groupName}'
                                : 'Gói sẵn',
                            color: AutoTestColors.primary,
                            backgroundColor: AutoTestColors.primarySoft,
                          )
                        else if (item.isFromGit)
                          AutoTestBadge(
                            label: item.groupName.isNotEmpty
                                ? 'Git · ${item.groupName}'
                                : 'Git',
                            color: AutoTestColors.violet,
                            backgroundColor: AutoTestColors.violetSoft,
                          ),
                        if (item.isNewRegression)
                          AutoTestBadge(
                            label: item.lastTestedVersion.isNotEmpty
                                ? '🆕 Lỗi mới (${item.lastTestedVersion})'
                                : '🆕 Lỗi mới (trước Đạt)',
                            color: AutoTestColors.danger,
                            backgroundColor: AutoTestColors.dangerSoft,
                          )
                        else if (item.isNewlyFixed)
                          AutoTestBadge(
                            label: item.lastTestedVersion.isNotEmpty
                                ? '🎉 Đã fix (${item.lastTestedVersion})'
                                : '🎉 Đã fix',
                            color: AutoTestColors.success,
                            backgroundColor: AutoTestColors.successSoft,
                          )
                        else if (item.lastTestedVersion.isNotEmpty)
                          AutoTestBadge(
                            label: 'Build ${item.lastTestedVersion}',
                            color: AutoTestColors.inkMuted,
                            backgroundColor: AutoTestColors.surfaceSubtle,
                          ),
                        if (item.keyedStepCount > 0)
                          AutoTestBadge(
                            label: '${item.keyedStepCount} có Key',
                            color: AutoTestColors.success,
                            backgroundColor: AutoTestColors.successSoft,
                          ),
                        if (item.missingKeyStepCount > 0)
                          AutoTestBadge(
                            label: '${item.missingKeyStepCount} thiếu Key',
                            color: AutoTestColors.warning,
                            backgroundColor: AutoTestColors.warningSoft,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _timeLine(item),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AutoTestColors.inkMuted,
                      ),
                    ),
                    if (item.expectedResult.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Mong đợi: ${item.expectedResult}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (item.lastNote.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        'Ghi chú: ${item.lastNote}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _CompactActionChip(
                          icon: CupertinoIcons.play_fill,
                          label: 'Chạy case này',
                          color: AutoTestColors.primary,
                          backgroundColor: AutoTestColors.primarySoft,
                          bold: true,
                          onTap: onRunSingle,
                        ),
                        _CompactActionChip(
                          icon: CupertinoIcons.list_bullet,
                          label: 'Xem bước',
                          color: AutoTestColors.inkSecondary,
                          backgroundColor: AutoTestColors.surfaceSubtle,
                          onTap: onInspectSteps,
                        ),
                        _CompactActionChip(
                          icon: CupertinoIcons.share,
                          label: 'Copy mã',
                          color: AutoTestColors.inkSecondary,
                          backgroundColor: AutoTestColors.surfaceSubtle,
                          onTap: onCopyShareCode,
                        ),
                        if (item.status == SavedCaseStatus.failed)
                          _CompactActionChip(
                            icon: CupertinoIcons.doc_text,
                            label: 'Phiếu lỗi',
                            color: AutoTestColors.danger,
                            backgroundColor: AutoTestColors.dangerSoft,
                            onTap: () {
                              final buf = StringBuffer()
                                ..writeln('### Phiếu lỗi QA — ${item.caseCode}')
                                ..writeln('- **Tên case:** ${item.title}')
                                ..writeln(
                                  '- **Build:** ${item.lastTestedVersion.isNotEmpty ? item.lastTestedVersion : 'N/A'}',
                                )
                                ..writeln('- **Màn hình:** ${item.route}')
                                ..writeln(
                                  '- **Nhóm / Nhánh:** ${item.groupName.isNotEmpty ? item.groupName : 'local'}',
                                )
                                ..writeln(
                                  '- **Key:** ${item.keyedStepCount} có / ${item.missingKeyStepCount} thiếu',
                                )
                                ..writeln(
                                  '- **Chi tiết lỗi:** ${item.lastNote.isNotEmpty ? item.lastNote : 'Chưa có ghi chú'}',
                                );
                              Clipboard.setData(
                                ClipboardData(text: buf.toString()),
                              );
                            },
                          ),
                        if (onPushToGit != null)
                          _CompactActionChip(
                            icon: CupertinoIcons.arrow_up_doc,
                            label: 'Đẩy Git',
                            color: AutoTestColors.violet,
                            backgroundColor: AutoTestColors.violetSoft,
                            onTap: onPushToGit!,
                          ),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: onDelete,
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(
                              CupertinoIcons.trash,
                              size: 16,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactActionChip extends StatelessWidget {
  const _CompactActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.onTap,
    this.bold = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      minimumSize: const Size(0, 28),
      color: backgroundColor,
      borderRadius: BorderRadius.circular(8),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// `Ghi 24/12 10:56 · Chạy 24/12 11:27` so identical titles stay distinguishable.
String _timeLine(SavedTestCaseModel item) {
  final String created = _fmtTime(item.createdAtIso);
  final String ran = _fmtTime(item.lastRunAtIso);
  return [
    if (created.isNotEmpty) 'Ghi $created',
    ran.isNotEmpty ? 'Chạy $ran' : 'Chưa chạy',
  ].join(' · ');
}

String _fmtTime(String iso) {
  final DateTime? t = DateTime.tryParse(iso);
  if (t == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
}
