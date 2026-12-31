import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'virtual_esc_pos_parser.dart';
import 'virtual_printer_job_model.dart';
import 'virtual_printer_mode.dart';
import 'virtual_printer_network_helper.dart';
import 'virtual_printer_slot.dart';

/// Hub Virtual Printer Studio tích hợp sẵn trong `autotest_kit`:
/// - Quản lý đồng thời 3 máy in ảo (`:9100` Máy Bill Quầy, `:9101` Máy Bếp,
///   `:9102` Máy Tem Trà Sữa — mặc định TẮT cả 3).
/// - IP luôn lấy theo mạng Wi-Fi thật của thiết bị.
/// - 7 chế độ DLE EOT, thanh trượt độ trễ `0–8000ms`, phát hiện `TRÙNG ẢNH` (15s) & `ẢNH TRẮNG`.
class VirtualPrinterHub {
  VirtualPrinterHub._();

  static final VirtualPrinterHub instance = VirtualPrinterHub._();

  static const int _dropMidAfterBytes = 8192;
  static const int _maxJobs = 40;
  static const int _maxLogs = 100;

  final List<VirtualPrinterSlot> slots = <VirtualPrinterSlot>[
    VirtualPrinterSlot(
      id: 'bill',
      name: 'Máy Bill Quầy',
      port: 9100,
      paperSize: '80mm',
      isLabel: false,
    ),
    VirtualPrinterSlot(
      id: 'kitchen',
      name: 'Máy Bếp',
      port: 9101,
      paperSize: '80mm',
      isLabel: false,
    ),
    VirtualPrinterSlot(
      id: 'label',
      name: 'Máy Tem Trà Sữa',
      port: 9102,
      paperSize: '50x30',
      isLabel: true,
    ),
  ];

  final ValueNotifier<int> stateVersion = ValueNotifier<int>(0);
  final ValueNotifier<String> hostIp = ValueNotifier<String>('127.0.0.1');
  final ValueNotifier<List<VirtualPrinterJobModel>> jobs =
      ValueNotifier<List<VirtualPrinterJobModel>>(
    const <VirtualPrinterJobModel>[],
  );
  final ValueNotifier<List<String>> logs = ValueNotifier<List<String>>(
    const <String>[],
  );

  /// Optional host-app callback fired whenever a receipt job completes (e.g.
  /// to display a host toast banner on top of the POS screen).
  void Function(VirtualPrinterJobModel job)? onJobReceived;

  RawDatagramSocket? _udpSocket;
  int _sessionSeq = 0;
  int _jobSeq = 0;
  final Map<String, ({int hash, DateTime at})> _recentHashes =
      <String, ({int hash, DateTime at})>{};

  int get activePrinterCount =>
      slots.where((VirtualPrinterSlot s) => s.enabled).length;

  Future<String> refreshHostIp() async {
    final String ip = await VirtualPrinterNetworkHelper.resolveDeviceIpv4();
    hostIp.value = ip;
    _notify();
    return ip;
  }

  Future<bool> toggleSlot({
    required VirtualPrinterSlot slot,
    required bool enable,
  }) async {
    if (enable) {
      if (slot.enabled && slot.server != null) return true;
      try {
        hostIp.value = await VirtualPrinterNetworkHelper.resolveDeviceIpv4();
        final ServerSocket srv = await ServerSocket.bind(
          InternetAddress.anyIPv4,
          slot.port,
          shared: true,
        );
        slot.server = srv;
        slot.enabled = true;
        _appendLog('[${slot.name}] ĐANG NGHE ${hostIp.value}:${slot.port}');
        srv.listen(
          (Socket conn) => _handleClient(slot: slot, socket: conn),
          onError: (Object err) => _appendLog('[${slot.name}] LỖI: $err'),
        );
        _udpSocket ??= await VirtualPrinterNetworkHelper.startUdpResponder(
          slots: slots,
          readHostIp: () => hostIp.value,
        );
        _notify();
        return true;
      } on Object catch (err) {
        _appendLog('[${slot.name}] MỞ CỔNG :${slot.port} LỖI: $err');
        _notify();
        return false;
      }
    }
    await _stopSlot(slot);
    if (activePrinterCount == 0) {
      _udpSocket?.close();
      _udpSocket = null;
    }
    _notify();
    return true;
  }

  void setSlotMode({
    required VirtualPrinterSlot slot,
    required VirtualPrinterMode mode,
  }) {
    slot.mode = mode;
    _appendLog('[${slot.name}] CHẾ ĐỘ -> ${mode.label}');
    _notify();
  }

  void setSlotDelay({required VirtualPrinterSlot slot, required int delayMs}) {
    slot.delayMs = delayMs.clamp(0, 8000);
    _notify();
  }

  VirtualPrinterSlot addSlot({
    required String name,
    required int port,
    required bool isLabel,
  }) {
    final VirtualPrinterSlot slot = VirtualPrinterSlot(
      id: 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'Máy in :$port' : name.trim(),
      port: port,
      paperSize: isLabel ? '50x30' : '80mm',
      isLabel: isLabel,
    );
    slots.add(slot);
    _appendLog('[${slot.name}] THÊM CỔNG :$port');
    _notify();
    return slot;
  }

  Future<void> removeSlot(VirtualPrinterSlot slot) async {
    await _stopSlot(slot);
    slots.removeWhere((VirtualPrinterSlot s) => s.id == slot.id);
    _appendLog('[${slot.name}] ĐÃ XOÁ');
    _notify();
  }

  Future<void> stopAll() async {
    _udpSocket?.close();
    _udpSocket = null;
    for (final VirtualPrinterSlot slot in slots) {
      await _stopSlot(slot);
    }
    _notify();
  }

  Future<void> _stopSlot(VirtualPrinterSlot slot) async {
    final ServerSocket? srv = slot.server;
    slot.server = null;
    slot.enabled = false;
    slot.activeClients = 0;
    if (srv != null) {
      await srv.close();
      _appendLog('[${slot.name}] ĐÃ TẮT :${slot.port}');
    }
  }

  void clearHistory() {
    jobs.value = const <VirtualPrinterJobModel>[];
    logs.value = const <String>[];
    _recentHashes.clear();
    _notify();
  }

  Future<({int ok, int failed})> runStressTest({
    required String targetIp,
    required int port,
    required int clients,
    int staggerMs = 0,
  }) =>
      VirtualPrinterNetworkHelper.runStressTest(
        targetIp: targetIp,
        port: port,
        clients: clients,
        staggerMs: staggerMs,
        log: _appendLog,
      );

  void _handleClient({
    required VirtualPrinterSlot slot,
    required Socket socket,
  }) {
    _sessionSeq++;
    final int sid = _sessionSeq;
    if (slot.mode == VirtualPrinterMode.offline) {
      _appendLog('[${slot.name}] #$sid TỪ CHỐI (NGOẠI TUYẾN)');
      socket.destroy();
      return;
    }
    slot.activeClients++;
    _notify();
    unawaited(_serveSocket(slot: slot, socket: socket, sid: sid));
  }

  Future<void> _serveSocket({
    required VirtualPrinterSlot slot,
    required Socket socket,
    required int sid,
  }) async {
    final VirtualEscPosParser parser = _createParser(slot);
    var totalBytes = 0;
    try {
      if (slot.delayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: slot.delayMs));
      }
      await for (final Uint8List chunk in socket) {
        totalBytes += chunk.length;
        if (slot.mode == VirtualPrinterMode.dropMid &&
            totalBytes >= _dropMidAfterBytes) {
          _appendLog('[${slot.name}] #$sid ĐỨT GIỮA CHỪNG (${totalBytes}B)');
          socket.destroy();
          return;
        }
        parser.feed(
          data: chunk,
          reply: (Uint8List raw) => _replyToSocket(
            slot: slot,
            socket: socket,
            sid: sid,
            rawReply: raw,
          ),
        );
      }
      _appendLog('[${slot.name}] #$sid ĐÓNG PHIÊN (${totalBytes}B)');
    } on Object catch (err) {
      _appendLog('[${slot.name}] #$sid LỖI: $err');
    } finally {
      socket.destroy();
      slot.activeClients = (slot.activeClients - 1).clamp(0, 999);
      _notify();
    }
  }

  VirtualEscPosParser _createParser(VirtualPrinterSlot slot) {
    return VirtualEscPosParser(
      onJobCompleted: ({
        required int jobNumber,
        required String reason,
        required int bandCount,
        required int rasterBytes,
        required int garbageBytes,
        required String garbageSampleHex,
        required Uint8List? pngBytes,
      }) =>
          _recordJob(
        slot: slot,
        reason: reason,
        bandCount: bandCount,
        rasterBytes: rasterBytes,
        garbageBytes: garbageBytes,
        garbageSampleHex: garbageSampleHex,
        pngBytes: pngBytes,
      ),
    );
  }

  void _replyToSocket({
    required VirtualPrinterSlot slot,
    required Socket socket,
    required int sid,
    required Uint8List rawReply,
  }) {
    if (rawReply.length == 1 && rawReply[0] == 0x12) {
      final int? status = slot.mode.dleStatusByte;
      if (status == null) {
        _appendLog('[${slot.name}] #$sid DLE EOT -> KHÔNG TRẢ LỜI');
        return;
      }
      socket.add(Uint8List.fromList(<int>[status]));
      return;
    }
    socket.add(rawReply);
  }

  void _recordJob({
    required VirtualPrinterSlot slot,
    required String reason,
    required int bandCount,
    required int rasterBytes,
    required int garbageBytes,
    required String garbageSampleHex,
    required Uint8List? pngBytes,
  }) {
    _jobSeq++;
    final int hash = pngBytes == null ? 0 : Object.hashAll(pngBytes);
    final DateTime now = DateTime.now();
    final ({int hash, DateTime at})? prev = _recentHashes[slot.id];
    final bool isDup = hash != 0 &&
        prev != null &&
        prev.hash == hash &&
        now.difference(prev.at).inSeconds <= 15;
    if (hash != 0) _recentHashes[slot.id] = (hash: hash, at: now);

    final VirtualPrinterJobModel job = VirtualPrinterJobModel(
      jobNumber: _jobSeq,
      printerId: slot.id,
      printerName: slot.name,
      port: slot.port,
      receivedAtIso: now.toIso8601String(),
      reason: reason,
      mode: slot.mode,
      bandCount: bandCount,
      rasterBytes: rasterBytes,
      garbageBytes: garbageBytes,
      garbageSampleHex: garbageSampleHex,
      isDuplicate: isDup,
      isBlank: rasterBytes == 0 && bandCount == 0,
      pngBytes: pngBytes,
    );
    final List<VirtualPrinterJobModel> next = <VirtualPrinterJobModel>[
      job,
      ...jobs.value,
    ];
    if (next.length > _maxJobs) next.removeRange(_maxJobs, next.length);
    jobs.value = List<VirtualPrinterJobModel>.unmodifiable(next);
    _appendLog('[${slot.name}] PHIẾU #${job.jobNumber} -> ${job.verdictLabel}');
    onJobReceived?.call(job);
  }

  void _appendLog(String msg) {
    final DateTime now = DateTime.now();
    final String ts =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    final List<String> next = <String>['$ts $msg', ...logs.value];
    if (next.length > _maxLogs) next.removeRange(_maxLogs, next.length);
    logs.value = List<String>.unmodifiable(next);
  }

  void _notify() => stateVersion.value++;
}

