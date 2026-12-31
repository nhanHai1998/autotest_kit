import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Bộ giải lệnh ESC/POS (nhận `GS v 0` -> PNG, `GS V`, `GS I`, `DLE EOT`).
class VirtualEscPosParser {
  VirtualEscPosParser({required this.onJobCompleted});

  final void Function({
    required int jobNumber,
    required String reason,
    required int bandCount,
    required int rasterBytes,
    required int garbageBytes,
    required String garbageSampleHex,
    required Uint8List? pngBytes,
  }) onJobCompleted;

  final List<int> _cmdBuf = <int>[];
  final List<int> _sampleGarbage = <int>[];
  final List<({int widthBytes, int height, Uint8List pixels})> _bands =
      <({int widthBytes, int height, Uint8List pixels})>[];

  int _jobCounter = 0;
  int _bandCount = 0;
  int _garbageCount = 0;
  int _rasterBytes = 0;
  int _rasterLeft = 0;
  int _curBandWidthBytes = 0;
  int _curBandHeight = 0;
  BytesBuilder? _curBandBuilder;

  void resetState() {
    _cmdBuf.clear();
    _rasterLeft = 0;
    _curBandBuilder = null;
  }

  void newJob() {
    _bandCount = 0;
    _garbageCount = 0;
    _rasterBytes = 0;
    _sampleGarbage.clear();
    _bands.clear();
  }

  void feed({
    required Uint8List data,
    required void Function(Uint8List replyBytes) reply,
  }) {
    for (final int b in data) {
      if (_rasterLeft > 0) {
        _consumeRasterByte(b);
        continue;
      }
      _cmdBuf.add(b);
      _step(reply);
    }
  }

  void _consumeRasterByte(int b) {
    _curBandBuilder?.addByte(b);
    _rasterLeft--;
    _rasterBytes++;
    if (_rasterLeft == 0 && _curBandBuilder != null) {
      _bands.add((
        widthBytes: _curBandWidthBytes,
        height: _curBandHeight,
        pixels: _curBandBuilder!.takeBytes(),
      ));
      _curBandBuilder = null;
    }
  }

  void _step(void Function(Uint8List replyBytes) reply) {
    final int b0 = _cmdBuf[0];
    if (b0 == 0x1B) {
      if (_cmdBuf.length < 2) return;
      if (_cmdBuf[1] == 0x40 || _cmdBuf.length >= 3) _cmdBuf.clear();
      return;
    }
    if (b0 == 0x1D) {
      _handleGs(reply);
      return;
    }
    if (b0 == 0x10) {
      if (_cmdBuf.length < 3) return;
      if (_cmdBuf[1] == 0x04) reply(Uint8List.fromList(<int>[0x12]));
      _cmdBuf.clear();
      return;
    }
    _cmdBuf.clear();
    if (b0 == 0x00 || b0 == 0x0A || b0 == 0x0D) return;
    _garbageCount++;
    if (_sampleGarbage.length < 24) _sampleGarbage.add(b0);
  }

  void _handleGs(void Function(Uint8List replyBytes) reply) {
    if (_cmdBuf.length < 2) return;
    final int cmd = _cmdBuf[1];
    if (cmd == 0x56) {
      if (_cmdBuf.length < 3) return;
      final int m = _cmdBuf[2];
      if ((m == 0x41 || m == 0x42 || m == 65 || m == 66) &&
          _cmdBuf.length < 4) {
        return;
      }
      _cmdBuf.clear();
      _finishJob('cắt giấy');
      return;
    }
    if (cmd == 0x49) {
      if (_cmdBuf.length < 3) return;
      reply(
        Uint8List.fromList(<int>[...'AutoTest-VirtualPrinter'.codeUnits, 0]),
      );
      _cmdBuf.clear();
      return;
    }
    if (cmd == 0x76) {
      if (_cmdBuf.length < 8) return;
      _curBandWidthBytes = _cmdBuf[4] + _cmdBuf[5] * 256;
      _curBandHeight = _cmdBuf[6] + _cmdBuf[7] * 256;
      _rasterLeft = _curBandWidthBytes * _curBandHeight;
      _curBandBuilder = _rasterLeft > 0 ? BytesBuilder(copy: false) : null;
      _bandCount++;
      _cmdBuf.clear();
      return;
    }
    if (_cmdBuf.length >= 3) _cmdBuf.clear();
  }

  void _finishJob(String reason) {
    _jobCounter++;
    final int jobNo = _jobCounter;
    final int bands = _bandCount;
    final int rBytes = _rasterBytes;
    final int gBytes = _garbageCount;
    final String gHex = _sampleGarbage
        .map((int v) => v.toRadixString(16).padLeft(2, '0'))
        .join(' ');
    final List<({int widthBytes, int height, Uint8List pixels})> snapshot =
        List<({int widthBytes, int height, Uint8List pixels})>.of(_bands);
    newJob();

    unawaited(
      _renderBandsToPng(snapshot).then((Uint8List? png) {
        onJobCompleted(
          jobNumber: jobNo,
          reason: reason,
          bandCount: bands,
          rasterBytes: rBytes,
          garbageBytes: gBytes,
          garbageSampleHex: gHex,
          pngBytes: png,
        );
      }),
    );
  }

  Future<Uint8List?> _renderBandsToPng(
    List<({int widthBytes, int height, Uint8List pixels})> bands,
  ) async {
    if (bands.isEmpty) return null;
    var maxWidthBytes = 0;
    var totalHeight = 0;
    for (final ({int widthBytes, int height, Uint8List pixels}) band in bands) {
      if (band.widthBytes > maxWidthBytes) maxWidthBytes = band.widthBytes;
      totalHeight += band.height;
    }
    final int width = maxWidthBytes * 8;
    if (width <= 0 || totalHeight <= 0 || totalHeight > 8000) return null;

    final Uint8List rgba = _rasterToRgba(
      bands: bands,
      width: width,
      totalHeight: totalHeight,
    );
    final Completer<ui.Image> completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      totalHeight,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final ui.Image img = await completer.future;
    final ByteData? byteData = await img.toByteData(
      format: ui.ImageByteFormat.png,
    );
    img.dispose();
    return byteData?.buffer.asUint8List();
  }

  Uint8List _rasterToRgba({
    required List<({int widthBytes, int height, Uint8List pixels})> bands,
    required int width,
    required int totalHeight,
  }) {
    final Uint8List rgba = Uint8List(width * totalHeight * 4);
    rgba.fillRange(0, rgba.length, 255);
    var yOffset = 0;
    for (final ({int widthBytes, int height, Uint8List pixels}) band in bands) {
      for (var y = 0; y < band.height; y++) {
        final int dstRow = (yOffset + y) * width;
        final int srcRow = y * band.widthBytes;
        for (var bx = 0; bx < band.widthBytes; bx++) {
          final int idx = srcRow + bx;
          if (idx >= band.pixels.length) break;
          final int byteVal = band.pixels[idx];
          if (byteVal == 0) continue;
          for (var bit = 0; bit < 8; bit++) {
            if ((byteVal & (0x80 >> bit)) == 0) continue;
            final int px = (dstRow + bx * 8 + bit) * 4;
            if (px + 3 < rgba.length) {
              rgba[px] = 0;
              rgba[px + 1] = 0;
              rgba[px + 2] = 0;
              rgba[px + 3] = 255;
            }
          }
        }
      }
      yOffset += band.height;
    }
    return rgba;
  }
}

