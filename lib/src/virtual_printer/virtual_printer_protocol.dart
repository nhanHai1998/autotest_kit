import 'dart:typed_data';

/// Bộ tạo gói nhị phân ESC/POS & UDP discovery cho Virtual Printer Studio.
class VirtualPrinterProtocol {
  const VirtualPrinterProtocol._();

  static const String udpFindMagic = 'XP0001FIND';
  static const String udpFoundMagic = 'XP0001FOUND';

  static Uint8List buildXpFoundPacket({
    required String hostIp,
    required int port,
  }) {
    final List<int> octets = hostIp
        .split('.')
        .map((String s) => int.tryParse(s) ?? 0)
        .toList();
    while (octets.length < 4) {
      octets.add(0);
    }
    return Uint8List.fromList(<int>[
      ...udpFoundMagic.codeUnits,
      0xAA, 0xBB, 0xCC, 0xDD, octets[2] & 0xFF, octets[3] & 0xFF,
      0x22, 0x00,
      octets[0] & 0xFF, octets[1] & 0xFF, octets[2] & 0xFF, octets[3] & 0xFF,
      255, 255, 255, 0,
      octets[0] & 0xFF, octets[1] & 0xFF, octets[2] & 0xFF, 1,
      port & 0xFF, (port >> 8) & 0xFF,
      1,
    ]);
  }

  static Uint8List buildSampleRasterReceipt({int stripeSeed = 0}) {
    const int widthBytes = 24;
    const int height = 72;
    final Uint8List pixels = Uint8List(widthBytes * height);
    final int shift = stripeSeed % 4;
    for (var y = 0; y < height; y++) {
      for (var bx = 0; bx < widthBytes; bx++) {
        final bool isBorder =
            y < 3 || y >= height - 3 || bx == 0 || bx == widthBytes - 1;
        final bool isStripe = (y >= 14 + shift && y < 20 + shift) ||
            (y >= 30 && y < 35) ||
            (y >= 46 && y < 52);
        pixels[y * widthBytes + bx] = isBorder
            ? 0xFF
            : (isStripe && bx >= 2 && bx < widthBytes - 2 ? 0xCC : 0x00);
      }
    }
    return Uint8List.fromList(<int>[
      0x1B, 0x40,
      0x1D, 0x76, 0x30, 0x00,
      widthBytes & 0xFF, (widthBytes >> 8) & 0xFF,
      height & 0xFF, (height >> 8) & 0xFF,
      ...pixels,
      0x1D, 0x56, 0x00,
    ]);
  }
}

