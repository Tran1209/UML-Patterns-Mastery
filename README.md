# ⚔️ Survival Heroes 3D — Ruins of Avalon

> **Đồ Án Học Phần: Phương Pháp Lập Trình Hướng Đối Tượng (467714) — Đại học Xây dựng Hà Nội (HUCE 2026)**  
> **Đề tài:** Thiết kế và cài đặt hệ thống trò chơi hành động sinh tồn **MOBA × Battle Royale 3D** (*Ruins of Avalon*) trên **Godot 4.7.2 (.NET 8 / C# + Jolt Physics)** kết hợp bản nguyên mẫu đa nền tảng (**Java Swing PC & Android**), áp dụng chuẩn **4 trụ cột OOP**, **SOLID**, **GRASP**, **GoF Design Patterns** và tối ưu hiệu năng thực tế trên GPU tích hợp **Intel UHD Graphics**.

---

## 👥 Thành Viên Nhóm 1

| STT | Họ và Tên | GitHub | Vai Trò & Phân Hệ Phụ Trách |
| :-: | :--- | :--- | :--- |
| 1 | **Trung Kiên** *(Nhóm trưởng)* | [`KienEsto`](https://github.com/KienEsto) | Kiến trúc UI/UX (Login, Sảnh, Chọn Tướng, Mạch Aether, Cửa Hàng, Túi Đồ), Hệ thống Hybrid MOBA×BR (`HybridMatchDirector`, `HybridInventory`, `ArenaHud`) |
| 2 | **Duy Nam** | [`Tran1209`](https://github.com/Tran1209) | Kiến trúc Bản đồ 3D 720×720m (`MapBuilder720`, 22 Địa danh, 106 công trình tách mái), Đồ họa **Dark Avalon** (`DarkAvalonAtmosphere`, `terrain_720.gdshader`) & Tối ưu hiệu năng runtime (`Map720RuntimeOptimizer`) |
| 3 | **Nguyễn Đức Huy** | [`duchuy462007`](https://github.com/duchuy462007) | Hệ thống Sảnh chờ, Đồng bộ Mạng (Photon Cloud / Hybrid LAN–4G) & Vòng Bo Sinh Tồn (`SafeZone`) |
| 4 | **Đức Anh** | [`Alonee-code`](https://github.com/Alonee-code) | Đồ họa 2.5D/3D, Tạo hình Nhân vật, Bố cục khu vực & Sắp đặt mô hình trên bản đồ |
| 5 | **Huy Hoàng** | [`KienFake`](https://github.com/KienFake) | Hệ thống Quái Rừng / AI Bot, Dữ liệu chiến đấu & Kiểm thử tự động (Unit Tests) |

---

## 🚀 Chạy Nhanh Game (1 Chạm — Windows)

> Yêu cầu: **Godot 4.7.2 Mono (.NET 8)** (hoặc mở trực tiếp thư mục `SurvivalHeroes_Godot/` bằng Godot Editor và nhấn **`F5`**).

- **Vào thẳng chiến trường Map 720m (Dark Avalon):** [`SurvivalHeroes_Godot/CHAY_VAO_THANG_MAP720.bat`](SurvivalHeroes_Godot/CHAY_VAO_THANG_MAP720.bat)
- **Chạy đầy đủ luồng Đăng nhập → Sảnh → Ghép trận → Tải map:** [`SurvivalHeroes_Godot/launchers/Chay_Game_Full.bat`](SurvivalHeroes_Godot/launchers/Chay_Game_Full.bat)
- **Chạy bản nguyên mẫu Java PC / Unit Tests / Build Android:** [`QuanLy_DuAn.bat`](QuanLy_DuAn.bat)

### Phím tắt trong trận Map 720m
| Phím | Chức năng |
| :-: | :--- |
| **Chuột phải / `WASD`** | Di chuyển nhân vật theo góc nhìn MOBA |
| **Chuột trái / `Q` `W` `R` / `Space`** | Đánh thường, 3 Kỹ năng theo hệ tướng & Lướt (Dash) |
| **`F8`** | Chuyển nhanh 3 mức đồ họa runtime (**Dark Avalon Chuẩn** → **Cao có Glow** → **Siêu nhẹ máy yếu**) |
| **`M` / `Tab` / `I` / `ESC`** | Bản đồ lớn / Bảng điểm / Túi đồ / Cài đặt |

---

## 📊 Hiệu Năng Đo Thực Tế (Intel UHD Graphics — GL Compatibility)

Áp dụng chia lưới không gian 10×10 (`72×72m/chunk`) không làm biến đổi scene gốc `Map720.tscn`, gộp đèn đuốc theo pool (`OmniLight3D`), viền sương vực rỗng không overdraw, và tự động điều chỉnh `Viewport` trên màn hình `1080p`:

| Độ phân giải & Mức đồ họa | Trung bình (Avg) | Trung vị (p50) | Ghi chú |
| :--- | :---: | :---: | :--- |
| **`1280×720` — Dark Avalon Chuẩn (Mặc định)** | **57.9 FPS** (`17.3 ms`) | **65.5 FPS** | Đầy đủ ánh trăng, bóng đổ, đèn đuốc ấm, cỏ 3D, full HUD + 11 Bot |
| **`1920×1080` (Phóng to) — Dark Avalon Chuẩn** | **50.2 FPS** (`19.9 ms`) | **55.8 FPS** | Tự động scale nội bộ `720p`, UI 2D giữ nguyên sắc nét |
| **`1920×1080` (Phóng to) — Siêu Nhẹ (`F8`)** | **50.7 FPS** (`19.7 ms`) | **54.5 FPS** | Tắt bóng động + BlobShadow, giảm tam giác còn `~151k` |

---

## 🏛️ Kiến Trúc OOP & Các Mẫu Thiết Kế Tiêu Biểu

| Trụ cột / Mẫu thiết kế | Cài đặt thực tế trong mã nguồn |
| :--- | :--- |
| **Inheritance & Template Method** | [`BaseUiScreenController.cs`](SurvivalHeroes_Godot/scripts/ui/BaseUiScreenController.cs) làm lớp cha trừu tượng cho [`LoginController.cs`](SurvivalHeroes_Godot/scripts/ui/LoginController.cs), [`LobbyController.cs`](SurvivalHeroes_Godot/scripts/ui/LobbyController.cs), [`HeroSelectController.cs`](SurvivalHeroes_Godot/scripts/ui/HeroSelectController.cs) (dùng chung Tween nút bấm, Toast, SettingsOverlay, vòng đời `_ExitTree`). |
| **Encapsulation & Domain Model** | [`HybridInventory.cs`](SurvivalHeroes_Godot/scripts/core/Hybrid/HybridInventory.cs) và [`HybridCombatant3D.cs`](SurvivalHeroes_Godot/scripts/gameplay/Hybrid/HybridCombatant3D.cs) bảo vệ trạng thái `Gold`, `CurrentHp`, `Shield`, `IsDead` qua `private set` và tính toán lại chỉ số tập trung trong `RecalculateStats()`. |
| **Interface & Polymorphism** | [`IHybridCombatTarget`](SurvivalHeroes_Godot/scripts/gameplay/Hybrid/HybridCombatant3D.cs) thống nhất giao diện chiến đấu giữa Người chơi (`HybridMatchDirector`), Bot AI và Quái rừng (`HybridCombatant3D`); bản Java dùng [`ISkillAction.java`](Src_Game/Combat/ISkillAction.java) & [`IDamageStrategy.java`](Src_Game/Combat/IDamageStrategy.java). |
| **Composition & Single Responsibility** | [`ArenaHudHost.cs`](SurvivalHeroes_Godot/scripts/ui/ArenaHudHost.cs) kết cấu độc lập `ArenaHud`, `HybridMatchDirector`, `SettingsOverlay` và [`Map720RuntimeOptimizer.cs`](SurvivalHeroes_Godot/scripts/gameplay/World/Map720RuntimeOptimizer.cs) (lớp này lại kết cấu [`DarkAvalonAtmosphere.cs`](SurvivalHeroes_Godot/scripts/gameplay/World/DarkAvalonAtmosphere.cs)). |
| **Observer / Event-Driven** | Đồng bộ sự kiện sát thương, hạ gục, thay đổi vàng/trang bị qua C# `event Action` (`GoldChanged`, `EquipmentChanged`, `KillFeedPushed`, `MatchEnded`) và [`HudObserver.java`](Src_Game/UI/HudObserver.java). |
| **Object Pooling & Spatial Chunking** | Pool đèn đuốc (`TorchPoolSize`) trong `DarkAvalonAtmosphere.cs` & chia cụm MultiMesh 10×10 trong `Map720RuntimeOptimizer.cs` giúp giữ mức GPU ổn định cho toàn bản đồ 720m. |

---

## 📚 Báo Cáo Chính Thức Đồ Án (7 Chương + Biểu Đồ UML)

Toàn bộ tài liệu phục vụ bảo vệ đồ án nằm tại [`Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/):

- [`00_MUC_LUC_VA_CHECKLIST_NOP_BAI.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/00_MUC_LUC_VA_CHECKLIST_NOP_BAI.md) — Mục lục & danh mục kiểm tra nộp bài
- [`Chuong_01_PhatBieu_BaiToan.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_01_PhatBieu_BaiToan.md) — Phát biểu bài toán & phạm vi hệ thống
- [`Chuong_02_PhanTich_OOA.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_02_PhanTich_OOA.md) — Phân tích hướng đối tượng (Use Case & miền nghiệp vụ)
- [`Chuong_03_ThietKe_OOD.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_03_ThietKe_OOD.md) — Thiết kế hướng đối tượng (Biểu đồ lớp UML, Tuần tự, Trạng thái & Design Patterns)
- [`Chuong_04_CaiDat_OOP.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_04_CaiDat_OOP.md) — Cài đặt mã nguồn OOP & kiến trúc thực tế
- [`Chuong_05_KiemThu_va_ThucNghiem.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_05_KiemThu_va_ThucNghiem.md) — Kiểm thử chức năng & đo hiệu năng thực nghiệm
- [`Chuong_06_KetLuan_va_PhanBien.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_06_KetLuan_va_PhanBien.md) — Kết luận, đánh giá & hướng phát triển
- [`Chuong_07_TaiLieuThamKhao.md`](Docs_BaoCao/2_BaoCao_ChinhThuc_7Chuong/Chuong_07_TaiLieuThamKhao.md) — Tài liệu tham khảo

---

## 📂 Cấu Trúc Kho Mã Nguồn

```text
UML-Patterns-Mastery/
├── SurvivalHeroes_Godot/          # [Sản phẩm chính] Game 3D MOBA×BR trên Godot 4.7.2 (.NET 8 C# + Jolt Physics)
│   ├── CHAY_VAO_THANG_MAP720.bat  # Nút chạy nhanh vào thẳng chiến trường Map 720m Dark Avalon
│   ├── launchers/                 # Bộ script khởi chạy đầy đủ (Chay_Game_Full.bat, Mo_Godot_Editor.bat)
│   ├── assets/                    # Mô hình 3D tách mái, PBR Dark Avalon, UI khung vàng 9-slice, mask bản đồ 720m
│   ├── scenes/                    # Login, Lobby, HeroSelect, LoadingScreen, Map720, PlaytestMap720
│   ├── scripts/                   # Mã nguồn C# & GDScript (core, gameplay/Hybrid, gameplay/World, ui, services)
│   └── shaders/                   # Shader địa hình PBR triplanar & ẩn mái công trình
├── Docs_BaoCao/                   # Báo cáo chính thức 7 chương, sơ đồ UML, biểu đồ & ảnh minh họa
├── Src_Game/                      # Bản nguyên mẫu Java thuần (Core, Combat, Render, Network, Server, UI)
├── Android_Game/                  # Bản nguyên mẫu Android SurfaceView + Multi-Touch
├── Tests/                         # Bộ kiểm thử tự động kiểm chứng OOP & Design Patterns
└── QuanLy_DuAn.bat                # Menu điều khiển nhanh cho bản nguyên mẫu Java / Android
```
