import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';

/// Tab Stress Test máy in LAN: bắn đồng loạt nhiều client vào IP máy in ảo hoặc máy in thật.
class VirtualPrinterStressView extends StatefulWidget {
  const VirtualPrinterStressView({
    super.key,
    required this.hub,
    required this.onResult,
  });

  final VirtualPrinterHub hub;
  final ValueChanged<String> onResult;

  @override
  State<VirtualPrinterStressView> createState() =>
      _VirtualPrinterStressViewState();
}

class _VirtualPrinterStressViewState extends State<VirtualPrinterStressView> {
  static const List<int> _portPresets = <int>[9100, 9101, 9102];
  static const List<int> _clientPresets = <int>[1, 3, 5, 10];
  static const List<int> _staggerPresets = <int>[0, 300, 1000];

  late final TextEditingController _ipCtrl = TextEditingController(
    text: widget.hub.hostIp.value,
  );
  int _port = 9100;
  int _clients = 5;
  int _staggerMs = 0;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    widget.hub.hostIp.addListener(_syncHostIp);
  }

  void _syncHostIp() {
    final String cur = _ipCtrl.text.trim();
    if (cur.isEmpty || cur == '127.0.0.1') {
      _ipCtrl.text = widget.hub.hostIp.value;
    }
  }

  @override
  void dispose() {
    widget.hub.hostIp.removeListener(_syncHostIp);
    _ipCtrl.dispose();
    super.dispose();
  }

  Future<void> _runStress() async {
    final String ip = _ipCtrl.text.trim();
    if (ip.isEmpty) return;
    setState(() => _running = true);
    final ({int ok, int failed}) res = await widget.hub.runStressTest(
      targetIp: ip,
      port: _port,
      clients: _clients,
      staggerMs: _staggerMs,
    );
    if (!mounted) return;
    setState(() => _running = false);
    widget.onResult('Stress $ip:$_port → ${res.ok} ĐẠT / ${res.failed} LỖI');
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Bắn đồng loạt nhiều máy (Stress Test LAN)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: _ipCtrl,
              placeholder: 'IP máy in đích (vd: 192.168.1.150)',
              padding: const EdgeInsets.all(10),
              style: const TextStyle(fontSize: 13.5, fontFamily: 'monospace'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _portPresets
                  .map(
                    (int p) => AutoTestChip(
                      label: 'Cổng :$p',
                      selected: p == _port,
                      color: AutoTestColors.teal,
                      compact: true,
                      onTap: () => setState(() => _port = p),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _clientPresets
                  .map(
                    (int c) => AutoTestChip(
                      label: '$c máy cùng in',
                      selected: c == _clients,
                      compact: true,
                      onTap: () => setState(() => _clients = c),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _staggerPresets
                  .map(
                    (int ms) => AutoTestChip(
                      label: ms == 0 ? 'Đồng loạt 0ms' : 'Cách nhau ${ms}ms',
                      selected: ms == _staggerMs,
                      color: AutoTestColors.warning,
                      compact: true,
                      onTap: () => setState(() => _staggerMs = ms),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            AutoTestButton(
              label: _running ? 'Đang gửi lệnh in...' : 'Chạy Stress Test',
              icon: CupertinoIcons.bolt_fill,
              color: AutoTestColors.warning,
              expanded: true,
              pill: true,
              onPressed: _running ? null : _runStress,
            ),
          ],
        ),
      ),
    );
  }
}

