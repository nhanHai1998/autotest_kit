import 'dart:io';

import 'virtual_printer_mode.dart';

/// Cấu hình & trạng thái runtime của 1 máy in ảo trong Virtual Printer Studio.
class VirtualPrinterSlot {
  VirtualPrinterSlot({
    required this.id,
    required this.name,
    required this.port,
    required this.paperSize,
    required this.isLabel,
    this.enabled = false,
    this.mode = VirtualPrinterMode.ok,
    this.delayMs = 0,
  });

  final String id;
  final String name;
  final int port;
  final String paperSize;
  final bool isLabel;

  bool enabled;
  VirtualPrinterMode mode;
  int delayMs;
  int activeClients = 0;
  ServerSocket? server;
}

