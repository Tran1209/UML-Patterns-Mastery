# BÁO CÁO ĐỒ ÁN MÔN HỌC

**TRƯỜNG ĐẠI HỌC XÂY DỰNG HÀ NỘI (HUCE)**  
**KHOA CÔNG NGHỆ THÔNG TIN**

---

## ĐỀ TÀI:
# PHÂN TÍCH, THIẾT KẾ VÀ XÂY DỰNG TRÒ CHƠI ĐẤU TRƯỜNG SINH TỒN 3D "SURVIVAL HEROES 3D" ÁP DỤNG UML VÀ MẪU THIẾT KẾ (DESIGN PATTERNS)

* **Học phần:** Lập trình Hướng đối tượng / Phân tích Thiết kế Hệ thống Hướng đối tượng
* **Nhóm thực hiện:** Nhóm 1 (Trung Kiên, Duy Nam, Nguyễn Đức Huy, Đức Anh, Huy Hoàng)
* **Kho mã nguồn:** `https://github.com/Tran1209/UML-Patterns-Mastery` (nhánh `Kien`)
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
7. [CHƯƠNG 6: KẾT LUẬN VÀ HƯỚNG PHÁT TRIỂN](#chương-6-kết-luận-và-hướng-phát-triển)
8. [TÀI LIỆU THAM KHẢO](#tài-liệu-tham-khảo)

---

## DANH MỤC HÌNH ẢNH & BIỂU ĐỒ UML
* **Hình 2.1:** Biểu đồ Ca sử dụng tổng thể (Use Case Diagram)
* **Hình 2.2:** Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân & Vòng bo (Class Diagram)
* **Hình 2.3:** Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, Giao diện UI & Dịch vụ Backend (Class Diagram)
* **Hình 2.4:** Biểu đồ Hoạt động vòng đời một phiên chơi hoàn chỉnh (Activity Diagram)
* **Hình 2.5:** Biểu đồ Hoạt động cây quyết định AI Bot trong `HybridCombatant3D` (Activity Diagram)
* **Hình 2.6:** Biểu đồ Tuần tự Đăng nhập & Đồng bộ Cloud Save (Sequence Diagram)
* **Hình 2.7:** Biểu đồ Tuần tự Vào trận qua Màn hình Loading % & Khởi tạo Map 720 (Sequence Diagram)
* **Hình 2.8:** Biểu đồ Tuần tự Chiến đấu, Kích hoạt Lõi Mạch Aether, Ẩn thân & Phá rương rơi đồ (Sequence Diagram)
* **Hình 2.9:** Biểu đồ Tuần tự Nâng cấp Trang bị Zero-Stop (`F1–F4`) & Nhận thưởng sau trận về Sảnh (Sequence Diagram)
* **Hình 2.10:** Biểu đồ Trạng thái điều hướng màn hình UI (State Machine Diagram)
* **Hình 2.11:** Biểu đồ Trạng thái Ẩn thân bụi cỏ `BushStealthSystem` (State Machine Diagram)
* **Hình 2.12:** Biểu đồ Trạng thái Vòng bo `HybridSafeZone3D` (State Machine Diagram)
* **Hình 3.1:** Biểu đồ Gói và phụ thuộc kiến trúc (Package Diagram)
* **Hình 3.2:** Biểu đồ Thành phần hệ thống (Component Diagram)
* **Hình 3.3:** Biểu đồ Triển khai hệ thống (Deployment Diagram)
* **Hình 4.1:** Ảnh chụp thực tế Màn hình Loading tiến trình `%` trên nền Map 720
* **Hình 4.2:** Ảnh chụp thực tế Giao diện chiến đấu Map 720 (Độ phân giải 100% — `~36 FPS`)
* **Hình 5.1:** Ảnh chụp kiểm chứng hiệu năng chế độ Đồ họa Thấp (`~45 FPS` trên GPU tích hợp/đời cũ)

---

## LỜI MỞ ĐẦU

### 1. Lý do chọn đề tài
Trong phát triển phần mềm hiện đại, trò chơi hành động thời gian thực 3D thuộc nhóm bài toán có độ phức tạp kiến trúc cao vì phải xử lý đồng thời nhiều tác nhân tương tác liên tục (người chơi, trí tuệ nhân tạo AI Bot, quái rừng, vật phẩm, địa hình 3D, vòng bo thu hẹp), quản lý vòng lặp meta-game (tài khoản, hồ sơ, bảng ngọc, cửa hàng, túi đồ) và đảm bảo hiệu năng khung hình ổn định trên phần cứng phổ thông.

Việc lựa chọn đề tài **Survival Heroes 3D** — trò chơi kết hợp thể loại **MOBA** (góc nhìn isometric `-55°`, bộ kỹ năng `Q/E/R`, ẩn thân bụi cỏ, bảng ngọc Mạch Aether) và **Battle Royale** (bản đồ lớn `720×720m`, phá rương tìm đồ, Hòm Thính Đỏ, Hòm Xác, Vòng bo sinh tồn) — cho phép nhóm áp dụng trọn vẹn quy trình **Phân tích & Thiết kế Hướng đối tượng (OOAD)** bằng ngôn ngữ mô hình hóa chuẩn **UML 2.5**, nguyên lý **SOLID**, và các **Design Patterns** thực tiễn.

### 2. Mục tiêu và phạm vi nghiên cứu
* **Mục tiêu tổng quát:** Phân tích, thiết kế bài bản bằng hệ thống biểu đồ UML đầy đủ và hiện thực thành công sản phẩm game 3D chạy mượt, khép kín vòng lặp chơi từ Đăng nhập → Sảnh → Chuẩn bị → Tải trận (`%`) → Chiến đấu sinh tồn → Hậu trận 30s & Nhận thưởng về Sảnh.
* **Phạm vi đối tượng sử dụng:** Người chơi cuối (PC Windows) và hệ thống tác nhân máy (AI Bot, Quái rừng, Talo Cloud Backend).
* **Phạm vi kỹ thuật:** Godot Engine `4.7.2 Mono`, C# `.NET 8.0`, GDScript, OpenGL 3.3 Compatibility, Jolt Physics 3D, lưu trữ JSON cục bộ (`user://`) kết hợp Talo Cloud Saves.

---

# CHƯƠNG 1: PHÁT BIỂU VÀ MÔ TẢ BÀI TOÁN

## 1.1. Mô tả tổng quan bài toán
**Survival Heroes 3D** đưa người chơi vào chiến trường **Đấu Trường Cổ Solmourne** rộng `720 × 720 mét` (`518.400 m²`) gồm 6 vùng địa sinh học (Nhà Giam, Bộ Lạc, Quảng Trường Trung Tâm, Giáo Đường Huyết Sắc, Tàng Kim Trấn, Hầm Mộ), 22 điểm địa danh (POI), 106 công trình có cơ chế tự động cắt mái khi bước vào trong nhà, và 252 rương/thùng phá hủy.

Người chơi có thể thi đấu ở 3 chế độ: **Đơn (Solo — 1 người)**, **Đôi (Duo — 2 người)** hoặc **Đội 4 (Squad — 4 người)** chống lại 11 AI Bot đối thủ và hệ thống Quái rừng. Mục tiêu tối thượng là thu thập vàng/trang bị, nâng cấp sức mạnh theo cơ chế **Zero-Stop (`F1–F4`)**, tận dụng địa hình **bụi cỏ xanh đậm để ẩn thân**, di chuyển vào vùng an toàn của **Vòng bo thu hẹp** và trở thành đội/cá nhân sống sót cuối cùng (**TOP #1**).

## 1.2. Xác định các tác nhân (Actors)

**Bảng 1.1. Danh sách tác nhân của hệ thống Survival Heroes 3D**

| STT | Tác nhân | Loại | Vai trò và tương tác chính |
| :-: | :--- | :--- | :--- |
| 1 | **Người chơi (`Player`)** | Tác nhân chính | Đăng nhập/Đăng ký, chọn tướng, lắp/ghép ngọc Mạch Aether, mua sắm/đấu giá, chỉnh cài đặt đồ họa & điều khiển, vào trận, di chuyển, ẩn thân, tung chiêu, nhặt đồ, nâng cấp trang bị và nhận thưởng sau trận. |
| 2 | **AI Bot & Quái Rừng (`AI Combatant`)** | Tác nhân hệ thống | Tự chủ di chuyển, chạy vòng bo, đánh rương nhặt đồ, tự mua/nâng cấp trang bị 4 ô, giao tranh theo tầm nhìn ẩn thân, hỗ trợ đồng đội (Duo/Squad) và hồi sinh quái rừng định kỳ. |
| 3 | **Talo Cloud Backend (`Talo Service`)** | Hệ thống ngoài | Xác thực tài khoản (Login/Register/Reset Password), lưu trữ đám mây (`aether_circuit`, `inventory_data`), đồng bộ thuộc tính hồ sơ (Gold, Token, Level, EXP) và ghi nhận sự kiện phân tích (Analytics). |
| 4 | **Lưu trữ cục bộ (`Local Storage - user://`)** | Hệ thống ngoài | Lưu trữ dự phòng JSON cục bộ (`player_profile_local.json`, `aether_circuit_local.json`, `inventory_local.json`, `hero_select_local.json`, `game_settings_local.json`) đảm bảo trải nghiệm liền mạch cả khi Offline. |

## 1.3. Dữ liệu cần quản lý

**Bảng 1.2. Phân loại dữ liệu cốt lõi theo miền nghiệp vụ**

| Miền nghiệp vụ | Lớp/Tệp quản lý | Dữ liệu chính |
| :--- | :--- | :--- |
| **Tài khoản & Hồ sơ** | `PlayerProfileState`, `user://player_profile_local.json` | `Identifier`, `DisplayName`, `Level`, `ExpPercent`, `Gold`, `Diamonds`, `Tokens`, trạng thái đồng bộ Cloud. |
| **Tướng & Chế độ chơi** | `HeroSelectState`, `GameSettings`, `user://game_settings_local.json` | 4 lớp tướng (`Warrior`, `Mage`, `Assassin`, `Archer`), tên nhân vật, `MatchMode` (`Solo/Duo/Squad`), `MovementControlMode`, `GraphicsQualityPreset` (`Low/Medium/High`). |
| **Mạch Aether (Bảng ngọc)** | `AetherCircuitState`, `user://aether_circuit_local.json` | 30 viên ngọc (6 dòng × 5 bậc `I–V`), 3 Lõi (`Sét Dây Chuyền`, `Hỏa Bạo Nổ`, `Khiên Aether`), 3 trang ngọc 12 ô (`MaxCircuitLevel = 60`), kho ngọc. |
| **Cửa hàng & Kho Meta** | `ShopMarketState`, `InventoryState`, `user://inventory_local.json` | Danh mục ưu đãi, Rương bí ẩn, Đổi Token, Sàn Đấu giá (`AuctionListing`), 3 ô thắt lưng `[F][G][C]`. |
| **Trang bị Hybrid trong trận** | `HybridItemDatabase`, `assets/data/hybrid_items.json`, `HybridInventory` | 4 ô trang bị (`WEAPON`, `ARMOR`, `BOOTS`, `ACCESSORY`), cây tiến hóa Tier `1 → 4+`, chỉ số thích ứng `ADAPTIVE_POWER` (`1.0` Vật lý / `1.75` Phép), nội tại (`ActivePassives`). |
| **Bản đồ & Chiến đấu 3D** | `Map720.tscn`, `assets/maps/map720/*`, `MatchTelemetryState` | Heightmap, Road mask, Region mask, Ground layout mask (`512×512` lưới ẩn thân), 252 rương phá hủy, vị trí vòng bo, danh sách radar blips, bảng thống kê trận. |

## 1.4. Các quy tắc nghiệp vụ quan trọng

**Bảng 1.3. Quy tắc nghiệp vụ cốt lõi của trò chơi**

| Mã QT | Tên quy tắc | Mô tả chi tiết |
| :---: | :--- | :--- |
| **BR01** | **Công thức giảm sát thương theo giáp** | Sát thương thực nhận tính theo công thức MOBA chuẩn với hằng số $K = 100$: $D_{final} = D_{raw} \times \frac{100}{100 + Def_{eff}}$, trong đó $Def_{eff} = Def \times (1 - Pen_{\%}) - Pen_{flat}$. |
| **BR02** | **Cân bằng Mạch Aether 1:1 & 3 Lõi** | 6 chỉ số từ 12 ô ngọc (`MAX_HP`, `ATTACK`, `MAGIC_POWER`, `CRIT_RATE`, `CDR`, `MOVE_SPEED`) áp dụng trực tiếp 1:1 vào trận (trần `CDR <= 45%`, `CRIT_RATE <= 100%`). Lõi kích hoạt trực tiếp khi giao tranh: *Khiên Aether* (+15% MaxHP giáp mỗi 12s), *Sét Dây Chuyền* (đánh thường lan 2 mục tiêu `≤ 7.5m`), *Hỏa Bạo Nổ* (chí mạng nổ AoE `3.4m`). |
| **BR03** | **Ẩn thân trong bụi cỏ xanh đậm** | Nhân vật đứng trên ô cỏ (`GrassMask >= 0.45`, không thuộc đường đi/nội thất) sẽ ở trạng thái ẩn thân (`Hidden` với địch, `SemiTransparent alpha=0.42` với bản thân/đồng đội). Bị lộ hình khi có địch cùng cụm bụi (`≤ 24m`) hoặc khi bắn từ trong bụi (lộ `3.0s`). |
| **BR04** | **Đồng đội theo chế độ chơi** | Chế độ `Solo` sinh `0` đồng đội và tự ẩn bảng Squad trên HUD; `Duo` sinh `1` đồng đội AI; `Squad` sinh `3` đồng đội AI cùng Team 1. |
| **BR05** | **Nâng cấp Zero-Stop (`F1–F4`)** | Người chơi mua phôi cơ bản hoặc nâng cấp/đổi nhánh 4 ô trang bị ngay khi đang di chuyển; hệ thống tự quy đổi `ADAPTIVE_POWER` theo hệ Vật lý/Phép của tướng. |
| **BR06** | **Hậu trận 30 giây & Thưởng về Sảnh** | Khi đạt **TOP #1** hoặc tử trận, hệ thống tự cộng thưởng **Vàng + Token + % EXP** (tự lên cấp khi đủ `100%`) vào `PlayerProfileState` và đồng bộ lên Talo; giữ người chơi trong map `30s` trước khi tự về Sảnh (hoặc nhấn `ESC` để thoát ngay). |

## 1.5. Yêu cầu chức năng và yêu cầu phi chức năng

**Bảng 1.4. Yêu cầu phi chức năng (FURPS+)**

| Nhóm | Yêu cầu cụ thể | Chỉ tiêu kiểm chứng |
| :--- | :--- | :--- |
| **Hiệu năng (Performance)** | Vận hành mượt trên máy cấu hình phổ thông/GPU yếu (AMD Radeon R5 M420, OpenGL 3.3). | Đạt `≥ 33 FPS` ở mức đồ họa Trung bình (`85% 3D`) và `≥ 44 FPS` ở mức Thấp (`72% 3D`, tắt bóng); số tam giác/khung hình `< 350.000`. |
| **Khả năng sử dụng (Usability)** | Giao diện tiếng Việt rõ ràng, có màn hình tải trận theo `%`, mẹo chơi, chuyển đổi Chuột/WASD & 3 mức đồ họa tức thì. | Không đơ màn hình khi bấm Vào trận; thay đổi đồ họa trong `SettingsOverlay` áp dụng ngay không cần khởi động lại. |
| **Độ tin cậy (Reliability)** | Tự động dự phòng dữ liệu Offline khi không có mạng hoặc chưa cấu hình Talo Key. | `0` lỗi crash/exception trong console runtime; lưu/nạp JSON an toàn. |
| **Khả năng bảo trì (Maintainability)** | Tách bạch lớp UI, Gameplay, Core State và Services; áp dụng SOLID & Design Patterns. | Biên dịch C# `0 Warning(s), 0 Error(s)`; không còn mã nguồn gameplay cũ dư thừa. |

---

# CHƯƠNG 2: PHÂN TÍCH HỆ THỐNG BẰNG CÁC BIỂU ĐỒ UML

## 2.1. Biểu đồ Ca sử dụng (Use Case Diagram)

### 2.1.1. Biểu đồ Use Case tổng thể

```mermaid
flowchart LR
    Player(["Actor: Player"])
    AI(["Actor: AI Bot / Quái Rừng"])
    Talo(["Actor: Talo Cloud Backend"])
    Local(["Actor: Local JSON Storage"])

    subgraph SYS["Hệ thống Survival Heroes 3D"]
        subgraph AUTH["Phân hệ Xác thực & Hồ sơ"]
            UC01(["UC01: Đăng nhập"])
            UC02(["UC02: Đăng ký"])
            UC03(["UC03: Quên mật khẩu"])
            UC04(["UC04: Đồng bộ Cloud / Local Save"])
            UC05(["UC05: Cài đặt Điều khiển & Đồ họa FPS"])
        end

        subgraph META["Phân hệ Sảnh & Chuẩn bị"]
            UC06(["UC06: Chọn chế độ Solo / Duo / Squad"])
            UC07(["UC07: Chọn Tướng & Đặt tên"])
            UC08(["UC08: Quản lý Mạch Aether & Ghép ngọc"])
            UC09(["UC09: Quản lý Kho đồ Meta & Thắt lưng"])
            UC10(["UC10: Cửa hàng / Mở rương / Đấu giá"])
        end

        subgraph MATCH["Phân hệ Chiến đấu Sinh tồn Map 720"]
            UC11(["UC11: Tải trận Loading % & Di chuyển 3D"])
            UC12(["UC12: Tấn công & Tung kỹ năng Q / E / R"])
            UC13(["UC13: Ẩn thân bụi cỏ Stealth"])
            UC14(["UC14: Phá rương & Nhặt Loot / Thính / Hòm xác"])
            UC15(["UC15: Nâng cấp Trang bị Zero-Stop F1-F4"])
            UC16(["UC16: Dùng vật phẩm Hotbar 1-6"])
            UC17(["UC17: Xem Minimap / Bản đồ M / Thống kê"])
            UC18(["UC18: Sinh tồn Vòng bo & Nhận thưởng về Sảnh"])
        end
    end

    Player --> UC01
    Player --> UC05
    Player --> UC06
    Player --> UC07
    Player --> UC08
    Player --> UC09
    Player --> UC10
    Player --> UC11
    Player --> UC12
    Player --> UC13
    Player --> UC14
    Player --> UC15
    Player --> UC16
    Player --> UC17
    Player --> UC18

    UC02 -. "<<extend>>" .-> UC01
    UC03 -. "<<extend>>" .-> UC01
    UC01 -. "<<include>>" .-> UC04
    UC08 -. "<<include>>" .-> UC04
    UC09 -. "<<include>>" .-> UC04
    UC18 -. "<<include>>" .-> UC04

    AI --> UC12
    AI --> UC13
    AI --> UC14
    AI --> UC15
    AI --> UC18

    UC01 --> Talo
    UC04 --> Talo
    UC04 --> Local
    UC05 --> Local
```
*Hình 2.1. Biểu đồ Ca sử dụng tổng thể (Use Case Diagram) hệ thống Survival Heroes 3D*

### 2.1.2. Đặc tả chi tiết các Ca sử dụng cốt lõi

**Bảng 2.1. Đặc tả Use Case UC01 — Đăng nhập & Đồng bộ dữ liệu**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC01` — Đăng nhập & Đồng bộ Cloud/Local Save |
| **Tác nhân** | `Player` (chính), `Talo Cloud Backend`, `Local Storage` |
| **Tiền điều kiện** | Ứng dụng đang ở màn hình `Login.tscn`. |
| **Luồng chính** | 1. Người chơi nhập tài khoản & mật khẩu, bấm **Đăng nhập**.<br>2. `LoginController` gọi `TaloService.LoginAsync()` qua cầu nối `talo_auth_bridge.gd`.<br>3. Talo xác thực thành công → cập nhật `PlayerProfileState`.<br>4. `CloudSaveCoordinator` đồng bộ dữ liệu Mạch Aether và Kho đồ từ Cloud (hoặc đọc dự phòng từ `user://*.json`).<br>5. Hệ thống chuyển sang màn hình `Lobby.tscn`. |
| **Luồng ngoại lệ** | Sai thông tin hoặc lỗi mạng → hiển thị Toast báo lỗi; nếu chưa cấu hình Talo Key cho phép vào chế độ Offline và nạp file cục bộ. |
| **Hậu điều kiện** | Hồ sơ người chơi, tiền tệ, bảng ngọc và cài đặt sẵn sàng tại Sảnh chính. |

**Bảng 2.2. Đặc tả Use Case UC12 & UC13 — Chiến đấu, Kích hoạt Lõi Aether & Ẩn thân bụi cỏ**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC12 / UC13` — Chiến đấu, Lõi Mạch Aether & Ẩn thân bụi cỏ |
| **Tác nhân** | `Player`, `AI Combatant` |
| **Tiền điều kiện** | Trận đấu `PlaytestMap720.tscn` đang diễn ra (`!_playerDead && !_matchEnded`). |
| **Luồng chính** | 1. Người chơi đứng trong cỏ xanh đậm → `BushStealthSystem` gán `BushPatchId > 0`, chuyển địch thấy thành `Hidden` và bản thân bán trong suốt (`alpha = 0.42`).<br>2. Người chơi nhấn `LMB` hoặc `Q/E/R` → `HybridMatchDirector` kiểm tra hồi chiêu (đã trừ `CDR`), MP và tạo `HybridProjectile3D` (Bolt/AoE).<br>3. Đạn chạm mục tiêu `IHybridCombatTarget` → tính sát thương giảm giáp (`CalcMitigatedDamage`).<br>4. Nếu tấn công từ bụi cỏ → `NotifyCombatHit` làm lộ người bắn với đội nạn nhân trong `3.0s`.<br>5. Nếu thỏa điều kiện Lõi Mạch Aether (`Sét Dây Chuyền` khi đánh thường, `Hỏa Bạo Nổ` khi chí mạng) → kích hoạt sát thương lan/nổ kèm hiệu ứng VFX.<br>6. Nếu mục tiêu là Rương (`HybridDestructibleProp`) bị phá vỡ → rơi `HybridLootContainer3D`; nếu là Bot bị hạ → rơi `DeathBox`, cộng Kill/Vàng/EXP và kiểm tra thắng `TOP #1`. |
| **Hậu điều kiện** | Máu/Giáp/Vị trí/Loot và bảng Kill Feed được cập nhật đồng bộ trên HUD. |

**Bảng 2.3. Đặc tả Use Case UC15 & UC18 — Nâng cấp Zero-Stop, Kết trận 30s & Thưởng về Sảnh**

| Thành phần | Nội dung đặc tả |
| :--- | :--- |
| **Mã / Tên Use Case** | `UC15 / UC18` — Nâng cấp Zero-Stop (`F1–F4`) & Kết thúc trận thưởng về Sảnh |
| **Tác nhân** | `Player`, `Talo Cloud Backend`, `Local Storage` |
| **Luồng chính** | 1. Trong trận, người chơi nhấn `F1–F4` trên `HybridZeroStopOverlay` để mua/nâng cấp/đổi nhánh 4 ô trang bị (`WEAPON`, `ARMOR`, `BOOTS`, `ACCESSORY`).<br>2. `HybridInventory` trừ vàng trong trận, tra `HybridItemDatabase`, tính lại chỉ số và phát sự kiện cập nhật HUD & túi đồ `[Tab]` (4 ô tương ứng).<br>3. Khi đạt `TOP #1` hoặc tử trận, `HybridMatchDirector.GrantEndOfMatchRewards()` tính thưởng **Vàng + Token + % EXP**, cộng vào `PlayerProfileState`, lưu cục bộ và đồng bộ lên `TaloService`.<br>4. `ArenaHud` hiển thị banner kết quả + phần thưởng + đếm ngược `30s` (không khóa di chuyển).<br>5. Hết `30s` hoặc khi người chơi bấm `ESC`, `ArenaHudHost` chuyển về `Lobby.tscn` với số dư Vàng/Token/Level mới. |

---

## 2.2. Biểu đồ Lớp (Class Diagram)

### 2.2.1. Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân & Vòng bo

```mermaid
classDiagram
    class IHybridCombatTarget {
        <<interface>>
        +int FighterId
        +int TeamId
        +string DisplayName
        +bool IsAlive
        +bool IsInBush
        +int BushPatchId
        +float CurrentHp
        +float MaxHp
        +Vector3 WorldPosition
        +HybridInventory Inventory
        +ReceiveDamage(rawDmg, isMagic, attacker, ...) void
        +ReceiveTrueDamage(rawDmg, reason) void
        +HealTarget(amount) void
        +ApplySlow(factor, duration) void
    }

    class HybridMatchDirector {
        +HybridInventory Inventory
        +HybridSafeZone3D SafeZone
        +HybridLootContainer3D ActiveContainer
        +float[] SkillCooldowns
        +bool IsInputBlocked
        -string _activeAetherCoreId
        -bool _matchRewardsGranted
        +StartNewMatch() void
        +PerformPlayerBasicAttack() void
        +CastPlayerSkill(slotIdx) bool
        +SpawnBolt(...) void
        +SpawnAoe(...) void
        +SpawnAirdrop(pos) void
        +NotifyCombatHit(attacker, victim, fromBush) void
        -TriggerAetherCoreOnHit(victim) void
        -GrantEndOfMatchRewards(victory, rank) void
    }

    class HybridCombatant3D {
        +HeroClassType HeroClass
        +bool IsMonster
        +float Shield
        +int Kills
        +Vector3 HomePosition
        +Initialize(...) void
        -ProcessAi(dt) Vector3
        -AiSpendGoldAndLootNearby() void
    }

    class HybridDestructibleProp {
        +DestructiblePropKind Kind
        +string LootTier
        +float HitRadius
        +bool IsBroken
        +ResetProp() void
    }

    class HybridInventory {
        +int Gold
        +bool UseAetherCircuitBonuses
        +HashSet~string~ ActivePassives
        +BuyBaseItem(category) bool
        +UpgradeSlot(category, targetId) bool
        +SwitchBranch(category, siblingId) bool
        +RecalculateStats() void
        +GetStat(statName, fallback) float
        +CalcMitigatedDamage(raw, def, flatPen, pctPen) float
    }

    class HybridItemDatabase {
        <<singleton>>
        +string[] SlotOrder
        +EnsureLoaded() void
        +GetItem(itemId) HybridItemDefinition
        +GetBranchSiblings(itemId) List~string~
    }

    class HybridItemInstance {
        +string Uid
        +string ItemId
        +int StackCount
        +GetData() HybridItemDefinition
    }

    class BushStealthSystem {
        +int GridSize
        +float SameBushRevealMaxDist
        +float HitRevealDurationSec
        +BuildFromScene(tree, halfExtent) void
        +GetBushPatchId(pos) int
        +NotifyCombatHit(attacker, victim, fromBush) void
        +GetVisibilityForLocalPlayer(...) CombatantVisibilityMode
    }

    class HybridSafeZone3D {
        +int CurrentCircle
        +float CurrentRadius
        +bool IsShrinking
        +float DamagePerSecond
        +Configure(halfExtent, provider) void
        +ResetZone() void
        +IsOutside(pos) bool
    }

    class HybridLootContainer3D {
        +HybridLootSourceType SourceType
        +int StoredGold
        +List~HybridItemInstance~ LootItems
        +SwapItem(uid, looter) bool
        +TrySalvage(uid, looter) int
        +SalvageAllInferior(looter) int
    }

    class HybridProjectile3D {
        +SetupBolt(...) void
        +SetupAoe(...) void
    }

    class Map720PlaytestController {
        <<gdscript>>
        +CharacterBody3D hero
        +Camera3D moba_cam
        +float dynamic_walk_speed
        +trigger_dash() void
        +teleport_hero_to(xz) void
        +apply_stealth_visual_state(...) void
        -_optimize_map_for_performance() void
        -_chunk_large_multimeshes(cell_size) void
    }

    IHybridCombatTarget <|.. HybridMatchDirector
    IHybridCombatTarget <|.. HybridCombatant3D
    IHybridCombatTarget <|.. HybridDestructibleProp
    HybridMatchDirector *-- HybridInventory
    HybridMatchDirector *-- HybridSafeZone3D
    HybridMatchDirector *-- BushStealthSystem
    HybridMatchDirector *-- "0..*" HybridCombatant3D
    HybridMatchDirector *-- "0..*" HybridDestructibleProp
    HybridMatchDirector *-- "0..*" HybridLootContainer3D
    HybridMatchDirector ..> HybridProjectile3D : spawns
    HybridMatchDirector --> Map720PlaytestController : syncs speed & stealth
    HybridCombatant3D *-- HybridInventory
    HybridInventory o-- "0..4" HybridItemInstance
    HybridInventory ..> HybridItemDatabase : queries
    HybridLootContainer3D o-- "0..*" HybridItemInstance
```
*Hình 2.2. Biểu đồ Lớp phân hệ Gameplay 3D, Chiến đấu Hybrid, Ẩn thân & Vòng bo*

### 2.2.2. Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, UI Controllers & Backend Services

```mermaid
classDiagram
    class BaseUiScreenController {
        <<abstract>>
        +string LoginScenePath
        +ToggleSettingsOverlay() void
        +BindActionButton(btn, handler) void
    }

    class LoginController {
        +string LobbyScenePath
    }
    class LobbyController {
        +string ArenaScenePath
        +SelectMatchMode(mode) void
        +OpenFeaturePanel(name) void
    }
    class HeroSelectController {
        +SelectHeroClass(classType) void
    }
    class AetherCircuitController {
        -AetherPageData _workingPage
    }
    class ShopMarketController {
        +SelectTab(tabType) void
    }
    class InventoryController {
        +SelectCategory(category) void
    }
    class LoadingScreenController {
        +string PendingTargetScenePath
        +TransitionToScene(tree, path) Error
    }

    class ArenaHudHost {
        +string LobbyScenePath
        -LeaveMatchToLobby(isCompleted) void
    }
    class ArenaHud {
        +bool IsMatchEndedState
        +event ReturnToLobbyRequested
        +Initialize(hero, ctrl, halfExtent) void
        +BindMatchDirector(director) void
        +ToggleTacticalMap() void
        +ToggleInventory() void
        +ToggleMatchStats() void
    }
    class SettingsOverlay {
        +bool IsOpen
        +event LeaveMatchRequested
        +event LogoutRequested
        +Open() void
        +Close() void
    }

    class PlayerProfileState {
        <<singleton>>
        +int Level
        +float ExpPercent
        +int Gold
        +int Diamonds
        +int Tokens
        +AddCurrency(type, delta) bool
        +GrantMatchRewards(gold, tokens, exp) MatchRewardSummary
    }
    class GameSettings {
        <<singleton>>
        +MovementControlMode MovementMode
        +MatchMode SelectedMatchMode
        +GraphicsQualityPreset GraphicsQuality
        +ApplyGraphicsToTree(tree) void
    }
    class AetherCircuitState {
        <<singleton>>
        +int SlotCount
        +int MaxCircuitLevel
        +CalculateStats(page) AetherTotalStats
        +TryEquipGem(...) bool
        +TryCraftGem(...) bool
    }
    class MatchTelemetryState {
        +int TotalGearSlotCount
        +int RewardGold
        +int RewardTokens
        +float RewardExpPercent
        +SyncLiveGameplayState(...) void
        +SetMatchOutcome(...) void
    }

    class ITaloBackendService {
        <<interface>>
        +LoginAsync(id, pass) Task~AuthActionResult~
        +RegisterAsync(id, pass, email) Task~AuthActionResult~
        +SaveAetherSaveJsonAsync(json) Task~AuthActionResult~
        +PushProfilePropsToCloud() void
        +TrackEvent(name, props) void
    }
    class TaloService {
        <<singleton>>
        +bool IsIdentified
    }
    class CloudSaveCoordinator {
        <<static>>
        +SaveAetherAsync() Task~AuthActionResult~
        +PullAetherFromCloudAsync() Task~bool~
        +SaveInventoryAsync() Task~AuthActionResult~
    }

    BaseUiScreenController <|-- LoginController
    BaseUiScreenController <|-- LobbyController
    BaseUiScreenController <|-- HeroSelectController
    BaseUiScreenController <|-- AetherCircuitController
    BaseUiScreenController <|-- ShopMarketController
    BaseUiScreenController <|-- InventoryController

    ITaloBackendService <|.. TaloService
    CloudSaveCoordinator ..> TaloService
    CloudSaveCoordinator ..> AetherCircuitState
    LoginController ..> TaloService
    LoginController ..> CloudSaveCoordinator
    LobbyController ..> LoadingScreenController
    HeroSelectController ..> LoadingScreenController
    LobbyController ..> PlayerProfileState
    LobbyController ..> GameSettings
    SettingsOverlay ..> GameSettings
    ArenaHudHost *-- ArenaHud
    ArenaHudHost *-- SettingsOverlay
    ArenaHud *-- MatchTelemetryState
    AetherCircuitController ..> AetherCircuitState
    AetherCircuitController ..> CloudSaveCoordinator
```
*Hình 2.3. Biểu đồ Lớp phân hệ Meta-Game, Mạch Aether, Giao diện UI & Dịch vụ Backend*

**Bảng 2.4. Tổng hợp các Design Patterns & Nguyên lý SOLID áp dụng trong hệ thống**

| Design Pattern / SOLID | Lớp cài đặt thực tế | Vai trò kiến trúc |
| :--- | :--- | :--- |
| **Singleton** | `PlayerProfileState`, `GameSettings`, `HeroSelectState`, `AetherCircuitState`, `InventoryState`, `ShopMarketState`, `HybridItemDatabase`, `TaloService` | Cung cấp điểm truy cập duy nhất cho trạng thái xuyên suốt giữa các Scene. |
| **Template Method** | `BaseUiScreenController` → 6 lớp `*Controller` con | Tái sử dụng hiệu ứng nút, Toast, cài đặt `SettingsOverlay` chung. |
| **Observer (Event-Driven)** | C# `event Action` trong `HybridInventory`, `HybridMatchDirector`, `ArenaHud`, `PlayerProfileState`, `GameSettings` | Giảm ghép nối (Low Coupling) giữa logic trận đấu và lớp hiển thị HUD. |
| **Strategy / Polymorphism** | `IHybridCombatTarget` (`HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp`) | `HybridProjectile3D` và `HybridSafeZone3D` xử lý thống nhất mọi đối tượng nhận sát thương. |
| **Adapter / Bridge** | `TaloService` ↔ `talo_auth_bridge.gd`, `talo_saves_bridge.gd` | Chuyển đổi tín hiệu GDScript bất đồng bộ của Talo Plugin sang `async Task` chuẩn C#. |
| **Facade / Coordinator** | `CloudSaveCoordinator`, `ArenaHudHost` | Che giấu quy trình đồng bộ song song Local JSON + Cloud và khởi tạo HUD/Director. |
| **Prototype (Clone)** | `AetherPageData.Clone()` | Tạo bản nháp trang ngọc cho phép sửa/hủy trước khi `CommitState`. |
| **Dependency Inversion (DIP)** | `ITaloBackendService` ← `TaloService` | Tách biệt giao diện khỏi nhà cung cấp backend cụ thể. |

---

## 2.3. Biểu đồ Hoạt động (Activity Diagrams)

### 2.3.1. Vòng đời một phiên chơi hoàn chỉnh

```mermaid
flowchart TD
    Start((Bắt đầu)) --> Login["Màn hình Login: Xác thực tài khoản"]
    Login --> AuthOK{"Đăng nhập thành công?"}
    AuthOK -- "Không" --> ShowErr["Hiện thông báo lỗi / Chế độ Offline"]
    ShowErr --> Login
    AuthOK -- "Có" --> Sync["Nạp Profile, Mạch Aether & Kho đồ (Cloud / Local)"]
    Sync --> Lobby["Sảnh chính Lobby"]
    Lobby --> PrepChoice{"Chọn chức năng ở Sảnh?"}
    PrepChoice -- "Chuẩn bị" --> Meta["Chọn Tướng / Mạch Aether / Shop / Kho / Cài đặt Đồ họa"]
    Meta --> Lobby
    PrepChoice -- "Vào trận" --> Load["Màn hình Loading % (0% -> 100%) nạp Map 720"]
    Load --> MatchStart["Khởi tạo Map 720, MultiMesh 60m, 11 Bot, Đồng đội & Vòng bo"]
    MatchStart --> MatchLoop["Chiến đấu Sinh tồn: Di chuyển, Ẩn thân, Đập rương, F1-F4, Giao tranh"]
    MatchLoop --> EndCheck{"HP <= 0 hoặc còn 1 đội sống sót?"}
    EndCheck -- "Chưa" --> MatchLoop
    EndCheck -- "Rồi" --> Reward["Cộng thưởng Vàng + Token + % EXP vào PlayerProfileState & đồng bộ Talo"]
    Reward --> PostMatch["Hiện Banner kết quả & Đếm ngược 30s (cho ở lại map)"]
    PostMatch --> ExitCond{"Hết 30s hoặc bấm ESC?"}
    ExitCond -- "Chưa" --> PostMatch
    ExitCond -- "Có" --> Lobby
```
*Hình 2.4. Biểu đồ Hoạt động vòng đời một phiên chơi hoàn chỉnh*

### 2.3.2. Cây quyết định AI Bot trong `HybridCombatant3D.ProcessAi`

```mermaid
flowchart TD
    A((Tick Physics)) --> B{"Khoảng cách tới Player > 75m?"}
    B -- "Có" --> C["Giảm tần suất xuống 20Hz (bỏ 2/3 nhịp)"]
    B -- "Không" --> D["Chạy đầy đủ 60Hz"]
    C --> E{"Là Quái Rừng?"}
    D --> E
    E -- "Có" --> M1{"Có địch trong 9m & gần ổ < 16m?"}
    M1 -- "Có" --> M2["Áp sát & Đánh thường"]
    M1 -- "Không" --> M3["Quay về HomePosition & Hồi máu"]
    E -- "Không (AI Hero Bot)" --> F["Định kỳ 0.75s: Nhặt loot gần, phân giải, tự mua/nâng cấp đồ F1-F4"]
    F --> G{"HP < 45% và còn bình máu?"}
    G -- "Có" --> G1["Tự hồi 240 HP"]
    G -- "Không" --> P1
    G1 --> P1{"Ngoài 88% Vòng bo?"}
    P1 -- "Có" --> P1A["Chạy nước rút 15 m/s về tâm bo kế tiếp"]
    P1 -- "Không" --> P2{"Thấy địch trong 18m (qua kiểm tra ẩn thân)?"}
    P2 -- "Có" --> P2A["Tung kỹ năng R -> Q -> E & Đánh thường (Pháp sư/Xạ thủ tự thả diều)"]
    P2 -- "Không" --> P3{"Là đồng đội & cách Player > 22m?"}
    P3 -- "Có" --> P3A["Chạy theo hỗ trợ Player"]
    P3 -- "Không" --> P4{"Có Loot (65m) hoặc Rương (48m)?"}
    P4 -- "Có" --> P4A["Di chuyển nhặt Loot / Đập vỡ Rương Vàng-Sắt"]
    P4 -- "Không" --> P5["Chọn điểm ngẫu nhiên trong 78% vòng bo & Tuần tra"]
```
*Hình 2.5. Biểu đồ Hoạt động cây quyết định AI Bot và tối ưu CPU ở khoảng cách xa*

---

## 2.4. Biểu đồ Tuần tự (Sequence Diagrams)

### 2.4.1. Đăng nhập và Đồng bộ Cloud Save

```mermaid
sequenceDiagram
    actor Player
    participant Login as LoginController
    participant Talo as TaloService
    participant Bridge as talo_auth_bridge.gd
    participant Cloud as Talo Cloud API
    participant Save as CloudSaveCoordinator
    participant Profile as PlayerProfileState

    Player->>Login: Nhập tài khoản, mật khẩu & bấm Đăng nhập
    Login->>Talo: LoginAsync(identifier, password)
    Talo->>Bridge: login_async(identifier, password)
    Bridge->>Cloud: POST Auth Login
    Cloud-->>Bridge: Kết quả xác thực + Player Props
    Bridge-->>Talo: emit login_completed(success, msg)
    alt Đăng nhập thành công
        Talo->>Profile: ApplyProfile(id, name, level, gold, tokens...)
        Talo-->>Login: AuthActionResult(true)
        Login->>Save: PullAetherFromCloudAsync() & PullInventoryFromCloudAsync()
        Save-->>Login: Đồng bộ xong (hoặc fallback Local JSON)
        Login->>Player: Chuyển scene -> Lobby.tscn
    else Thất bại
        Talo-->>Login: AuthActionResult(false, errorMsg)
        Login-->>Player: Hiển thị Toast báo lỗi
    end
```
*Hình 2.6. Biểu đồ Tuần tự Đăng nhập & Đồng bộ Cloud Save*

### 2.4.2. Chuyển cảnh vào trận qua Màn hình Loading % & Khởi tạo Map 720

```mermaid
sequenceDiagram
    actor Player
    participant Lobby as LobbyController
    participant Load as LoadingScreenController
    participant Play as Map720PlaytestController
    participant Host as ArenaHudHost
    participant Dir as HybridMatchDirector
    participant Settings as GameSettings

    Player->>Lobby: Chọn chế độ (Solo/Duo/Squad) & bấm Vào trận
    Lobby->>Load: TransitionToScene(PlaytestMap720.tscn)
    loop 4 giai đoạn tải (0% -> 18% -> 40% -> 78% -> 100%)
        Load->>Load: Nạp hybrid_items.json, masks, shaders, Map720.tscn
        Load-->>Player: Cập nhật thanh tiến trình % & mẹo chơi
    end
    Load->>Play: ChangeSceneToPacked(PlaytestMap720)
    Play->>Play: Gỡ collider cỏ xanh, tạo collider đá/cây, chia MultiMesh 60m
    Play->>Play: Spawn PlaytestHero & MobaPlaytestCamera
    Host->>Dir: Initialize(hero, playtestCtrl, telemetry, 360m)
    Dir->>Dir: Nạp Mạch Aether + 3 Lõi, tìm 252 Rương, spawn Bot & Vòng bo
    Host->>Settings: ApplyGraphicsToTree(GetTree())
    Host-->>Player: Hiển thị ArenaHud & sẵn sàng chiến đấu
```
*Hình 2.7. Biểu đồ Tuần tự Chuyển cảnh vào trận qua Màn hình Loading %*

### 2.4.3. Chiến đấu, Kích hoạt Lõi Mạch Aether, Ẩn thân & Phá rương rơi đồ

```mermaid
sequenceDiagram
    actor Player
    participant Dir as HybridMatchDirector
    participant Proj as HybridProjectile3D
    participant Target as IHybridCombatTarget
    participant Stealth as BushStealthSystem
    participant Loot as HybridLootContainer3D

    Player->>Dir: Nhấn LMB / Q / E / R
    Dir->>Dir: Trừ MP, tính sát thương + Crit + CDR từ HybridInventory
    Dir->>Proj: SpawnBolt / SpawnAoe(dmg, isCrit, fromBush)
    Proj->>Target: ReceiveDamage(dmg, isMagic, attacker, fromBush)
    Target->>Dir: NotifyCombatHit(attacker, target, fromBush)
    Dir->>Stealth: NotifyCombatHit -> Lộ hình 3.0s nếu bắn từ bụi
    opt Lõi Sét Dây Chuyền / Hỏa Bạo Nổ đủ điều kiện
        Dir->>Dir: TriggerAetherCoreOnHit(target)
        Dir->>Target: Gây sát thương lan 2 mục tiêu / Nổ vùng 3.4m
    end
    alt Target là Rương bị phá vỡ (HP <= 0)
        Target->>Dir: OnDestructiblePropBroken(prop)
        Dir->>Loot: SetupAsGround(items, gold)
    else Target là Bot bị hạ (HP <= 0)
        Target->>Dir: emit Died(bot, killer, weapon)
        Dir->>Loot: SetupAsDeathBox(droppedItems, bounty)
        Dir->>Dir: CheckVictoryRoyale()
    end
```
*Hình 2.8. Biểu đồ Tuần tự Chiến đấu, Lõi Mạch Aether, Ẩn thân & Rơi đồ*

### 2.4.4. Nâng cấp Trang bị Zero-Stop (`F1–F4`) & Nhận thưởng sau trận về Sảnh

```mermaid
sequenceDiagram
    actor Player
    participant Zero as HybridZeroStopOverlay
    participant Inv as HybridInventory
    participant DB as HybridItemDatabase
    participant Dir as HybridMatchDirector
    participant Profile as PlayerProfileState
    participant Hud as ArenaHud
    participant Host as ArenaHudHost

    Player->>Zero: Nhấn F1..F4 (Mua / Nâng cấp / Đổi nhánh)
    Zero->>Inv: BuyBaseItem / UpgradeSlot / SwitchBranch
    Inv->>DB: GetItem(targetId)
    DB-->>Inv: HybridItemDefinition
    Inv->>Inv: Trừ vàng, gắn đồ, RecalculateStats()
    Inv-->>Dir: emit StatsRecalculated & EquipmentChanged
    Dir-->>Hud: Đồng bộ 4 ô trang bị [Tab] & chỉ số mới

    Note over Dir,Host: Khi đạt TOP #1 hoặc Tử trận
    Dir->>Profile: GrantMatchRewards(gold, tokens, expPct)
    Profile-->>Dir: MatchRewardSummary (kèm LevelsGained)
    Dir-->>Hud: SetMatchOutcome(...) -> Hiện banner thưởng + đếm ngược 30s
    alt Hết 30s hoặc Player nhấn ESC
        Hud->>Host: ReturnToLobbyRequested / Key.Escape
        Host->>Player: ChangeSceneToFile(Lobby.tscn)
    end
```
*Hình 2.9. Biểu đồ Tuần tự Nâng cấp Zero-Stop & Thưởng về Sảnh*

---

## 2.5. Biểu đồ Trạng thái (State Machine Diagrams)

### 2.5.1. Điều hướng màn hình (Scene Navigation State Machine)

```mermaid
stateDiagram-v2
    [*] --> Login
    Login --> Lobby : Đăng nhập thành công / Offline
    Lobby --> HeroSelect : Mở Nhân Vật
    HeroSelect --> Lobby : Quay lại
    Lobby --> AetherCircuit : Mở Mạch Aether
    AetherCircuit --> Lobby : Lưu / Quay lại
    Lobby --> ShopMarket : Mở Cửa Hàng / Đấu Giá
    ShopMarket --> Lobby : Quay lại
    Lobby --> InventoryMeta : Mở Túi Đồ
    InventoryMeta --> Lobby : Quay lại
    Lobby --> Login : Settings -> Đăng xuất
    Lobby --> LoadingScreen : Bấm Vào Trận
    HeroSelect --> LoadingScreen : Bấm Vào Trận
    LoadingScreen --> InMatch : Tiến trình đạt 100%
    InMatch --> PostMatch30s : Đạt TOP 1 hoặc Tử trận
    InMatch --> Lobby : ESC -> Settings -> Thoát trận
    PostMatch30s --> Lobby : Hết 30 giây hoặc bấm ESC
```
*Hình 2.10. Biểu đồ Trạng thái điều hướng màn hình UI*

### 2.5.2. Trạng thái Ẩn thân bụi cỏ (`BushStealthSystem`)

```mermaid
stateDiagram-v2
    [*] --> VisibleSolid
    VisibleSolid --> Concealed : Bước vào vùng cỏ (BushPatchId > 0)
    Concealed --> VisibleSolid : Rời khỏi cỏ / Vào trong nhà
    Concealed --> RevealedSameBush : Địch cùng cụm bụi (<= 24m)
    RevealedSameBush --> Concealed : Địch rời khỏi bụi (> 24m)
    Concealed --> RevealedByCombat : Tấn công từ trong bụi
    RevealedByCombat --> Concealed : Hết 3.0 giây không giao tranh
    RevealedByCombat --> VisibleSolid : Rời khỏi cỏ
```
*Hình 2.11. Biểu đồ Trạng thái Ẩn thân bụi cỏ*

### 2.5.3. Trạng thái Vòng bo (`HybridSafeZone3D`)

```mermaid
stateDiagram-v2
    [*] --> CircleWaiting
    CircleWaiting --> CircleShrinking : Hết thời gian chờ (_phaseTimer <= 0)
    CircleShrinking --> CircleWaiting : Thu xong bán kính mới (CurrentCircle + 1)
    CircleShrinking --> FinalCircle : Đạt vòng bo cuối cùng
```
*Hình 2.12. Biểu đồ Trạng thái Vòng bo sinh tồn*

---

# CHƯƠNG 3: THIẾT KẾ ỨNG DỤNG (COMPONENT, DEPLOYMENT & KIẾN TRÚC)

## 3.1. Kiến trúc phân tầng & Biểu đồ Gói (Package Diagram)

Hệ thống được thiết kế theo **Kiến trúc Phân tầng (Layered Architecture)** kết hợp **Hướng sự kiện (Event-Driven)** nhằm đảm bảo tính ghép nối lỏng (Low Coupling) và độ kết dính cao (High Cohesion):

```mermaid
flowchart TB
    P_UI["<<package>> Godot3DArena.UI\n(Meta Screens, LoadingScreen, ArenaHud, Overlays)"]
    P_GP["<<package>> Godot3DArena.Gameplay.Hybrid\n(Director, Combatants, Stealth, SafeZone, Loot, Projectiles)"]
    P_GD["<<package>> GDScript.World\n(Map720PlaytestController, MaleRoverVisual, BuildingPrefab)"]
    P_SRV["<<package>> Godot3DArena.Services\n(ITaloBackendService, TaloService, CloudSaveCoordinator)"]
    P_HYB["<<package>> Godot3DArena.Core.Hybrid\n(HybridInventory, HybridItemDatabase, HybridItemInstance)"]
    P_META["<<package>> Godot3DArena.Core\n(PlayerProfile, GameSettings, AetherCircuit, MatchTelemetry)"]
    P_NET["<<package>> Photon.Pun.GodotBridge\n(GodotPhotonService Autoload - Ready for Multiplayer)"]

    P_UI --> P_GP
    P_UI --> P_SRV
    P_UI --> P_HYB
    P_UI --> P_META
    P_UI -.-> P_GD
    P_GP --> P_HYB
    P_GP --> P_META
    P_GP --> P_SRV
    P_GP -.-> P_GD
    P_SRV --> P_META
    P_HYB --> P_META
```
*Hình 3.1. Biểu đồ Gói (Package Diagram) của hệ thống*

## 3.2. Biểu đồ Thành phần (Component Diagram)

```mermaid
flowchart LR
    subgraph CLIENT["Ứng dụng Survival Heroes 3D (Godot 4.7.2 Mono)"]
        C_UI["<<component>>\nUI & HUD Module\n(7 Scenes + 5 Overlays)"]
        C_CORE["<<component>>\nCore Domain & Hybrid Economy\n(Meta States + hybrid_items.json)"]
        C_GAME["<<component>>\n3D Battle Royale Engine\n(HybridMatchDirector + AI + Stealth + Zone)"]
        C_WORLD["<<component>>\nWorld 3D & Render Pipeline\n(Map720 + MultiMesh 60m + Shaders)"]
        C_SAVE["<<component>>\nPersistence & Talo Adapter\n(TaloService + CloudSaveCoordinator)"]
        C_NET["<<component>>\nPhoton Network Bridge\n(GodotPhotonService + Photon3Unity3D.dll)"]
    end

    EXT_TALO[("Talo Cloud API\n(Auth / Saves / Events)")]
    EXT_FS[("Local Storage\nuser://*.json")]
    EXT_PHOTON[("Photon Cloud\n(Optional Multiplayer)")]

    C_UI -->|"Events / Telemetry"| C_GAME
    C_UI -->|"Read / Mutate"| C_CORE
    C_UI -->|"ITaloBackendService"| C_SAVE
    C_GAME -->|"IHybridCombatTarget"| C_CORE
    C_GAME -->|"GDScript Call / Meta"| C_WORLD
    C_GAME -->|"GrantRewards / TrackEvent"| C_SAVE
    C_SAVE -->|"HTTPS / GDScript Bridge"| EXT_TALO
    C_SAVE -->|"FileAccess JSON"| EXT_FS
    C_NET -.->|"UDP / TCP"| EXT_PHOTON
```
*Hình 3.2. Biểu đồ Thành phần (Component Diagram) hệ thống Survival Heroes 3D*

## 3.3. Biểu đồ Triển khai (Deployment Diagram)

```mermaid
flowchart TB
    subgraph NODE_PC["<<device>> Máy khách Windows PC (Godot 4.7.2 Mono / .NET 8 / OpenGL 3.3)"]
        subgraph EXEC["<<executionEnvironment>> Godot Runtime + Jolt Physics 3D"]
            ART_DLL["<<artifact>> SurvivalHeroesFresh.dll"]
            ART_PH["<<artifact>> Photon3Unity3D.dll"]
            ART_MAP["<<artifact>> Map720.tscn + GLSL Shaders + GLB Assets"]
            ART_DATA["<<artifact>> assets/data/hybrid_items.json"]
        end
        subgraph DISK["<<storage>> Thư mục dữ liệu người dùng (user://)"]
            F1["player_profile_local.json"]
            F2["aether_circuit_local.json"]
            F3["inventory_local.json"]
            F4["hero_select_local.json & game_settings_local.json"]
        end
    end

    subgraph NODE_TALO["<<cloudServer>> Talo Backend Cloud Server"]
        SRV_AUTH["Player Authentication Service"]
        SRV_SAVES["Cloud Saves & Player Props Service"]
        SRV_EVT["Analytics Event Ingestion"]
    end

    subgraph NODE_PHOTON["<<cloudServer>> Photon Cloud (Region: asia - Sẵn sàng mở rộng)"]
        SRV_LB["NameServer / MasterServer / GameServer"]
    end

    EXEC -->|"Đọc / Ghi JSON Offline"| DISK
    EXEC -->|"HTTPS REST / TLS"| NODE_TALO
    EXEC -.->|"UDP / TCP (Multiplayer Mode)"| NODE_PHOTON
```
*Hình 3.3. Biểu đồ Triển khai (Deployment Diagram) hệ thống*

## 3.4. Thiết kế tối ưu hiệu năng đồ họa 3D
Để trò chơi chạy mượt ngay trên các GPU di động đời cũ (OpenGL 3.3 Compatibility), kiến trúc kết xuất áp dụng 4 kỹ thuật tối ưu cốt lõi:
1. **Phân mảnh không gian MultiMesh (`_chunk_large_multimeshes(60.0)`):** Tự động tách 21 `MultiMeshInstance3D` trải rộng toàn bản đồ 720m (12.453 đá, 1.926 cây, tường, đạo cụ) thành 1.055 ô `60×60m` để frustum culling của Godot loại bỏ `> 95%` tam giác ngoài khung hình.
2. **Tối ưu Shader mặt đất & sàn nhà:** Giảm số lần đọc texture mỗi pixel trong `terrain_720.gdshader` từ `~64` xuống `~15` lần (gom `ground_layout_mask`, rút gọn blur `region_mask` 9→5 tap và `road_mask` 17→5 tap, bỏ qua khối tính đường/cỏ/vách đá trên pixel không thuộc vùng đó).
3. **Tối ưu bóng đổ & 3 mức đồ họa (`GraphicsQualityPreset`):** Chuyển `DirectionalLight3D` sang `SHADOW_ORTHOGONAL` 1 pass, cho phép đổi tức thì trong `SettingsOverlay` giữa **Thấp** (`72% 3D`, tắt bóng, `cam.far = 78m`), **Trung bình** (`85% 3D`, bóng `42m`, `cam.far = 92m`) và **Cao** (`100% 3D`, bóng `58m`, `cam.far = 115m`) trong khi giữ giao diện 2D/HUD sắc nét 100%.
4. **Tối ưu CPU cho Bot & HUD:** Giảm tần suất AI/physics của Bot cách Player `> 75m` xuống `20 Hz`, ẩn thanh máu/nhãn 3D ngoài `50m`, thêm dirty-check cho `HpMpOrbView` và hạ tần suất vẽ lại Minimap/nhãn HUD xuống `10 Hz`.

---

# CHƯƠNG 4: MÔ TẢ CÀI ĐẶT VÀ HƯỚNG DẪN SỬ DỤNG

## 4.1. Môi trường phát triển và cấu trúc mã nguồn
* **Công cụ:** Godot Engine `4.7.2-stable-mono` (Win64), `.NET SDK 8.0`, Visual Studio Code / JetBrains Rider, Git.
* **Cấu trúc thư mục chính (`SurvivalHeroes_Godot/`):**
  * `scenes/ui/`: 7 màn hình Meta UI (`Login.tscn`, `Lobby.tscn`, `HeroSelect.tscn`, `AetherCircuit.tscn`, `ShopMarket.tscn`, `Inventory.tscn`, `LoadingScreen.tscn`).
  * `scenes/playtest/PlaytestMap720.tscn` & `scenes/world/Map720.tscn`: Cảnh chiến đấu chính 720×720m.
  * `scripts/core/Meta/` & `scripts/core/Hybrid/`: Toàn bộ trạng thái miền & kinh tế Hybrid (C# thuần).
  * `scripts/gameplay/Hybrid/`: Toàn bộ động cơ chiến đấu, AI, ẩn thân, vòng bo, rương/loot.
  * `scripts/ui/` & `scripts/ui/hud/`: Bộ điều khiển màn hình & HUD trong trận.
  * `scripts/services/`: Tích hợp Talo Cloud & `CloudSaveCoordinator`.
  * `shaders/terrain/terrain_720.gdshader` & `shaders/buildings/building_floor_720.gdshader`.

## 4.2. Hướng dẫn cài đặt và khởi chạy
1. Cài đặt **.NET 8.0 SDK** và tải **Godot 4.7.2 Mono (Win64)**.
2. Biên dịch dự án C# từ thư mục `SurvivalHeroes_Godot`:
   ```powershell
   dotnet build SurvivalHeroesFresh.csproj
   ```
3. Mở dự án `SurvivalHeroes_Godot/project.godot` bằng Godot Editor và nhấn **F5** (tự động khởi chạy từ `Login.tscn`), hoặc chạy trực tiếp qua lệnh CLI:
   ```powershell
   Godot_v4.7.2-stable_mono_win64.exe --path SurvivalHeroes_Godot
   ```

## 4.3. Hướng dẫn sử dụng chương trình

### Bước 1 — Đăng nhập (`Login.tscn`) & Sảnh chính (`Lobby.tscn`)
* Đăng nhập bằng tài khoản Talo (hoặc đăng ký tài khoản mới / dùng chế độ Offline).
* Tại Sảnh chính: chọn chế độ chơi (**Đơn / Đôi / Đội 4**), mở các màn hình chuẩn bị (**Nhân Vật**, **Mạch Aether**, **Cửa Hàng**, **Túi Đồ**) hoặc bấm biểu tượng **Bánh răng** để chọn chế độ điều khiển (`WASD` / `Chuột`) và **Chất lượng đồ họa (`Thấp / Trung bình / Cao`)**.

### Bước 2 — Tùy chỉnh Mạch Aether & Vào trận (`LoadingScreen.tscn`)
* Trong **Mạch Aether**, lắp tối đa 12 viên ngọc (6 dòng × 5 bậc), ghép ngọc (2 viên cùng bậc → 1 viên bậc cao hơn) và chọn 1 trong 3 **Lõi** (*Sét Dây Chuyền*, *Hỏa Bạo Nổ*, *Khiên Aether*), sau đó bấm **Lưu**.
* Khi bấm **Vào trận**, màn hình **Loading %** mở ra hiển thị toàn cảnh Map 720, thông tin chế độ/tướng, mẹo chơi và thanh tiến trình `0% → 100%` trước khi đưa người chơi vào Quảng Trường Trung Tâm.

![Màn hình Loading vào trận theo phần trăm trên nền toàn cảnh Map 720](Docs_BaoCao/images/loading_screen_map720.png)
*Hình 4.1. Màn hình tải trận LoadingScreen.tscn hiển thị tiến trình % và thông tin trận đấu*

### Bước 3 — Điều khiển chiến đấu trong trận (`PlaytestMap720.tscn`)

**Bảng 4.1. Bảng phím tắt điều khiển trong trận đấu**

| Phím / Chuột | Chức năng |
| :---: | :--- |
| **`W A S D` / Chuột phải** | Di chuyển nhân vật (`7.6 m/s`), giữ **`Shift`** để chạy nhanh (`15 m/s`). |
| **`Space`** | Lướt nhanh (`Dash`, hồi chiêu `0.9s`) né chiêu hoặc vượt chướng ngại. |
| **`Chuột trái (LMB)`** | Đánh thường (tự kích hoạt Lõi *Sét Dây Chuyền* / *Hỏa Bạo Nổ* nếu có). |
| **`Q` / `E` / `R`** | Tung 3 kỹ năng chủ động theo lớp tướng (có giảm hồi chiêu từ `CDR`). |
| **`F1` / `F2` / `F3` / `F4`** | Mua phôi & nâng cấp nhanh Zero-Stop 4 ô (**Vũ Khí / Giáp / Giày / Phụ Kiện**). |
| **`1` – `6`** | Dùng nhanh vật phẩm tiêu hao trên thanh Hotbar. |
| **`Tab`** | Mở/đóng Túi đồ trong trận (hiển thị đúng 4 ô trang bị tương ứng, balo & đồ dưới đất). |
| **`M`** | Mở/đóng Bản đồ chiến thuật `720×720m` (Zoom, Pan, chuột phải đặt Ping). |
| **`I` / `X`** | Mở/đóng Bảng thống kê trận đấu & Nhật ký giao tranh. |
| **`ESC`** | Đang trong trận: mở Cài đặt (đổi đồ họa/điều khiển/thoát trận). **Khi hết trận:** thoát thẳng map về Sảnh ngay lập tức. |

![Giao diện chiến đấu thực tế trên Map 720 sau tối ưu](Docs_BaoCao/images/gameplay_map720_after.png)
*Hình 4.2. Giao diện chiến đấu thực tế trên bản đồ Map 720 (HUD, Minimap, 4 thẻ Zero-Stop, Vòng bo)*

---

# CHƯƠNG 5: KIỂM THỬ VÀ THỬ NGHIỆM ỨNG DỤNG VỚI CÁC BỘ DỮ LIỆU

## 5.1. Công cụ và môi trường kiểm thử
* **Biên dịch tĩnh:** `dotnet build SurvivalHeroesFresh.csproj` (Roslyn C# `.NET 8.0`).
* **Kiểm thử tự động hóa & Vật lý:** Script Godot headless (`test_grass_walk.gd`, `test_loading_screen.gd`).
* **Đo kiểm hiệu năng thực tế:** Script benchmark `bench_fps.gd` và `bench_quality.gd` chạy trên cấu hình thực tế **Windows 10/11 — AMD Radeon (TM) R5 M420 — OpenGL 3.3 Compatibility — Độ phân giải `1366×768`**.

## 5.2. Các bộ dữ liệu thử nghiệm
1. **Bộ dữ liệu 1 — Mạch Aether (30 viên ngọc & 3 Lõi):** Thử nghiệm toàn bộ 6 dòng ngọc (`menh`, `vatly`, `set`, `hoa`, `tg`, `gio`) × 5 bậc `I–V`, giới hạn `MaxCircuitLevel = 60`, kiểm tra nạp lại sau khi tắt mở game và kích hoạt 3 Lõi trong chiến đấu.
2. **Bộ dữ liệu 2 — Vật lý địa hình & Ẩn thân Map 720:** `127.570` ô cỏ xanh đậm thuộc `169–262` cụm bụi, `3.442` hộp collider bụi vô hình đã gỡ, `12.453` collider đá, `1.926` collider thân cây, `106` công trình cắt mái và `252` rương/thùng phá hủy.
3. **Bộ dữ liệu 3 — Chế độ chơi & Phần thưởng hậu trận:** Kiểm thử 3 chế độ `Solo (1)`, `Duo (2)`, `Squad (4)`; kiểm thử kết thúc trận ở cả 2 nhánh **TOP #1** và **Tử trận hạng #N** kèm đếm ngược `30s` và phím `ESC`.
4. **Bộ dữ liệu 4 — 3 cấu hình đồ họa (`Low / Medium / High`):** Đo FPS, thời gian khung hình (`ms`), số `draw_calls` và `primitives` trên cùng góc nhìn Quảng Trường Trung Tâm.

## 5.3. Kết quả kiểm thử chức năng

**Bảng 5.1. Danh sách kịch bản và kết quả kiểm thử chức năng (`TC01–TC12`)**

| Mã TC | Hạng mục kiểm thử | Đầu vào / Thao tác | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
| :---: | :--- | :--- | :--- | :--- | :---: |
| **TC01** | Biên dịch mã nguồn C# sau xóa gameplay cũ | `dotnet build --no-restore` | 0 lỗi, 0 cảnh báo | `0 Error(s), 0 Warning(s)` | **PASS** |
| **TC02** | Khởi chạy từ Login | Nhấn F5 trong Godot | Mở `Login.tscn` trước | Mở đúng `Login.tscn` | **PASS** |
| **TC03** | Chế độ Solo ẩn bảng đồng đội | Chọn `Solo` → Vào trận | 0 đồng đội AI, ẩn `_squadRoot` | Chỉ có Player, ẩn panel đồng đội | **PASS** |
| **TC04** | Màn hình Loading % | Bấm Vào trận từ Lobby / HeroSelect | Hiện nền Map 720, chạy `0%→100%`, vào `PlaytestMap720` | Chuyển mượt sang `PlaytestMap720` không lỗi OpenGL | **PASS** |
| **TC05** | Di chuyển trong cỏ xanh đậm | Hero đi xuyên điểm cỏ từng bị chặn | Đi qua bình thường, bật trạng thái Stealth | Đi được `3.80m` xuyên bụi, kích hoạt Stealth | **PASS** |
| **TC06** | Va chạm đá, thân cây & tường | Hero đi vào đá/cây/tường nhà | Bị chặn chính xác, không xuyên vật thể | 12.453 đá & 1.926 thân cây chặn chuẩn | **PASS** |
| **TC07** | Túi đồ `[Tab]` 4 ô trang bị | Mở `[Tab]` & nâng cấp `F1–F4` | Chỉ hiển thị đúng 4 ô (Vũ Khí, Phụ Kiện, Giáp, Giày) | Đúng 4 ô đối xứng, cập nhật biểu tượng chuẩn | **PASS** |
| **TC08** | Cân bằng Mạch Aether 1:1 + CDR | Lắp ngọc Máu/ATK/AP/Crit/CDR/MS → Vào trận | Cộng đúng 1:1, không nhân ẩn, CDR giảm hồi chiêu Q/E/R | Khớp 100% log `[HybridMatchDirector] Aether active` | **PASS** |
| **TC09** | Kích hoạt 3 Lõi Mạch Aether | Đổi lần lượt 3 Lõi & đánh Bot | *Khiên Aether* tạo giáp 15%/12s; *Sét* lan 2 mục tiêu; *Hỏa* nổ AoE khi Crit | Cả 3 lõi kích hoạt đúng điều kiện + VFX | **PASS** |
| **TC10** | Kết trận 30s & phím `ESC` | Đạt TOP #1 hoặc tử trận | Không có nút Chơi lại; đếm ngược 30s tự về Sảnh; bấm `ESC` thoát ngay | Đếm ngược mượt, `ESC` về `Lobby.tscn` tức thì | **PASS** |
| **TC11** | Cộng thưởng Vàng/EXP/Token sau trận | Hoàn thành trận → về Sảnh | Vàng, Token, EXP/Level ở Sảnh tăng đúng & lưu vào `user://` | Cộng chính xác & đồng bộ `PlayerProfileState` | **PASS** |
| **TC12** | Tắt tự xoay nhân vật ở Lobby & Túi đồ | Mở `Lobby.tscn` & `Inventory.tscn` | Nhân vật đứng yên hướng thẳng, vẫn kéo chuột xoay được | Đứng yên ổn định (`EnableAutoRotate = false`) | **PASS** |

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

# CHƯƠNG 6: KẾT LUẬN VÀ HƯỚNG PHÁT TRIỂN

## 6.1. Kết quả đạt được
Đồ án đã hoàn thành trọn vẹn từ khâu phân tích mô hình hóa bằng **UML 2.5** (Use Case, Class, Activity, Sequence, State Machine, Package, Component, Deployment) đến hiện thực sản phẩm **Survival Heroes 3D** hoàn chỉnh trên Godot 4.7.2 Mono:
* Xây dựng khép kín vòng lặp người chơi từ **Đăng nhập → Sảnh → Chuẩn bị (Tướng, Mạch Aether 30 ngọc & 3 Lõi, Shop, Kho) → Màn hình Loading % → Chiến đấu Sinh tồn Map 720 → Hậu trận 30s & Cộng thưởng Vàng/EXP/Token về Sảnh**.
* Dọn sạch toàn bộ hệ thống gameplay `MainArena` cũ dư thừa (~5.500 dòng), giữ mã nguồn gọn sạch theo kiến trúc phân tầng + 8 Design Patterns.
* Tối ưu hiệu năng vượt trội từ **`3.1 FPS` lên `35.8–45 FPS`** (giảm `98.5%` số tam giác và `81.8%` draw calls), cho phép chạy mượt ngay trên phần cứng GPU yếu.

## 6.2. Hạn chế còn tồn tại
* Chưa tích hợp bộ tài nguyên âm thanh (nhạc nền và hiệu ứng SFX chiến đấu).
* Nhân vật 3D hiện mới có mô hình hoàn chỉnh cho lớp Pháp Sư (`MaleRoverMage.tscn`); 3 lớp còn lại dùng chung mô hình và AI Bot dùng khối hình học đơn giản.
* Hệ thống mạng `GodotPhotonService` đã sẵn sàng ở tầng hạ tầng nhưng chưa đồng bộ trực tiếp vào `HybridMatchDirector` cho đấu nhiều người thật qua Internet.

## 6.3. Hướng phát triển
1. Tích hợp hệ thống quản lý âm thanh (`AudioManager` Singleton) với BGM Sảnh/Chiến trường và SFX cho kỹ năng, đập rương, nâng cấp đồ, chiến thắng Top #1.
2. Bổ sung mô hình 3D + animation riêng cho 3 lớp tướng còn lại (Chiến Binh, Sát Thủ, Xạ Thủ) và AI Bot.
3. Kết nối đồng bộ trạng thái trận đấu qua `GodotPhotonService` để hỗ trợ thi đấu Multiplayer trực tuyến nhiều người chơi.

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
