# Hướng Dẫn Sử Dụng `autotest_kit` Cho QA / Tester

Tài liệu ngắn gọn giúp Tester vừa test tay bình thường trên ứng dụng Flutter vừa **kiểm tra / validate nhanh chỉ số & ô nhập tại chỗ**, **ghi hành trình sinh Test Case (kèm điều kiện NẾU → THÌ xuyên màn & API)** và **báo lỗi UI/API có khoanh vùng ảnh + ghim trường JSON sai** chỉ trong vài chạm.

---

## 1. Kết nối 1 lần duy nhất (Theo từng Dev / Dự án)
1. Ở mép màn hình có **thanh gạt mảnh** (ẩn gọn không che giao diện).
2. Chạm vào thanh gạt → bấm **`Kết nối`**.
3. Nhập **Tên Người kiểm thử** (VD: `Lan QA`) → bấm **`Lưu tên`** (tự nhớ trên thiết bị, tắt mở app không cần nhập lại).
4. Bấm ô **Discord**, **Jira Webhook**, **Jira API**, hoặc **Webhook khác** → bấm **`Dán`** từ Clipboard → đặt tên theo Dev/Kênh (VD: `Dev A`, `Dev B`, `Jira Dự án`) → bấm **`Gửi thử`** → **`Lưu & Kết nối`**.
   - Có thể gắn **nhiều Webhook của nhiều Dev khác nhau** và đổi nhanh ngay lúc gửi (**`Chọn 1 Dev`** hoặc **`Gửi nhiều kênh`**).
   - Dùng **`Copy mã cấu hình`** / **`Dán khôi phục`** (`autotestkit://cfg/...`) để chuyển cài đặt sang máy khác trong 1 giây.

---

## 2. Thanh nổi dạng Lưới (GridView), Kiểm tra & Điều kiện `NẾU → THÌ`

Kéo thanh gạt sát mép ra sẽ hiện **bảng lưới gọn gàng** (**2×4 trên Điện thoại**, **4×2 trên iPad/Tablet** — không dài màn hình) với 2 nút tách biệt rõ ràng: **`🛡 Kiểm tra`** và **`🔀 Điều kiện`** (dùng được cả khi **chưa bấm Ghi** lẫn **đang Ghi**):
- **Khi chưa bấm Ghi:** Chạm vào ô nhập hoặc chỉ số bất kỳ → chọn điều kiện → màn hình chấm **Đạt (✓ xanh)** / **Lỗi (✕ đỏ)** ngay tại chỗ, kèm nút **Báo lỗi** điền sẵn mô tả nếu phát hiện sai.
- **Khi đang Ghi:** Vừa xem kết quả Đạt/Lỗi trực tiếp, vừa ghim thành bước kiểm tra vào Test Case để Replay tự động chấm.

### 2.1. Validate chỉ số & ô nhập (2A)
- **So sánh số** (tự tách số từ tiền `125.000đ`, `%`): `Khớp chính xác`, `Khác giá trị`, `Lớn hơn (>)`, `Lớn hơn/bằng (>=)`, `Nhỏ hơn (<)`, `Nhỏ hơn/bằng (<=)`, `Trong khoảng (min..max)` (VD: `0..100`).
- **Validate chữ & định dạng**: `Không được rỗng`, `Phải rỗng`, `Chứa chuỗi`, `Độ dài ký tự` (`10` hoặc `3..50`), `Đúng định dạng` (chọn nhanh: *Chỉ gồm số*, *Số nguyên*, *Số thập phân/Tiền*, *SĐT VN*, *Email*, *Mã số thuế*, hoặc nhập Regex).

### 2.2. Tự động test biên ô nhập (2B — Input Boundary)
1. Bấm **`🛡 Kiểm tra`** → chạm vào bất kỳ **ô nhập (`TextField`)** nào.
2. Bấm **`🧪 Tự động test validate ô nhập (Test biên)`**.
3. Chọn loại dữ liệu (`Số lượng / Số dương`, `Tiền / Đơn giá`, `Phần trăm 0–100%`, `Số điện thoại`, `Email`, `Chữ bắt buộc`) và thêm giá trị test riêng nếu muốn → bấm **`Chạy test biên`**.
4. Tool tự focus ô nhập, bơm lần lượt case sai/biên (rỗng, `0`, số âm, chữ `abc`, số quá lớn, giá trị hợp lệ), kiểm tra app có chặn nhập hoặc báo lỗi không, **tự khôi phục lại giá trị ban đầu của ô**, hiển thị bảng Đạt/Cảnh báo và cho bấm **Báo lỗi** nếu có case không chặn.

### 2.3. Điều kiện `NẾU → THÌ` hoàn toàn bằng tiếng Việt (Không cần gõ code!)
Bấm nút riêng **`🔀 Điều kiện`** trên bảng lưới nổi (hoặc chip **`Điều kiện`** trên thanh HUD khi đang ở chế độ Kiểm tra) — mở sheet **ghép câu tiếng Việt** hỗ trợ cả **chiều thuận** lẫn **chiều ngược** (đang đứng ở màn Bán hàng / Kho chợt nhớ ra vẫn gắn được ngay, không cần quay về Cài đặt!):
- **Nguồn 1 — `⚙ Cấu hình & Quyền` (Nhanh nhất — không cần rời màn đang test!):** Tìm & chạm chọn thẳng các cấu hình cửa hàng đang bật/tắt (VD: *Cho phép bán âm tồn kho*, *Giảm thuế GTGT*, *Áp dụng Voucher*, *Định mức NVL*...) hoặc mã quyền của tài khoản đang đăng nhập.
- **Nguồn 2 — `✏ Tự tạo mới` (Chiều ngược):** Chưa vào màn Cấu hình trước vẫn gõ tên ngắn (VD: `bat_chiet_khau_mon`) + chọn **`🟢 Đang BẬT` / `⚪ Đang TẮT`** để gắn ngay tại chỗ.
- **Nguồn 3 — `+ Biến đã nhớ`:** Ở màn Cấu hình/Phân quyền, bấm **`🛡 Kiểm tra`** → chạm Switch/Checkbox → **`📌 Nhớ trạng thái (ON/OFF)`** (giữ xuyên màn & qua **Logout → Login**).
- **Nguồn 4 — `+ API vừa gọi`:** Chạm API vừa gọi → chọn tab **`📥 Dữ liệu trả về`** (gồm cả `data[*]`) hoặc **`📤 Tham số gửi đi`** (`apiReq`) → chạm field là tự ghép thành dòng tiếng Việt!
- **Ghép nhiều điều kiện & Gắn vào luồng:** Bấm thêm bao nhiêu dòng tùy thích (chọn **`VÀ (đúng tất cả)`** hoặc **`HOẶC (đúng 1 cái)`**), đọc lại ngay câu tóm tắt tiếng Việt (`📖 Nếu ... → THÌ mới kiểm tra mục này`). Điều kiện được **gắn trực tiếp vào các bước kiểm tra tiếp theo trong CÙNG 1 luồng** (không đẻ thừa case mới); khi Replay ở cửa hàng/tài khoản chưa thỏa điều kiện, bước đó tự **⏭ Bỏ qua (Skip)** không báo lỗi oan!

### 2.4. Công thức Combo, Định mức NVL (BOM) & Đối chiếu Phiếu xuất kho
- **Bán Combo** *(VD: 2 combo × (2 SP A + 3 SP B))*: Nhớ `sl_combo`, `tp_a`, `tp_b` (từ UI hoặc API) → sang **Phiếu xuất kho** chọn **`Theo công thức`** → `sl_combo * tp_a` (`= 4`), `sl_combo * tp_b` (`= 6`).
- **Định mức NVL (BOM)** *(bán SP cha, trừ tồn kho NVL)*: Nhớ `ton_dau` ở màn Kho, `sl_ban` ở màn Bán hàng → kiểm tra tồn kho NVL sau bán với công thức `ton_dau - sl_ban * dinh_muc` hoặc đọc thẳng định mức từ API: `ton_dau - sl_ban * api(/product/detail).data.materials[0].quantity`.
- **Đối chiếu Tên SP / Đơn vị tính / Kho sang Phiếu xuất kho**: Nhớ `${ten_sp}`, `${don_vi}`, `${ten_kho}` ở màn trước → mở **Chi tiết phiếu xuất kho** (đã gắn sẵn key `warehouse_detail_product_name`, `warehouse_detail_product_unit`, `warehouse_detail_product_warehouse`, `warehouse_detail_product_quantity`, `warehouse_detail_product_amount`) → chạm chip `${ten_sp}` / `${don_vi}` / `${ten_kho}` trong rule `Khớp chính xác`.

### 2.5. Bắt & Kiểm tra Thông báo hiện nhanh (`🔔 Toast`)
- Mọi thông báo `AppNotification` hiện thoáng 2–3 giây rồi tắt đều được **tự động lưu vào bộ đệm lịch sử** (kèm nội dung, loại `Thành công` / `Lỗi` / `Cảnh báo` / `Thông tin` và thời điểm).
- **Cách dùng:** Ngay sau khi thao tác làm hiện Toast (kể cả khi Toast đã kịp biến mất!), bấm **`🛡 Kiểm tra`** → bấm nút **`🔔 Toast`** ngay trên thanh HUD → chọn đúng Toast vừa hiện trong danh sách (hoặc tự gõ từ khóa + chọn loại Toast).
  - Nếu **chưa bấm Ghi**: chấm **Đạt / Lỗi ngay tại chỗ** và có nút **Báo lỗi** nếu sai nội dung/loại thông báo.
  - Nếu **đang Ghi**: ghim thành bước kiểm tra Toast; khi **Replay**, tool tự chờ và dò lại bộ đệm Toast mới nhất.
- Ngoài ra, **🧪 Tự động test biên ô nhập** cũng tự nhận diện Toast lỗi/cảnh báo sau khi bấm lưu.

### 2.6. Kiểm tra Bộ lọc (Filter) đúng hay sai (`apiReq(...)` & `data[*]`)
Để biết kết quả lọc **đúng hay sai** (không phải chỉ đếm có dữ liệu), kiểm tra đủ **2 lớp** trong mục **`🔀 Chỉ kiểm tra khi...`**:
1. **Lớp 1 — App có gửi đúng điều kiện lọc lên BE không (`apiReq`):**
   - VD: `apiReq(/order/get-all-with-paging).status == 1` hoặc `apiReq(/order/get-all-with-paging).fromDate == 2026-04-01`.
   - Đọc thẳng từ cả **Query Params** lẫn **Request Body** của request vừa gọi.
2. **Lớp 2 — MỌI dòng dữ liệu trả về có đúng bộ lọc không (`data[*]`):**
   - VD: `api(/order/get-all-with-paging).data[*].status == 1` hoặc `api(/product/list).data[*].price >= 50000`.
   - Hệ thống duyệt **toàn bộ từng phần tử** trong danh sách trả về; chỉ cần **1 dòng lọt sai**, tool báo đỏ chính xác vị trí (VD: `Lọt sai ở mục #3/10: status là "0" (cần "1")`).
   - Có thể ghép 2 lớp trong 1 dòng duy nhất: `apiReq(/order/get-all-with-paging).status == 1 && api(/order/get-all-with-paging).data[*].status == 1`.

---

## 3. Ghi lại hành trình để sinh Auto Test Case + File Excel
1. Kéo thanh nổi ra → bấm **`Ghi`**. Thanh nổi tự thu gọn sát mép (chấm đỏ) để không che màn hình.
2. Thao tác test tay bình thường (bấm nút, nhập chữ, vuốt, chuyển màn...). Mật khẩu tự động ẩn thành `${TEST_PASSWORD}`, thao tác chạm vùng trống ẩn bàn phím / đóng popup tự nhận diện.
   - Bấm **`🛡 Kiểm tra`** bất kỳ lúc nào để ghim giá trị, công thức hoặc điều kiện `when`.
   - Bấm **`Undo`** nếu vừa bấm nhầm 1 bước.
3. Gặp lỗi UI giữa chừng? Bấm **`Báo lỗi`** gửi xong → chọn **`Tiếp tục chạy & ghi tiếp`** (không mất các bước trước đó!).
4. Xong luồng → bấm **`Dừng`** → điền nhanh **`Kết quả ĐÚNG là gì?`**, chọn Dev/Kênh nhận → bấm **`Gửi`**.
   - **📊 Tự động sinh Test Case trên Excel:** Hệ thống tự xuất kèm file **Excel (`.csv` chuẩn UTF-8 BOM, mở thẳng bằng Excel không lỗi font)** ghi sẵn đầy đủ *Mã TC, Tên Test Case, Các bước thực hiện, Điều kiện NẾU → THÌ, Điểm kiểm tra / Công thức / Toast, Kết quả mong đợi* để copy/ghép thẳng vào bảng Test Case Excel của dự án (kèm AI Prompt `.md`, Screen Maps `.json`, Session `.json` và Draft YAML `.yaml`).

---

## 4. Báo lỗi Giao diện (UI) hoặc Sai Dữ liệu (API / Payload)

### Dấu hiệu cảnh báo tự động ở mép màn hình
- **Chấm đỏ `API!`:** Vừa có API trả lỗi `4xx`/`5xx`, `status: false` hoặc mất kết nối.
- **Chấm tím `DATA!`:** Dù server trả `HTTP 200 OK`, bộ kiểm tra tự động phát hiện dữ liệu gửi lên sai quy tắc nghiệp vụ.

### Cách A — Báo lỗi có khoanh ảnh màn hình
1. Kéo thanh nổi ra → bấm **`Báo lỗi`** (tự chụp ảnh sạch không dính nút nổi).
2. Khoanh khung / vẽ tự do / mũi tên / che thông tin nhạy cảm → bấm **Tiếp tục**.
3. Chọn loại lỗi, mức độ, mô tả ngắn, chọn **1 Dev hoặc nhiều Dev/Kênh** → bấm **`Gửi báo cáo lỗi`**.

### Cách B — Soi API & Ghim nhiều trường dữ liệu sai cùng lúc
1. Kéo thanh nổi ra → bấm **`API`** → mở request cần kiểm tra (xem đủ **Request Body, Query Params, Headers, Response** hoặc bật **`JSON gốc`**).
2. Chạm thẳng vào từng trường bị sai → nhập giá trị đúng mong muốn để ghim.
3. Muốn ghim tiếp ở API khác? Bấm **`Ghim thêm API khác`** (giỏ ghim tự giữ nguyên kể cả khi bạn đóng màn đi test tiếp rồi quay lại).
4. Bấm **`Gửi tất cả (N lỗi · K API)`** → chọn Dev/Kênh nhận → gửi 1 phát kèm đủ log API & lệnh `cURL` đã che token.
