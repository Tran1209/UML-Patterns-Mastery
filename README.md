# 🎯 NHIỆM VỤ TUẦN NÀY — XẾP MAP 3D 720M THỦ CÔNG (TEAM 3 NGƯỜI)

> **Thư mục dự án Godot 4.7.2 mới nhất:** [`SurvivalHeroes_Godot/`](SurvivalHeroes_Godot/)  
> **Khu vực làm việc tách riêng (KHÔNG đụng vào `Map720.tscn` chính):** [`SurvivalHeroes_Godot/scenes/world/manual_team/`](SurvivalHeroes_Godot/scenes/world/manual_team/)  
> **Tờ hướng dẫn chi tiết cho nhóm:** 👉 [`SurvivalHeroes_Godot/scenes/world/manual_team/HUONG_DAN_3_NGUOI.md`](SurvivalHeroes_Godot/scenes/world/manual_team/HUONG_DAN_3_NGUOI.md)

### 📋 Phân Công Chi Tiết Từng Thành Viên

| Thành viên | File phụ trách *(CHỈ MỞ & SỬA ĐÚNG FILE NÀY)* | Khu vực phụ trách trên Map 720m | Nhiệm vụ chính |
| :-: | :--- | :--- | :--- |
| **Người 1** | [`Nguoi1_TrungTam_NhaGiam.tscn`](SurvivalHeroes_Godot/scenes/world/manual_team/Nguoi1_TrungTam_NhaGiam.tscn) | **Đô Thị Chính & Tây Bắc** *(Vùng 0 & 2: Quảng Trường Trung Tâm, Khu Chợ, Khu Nhà Ở, Khu Xưởng, Nhà Giam, Nơi Lưu Đày, Vườn Hoa)* | Căn thẳng hàng `44` nhà đô thị theo đường lát đá, sắp gọn `85` rương/thùng/rào chắn ở sân & trong nhà, đặt `36` bụi cỏ hợp lý, giữ lòng đường chính thông thoáng. |
| **Người 2** | [`Nguoi2_BoLac_HamMo.tscn`](SurvivalHeroes_Godot/scenes/world/manual_team/Nguoi2_BoLac_HamMo.tscn) | **Đông Bắc & Đông Nam** *(Vùng 1 & 5: Bộ Lạc Man Tộc, Di Tích Thất Lạc, Di Tích Tiên Tổ, Vực Sâu, Địa Lao, Trạm Gác, Mê Cung Hài Cốt, Phế Thôn, Nghĩa Địa, Thần Điện Hắc Ám)* | Sắp `32` nhà/lều bộ lạc & tàn tích tự nhiên, bố trí `68` rương/thùng/rào chắn và rải nhiều `68` bụi cỏ núp tàng hình ở các góc cua & quanh nhà tàn tích. |
| **Người 3** | [`Nguoi3_GiaoDuong_TangKim.tscn`](SurvivalHeroes_Godot/scenes/world/manual_team/Nguoi3_GiaoDuong_TangKim.tscn) | **Tây & Tây Nam** *(Vùng 3 & 4: Giáo Đường Huyết Sắc, Tàng Kim Trấn, Mỏ Kho Báu, Đường Ray)* | Căn `30` công trình (giữ mặt tiền Giáo Đường uy nghiêm thoáng rộng), sắp `56` rương/thùng/rào chắn và `56` bụi cỏ phục kích quanh Tàng Kim Trấn & khu Mỏ. |

### ⚡ Quy Trình Làm Việc 4 Bước (Không Bao Giờ Conflict)
1. **Pull code mới nhất** về máy, mở Godot 4.7.2 bằng `SurvivalHeroes_Godot/launchers/Mo_Godot_Editor.bat` *(lần đầu đợi ~1 phút cho Godot tự import)*.
2. Mở **đúng 1 file `NguoiX_...tscn` của mình** trong `SurvivalHeroes_Godot/scenes/world/manual_team/` *(bên dưới đã có sẵn tấm bản đồ 2D mờ `_NenThamKhao_KhongXoa` để canh đường — không xóa node này, khi chạy game nó tự ẩn)*.
3. Kéo di chuyển (`W`), xoay (`E`), nhân đôi (`Ctrl+D`) hoặc xóa (`Delete`) từng nhà, rương, thùng, bụi cỏ tùy ý. *(Muốn thêm nhà mới thì kéo từ `assets/models/buildings/wrappers/*.tscn` để giữ nguyên cửa mở & tự ẩn mái)*.
4. Mở [`Playtest_TeamMaster.tscn`](SurvivalHeroes_Godot/scenes/world/manual_team/Playtest_TeamMaster.tscn) bấm **`F6`** để chạy nhân vật `MaleRoverMage` đi thử trực tiếp → ưng ý thì **`Ctrl+S`**, **Pull** trước rồi **Commit & Push** duy nhất file của mình.

> **Quy tắc 3 KHÔNG:** (1) KHÔNG sửa file của 2 người kia và KHÔNG sửa `TerrainBase_KhongSua.tscn` / `Map720.tscn` · (2) KHÔNG xóa `_NenThamKhao_KhongXoa` · (3) KHÔNG đặt đồ chắn giữa đường lát đá hoặc chặn ngay trước cửa nhà (giữ độ cao sát đất `Y = 0`).

---

# 🎮 2D Action RPG Arena — Đồ Án Lập Trình Hướng Đối Tượng (HUCE 2026)

> **Đề tài Bài Tập Lớn OOP**: Thiết kế và cài đặt hệ thống trò chơi hành động nhập vai đa nền tảng (**PC Java Swing & Android Mobile**) hỗ trợ đấu mạng thời gian thực (**Hybrid LAN + Cloud Internet 4G Relay**) áp dụng nguyên lý **SOLID**, **GRASP**, và **GoF Design Patterns**.

---

## 👥 Thành Viên Nhóm 1

| STT | Họ và Tên | GitHub | Vai Trò & Phân hệ Phụ Trách |
| :-: | :--- | :--- | :--- |
| 1 | **Trung Kiên** *(Nhóm trưởng)* | [`KienEsto`](https://github.com/KienEsto) | **Team Leader**, Hạng mục 7 (Tối ưu Phím `WASD + Q/E/R` & Chuột) + Hạng mục 9 (Team Đối Địch & AI Bot) |
| 2 | **Duy Nam** | [`Tran1209`](https://github.com/Tran1209) | **Lead Architect**, Hạng mục 2 (Map Lớn đi bộ 5 phút `66,000px`) + Hạng mục 6 (4 Hệ Nhân Vật) |
| 3 | **Nguyễn Đức Huy** | [`duchuy462007`](https://github.com/duchuy462007) | **Network Engineer**, Hạng mục 1 (Sảnh Chờ Chọn Tướng/Team/Bot) + Hạng mục 8 (Vòng Bo Sinh Tồn) |
| 4 | **Đức Anh** | [`Alonee-code`](https://github.com/Alonee-code) | **2.5D Graphics Engineer**, Hạng mục 3 (Đồ họa 2.5D & Z-Sorting) + Hạng mục 5 (Tối ưu Model Nhân vật & Mobs) |
| 5 | **Huy Hoàng** | [`KienFake`](https://github.com/KienFake) | **Mobs & QA Engineer**, Hạng mục 4 (Thêm 6 loại Mobs đa dạng & Đồng bộ Server) + 15/15 Unit Tests |

> 📌 **BẢN KẾ HOẠCH CHI TIẾT 4 NGÀY (01/11 – 04/11/2026)**:
> Xem chi tiết tại 👉 **[`Docs_BaoCao/1_QuanLy_Nhom_Va_NhatKy/04_KeHoach_4_Ngay_KhoKienThuc_va_ThietKe.md`](Docs_BaoCao/1_QuanLy_Nhom_Va_NhatKy/04_KeHoach_4_Ngay_KhoKienThuc_va_ThietKe.md)**

---

## 📂 Cấu Trúc Thư Mục Dự Án (Chuẩn Clean Architecture)

```text
E:\UML-Patterns-Mastery\
├── 📁 Src_Game/                 # Mã nguồn cốt lõi (100% Pure Java - Đa nền tảng)
│   ├── 📁 Core/                 # Thực thể (LivingEntity, Player, Monster, Vector2D, State Pattern)
│   ├── 📁 Combat/               # Hệ thống chiến đấu & 3 Kỹ năng AOV (ISkillAction, CombatEngine)
│   ├── 📁 Render/               # Đồ họa 2D & Hoạt ảnh LPC (Camera2D, Flyweight, Builder, Composite)
│   ├── 📁 Network/              # Đồng bộ mạng (Hybrid LAN UDP/TCP + MQTT Cloud Relay 4G, LERP)
│   ├── 📁 Server/               # Máy chủ Authoritative 20Hz (DedicatedGameServer, SpatialGridAoI)
│   ├── 📁 Persistence/          # Lưu trữ lịch sử đấu (IMatchRepository, JsonFileMatchRepository)
│   ├── 📁 UI/                   # Giao diện PC (GameWindow, LobbyPanel, GameCanvas, DesktopHudRenderer)
│   └── 📄 Main.java             # Điểm khởi chạy (Entry Point) cho PC / Server / Unit Test
│
├── 📁 Android_Game/             # Mã nguồn phiên bản Di động Android (60 FPS SurfaceView + Multi-Touch)
│   ├── 📁 src/com/huce/oop/game/# MainActivity, AndroidGameView (Kéo thả chiêu AOV), AndroidGameRenderer
│   └── 📄 AndroidManifest.xml   # Cấu hình ứng dụng Android
│
├── 📁 Tests/                    # Bộ kiểm thử tự động (15/15 Unit Tests kiểm chứng OOP & Patterns)
├── 📁 SurvivalHeroes_Godot/     # [MỚI NHẤT] Dự án Map 3D 720m chuẩn Studio (Godot 4.7.2 C# + Jolt + 106 nhà tách bộ phận + Khu xếp tay 3 người)
├── 📁 SurvivalHeroes_Godot4_Demo/# Game Demo Survival Heroes 2.5D cũ (Godot 4.7 C# + Photon Cloud + 22 Địa Danh)
├── 📁 Docs_BaoCao/              # Toàn bộ Báo cáo Word/Markdown, Sơ đồ UML & Phân tích Kiến trúc 2.5D
│   └── 📁 5_KienTruc_25D_Unity_Photon_Godot/ # Phân tích 177 Scripts Unity SOLID/Patterns + Photon Godot 4 C#
├── 📁 build/                    # Thư mục chứa file thực thi (.jar cho PC và .apk cho Android)
├── 📁 scripts/                  # Các kịch bản biên dịch (.bat) và công cụ đóng gói tự động
└── ⚙️ QuanLy_DuAn.bat           # MENU ĐIỀU KHIỂN TRUNG TÂM (Chạy Game, Test, Build PC & Android)
```

---

## 🔥 [MỚI] Bộ Tài Liệu Kiến Trúc 2.5D (177 Scripts Unity + Photon) & Game Demo *Survival Heroes* (Godot 4.7 C#)

1. **Bản Tiếng Việt — Phân tích Toàn diện 177 Scripts `Unity-Technologies/game-programming-patterns-demo` & Lọc Kiến trúc 2.5D**:
   👉 [`Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/01_PhanTich_ToanDien_177_Scripts_Unity_SOLID_DesignPatterns_25D_VI.md`](Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/01_PhanTich_ToanDien_177_Scripts_Unity_SOLID_DesignPatterns_25D_VI.md)
2. **Bản Tiếng Anh Đầy Đủ (1.209 dòng — Bảng chấm điểm 177 dòng Keep / Prune / Adapt)**:
   👉 [`Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/02_UNITY_25D_ARCHITECTURE_ANALYSIS_EN.md`](Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/02_UNITY_25D_ARCHITECTURE_ANALYSIS_EN.md)
3. **Bản Tiếng Việt — Sổ tay Chuyển đổi Mạng Photon (`PhotonRealtime` + `PUN 2`) sang Godot 4 C# (.NET 8)**:
   👉 [`Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/03_PhanTich_ToanDien_Photon_ChuyenDoi_Godot4_CSharp_VI.md`](Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/03_PhanTich_ToanDien_Photon_ChuyenDoi_Godot4_CSharp_VI.md)
4. **Dự Án Game Demo *Survival Heroes 2.5D* trên Godot 4.7 (.NET 8) — Bản đồ 22 Địa Danh Tiếng Việt & 3 Cửa Hàng Thần Bí**:
   👉 [`SurvivalHeroes_Godot4_Demo/README.md`](SurvivalHeroes_Godot4_Demo/README.md)

---

## 🚀 Hướng Dẫn Sử Dụng Nhanh Cho Các Thành Viên

Chỉ cần bấm đúp vào file **[`QuanLy_DuAn.bat`](file:///E:/UML-Patterns-Mastery/QuanLy_DuAn.bat)** ngay tại thư mục gốc để mở bảng điều khiển trung tâm:

1. **Phím `[1]`**: Chạy Game trên PC (Mở Sảnh chờ: Chơi Đơn / Tạo Phòng LAN-4G / Vào Phòng).
2. **Phím `[2]`**: Chạy Demo Multiplayer nhanh trên 1 máy PC (Tự động bật 1 Server 20Hz + 2 cửa sổ Nhân vật *Duy Nam* & *Trung Kiên*).
3. **Phím `[3]`**: Chạy 15/15 bài Kiểm thử Tự động (`GameUnitTestSuite`).
4. **Phím `[4]`**: Biên dịch lại mã nguồn Java ra file `build/UmlPatternsMasteryGame.jar`.
5. **Phím `[5]` & `[6]`**: Biên dịch file `build/UmlPatternsMasteryGame.apk` và cài thẳng vào điện thoại Android qua cáp USB.

---

## 🏛️ Các Mẫu Thiết Kế (Design Patterns) & Nguyên Lý SOLID Đã Áp Dụng

* **State Pattern**: Quản lý vòng đời trạng thái nhân vật (`IDLE`, `MOVING`, `ATTACKING`, `DEAD`) trong [`IPlayerState.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Core/IPlayerState.java) và [`Player.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Core/Player.java).
* **Strategy & Command Pattern**:
  * Công thức tính sát thương trừ giáp trong [`IDamageStrategy.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/IDamageStrategy.java).
  * Hệ thống 3 kỹ năng định hướng kéo thả kiểu Liên Quân (AOV) trong [`ISkillAction.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/ISkillAction.java) ([`DashStrikeSkill`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/DashStrikeSkill.java), [`FireWhirlwindSkill`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/FireWhirlwindSkill.java), [`MeteorUltimateSkill`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/MeteorUltimateSkill.java)), giúp [`CombatEngine.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Combat/CombatEngine.java) tuân thủ tuyệt đối **Open/Closed Principle (OCP)**.
* **Observer Pattern**: Đồng bộ sự kiện sát thương/hạ gục lên thanh máu HUD qua [`IEntityEventListener.java`](file:///E:/UML-Patterns-Mastery/Src_Game/UI/IEntityEventListener.java) và [`HudObserver.java`](file:///E:/UML-Patterns-Mastery/Src_Game/UI/HudObserver.java).
* **Flyweight + Composite + Builder Pattern**: Tối ưu bộ nhớ đệm Sprite Sheet và lắp ráp lớp nhân vật 2D trong [`LpcSpriteSheet.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Render/LpcSpriteSheet.java), [`CompositeCharacterVisual.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Render/CompositeCharacterVisual.java), [`LpcCharacterBuilder.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Render/LpcCharacterBuilder.java).
* **Repository Pattern**: Tách biệt tầng lưu trữ lịch sử trận đấu trong [`IMatchRepository.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Persistence/IMatchRepository.java) và [`JsonFileMatchRepository.java`](file:///E:/UML-Patterns-Mastery/Src_Game/Persistence/JsonFileMatchRepository.java).
