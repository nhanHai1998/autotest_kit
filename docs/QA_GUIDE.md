# Hướng Dẫn Sử Dụng `autotest_kit` Cho QA / Tester

Tài liệu ngắn gọn giúp Tester vừa test tay bình thường trên mọi ứng dụng Flutter vừa **ghi hành trình sinh Test Case** và **báo lỗi UI/API có khoanh vùng ảnh + ghim trường JSON sai** chỉ trong vài chạm.

---

## 1. Kết nối 1 lần duy nhất (Theo từng Dev / Dự án)
1. Ở mép màn hình có **thanh gạt mảnh** (ẩn gọn không che giao diện).
2. Chạm vào thanh gạt → bấm **`Kết nối`**.
3. Nhập **Tên Người kiểm thử** (VD: `Lan QA`) → bấm **`Lưu tên`** (tự nhớ trên thiết bị, tắt mở app không cần nhập lại).
4. Bấm ô **Discord**, **Jira Webhook**, **Jira API**, hoặc **Webhook khác** → bấm **`Dán`** từ Clipboard → đặt tên theo Dev/Kênh (VD: `Dev A`, `Dev B`, `Jira Dự án`) → bấm **`Gửi thử`** → **`Lưu & Kết nối`**.
   - Có thể gắn **nhiều Webhook của nhiều Dev khác nhau** và đổi nhanh ngay lúc gửi (**`Chọn 1 Dev`** hoặc **`Gửi nhiều kênh`**).
   - Dùng **`Copy mã cấu hình`** / **`Dán khôi phục`** (`autotestkit://cfg/...`) để chuyển cài đặt sang máy khác trong 1 giây.

---

## 2. Ghi lại hành trình để sinh Auto Test Case + File Excel
1. Kéo thanh nổi ra → bấm **`Ghi`**. Thanh nổi tự thu gọn sát mép (chấm đỏ) để không che màn hình.
2. Thao tác test tay bình thường (bấm nút, nhập chữ, vuốt, chuyển màn...). Mật khẩu tự động ẩn thành `${TEST_PASSWORD}`, thao tác chạm vùng trống ẩn bàn phím / đóng popup tự nhận diện.
   - **Ghim điểm kiểm tra Đúng / Sai (`📌 Assert`):** Kéo thanh ra → bấm **`Assert`** → chạm vào chữ / số / trạng thái cần khớp → xác nhận hoặc sửa đúng **Giá trị ĐÚNG mong muốn** *(hỗ trợ Khớp chính xác, Chứa chuỗi, Theo công thức động, Phải hiển thị, Không hiển thị)*.
   - **Quét bản đồ key của Dialog / Popup (`Quét màn`):** Mở hộp thoại cần lưu Map key/text → kéo thanh ra bấm **`Quét màn`** *(các màn hình thường đã được tự động quét ngầm khi chuyển màn)*.
   - **Bấm nhầm 1 bước:** Bấm **`Undo`** để xóa bước cuối.
3. Gặp lỗi UI giữa chừng? Bấm **`Báo lỗi`** gửi xong → chọn **`Tiếp tục chạy & ghi tiếp`** (không mất các bước trước đó!).
4. Xong luồng → bấm **`Dừng`** → điền nhanh 1 ô **`Kết quả ĐÚNG là gì?`** (hoặc bấm chip gợi ý), bật **`⭐ Đánh dấu BẢN CHUẨN (Baseline)`** nếu bản app đang chạy đúng 100%, chọn Dev/Kênh nhận → bấm **`Gửi`**.
   - Hệ thống tự gửi đủ bộ file: **Excel (`.csv`)**, **AI Prompt (`.md`)**, **Map màn hình (`_screen_maps.json`)**, **Session (`.json`)** và **Draft YAML (`.yaml`)**.

---

## 3. Báo lỗi Giao diện (UI) hoặc Sai Dữ liệu (API / Payload)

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
