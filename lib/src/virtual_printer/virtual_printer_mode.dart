/// 7 chế độ trạng thái / lỗi DLE EOT đồng bộ 1-1 với `virtual_escpos_printer`.
enum VirtualPrinterMode {
  ok(
    code: 'ok',
    label: 'Bình thường (0x12)',
    description: 'Nhận in bình thường — trả DLE EOT = 0x12.',
    dleStatusByte: 0x12,
  ),
  paperOut(
    code: 'out_of_paper',
    label: 'Hết giấy (0x72)',
    description: 'Giả lập hết giấy — trả DLE EOT = 0x72.',
    dleStatusByte: 0x72,
  ),
  nearEnd(
    code: 'near_end',
    label: 'Sắp hết giấy (0x1E)',
    description: 'Giả lập sắp hết giấy — trả DLE EOT = 0x1E.',
    dleStatusByte: 0x1E,
  ),
  coverOpen(
    code: 'cover_open',
    label: 'Mở nắp (0x16)',
    description: 'Giả lập mở nắp máy in — trả DLE EOT = 0x16.',
    dleStatusByte: 0x16,
  ),
  offline(
    code: 'offline',
    label: 'Ngoại tuyến (Chặn TCP)',
    description: 'Từ chối mọi kết nối TCP tới cổng máy in.',
    dleStatusByte: null,
  ),
  dropMid(
    code: 'drop_mid',
    label: 'Đứt giữa chừng (~8KB)',
    description: 'Ngắt TCP đột ngột sau khi nhận ~8KB dữ liệu.',
    dleStatusByte: 0x12,
  ),
  noReply(
    code: 'no_reply',
    label: 'Không trả lời DLE EOT',
    description: 'Im lặng không phản hồi lệnh hỏi trạng thái.',
    dleStatusByte: null,
  );

  const VirtualPrinterMode({
    required this.code,
    required this.label,
    required this.description,
    required this.dleStatusByte,
  });

  final String code;
  final String label;
  final String description;
  final int? dleStatusByte;
}

