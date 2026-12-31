import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'virtual_printer_protocol.dart';
import 'virtual_printer_slot.dart';

/// Helper mạng cho Virtual Printer Studio: lấy IP Wi-Fi của máy, trả lời UDP
/// `XP0001FIND`, và bắn Stress Test nhiều client song song.
class VirtualPrinterNetworkHelper {
  const VirtualPrinterNetworkHelper._();

  static const int udpDiscoveryPort = 9000;

  static Future<String> resolveDeviceIpv4() async {
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      String? fallbackIp;
      for (final NetworkInterface iface in interfaces) {
        for (final InternetAddress addr in iface.addresses) {
          if (addr.isLoopback) continue;
          final String ip = addr.address;
          if (ip.startsWith('192.168.') ||
              ip.startsWith('10.') ||
              ip.startsWith('172.')) {
            return ip;
          }
          fallbackIp ??= ip;
        }
      }
      return fallbackIp ?? '127.0.0.1';
    } on Object {
      return '127.0.0.1';
    }
  }

  static Future<RawDatagramSocket?> startUdpResponder({
    required List<VirtualPrinterSlot> slots,
    required String Function() readHostIp,
  }) async {
    try {
      final RawDatagramSocket udp = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        udpDiscoveryPort,
      );
      udp.listen((RawSocketEvent ev) {
        if (ev != RawSocketEvent.read) return;
        final Datagram? dg = udp.receive();
        if (dg == null ||
            dg.data.length < VirtualPrinterProtocol.udpFindMagic.length) {
          return;
        }
        final String header = String.fromCharCodes(
          dg.data.take(VirtualPrinterProtocol.udpFindMagic.length),
        );
        if (header != VirtualPrinterProtocol.udpFindMagic) return;
        for (final VirtualPrinterSlot slot in slots) {
          if (!slot.enabled) continue;
          final Uint8List reply = VirtualPrinterProtocol.buildXpFoundPacket(
            hostIp: readHostIp(),
            port: slot.port,
          );
          udp.send(reply, dg.address, dg.port);
        }
      });
      return udp;
    } on Object {
      return null;
    }
  }

  static Future<({int ok, int failed})> runStressTest({
    required String targetIp,
    required int port,
    required int clients,
    required int staggerMs,
    required void Function(String msg) log,
  }) async {
    log('STRESS $clients máy -> $targetIp:$port');
    var ok = 0;
    var failed = 0;
    final List<Future<void>> futures = <Future<void>>[];
    for (var i = 0; i < clients; i++) {
      final int idx = i;
      futures.add(() async {
        if (staggerMs > 0 && idx > 0) {
          await Future<void>.delayed(Duration(milliseconds: staggerMs * idx));
        }
        Socket? s;
        try {
          s = await Socket.connect(
            targetIp,
            port,
            timeout: const Duration(seconds: 5),
          );
          s.add(
            VirtualPrinterProtocol.buildSampleRasterReceipt(stripeSeed: idx),
          );
          await s.flush();
          await s.close();
          ok++;
        } on Object catch (err) {
          failed++;
          log('STRESS #${idx + 1} LỖI: $err');
          s?.destroy();
        }
      }());
    }
    await Future.wait<void>(futures);
    log('STRESS XONG: $ok ĐẠT / $failed LỖI');
    return (ok: ok, failed: failed);
  }
}

