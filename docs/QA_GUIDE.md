# Hướng Dẫn Sử Dụng `autotest_kit` Cho QA / Tester

Tài liệu ngắn gọn giúp Tester vừa test tay bình thường vừa **tự ghi test case** và **báo lỗi có khoanh vùng ảnh + dữ liệu API** chỉ trong 30 giây.

---

## 1. Cài đặt 1 lần duy nhất (Không cần đăng nhập mỗi lần báo lỗi)
1. Ở mép phải màn hình có **thanh gạt nhỏ màu xanh/đỏ** (ẩn gọn không che giao diện).
2. Chạm vào thanh gạt (hoặc vuốt ngang ra) để mở thanh điều khiển → bấm **Cài đặt**.
3. Nhập **Tên Tester** (VD: `Lan QA`) và dán link **Discord Webhook** (kênh riêng của bạn hoặc kênh báo lỗi team) → bấm **Ping thử Discord** → bấm **Lưu**.
   *(Nếu bản cài đã được Dev cấu hình sẵn link Discord/Jira thì bạn chỉ cần nhập tên hoặc dùng luôn!)*

---

## 2. Cách ghi lại thao tác để sinh Auto Test Case
1. Kéo thanh ở mép ra → bấm **`Ghi`**. Thanh ở mép tự thu gọn lại và hiện chấm đỏ để không che màn hình.
2. Thực hiện các bước test tay bình thường (bấm nút, vuốt, nhập chữ...).
   - **Ghim điểm cần kiểm tra (Assert):** Kéo thanh ra → bấm **`Assert`** → chạm vào ô Tổng tiền / Tồn kho / Trạng thái cần kiểm tra.
   - **Bấm nhầm 1 bước:** Kéo thanh ra → bấm **`Undo`** để xóa bước vừa bấm.
3. Xong luồng → kéo thanh ra → bấm **`Dừng`** → nhập **Tên kịch bản** (VD: `TC_01_ban_hang_giam_gia`) → bấm **`Lưu & Xuất Test Case`**.

---

## 3. Cách báo lỗi giao diện (UI) hoặc lỗi gửi sai Data (API / Payload)
### Dấu hiệu cảnh báo tự động ngay ở mép màn hình
- **Chấm đỏ `API !`:** Vừa có API trả lỗi `4xx`/`5xx`, `status: false` hoặc mất kết nối.
- **Chấm tím `DATA !`:** Dù server trả `200 OK`, hệ thống tự phát hiện app **gửi sai hoặc thiếu trường dữ liệu** (VD: thiếu `warehouseId`, lệch tổng tiền, sai `childType`...).

### 3 bước gửi báo lỗi trong 30 giây
1. Kéo thanh ở mép ra → bấm **`Báo lỗi`** (app tự chụp màn hình sạch, không dính thanh công cụ).
2. **Khoanh vùng lỗi trực tiếp trên ảnh:**
   - Chọn **Khung** (vẽ hình chữ nhật), **Vẽ tự do**, **Mũi tên** để chỉ chỗ lỗi, hoặc **Che mờ** để che SĐT/thông tin nhạy cảm.
   - Nếu là lỗi thuần dữ liệu API không cần ảnh, bấm **Bỏ ảnh**.
   - Bấm **Viết mô tả lỗi**.
3. **Điền mô tả & Đính kèm API sai data:**
   - Chọn **Loại lỗi** (VD: *UI vỡ/lệch*, *Sai data gửi lên (Payload)*, *Sai tiền/tồn kho*...) và **Mức độ**.
   - Nếu là lỗi sai trường dữ liệu: bấm vào ô **API & Trường Data đính kèm** → mở API vừa gọi (VD: `POST .../bill/create`) → tìm tên trường (VD: `warehouseId`) → **chạm thẳng vào dòng trường bị sai** để ghim và ghi giá trị kỳ vọng.
   - Bấm **`Gửi báo cáo lỗi`** → ảnh khoanh đỏ + chuỗi bước tái hiện + file `api_trace.json` (kèm `cURL`) sẽ được gửi thẳng lên **Discord** (và tự tạo ticket **Jira** nếu đã bật).
