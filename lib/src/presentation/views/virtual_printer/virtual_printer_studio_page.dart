import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';
import 'widgets/virtual_printer_bills_view.dart';
import 'widgets/virtual_printer_card.dart';
import 'widgets/virtual_printer_console_view.dart';
import 'widgets/virtual_printer_preview_page.dart';
import 'widgets/virtual_printer_stress_view.dart';

/// Bảng điều khiển **Máy in ảo (Virtual Printer Studio)** 100% tiếng Việt:
/// - **Điện thoại (`< 720px`)**: 4 tab full chiều cao (`Máy in | Phiếu | Log | Stress`).
/// - **Tablet (`>= 720px`)**: Split View 2 cột (`350px` danh sách máy in | `Phiếu / Nhật ký / Stress`).
class VirtualPrinterStudioPage extends StatefulWidget {
  const VirtualPrinterStudioPage({super.key});

  @override
  State<VirtualPrinterStudioPage> createState() =>
      _VirtualPrinterStudioPageState();
}

class _VirtualPrinterStudioPageState extends State<VirtualPrinterStudioPage> {
  static const double _tabletBreakpoint = 720;
  static const double _tabletSidebarWidth = 350;

  final VirtualPrinterHub _hub = VirtualPrinterHub.instance;
  int _tabletTab = 0;
  int _phoneTab = 0;
  String _filterPrinterId = '';

  @override
  void initState() {
    super.initState();
    unawaited(_hub.refreshHostIp());
  }

  Future<void> _toggleSlot(VirtualPrinterSlot slot, bool enable) async {
    final bool ok = await _hub.toggleSlot(slot: slot, enable: enable);
    if (!mounted) return;
    if (enable) {
      AutoTestToast.show(
        context,
        ok
            ? '${slot.name} đang bật (${_hub.hostIp.value}:${slot.port})'
            : 'Không mở được cổng :${slot.port}',
      );
    }
  }

  Future<void> _testSlot(VirtualPrinterSlot slot) async {
    if (!slot.enabled) await _hub.toggleSlot(slot: slot, enable: true);
    await _hub.runStressTest(
      targetIp: _hub.hostIp.value,
      port: slot.port,
      clients: 1,
    );
  }

  void _addPrinterSlot() {
    final int nextPort = _hub.slots.isEmpty
        ? 9100
        : _hub.slots
                .map((VirtualPrinterSlot s) => s.port)
                .reduce((int a, int b) => a > b ? a : b) +
            1;
    _hub.addSlot(
      name: 'Máy in #$nextPort',
      port: nextPort,
      isLabel: false,
    );
  }

  void _openPreview(VirtualPrinterJobModel job) {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => VirtualPrinterPreviewPage(job: job),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        _hub.stateVersion,
        _hub.hostIp,
        _hub.jobs,
        _hub.logs,
      ]),
      builder: (BuildContext context, _) {
        final int activeCount = _hub.activePrinterCount;
        final List<VirtualPrinterJobModel> allJobs = _hub.jobs.value;
        final List<VirtualPrinterJobModel> filteredJobs =
            _filterPrinterId.isEmpty
                ? allJobs
                : allJobs
                    .where(
                      (VirtualPrinterJobModel j) =>
                          j.printerId == _filterPrinterId,
                    )
                    .toList();
        final List<String> logs = _hub.logs.value;

        final Widget printerList = SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Máy in ảo (${_hub.slots.length})',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  AutoTestButton(
                    label: '+ Thêm máy',
                    size: AutoTestButtonSize.compact,
                    pill: true,
                    onPressed: _addPrinterSlot,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final VirtualPrinterSlot slot in _hub.slots) ...<Widget>[
                VirtualPrinterCard(
                  hub: _hub,
                  slot: slot,
                  onToggle: (bool v) => unawaited(_toggleSlot(slot, v)),
                  onTestSlot: () => unawaited(_testSlot(slot)),
                  onDeleteSlot: _hub.slots.length > 1
                      ? () => unawaited(_hub.removeSlot(slot))
                      : null,
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );

        final Widget billsPanel = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                AutoTestChip(
                  label: 'Tất cả (${allJobs.length})',
                  selected: _filterPrinterId.isEmpty,
                  compact: true,
                  onTap: () => setState(() => _filterPrinterId = ''),
                ),
                ..._hub.slots.map(
                  (VirtualPrinterSlot s) => AutoTestChip(
                    label: '${s.name} :${s.port}',
                    selected: _filterPrinterId == s.id,
                    color: s.isLabel
                        ? AutoTestColors.teal
                        : AutoTestColors.primary,
                    compact: true,
                    onTap: () => setState(() => _filterPrinterId = s.id),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: VirtualPrinterBillsView(
                jobs: filteredJobs,
                onSelectJob: _openPreview,
              ),
            ),
          ],
        );

        final Widget consolePanel = VirtualPrinterConsoleView(
          logs: logs,
          onCopied: () => AutoTestToast.show(context, 'Đã copy nhật ký'),
        );
        final Widget stressPanel = VirtualPrinterStressView(
          hub: _hub,
          onResult: (String msg) => AutoTestToast.show(context, msg),
        );

        return AutoTestPageShell(
          title: 'Máy in ảo (Studio)',
          subtitle: '${_hub.hostIp.value} · $activeCount/${_hub.slots.length} đang bật',
          maxWidth: 1240,
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: AutoTestIconButton(
                tooltip: 'Copy IP LAN',
                icon: CupertinoIcons.doc_on_doc,
                color: AutoTestColors.primary,
                backgroundColor: AutoTestColors.primarySoft,
                onPressed: () {
                  unawaited(
                    Clipboard.setData(ClipboardData(text: _hub.hostIp.value)),
                  );
                  AutoTestToast.show(context, 'Đã copy ${_hub.hostIp.value}');
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: AutoTestIconButton(
                tooltip: 'Làm mới IP Wi-Fi',
                icon: CupertinoIcons.refresh,
                onPressed: () => unawaited(_hub.refreshHostIp()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AutoTestIconButton(
                tooltip: 'Xoá phiếu & nhật ký',
                icon: CupertinoIcons.trash,
                color: AutoTestColors.danger,
                backgroundColor: AutoTestColors.dangerSoft,
                onPressed: _hub.clearHistory,
              ),
            ),
          ],
          body: LayoutBuilder(
            builder: (BuildContext ctx, BoxConstraints constraints) {
              final bool isTablet = constraints.maxWidth >= _tabletBreakpoint;
              if (isTablet) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(width: _tabletSidebarWidth, child: printerList),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            CupertinoSlidingSegmentedControl<int>(
                              groupValue: _tabletTab,
                              children: <int, Widget>{
                                0: Text('Phiếu (${filteredJobs.length})'),
                                1: Text('Nhật ký (${logs.length})'),
                                2: const Text('Stress'),
                              },
                              onValueChanged: (int? v) {
                                if (v != null) setState(() => _tabletTab = v);
                              },
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: switch (_tabletTab) {
                                0 => billsPanel,
                                1 => consolePanel,
                                _ => stressPanel,
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CupertinoSlidingSegmentedControl<int>(
                      groupValue: _phoneTab,
                      children: <int, Widget>{
                        0: Text('Máy in ($activeCount)'),
                        1: Text('Phiếu (${filteredJobs.length})'),
                        2: const Text('Log'),
                        3: const Text('Stress'),
                      },
                      onValueChanged: (int? v) {
                        if (v != null) setState(() => _phoneTab = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: switch (_phoneTab) {
                        0 => printerList,
                        1 => billsPanel,
                        2 => consolePanel,
                        _ => stressPanel,
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

