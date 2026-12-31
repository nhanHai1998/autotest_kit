import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Opens the Network Chaos & API Fault Injection bottom sheet.
Future<void> showNetworkChaosSheet(
  BuildContext context, {
  String? prefillPath,
  String? prefillMethod,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AutoTestColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext ctx) => _NetworkChaosSheet(
      prefillPath: prefillPath,
      prefillMethod: prefillMethod,
    ),
  );
}

class _NetworkChaosSheet extends StatefulWidget {
  const _NetworkChaosSheet({this.prefillPath, this.prefillMethod});

  final String? prefillPath;
  final String? prefillMethod;

  @override
  State<_NetworkChaosSheet> createState() => _NetworkChaosSheetState();
}

class _NetworkChaosSheetState extends State<_NetworkChaosSheet> {
  late final TextEditingController _pathCtrl = TextEditingController(
    text: widget.prefillPath ?? '',
  );
  ApiFaultType _selectedFault = ApiFaultType.http500;
  bool _oneShot = true;

  @override
  void dispose() {
    _pathCtrl.dispose();
    super.dispose();
  }

  void _addRule() {
    final String path = _pathCtrl.text.trim();
    if (path.isEmpty) {
      AutoTestToast.show(context, 'Nhập đường dẫn API (vd: /bill/create)');
      return;
    }
    AutoTestKit.networkChaos.addFaultRule(
      pathPattern: path,
      method: widget.prefillMethod,
      faultType: _selectedFault,
      remainingHits: _oneShot ? 1 : -1,
    );
    _pathCtrl.clear();
    AutoTestToast.show(
      context,
      '⚡ Đã đặt ép lỗi ${_selectedFault.label} cho "$path"',
    );
  }

  @override
  Widget build(BuildContext context) {
    final NetworkChaosController chaos = AutoTestKit.networkChaos;
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    return ListenableBuilder(
      listenable: chaos,
      builder: (BuildContext context, _) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AutoTestColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      const Icon(
                        CupertinoIcons.wifi_exclamationmark,
                        color: AutoTestColors.warning,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Giả lập Mạng & Ép lỗi API',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AutoTestColors.ink,
                          ),
                        ),
                      ),
                      if (chaos.isActive)
                        AutoTestButton(
                          label: 'Tắt hết',
                          variant: AutoTestButtonVariant.destructive,
                          size: AutoTestButtonSize.compact,
                          pill: true,
                          onPressed: chaos.reset,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Chỉ chặn/làm chậm API của app — Wi-Fi & gửi báo lỗi Discord vẫn hoạt động bình thường.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildOfflineCard(chaos),
                  const SizedBox(height: 10),
                  _buildDelayCard(chaos),
                  const SizedBox(height: 10),
                  _buildFaultInjectionCard(chaos),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOfflineCard(NetworkChaosController chaos) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: chaos.offlineMode
              ? AutoTestColors.danger.withValues(alpha: 0.5)
              : AutoTestColors.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            CupertinoIcons.wifi_slash,
            color: chaos.offlineMode
                ? AutoTestColors.danger
                : AutoTestColors.inkSecondary,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Offline giả lập',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.ink,
                  ),
                ),
                Text(
                  'Mọi API của app lập tức báo mất mạng',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          CupertinoSwitch(
            value: chaos.offlineMode,
            activeTrackColor: AutoTestColors.danger,
            onChanged: chaos.setOfflineMode,
          ),
        ],
      ),
    );
  }

  Widget _buildDelayCard(NetworkChaosController chaos) {
    const List<(String, int)> presets = <(String, int)>[
      ('Bình thường', 0),
      ('Chậm 2s', 2000),
      ('Chậm 5s', 5000),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Độ trễ mạng (Test loading / chống bấm đúp)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map(((String, int) item) {
              final bool selected = chaos.artificialDelayMs == item.$2;
              return AutoTestChip(
                label: item.$1,
                selected: selected,
                color: AutoTestColors.warning,
                onTap: () => chaos.setArtificialDelayMs(item.$2),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFaultInjectionCard(NetworkChaosController chaos) {
    return Container(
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
            'Ép lỗi 1 API cụ thể',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _pathCtrl,
            placeholder: 'Đường dẫn API (vd: /bill/create)',
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ApiFaultType.values.map((ApiFaultType type) {
              return AutoTestChip(
                label: type.label,
                selected: _selectedFault == type,
                color: AutoTestColors.danger,
                compact: true,
                onTap: () => setState(() => _selectedFault = type),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: AutoTestChip(
                  label: _oneShot ? 'Chặn 1 lần rồi tự tắt' : 'Chặn liên tục',
                  icon: CupertinoIcons.repeat,
                  selected: !_oneShot,
                  color: AutoTestColors.violet,
                  compact: true,
                  onTap: () => setState(() => _oneShot = !_oneShot),
                ),
              ),
              const SizedBox(width: 8),
              AutoTestButton(
                label: '+ Đặt ép lỗi',
                variant: AutoTestButtonVariant.primary,
                color: AutoTestColors.danger,
                size: AutoTestButtonSize.compact,
                onPressed: _addRule,
              ),
            ],
          ),
          if (chaos.faultRules.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...chaos.faultRules.map((ApiFaultRule rule) {
              final String hits = rule.remainingHits < 0
                  ? 'Liên tục'
                  : 'Còn ${rule.remainingHits} lần';
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${rule.method ?? 'ANY'} ${rule.pathPattern} → ${rule.faultType.label} ($hits)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.danger,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        CupertinoIcons.xmark_circle_fill,
                        size: 18,
                        color: AutoTestColors.inkMuted,
                      ),
                      onPressed: () => chaos.removeFaultRule(rule.id),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
