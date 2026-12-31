# MỤC LỤC BÁO CÁO CHÍNH THỨC 7 CHƯƠNG, DANH MỤC HÌNH ẢNH & CHECKLIST NỘP BÀI

> **Đề tài**: *Thiết kế và Xây dựng Hệ thống Trò chơi Đấu trường Trực tuyến Nhiều người chơi — **Survival Heroes 3D (Ruins of Avalon)***  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin — Học phần Lập trình Hướng đối tượng (OOP)  
> **Nhóm thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Trạng thái đối soát (`30/12/2026` — nhánh `main`, commit `c5e2223`)**: Toàn bộ 7 chương, Trang bìa, 33 hình ảnh/biểu đồ (14 UML 2.5 PNG + 12 ảnh HDSD thực tế + 2 biểu đồ Benchmark 2× DPI + 5 ảnh thực tế Map720) và toàn bộ số liệu mã nguồn/kiểm thử đã được xác minh trực tiếp trên mã nguồn thật.

---

## 1. MỤC LỤC TOÀN TẬP BÁO CÁO 7 CHƯƠNG

0. **[00 — Trang bìa báo cáo HUCE](00_Trang_Bia_BaoCao_HUCE.md)** *(bản in màu A4: [00_Trang_Bia_InMau_A4.html](00_Trang_Bia_InMau_A4.html))*
1. **[Chương 1 — Phát biểu và Mô tả Bài toán](Chuong_01_PhatBieu_BaiToan.md)**
   - `1.0` Hành trình tiến hóa 4 thế hệ thực tế của Nhóm 1 (Java 2D → 2.5D & đóng băng 4 ngày đọc 5 sách → Godot 3D Map720 → Hợp lực 5 thành viên)
   - `1.1` Đặt vấn đề và bối cảnh đề tài (*Ngoại Larman — Nội Hiện Đại*)
   - `1.2` Mô tả chi tiết bài toán nghiệp vụ (GĐ1 Aethelgard Java/Android & GĐ2 Survival Heroes 3D Map720)
   - `1.3` Danh sách yêu cầu chức năng (*Functional Requirements*)
   - `1.4` Yêu cầu phi chức năng theo chuẩn `FURPS+` định lượng
   - `1.5` Phạm vi đồ án, giới hạn hệ thống, phân công 5 thành viên & lộ trình 5 cột mốc `M1–M5`
2. **[Chương 2 — Phân tích Hướng đối tượng (OOA)](Chuong_02_PhanTich_OOA.md)**
   - `2.1` Xác định tác nhân và phân rã Ca sử dụng (*Use Case Diagram* tổng quan & phân rã Gameplay)
   - `2.2` Đặc tả Use Case chi tiết (chuẩn Craig Larman / IEEE 830)
   - `2.3` Phân tích Mô hình lớp miền bài toán (*Domain / Analysis Class Diagram* thuần không phương thức, Aggregate Roots DDD)
   - `2.4` Phân tích Luồng hoạt động (*Activity Diagrams* với Swimlanes: Xác thực & Ghép trận, Vòng lặp Chiến đấu)
   - `2.5` Phân tích Tương tác theo thời gian (*Sequence Diagrams*: Đăng nhập Talo, Ghép trận & Loading, Chiến đấu/Loot/Vòng bo) & Operation Contracts
   - `2.6` Phân tích Trạng thái hệ thống và thực thể (*State Machine Diagram*: Vòng đời trận đấu, Matchmaking 4 trạng thái & Nhân vật)
   - `2.7` Tổng kết Chương 2 và chuyển tiếp sang Thiết kế hướng đối tượng (OOD)
3. **[Chương 3 — Thiết kế Hướng đối tượng (OOD)](Chuong_03_ThietKe_OOD.md)**
   - `3.1` Kiến trúc tổng thể và Sơ đồ Gói (*UML Package Diagram*)
   - `3.2` Thiết kế Sơ đồ Lớp chi tiết — Lõi OOP Java và Nguyên lý `SOLID` + `9 GRASP`
   - `3.3` Thiết kế 9 Mẫu thiết kế trọng tâm (*GoF & Game Programming Patterns*)
   - `3.4` Thiết kế Sơ đồ Lớp chi tiết — Kiến trúc Godot `4.7.2` C# hiện hành (Hybrid MOBA×BR, Meta State, Talo, Photon)
   - `3.5` Thiết kế Cơ sở dữ liệu và Cấu trúc dữ liệu JSON (`hybrid_items.json`, `poi_manifest.json`, Talo Cloud Saves)
   - `3.6` Thiết kế Kiến trúc Thành phần (*UML Component Diagram*)
   - `3.7` Thiết kế Kiến trúc Triển khai (*UML Deployment Diagram*)
   - `3.8` Thiết kế Giao diện Người dùng (*UI/UX Design* — 7 màn hình & HUD Cánh Rồng)
   - `3.9` Tổng kết Chương 3
4. **[Chương 4 — Cài đặt Hướng đối tượng và Hướng dẫn Sử dụng Chương trình](Chuong_04_CaiDat_OOP.md)**
   - **Phần A — Mô tả Cài đặt Kỹ thuật và Lập trình Hướng đối tượng**:
     - `4.1` Cấu trúc tổ chức mã nguồn thực tế (Java + Android + Godot C#/GDScript + Talo Plugin)
     - `4.2` Thể hiện 4 trụ cột OOP trong mã nguồn thực tế (Đóng gói, Kế thừa, Đa hình, Trừu tượng hóa)
     - `4.3` Cài đặt các phân hệ trọng tâm bản Godot `4.7.2` `main` (`TaloService`, `GodotPhotonService`, `HybridMatchDirector`, `Map720RuntimeOptimizer`, `DarkAvalonAtmosphere`)
     - `4.4` Nhật ký kỹ thuật: 5 ca *"vỡ trận → giải cứu"* thực tế của Nhóm
   - **Phần B — Hướng dẫn Cài đặt Môi trường và Hướng dẫn Sử dụng Chương trình**:
     - `4.5` Yêu cầu cấu hình phần cứng và hướng dẫn cài đặt / khởi chạy
     - `4.6` Hướng dẫn sử dụng chi tiết từng màn hình (12 bước trực quan qua `01_login.png` – `12_gameplay_f8_ultralow.png`)
     - `4.7` Bảng tổng hợp phím tắt, điều khiển và xử lý sự cố (*Troubleshooting*)
     - `4.8` Tổng kết Chương 4
5. **[Chương 5 — Mô tả Kiểm thử, Thử nghiệm Ứng dụng với các Bộ Dữ liệu & Thực nghiệm Hiệu năng](Chuong_05_KiemThu_va_ThucNghiem.md)**
   - `5.1` Chiến lược & Môi trường Kiểm thử (Kim tự tháp kiểm thử 4 tầng, thông số phần cứng/phần mềm thực tế)
   - `5.2` Đặc tả **5 Bộ Dữ liệu Kiểm thử Thực tế (`DS-01` – `DS-05`)**: Xác thực/Talo Offline, 4 Hệ phái Nhân vật, Kho 74 Vật phẩm JSON, Dữ liệu Biên Chiến đấu/Giáp `K=100`/Vòng bo 5 pha/Chống rửa đồ DeathBox, 4 POI Map720 & 6 kỹ thuật `[F8]`
   - `5.3` Kết quả Kiểm thử Đơn vị Lõi OOP Java (`Tests/GameUnitTestSuite.java`: **`15/15 PASS`, `262 ms`**) & phân tích LERP/LAN
   - `5.4` Kết quả Biên dịch C# (`dotnet build` `0W/0E`, `2.49 s`), Kiểm định bản đồ (`validate_semantic_map_720.py` PASS, `test_acceptance_720.py` **`43/43 PASS`**) & Ma trận `18` kịch bản E2E (`TC-S01`–`TC-S18`)
   - `5.5` Thực nghiệm Đo Hiệu năng Đồ họa 4 POI trên `Intel(R) UHD Graphics` (`LowIntelUhd` vs `UltraLowPotato [F8]`: **`49.3 → 66.0 FPS` (`+33.9%`)**, P95 `-32.3%`, Max Spike `-51.9%`, Draw Calls `-27.5%`)
   - `5.6` Đánh giá Độ phủ Kiểm thử & Tổng kết các Lỗi nghiêm trọng đã khắc phục
6. **[Chương 6 — Kết luận, Đóng góp Nhóm, Hạn chế & Phản biện Hội đồng OOP](Chuong_06_KetLuan_va_PhanBien.md)**
   - `6.1` Tổng kết Kết quả Đạt được (đối chiếu mục tiêu đề cương vs sản phẩm thực tế)
   - `6.2` Đóng góp Chuyên môn về OOP, UML & Đối thoại học thuật *Larman 2004 ↔ Kỹ nghệ 2026*
   - `6.3` Chân dung Đóng góp của 5 Thành viên Nhóm 1
   - `6.4` Đánh giá Trung thực các Hạn chế Hiện tại (từ *Static Audit `21/12/2026`* & nhánh `main`)
   - `6.5` Hướng Phát triển Tiếp theo (Lộ trình ngắn hạn `v2.2` 1–3 tháng & dài hạn `v3.0` 6–12 tháng)
   - `6.6` Bộ 10 Câu hỏi & Phương án Trả lời Phản biện Hội đồng OOP
7. **[Chương 7 — Tài liệu Tham khảo](Chuong_07_TaiLieuThamKhao.md)**
   - `7.1` Nhóm 1: Sách giáo khoa & Kinh điển về OOP, UML & Design Patterns (`[1]`–`[8]`)
   - `7.2` Nhóm 2: Tài liệu Kỹ thuật Engine, Mạng & Dịch vụ Cloud (`[9]`–`[16]`)
   - `7.3` Nhóm 3: Kho mã nguồn & Tài liệu nội bộ của Nhóm 1 (`[17]`–`[19]`)
   - `7.4` Bảng ánh xạ Tài liệu tham khảo với các Chương báo cáo

---

## 2. BẢNG ĐỐI CHIẾU 7/7 MỤC ĐỀ CƯƠNG HỌC PHẦN OOP (HUCE)

| STT | Hạng mục bắt buộc theo Đề cương HUCE | Vị trí đáp ứng trong Báo cáo | Minh chứng trực tiếp | Trạng thái |
|:---:|:---|:---|:---|:---:|
| **1** | **Phát biểu & mô tả bài toán, yêu cầu** | [Chương 1](Chuong_01_PhatBieu_BaiToan.md) (`1.0`–`1.5`) | Bối cảnh, yêu cầu chức năng, `FURPS+`, lộ trình `M1–M5` | **Đạt 100%** |
| **2** | **Phân tích hướng đối tượng (OOA)** | [Chương 2](Chuong_02_PhanTich_OOA.md) | `9` sơ đồ UML phân tích (`uml_01`–`uml_09`), Fully Dressed Use Cases, Operation Contracts, Domain Model thuần | **Đạt 100%** |
| **3** | **Thiết kế hướng đối tượng (OOD)** | [Chương 3](Chuong_03_ThietKe_OOD.md) | `5` sơ đồ UML thiết kế (`uml_10`–`uml_14`), `9` GRASP, SOLID, `9` GoF/Game Patterns, JSON Schema, UI/UX | **Đạt 100%** |
| **4** | **Cài đặt chương trình & Hướng dẫn sử dụng** | [Chương 4](Chuong_04_CaiDat_OOP.md) | Mã nguồn thật Java + Godot C#, `12` ảnh HDSD chụp trực tiếp, `5` ca phẫu thuật kỹ thuật | **Đạt 100%** |
| **5** | **Mô tả kiểm thử, thử nghiệm với các bộ dữ liệu** | [Chương 5](Chuong_05_KiemThu_va_ThucNghiem.md) (`5.1`–`5.6`) | `5` bộ dữ liệu (`DS-01..DS-05`), `15/15` Java Unit Test, `dotnet build 0W/0E`, Python `43/43`, `18` E2E, Benchmark 4 POI & `2` biểu đồ 2× DPI | **Đạt 100%** |
| **6** | **Kết luận** | [Chương 6](Chuong_06_KetLuan_va_PhanBien.md) (`6.1`–`6.6`) | Tổng kết định lượng, đóng góp 5 thành viên, hạn chế trung thực *Static Audit*, lộ trình phát triển, `10` câu hỏi phản biện | **Đạt 100%** |
| **7** | **Tài liệu tham khảo** | [Chương 7](Chuong_07_TaiLieuThamKhao.md) (`7.1`–`7.4`) | `19` nguồn chuẩn IEEE/APA chia 3 nhóm rõ ràng kèm bảng ánh xạ từng chương | **Đạt 100%** |

---

## 3. DANH MỤC 33 HÌNH ẢNH & BIỂU ĐỒ CHÍNH THỨC

### 3.1. Bộ 14 Biểu đồ UML 2.5 Chuẩn hóa (`Docs_BaoCao/images/uml/`)

| STT | Tệp biểu đồ | Loại UML 2.5 | Chương chèn | Nội dung thể hiện |
|:---:|:---|:---|:---:|:---|
| 1 | `../images/uml/uml_01_usecase_tong_quan.png` | Use Case Diagram | Chương 2 | Ca sử dụng tổng quan hệ thống (Người chơi, Talo Cloud, Photon Cloud, AI Director) |
| 2 | `../images/uml/uml_02_usecase_phan_ra_gameplay.png` | Use Case Diagram | Chương 2 | Phân rã ca sử dụng chiến đấu Hybrid MOBA×BR, Zero-Stop, DeathBox, Vòng bo & `[F8]` |
| 3 | `../images/uml/uml_03_class_phan_tich_domain.png` | Domain Model (OOA) | Chương 2 | Mô hình miền khái niệm thuần không phương thức & quan hệ nghiệp vụ cốt lõi |
| 4 | `../images/uml/uml_04_activity_xac_thuc_va_ghep_tran.png` | Activity Diagram | Chương 2 | Luồng hoạt động Xác thực Talo/Offline → Sảnh chờ → Ghép trận 12/12 → Loading |
| 5 | `../images/uml/uml_05_activity_vong_lap_chien_dau.png` | Activity Diagram | Chương 2 | Luồng vòng lặp chiến đấu trên `Map720`: Di chuyển, Kỹ năng, Lên đồ, Rương & Vòng bo |
| 6 | `../images/uml/uml_06_sequence_dang_nhap_talo.png` | Sequence Diagram | Chương 2 | Tuần tự Đăng nhập / Đăng ký qua `LoginController` → `TaloService` → Offline Fallback |
| 7 | `../images/uml/uml_07_sequence_ghep_tran_loading.png` | Sequence Diagram | Chương 2 | Tuần tự Ghép trận 2 pha (`MatchmakingOverlay`) & Nạp bất đồng bộ (`LoadingScreenController`) |
| 8 | `../images/uml/uml_08_sequence_chien_dau_loot_vongbo.png` | Sequence Diagram | Chương 2 | Tuần tự Tấn công, Giảm trừ giáp, Rơi `DeathBox` chống rửa đồ & Vòng bo 5 pha |
| 9 | `../images/uml/uml_09_state_vong_doi_tran_dau_va_nhan_vat.png` | State Machine Diagram | Chương 2 | Máy trạng thái `IPlayerState`, `HeroStateMachine` & `MatchmakingOverlay` 4 trạng thái |
| 10 | `../images/uml/uml_10_class_thiet_ke_java_patterns.png` | Design Class Diagram | Chương 3 | Sơ đồ lớp thiết kế GĐ1 Java: `Core`, `Combat`, `ISkillAction`, `LPC` Flyweight/Builder/Composite |
| 11 | `../images/uml/uml_11_class_thiet_ke_godot_hybrid_meta.png` | Design Class Diagram | Chương 3 | Sơ đồ lớp thiết kế GĐ2 Godot C#: Meta Singletons, `TaloService`, `HybridInventory` & `HybridMatchDirector` |
| 12 | `../images/uml/uml_12_component_kien_truc_he_thong.png` | Component Diagram | Chương 3 | Kiến trúc thành phần liên kết UI, Meta State, Hybrid Gameplay, World Optimizer, Photon & Talo |
| 13 | `../images/uml/uml_13_deployment_trien_khai.png` | Deployment Diagram | Chương 3 | Sơ đồ triển khai vật lý: Client PC/Android, LAN/MQTT Relay (GĐ1), Photon Cloud & Talo Cloud (GĐ2) |
| 14 | `../images/uml/uml_14_package_cau_truc_du_an.png` | Package Diagram | Chương 3 | Cấu trúc gói và không gian tên giữa `Src_Game/` (Java) và `SurvivalHeroes_Godot/` (C#/GDScript) |

### 3.2. Bộ 12 Ảnh Chụp Màn hình Thực tế Hướng dẫn Sử dụng (`Docs_BaoCao/images/hdsd/`)

| STT | Tệp ảnh chụp thật | Màn hình / Tính năng minh họa | Chương chèn |
|:---:|:---|:---|:---:|
| 15 | `../images/hdsd/01_login.png` | Màn hình Đăng nhập / Đăng ký (`Login.tscn`, `LoginController`) | Chương 4 |
| 16 | `../images/hdsd/02_lobby.png` | Sảnh chờ Trung tâm (`Lobby.tscn`, Solo/Duo/Squad, TopBar tiền tệ) | Chương 4 |
| 17 | `../images/hdsd/03_hero_select.png` | Chọn Tướng 4 hệ phái, Radar 5 trục & Mô hình 3D xoay (`HeroSelect.tscn`) | Chương 4 |
| 18 | `../images/hdsd/04_aether_circuit.png` | Mạch Aether 12 ô + 1 Lõi, ghép ngọc 2→1 (`AetherCircuit.tscn`) | Chương 4 |
| 19 | `../images/hdsd/05_shop_market.png` | Cửa hàng, Chợ Đấu giá P2P, Rương Huyền Bí & Đổi Token (`ShopMarket.tscn`) | Chương 4 |
| 20 | `../images/hdsd/06_inventory_meta.png` | Kho đồ Meta & Đai vật phẩm 3 ô `[F]/[G]/[C]` (`Inventory.tscn`) | Chương 4 |
| 21 | `../images/hdsd/07_matchmaking_searching.png` | Ghép trận Pha 1 — Thanh tìm trận không chặn thao tác (`MatchmakingOverlay`) | Chương 4 |
| 22 | `../images/hdsd/08_matchmaking_found.png` | Ghép trận Pha 2 — Bảng sẵn sàng `12/12` đếm ngược `10 s` | Chương 4 |
| 23 | `../images/hdsd/09_loading_screen.png` | Màn hình Tải trận bất đồng bộ kèm mẹo sinh tồn (`LoadingScreen.tscn`) | Chương 4 |
| 24 | `../images/hdsd/10_gameplay_map720_hud.png` | Đấu trường `PlaytestMap720.tscn` chế độ `LowIntelUhd` + HUD Cánh Rồng & Zero-Stop `[F1..F4]` | Chương 4 & 5 |
| 25 | `../images/hdsd/11_gameplay_tactical_map.png` | Bản đồ chiến thuật toàn cảnh `[M]` hiển thị 22 địa danh & vòng bo (`TacticalMapOverlay`) | Chương 4 |
| 26 | `../images/hdsd/12_gameplay_f8_ultralow.png` | Chế độ đồ họa Siêu Nhẹ `UltraLowPotato [F8]` (Tắt bóng động + BlobShadow + 3D 78%, HUD nét 100%) | Chương 4 & 5 |

### 3.3. Bộ 2 Biểu đồ Thực nghiệm Hiệu năng 2× DPI (`Docs_BaoCao/images/charts/`)

| STT | Tệp biểu đồ | Nội dung định lượng | Chương chèn |
|:---:|:---|:---|:---:|
| 27 | `../images/charts/chart_01_fps_4poi_comparison.png` | So sánh **Avg FPS** (`49.3 → 66.0`, `+33.9%`) và **Frame Time P95** (`30.11 → 20.39 ms`, `-32.3%`) tại 4 POI trên Intel UHD | Chương 5 |
| 28 | `../images/charts/chart_02_drawcalls_primitives_reduction.png` | Mức cắt giảm **Draw Calls** (`-27.5%`) & **Primitives** (`-22.7%`) cùng tóm tắt 6 kỹ thuật tối ưu `[F8]` | Chương 5 |

### 3.4. Bộ 5 Ảnh Thực tế Kiểm chứng Nội thất & Bản đồ 3D (`Docs_BaoCao/images/`)

| STT | Tệp ảnh thực tế | Nội dung kiểm chứng | Chương chèn |
|:---:|:---|:---|:---:|
| 29 | `../images/Hinh_08_Before_Loi_AnMai_HopNau.jpg` | Trước sửa lỗi (Ca 3): Khối hộp mái nâu che nội thất công trình `.glb` | Chương 4 |
| 30 | `../images/Hinh_09_After_AnMai_GLB_NoiThat.png` | Sau sửa lỗi (Ca 3): Tự động ẩn mái tách bộ phận lộ sàn gỗ, thảm, rương sắt & `MaleRoverMage` | Chương 4 |
| 31 | `../images/Hinh_10_Map720_QuangTruong_DoThi.png` | Kiểm chứng Quảng Trường Đô Thị (`urban_compound`) trên `Map720` | Chương 5 |
| 32 | `../images/Hinh_11_Map720_TangKimTran_TangHinh.png` | Kiểm chứng Tàng Kim Trấn (`ruin_rim`) & hiệu ứng tàng hình `ALPHA_HASH` trong bụi cỏ | Chương 5 |
| 33 | `../images/Hinh_12_Map720_BoLac_LeuTachBoPhan.png` | Kiểm chứng Bộ Lạc Man Tộc — Lều tròn tách bộ phận tự mở cửa bản lề | Chương 5 |

*(Ghi chú: Ngoài 33 hình trong nội dung báo cáo, thư mục `Docs_BaoCao/images/` còn lưu ảnh bìa nghệ thuật `Bia_BaoCao_OOP_Architecture.jpg` và bản đồ 2D gốc tham chiếu `BanDo_SurvivalHeroes_22_DiaDanh.png`.)*

---

## 4. SỐ LIỆU CHUẨN DUY NHẤT ĐỂ DẪN KHI THUYẾT TRÌNH & BẢO VỆ

| Chỉ số hệ thống | Giá trị đã xác minh trực tiếp trên nhánh `main` (`c5e2223`, `30/12/2026`) |
|:---|:---|
| **Tổng mã nguồn Java (GĐ1 + Android + Tests)** | **56 tệp `.java` — `10,210` dòng** (`Src_Game/`: `49` tệp `7,103L`; `Android_Game/`: `6` tệp `2,878L`; `Tests/`: `1` tệp `229L`) |
| **Tổng mã nguồn Godot (GĐ2 — không tính 15 tệp SDK Photon)** | **89 tệp — `32,836` dòng** (`80` `.cs` = `25,589L` + `9` `.gd` = `7,247L`: `core` `3,527L`, `gameplay` `10,671L`, `ui` `9,324L`, `map_builder` `5,294L`, `PhotonBridge` `1,758L`, `playtest` `1,059L`, `services` `966L`, `legacy` `237L`) |
| **Plugin dịch vụ đám mây Talo (`addons/talo/` v1.3.0)** | **55 tệp `.gd` — `5,757` dòng** |
| **Cấu trúc Scene & Dữ liệu trò chơi GĐ2** | **`18` scene `.tscn`** (`8` UI/Meta + `10` World/Arena/Tools), **`74` vật phẩm** (`assets/data/hybrid_items.json`), **`30` ngọc Aether + `3` Lõi**, **`4` hệ phái nhân vật** |
| **Bản đồ 3D `Map720`** | **`720 × 720 m`**, **6 vùng địa lý**, **22 địa danh Việt**, **106 công trình tách bộ phận**, **1,542 colliders Jolt**, **1,926 cây**, **12,453 đá**, **160 bụi cỏ ẩn thân** |
| **Kiểm thử Đơn vị Java (`Tests/GameUnitTestSuite.java`)** | **`11` phương thức / `15/15` assertions PASS (`100.0%`)**, thời gian chạy **`262 ms`** (`JDK 26.0.2.1`) |
| **Biên dịch C# `.NET 8` (`SurvivalHeroesFresh.csproj`)** | **`dotnet build` PASS — `0 Warning(s)`, `0 Error(s)`**, thời gian MSBuild **`2.49 s`** |
| **Kiểm định dữ liệu bản đồ & Chấp nhận Python** | `validate_semantic_map_720.py` **PASS** (`walkable 64.41%`, `road 3.09%`) · `test_acceptance_720.py` **`43/43 PASS`** |
| **Benchmark thực chiến 4 POI trên `Intel(R) UHD Graphics` (`GL3`)** | **`LowIntelUhd`**: `49.3 FPS`, P95 `30.11 ms`, Max `78.00 ms`, `467.9` Draw Calls, `374,536` Primitives<br/>**`UltraLowPotato [F8]`**: **`66.0 FPS` (`+33.9%`)**, P95 **`20.39 ms` (`-32.3%`)**, Max **`37.52 ms` (`-51.9%`)**, **`339.0` Draw Calls (`-27.5%`)**, **`289,558` Primitives (`-22.7%`)** |

---

## 5. CHECKLIST 5 PHÚT TRƯỚC KHI XUẤT WORD / PDF NỘP BÀI

- [ ] Điền **Họ tên Giảng viên hướng dẫn**, **Lớp sinh hoạt**, **Khóa** trong [00_Trang_Bia_BaoCao_HUCE.md](00_Trang_Bia_BaoCao_HUCE.md) và [00_Trang_Bia_InMau_A4.html](00_Trang_Bia_InMau_A4.html).
- [ ] Điền đủ **MSSV** của 5 thành viên Nhóm 1 (Trung Kiên, Duy Nam, Nguyễn Đức Huy, Đức Anh, Huy Hoàng) trên Trang bìa.
- [ ] Ký xác nhận tỷ lệ đóng góp (`100%`) tại Mục 6 trong [01_NhatKy_TienDo_Va_SuaLoi.md](../1_QuanLy_Nhom_Va_NhatKy/01_NhatKy_TienDo_Va_SuaLoi.md).
- [ ] Kiểm tra hiển thị toàn bộ **33 hình ảnh & biểu đồ** (`images/uml/`, `images/hdsd/`, `images/charts/`, `images/Hinh_08..12`) khi kết xuất sang định dạng `.docx` / `.pdf`.
- [ ] Chạy kiểm tra nhanh `git status` và kiểm chứng lại lệnh demo `java tests.GameUnitTestSuite` + mở `SurvivalHeroes_Godot` (`Login.tscn` → `Lobby.tscn` → `PlaytestMap720.tscn` + nhấn `[F8]`) trước giờ bảo vệ.
