import 'dart:typed_data';

import 'virtual_printer_mode.dart';

/// Kết quả một phiếu in mà Virtual Printer Studio vừa nhận qua TCP.
class VirtualPrinterJobModel {
  const VirtualPrinterJobModel({
    required this.jobNumber,
    required this.printerId,
    required this.printerName,
    required this.port,
    required this.receivedAtIso,
    required this.reason,
    required this.mode,
    required this.bandCount,
    required this.rasterBytes,
    required this.garbageBytes,
    this.garbageSampleHex = '',
    this.isDuplicate = false,
    this.isBlank = false,
    this.pngBytes,
  });

  final int jobNumber;
  final String printerId;
  final String printerName;
  final int port;
  final String receivedAtIso;
  final String reason;
  final VirtualPrinterMode mode;
  final int bandCount;
  final int rasterBytes;
  final int garbageBytes;
  final String garbageSampleHex;
  final bool isDuplicate;
  final bool isBlank;
  final Uint8List? pngBytes;

  bool get isClean => garbageBytes == 0 && !isDuplicate && !isBlank;

  String get verdictLabel {
    if (garbageBytes > 0) return 'RÁC ${garbageBytes}B';
    if (isDuplicate) return 'TRÙNG ẢNH';
    if (isBlank) return 'ẢNH TRẮNG';
    return 'SẠCH';
  }
}

