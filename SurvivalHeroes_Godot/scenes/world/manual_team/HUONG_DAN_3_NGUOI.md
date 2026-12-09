# Hướng Dẫn Chia Việc Xếp Map Thủ Công Cho Team 3 Người

> **An toàn tuyệt đối:** Thư mục `scenes/world/manual_team/` này **tách riêng 100% khỏi bản game chính (`Map720.tscn`)**. Mọi người thoải mái kéo thả, xoay, xóa, thử nghiệm mà **không bao giờ làm hỏng nhánh chính**.

---

## 1. Phân Công File & Khu Vực Cho Từng Thành Viên

| Thành viên | File phụ trách (CHỈ MỞ & SỬA FILE NÀY) | Khu vực phụ trách trên bản đồ | Số lượng có sẵn trong file |
|---|---|---|---|
| **Người 1** | `scenes/world/manual_team/Nguoi1_TrungTam_NhaGiam.tscn` | **Khu Đô Thị Chính & Tây Bắc:** Quảng Trường Trung Tâm, Khu Chợ, Khu Nhà Ở, Khu Xưởng, Nhà Giam, Nơi Lưu Đày, Vườn Hoa | `44` nhà · `85` rương/thùng/rào · `36` bụi cỏ |
| **Người 2** | `scenes/world/manual_team/Nguoi2_BoLac_HamMo.tscn` | **Khu Đông Bắc & Đông Nam:** Bộ Lạc Man Tộc, Di Tích Thất Lạc, Di Tích Tiên Tổ, Vực Sâu, Địa Lao, Trạm Gác, Mê Cung Hài Cốt, Phế Thôn, Nghĩa Địa, Thần Điện Hắc Ám | `32` nhà · `68` rương/thùng/rào · `68` bụi cỏ |
| **Người 3** | `scenes/world/manual_team/Nguoi3_GiaoDuong_TangKim.tscn` | **Khu Tây & Tây Nam:** Giáo Đường Huyết Sắc, Tàng Kim Trấn, Mỏ Kho Báu, Đường Ray | `30` nhà · `56` rương/thùng/rào · `56` bụi cỏ |

### Các file dùng chung (KHÔNG SỬA)
- `TerrainBase_KhongSua.tscn`: Mặt đất, đường lát đá, núi biên, cây đá rìa ngoài — **tuyệt đối không sửa**.
- `Map720_TeamMaster.tscn`: File tự động ghép bài của cả 3 người lại để xem toàn cảnh bản đồ.
- `Playtest_TeamMaster.tscn`: Mở file này rồi bấm **`F6`** để chạy nhân vật đi thử trực tiếp trên bản map 3 người vừa xếp!

---

## 2. Cách Làm Từng Bước (Cực Dễ, 4 Bước)

1. Mở Godot Editor bằng `launchers/Mo_Godot_Editor.bat`.
2. Mở **đúng file của mình** trong thư mục `scenes/world/manual_team/` (ví dụ Người 1 mở `Nguoi1_TrungTam_NhaGiam.tscn`).
   - *Bên dưới đã có sẵn tấm bản đồ 2D mờ (`_NenThamKhao_KhongXoa`) để bạn nhìn rõ đường đi & tên địa danh khi xếp — tấm này sẽ tự biến mất khi ghép vào bản đồ 3D.*
3. **Kéo thả & chỉnh vị trí:**
   - Chọn từng ngôi nhà (trong `Nha_CongTrinh`), từng rương/thùng/rào chắn (trong `Ruong_Va_ThungDo`), từng bụi cỏ (trong `BuiCo_TangHinh`) để di chuyển (`W`), xoay (`E`), nhân đôi (`Ctrl+D`) hoặc xóa (`Delete`).
   - Muốn **thêm model mới** từ máy: kéo thả từ FileSystem vào đúng nhóm:
     - Nhà mới → kéo từ `assets/models/buildings/wrappers/*.tscn` *(luôn kéo file `.tscn` trong `wrappers/` để giữ nguyên cửa mở & tự ẩn mái)*.
     - Cây mới → `assets/models/scatter/trees/*.glb`
     - Tường / Đạo cụ / Rương → `assets/models/walls/` hoặc `assets/models/props/`
4. Xếp xong bấm **`Ctrl+S`** để lưu đúng file của mình, rồi gửi file đó (hoặc push Git) để ghép vào `Map720_TeamMaster.tscn`.

---

## 3. Quy Tắc "3 KHÔNG" Để Không Bao Giờ Lỗi

1. **KHÔNG mở sửa file của 2 người kia** và **KHÔNG sửa `TerrainBase_KhongSua.tscn` / `Map720.tscn`**.
2. **KHÔNG xóa node `_NenThamKhao_KhongXoa`** (nó chỉ dùng để canh vị trí khi xếp và tự ẩn lúc chạy game).
3. **KHÔNG đặt vật chắn giữa đường lát đá hoặc chặn ngay trước cửa ra vào nhà** (nhớ giữ độ cao sát mặt đất `Y = 0` để đồ không bị bay lơ lửng).

---

## 4. Cách Chạy Thử Sau Khi Xếp Xong
- Mở `scenes/world/manual_team/Playtest_TeamMaster.tscn` trong Godot và bấm **`F6`** (Run Current Scene).
- Dùng `WASD` hoặc chuột phải để đi thử qua khu vực bạn vừa xếp, bước vào nhà xem mái có ẩn gọn không, chui vào bụi cỏ xem có tàng hình không, rồi nhắn kiểm tra lại!
