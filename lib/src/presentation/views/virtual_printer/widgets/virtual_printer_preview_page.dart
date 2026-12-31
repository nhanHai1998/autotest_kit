import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';

/// Màn xem & zoom trực tiếp ảnh phiếu in PNG.
class VirtualPrinterPreviewPage extends StatelessWidget {
  const VirtualPrinterPreviewPage({super.key, required this.job});

  final VirtualPrinterJobModel job;

  @override
  Widget build(BuildContext context) {
    final Uint8List? png = job.pngBytes;
    return AutoTestPageShell(
      title: 'Phiếu #${job.jobNumber} · ${job.verdictLabel}',
      subtitle:
          '${job.printerName} (:${job.port}) · ${job.bandCount} dải · ${(job.rasterBytes / 1024).toStringAsFixed(1)} KB',
      maxWidth: 820,
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!job.isClean && job.garbageSampleHex.isNotEmpty) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AutoTestColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Byte rác (HEX): ${job.garbageSampleHex}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: AutoTestColors.dangerDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AutoTestColors.border),
                ),
                child: png == null
                    ? const AutoTestEmptyState(
                        icon: CupertinoIcons.doc_text,
                        title: 'Không có ảnh raster (GS v 0)',
                        subtitle: 'Phiếu này chỉ chứa lệnh text hoặc trống.',
                      )
                    : InteractiveViewer(
                        minScale: 0.5,
                        maxScale: 4,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(14),
                          child: Image.memory(png, fit: BoxFit.contain),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

