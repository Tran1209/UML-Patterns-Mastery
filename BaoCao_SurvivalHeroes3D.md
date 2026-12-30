# BÁO CÁO ĐỒ ÁN MÔN HỌC

**TRƯỜNG ĐẠI HỌC XÂY DỰNG HÀ NỘI (HUCE)**  
**KHOA CÔNG NGHỆ THÔNG TIN**

---

## ĐỀ TÀI:
# PHÂN TÍCH, THIẾT KẾ VÀ XÂY DỰNG TRÒ CHƠI ĐẤU TRƯỜNG SINH TỒN 3D "SURVIVAL HEROES 3D" ÁP DỤNG UML VÀ MẪU THIẾT KẾ (DESIGN PATTERNS)

* **Học phần:** Lập trình Hướng đối tượng / Phân tích Thiết kế Hệ thống Hướng đối tượng
* **Giảng viên hướng dẫn:** `[Họ và tên Giảng viên]`
* **Nhóm thực hiện:** Nhóm 1 — Trung Kiên *(Trưởng nhóm)*, Duy Nam, Nguyễn Đức Huy, Đức Anh, Huy Hoàng
* **Kho mã nguồn:** `https://github.com/Tran1209/UML-Patterns-Mastery/tree/Huy`
* **Phiên bản Word đầy đủ (định dạng chuẩn nộp bài):** [BaoCao_SurvivalHeroes3D.docx](BaoCao_SurvivalHeroes3D.docx)
* **Nền tảng kỹ thuật:** Godot Engine 4.7.2 Mono (.NET 8 / C# + GDScript + GLSL Shaders + Jolt Physics 3D)
* **Năm thực hiện:** 2026

---

## MỤC LỤC
1. [LỜI MỞ ĐẦU](#lời-mở-đầu)
2. [CHƯƠNG 1: PHÁT BIỂU VÀ MÔ TẢ BÀI TOÁN](#chương-1-phát-biểu-và-mô-tả-bài-toán)
3. [CHƯƠNG 2: PHÂN TÍCH HỆ THỐNG BẰNG CÁC BIỂU ĐỒ UML](#chương-2-phân-tích-hệ-thống-bằng-các-biểu-đồ-uml)
4. [CHƯƠNG 3: THIẾT KẾ ỨNG DỤNG (COMPONENT, DEPLOYMENT & KIẾN TRÚC)](#chương-3-thiết-kế-ứng-dụng-component-deployment--kiến-trúc)
5. [CHƯƠNG 4: MÔ TẢ CÀI ĐẶT VÀ HƯỚNG DẪN SỬ DỤNG](#chương-4-mô-tả-cài-đặt-và-hướng-dẫn-sử-dụng)
6. [CHƯƠNG 5: KIỂM THỬ VÀ THỬ NGHIỆM ỨNG DỤNG VỚI CÁC BỘ DỮ LIỆU](#chương-5-kiểm-thử-và-thử-nghiệm-ứng-dụng-với-các-bộ-dữ-liệu)
7. [KẾT LUẬN VÀ HƯỚNG PHÁT TRIỂN](#kết-luận-và-hướng-phát-triển)
8. [TÀI LIỆU THAM KHẢO](#tài-liệu-tham-khảo)

---

## DANH MỤC BẢNG BIỂU
* **Bảng 1.1:** Danh sách tác nhân của hệ thống Survival Heroes 3D
* **Bảng 1.2:** Phân loại dữ liệu cốt lõi theo miền nghiệp vụ
* **Bảng 1.3:** Quy tắc nghiệp vụ cốt lõi của trò chơi (`BR01–BR09`)
* **Bảng 1.4:** Yêu cầu phi chức năng theo tiêu chuẩn `FURPS+`
* **Bảng 2.1:** Đặc tả Use Case `UC01` — Đăng nhập & Đồng bộ Cloud/Local Save
* **Bảng 2.2:** Đặc tả Use Case `UC11` — Ghép trận 2 pha & Tải trận Loading %
* **Bảng 2.3:** Đặc tả Use Case `UC13 & UC14` — Chiến đấu, Lõi Mạch Aether & Ẩn thân bụi cỏ
* **Bảng 2.4:** Đặc tả Use Case `UC15, UC16 & UC19` — Đập vỡ rương, Đổi/Rã đồ, Zero-Stop & Thưởng 30s về Sảnh
* **Bảng 2.5:** Tổng hợp các Design Patterns & Nguyên lý SOLID áp dụng trong mã nguồn
* **Bảng 4.1:** Cấu trúc thư mục mã nguồn dự án `SurvivalHeroes_Godot`
* **Bảng 4.2:** Bảng phím tắt điều khiển và thao tác trong trận đấu
* **Bảng 5.1:** Danh sách kịch bản và kết quả kiểm thử chức năng (`TC01–TC16`)
* **Bảng 5.2:** Đối chiếu hiệu năng FPS trước và sau tối ưu trên GPU AMD Radeon R5 M420 (`1366×768`)

## DANH MỤC HÌNH ẢNH & BIỂU ĐỒ UML
* **Hình 1.1:** Bản đồ toàn cảnh Đấu Trường Cổ Solmourne `720×720m` (6 vùng sinh thái, 22 địa danh POI)
* **Hình 2.1:** Biểu đồ Ca sử dụng tổng thể (Use Case Diagram)
* **Hình 2.2:** Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân & Môi trường (Class Diagram)
* **Hình 2.3:** Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, UI Controllers & Backend Services (Class Diagram)
* **Hình 2.4:** Biểu đồ Hoạt động vòng đời phiên chơi & Cây quyết định AI Bot (Activity Diagram)
* **Hình 2.5:** Biểu đồ Tuần tự Chiến đấu, Lõi Mạch Aether, Ẩn thân, Phá rương & Zero-Stop (Sequence Diagram)
* **Hình 2.6:** Biểu đồ Tuần tự Đăng nhập, Ghép trận 2 pha, Loading % & Thưởng hậu trận 30s (Sequence Diagram)
* **Hình 2.7:** Biểu đồ Trạng thái Điều hướng UI, Ẩn thân `BushStealthSystem` & Vòng bo `HybridSafeZone3D` (State Machine)
* **Hình 3.1 & 3.2:** Biểu đồ Thành phần (Component Diagram) và Biểu đồ Triển khai (Deployment Diagram)
* **Hình 4.1:** Ảnh chụp thực tế Màn hình Loading tiến trình `%` trên nền Map 720
* **Hình 4.2:** Ảnh chụp thực tế Giao diện chiến đấu Map 720 (Độ phân giải 100% — `~36 FPS`)
* **Hình 5.1:** Ảnh chụp kiểm chứng hiệu năng chế độ Đồ họa Thấp (`~45 FPS` trên GPU tích hợp/đời cũ)

---

## LỜI MỞ ĐẦU

### 1. Lý do chọn đề tài
#### 1.1. Đặt vấn đề
Trong kỹ nghệ phần mềm hiện đại, trò chơi hành động 3D thời gian thực là một trong những lớp bài toán giàu thử thách nhất về mặt kiến trúc. Hệ thống phải đồng thời vận hành hàng trăm thực thể tương tác theo thời gian thực (người chơi, AI Bot đa lớp tướng, quái rừng, đạn đạo/vùng kỹ năng, rương/thùng phá hủy, vòng bo thu hẹp, khí quyển 3D), kết nối chặt chẽ với vòng lặp meta-game (tài khoản, hồ sơ, bảng ngọc, cửa hàng, kho đồ, ghép trận) và vẫn duy trì tốc độ khung hình mượt mà trên máy tính cấu hình phổ thông.

#### 1.2. Thực trạng hiện tại
Nhiều đồ án game sinh viên thường chỉ dừng ở mức nguyên mẫu (prototype) cục bộ: mã nguồn tập trung trong một vài lớp lớn gây phụ thuộc chằng chịt, chưa có hệ thống tài liệu phân tích thiết kế UML chuẩn hóa, thiếu sự tách bạch giữa dữ liệu miền (Domain State) với giao diện (UI) và dễ tụt FPS nghiêm trọng khi mở rộng sang bản đồ 3D kích thước lớn.

#### 1.3. Ý nghĩa và định hướng giải pháp của đề tài
Đề tài **Survival Heroes 3D** — kết hợp tinh hoa của thể loại **MOBA** (góc nhìn 2.5D isometric `-55°`, 3 kỹ năng `Q/E/R`, ẩn thân bụi cỏ, bảng ngọc Mạch Aether) và **Battle Royale** (bản đồ `720×720m`, phá rương tìm đồ, Hòm Thính Đỏ, Hòm Xác, Vòng bo sinh tồn) — áp dụng xuyên suốt quy trình **Phân tích và Thiết kế Hướng đối tượng (OOAD)** theo chuẩn **UML 2.5**, nguyên lý **SOLID**, **9 Design Patterns** cùng chiến lược tối ưu hiệu năng đồ họa 3D đa tầng trên Godot Engine 4.7.2 Mono.

### 2. Mục tiêu nghiên cứu
#### 2.1. Mục tiêu tổng quát
Phân tích, thiết kế bài bản bằng hệ thống biểu đồ UML đầy đủ và hiện thực hoàn chỉnh sản phẩm trò chơi đấu trường sinh tồn 3D khép kín vòng lặp từ **Đăng nhập → Sảnh chính → Chuẩn bị (Tướng, Mạch Aether, Shop, Kho) → Ghép trận 2 pha → Tải trận Loading % → Chiến đấu sinh tồn Map 720 → Hậu trận 30s & Cộng thưởng về Sảnh**.

#### 2.2. Mục tiêu cụ thể
* Xây dựng bộ biểu đồ UML 2.5 đầy đủ (Use Case, Class, Activity, Sequence, State Machine, Component, Deployment) ánh xạ sát 100% mã nguồn thực tế.
* Hiện thực hệ thống chiến đấu Hybrid MOBA × Battle Royale: 4 lớp tướng, hệ thống đập vỡ rương/thùng rơi trang bị + 6 vật phẩm phụ trợ, nâng cấp Zero-Stop (`F1–F4`), bấm trực tiếp ô vật phẩm để đổi đồ & phân rã đồ địch, ẩn thân bụi cỏ 2 chiều, bầu khí quyển **Dark Avalon**, bộ 5 animation giải phẫu cho nhân vật `MaleRoverMage`.
* Tối ưu hiệu năng bản đồ `720×720m` đạt `≥ 33–45 FPS` trên GPU phổ thông đời cũ và biên dịch C# `0 Warning, 0 Error`.

### 3. Phạm vi nghiên cứu
#### 3.1. Phạm vi đối tượng sử dụng
Người chơi cuối trên nền tảng máy tính Windows (PC) và các tác nhân máy gồm hệ thống AI Bot đối thủ/đồng đội, Quái rừng, Talo Cloud Backend và hệ thống lưu trữ JSON cục bộ.

#### 3.2. Phạm vi chức năng
Bao gồm 3 phân hệ lớn: (1) Xác thực, Đồng bộ Cloud/Local & Cài đặt; (2) Sảnh chính, Chọn Tướng, Mạch Aether (30 ngọc + 3 Lõi), Cửa hàng/Đấu giá, Kho đồ Meta & Ghép trận 2 pha; (3) Đấu trường 3D Map 720 với chiến đấu, ẩn thân, phá rương, nhặt/rã đồ, nâng cấp Zero-Stop, Vòng bo 5 pha, Minimap/Bản đồ chiến thuật `[M]`, Thống kê `[I]` và Thưởng hậu trận 30 giây.

#### 3.3. Phạm vi kỹ thuật
Godot Engine `4.7.2-stable-mono`, ngôn ngữ C# `.NET 8.0` kết hợp GDScript và GLSL Shaders, OpenGL 3.3 Compatibility (`gl_compatibility`), Jolt Physics 3D, lưu trữ JSON cục bộ (`user://`) tích hợp Talo Cloud Saves và hạ tầng Photon Network sẵn sàng mở rộng.

### 4. Phương pháp nghiên cứu
* **Phân tích & Thiết kế Hướng đối tượng (OOAD / UP):** Áp dụng quy trình của Craig Larman (Use Case → Domain/Design Class → Interaction/State → Component/Deployment).
* **Lập trình theo mẫu thiết kế:** Vận dụng các mẫu GoF & Game Programming Patterns (Singleton, Observer, Strategy, Template Method, Facade, Adapter, Prototype, Object Pool).
* **Thử nghiệm & Đo kiểm thực chứng:** Sử dụng kiểm thử biên dịch tĩnh Roslyn, script kiểm thử vật lý tự động và benchmark đo FPS/Draw calls/Primitives thực tế trên máy thật.

### 5. Cấu trúc báo cáo
Báo cáo gồm 5 chương chính cùng phần Kết luận và Tài liệu tham khảo:
* **Chương 1:** Phát biểu và mô tả bài toán.
* **Chương 2:** Phân tích hệ thống bằng các biểu đồ UML (Use Case, Class, Activity, Sequence, State Machine).
* **Chương 3:** Thiết kế ứng dụng (Package, Component, Deployment, Kiến trúc Dark Avalon, Matchmaking & Tối ưu 3D).
* **Chương 4:** Mô tả cài đặt và hướng dẫn sử dụng chương trình.
* **Chương 5:** Kiểm thử và thử nghiệm ứng dụng với các bộ dữ liệu.
* **Kết luận & Tài liệu tham khảo.**

---

# CHƯƠNG 1: PHÁT BIỂU VÀ MÔ TẢ BÀI TOÁN

## 1.1. Mô tả tổng quan bài toán
**Survival Heroes 3D** đặt người chơi vào chiến trường **Đấu Trường Cổ Solmourne** rộng `720 × 720 mét` (`518.400 m²`) gồm 6 vùng địa sinh học (Ngục Lưu Đày, Phế Tích Bộ Lạc, Quảng Trường Hoàng Thành, Giáo Đường Huyết Sắc, Tàng Kim Trấn, Hầm Mộ Cổ Điện), 22 địa danh chiến thuật (POI), 106 công trình nội thất hỗ trợ tự động cắt mái khi bước vào trong nhà, và 252 rương sắt/rương hoàng kim/thùng gỗ/thùng rượu/rào gỗ có thể đập vỡ.

![Bản đồ 720x720m Đấu Trường Cổ Solmourne với 6 vùng sinh thái và 22 POI](Docs_BaoCao/images/BanDo_SurvivalHeroes_22_DiaDanh.png)
*Hình 1.1. Bản đồ toàn cảnh Đấu Trường Cổ Solmourne (`720×720m`) gồm 6 vùng sinh thái và 22 địa danh POI*

Người chơi thi đấu ở 3 chế độ: **Đơn (Solo — 1 người)**, **Đôi (Duo — 2 người)** hoặc **Đội 4 (Squad — 4 người)** đối đầu với 11 AI Bot và hệ thống Quái rừng. Toàn bộ trang bị và vật phẩm phụ trợ đều được thu thập thông qua việc **đập vỡ rương/thùng trong nhà**, hạ gục quái rừng, tranh chấp **Hòm Thính Đỏ** và cướp **Hòm Xác** của kẻ địch, kết hợp cơ chế nâng cấp **Zero-Stop (`F1–F4`)**, ẩn thân trong bụi cỏ xanh đậm và sống sót qua 5 pha **Vòng bo thu hẹp** để giành **TOP #1**.

## 1.2. Xác định các tác nhân (Actors)

**Bảng 1.1. Danh sách tác nhân của hệ thống Survival Heroes 3D**

| STT | Tác nhân | Loại | Vai trò và tương tác chính |
| :-: | :--- | :--- | :--- |
| 1 | **Người chơi (`Player`)** | Tác nhân chính | Đăng nhập/Đăng ký, chọn tướng, lắp/ghép ngọc Mạch Aether, mua sắm/đấu giá, chỉnh cài đặt đồ họa & điều khiển, ghép trận 2 pha, di chuyển, ẩn thân, tung chiêu, đập rương nhặt/rã đồ, nâng cấp trang bị và nhận thưởng sau trận. |
| 2 | **AI Bot & Quái Rừng (`AI Combatant`)** | Tác nhân hệ thống | Tự chủ di chuyển, chạy vòng bo `15 m/s`, tìm và đập vỡ rương/thùng để nhặt đồ, tự mua/nâng cấp trang bị 4 ô, giao tranh tuân thủ ẩn thân bụi cỏ, hỗ trợ đồng đội (Duo/Squad) và hồi sinh quái rừng định kỳ sau `22s`. |
| 3 | **Talo Cloud Backend (`Talo Service`)** | Hệ thống ngoài | Xác thực tài khoản (Login/Register/Reset Password), lưu trữ đám mây (`aether_circuit`, `inventory_data`), đồng bộ thuộc tính hồ sơ (Gold, Token, Level, EXP) và ghi nhận sự kiện phân tích (Analytics). |
| 4 | **Lưu trữ cục bộ (`Local Storage - user://`)** | Hệ thống ngoài | Lưu trữ dự phòng JSON cục bộ (`player_profile_local.json`, `aether_circuit_local.json`, `inventory_local.json`, `hero_select_local.json`, `game_settings_local.json`) đảm bảo vận hành ổn định ngay cả khi Offline. |

## 1.3. Dữ liệu cần quản lý

**Bảng 1.2. Phân loại dữ liệu cốt lõi theo miền nghiệp vụ**

| Miền nghiệp vụ | Lớp / Tệp quản lý | Dữ liệu chính |
| :--- | :--- | :--- |
| **Tài khoản & Hồ sơ** | `PlayerProfileState`, `user://player_profile_local.json` | `Identifier`, `DisplayName`, `Level`, `ExpPercent`, `Gold`, `Diamonds`, `Tokens`, trạng thái đồng bộ Cloud. |
| **Tướng, Chế độ & Cài đặt** | `HeroSelectState`, `GameSettings`, `user://game_settings_local.json` | 4 lớp tướng (`Warrior`, `Mage`, `Assassin`, `Archer`), tên nhân vật, `MatchMode` (`Solo/Duo/Squad`), `MovementControlMode`, `GraphicsQualityPreset` (`Low/Medium/High`). |
| **Mạch Aether (Bảng ngọc)** | `AetherCircuitState`, `user://aether_circuit_local.json` | 30 viên ngọc (6 dòng × 5 bậc `I–V`), 3 Lõi (`Sét Dây Chuyền`, `Hỏa Bạo Nổ`, `Khiên Aether`), 3 trang ngọc 12 ô (`MaxCircuitLevel = 60`), kho ngọc. |
| **Cửa hàng & Kho Meta** | `ShopMarketState`, `InventoryState`, `user://inventory_local.json` | Danh mục ưu đãi, Rương bí ẩn, Đổi Token, Sàn Đấu giá (`AuctionListing`), 3 ô Đai tiếp tế `[F][G][C]`. |
| **Trang bị & Phụ trợ trong trận** | `HybridItemDatabase`, `assets/data/hybrid_items.json`, `HybridInventory` | 4 ô trang bị (`WEAPON`, `ARMOR`, `BOOTS`, `ACCESSORY`), cây tiến hóa Tier `1 → 6`, 6 vật phẩm phụ trợ (`Bình Hồi Máu`, `Bình Mana`, `Cuộn Tăng Tốc`, `Cuộn Giáp Ảo`, `Cuộn Chiến Thuật`, `Thuốc Ngụy Trang`). |
| **Bản đồ, Vật lý & Khí quyển 3D** | `Map720.tscn`, `DarkAvalonAtmosphere`, `MatchTelemetryState` | Heightmap, Road/Region/Layout masks (`512×512`), 252 rương/thùng phá hủy, 12.453 collider đá, 1.926 collider gốc cây, 8 đèn đuốc OmniLight3D, 10×10 mảng cỏ 3D, vòng bo, radar blips, bảng thống kê trận. |

## 1.4. Các quy tắc nghiệp vụ quan trọng

**Bảng 1.3. Quy tắc nghiệp vụ cốt lõi của trò chơi (`BR01–BR09`)**

| Mã QT | Tên quy tắc | Mô tả chi tiết |
| :---: | :--- | :--- |
| **BR01** | **Công thức giảm sát thương theo giáp** | Sát thương thực nhận theo công thức MOBA chuẩn với $K = 100$: $D_{final} = D_{raw} \times \frac{100}{100 + Def_{eff}}$, trong đó $Def_{eff} = Def \times (1 - Pen_{\%}) - Pen_{flat}$. |
| **BR02** | **Cân bằng Mạch Aether 1:1 & 3 Lõi** | 6 chỉ số từ 12 ô ngọc (`MAX_HP`, `ATTACK`, `MAGIC_POWER`, `CRIT_RATE`, `CDR`, `MOVE_SPEED`) áp dụng trực tiếp 1:1 vào trận (`CDR <= 45%`, `CRIT_RATE <= 100%`). 3 Lõi: *Khiên Aether* (+15% MaxHP giáp mỗi 12s), *Sét Dây Chuyền* (đánh thường lan 2 địch `≤ 7.5m`), *Hỏa Bạo Nổ* (chí mạng nổ AoE `3.4m`). |
| **BR03** | **Ẩn thân trong bụi cỏ xanh đậm** | Nhân vật đứng trên ô cỏ (`GrassMask >= 0.45`, ngoài đường/nhà) ẩn hoàn toàn với địch và bán trong suốt (`alpha = 0.42`) với bản thân/đồng đội. Lộ hình khi có địch cùng cụm bụi (`≤ 24m`) hoặc khi tấn công từ bụi (lộ `3.0s`). |
| **BR04** | **Đập vỡ rương/thùng & 6 vật phẩm phụ trợ** | Không sinh hộp đồ ngẫu nhiên ngoài đường. Người chơi/AI phải đánh vỡ **Rương Hoàng Kim / Rương Sắt / Thùng Gỗ / Thùng Rượu / Rào Gỗ** thật trên map để vỡ tung, tắt collider và nảy ra Vàng, Trang bị cùng **6 vật phẩm phụ trợ** (Bình Máu, Bình Mana, Cuộn Tăng Tốc, Cuộn Giáp Ảo, Cuộn Chiến Thuật, Thuốc Ngụy Trang) tự gộp vào Hotbar `[1–6]`. |
| **BR05** | **Chống rửa đồ (Swap Laundering) & Đổi/Rã trực tiếp** | Chỉ trang bị trong `DeathBox` có `VictimId` của kẻ địch mới được **Rã lấy Vàng** (`Rã +xxxG` hoặc `⚡ Rã đồ yếu`). Để đổi trang bị từ rương/hòm xác, người chơi **bấm trực tiếp vào ô vật phẩm** tương ứng (loại bỏ nút Đổi thừa). |
| **BR06** | **Đồng đội theo chế độ & Ghép trận 2 pha** | Chế độ `Solo` sinh `0` đồng đội và ẩn bảng Squad; `Duo` sinh `1` đồng đội AI; `Squad` sinh `3` đồng đội AI cùng Team 1. Trước khi tải map, `MatchmakingOverlay` chạy ghép trận 2 pha (`Searching` → popup `MatchFound` 12 ô sẵn sàng đếm ngược `10s`). |
| **BR07** | **Nâng cấp Zero-Stop (`F1–F4`)** | Mua phôi cơ bản (`400G`), nâng cấp hoặc đổi nhánh 4 ô trang bị ngay khi đang di chuyển; tự quy đổi `ADAPTIVE_POWER` theo hệ Vật lý/Phép. |
| **BR08** | **Vật lý địa hình công bằng** | Gỡ bỏ collider vô hình che phủ vùng cỏ xanh đậm để di chuyển ẩn thân tự do, đồng thời sinh `RockColliders` khớp sát 12.453 tảng đá và `TreeTrunkColliders` cho 1.926 gốc cây; kỹ năng lướt dùng `MoveAndCollide` không xuyên đá/tường. |
| **BR09** | **Hậu trận 30 giây & Thưởng về Sảnh** | Khi đạt **TOP #1** hoặc tử trận, tự động cộng thưởng **Vàng + Token + % EXP** (tự lên cấp khi đủ `100%`) vào `PlayerProfileState` và đồng bộ lên Talo; giữ người chơi trong map `30s` trước khi tự về Sảnh (hoặc nhấn `ESC` thoát ngay). |

## 1.5. Yêu cầu chức năng và yêu cầu phi chức năng

**Bảng 1.4. Yêu cầu phi chức năng (FURPS+)**

| Nhóm | Yêu cầu cụ thể | Chỉ tiêu kiểm chứng |
| :--- | :--- | :--- |
| **Hiệu năng (Performance)** | Vận hành mượt trên máy cấu hình phổ thông / GPU đời cũ (AMD Radeon R5 M420, OpenGL 3.3). | Đạt `≥ 33 FPS` ở mức đồ họa Trung bình (`85% 3D`) và `≥ 44 FPS` ở mức Thấp (`72% 3D`, tắt bóng); số tam giác/khung hình `< 350.000`. |
| **Khả năng sử dụng (Usability)** | Giao diện tiếng Việt chuẩn mực, khung vàng Dark Avalon, ghép trận 2 pha, Loading %, đổi đồ 1 chạm trực tiếp, 3 mức đồ họa tức thì. | Không treo màn hình khi vào trận; bấm trực tiếp ô vật phẩm & nút Rã đồ phản hồi tức thì; đổi mức đồ họa không cần khởi động lại. |
| **Độ tin cậy (Reliability)** | Dự phòng dữ liệu Offline khi không có mạng; bảo toàn tài nguyên scene gốc khi chơi lại trận mới. | `0` lỗi crash/exception trong console; toàn bộ 252 rương/thùng phục hồi nguyên trạng khi `StartNewMatch()`. |
| **Khả năng bảo trì (Maintainability)** | Tách bạch UI, Gameplay, Core State, World 3D và Services theo SOLID & 9 Design Patterns. | Biên dịch C# `0 Warning(s), 0 Error(s)`; mã nguồn sạch, có tài liệu UML 2.5 chuẩn. |

---

# CHƯƠNG 2: PHÂN TÍCH HỆ THỐNG BẰNG CÁC BIỂU ĐỒ UML

## 2.1. Biểu đồ Ca sử dụng (Use Case Diagram)

![Biểu đồ Ca sử dụng tổng thể hệ thống Survival Heroes 3D](Docs_BaoCao/images/uml_sh3d/UML_01_UseCase_Diagram.png)
*Hình 2.1. Biểu đồ Ca sử dụng tổng thể (Use Case Diagram) hệ thống Survival Heroes 3D*

### Đặc tả chi tiết các Ca sử dụng cốt lõi

**Bảng 2.1. Đặc tả Use Case `UC01` — Đăng nhập & Đồng bộ dữ liệu**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC01` — Đăng nhập & Đồng bộ Cloud/Local Save |
| **Tác nhân** | `Player` (chính), `Talo Cloud Backend`, `Local Storage` |
| **Tiền điều kiện** | Ứng dụng khởi chạy tại màn hình `Login.tscn`. |
| **Luồng chính** | 1. Người chơi nhập tài khoản & mật khẩu, bấm **Đăng nhập**.<br>2. `LoginController` gọi `TaloService.LoginAsync()` qua cầu nối `talo_auth_bridge.gd`.<br>3. Talo xác thực thành công → cập nhật `PlayerProfileState`.<br>4. `CloudSaveCoordinator` đồng bộ Mạch Aether và Kho đồ từ Cloud (hoặc đọc dự phòng từ `user://*.json`).<br>5. Chuyển sang màn hình `Lobby.tscn`. |
| **Luồng ngoại lệ** | Sai mật khẩu hoặc mất mạng → hiện Toast lỗi; cho phép vào chế độ Offline và nạp file JSON cục bộ. |

**Bảng 2.2. Đặc tả Use Case `UC11` — Ghép trận 2 pha & Tải Map 720 (%)**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC11` — Ghép trận 2 pha (`MatchmakingOverlay`) & Tải trận (`LoadingScreenController`) |
| **Tác nhân** | `Player` |
| **Luồng chính** | 1. Tại `Lobby.tscn`, người chơi chọn chế độ (`Solo/Duo/Squad`) và bấm **VÀO TRẬN**.<br>2. Pha 1 (`Searching`): Thanh ghép trận nổi ở mép trên đếm thời gian & số chiến binh (`X / 12`), không chặn thao tác Sảnh, cho phép bấm **HỦY**.<br>3. Pha 2 (`MatchFound`): Khi đủ `12/12`, mở popup khung vàng 12 ô sẵn sàng đếm ngược `10s`.<br>4. Người chơi bấm **SẴN SÀNG** → chuyển sang `LoadingScreen.tscn`, nạp tài nguyên theo 4 mốc `0% → 18% → 40% → 78% → 100%` rồi vào `PlaytestMap720.tscn`. |

**Bảng 2.3. Đặc tả Use Case `UC13 & UC14` — Chiến đấu, Lõi Mạch Aether & Ẩn thân bụi cỏ**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC13 / UC14` — Chiến đấu, Kích hoạt Lõi Mạch Aether & Ẩn thân bụi cỏ |
| **Tác nhân** | `Player`, `AI Combatant` |
| **Luồng chính** | 1. Đứng trong cỏ xanh đậm → `BushStealthSystem` gán `BushPatchId > 0`, ẩn với địch và bán trong suốt (`alpha = 0.42`) với bản thân/đồng đội.<br>2. Nhấn `LMB` hoặc `Q/E/R` → kích hoạt animation `attack` trên `MaleRoverVisual`, trừ MP, tạo `HybridProjectile3D` (Bolt/AoE).<br>3. Đạn chạm `IHybridCombatTarget` → tính sát thương giảm giáp (`CalcMitigatedDamage`). Nếu bắn từ bụi → lộ hình `3.0s`.<br>4. Nếu đủ điều kiện Lõi Mạch Aether (*Sét Dây Chuyền* / *Hỏa Bạo Nổ*) → kích hoạt sát thương lan/nổ kèm VFX. |

**Bảng 2.4. Đặc tả Use Case `UC15, UC16 & UC19` — Đập rương, Đổi/Rã đồ, Zero-Stop & Thưởng về Sảnh**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC15 / UC16 / UC19` — Đập vỡ rương/thùng, Bấm trực tiếp đổi/rã đồ, Zero-Stop & Hậu trận 30s |
| **Tác nhân** | `Player`, `Talo Cloud Backend`, `Local Storage` |
| **Luồng chính** | 1. Đánh vỡ Rương Hoàng Kim / Rương Sắt / Thùng Gỗ / Thùng Rượu (`HybridDestructibleProp`) → hiệu ứng vỡ tung, ẩn mô hình, tắt collider và nảy ra `HybridLootContainer3D` chứa Vàng, Trang bị & 6 loại phụ trợ.<br>2. Bước vào vùng `2.8m` → tự hút Vàng và tự gộp vật phẩm phụ trợ vào Hotbar `[1–6]`; hiển thị danh sách trang bị trên `HybridZeroStopOverlay`.<br>3. **Bấm trực tiếp vào ô vật phẩm** để đổi/trang bị ngay, hoặc bấm **`Rã +xxxG`** / **`⚡ Rã đồ yếu`** trên Hòm Xác địch để lấy Vàng.<br>4. Nhấn `F1–F4` nâng cấp Zero-Stop 4 ô; khi đạt **TOP #1** hoặc tử trận → cộng thưởng **Vàng + Token + % EXP** vào `PlayerProfileState`, đếm ngược `30s` (hoặc `ESC`) quay về `Lobby.tscn`. |

---

## 2.2. Biểu đồ Lớp (Class Diagrams)

![Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân và Môi trường](Docs_BaoCao/images/uml_sh3d/UML_02_Class_Gameplay.png)
*Hình 2.2. Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân & Môi trường*

![Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, UI Controllers và Backend Services](Docs_BaoCao/images/uml_sh3d/UML_03_Class_Meta_UI_Services.png)
*Hình 2.3. Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, Giao diện UI & Dịch vụ Backend*

**Bảng 2.5. Tổng hợp các Design Patterns & Nguyên lý SOLID áp dụng trong hệ thống**

| Design Pattern / SOLID | Lớp cài đặt thực tế | Vai trò kiến trúc |
| :--- | :--- | :--- |
| **Singleton** | `PlayerProfileState`, `GameSettings`, `HeroSelectState`, `AetherCircuitState`, `InventoryState`, `ShopMarketState`, `HybridItemDatabase`, `TaloService` | Điểm truy cập duy nhất cho trạng thái bền vững xuyên suốt giữa các Scene. |
| **Template Method** | `BaseUiScreenController` → 6 lớp `*Controller` con | Chuẩn hóa vòng đời màn hình, hiệu ứng nút, Toast và `SettingsOverlay`. |
| **Observer (Event-Driven)** | C# `event Action` trong `HybridInventory`, `HybridMatchDirector`, `HybridLootContainer3D`, `ArenaHud`, `MatchmakingOverlay` | Giảm ghép nối (Low Coupling) giữa logic trận đấu và lớp hiển thị HUD/Overlay. |
| **Strategy / Polymorphism** | `IHybridCombatTarget` (`HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp`) | `HybridProjectile3D` và `HybridSafeZone3D` xử lý thống nhất người chơi, AI Bot, quái rừng và rương phá hủy. |
| **Adapter / Bridge** | `TaloService` ↔ `talo_auth_bridge.gd`, `talo_saves_bridge.gd` | Chuyển đổi tín hiệu GDScript bất đồng bộ sang `async Task` chuẩn C#. |
| **Facade / Coordinator** | `CloudSaveCoordinator`, `ArenaHudHost` | Che giấu quy trình đồng bộ song song Local JSON + Cloud và khởi tạo HUD/Director/DarkAvalon. |
| **Object Pool** | `DarkAvalonAtmosphere` (`_torchLights[8]`, `_torchFlames[8]`) | Tái sử dụng cố định 8 nguồn sáng đuốc `OmniLight3D` gần camera nhất, tránh cấp phát/hủy liên tục. |
| **Prototype (Clone)** | `AetherPageData.Clone()` | Tạo bản nháp trang ngọc cho phép chỉnh sửa/hủy trước khi `CommitState`. |
| **Dependency Inversion (DIP)** | `ITaloBackendService` ← `TaloService` | Tách biệt giao diện dịch vụ khỏi nhà cung cấp backend cụ thể. |

---

## 2.3. Biểu đồ Hoạt động (Activity Diagram)

![Biểu đồ Hoạt động vòng đời phiên chơi và cây quyết định AI Bot](Docs_BaoCao/images/uml_sh3d/UML_04_Activity_GameLoop.png)
*Hình 2.4. Biểu đồ Hoạt động vòng đời một phiên chơi hoàn chỉnh và Cây quyết định AI Bot (`HybridCombatant3D`)*

---

## 2.4. Biểu đồ Tuần tự (Sequence Diagrams)

![Biểu đồ Tuần tự Chiến đấu, Lõi Mạch Aether, Ẩn thân, Phá rương và Zero-Stop](Docs_BaoCao/images/uml_sh3d/UML_05_Sequence_Combat_Loot.png)
*Hình 2.5. Biểu đồ Tuần tự Chiến đấu, Kích hoạt Lõi Mạch Aether, Ẩn thân, Phá rương rơi đồ & Đổi/Rã/Nâng cấp Zero-Stop*

![Biểu đồ Tuần tự Đăng nhập, Ghép trận 2 pha, Loading % và Thưởng hậu trận 30s](Docs_BaoCao/images/uml_sh3d/UML_06_Sequence_Matchmaking_Loading.png)
*Hình 2.6. Biểu đồ Tuần tự Đăng nhập, Ghép trận 2 pha (`MatchmakingOverlay`), Tải trận Loading % & Thưởng hậu trận 30s*

---

## 2.5. Biểu đồ Trạng thái (State Machine Diagrams)

![Biểu đồ Trạng thái Điều hướng UI, Ẩn thân bụi cỏ và Vòng bo](Docs_BaoCao/images/uml_sh3d/UML_07_StateMachine_Stealth_Zone.png)
*Hình 2.7. Biểu đồ Trạng thái Điều hướng Màn hình UI, Ẩn thân bụi cỏ (`BushStealthSystem`) và Vòng bo (`HybridSafeZone3D`)*

---

# CHƯƠNG 3: THIẾT KẾ ỨNG DỤNG (COMPONENT, DEPLOYMENT & KIẾN TRÚC)

## 3.1. Kiến trúc phân tầng, Biểu đồ Thành phần & Biểu đồ Triển khai

Hệ thống được thiết kế theo **Kiến trúc Phân tầng (Layered Architecture)** kết hợp **Hướng sự kiện (Event-Driven)** gồm 7 gói logic độc lập: `Godot3DArena.UI`, `Godot3DArena.Gameplay.Hybrid`, `SurvivalHeroes.Gameplay.World`, `GDScript.WorldAndPlaytest`, `Godot3DArena.Services`, `Godot3DArena.Core.Hybrid`, `Godot3DArena.Core` và hạ tầng mạng `Photon.Pun.GodotBridge`.

![Biểu đồ Thành phần và Biểu đồ Triển khai hệ thống Survival Heroes 3D](Docs_BaoCao/images/uml_sh3d/UML_08_Component_Deployment.png)
*Hình 3.1 & 3.2. Biểu đồ Thành phần (Component Diagram) và Biểu đồ Triển khai (Deployment Diagram) hệ thống Survival Heroes 3D*

## 3.2. Thiết kế Khí quyển 3D Dark Avalon & Animation Nhân vật
* **Khí quyển Dark Avalon (`DarkAvalonAtmosphere.cs`):** Nâng cấp trực quan thời gian chạy (không chỉnh sửa file gốc `Map720.tscn`) với ánh trăng xanh lam và sương mù chiều sâu, **Object Pool 8 đèn đuốc `OmniLight3D`** tự di chuyển theo cổng thành/đèn đường gần camera nhất, cùng lưới **10×10 mảng cỏ 3D** cắt alpha dọc chân tường tự ẩn ngoài khoảng cách `26–56m`.
* **Hệ thống khung Pivot & 5 Animation cho `MaleRoverMage` (`MaleRoverVisual.gd`):** Từ mô hình 80 mesh rời không có skeleton sẵn, hệ thống tự động dựng cây khớp giải phẫu (`Pelvis`, `Thigh/Shin L+R`, `UpperTorso`, `ChestBreathPivot`, `Coat`, `Pauldrons`, `Arms` + tách đôi `Rover_Bare_Hands` trái/phải, `Head`) và tạo `AnimationPlayer` với 5 animation nội suy bậc 3 (`idle_breathe`, `idle_arcane` thở phập phồng ngực, `run`, `sprint`, `attack`).

## 3.3. Thiết kế tối ưu hiệu năng đồ họa 3D đa tầng
1. **Phân mảnh không gian MultiMesh (`_chunk_large_multimeshes(60.0)`):** Tách 21 `MultiMeshInstance3D` toàn bản đồ 720m (12.453 đá, 1.926 cây, tường, đạo cụ) thành 1.055 ô `60×60m` để frustum culling loại bỏ `> 95%` tam giác ngoài màn hình.
2. **Tối ưu Shader PBR (`terrain_720.gdshader`):** Giảm số lần đọc texture mỗi pixel từ `~64` xuống `~15` lần nhờ gom `ground_layout_mask`, rút gọn blur `region_mask` (9→5 tap) và `road_mask` (17→5 tap).
3. **3 mức đồ họa tức thì (`GraphicsQualityPreset`):** Chuyển đổi nóng trong `SettingsOverlay` giữa **Thấp** (`72% 3D`, tắt bóng, `cam.far = 78m`), **Trung bình** (`85% 3D`, bóng `42m`) và **Cao** (`100% 3D`, bóng `58m`) trong khi giữ giao diện 2D/HUD nét 100%.
4. **Tối ưu CPU & Sự kiện UI:** Hạ tần suất AI Bot cách Player `> 75m` xuống `20 Hz`, ngăn chặn việc bắn sự kiện `LootChanged` dư thừa ở `60 Hz` trong `HybridLootContainer3D.AutoLootFor()` (khắc phục triệt để lỗi hủy nút khi bấm và giảm tải GC).

---

# CHƯƠNG 4: MÔ TẢ CÀI ĐẶT VÀ HƯỚNG DẪN SỬ DỤNG

## 4.1. Môi trường phát triển và cấu trúc mã nguồn

**Bảng 4.1. Cấu trúc thư mục mã nguồn dự án `SurvivalHeroes_Godot/`**

| Thư mục / Tệp | Nội dung & Trách nhiệm chính |
| :--- | :--- |
| `scenes/ui/` | 7 màn hình Meta UI: `Login.tscn`, `Lobby.tscn`, `HeroSelect.tscn`, `AetherCircuit.tscn`, `ShopMarket.tscn`, `Inventory.tscn`, `LoadingScreen.tscn`. |
| `scenes/playtest/PlaytestMap720.tscn` | Cảnh chiến đấu chính tích hợp `Map720.tscn`, `Map720PlaytestController.gd` và `ArenaHudHost`. |
| `scripts/core/Meta/` & `Core/Hybrid/` | Các lớp trạng thái thuần C#: `PlayerProfileState`, `AetherCircuitState`, `GameSettings`, `MatchTelemetryState`, `HybridItemDatabase`, `HybridInventory`. |
| `scripts/gameplay/Hybrid/` | Động cơ Battle Royale 3D: `HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp`, `HybridLootContainer3D`, `HybridProjectile3D`, `HybridSafeZone3D`, `BushStealthSystem`. |
| `scripts/gameplay/World/` & `Hero/` | `DarkAvalonAtmosphere.cs`, `MaleRoverVisual.gd` (Pivot Rig + 5 animations), `BuildingPrefabController.gd`. |
| `scripts/ui/` & `scripts/ui/hud/` | `MatchmakingOverlay.cs`, `LoadingScreenController.cs`, `ArenaHud.cs`, `HybridZeroStopOverlay.cs`, `InGameInventoryOverlay.cs`, `TacticalMapOverlay.cs`, `MatchStatisticsOverlay.cs`, `SettingsOverlay.cs`. |
| `scripts/services/` | `ITaloBackendService.cs`, `TaloService.cs`, `CloudSaveCoordinator.cs`, `talo_auth_bridge.gd`, `talo_saves_bridge.gd`. |
| `assets/data/hybrid_items.json` | Cơ sở dữ liệu JSON gồm toàn bộ cây trang bị T1–T6 và 6 vật phẩm phụ trợ. |

## 4.2. Hướng dẫn cài đặt và khởi chạy
1. Cài đặt **.NET 8.0 SDK** và **Godot Engine 4.7.2 Mono (Win64)**.
2. Mở terminal tại thư mục `SurvivalHeroes_Godot` và biên dịch mã nguồn C#:
   ```powershell
   dotnet build SurvivalHeroesFresh.csproj
   ```
3. Mở `SurvivalHeroes_Godot/project.godot` bằng Godot Editor và nhấn **F5** (khởi chạy từ `Login.tscn`), hoặc chạy bằng dòng lệnh:
   ```powershell
   Godot_v4.7.2-stable_mono_win64.exe --path SurvivalHeroes_Godot
   ```

## 4.3. Hướng dẫn sử dụng chương trình

### Bước 1 — Đăng nhập (`Login.tscn`) & Sảnh chính (`Lobby.tscn`)
* Đăng nhập bằng tài khoản Talo (hoặc Đăng ký / dùng chế độ Offline).
* Tại Sảnh chính (khung viền vàng Dark Avalon): chọn chế độ **Đơn / Đôi / Đội 4**, tùy chỉnh **Nhân Vật**, **Mạch Aether** (lắp 12 ô ngọc, ghép ngọc và chọn 1 trong 3 Lõi), **Cửa Hàng / Đấu giá**, **Túi Đồ** hoặc mở biểu tượng **Bánh răng** chỉnh điều khiển (`WASD`/`Chuột`) và **Chất lượng đồ họa (`Thấp / Trung bình / Cao`)**.

### Bước 2 — Ghép trận 2 pha (`MatchmakingOverlay`) & Màn hình Loading % (`LoadingScreen.tscn`)
* Bấm **VÀO TRẬN** → thanh tìm trận nổi xuất hiện phía trên đếm số chiến binh (`X / 12`) → khi đủ `12/12`, popup xác nhận hiện 12 ô sẵn sàng đếm ngược `10s`.
* Bấm **SẴN SÀNG** → chuyển sang màn hình **Loading %** hiển thị toàn cảnh Map 720, mẹo chơi và thanh tiến trình `0% → 100%` trước khi vào Quảng Trường Trung Tâm.

![Màn hình Loading vào trận theo phần trăm trên nền toàn cảnh Map 720](Docs_BaoCao/images/loading_screen_map720.png)
*Hình 4.1. Màn hình tải trận `LoadingScreen.tscn` hiển thị tiến trình % và thông tin trận đấu*

### Bước 3 — Điều khiển chiến đấu trong trận (`PlaytestMap720.tscn`)

**Bảng 4.2. Bảng phím tắt điều khiển trong trận đấu**

| Phím / Chuột | Chức năng |
| :---: | :--- |
| **`W A S D` / Chuột phải** | Di chuyển nhân vật (`7.6 m/s`), giữ **`Shift`** chạy nước rút (`15 m/s`), tự chuyển animation `idle_breathe / idle_arcane / run / sprint`. |
| **`Space`** | Lướt nhanh (`Dash`, hồi chiêu `0.9s`), chặn va chạm chuẩn trước đá/tường. |
| **`Chuột trái (LMB)`** | Đánh thường (đập vỡ rương/thùng trong nhà, tấn công Bot/Quái, kích hoạt Lõi Aether). |
| **`Q` / `E` / `R`** | Tung 3 kỹ năng chủ động theo lớp tướng (có giảm hồi chiêu từ `CDR`). |
| **`F1` / `F2` / `F3` / `F4`** | Mua phôi & nâng cấp nhanh Zero-Stop 4 ô (**Vũ Khí / Giáp / Giày / Phụ Kiện**). |
| **Click ô vật phẩm / `Rã +xxxG`** | Trong bảng Loot góc phải: **bấm trực tiếp vào ô vật phẩm** để đổi/trang bị ngay; bấm **`Rã +xxxG`** hoặc **`⚡ Rã đồ yếu`** trên Hòm Xác địch để phân rã lấy Vàng. |
| **`1` – `6`** | Dùng nhanh 6 loại vật phẩm phụ trợ trên thanh Hotbar (Bình Máu, Bình Mana, Cuộn Tăng Tốc, Cuộn Giáp Ảo, Cuộn Chiến Thuật, Thuốc Ngụy Trang). |
| **`Tab`** | Mở/đóng Túi đồ trong trận (hiển thị 4 ô trang bị, balo, mô hình `MaleRoverMage` đang thở và đồ dưới đất). |
| **`M`** | Mở/đóng Bản đồ chiến thuật `720×720m` (Zoom, Pan, chuột phải đặt Ping). |
| **`I` / `X`** | Mở/đóng Bảng thống kê trận đấu & Nhật ký giao tranh. |
| **`ESC`** | Đang trong trận: mở Cài đặt (đổi đồ họa/điều khiển/thoát trận). **Khi hết trận:** thoát thẳng về Sảnh ngay lập tức. |

![Giao diện chiến đấu thực tế trên Map 720 sau tối ưu](Docs_BaoCao/images/gameplay_map720_after.png)
*Hình 4.2. Giao diện chiến đấu thực tế trên bản đồ Map 720 (HUD, Minimap, 4 thẻ Zero-Stop, Vòng bo, Bảng Loot)*

---

# CHƯƠNG 5: KIỂM THỬ VÀ THỬ NGHIỆM ỨNG DỤNG VỚI CÁC BỘ DỮ LIỆU

## 5.1. Công cụ và môi trường kiểm thử
* **Biên dịch tĩnh:** `dotnet build SurvivalHeroesFresh.csproj` (Roslyn C# `.NET 8.0`).
* **Kiểm thử tự động & Vật lý:** Script Godot headless (`test_grass_walk.gd`, `test_loading_screen.gd`).
* **Đo kiểm hiệu năng thực tế:** Script benchmark `bench_fps.gd` và `bench_quality.gd` trên máy thực **Windows 10/11 — AMD Radeon (TM) R5 M420 — OpenGL 3.3 Compatibility — `1366×768`**.

## 5.2. Các bộ dữ liệu thử nghiệm
1. **Bộ dữ liệu 1 — Mạch Aether (30 viên ngọc & 3 Lõi):** 6 dòng ngọc × 5 bậc `I–V`, giới hạn `MaxCircuitLevel = 60`, kiểm tra công thức cộng 1:1 và kích hoạt 3 Lõi (*Khiên Aether*, *Sét Dây Chuyền*, *Hỏa Bạo Nổ*).
2. **Bộ dữ liệu 2 — Rương phá hủy & 6 vật phẩm phụ trợ (`hybrid_items.json`):** Toàn bộ 252 rương/thùng/rào gỗ trên Map 720, tỷ lệ rơi đồ phân tầng theo loại rương, gộp stack Hotbar `[1–6]`, cơ chế đổi đồ trực tiếp & khóa chống rửa đồ khi Rã đồ.
3. **Bộ dữ liệu 3 — Địa hình, Vật lý & Ẩn thân Map 720:** `127.570` ô cỏ xanh đậm, gỡ `3.442` hộp collider bụi vô hình, bổ sung `12.453` collider đá + `1.926` collider thân cây, `106` công trình cắt mái và `DarkAvalonAtmosphere` (8 đèn đuốc + 10×10 cỏ 3D).
4. **Bộ dữ liệu 4 — Animation `MaleRoverMage` & Chế độ chơi:** 5 animation (`idle_breathe`, `idle_arcane`, `run`, `sprint`, `attack`), 3 chế độ `Solo/Duo/Squad`, ghép trận 2 pha và hậu trận `30s` cộng thưởng.
5. **Bộ dữ liệu 5 — 3 cấu hình đồ họa (`Low / Medium / High`):** Đo FPS, frame time (`ms`), `draw_calls` và `primitives` tại cùng góc nhìn Quảng Trường Trung Tâm.

## 5.3. Kết quả kiểm thử chức năng

**Bảng 5.1. Danh sách kịch bản và kết quả kiểm thử chức năng (`TC01–TC16`)**

| Mã TC | Hạng mục kiểm thử | Đầu vào / Thao tác | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
| :---: | :--- | :--- | :--- | :--- | :---: |
| **TC01** | Biên dịch mã nguồn C# | `dotnet build --no-restore` | 0 lỗi, 0 cảnh báo | `0 Error(s), 0 Warning(s)` | **PASS** |
| **TC02** | Khởi chạy từ Login & Offline | Nhấn F5 trong Godot | Mở `Login.tscn`, nạp Local JSON khi offline | Mở đúng `Login.tscn`, không lỗi | **PASS** |
| **TC03** | Ghép trận 2 pha & Loading % | Chọn `Solo` → Vào trận → Sẵn sàng | Thanh Searching → Popup 12 ô 10s → Loading `0%→100%` | Chuyển mượt vào `PlaytestMap720` | **PASS** |
| **TC04** | Chế độ Solo ẩn bảng đồng đội | Vào trận chế độ `Solo` | 0 đồng đội AI, ẩn `_squadRoot` | Chỉ có Player, ẩn panel đồng đội | **PASS** |
| **TC05** | Di chuyển & Ẩn thân trong cỏ | Hero đi vào vùng cỏ xanh đậm | Đi qua tự do, bật Stealth (`alpha=0.42`) | Đi xuyên bụi mượt, kích hoạt Stealth | **PASS** |
| **TC06** | Va chạm tảng đá & gốc cây | Hero đi bộ / lướt vào đá & gốc cây | Bị chặn chính xác, không đi/lướt xuyên | `12.453` đá & `1.926` gốc cây chặn chuẩn | **PASS** |
| **TC07** | Đập vỡ rương/thùng rơi đồ | Đánh LMB / Q / E / R vào rương, thùng trong nhà | Rung nảy, vỡ tung, ẩn & tắt collider, rơi đồ trên sàn | Rương/thùng vỡ và nảy đồ chuẩn độ cao sàn | **PASS** |
| **TC08** | Rơi đủ 6 vật phẩm phụ trợ & Giáp ảo | Mở rương → bấm phím `1–6` dùng Bình Máu/Mana/Giáp Ảo | Tự gộp Hotbar `[1–6]`, hồi HP/MP, hiện vòng Giáp Ảo trên cầu | Hoạt động đủ 6 loại, cầu HP/MP hiện `+<Giáp Ảo>` | **PASS** |
| **TC09** | Đổi đồ trực tiếp & Rã đồ Hòm Xác | Bấm trực tiếp vào ô vật phẩm / bấm `Rã +xxxG` | Không còn nút Đổi; bấm ô đổi ngay; nút Rã cộng đúng Vàng | Phản hồi ngay lập tức, không còn lỗi hủy nút 60Hz | **PASS** |
| **TC10** | Bộ 5 Animation `MaleRoverMage` | Đứng yên, chạy WASD, giữ Shift, đánh LMB/Q/E/R | Luân phiên 2 dáng thở phập phồng ngực, chạy/nước rút/đánh | Cả 5 animation chuyển tiếp mượt mà | **PASS** |
| **TC11** | Túi đồ `[Tab]` 4 ô trang bị | Mở `[Tab]` & nâng cấp `F1–F4` | Hiển thị đúng 4 ô tương ứng (Vũ Khí, Phụ Kiện, Giáp, Giày) | Đồng bộ tức thì với `HybridInventory` | **PASS** |
| **TC12** | Cân bằng Mạch Aether 1:1 + 3 Lõi | Lắp ngọc & đổi lần lượt 3 Lõi vào trận | Cộng đúng 1:1; Khiên/Sét/Hỏa kích hoạt đúng điều kiện | Khớp 100% chỉ số và VFX trong trận | **PASS** |
| **TC13** | Khí quyển Dark Avalon | Vào trận Map 720, đổi mức đồ họa | Ánh trăng, 8 đèn đuốc gần camera, cỏ 3D chân tường | Hiển thị đẹp, tự điều chỉnh theo cấu hình | **PASS** |
| **TC14** | Kết trận 30s & phím `ESC` | Đạt TOP #1 hoặc tử trận | Đếm ngược 30s tự về Sảnh; bấm `ESC` thoát ngay | Đếm ngược mượt, `ESC` về `Lobby.tscn` tức thì | **PASS** |
| **TC15** | Cộng thưởng Vàng/EXP/Token sau trận | Hoàn thành trận → về Sảnh | Vàng, Token, EXP/Level tăng đúng & lưu `user://` | Đồng bộ chuẩn trên `PlayerProfileState` | **PASS** |
| **TC16** | Đổi 3 mức đồ họa tức thì | Mở `ESC` → Cài đặt → Low/Med/High | Áp dụng scale 3D & bóng đổ ngay, HUD 2D nét 100% | FPS tăng rõ rệt ngay khi đổi mức | **PASS** |

## 5.4. Kết quả thử nghiệm hiệu năng (Benchmark FPS thực tế)

**Bảng 5.2. Đối chiếu hiệu năng trước và sau tối ưu trên GPU AMD Radeon R5 M420 (`1366×768`)**

| Giai đoạn / Mức đồ họa | Độ phân giải 3D | Bóng đổ | Draw calls | Số tam giác / frame | Frame time | FPS trung bình | Mức cải thiện |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Trước tối ưu (Gốc)** | 100% | 4 cascades (`95m`) | `787` | `21.690.067` | `317.7 ms` | **`3.1 FPS`** | Baseline (`1.0×`) |
| **Sau tối ưu — Mức Cao** | 100% | 1 pass Orthogonal (`58m`) | `459` | `323.800` | `27.9 ms` | **`35.8 FPS`** | **Tăng `11.5×`** |
| **Sau tối ưu — Mức Trung bình** | 85% | 1 pass Orthogonal (`42m`) | `289` | `159.597` | `29.7 ms` | **`33.7 FPS`** | **Tăng `10.9×`** |
| **Sau tối ưu — Mức Thấp** | 72% | Tắt bóng đổ | **`143`** | **`159.597`** | **`22.3 ms`** | **`44.8–45 FPS`** | **Tăng `14.5×`** |

![Ảnh chụp kiểm chứng chế độ đồ họa Thấp đạt 45 FPS](Docs_BaoCao/images/gameplay_map720_low_fps.png)
*Hình 5.1. Kiểm chứng trực quan chế độ Đồ họa Thấp: giảm 81.8% draw calls, đạt ~45 FPS trong khi HUD 2D giữ nguyên độ nét 100%*

---

# KẾT LUẬN VÀ HƯỚNG PHÁT TRIỂN

## 1. Kết quả đạt được
Đồ án đã hoàn thành toàn diện từ phân tích mô hình hóa chuẩn **UML 2.5** (Use Case, Class, Activity, Sequence, State Machine, Component, Deployment) đến hiện thực sản phẩm **Survival Heroes 3D** trên Godot 4.7.2 Mono:
* Khép kín hoàn chỉnh vòng lặp người chơi: **Đăng nhập → Sảnh (khung vàng Dark Avalon) → Chuẩn bị (Tướng, Mạch Aether 30 ngọc & 3 Lõi, Shop, Kho) → Ghép trận 2 pha → Màn hình Loading % → Chiến đấu Sinh tồn Map 720 (Khí quyển Dark Avalon, 252 rương phá hủy rơi trang bị + 6 phụ trợ, đổi/rã đồ trực tiếp, 5 animation `MaleRoverMage`, ẩn thân bụi cỏ, vật lý đá/cây chuẩn) → Hậu trận 30s & Cộng thưởng về Sảnh**.
* Tối ưu kiến trúc theo nguyên lý SOLID & 9 Design Patterns, dọn sạch mã nguồn dư thừa, biên dịch C# đạt **`0 Error, 0 Warning`**.
* Cải thiện hiệu năng đồ họa 3D từ **`3.1 FPS` lên `35.8–45 FPS`** (giảm `98.5%` số tam giác và `81.8%` draw calls), chạy mượt ngay trên phần cứng GPU phổ thông đời cũ.

## 2. Hạn chế của đề tài
* Chưa tích hợp đầy đủ bộ tài nguyên âm thanh (nhạc nền BGM theo vùng và hiệu ứng SFX cho từng kỹ năng).
* Mô hình 3D hoàn chỉnh kèm 5 animation hiện mới có cho lớp Pháp Sư (`MaleRoverMage.tscn`); 3 lớp tướng còn lại và AI Bot vẫn dùng chung mô hình hoặc khối hình học cơ bản.
* Hệ thống mạng `GodotPhotonService` đã sẵn sàng ở tầng hạ tầng nhưng chưa đồng bộ trạng thái PvP nhiều người chơi thật qua Internet.

## 3. Hướng phát triển
1. Xây dựng phân hệ quản lý âm thanh (`AudioManager` Singleton) với nhạc nền thích ứng theo pha Vòng bo và SFX chi tiết cho từng đòn đánh, phá rương, nâng cấp và chiến thắng.
2. Mở rộng mô hình 3D + animation riêng biệt cho 3 lớp tướng Chiến Binh, Sát Thủ, Xạ Thủ và toàn bộ AI Bot.
3. Kết nối đồng bộ trạng thái trận đấu qua `GodotPhotonService` để hỗ trợ thi đấu Multiplayer PvP trực tuyến 12–48 người chơi.

---

# TÀI LIỆU THAM KHẢO

1. **Craig Larman** (2004), *Applying UML and Patterns: An Introduction to Object-Oriented Analysis and Design and Iterative Development* (3rd Edition), Prentice Hall.
2. **Erich Gamma, Richard Helm, Ralph Johnson, John Vlissides** (1994), *Design Patterns: Elements of Reusable Object-Oriented Software*, Addison-Wesley.
3. **Robert Nystrom** (2014), *Game Programming Patterns*, Genever Benning.
4. **Martin Fowler** (2002), *Patterns of Enterprise Application Architecture*, Addison-Wesley.
5. **OMG** (2017), *Unified Modeling Language (UML) Specification Version 2.5.1*, Object Management Group.
6. **Godot Engine Documentation** (2026), *Godot 4.7 Mono / C# Scripting, 3D Optimization, MultiMesh & GLSL Shaders*, `https://docs.godotengine.org/`.
7. **Talo Game Services Documentation** (2026), *Godot Plugin — Player Authentication, Cloud Saves & Events*, `https://docs.trytalo.com/`.
8. **Photon Engine Documentation** (2026), *Photon Realtime C# SDK & LoadBalancing API*, `https://doc.photonengine.com/`.
