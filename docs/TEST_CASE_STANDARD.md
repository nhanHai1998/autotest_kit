# Quy Chuẩn Tổ Chức Thư Mục, Đặt Mã & Sinh Auto Test Case (`autotest_kit`)

Tài liệu này là **quy chuẩn thống nhất** cho cả **QA/Tester** lẫn **AI** khi chuyển một hành trình đã ghi (`session.json` + `_steps.csv` + `_ai_prompt.md`) thành bộ Auto Test Case chuẩn, chạy ổn định lâu dài.

---

## 1. Quy chuẩn đặt Mã Test Case (`caseCode`) & Tên File

| Thành phần | Quy tắc | Ví dụ chuẩn | Sai (Cấm) |
| :--- | :--- | :--- | :--- |
| **Mã TC (`caseCode`)** | `TC_<MODULE>_<STT>` (3 chữ số) hoặc mã nghiệp vụ ngắn, IN HOA, không dấu, không khoảng trắng | `TC_SALES_001`, `TC_VOUCHER_012`, `DM-056` | `test ban hang 1`, `tc 1` |
| **Tên Module (`suiteName`)** | `snake_case`, chữ thường, không dấu, ngắn gọn theo phân hệ | `auth`, `sales`, `voucher`, `inventory`, `offline`, `shift`, `invoice` | `Bán Hàng`, `TestMoi` |
| **Tên file YAML** | `<CASE_CODE>_<mo_ta_ngan_khong_dau>.yaml` | `TC_SALES_001_ban_hang_voucher_giam_10.yaml` | `test1.yaml`, `Bán hàng.yaml` |

---

## 2. Quy chuẩn cấu trúc thư mục đích

Mọi dự án autotest dùng `autotest_kit` tổ chức thư mục theo đúng cây 4 tầng sau:

```text
<project_autotest>/
├── subflows/                                 # Bước dùng chung toàn dự án
│   ├── reset_home.yaml                       # Đưa app về màn hình khởi đầu sạch (Anti-Domino)
│   └── dismiss_system_dialogs.yaml
├── screen_maps/                              # Bản đồ Semantics ID chia theo từng màn hình
│   └── <module>/<screen_name>.md
├── flows/                                    # Toàn bộ kịch bản kiểm thử
│   └── <module>/                             # 1 thư mục cho mỗi phân hệ (VD: sales, voucher, offline)
│       ├── 00_login_<env>.yaml               # Đăng nhập & chuẩn bị ngữ cảnh ban đầu
│       ├── cases/                            # TẤT CẢ test case lẻ đặt tại đây
│       │   ├── TC_<MOD>_001_<mo_ta>.yaml
│       │   └── TC_<MOD>_002_<mo_ta>.yaml
│       ├── SUITE_<MOD>_01_<nhom>.yaml        # Gom các case cùng nhóm nghiệp vụ
│       └── ALL_<MOD>_TEST.yaml               # File Master nối toàn bộ SUITE của phân hệ
└── excel_specs/                              # (Tuỳ chọn) Lưu các file `<MA_TC>_steps.csv` mở bằng Excel
```

> **Quy tắc bắt buộc:**
> - **Cấm** đặt file test case lẻ lộn xộn ở gốc `flows/` hoặc ngoài thư mục `cases/`.
> - Khi thêm 1 case mới vào `flows/<module>/cases/`, bắt buộc nối thêm dòng `- runFlow: cases/<ten_file>.yaml` vào `SUITE_<MOD>_*.yaml` và `ALL_<MOD>_TEST.yaml` (kèm `- runFlow: ../../subflows/reset_home.yaml` giữa các case để tránh hiệu ứng domino).

---

## 3. Quy chuẩn 4 file tự động sinh khi Tester kết thúc ghi

Khi Tester bấm **Dừng** và chọn **Gửi hành trình lên kênh (Discord / Webhook)**, `autotest_kit` tự đóng gói và đính kèm **4 file chuẩn**:

| File | Mục đích | Người dùng chính |
| :--- | :--- | :--- |
| **`<STEM>_steps.csv`** | Bảng thao tác chuẩn **UTF-8 BOM** — mở trực tiếp bằng **Microsoft Excel** hoặc import **Google Sheets** không lỗi tiếng Việt | QA / BA / PM |
| **`<STEM>_ai_prompt.md`** | Đoạn Prompt chuẩn đã điền sẵn Mã TC, Module, File đích `flows/<module>/cases/...yaml`, Kỳ vọng, Tóm tắt bước & API | Tester copy đưa cho AI |
| **`<STEM>_session.json`** | Dữ liệu có cấu trúc đầy đủ (Semantics ID, bounds, input, API payload/response, lỗi) | AI & script `import_recorded_session.py` |
| **`<STEM>_draft.yaml`** | Bản YAML nháp ban đầu để xem nhanh luồng thao tác | QA / Dev |

### Chuẩn 12 cột trong file Excel (`_steps.csv`)
`Ma_TC | Module | Ten_Kich_Ban | STT | Man_Hinh | Hanh_Dong | Semantics_ID | Nhan_Hien_Thi | Du_Lieu_Nhap | Thieu_ID | Ky_Vong | Ghi_Chu`

---

## 4. 5 Luật Thép Khi AI / Dev Chuyển Hành Trình Thành YAML Chuẩn

1. **100% Selector động bằng `id:` (`Semantics ID`):**
   - Ưu tiên tuyệt đối `id:` thay cho chữ tiếng Việt cứng.
   - **Cấm** giữ mã phần tử cố định theo ID database (VD: `_sp747` phải đổi thành regex động `.*_sp.*` kèm `scrollUntilVisible`).
   - Nếu bước nào trong CSV có `Thieu_ID = CO`: tra `screen_maps/` thay bằng `id:` chuẩn; nếu app chưa gắn thì báo Dev bổ sung vào `AutoTestIds`.
2. **Cấm hardcode số tiền / tổng tiền / tồn kho cố định:**
   - Mọi bước `assert_pin` trên số tiền hoặc số lượng phải chuyển sang **`captureVar`** + **`assertFormula`** (tính động theo giá trị live trên màn hình).
3. **Cấm hardcode tọa độ pixel (`point: "540, 1200"`):**
   - Chỉ dùng `id:`, `text:`, hoặc phần trăm tương đối trên một phần tử.
4. **Cấm che mật khẩu & dữ liệu nhạy cảm bằng chữ thật:**
   - Luôn dùng biến môi trường `${TEST_PASSWORD}`, `${TEST_ACCOUNT}`.
5. **Khóa lỗi dữ liệu gửi lên bằng `assertApiPayload` & Cấm lạm dụng `optional: true`:**
   - Không đặt `optional: true` trên bước bấm Lưu / Thanh toán / Xác nhận (sẽ nuốt lỗi thật).
   - Với các case kiểm tra tính đúng đắn dữ liệu gửi BE (VD: `warehouseId`, `discountAmount`, `voucherId`), bổ sung khối `assertApiPayload` ngay sau bước gửi đơn.

---

## 5. Quy trình chuẩn 3 bước từ Tester → File Test Case hoàn chỉnh

1. **Bước 1 (Tester trên điện thoại/máy ảo):** Bấm **Ghi** → thao tác hết hành trình (nhớ bấm **Assert** vào ô tiền/tồn kho quan trọng) → bấm **Dừng** → nhập **Mã TC**, **Module**, **Tên**, **Kỳ vọng** → bấm **Gửi hành trình lên kênh**.
2. **Bước 2 (Xuất nhanh hoặc nhờ AI hoàn thiện):**
   - **Cách nhanh (tự động bằng CLI):**
     ```bash
     python3 tools/import_recorded_session.py <STEM>_session.json --project ../easy_pos_autotest --csv
     ```
     *(Tự đặt file vào đúng `flows/<module>/cases/<STEM>.yaml` và xuất luôn `<STEM>_steps.csv`.)*
   - **Cách chuẩn full công thức (dùng AI):** Tải `<STEM>_session.json` + copy nội dung `<STEM>_ai_prompt.md` từ Discord dán cho AI → AI sẽ hoàn thiện công thức `captureVar` + `assertFormula` + `assertApiPayload` + nối vào `SUITE_*.yaml` / `ALL_<MOD>_TEST.yaml`.
3. **Bước 3 (Kiểm chứng trước khi đưa vào bộ chạy chính):**
   - Mở Tab **Lint & Key Contract** trên Web Control Panel (`./tools/start_dashboard.sh`) để đảm bảo **0 lỗi lint**, sau đó bấm **Chạy thử** trực tiếp trên thiết bị.
