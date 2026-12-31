import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';

/// Danh sách phiếu in đã nhận kèm thumbnail PNG & nhãn SẠCH/TRÙNG ẢNH/ẢNH TRẮNG/RÁC.
class VirtualPrinterBillsView extends StatelessWidget {
  const VirtualPrinterBillsView({
    super.key,
    required this.jobs,
    required this.onSelectJob,
  });

  final List<VirtualPrinterJobModel> jobs;
  final ValueChanged<VirtualPrinterJobModel> onSelectJob;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return const AutoTestEmptyState(
        icon: CupertinoIcons.printer,
        title: 'Chưa có phiếu in nào',
        subtitle: 'Bật 1 máy in ảo rồi bấm in từ POS hoặc bấm "In thử".',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: jobs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, int i) {
        final VirtualPrinterJobModel job = jobs[i];
        final Uint8List? thumb = job.pngBytes;
        final Color accent = job.isClean
            ? AutoTestColors.success
            : (job.garbageBytes > 0
                ? AutoTestColors.danger
                : AutoTestColors.warning);
        final Color soft = job.isClean
            ? AutoTestColors.successSoft
            : (job.garbageBytes > 0
                ? AutoTestColors.dangerSoft
                : AutoTestColors.warningSoft);

        return GestureDetector(
          onTap: () => onSelectJob(job),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AutoTestColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AutoTestColors.border),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AutoTestColors.canvas,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AutoTestColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: thumb != null
                      ? Image.memory(thumb, fit: BoxFit.cover)
                      : const Icon(
                          CupertinoIcons.doc_text,
                          size: 20,
                          color: AutoTestColors.inkMuted,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '#${job.jobNumber} · ${job.printerName} (:${job.port})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${job.bandCount} dải ảnh · ${(job.rasterBytes / 1024).toStringAsFixed(1)} KB · ${job.mode.code}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    job.verdictLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  CupertinoIcons.chevron_right,
                  size: 16,
                  color: AutoTestColors.inkMuted,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

