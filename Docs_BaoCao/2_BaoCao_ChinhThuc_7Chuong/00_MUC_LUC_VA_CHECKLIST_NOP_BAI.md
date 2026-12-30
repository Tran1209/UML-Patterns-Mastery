# MỤC LỤC BÁO CÁO CHÍNH THỨC 7 CHƯƠNG & CHECKLIST TRƯỚC KHI NỘP

> **Trạng thái hoàn thiện:** Toàn bộ 7 chương + Trang bìa + Nhật ký tiến độ đã được rà soát chéo trực tiếp với mã nguồn thực tế (`Src_Game/`, `Android_Game/`, `Tests/`, `SurvivalHeroes_Godot/`), sửa hết liên kết cũ `E:/`, sửa lỗi Mermaid trống, thống nhất số liệu kiểm thử thật (`15/15` Java + `10/10` Godot/Python) và bổ sung đầy đủ Giai đoạn 2 (`Map720` C# `.NET 8` + `Photon Cloud`).

---

## 1. MỤC LỤC TOÀN TẬP

1. **[00 — Trang bìa báo cáo HUCE](00_Trang_Bia_BaoCao_HUCE.md)** *(bản HTML in màu A4: [00_Trang_Bia_InMau_A4.html](00_Trang_Bia_InMau_A4.html))*
2. **[Chương 1 — Phát biểu bài toán & Đặc tả FURPS+](Chuong_01_PhatBieu_BaiToan.md)**
   - Bối cảnh, chiến lược *Ngoại Larman — Nội Hiện Đại*, tầm nhìn sản phẩm, kịch bản trò chơi Giai đoạn 1 & 2, bảng FURPS+, kế hoạch lặp thực tế (10/2026 – 12/2026).
3. **[Chương 2 — Phân tích hướng đối tượng (OOA)](Chuong_02_PhanTich_OOA.md)**
   - Use Case Diagram, Fully Dressed Use Cases (`UC-01..UC-08`), SSD, Operation Contracts, Domain Model thuần (không method), từ điển khái niệm, đối chiếu *NextGen POS*, và Aggregate Roots (DDD).
4. **[Chương 3 — Thiết kế hướng đối tượng (OOD)](Chuong_03_ThietKe_OOD.md)**
   - 9 nguyên lý GRASP, các mẫu GoF & Game Patterns, DCD chi tiết (Java + C# Godot), biểu đồ Thành phần & Triển khai (Hybrid LAN/MQTT + Photon Cloud), ánh xạ kiến trúc 2.5D/3D (`PlanarConstraintXZ`, `InteriorTrigger`).
5. **[Chương 4 — Cài đặt OOP & Netcode thực tế](Chuong_04_CaiDat_OOP.md)**
   - Toàn bộ 7 package Java (`49` file, `7,103` dòng) + `Android_Game` (`6` file, `2,878` dòng), mã nguồn thực tế `Vector2D`, `LivingEntity`, `GameEngineLoop`, `CombatEngine` (`ISkillAction`), `SpatialGridAoI`, `DedicatedGameServer` (ghi trung thực chu kỳ `33 ms`), `SnapshotInterpolator`, `MiniMqttClient`, `JsonFileMatchRepository`, và **Giai đoạn 2 `SurvivalHeroes_Godot` (C# `.NET 8` + Jolt + Photon + Intel UHD)**.
6. **[Chương 5 — Kiểm thử phần mềm & Thực nghiệm hiệu năng](Chuong_05_KiemThu_va_ThucNghiem.md)**
   - Kết quả chạy thật `Tests/GameUnitTestSuite.java` (**`15/15 PASS`, `168 ms`**), thực nghiệm LERP, đo tải LAN phòng máy, toàn bộ **`10/10` bộ kiểm thử tự động Giai đoạn 2**, và biểu đồ tối ưu **`Intel(R) UHD Graphics`: `31.0 → 79.7 FPS` (`p95 = 19.95 ms`)**.
7. **[Chương 6 — Kết luận, Phản biện học thuật & Câu hỏi vấn đáp](Chuong_06_KetLuan_va_PhanBien.md)**
   - Tổng kết 2 giai đoạn, 5 luận điểm đối thoại *Larman 2004 ↔ Kỹ nghệ 2026*, **ngân hàng 10 câu hỏi phản biện sát thực tế**, bài học 5 thành viên, và **nhận định trung thực hạn chế từ Static Audit `21/12/2026`** (Authority WAN, Thread-safety Photon ACK, thiếu Mixamo animation/SFX, AI A* pathfinding, dung lượng `assets/models/`).
8. **[Chương 7 — Tài liệu tham khảo](Chuong_07_TaiLieuThamKhao.md)**
   - Bộ ngũ giáo trình nền tảng + GoF + UML 2.5.1 + Java SE + Godot 4.7.2 + .NET 8 + Jolt Physics + Photon Realtime + glTF 2.0 (chuẩn IEEE/APA).

---

## 2. CHECKLIST 5 PHÚT TRƯỚC KHI XUẤT WORD / PDF NỘP THẦY

- [ ] Điền **Họ tên Giảng viên hướng dẫn**, **Lớp sinh hoạt**, **Khóa** trong [00_Trang_Bia_BaoCao_HUCE.md](00_Trang_Bia_BaoCao_HUCE.md) và [00_Trang_Bia_InMau_A4.html](00_Trang_Bia_InMau_A4.html).
- [ ] Điền **MSSV** của đủ 5 thành viên (Trung Kiên, Duy Nam, Nguyễn Đức Huy, Đức Anh, Huy Hoàng).
- [ ] Ký xác nhận tỷ lệ đóng góp trong [01_NhatKy_TienDo_Va_SuaLoi.md](../1_QuanLy_Nhom_Va_NhatKy/01_NhatKy_TienDo_Va_SuaLoi.md) (Mục 6).
- [ ] Chụp/chèn thêm ảnh thực tế từ game mới `BattleRoyaleMap720.tscn` (nếu in kèm bản Word Giai đoạn 2) — ảnh cũ đã có sẵn tại `Docs_BaoCao/images/`.
- [ ] *(Tùy chọn)* Khi cần nộp bản cuối có `git push`, kiểm tra lại `git status` trên `UML-Patterns-Mastery` để đồng bộ cả code `SurvivalHeroes_Godot/` lẫn `Docs_BaoCao/`.

---

## 3. SỐ LIỆU CHUẨN DUY NHẤT ĐỂ DẪN KHI THUYẾT TRÌNH

| Chỉ số | Giá trị đã xác minh trực tiếp |
|:---|:---|
| Mã nguồn Java (`Src_Game/`) | **49 file `.java`**, **7,103 dòng** (7 package + `Main.java`) |
| Mã nguồn Android (`Android_Game/`) | **6 file `.java`**, **2,878 dòng** |
| Bộ kiểm thử Java (`Tests/GameUnitTestSuite.java`) | **11 hàm test / 15 assertion** — **`15/15 PASS` (`168 ms`)** |
| Mã nguồn Godot C# + GDScript cốt lõi (`SurvivalHeroes_Godot/`) | **15,357 dòng** (`core` 614 + `gameplay` 12,910 + `PhotonBridge` 1,833) |
| Bản đồ 3D `Map720` | **`720×720m`**, **6 vùng**, **22 địa danh Việt**, **106 nhà tách bộ phận**, **1,926 cây**, **12,453 đá**, **160 bụi cỏ ẩn thân** |
| Hiệu năng thực tế trên `Intel(R) UHD Graphics` (`GL3`) | **`79.7 FPS` TB** (`31.0 → 79.7`, tăng **2.57×**), `p50 = 12.18 ms`, `p95 = 19.95 ms`, `max = 61.12 ms`, `pool = 131→131` |
| Kiểm thử tự động `SurvivalHeroes_Godot` | **`10/10` suite PASS** (`dotnet build` 0W/0E, Python `43/43`, Godot `57/57`, Integration `15/15`, Battle Royale `23/23`, Photon `11/11`, Perf `11/11`, Playtest PASS) |
