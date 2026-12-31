import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';
import 'virtual_printer_studio_page.dart';

/// Factory tạo sẵn [AutoTestCustomInspector] cho **Virtual Printer Studio**
/// để bất kỳ app POS Flutter nào gắn vào `AutoTestKitConfig.customInspectors`
/// chỉ bằng 1 dòng code.
class VirtualPrinterInspector {
  const VirtualPrinterInspector._();

  static AutoTestCustomInspector create({
    void Function(VirtualPrinterJobModel job)? onJobReceived,
  }) {
    VirtualPrinterHub.instance.onJobReceived = onJobReceived;
    return AutoTestCustomInspector(
      id: 'autotest_virtual_printer_studio',
      title: 'Máy in ảo (Studio)',
      subtitle: '9100/9101/9102 · Xem phiếu PNG · Stress',
      icon: CupertinoIcons.printer_fill,
      badgeCountProvider: () => VirtualPrinterHub.instance.jobs.value.length,
      builder: (_) => const VirtualPrinterStudioPage(),
    );
  }
}

