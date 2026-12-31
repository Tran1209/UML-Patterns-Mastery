# CHƯƠNG 2: PHÂN TÍCH HƯỚNG ĐỐI TƯỢNG (OBJECT-ORIENTED ANALYSIS — OOA)

> **Học phần**: Lập trình Hướng đối tượng (Object-Oriented Programming — OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Hệ thống phân tích**: **Survival Heroes 3D — Ruins of Avalon (`Map720`)** (mở rộng từ nền tảng **Aethelgard Engine 2.5D**)  
> **Chuẩn mô hình hóa**: UML `2.5.1` (Use Case, Domain/Analysis Class, Activity với Swimlanes, Sequence, State Machine) & Phương pháp luận OOA (Craig Larman, *Applying UML and Patterns*, 3rd ed., Chương 6, 9, 10, 11; kết hợp *Implementing DDD*, Vaughn Vernon, Chương 10)  
> **Tham chiếu mã nguồn**: Nhánh `main`, commit `c5e2223` (`SurvivalHeroes_Godot/` & `Src_Game/`)

---

## 2.1. XÁC ĐỊNH TÁC NHÂN VÀ PHÂN RÃ CA SỬ DỤNG (ACTORS & USE CASE MODELING)

Trong tiến trình phát triển lặp *Unified Process* của Craig Larman, giai đoạn **Phân tích Hướng đối tượng (OOA)** tập trung trả lời câu hỏi *"Hệ thống phải làm đúng những gì?"* (`"Do the right thing"`) trước khi bước sang giai đoạn thiết kế kiến trúc phần mềm chi tiết (`"Do the thing right"` ở Chương 3). Hệ thống được tiếp cận theo quan điểm hướng hành vi và khái niệm miền bài toán: xác định rõ ranh giới hệ thống (`<<system>>`), các tác nhân tương tác từ bên ngoài, tập ca sử dụng, mô hình thực thể miền, luồng hoạt động nghiệp vụ, trình tự trao đổi thông điệp và máy trạng thái vòng đời.

### 2.1.1. Xác định Tác nhân Hệ thống (Actors)

Hệ thống **Survival Heroes 3D — Ruins of Avalon** tương tác với **4 tác nhân chính/hỗ trợ** (kế thừa và mở rộng từ mô hình Client–Dedicated Server–File Store của Giai đoạn 1):

| STT | Tên Tác nhân (Actor) | Phân loại | Vai trò & Trách nhiệm tương tác với hệ thống | Thực thể / Thành phần tương ứng trong mã nguồn |
|:---:|:---|:---:|:---|:---|
| 1 | **Người chơi (`Player`)** | Tác nhân chính (*Primary Actor*) | Tương tác trực tiếp qua bàn phím, chuột (hoặc màn hình cảm ứng ở GĐ1): đăng nhập/đăng ký, quản lý hồ sơ, chọn tướng, ghép ngọc Mạch Aether, mua bán cửa hàng, tìm trận, di chuyển `WASD`/Click-to-Move, tung kỹ năng `LMB/Q/E/R/Space`, nâng đồ Zero-Stop `[F1–F4]`, mở hòm đồ và tối ưu `[F8]`. | Người dùng cuối tương tác với `LoginController`, `LobbyController`, `Map720PlaytestController.gd`, `ArenaHudHost`, `HybridZeroStopOverlay` |
| 2 | **Bot AI (`11 Chiến binh AI`)** | Tác nhân hoạt động tự trị (*Autonomous Actor*) | Tham gia cùng người chơi tạo đủ sĩ số `12` chiến binh trên đấu trường `Map720`; tự vận hành theo vòng lặp 5 mức ưu tiên (né Vòng bo → giao tranh thả diều → theo đội trưởng Duo/Squad → nhặt rương/đập thùng/nâng đồ → tuần tra), sinh `DeathBox` khi bị hạ gục. | `HybridCombatant3D` (11 chiến binh có tên riêng: `Vân Tiễn`, `Huyền Hỏa`, `Ảnh Sát`...), `HeroAiBotController`, `Monster` (GĐ1) |
| 3 | **Talo Cloud Backend** | Tác nhân hỗ trợ (*Supporting System*) | Cung cấp dịch vụ xác thực định danh (`player_auth`), khôi phục mật khẩu, lưu trữ đám mây (`saves` cho `"aether_circuit"` và `"inventory_data"`), đồng bộ `7` thuộc tính hồ sơ (`players`) và ghi nhận sự kiện phân tích (`match_started`). Có chế độ tự động chuyển về Offline Fallback nếu không khả dụng. | Plugin `addons/talo` (`v1.3.0`), giao tiếp qua `TaloService`, `talo_auth_bridge.gd`, `talo_saves_bridge.gd`, `CloudSaveCoordinator` |
| 4 | **Photon Cloud Relay** | Tác nhân hỗ trợ (*Supporting System*) | Cung cấp hạ tầng phòng đấu trực tuyến thời gian thực (khu vực `"asia"`), phân vùng không gian truyền tin (*Interest Groups* lưới `6×6` trên `720m`), gửi RPC và đồng bộ trạng thái mạng (`20 Hz` gửi / `12 Hz` tuần tự hóa); kế thừa vai trò mạng của `DedicatedGameServer` & `MiniMqttClient` từ GĐ1. | `Photon3Unity3D.dll`, `GodotPhotonService`, `GodotPhotonView`, `GodotCullArea` (và `DedicatedGameServer` / `LanDiscovery` ở GĐ1) |

### 2.1.2. Sơ đồ Use Case Tổng quan và Phân rã Chi tiết

Toàn bộ chức năng hệ thống được nhóm thành **5 phân hệ chức năng (`P1` – `P5`)** với **14 ca sử dụng (`UC-01` đến `UC-14`)** thể hiện trên **Hình 2.1**, sau đó phân rã sâu quan hệ phụ thuộc bắt buộc `<<include>>` và mở rộng có điều kiện `<<extend>>` cho hai phân hệ cốt lõi nhất (Meta Chuẩn bị & Đấu trường Sinh tồn Hybrid) trên **Hình 2.2**.

![Sơ đồ Use Case Tổng quan Hệ thống Survival Heroes 3D](../images/uml/uml_01_usecase_tong_quan.png)

*Hình 2.1: Sơ đồ Use Case Tổng quan Hệ thống Survival Heroes 3D — Ruins of Avalon gồm 4 Tác nhân, 5 Phân hệ (`P1–P5`) và 14 Ca sử dụng (`UC-01` đến `UC-14`).*

![Sơ đồ Use Case Phân rã Chi tiết Meta và Gameplay Sinh tồn Hybrid](../images/uml/uml_02_usecase_phan_ra_gameplay.png)

*Hình 2.2: Sơ đồ Use Case Phân rã Chi tiết phân hệ Meta Chuẩn bị (`UC-A1..A3`) và Đấu trường Sinh tồn Hybrid (`UC-B1..B4`) thể hiện rõ các quan hệ `<<include>>` và `<<extend>>`.*

### 2.1.3. Bảng Ánh xạ Toàn bộ 14 Ca sử dụng (`UC-01` – `UC-14`)

| Mã UC (Hình 2.1) | Phân hệ | Tên Ca sử dụng | Tác nhân tham gia | Quan hệ `<<include>>` / `<<extend>>` tiêu biểu (Hình 2.2) | Tham chiếu Đặc tả Mục 2.2 |
|:---:|:---|:---|:---|:---|:---:|
| `UC-01` | `P1` Xác thực & Hồ sơ | Đăng nhập / Đăng ký tài khoản (Talo Cloud / Offline Fallback) | Người chơi, Talo Cloud | Bao gồm kiểm tra hợp lệ đầu vào và ghi nhớ `user://login_prefs.cfg` | **Đặc tả 1 (`UC-01`)** |
| `UC-02` | `P1` Xác thực & Hồ sơ | Quản lý Hồ sơ & Đồng bộ Cloud Saves (`PlayerProfileState`, Aether, Inventory) | Người chơi, Talo Cloud | Tự động chạy sau `UC-01` và sau mỗi thay đổi tiền tệ/ngọc | **Đặc tả 1 (`UC-01`)** |
| `UC-03` | `P2` Meta & Chuẩn bị | Chọn 4 Hệ Tướng & Xem 3D Turntable (`Warrior/Mage/Assassin/Archer`) | Người chơi | `UC-A1` `<<include>>` `UC-A1.1` (Xem 3D & Biểu đồ Radar 5 trục) | **Đặc tả 2 (`UC-02`)** |
| `UC-04` | `P2` Meta & Chuẩn bị | Tùy biến Mạch Aether (`12` ô / `30` Ngọc / `3` Lõi) | Người chơi, Talo Cloud | `UC-A2` `<<include>>` `UC-A2.1` (Tính lại chỉ số Client & Lưu Cloud); `<<extend>>` `UC-A2.2` (Ghép Ngọc `2→1`) | **Đặc tả 2 (`UC-02`)** |
| `UC-05` | `P2` Meta & Chuẩn bị | Cửa hàng, Chợ Đấu giá P2P & Túi đồ (Đai tiếp tế `[F]/[G]/[C]`) | Người chơi, Talo Cloud | Bao gồm đồng bộ 3 loại tiền tệ (`Gold`/`Diamonds`/`Tokens`) | **Đặc tả 3 (`UC-03`)** |
| `UC-06` | `P3` Ghép trận & Tải cảnh | Chọn Chế độ (`Solo/Duo/Squad`) & Ghép trận 2 pha (`12/12`) | Người chơi, Photon Cloud, Talo Cloud | `UC-06` `<<include>>` `UC-07`; `UC-A3` `<<include>>` `UC-A3.1` | **Đặc tả 4 (`UC-04`)** |
| `UC-07` | `P3` Ghép trận & Tải cảnh | Tải bất đồng bộ bản đồ `Map720` (`LoadingScreen`) | Người chơi | Gọi `LoadThreadedRequest` + nhánh fallback `ChangeSceneToFile` | **Đặc tả 4 (`UC-04`)** |
| `UC-08` | `P4` Đấu trường Hybrid | Di chuyển `Map720`, Lướt `Space` & Tương tác Địa hình (`106` nhà, `160` bụi) | Người chơi, Bot AI | `UC-B4` `<<extend>>` `UC-B4.1` (Ẩn mái tự động & Tàng hình bụi cỏ) | **Đặc tả 5 (`UC-05`)** |
| `UC-09` | `P4` Đấu trường Hybrid | Chiến đấu & Tung kỹ năng (`LMB/Q/E/R`) | Người chơi, Bot AI | `UC-B1` `<<include>>` `UC-B1.1` (Adaptive Power & Giáp `K=100`); `<<extend>>` `UC-B1.2` (14 Nội tại `T4–T6`) | **Đặc tả 7 (`UC-07`)** |
| `UC-10` | `P4` Đấu trường Hybrid | Nhặt & Nâng cấp `74` Trang bị Zero-Stop (`[F1–F4]`) | Người chơi, Bot AI | `UC-B2` `<<include>>` `UC-B2.1` (Mua/Nâng nhanh); `<<extend>>` `UC-B2.2` (Đổi nhánh Counter-Build `30s`) | **Đặc tả 6 (`UC-06`)** |
| `UC-11` | `P4` Đấu trường Hybrid | Mở Rương / Thính Đỏ Airdrop / `DeathBox` | Người chơi, Bot AI | `UC-B3` `<<include>>` `UC-B3.1` (Kiểm tra Khóa chống Swap-Laundering) | **Đặc tả 6 (`UC-06`)** |
| `UC-12` | `P5` Hiệu năng & Mạng | Đổi Cấu hình Đồ họa nóng `[F8]` & Cài đặt hệ thống (`[ESC]`) | Người chơi | `UC-B4` `<<extend>>` `UC-B4.2` (`UltraLowPotato ↔ LowIntelUhd ↔ High`) | **Đặc tả 8 (`UC-08`)** |
| `UC-13` | `P5` Hiệu năng & Mạng | Đồng bộ Phòng đấu & Phân vùng Interest (`GodotPhotonService`, `GodotCullArea 6×6`) | Người chơi, Photon Cloud | Gửi RPC, đồng bộ Transform `12–20 Hz`, hỗ trợ `Local Simulation Mode` | Tích hợp ở `UC-04` & Chương 3 |
| `UC-14` | `P4` Đấu trường Hybrid | Sinh tồn Vòng bo `5` pha, Bản đồ `[M]` & Xếp hạng tổng kết | Người chơi, Bot AI, Talo Cloud | Cập nhật sát thương `16→120 DPS`, thống kê `[I/X]`, cộng thưởng Gold/EXP | **Đặc tả 8 (`UC-08`)** |

---

## 2.2. ĐẶC TẢ USE CASE CHI TIẾT (CHUẨN CRAIG LARMAN / IEEE 830)

Theo chuẩn **Fully Dressed Use Case** của Craig Larman (Chương 6) kết hợp đặc tả yêu cầu **IEEE 830**, nhóm xây dựng hồ sơ đặc tả đầy đủ (gồm Tiền điều kiện, Hậu điều kiện thành công/thất bại, Luồng sự kiện chính từng bước, Luồng thay thế `AF` và Luồng ngoại lệ `EF`) cho **8 ca sử dụng cốt lõi nhất** bao phủ toàn bộ 2 vòng lặp nghiệp vụ của sản phẩm.

---

### 2.2.1. Đặc tả 1 (`UC-01`): Đăng nhập / Đăng ký tài khoản (`Talo Cloud` + Offline Fallback) & Đồng bộ Hồ sơ

*(Ánh xạ Hình 2.1: `UC-01`, `UC-02` · Lớp cài đặt: `LoginController`, `TaloService`, `talo_auth_bridge.gd`, `talo_saves_bridge.gd`, `PlayerProfileState`, `CloudSaveCoordinator`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-01` — Đăng nhập / Đăng ký tài khoản (`Talo Cloud` + Offline Fallback) & Đồng bộ Hồ sơ |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: `Talo Cloud Backend` (`addons/talo` v1.3.0) |
| **Mô tả tóm tắt** | Người chơi xác thực danh tính hoặc tạo tài khoản mới tại màn hình `Login.tscn` để nạp hồ sơ cá nhân (`PlayerProfileState`), bảng ngọc `AetherCircuitState` và túi đồ `InventoryState` từ Talo Cloud, hoặc tự động chuyển sang chế độ Offline Fallback nếu không có kết nối mạng. |
| **Tiền điều kiện** | Ứng dụng Godot khởi chạy thành công và nạp cảnh khởi đầu `res://scenes/ui/Login.tscn`; hai Autoload `Talo` và `TaloService` đã được khởi tạo. |
| **Hậu điều kiện thành công** | `PlayerProfileState` chứa đầy đủ định danh, tên hiển thị, cấp độ và số dư (`Gold`, `Diamonds`, `Tokens`); dữ liệu `"aether_circuit"` và `"inventory_data"` được đồng bộ; thông tin ghi nhớ lưu vào `user://login_prefs.cfg`; ứng dụng chuyển sang `Lobby.tscn`. |
| **Hậu điều kiện thất bại** | Trạng thái `IsIdentified` giữ nguyên `false`; không chuyển cảnh; hiển thị thông báo lỗi tiếng Việt rõ ràng qua `ShowToast` và mở khóa lại nút bấm (`SetBusy(false)`). |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Người chơi mở ứng dụng; `LoginController` đọc `user://login_prefs.cfg` (nếu có) để điền sẵn định danh.<br>2. Người chơi nhập tài khoản (`username`) và mật khẩu (`password`, tối thiểu `6` ký tự), sau đó nhấn nút **ĐĂNG NHẬP**.<br>3. `LoginController` kiểm tra hợp lệ đầu vào (`ValidateInput`) và khóa thao tác trùng lặp (`SetBusy(true)`).<br>4. `LoginController` gọi `TaloService.LoginAsync(user, pass)`.<br>5. `TaloService` kiểm tra `IsPluginReady && HasAccessKey == true`, sau đó ủy quyền cho cầu nối `talo_auth_bridge.gd` gọi `Talo.player_auth.login(cleanId, pass)` với ngưỡng chờ `TaskCompletionSource` là `10 giây`.<br>6. `Talo Cloud` xác thực thành công (`HTTP 200 OK`) và phát tín hiệu `players.identified(playerAlias)`.<br>7. `TaloService` chạy `PullOrSeedProfileFromCurrentPlayer()` cập nhật `PlayerProfileState` (`IsOnlineSynced = true`) và gọi `SyncAetherSaveOnIdentifyAsync()` để nạp song song bản lưu `"aether_circuit"` và `"inventory_data"`.<br>8. Cầu nối phát `login_completed(true, 0, msg)`; `LoginController` lưu cấu hình ghi nhớ (`user://login_prefs.cfg`) và gọi `NavigateToScene("res://scenes/ui/Lobby.tscn")`. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Đăng ký tài khoản mới)**: Tại Bước 2, người chơi chuyển tab sang **ĐĂNG KÝ**, nhập tài khoản, mật khẩu và email (tùy chọn). Hệ thống gọi `TaloService.RegisterAsync(...)`; nếu hợp lệ, khởi tạo hồ sơ mặc định (`25,400 Gold`, `480 Diamonds`, `120 Tokens`) và đăng nhập vào `Lobby.tscn`.<br>• **`AF-2` (Quên mật khẩu qua Email)**: Người chơi chọn **Quên mật khẩu**, nhập Email đã đăng ký; `LoginController` gọi `TaloService.RequestPasswordResetAsync(email)` để Talo gửi mã xác nhận qua email.<br>• **`AF-3` (Chế độ Offline Fallback)**: Tại Bước 5, nếu `!IsPluginReady || !HasAccessKey`, `TaloService` tự động gọi `ApplyLocalOfflineLogin(cleanId)` cập nhật `PlayerProfileState` (`IsOnlineSynced = false`, `SyncStatusText = "Offline"`), đọc dữ liệu từ `user://aether_circuit_local.json` và `user://inventory_local.json` qua `LocalJsonStorage`, rồi cho phép vào `Lobby.tscn` bình thường. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Dữ liệu đầu vào không hợp lệ)**: Tài khoản rỗng hoặc mật khẩu `< 6` ký tự tại Bước 3 → hiển thị cảnh báo đỏ ngay trên biểu mẫu, không gửi yêu cầu mạng.<br>• **`EF-2` (Sai thông tin xác thực hoặc Trùng tài khoản)**: Talo trả mã lỗi (`errorCode` `1`, `4`, `11`, `14`, `15`) → `TaloService` dịch sang thông báo tiếng Việt (`LocalizeAuthError`), gọi `SetBusy(false)` và hiện Toast.<br>• **`EF-3` (Quá thời gian chờ `10 giây` / Mất kết nối giữa chừng)**: `TaskCompletionSource` hết hạn → hủy yêu cầu, thông báo lỗi kết nối và cho phép thử lại hoặc chuyển chế độ Offline. |

---

### 2.2.2. Đặc tả 2 (`UC-02`): Chọn hệ phái Nhân vật & Thiết lập Mạch Aether / Đai tiếp tế

*(Ánh xạ Hình 2.1: `UC-03`, `UC-04` · Hình 2.2: `UC-A1`, `UC-A1.1`, `UC-A2`, `UC-A2.1`, `UC-A2.2` · Lớp cài đặt: `HeroSelectController`, `HeroSelectState`, `HeroStagePreview`, `HeroRadarChartView`, `AetherCircuitController`, `AetherCircuitState`, `CloudSaveCoordinator`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-02` — Chọn hệ phái Nhân vật & Thiết lập Mạch Aether / Đai tiếp tế |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: `Talo Cloud Backend` |
| **Mô tả tóm tắt** | Người chơi lựa chọn 1 trong 4 hệ phái tướng (`Warrior`, `Mage`, `Assassin`, `Archer`), xem biểu đồ radar 5 trục và mô hình 3D xoay được, tùy chỉnh tên nhân vật, đồng thời lắp/ghép ngọc trong 3 trang Mạch Aether (`12` ô ngọc + `1` Lõi) để tối ưu chỉ số khởi đầu trước khi vào trận. |
| **Tiền điều kiện** | Người chơi đang ở `Lobby.tscn`; các Singleton `HeroSelectState`, `AetherCircuitState`, `InventoryState` đã được khởi tạo. |
| **Hậu điều kiện thành công** | Hệ phái và tên nhân vật được lưu xuống `user://hero_select_local.json` và đồng bộ lên `PlayerProfileState`; cấu hình Mạch Aether mới được tính lại chỉ số tại client (`CalculateStats`), lưu kép xuống `user://aether_circuit_local.json` và bản lưu đám mây `"aether_circuit"` trên Talo. |
| **Hậu điều kiện thất bại** | Trạng thái bảng ngọc/tướng không thay đổi; hệ thống thông báo lý do (ví dụ: không đủ `2` viên ngọc cùng bậc để ghép). |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Từ `Lobby.tscn`, người chơi nhấn mở màn hình **Chọn Tướng** (`HeroSelect.tscn`).<br>2. Người chơi chọn một hệ phái trong 4 thẻ (`CHIẾN BINH`, `PHÁP SƯ`, `SÁT THỦ`, `XẠ THỦ`).<br>3. Hệ thống cập nhật `HeroSelectState.SelectClass(...)`, vẽ lại biểu đồ đa giác 5 trục (`Attack`, `Defense`, `Speed`, `Difficulty`, `Magic`) trên `HeroRadarChartView` và hiển thị 4 kỹ năng `Q/W/E/R`.<br>4. Nếu chọn `PHÁP SƯ` (`Has3DModel = true`), `HeroStagePreview` hiển thị mô hình 3D `MageVisual3D` trong `SubViewport`; người chơi kéo chuột để xoay nhân vật 360 độ.<br>5. Người chơi quay lại Sảnh và mở **Mạch Aether** (`AetherCircuit.tscn`), chọn 1 trong 3 trang mặc định (*Pháp Sư*, *Đấu Sĩ*, *Sát Thủ*).<br>6. Người chơi lọc kho `30` loại ngọc theo nhánh (`Attack`, `Magic`, `Defense`), chọn viên ngọc và gắn vào 1 trong `12` ô trống (`TryEquipGem`) hoặc chọn 1 trong `3` Lõi Aether (`set_day_chuyen`, `hoa_bao_no`, `khien_aether`).<br>7. `AetherCircuitState.CalculateStats(activePage)` lập tức tính lại tổng chỉ số cộng thêm (`HP`, `PhysDmg`, `MagicDmg`, `MoveSpeed%`, `CDR%`, `Crit%`) ngay tại client.<br>8. Người chơi nhấn lưu / thoát màn hình; `CloudSaveCoordinator` tuần tự hóa **chỉ gồm ID và số lượng** (`active_page`, `gem_inventory`, `pages`) lưu xuống ổ đĩa cục bộ và đẩy lên Talo Cloud (`SaveAetherSaveJsonAsync`). |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Ghép ngọc bậc cao `2 → 1` — `UC-A2.2`)**: Tại Bước 6, người chơi chọn một loại ngọc bậc `I..IV` có số lượng `>= 2` và nhấn **Ghép Ngọc**. Hệ thống gọi `AetherCircuitState.TryCraftGem(...)`, trừ `2` viên bậc `k` và cộng `1` viên bậc `k+1`, sau đó cập nhật ngay giao diện và lưu kép.<br>• **`AF-2` (Đổi tên nhân vật tùy chỉnh / ngẫu nhiên)**: Tại `HeroSelect`, người chơi nhập tên mới hoặc bấm nút **Ngẫu nhiên** (`GenerateRandomName`); `HeroSelectState.SetCharacterName` cập nhật tên đồng bộ lên `PlayerProfileState` và lên Talo Cloud.<br>• **`AF-3` (Tháo ngọc khỏi ô)**: Người chơi bấm vào ô đã lắp ngọc để gọi `TryUnequipGem`, trả ngọc về `gem_inventory` và tính lại chỉ số. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Không đủ ngọc để ghép hoặc đã đạt bậc tối đa `V`)**: `TryCraftGem` trả `false`, hiện Toast cảnh báo và không thay đổi kho ngọc.<br>• **`EF-2` (Mất mạng khi lưu Cloud)**: `CloudSaveCoordinator` vẫn ghi thành công bản cục bộ `user://aether_circuit_local.json` và giữ toàn vẹn dữ liệu thay vì làm mất thiết lập của người chơi. |

---

### 2.2.3. Đặc tả 3 (`UC-03`): Giao dịch Cửa hàng (`ShopMarket`) & Quản lý Túi đồ Meta (`Inventory`)

*(Ánh xạ Hình 2.1: `UC-05` · Lớp cài đặt: `ShopMarketController`, `ShopMarketState`, `InventoryController`, `InventoryState`, `TaloService`, `CloudSaveCoordinator`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-03` — Giao dịch Cửa hàng (`ShopMarket`) & Quản lý Túi đồ Meta (`Inventory`) |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: `Talo Cloud Backend` |
| **Mô tả tóm tắt** | Người chơi thực hiện mua vật phẩm, mở Rương Huyền Bí, đổi Huy hiệu (`TokenExchange`), giao dịch/đăng bán ngọc P2P trên Chợ Đấu giá (`AuctionMarket`), sau đó quản lý vật phẩm trong Túi đồ 5 danh mục và trang bị vào Đai tiếp tế 3 ô công bằng `[F]`, `[G]`, `[C]`. |
| **Tiền điều kiện** | Người chơi đã đăng nhập; `PlayerProfileState`, `ShopMarketState`, `InventoryState` đã tải thành công. |
| **Hậu điều kiện thành công** | Số dư tiền tệ (`Gold`/`Diamonds`/`Tokens`) được điều chỉnh chính xác và đồng bộ qua `TaloService.TryAdjustCurrencyAndSync`; vật phẩm/ngọc được cộng hoặc trừ tương ứng trong `InventoryState`/`AetherCircuitState`; bản lưu `"inventory_data"` được cập nhật cả cục bộ và đám mây. |
| **Hậu điều kiện thất bại** | Số dư tiền tệ và danh sách vật phẩm không bị thay đổi (tính nguyên tử giao dịch); hiển thị thông báo không đủ tiền hoặc ô đai đã đầy. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Từ `Lobby.tscn`, người chơi mở **Cửa hàng** (`ShopMarket.tscn`).<br>2. Người chơi chọn một trong 4 tab: `Shop` (`6` gói ưu đãi), `MysteryChest` (`3` loại rương + gói nổi bật `RƯƠNG HUYỀN THOẠI` giá `180 Diamonds` giảm `30%`), `TokenExchange` (`6` gói quy đổi) hoặc `AuctionMarket` (`6` tin rao sẵn).<br>3. Người chơi chọn một mặt hàng và nhấn **Mua**.<br>4. `ShopMarketController` kiểm tra số dư tương ứng trên `PlayerProfileState` và gọi `TaloService.TryAdjustCurrencyAndSync(currencyType, -price)`.<br>5. Hệ thống cộng vật phẩm nhận được vào `InventoryState.AddItem(...)` (hoặc kho ngọc `AetherCircuitState`), kích hoạt sự kiện `ProfileChanged` cập nhật thanh tiền tệ `CurrencyTopBarBinder`, và gọi `CloudSaveCoordinator` lưu đồng bộ.<br>6. Người chơi chuyển sang màn hình **Túi đồ** (`Inventory.tscn`), lọc theo 5 danh mục (`All`, `Potion`, `Tactical`, `AetherGem`, `Chest`).<br>7. Người chơi chọn vật phẩm tiêu hao/chiến thuật và gắn vào 1 trong `3` ô của **Đai tiếp tế** (`[F]`, `[G]`, `[C]`) qua `InventoryState.TryEquipToBelt(slotIndex, itemId)`.<br>8. Hệ thống lưu cấu hình túi đồ mới xuống `user://inventory_local.json` và Talo Cloud (`"inventory_data"`). |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Đăng bán hoặc Hủy bán ngọc P2P trên `AuctionMarket`)**: Tại tab `AuctionMarket`, người chơi chọn viên ngọc sở hữu để gọi `CreatePlayerGemListing(...)` đưa lên sàn đấu giá, hoặc chọn tin rao của chính mình và gọi `CancelOwnListing(...)` để thu hồi ngọc về kho.<br>• **`AF-2` (Mở Rương vật phẩm hoặc Bán đồ lấy Vàng trong Túi đồ)**: Tại `Inventory.tscn`, người chơi chọn rương thuộc nhóm `Chest` để mở nhận phần thưởng ngẫu nhiên (`TryConsumeItem`), hoặc chọn vật phẩm dư thừa để bán quy đổi sang `Gold`.<br>• **`AF-3` (Tháo vật phẩm khỏi Đai tiếp tế)**: Người chơi gọi `TryUnequipBeltSlot(slotIndex)` để giải phóng ô phím nóng `[F]/[G]/[C]`. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Không đủ số dư tiền tệ)**: `TryAdjustCurrencyAndSync` từ chối trừ tiền → hiện Toast thông báo thiếu Vàng/Kim cương/Token, hủy giao dịch.<br>• **`EF-2` (Gắn sai loại vật phẩm vào Đai tiếp tế)**: Cố gắn vật phẩm không thuộc nhóm `Potion`/`Tactical` vào Đai `[F]/[G]/[C]` → hệ thống từ chối để bảo đảm quy tắc công bằng trước trận. |

---

### 2.2.4. Đặc tả 4 (`UC-04`): Ghép trận 2 pha (`12/12`) & Tải bản đồ bất đồng bộ (`LoadingScreen`)

*(Ánh xạ Hình 2.1: `UC-06`, `UC-07` · Hình 2.2: `UC-A3`, `UC-A3.1` · Lớp cài đặt: `LobbyController`, `GameSettings`, `MatchmakingOverlay`, `GodotPhotonService`, `SceneLoadingRequest`, `LoadingScreenController`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-04` — Ghép trận 2 pha (`12/12`) & Tải bản đồ bất đồng bộ (`LoadingScreen`) |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: `Photon Cloud Relay`, `Talo Cloud Backend` |
| **Mô tả tóm tắt** | Người chơi chọn chế độ thi đấu (`Solo`/`Duo`/`Squad`), tìm đủ `12/12` chiến binh theo cơ chế 2 pha không làm gián đoạn thao tác Sảnh chờ, xác nhận sẵn sàng trong `10 giây` và tải bất đồng bộ đấu trường 3D `PlaytestMap720.tscn`. |
| **Tiền điều kiện** | Người chơi đang ở `Lobby.tscn` (hoặc `HeroSelect.tscn`); `MatchmakingOverlay` đang ở trạng thái `Idle`. |
| **Hậu điều kiện thành công** | `SceneLoadingRequest` chứa đầy đủ cấu hình trận (`mode`, `hero`, `12` chiến binh); sự kiện `match_started` được ghi nhận lên Talo; cảnh `PlaytestMap720.tscn` được nạp hoàn chỉnh cùng `Map720RuntimeOptimizer` và `HybridMatchDirector`. |
| **Hậu điều kiện thất bại** | Hàng chờ bị hủy về trạng thái `Idle`; người chơi quay lại Sảnh chờ mà không treo giao diện. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Người chơi chọn chế độ `Solo` (1), `Duo` (2) hoặc `Squad` (4) thông qua `GameSettings` và nhấn nút **BẮT ĐẦU**.<br>2. `LobbyController` gọi `MatchmakingOverlay.StartQueue(modeDisplayName)` chuyển FSM từ `Idle → Searching` (Pha 1).<br>3. Thanh tìm trận nổi xuất hiện ở mép trên mà **không chặn thao tác UI**; số lượng chiến binh tăng dần `1 → 12` (đọc trực tiếp `GodotPhotonService.CurrentRoom.PlayerCount` nếu đang kết nối phòng Photon thật).<br>4. Khi đạt `12/12`, `MatchmakingOverlay` chuyển sang Pha 2 (`MatchFound`): bật hộp thoại xác nhận trận hiển thị `12` ô sẵn sàng và bộ đếm ngược **`10 giây`**.<br>5. Người chơi nhấn **SẴN SÀNG** trong khoảng thời gian quy định; FSM chuyển sang `AcceptedLaunching` và phát tín hiệu `MatchAccepted`.<br>6. `LobbyController` gọi `SceneLoadingRequest.PrepareMatch("res://scenes/playtest/PlaytestMap720.tscn", mode, hero, 12)`, gửi telemetry `TaloService.TrackEvent("match_started")` và chuyển sang `res://scenes/ui/LoadingScreen.tscn`.<br>7. `LoadingScreenController` gọi `ResourceLoader.LoadThreadedRequest(targetScenePath, useSubThreads: false)`, thăm dò trạng thái mỗi khung hình qua `LoadThreadedGetStatus(...)`, cập nhật thanh tiến trình, hiệu ứng Ken Burns và xoay vòng `8` mẹo sinh tồn (tối thiểu `MinShowcaseSeconds = 1.65s`).<br>8. Khi tải hoàn tất (`ThreadLoadStatus.Loaded`), hệ thống gọi `ChangeSceneToPacked(packed)` để khởi chạy `PlaytestMap720.tscn`. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Hủy tìm trận ở Pha 1)**: Trong trạng thái `Searching`, người chơi bấm nút **Hủy** trên thanh tìm trận → `CancelQueue()` phát `QueueCancelled`, trả FSM về `Idle`.<br>• **`AF-2` (Chỉnh sửa Meta trong lúc chờ Pha 1)**: Do thanh Pha 1 không chặn thao tác, người chơi vẫn có thể xem thông tin hoặc mở cài đặt trước khi Pha 2 bật lên. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Từ chối hoặc Hết `10 giây` ở Pha 2)**: Nếu người chơi bấm **Từ chối** hoặc hết `MatchFoundTimeout = 10s`, `MatchmakingOverlay` gọi `CancelQueue()`, ẩn hộp thoại và khôi phục nút **BẮT ĐẦU** tại Sảnh chờ.<br>• **`EF-2` (Lỗi biên dịch shader trên luồng phụ ở `GL Compatibility`)**: Nếu `LoadThreadedGetStatus` trả về `Failed` hoặc `InvalidResource`, `LoadingScreenController` tự động kích hoạt nhánh an toàn gọi trực tiếp `GetTree().ChangeSceneToFile(targetScenePath)` để không bao giờ bị kẹt màn hình tải. |

---

### 2.2.5. Đặc tả 5 (`UC-05`): Di chuyển Isometric, Tàng hình bụi rậm & Cắt mái nhà nội thất

*(Ánh xạ Hình 2.1: `UC-08` · Hình 2.2: `UC-B4`, `UC-B4.1` · Lớp cài đặt: `Map720PlaytestController.gd`, `PlanarConstraintXZ`, `BuildingPrefabController.gd`, `tribal_hut_controller.gd`, `StealthBushZone3D`, `FogOfWarSystem`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-05` — Di chuyển Isometric, Tàng hình bụi rậm & Cắt mái nhà nội thất |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: Bot AI (`11` chiến binh), Hệ thống vật lý `Jolt Physics` |
| **Mô tả tóm tắt** | Người chơi điều khiển nhân vật di chuyển tự do trên bản đồ `720×720m` (22 POI) dưới góc nhìn Isometric `-48°`, thực hiện lướt né `Space`, ẩn thân trong `160` bụi rậm và kích hoạt cơ chế cắt mái/mở cửa tự động khi bước vào `106` công trình kiến trúc. |
| **Tiền điều kiện** | Đấu trường `PlaytestMap720.tscn` đã nạp xong; nhân vật của người chơi đang ở trạng thái còn sống (`HP > 0`) và không có lớp phủ HUD nào đang chiếm quyền nhập liệu (`hud_blocks_input == false`). |
| **Hậu điều kiện thành công** | Tọa độ nhân vật được cập nhật hợp lệ trên mặt phẳng `XZ` trong biên `[-360, +360]`; trạng thái ẩn thân bụi rậm và hiển thị mái/cửa công trình đồng bộ chính xác với vị trí tức thời của nhân vật. |
| **Hậu điều kiện thất bại** | Nhân vật bị chặn tại tường/vật cản vật lý (`Jolt Physics`) hoặc bị khóa di chuyển nếu đang hết hồi chiêu lướt / đã bị hạ gục. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Người chơi nhấn tổ hợp phím `W/A/S/D` (giữ `Shift` chạy nhanh `8.4 m/s`, đi bộ `5.4 m/s`) hoặc bấm chuột phải **Click-to-Move** vào một điểm trên địa hình `Map720`.<br>2. `Map720PlaytestController.gd` chiếu hướng di chuyển theo góc nhìn camera Isometric `-48°` (`CAM_Z_RATIO = 10.8 / 13.0`), tính tốc độ thực tế theo chỉ số `MoveSpeed` (`MoveSpeedTo3D = 5.4 / 330`) và thực thi va chạm qua `Jolt Physics` kết hợp kẹp mặt phẳng `PlanarConstraintXZ`.<br>3. Khi người chơi bước vào vùng cảm biến `InteriorTrigger` (`Area3D`) của 1 trong `106` công trình kiến trúc, `BuildingPrefabController.gd` (hoặc `tribal_hut_controller.gd`) lập tức làm mờ/ẩn các nút mái (`Roof`, `Roof_Upper`), xoay mở cửa bản lề `DoorPivot*` góc `100°` trong `0.25s` (hoặc trượt cổng `GatePivot*` `+2.0m`) để lộ rõ rương và nội thất bên trong.<br>4. Khi người chơi di chuyển vào 1 trong `160` bụi rậm (`StealthBushZone3D`), hệ thống kích hoạt hiệu ứng bán trong suốt `ALPHA_HASH` trên mô hình nhân vật và đánh dấu trạng thái ẩn thân khỏi tầm nhìn địch ngoài bụi.<br>5. Khi người chơi rời khỏi công trình hoặc bước ra khỏi bụi rậm, hệ thống khôi phục nguyên trạng mái nhà và hủy trạng thái tàng hình. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Lướt né `Space` Dash)**: Người chơi nhấn phím `Space` khi hết hồi chiêu (`0.90s`); nhân vật lao nhanh theo hướng di chuyển với vận tốc `26 m/s` trong `0.16s` để né kỹ năng hoặc vượt qua cửa hẹp.<br>• **`AF-2` (Soi phá tầm nhìn trên stack Photon)**: Trên stack `FogOfWarSystem`, đối thủ tiến vào khoảng cách `<= 3.2m` hoặc cắm mắt soi `ScoutWard3D` (bán kính `12m` xuyên tường/bụi) sẽ phá trạng thái ẩn thân của người chơi trong bụi. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Lớp phủ HUD đang mở)**: Khi người chơi mở Bản đồ `[M]`, Túi đồ `[Tab]`, Thống kê `[I/X]` hoặc Cài đặt `[ESC]`, `ArenaHudHost` bật cờ `hud_blocks_input = true` tạm chặn lệnh click di chuyển xuống mặt đất để tránh thao tác nhầm.<br>• **`EF-2` (Chạm biên bản đồ `720×720m`)**: Tọa độ nhân vật được kẹp cứng trong giới hạn hợp lệ, không thể rơi ra ngoài địa hình. |

---

### 2.2.6. Đặc tả 6 (`UC-06`): Nhặt vật phẩm, Trang bị Zero-Stop `[F1–F4]` & Mở `DeathBox` có Khóa chống Swap-Laundering

*(Ánh xạ Hình 2.1: `UC-10`, `UC-11` · Hình 2.2: `UC-B2`, `UC-B2.1`, `UC-B2.2`, `UC-B3`, `UC-B3.1` · Lớp cài đặt: `HybridItemDatabase`, `HybridInventory`, `HybridItemInstance`, `HybridLootContainer3D`, `HybridDestructibleProp`, `HybridZeroStopOverlay`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-06` — Nhặt vật phẩm, Trang bị Zero-Stop `[F1–F4]` & Mở `DeathBox` có Khóa chống Swap-Laundering |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: Bot AI (`HybridCombatant3D`) |
| **Mô tả tóm tắt** | Người chơi thu thập Vàng và trang bị từ rương/thùng phá hủy, Thính đỏ Airdrop (`T6`) hoặc `DeathBox` của kẻ địch bị hạ gục; mua/nâng cấp/đổi nhánh trong `74` vật phẩm 6 bậc ngay khi đang chạy bằng 4 phím tắt Zero-Stop `[F1–F4]`; hệ thống cưỡng chế khóa chống rửa vàng (*Swap-Laundering*) trên hòm xác. |
| **Tiền điều kiện** | Trận đấu đang diễn ra trên `PlaytestMap720.tscn`; `HybridItemDatabase` đã nạp đủ `74` vật phẩm từ `res://assets/data/hybrid_items.json`; nhân vật còn sống. |
| **Hậu điều kiện thành công** | Trang bị mới được gắn vào đúng ô (`WEAPON`, `ARMOR`, `BOOTS`, `ACCESSORY`) hoặc ô tiêu hao `[1–6]`; tổng chỉ số `HybridInventory` và nội tại `T4–T6` được tính lại tức thời; số Vàng và trạng thái vật phẩm trong hộp chiến lợi phẩm được cập nhật nhất quán. |
| **Hậu điều kiện thất bại** | Giao dịch nâng cấp hoặc hành động rã đồ bị từ chối; trạng thái hành trang và Vàng không đổi; hiển thị cảnh báo ngắn gọn trên HUD. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Người chơi phá vỡ vật thể trên bản đồ (`WoodenCrate/Barrel 110 HP`, `WoodenBarricade 180 HP`, `IronChest 190 HP`, `GoldenChest 280 HP`), hạ gục quái rừng, mở **Thính đỏ Airdrop** (rơi định kỳ `34s`, có thể chứa `T6` *Long Đao Hủy Diệt* hoặc *Giáp Titan Bất Diệt*) hoặc tiếp cận **`DeathBox`** của đối thủ vừa bị hạ gục.<br>2. Người chơi nhận trực tiếp Vàng rơi (`StoredGold = 200 + 30% vàng nạn nhân + thưởng chuỗi`) và xem danh sách `HybridItemInstance` trong hộp.<br>3. Khi đang tiếp tục di chuyển, người chơi nhấn nhanh phím **`[F1]`** (Vũ khí), **`[F2]`** (Giáp), **`[F3]`** (Giày) hoặc **`[F4]`** (Phụ kiện) trên `HybridZeroStopOverlay` (chống bấm đúp `0.25s`).<br>4. Nếu ô đang trống, `HybridInventory.BuyBaseItem` trừ `400G` và trang bị phôi `T1`. Nếu đã có đồ bậc `T1..T4`, `UpgradeSlot` trừ đúng chi phí (`400G / 600G / 900G / 1,200G`) và nâng cấp thẳng lên nhánh tối ưu gợi ý bởi `PickSuggestedBranch` (dựa trên hàm suy giảm mũ `30s` `exp(-dt / 30)` của sát thương Vật lý/Phép vừa gánh chịu).<br>5. `HybridInventory` lập tức tái tính toán toàn bộ chỉ số (`Adaptive Power`, `HP`, `ATK`, `MP`, `ARM`, `MR`, `CDR`, `Lifesteal`, `MoveSpeed`) cộng gộp điểm Mạch Aether và đẩy cập nhật lên `ArenaHud`. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Giữ phím `0.40s` hoặc Chuột phải để Đổi nhánh khắc chế — `UC-B2.2`)**: Người chơi giữ `[F1..F4]` trong `0.40s` (hoặc bấm chuột phải lên thẻ Zero-Stop) để mở bảng nhánh anh em cùng bậc và gọi `SwitchBranch` (phí `200G/300G/400G` cho `T2/T3/T4`).<br>• **`AF-2` (Rã đồ địch trong `DeathBox` lấy Vàng — `UC-B3.1`)**: Người chơi chọn rã một `HybridItemInstance` nằm trong `DeathBox`. Hệ thống kiểm tra `HybridLootContainer3D.CanSalvageItem(item, looter)`: chỉ khi `item.VictimId != -1 && item.VictimId != looter.PlayerId && item.VictimTeamId != looter.TeamId` mới cho phép hủy vật phẩm và cộng Vàng rã (`100G → 1,400G` theo bậc `T1..T6`).<br>• **`AF-3` (Tráo đồ từ `DeathBox`)**: Người chơi lấy món đồ bậc cao từ `DeathBox` đè vào ô hiện tại; món đồ cá nhân cũ rơi lại vào `DeathBox` vẫn giữ nguyên dấu `VictimId = -1`. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Cố tình rửa vàng — Swap-Laundering)**: Người chơi bỏ đồ cá nhân (`VictimId == -1`) hoặc đồ của đồng đội vào `DeathBox` rồi bấm Rã lấy Vàng → `CanSalvageItem` trả về `false`, khóa cứng nút Rã để chống gian lận kinh tế.<br>• **`EF-2` (Không đủ Vàng nâng cấp hoặc đã đạt bậc tối đa `T5`/`T6`)**: Nút nâng cấp báo trạng thái không khả dụng và không trừ Vàng. |

---

### 2.2.7. Đặc tả 7 (`UC-07`): Chiến đấu MOBA, Tung kỹ năng `Q/E/R/Space`, Tính sát thương Adaptive/Armor & Loại bỏ đối thủ

*(Ánh xạ Hình 2.1: `UC-09` · Hình 2.2: `UC-B1`, `UC-B1.1`, `UC-B1.2` · Lớp cài đặt: `HybridMatchDirector`, `HybridCombatant3D`, `HybridProjectile3D`, `IHybridCombatTarget`, `HybridInventory`, `ArenaEventBus`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-07` — Chiến đấu MOBA, Tung kỹ năng `Q/E/R/Space`, Tính sát thương Adaptive/Armor & Loại bỏ đối thủ |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: Bot AI (`11` chiến binh), Quái rừng (`8` bãi) |
| **Mô tả tóm tắt** | Chiến binh thực hiện đòn đánh thường (`LMB`), tung 3 kỹ năng định hướng/diện rộng (`Q/E/R`) hoặc dùng vật phẩm tiêu hao `[1–6]`; động cơ chiến đấu tính sát thương dựa trên `Adaptive Power`, chí mạng `1.75×`, giảm trừ Giáp/Kháng phép (`K=100`), thực thi `14` nội tại `T4–T6` và xử lý loại bỏ đối thủ tạo `DeathBox`. |
| **Tiền điều kiện** | Người chơi và ít nhất 1 mục tiêu `IHybridCombatTarget` đang còn sống; kỹ năng đã hết hồi chiêu và đủ năng lượng (`MP >= 18 / 22 / 35`). |
| **Hậu điều kiện thành công** | Năng lượng bị trừ và hồi chiêu được kích hoạt theo `(1 - CDR)` (tối thiểu `1.2s`); sinh lực mục tiêu bị trừ đúng theo công thức chuẩn; nếu `HP <= 0`, mục tiêu bị loại, phát sinh `DeathBox` có dấu `VictimId`, cộng điểm hạ gục và cập nhật Kill Feed. |
| **Hậu điều kiện thất bại** | Hành động bị bỏ qua khi đang hồi chiêu, thiếu MP hoặc mục tiêu đã chết/vô địch. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. Người chơi trỏ hướng chuột và nhấn/giữ **Chuột trái (`LMB`)** (đánh thường) hoặc nhấn phím **`Q`**, **`E`**, **`R`** (tung kỹ năng).<br>2. `HybridMatchDirector` kiểm tra năng lượng (`18 / 22 / 35 MP`) và thời gian hồi chiêu thực tế (`BaseCD 4.5s / 7.5s / 14.0s × (1 - CDR)`, tối thiểu `1.2s`).<br>3. Hệ thống phóng đạn đạo `HybridProjectile3D` hoặc quét vùng ảnh hưởng tới các thực thể cài đặt `IHybridCombatTarget` (Bot AI, Quái rừng, Rương/Thùng phá hủy).<br>4. Khi va chạm mục tiêu, hệ thống tính sát thương thô (`RawDmg`): đánh thường tính `0.55×ATK + 0.75×MP` (Phép) hoặc `1.0×ATK` (Vật lý), kiểm tra chí mạng (`×1.75`); kỹ năng tính `BaseDmg (90/85/195) + Scale × Ratio (1.35/1.15/2.15)` đã quy đổi `ADAPTIVE_POWER` (`1.75×` Phép / `1.0×` Vật lý).<br>5. `HybridInventory.CalcMitigatedDamage` tính xuyên giáp/kháng phép và áp dụng hệ số giảm trừ với hằng số `K = 100`: `effDef = def*(1 - clamp(pctPen, 0, 0.9)) - flatPen`; `mult = 100/(100 + effDef)` (nếu `effDef >= 0`) hoặc `2 - 100/(100 - effDef)` (nếu `effDef < 0`); `finalDmg = max(1, rawDmg * mult)`.<br>6. Động cơ kiểm tra và kích hoạt các nội tại `T4–T6` thỏa điều kiện (trảm sát `+25%` khi `<35% HP`, giảm hồi máu `-40%`, phản đòn `22%`, hút máu, khiên phép/sinh mệnh, đốt lửa `48 DPS`, `+6%` máu tối đa từ *Long Đao Hủy Diệt*).<br>7. Nạn nhân cập nhật `HP`, cập nhật bộ đếm sát thương `30s` phục vụ gợi ý Counter-Build, và phát sự kiện chữ sát thương nổi qua `ArenaEventBus`.<br>8. Nếu `HP <= 0` (và không kích hoạt hồi sinh), mục tiêu chuyển sang trạng thái bị loại; hệ thống gọi `ExtractAllLootOnDeath()` sinh `DeathBox` gắn `VictimId`/`VictimTeamId`, cộng tiền thưởng và ghi nhận Kill Feed. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Kích hoạt Nội tại Hồi sinh — `passive_revive_angel`)**: Khi nạn nhân mang *Giáp Hồi Sinh* / *Giáp Thiên Thần Tối Thượng* tụt `HP <= 0` và nội tại hết hồi chiêu (`45s`), hệ thống chặn cái chết và hồi phục ngay `40% HP` tối đa thay vì sinh `DeathBox`.<br>• **`AF-2` (Kích hoạt Vật phẩm tiêu hao `[1–6]`)**: Người chơi bấm phím `[1..6]` dùng *Cuộn Hồi Máu* (`+280 HP`, `+15% MS`), *Cuộn Tốc Hành* (`+40% MS 4s`), *Khiên Chiến Thuật* (`+320 Shield`) hoặc *Thuốc Ngụy Trang* (`+25% MS 3.5s`).<br>• **`AF-3` (Bot AI phản công)**: `11` Bot AI tự tính khoảng cách `<= 18m` (thả diều đối với tướng tay dài), tung kỹ năng và dùng cùng bộ công thức sát thương. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Thiếu MP hoặc Đang hồi chiêu)**: `HybridMatchDirector` bỏ qua lệnh tung chiêu và hiển thị dấu mờ hồi chiêu trên thanh kỹ năng `ArenaHud`.<br>• **`EF-2` (Đòn đánh trượt hoặc Đạn hết tầm bay)**: `HybridProjectile3D` tự thu hồi sau hết vòng đời mà không gây sát thương. |

---

### 2.2.8. Đặc tả 8 (`UC-08`): Sinh tồn trước Vòng bo thu hẹp, Mở Bản đồ chiến thuật `[M]` & Chuyển đổi tối ưu `[F8]`

*(Ánh xạ Hình 2.1: `UC-12`, `UC-14` · Hình 2.2: `UC-B4`, `UC-B4.2` · Lớp cài đặt: `HybridSafeZone3D`, `TacticalMapOverlay`, `MatchStatisticsOverlay`, `Map720RuntimeOptimizer`, `DarkAvalonAtmosphere`, `ArenaHudHost`, `MatchTelemetryState`)*

| Mục đặc tả | Nội dung chi tiết |
|:---|:---|
| **Mã & Tên UC** | `UC-08` — Sinh tồn trước Vòng bo thu hẹp, Mở Bản đồ chiến thuật `[M]` & Chuyển đổi tối ưu `[F8]` |
| **Tác nhân** | **Chính**: Người chơi · **Hỗ trợ**: Bot AI (`11` chiến binh), `Talo Cloud Backend` |
| **Mô tả tóm tắt** | Người chơi quan sát thời gian và ranh giới Vòng bo `5` pha trên minimap hoặc Bản đồ chiến thuật `[M]` (22 địa danh), di chuyển vào vùng an toàn để tránh sát thương chuẩn tăng dần `16 → 120 DPS`, chuyển nóng cấu hình đồ họa `[F8]` để duy trì FPS mượt trên máy yếu, và nhận bảng tổng kết xếp hạng khi trận đấu khép lại. |
| **Tiền điều kiện** | Đấu trường `PlaytestMap720.tscn` đang vận hành; `HybridSafeZone3D` đã khởi tạo bán kính `345.6m` và `Map720RuntimeOptimizer` đã phân mảnh `10×10` bản đồ. |
| **Hậu điều kiện thành công** | Vòng bo hoàn tất các chu kỳ thu hẹp đúng thông số; cấu hình đồ họa áp dụng tức thời không cần nạp lại cảnh; khi chỉ còn 1 đội/người sống sót (hoặc người chơi bị loại), `MatchStatisticsOverlay` hiển thị bảng tổng kết, cộng thưởng Gold/EXP và cho phép trở về Sảnh chờ. |
| **Hậu điều kiện thất bại** | Người chơi ở ngoài Vòng bo quá lâu bị rút cạn sinh lực và bị loại trước khi đạt hạng 1. |
| **Luồng sự kiện chính (Main Success Scenario)** | 1. `HybridSafeZone3D` chạy luân phiên 5 giai đoạn (`Wait` → `Shrink`): bán kính thu hẹp dần từ `345.6m` xuống tối thiểu `5m` với tâm bo kế tiếp dịch ngẫu nhiên trong ngưỡng `0.82 × (CurrentRadius - NextRadius)`.<br>2. `ArenaHud` liên tục hiển thị đồng hồ đếm ngược Vòng bo phía trên chính giữa và đường dẫn an toàn trên `ArenaMapView`.<br>3. Người chơi nhấn phím **`[M]`** để bật lớp phủ `TacticalMapOverlay` toàn màn hình hiển thị rõ `6` vùng sinh thái, `22` địa danh tiếng Việt, vị trí đồng đội, Thính đỏ và vòng bo hiện tại/kế tiếp; nhấn `[M]` hoặc `[ESC]` để đóng.<br>4. Mỗi `1.0 giây`, `HybridSafeZone3D` kiểm tra khoảng cách của toàn bộ `12` chiến binh tới tâm bo; mọi chiến binh đứng ngoài ranh giới nhận sát thương chuẩn tương ứng với pha hiện tại (`16 / 28 / 48 / 76 / 120 DPS`).<br>5. Khi người chơi cần tối ưu khung hình trên máy cấu hình thấp (như `Intel UHD Graphics`), người chơi nhấn phím **`[F8]`**; `ArenaHudHost.CycleGraphicsPreset()` xoay vòng trực tiếp `UltraLowPotato → LowIntelUhd → High` trên `Map720RuntimeOptimizer` và `DarkAvalonAtmosphere` (điều chỉnh Camera Far `74m/115m/165m`, Render Scale `78%/100%`, bóng Blob/Dynamic, đèn đuốc `2/4/8`).<br>6. Khi số chiến binh/đội còn sống bằng `1` (Top 1 Victory) hoặc người chơi bị loại (`HP <= 0`), trận đấu chuyển sang trạng thái kết thúc; `MatchStatisticsOverlay` hiển thị thứ hạng, số mạng hạ gục, tổng sát thương gây ra và tiền thưởng Gold/EXP, đồng bộ lên `PlayerProfileState` / Talo Cloud và cho phép nhấn **Trở về Sảnh chờ**. |
| **Luồng thay thế (`AF`)** | • **`AF-1` (Xem Bảng Thống kê `[I]` / `[X]` hoặc Túi đồ trong trận `[Tab]`)**: Trong khi trận đấu đang diễn ra, người chơi mở nhanh `MatchStatisticsOverlay` (`[I]`/`[X]`) hoặc `InGameInventoryOverlay` (`[Tab]`) để soi chi tiết chỉ số/trang bị mà không dừng trận.<br>• **`AF-2` (Mở Cài đặt `[ESC]` để đổi kiểu điều khiển hoặc Đăng xuất)**: Người chơi bấm `[ESC]` mở `SettingsOverlay`, chuyển giữa điều khiển `Mouse`/`Keyboard` hoặc thoát trận về `Lobby.tscn`. |
| **Luồng ngoại lệ (`EF`)** | • **`EF-1` (Nhấn `[ESC]` khi đang mở lớp phủ con)**: `ArenaHudHost` xử lý ngăn xếp lớp phủ theo thứ tự LIFO — đóng `[M]`/`[Tab]`/`[I]` trước, chỉ mở `SettingsOverlay` khi không còn lớp phủ nào khác đang hiển thị. |

---

## 2.3. PHÂN TÍCH MÔ HÌNH LỚP MIỀN BÀI TOÁN (DOMAIN / ANALYSIS CLASS DIAGRAM)

Theo phương pháp luận của Craig Larman (Chương 9), bước trọng tâm của OOA là mô hình hóa các khái niệm thực thể cốt lõi của miền bài toán cùng thuộc tính, mối quan hệ và đa bội số (Multiplicities). Để phục vụ cả mục tiêu **trực quan hóa khái niệm miền thuần** lẫn **chuyển tiếp mạch lạc sang OOD ở Chương 3**, **Hình 2.3** trình bày **Sơ đồ Lớp Phân tích Miền bài toán (`Domain / Analysis Class Diagram`)** với đầy đủ phân cấp kế thừa 4 hệ tướng, cấu trúc 74 vật phẩm Hybrid, bản đồ `Map720` (`6` vùng / `22` POI), Vòng bo 5 pha, Hòm chiến lợi phẩm và bộ điều khiển 11 Bot AI.

![Sơ đồ Lớp Phân tích Miền bài toán Survival Heroes 3D](../images/uml/uml_03_class_phan_tich_domain.png)

*Hình 2.3: Sơ đồ Lớp Phân tích Miền bài toán (Domain / Analysis Class Diagram) chuẩn UML 2.5 mô hình hóa 15 thực thể cốt lõi, phân cấp kế thừa 4 hệ tướng, hệ sinh thái 74 vật phẩm Hybrid, bản đồ `Map720` và các đa bội số quan hệ.*

### 2.3.1. Từ điển Lớp Phân tích Miền bài toán (Analysis Class Dictionary)

Bảng dưới đây đối chiếu trọn vẹn **15 lớp phân tích** xuất hiện trên **Hình 2.3** cùng thuộc tính chính, trách nhiệm nghiệp vụ, đa bội số và lớp mã nguồn thực tế trong kho lưu trữ:

| STT | Lớp Phân tích (Stereotype & Mã nguồn) | Thuộc tính chính (Domain Attributes) | Trách nhiệm Nghiệp vụ cốt lõi | Đa bội số & Quan hệ UML 2.5 |
|:---:|:---|:---|:---|:---|
| 1 | **`HoSoNguoiChoi`** (`<<entity>> PlayerProfileState`) | `identifier`, `displayName`, `level`, `gold`, `diamonds`, `tokens`, `isOnlineSynced` | Đại diện danh tính, tiến trình cấp độ và 3 loại tiền tệ của người chơi xuyên suốt Meta Loop và Talo Cloud. | Kết hợp `1 — 1` sở hữu `MachAether` |
| 2 | **`MachAether`** (`<<entity>> AetherCircuitState`) | `activePageIndex (0..2)`, `slotCount = 12`, `gemInventory`, `coreId` (`3` lõi) | Lưu trữ 3 trang bảng ngọc, ghép ngọc `2→1` và tái tính toán chỉ số cộng thêm tại client (`CalculateStats`) chống gian lận. | Được sở hữu `1 — 1` bởi `HoSoNguoiChoi`; phụ thuộc `1 —> 1` cộng chỉ số vào `AnhHung` |
| 3 | **`TranDau`** (`<<aggregate root>> HybridMatchDirector`) | `matchMode (Solo/Duo/Squad)`, `totalWarriors = 12`, `elapsedTime`, `aliveCount`, `nextAirdropTimer (34s)` | **Aggregate Root** bảo vệ bất biến trận đấu: khởi tạo `12` chiến binh, phân xử giao tranh `resolveCombat`, thả Thính đỏ và kết thúc trận. | Hợp thành (`*—`) `1 — 1` `BanDoMap720`, `1 — 1` `VongBoAether`, `1 — 0..*` `HomChienLoiPham`; kết hợp `1 — 1..12` `AnhHung`, `1 — 0..11` `BotAI` |
| 4 | **`BanDoMap720`** (`<<entity>> Map720 / poi_manifest`) | `mapSize = (720m, 720m)`, `regionCount = 6`, `buildingsCount = 106`, `stealthBushesCount = 160` | Định nghĩa không gian 3D khép kín, quản lý cắt mái `106` công trình, `160` bụi rậm ẩn thân và phân mảnh `10×10` (`72×72m`). | Thành phần của `TranDau` (`1 — 1`); hợp thành `1 *— 6/22` `KhuVucPOI` |
| 5 | **`KhuVucPOI`** (`<<value object>> 6 Vùng / 22 Địa danh`) | `regionId`, `poiName` (`22` địa danh Việt), `centerXZ`, `lootDensityTier` | Xác định đặc trưng địa lý từng khu vực, điểm xuất phát chiến binh và mật độ phân bổ rương/thùng phá hủy. | Thành phần của `BanDoMap720` (`6/22`); kết hợp `1 — 0..*` phân bổ `HomChienLoiPham` |
| 6 | **`AnhHung`** (`<<abstract>> HeroSelect / HybridCombatant`) | `heroId`, `displayName`, `hp/maxHp`, `mp/maxMp`, `attack`, `magicPower`, `armor/magicRes`, `moveSpeed`, `cdr/critRate/lifesteal` | Lớp trừu tượng gốc định nghĩa trạng thái sinh tồn, di chuyển, tung kỹ năng và nhận sát thương cho mọi chiến binh. | Lớp cha (Generalization) của 4 hệ phái; sở hữu `1 — 4` `KyNang`; kết tập (`o—`) `1 — 0..4` `BanTheVatPham` |
| 7 | **`ChienBinh`** (`<<Warrior · TOP>>`) | `profile = Physical ×1.0`, `role = Đấu sĩ tiên phong` | Chuyên biệt hóa đấu sĩ cận chiến, chuyển đổi `Adaptive Power ×1.0` sang `ATTACK`, thiên về chống chịu và giao tranh mở đầu. | Kế thừa (`--|>` ) `AnhHung` |
| 8 | **`PhapSu`** (`<<Mage · MID>>`) | `profile = Magic ×1.75`, `has3DModel = true` | Chuyên biệt hóa pháp sư dồn sát thương phép, chuyển đổi `Adaptive Power ×1.75` sang `MAGIC_POWER`, hỗ trợ 3D Preview `MageVisual3D`. | Kế thừa (`--|>`) `AnhHung` |
| 9 | **`SatThu`** (`<<Assassin · JG>>`) | `profile = Physical ×1.0`, `burstCrit = ×1.75` | Chuyên biệt hóa sát thủ cơ động, ám sát mục tiêu máu thấp với đòn chí mạng `1.75×` và cơ chế trảm sát. | Kế thừa (`--|>`) `AnhHung` |
| 10 | **`XaThu`** (`<<Archer · AD>>`) | `profile = Physical ×1.0`, `kiteRange = 18m` | Chuyên biệt hóa xạ thủ tấn công tầm xa, duy trì khoảng cách thả diều (`18m`) và gây sát thương duy trì cao. | Kế thừa (`--|>`) `AnhHung` |
| 11 | **`KyNang`** (`<<entity>> HeroSkillDefinition`) | `hotkey (Q/W/E/R)`, `mpCost (18/22/35)`, `baseCooldown`, `baseDamage`, `scaleRatio` | Đặc tả thông số kỹ năng, tính thời gian hồi hiệu dụng theo `CDR` (tối thiểu `1.2s`) và thực thi hiệu ứng lên mục tiêu. | Liên kết `4 — 1` với `AnhHung` |
| 12 | **`VongBoAether`** (`<<entity>> HybridSafeZone3D`) | `phase (1..5)`, `currentRadius (345.6→5m)`, `nextCenter`, `dps (16→120 true dmg)` | Điều phối thu hẹp không gian sinh tồn qua `5` pha và gây sát thương chuẩn định kỳ mỗi giây cho chiến binh ngoài bo. | Thành phần hợp thành `1 — 1` của `TranDau` |
| 13 | **`VatPhamHybrid`** (`<<catalog>> HybridItemDatabase`) | `itemId` (`74` món: `20W/16A/17B/17Ac/4C`), `tier (T1→T6)`, `category`, `stats`, `passiveId` (`14` nội tại) | Áp dụng mẫu *Item Description* (Larman): lưu thông số bất biến chung cho từng loại vật phẩm, tránh lặp dữ liệu trong bộ nhớ. | Kết hợp `1 — 0..*` là mẫu gốc của `BanTheVatPham` |
| 14 | **`BanTheVatPham`** (`<<entity>> HybridItemInstance`) | `uid (atomic)`, `stackCount`, `victimId (-1 nếu đồ cá nhân)`, `victimTeamId` | Thể hiện vật phẩm cụ thể trong trận, mang dấu vết nguồn gốc bất biến để chống rửa vàng Swap-Laundering. | Tham chiếu `0..* — 1` `VatPhamHybrid`; thuộc `AnhHung` (`0..4`) hoặc `HomChienLoiPham` (`0..*`) |
| 15 | **`HomChienLoiPham`** (`<<entity>> HybridLootContainer3D`) & **`BotAI`** (`<<controller>> HybridCombatant3D AI`) | `containerType (Ground/Chest/Airdrop/DeathBox)`, `storedGold`, `items`; `botName (11)`, `teamId`, `aiPriority (1..5)`, `farSkipTicks` | `HomChienLoiPham` chứa chiến lợi phẩm và cưỡng chế luật `CanSalvageItem`; `BotAI` điều khiển tự trị `11` chiến binh với tiết lưu `1/4` tick khi cách `>65m`. | `HomChienLoiPham` kết tập `0..1 — 0..*` `BanTheVatPham`; `BotAI` điều khiển `0..11` `AnhHung` |

### 2.3.2. Nhận diện Aggregate Roots (Vaughn Vernon — IDDD) & Đối chiếu Học thuật NextGen POS (Larman)

Kết hợp trường phái **Domain-Driven Design** của Vaughn Vernon (Chương 10) với chuẩn **Craig Larman** (Chương 9), mô hình miền xác lập rõ **3 ranh giới nhất quán (Aggregate Roots)** và thể hiện tính tương đồng cấu trúc với ca học kinh điển *NextGen POS*:

1. **Aggregate Root 1 — `TranDau` (`HybridMatchDirector` / `GameRoom` ở GĐ1)**: Bảo vệ bất biến sĩ số `1..12` chiến binh, toàn vẹn vòng đời `VongBoAether` và đảm bảo không thể phát sinh sát thương khi trận chưa khởi động hoặc đã kết thúc.
2. **Aggregate Root 2 — `AnhHung` (`HybridCombatant3D` / `Player` ở GĐ1)**: Bảo vệ bất biến sinh mệnh (`currentHp >= 0`), giới hạn cứng chỉ số (`CDR <= 0.45`, `Lifesteal <= 0.60`), và quyền sở hữu tối đa `4` ô trang bị trong `HybridInventory`.
3. **Aggregate Root 3 — `HoSoNguoiChoi` (`PlayerProfileState`)**: Bảo vệ bất biến số dư tài nguyên (`Gold, Diamonds, Tokens >= 0`) và tính toàn vẹn giữa bảng ngọc `MachAether` với kho ngọc `gemInventory`.

| Khái niệm trong *NextGen POS* (Craig Larman) | Khái niệm tương đương trong *Survival Heroes 3D* | Ý nghĩa đối chiếu học thuật |
|:---|:---|:---|
| `Store` / `Register` | `GameSession` / `TranDau` (`HybridMatchDirector`) | Ranh giới quản lý vòng đời một phiên hoạt động cô lập |
| `ProductDescription` (mẫu *Item Description*) | `VatPhamHybrid` (`HybridItemDatabase` — 74 định nghĩa) | Tách biệt dữ liệu mô tả tĩnh khỏi thực thể runtime (`BanTheVatPham`) |
| `Sale` / `SalesLineItem` | `CombatEncounter` / `DamageEvent` & `HomChienLoiPham` | Chuỗi sự kiện nghiệp vụ cấu thành nên toàn bộ diễn biến trận đấu |
| `Payment` / `Receipt` | `MatchSummary` / `MatchStatisticsOverlay` | Chốt kết quả cuối phiên, ghi nhận thành tích và cộng thưởng tài khoản |

---

## 2.4. PHÂN TÍCH LUỒNG HOẠT ĐỘNG (ACTIVITY DIAGRAMS VỚI SWIMLANES)

Để làm rõ sự phân công trách nhiệm động giữa người dùng, ứng dụng Client, dịch vụ đám mây và thế giới 3D, nhóm xây dựng **2 Sơ đồ Hoạt động phân làn (Swimlanes Activity Diagrams)** tương ứng với hai vòng lặp nghiệp vụ cốt lõi.

### 2.4.1. Luồng Xác thực Talo, Chuẩn bị Meta & Ghép trận 2 pha

![Sơ đồ Hoạt động Swimlanes Xác thực Talo, Chuẩn bị Meta và Ghép trận 2 pha](../images/uml/uml_04_activity_xac_thuc_va_ghep_tran.png)

*Hình 2.4: Sơ đồ Hoạt động phân 4 làn (Swimlanes) mô tả luồng đầu–cuối từ `Login.tscn` → `Lobby.tscn` → Chuẩn bị Meta song song → `MatchmakingOverlay` (2 pha `12/12`) → `LoadingScreen.tscn` → `PlaytestMap720.tscn`.*

**Phân tích các cấu trúc điều khiển chính trên Hình 2.4:**
* **4 Làn trách nhiệm (Swimlanes)**: (1) *Người chơi (Giao diện UI)*, (2) *Hệ thống Client (Godot C#)*, (3) *Talo Cloud & Lưu trữ Cục bộ*, (4) *Đấu trường Map720 & Photon*.
* **Nhánh kiểm tra & Dự phòng xác thực (Decision Nodes)**: Ngay khi người chơi nhấn Đăng nhập/Đăng ký, Client kiểm tra hợp lệ biểu mẫu (`[Không: báo lỗi đỏ]` nếu thiếu tài khoản hoặc mật khẩu `< 6` ký tự). Nếu `[Hợp lệ]`, `TaloService` kiểm tra `[Online Talo? (Plugin & Key)]`: nhánh `[Có: Online]` gọi API Talo (timeout `10s`) đồng bộ Profile + Cloud Saves; nhánh `[Không có Key]` hoặc khi người dùng không có mạng rẽ thẳng xuống **Chế độ Offline Fallback** (`ApplyLocalOfflineLogin` + `LocalJsonStorage`), bảo đảm ứng dụng luôn vào được `Lobby.tscn`.
* **Thanh rẽ nhánh song song (Fork / Join — Chuẩn bị Meta)**: Sau khi vào Sảnh chờ, người chơi có thể thực hiện độc lập, không ràng buộc thứ tự hai nhánh hoạt động song song — *(a) Chọn 4 Hệ Tướng & Xem 3D* (`HeroSelect`) và *(b) Tùy biến Mạch Aether 12 ô / Cửa hàng / Túi đồ* (`AetherCircuit` / `ShopMarket` / `Inventory`) — trước khi hội tụ (Join) vào bước chọn chế độ `Solo/Duo/Squad` và nhấn **BẮT ĐẦU**.
* **Luồng Ghép trận 2 pha & Tải bất đồng bộ có Fallback**: Sau khi Pha 1 (`Searching`) đạt đủ `12/12`, Pha 2 (`MatchFound`) kích hoạt nút quyết định `[Chấp nhận trong 10s?]`: nhánh `[Từ chối / Hết giờ → Hủy]` quay về Sảnh chờ; nhánh `[12/12 Sẵn sàng]` gọi `PrepareMatch()` + `TrackEvent("match_started")` và chuyển sang làn 4 tải bất đồng bộ `LoadThreadedRequest` (`min 1.65s`). Tại nút `[Threaded Load thành công?]`, nhánh `[Loaded]` dùng `ChangeSceneToPacked()` còn nhánh `[GL Compat]` tự chuyển sang `Fallback: ChangeSceneToFile` để khởi tạo an toàn `Map720RuntimeOptimizer` (`10×10` chunk) và `HybridMatchDirector`.

### 2.4.2. Luồng Vòng lặp Sinh tồn, Nhặt đồ/DeathBox, Chiến đấu & Vòng bo trên `Map720`

![Sơ đồ Hoạt động Swimlanes Vòng lặp Chiến đấu Sinh tồn Hybrid trên Map720](../images/uml/uml_05_activity_vong_lap_chien_dau.png)

*Hình 2.5: Sơ đồ Hoạt động phân 4 làn (Swimlanes) mô tả chu trình chiến đấu sinh tồn cốt lõi trong mỗi khung hình trên `PlaytestMap720.tscn`: Di chuyển & Cắt mái nhà, Nhặt đồ/Zero-Stop & Khóa DeathBox, Chiến đấu Adaptive/Giáp `K=100`, 11 Bot AI và Vòng bo 5 pha.*

**Phân tích các cấu trúc điều khiển chính trên Hình 2.5:**
* **4 Làn trách nhiệm**: (1) *Người chơi & Điều khiển HUD*, (2) *Bản đồ Map720 & Vòng bo*, (3) *Động cơ Chiến đấu & Trang bị*, (4) *Hòm Đồ, Bot AI & Xếp hạng*.
* **Thực thi song song trong khung hình (Fork / Join)**: Sau bước cập nhật di chuyển (`WASD`/Click-to-Move/`Shift`/`Space` dưới camera `-48°`), hệ thống tách thành hai luồng hoạt động đồng thời:
  1. *Luồng Môi trường & Vòng bo (Làn 2)*: Kiểm tra `InteriorTrigger` (`106` nhà ẩn mái/mở cửa `100°`) và `160` bụi cỏ tàng hình → Cập nhật `HybridSafeZone3D` (`345.6m → 5m`, `16 → 120 True DPS/s`).
  2. *Luồng Trang bị & Chống rửa vàng (Làn 3 & 4)*: Phá thùng, mở Rương/Thính Đỏ/`DeathBox` hoặc mua/nâng cấp Zero-Stop `[F1–F4]` (`74` đồ). Tại nút rẽ nhánh `[Tách Vàng từ DeathBox?]`, nhánh `[Đồ rơi của địch]` đi qua kiểm tra `CanSalvageItem()` (`VictimId != -1` & khác đội mới cộng Vàng), sau đó hội tụ vào bước `HybridInventory` tái tính chỉ số & gợi ý Counter-Build theo suy giảm mũ `30s`.
* **Giao tranh & Trí tuệ nhân tạo đồng thời**: Khi người chơi tấn công (`LMB/Q/E/R`, chí mạng `×1.75`, MP `18/22/35`) hoặc dùng vật phẩm `[1–6]`, động cơ chiến đấu quy đổi `Adaptive Power`, tính `CalcMitigatedDamage(K=100)`, thực thi `14` nội tại và đẩy sự kiện HUD, trong khi `11` Bot AI (`HybridCombatant3D`) vận hành vòng 5 ưu tiên (áp dụng Trick #6 tiết lưu `1/4` tick nếu cách người chơi `> 65m`).
* **Chu trình Hạ gục & Kết thúc trận**: Nút quyết định `[Mục tiêu hạ gục? (HP <= 0)]` rẽ sang `[Có: Hạ gục]` để chạy `ExtractAllLootOnDeath()` sinh `DeathBox` gắn `VictimId`/`VictimTeamId` + thưởng `200G + 30%` vàng + Kill Feed; sau đó nút `[Kết thúc trận? (Top 1 hoặc bị loại)]` quyết định quay lại vòng lặp sinh tồn hay chuyển sang `MatchStatisticsOverlay` tổng kết xếp hạng, cộng thưởng Gold/EXP và trở về Sảnh chờ.

---

## 2.5. PHÂN TÍCH TƯƠNG TÁC THEO THỜI GIAN (SEQUENCE DIAGRAMS)

Dưới đây là **3 Sơ đồ Tuần tự (Sequence Diagrams)** chuẩn UML 2.5 truy vết chính xác theo trình tự thời gian các thông điệp đồng bộ, lời gọi bất đồng bộ, tín hiệu phản hồi (Signal Callback) và các khung kết hợp (`alt`, `opt`, `loop`) trên 3 kịch bản trọng yếu nhất của hệ thống.

### 2.5.1. Tương tác Đăng nhập / Đăng ký qua `TaloService` & Đồng bộ Hồ sơ (Online + Offline Fallback)

![Sơ đồ Tuần tự Đăng nhập Talo và Đồng bộ Hồ sơ](../images/uml/uml_06_sequence_dang_nhap_talo.png)

*Hình 2.6: Sơ đồ Tuần tự truy vết chi tiết 21 thông điệp tương tác giữa Người chơi, `:LoginController`, `:TaloService`, `:TaloAuthBridge`, `:TaloCloudAPI` và `:PlayerProfileState` cho cả nhánh Online Talo Cloud và nhánh Offline Fallback.*

**Diễn giải luồng tương tác & Quy tắc nghiệp vụ trên Hình 2.6:**
* **Giai đoạn khởi phát (Thông điệp `1–4`)**: Người chơi nhập tài khoản/mật khẩu và bấm Submit → `:LoginController` gọi tự thân `ValidateInput()` và `SetBusy(true)` để ngăn bấm đúp → gọi bất đồng bộ `LoginAsync(user, pass)` (hoặc `RegisterAsync`) sang Autoload `:TaloService` → `:TaloService` kiểm tra plugin và Access Key (`TryBindTaloPlugin()`).
* **Khung `alt` ngoài — Nhánh `[Online Talo sẵn sàng: IsPluginReady && HasAccessKey]` (Thông điệp `5–17`)**:
  * `:TaloService` ủy quyền sang cầu nối GDScript `:TaloAuthBridge` (`login_async(cleanId, pass)` bọc trong `TaskCompletionSource` timeout `10s`) để gọi `Talo.player_auth.login(...)` trên `:TaloCloudAPI`.
  * **Khung `alt` lồng bên trong — `[Xác thực thành công — HTTP 200 OK]` (`7–13`)**: `:TaloCloudAPI` bắn signal `players.identified(playerAlias)` → `:TaloService` đồng bộ hồ sơ (`PullOrSeedProfileFromCurrentPlayer()`) và đồng bộ 2 tệp lưu đám mây `"aether_circuit"`, `"inventory_data"` (`SyncAetherSaveOnIdentifyAsync()`) vào `:PlayerProfileState` → cầu nối trả `signal login_completed(true, 0, msg)` → `:LoginController` ghi `user://login_prefs.cfg` và điều hướng vào `Lobby.tscn`.
  * **Nhánh `[Lỗi xác thực (errorCode 1/4/11/14/15) hoặc Timeout 10 giây]` (`14–17`)**: Lỗi được chuyển đổi thành thông điệp tiếng Việt thân thiện qua `LocalizeAuthError(...)`, mở khóa giao diện (`SetBusy(false)`) và hiện Toast cảnh báo.
* **Nhánh `[Chế độ Offline Fallback: !IsPluginReady || !HasAccessKey]` (Thông điệp `18–21`)**: `:TaloService` lập tức gọi `ApplyLocalOfflineLogin(cleanId)` nạp hồ sơ cục bộ (`synced = false`, nhãn `"Offline"`), trả kết quả thành công để `:LoginController` lưu cấu hình và chuyển mượt sang `Lobby.tscn`.

### 2.5.2. Tương tác Ghép trận 2 pha (`MatchmakingOverlay`) & Tải trận Bất đồng bộ (`LoadingScreenController`)

![Sơ đồ Tuần tự Ghép trận 2 pha và Tải trận bất đồng bộ Map720](../images/uml/uml_07_sequence_ghep_tran_loading.png)

*Hình 2.7: Sơ đồ Tuần tự mô tả 16 bước tương tác giữa `:LobbyController`, `:MatchmakingOverlay` (4-State FSM), `:SceneLoadingRequest`, `:LoadingScreenCtrl`, `:ResourceLoader` và `:PlaytestMap720`.*

**Diễn giải luồng tương tác & Quy tắc nghiệp vụ trên Hình 2.7:**
* **Pha 1 tìm trận — Khung `loop` & `opt` (Thông điệp `1–3`)**: Người chơi chọn chế độ `Solo/Duo/Squad` và nhấn **BẮT ĐẦU** → `:LobbyController` gọi `StartQueue(...)` chuyển `:MatchmakingOverlay` từ `Idle → Searching`. Vòng lặp `loop` gọi `UpdateSearching(dt)` tăng sĩ số `1 → 12` (đối chiếu phòng Photon nếu có); khung tùy chọn `opt` cho phép người chơi hủy hàng chờ bất kỳ lúc nào qua `CancelQueue()`.
* **Pha 2 xác nhận trận — Khung `alt` ngoài (Thông điệp `4–16`)**: Khi đủ `12/12`, hộp thoại Pha 2 (`MatchFound`) hiển thị `12` ô sẵn sàng và đếm ngược `10s`.
  * **Nhánh `[Chấp nhận trong 10s — 12/12 Sẵn sàng (AcceptedLaunching)]` (`5–15`)**: `:MatchmakingOverlay` phát `MatchAccepted` → `:LobbyController` nạp thông số vào static DTO `:SceneLoadingRequest.PrepareMatch(...)` (đồng thời gửi sự kiện Talo `match_started`) rồi chuyển sang `LoadingScreen.tscn`.
  * **Vòng lặp nạp bất đồng bộ `loop` (`9–12`)**: `:LoadingScreenCtrl` phát yêu cầu `LoadThreadedRequest(targetScenePath, useSubThreads: false)` sang `:ResourceLoader` và thăm dò tiến độ mỗi khung hình qua `LoadThreadedGetStatus(...)` cho đến khi tải xong và đủ thời gian hiển thị tối thiểu `t >= 1.65s` kèm xoay vòng `8` mẹo sinh tồn.
  * **Khung `alt` lồng bên trong — Chuyển cảnh an toàn (`13a` vs `13b`)**: Nếu `ThreadLoadStatus.Loaded`, gọi `LoadThreadedGet()` → `ChangeSceneToPacked(packed)`; nếu gặp lỗi biên dịch shader trên `GL Compatibility` (`Failed / InvalidResource`), tự động rẽ sang nhánh fallback `ChangeSceneToFile("res://scenes/playtest/PlaytestMap720.tscn")`. Cuối cùng, `:PlaytestMap720` chạy `_ready()` nạp `Map720.tscn`, `poi_manifest.json`, `MaleRoverMage`, `ArenaHudHost` và kích hoạt `Map720RuntimeOptimizer` phân mảnh `10×10`.
  * **Nhánh `[Từ chối hoặc Hết giờ 10 giây]` (`16`)**: Hủy hàng chờ và khôi phục nút **BẮT ĐẦU** tại Sảnh.

### 2.5.3. Tương tác Chiến đấu Hybrid Combat, Khóa `DeathBox` & Vòng bo 5 pha

![Sơ đồ Tuần tự Chiến đấu Hybrid Combat, Nhặt khóa DeathBox và Vòng bo](../images/uml/uml_08_sequence_chien_dau_loot_vongbo.png)

*Hình 2.8: Sơ đồ Tuần tự mô tả luồng tương tác chiến đấu thời gian thực (`Adaptive Power`, Giáp `K=100`, 14 Nội tại), sinh và khóa chống Swap-Laundering trên `DeathBox`, nâng cấp Zero-Stop và sát thương Vòng bo 5 pha.*

**Diễn giải luồng tương tác (3 Giai đoạn — 17 thông điệp) & Hợp đồng Thao tác (Operation Contracts — Larman Ch. 11):**
* **Giai đoạn 1 — Chiến đấu Hybrid Combat, `Adaptive Power` & Giảm trừ Giáp `K=100` (Thông điệp `1–10`)**: Người chơi kích hoạt `CastSkill(Q/E/R)` hoặc `BasicAttack(LMB)` trên `:HybridMatchDirector` → gọi `:HybridInventory.RecalculateStats()` (cộng `AetherCircuit` và quy đổi `Adaptive Power ×1.75` Phép / `×1.0` Vật lý) và `CalcMitigatedDamage(raw, def, pen)` (`K=100`) → áp dụng sát thương cùng `14` nội tại lên `target :HybridCombatant3D` (`ApplyDamage`). Khung `alt` kiểm tra `[killed == true — Mục tiêu bị tiêu diệt & không kích hoạt passive_revive_angel]` → chạy `ExtractAllLootOnDeath(VictimId)`, gọi `SpawnDeathBox(pos, victimItems, StoredGold = 200 + 30% victimGold + shutdown)` trên `box :HybridLootContainer3D` và `PushKillFeed` lên `hud :ArenaHud`.
* **Giai đoạn 2 — Nhặt/Đổi/Phân rã Trang bị & Khóa chống Swap-Laundering (Thông điệp `11–14`)**: Khi người chơi mở hòm chiến lợi phẩm, bấm phân rã (`itemUid`) hoặc nhấn `[F1..F4]` Zero-Stop, `hud :ArenaHud` gọi `CanSalvageItem(itemInstance, looter)` trên `box :HybridLootContainer3D`. Khung `alt` rẽ hai nhánh:
  * `[box == DeathBox && item.VictimId != -1 && item.VictimId != looter.Id && enemyTeam]` (`13a–14a`): Trả `true` → cộng Vàng phân rã (`100G..1,400G`), hỗ trợ `UpgradeSlot(F1..F4)` và `PickSuggestedBranch(exp(-dt/30))`.
  * `[else — Trang bị cá nhân tự bỏ vào hòm (VictimId == -1) hoặc trang bị đồng đội — CHẶN SWAP-LAUNDERING]` (`13b–14b`): Trả `false` → hiển thị khóa đỏ từ chối bán lại trang bị cá nhân.
* **Giai đoạn 3 — Vòng lặp Vòng bo `5` pha trên `Map720` (Thông điệp `15–17`)**: Khung `loop` `[Mỗi 1.0s trong suốt trận đấu — 5 Pha thu hẹp]` gọi `TickSafeZone(dt)` trên `zone :HybridSafeZone3D` (`R = 345.6m → 5m`, dịch tâm ngẫu nhiên `maxShift = 0.82`). Khung `opt` `[DistanceXZ(combatant.Pos, zoneCenter) > CurrentRadius]` gọi `ApplyTrueDamage(phaseDps: 16 / 28 / 48 / 76 / 120)` và `UpdateSafeZoneBanner()` lên `hud :ArenaHud`.

#### Tóm tắt 5 Hợp đồng Thao tác Hệ thống cốt lõi (`CO-01` – `CO-05`, Larman Chương 11)

| Mã HĐ | Thao tác Hệ thống (System Operation) | Tiền điều kiện (Preconditions) | Hậu điều kiện biến đổi Trạng thái Miền (Postconditions) |
|:---:|:---|:---|:---|
| `CO-01` | `LoginAsync(user, pass)` | Biểu mẫu hợp lệ (`len >= 6`); `TaloService` đã khởi tạo | `PlayerProfileState` được nạp (`IsOnlineSynced = true` hoặc `false` nếu Offline Fallback); `AetherCircuitState` & `InventoryState` được đồng bộ; tệp `login_prefs.cfg` được ghi. |
| `CO-02` | `PrepareMatch(scene, mode, hero, 12)` | `MatchmakingOverlay` đã xác nhận `12/12` sẵn sàng trong `<= 10s` | `SceneLoadingRequest` lưu cấu hình trận; sự kiện `match_started` được phát lên Talo; `LoadingScreenController` khởi chạy `LoadThreadedRequest`. |
| `CO-03` | `ResolveCombatHit(src, dst, rawDmg, type)` | `src` và `dst` đều còn sống (`HP > 0`); kỹ năng đủ MP và hết hồi chiêu | `dst.HP` giảm đúng `CalcMitigatedDamage(K=100)`; bộ đếm suy giảm `30s` của `dst` được cộng dồn; kích hoạt nội tại `T4–T6` phù hợp; nếu `dst.HP <= 0` thì chuyển sang `Eliminated` và sinh `DeathBox` gắn `VictimId`. |
| `CO-04` | `SalvageFromDeathBox(box, item, looter)` | `box.Type == DeathBox`; `item` tồn tại trong `box` | Nếu `item.VictimId != -1 && item.VictimId != looter.Id && item.VictimTeamId != looter.TeamId`: xóa `item` khỏi `box` và cộng Vàng rã (`100G..1400G`) cho `looter`; ngược lại giữ nguyên trạng thái. |
| `CO-05` | `UpgradeSlotZeroStop(slot, suggestedBranch)` | `looter` còn sống; `slot` bậc `< T5`; `looter.Gold >= upgradeCost` | Trừ `upgradeCost` (`400/600/900/1200G`); tạo `HybridItemInstance` mới (`VictimId = -1`) gắn vào `slot`; tái tính toán toàn bộ `HybridInventory` stats trong khung hình hiện tại. |

---

## 2.6. PHÂN TÍCH TRẠNG THÁI HỆ THỐNG VÀ THỰC THỂ (STATE MACHINE DIAGRAM)

Để kiểm soát chặt chẽ tính nhất quán hành vi xuyên suốt vòng đời ứng dụng và từng chiến binh trên đấu trường, **Hình 2.9** mô hình hóa đồng thời hai máy trạng thái hữu hạn (FSM): **(A) Vòng đời Ứng dụng & Phiên Trận đấu** (từ `Login` đến `MatchSummary`) và **(B) Vòng đời Chiến binh (`HybridCombatant3D` / `Player` FSM)**.

![Sơ đồ Trạng thái Vòng đời Ứng dụng, Trận đấu và Chiến binh](../images/uml/uml_09_state_vong_doi_tran_dau_va_nhan_vat.png)

*Hình 2.9: Sơ đồ Trạng thái (State Machine Diagram) chuẩn UML 2.5 mô hình hóa hai máy trạng thái cốt lõi: Vòng đời Ứng dụng/Trận đấu (gồm 4 trạng thái con của `MatchmakingOverlay`) và Vòng đời Chiến binh (`HybridCombatant3D`).*

### 2.6.1. Bảng Chuyển Trạng thái — Vòng đời Ứng dụng & Phiên Trận đấu (`stm (A)`)

| Trạng thái hiện tại | Sự kiện kích hoạt (Trigger) | Điều kiện canh (`[Guard]`) | Hành động thực thi (Action / Effect) | Trạng thái đích |
|:---|:---|:---|:---|:---|
| `Login (Login.tscn)` | `LoginAsync()` / `ApplyLocalOfflineLogin()` | `[authSuccess]` (`Talo OK` hoặc `Offline Fallback`) | `exit / IdentifyPlayerAsync()`, đồng bộ `"aether_circuit"` & `"inventory_data"`, lưu `login_prefs.cfg` | `Lobby (Lobby.tscn)` |
| `Lobby (Lobby.tscn)` | `LogoutAsync()` | `[Logout]` | Xóa phiên Talo, quay về màn hình đăng nhập | `Login (Login.tscn)` |
| `Lobby (Lobby.tscn)` | `[Click Play]` | `[mode ∈ {Solo, Duo, Squad}]` | `exit / Talo.TrackEvent("match_started")`, mở `MatchmakingOverlay` | `Matchmaking.Idle` → `Searching (Phase 1)` |
| `Matchmaking.Searching` | `PollPhotonRoom` / AI fill | `[12/12]` | Bật modal Pha 2 gồm `12` ô sẵn sàng & bộ đếm ngược `10 giây` | `Matchmaking.MatchFound` |
| `Matchmaking.Searching` / `MatchFound` | Hủy ghép / Từ chối / Hết `10s` | `[Hủy ghép trận / Hết 10s không Accept]` | Gọi `CancelQueue()`, khôi phục nút **BẮT ĐẦU** tại Sảnh | `Lobby (Lobby.tscn)` |
| `Matchmaking.MatchFound` | Nhấn **SẴN SÀNG** | `[Accept]` (`12/12` trong `<= 10s`) | `exit / PrepareLoadingRequest()`, chuyển cảnh sang màn hình tải | `AcceptedLaunching` → `Loading (LoadingScreen.tscn)` |
| `Loading (LoadingScreen.tscn)` | `Poll LoadThreadedGetStatus()` | `[loadDone]` (`>= 1.65s`, fallback `ChangeSceneToFile` nếu lỗi shader GL) | Chuyển sang `res://scenes/playtest/PlaytestMap720.tscn`, khởi tạo `Map720RuntimeOptimizer` (`10×10`) | `Playing (PlaytestMap720.tscn)` |
| `Playing (PlaytestMap720.tscn)` | Kiểm tra sĩ số chiến binh | `[LastSurvivor \|\| LocalEliminated]` | `exit / Chốt MatchTelemetryState (Rank, K/D/A, Sát thương)`, mở `MatchStatisticsOverlay` | `MatchEnd (Tổng kết trận đấu)` |
| `MatchEnd (Tổng kết trận đấu)` | Chọn về Sảnh / Chơi lại | `[Về Sảnh / Chơi lại]` | `exit / CloudSaveCoordinator` + `PushProfilePropsToCloud()` (GĐ1: `JsonFileMatchRepository.saveMatch`) | `Lobby (Lobby.tscn)` |

### 2.6.2. Bảng Chuyển Trạng thái — Vòng đời Chiến binh (`stm (B) — HybridCombatant3D / HeroStateMachine`)

| Trạng thái hiện tại | Sự kiện kích hoạt (Trigger) | Điều kiện canh (`[Guard]`) | Hành động thực thi (Action / Effect) | Trạng thái đích |
|:---|:---|:---|:---|:---|
| `Alive.Idle (IdleState)` | `[Input / AI Move]` | `[velocity > 0]` | Tính tốc độ `MoveStat × (5.4 / 330)`, xử lý `WASD`/RMB/`[Shift]` `8.4 m/s`/`[Space]` Dash `26 m/s`, kiểm tra `InteriorTrigger` | `Alive.Moving / Sprint / Dash` |
| `Alive.Moving / Sprint / Dash` | Ngừng nhập hướng | `[velocity ≈ 0]` | Dừng vận tốc trên `PlanarConstraintXZ`, hồi phục MP, quét AI (`>65m` Trick #6 throttle `1/4` tick) | `Alive.Idle (IdleState)` |
| `Alive.Moving / Sprint / Dash` | Bước vào bụi cỏ / dùng `con_stealth_pot` | `[Vào bụi cỏ]` (`160` `StealthBushZone3D`) | Bật hiệu ứng `ALPHA_HASH` bán trong suốt, ẩn khỏi địch `> 3.2m` (`FogOfWarSystem`) | `Alive.StealthBush` |
| `Alive.StealthBush` | Rời bụi / Bị `ScoutWard` `<= 12m` | `[Rời bụi / Lộ]` | Khôi phục hiển thị nhân vật đầy đủ | `Alive.Moving / Sprint / Dash` |
| `Alive.Moving` / `Alive.StealthBush` | `[LMB / Q, E, R]` (hoặc `[Tập kích]`) | `[cd <= 0 && mp >= 18/22/35]` | `InputBufferQueue` (`180ms`), sinh `HybridProjectile3D` / AoE, đặt `CD × (1 - CDR)` (min `1.2s`), kích hoạt `passive_sprint_boost` | `Alive.Casting / Attacking` |
| `Alive.Casting / Attacking` | Kết thúc động tác chiêu | `[castComplete]` | Trả quyền di chuyển liên tục | `Alive.Moving / Sprint / Dash` |
| `Alive.Idle` (hoặc trạng thái trong `Alive`) | Chịu hiệu ứng khống chế | `[Trúng CC]` (làm chậm/khống chế) | Ngắt chiêu, khóa hành động (`canMove = false`, `canAttack = false`), áp hiệu ứng `passive_frost_shield` / `passive_anti_heal_40` | `Alive.Stunned / CC` |
| `Alive.Stunned / CC` | Hết thời gian khống chế | `[ccExpired]` | Phục hồi quyền điều khiển bình thường | `Alive.Idle (IdleState)` |
| `Alive` *(Composite State)* | Nhận sát thương chí tử | `[HP <= 0 && ReviveReady]` (`acc_revive_t4`/`t5`) | Kích hoạt `passive_revive_angel`, bất tử tạm thời, hồi `40% MaxHP`, đặt `CD = 45s` | `Reviving (Giáp Thiên Thần)` → `Alive` |
| `Alive` *(Composite State)* | Nhận sát thương chí tử | `[HP <= 0 && !canRevive]` | `canMove = false, canAttack = false`, gọi `ExtractAllLootOnDeath()` sinh `DeathBox` (`VictimId`), cộng bounty `200G`, đẩy Kill Feed | `Eliminated (DeadState)` |

---

## 2.7. TỔNG KẾT CHƯƠNG 2 VÀ CHUYỂN TIẾP SANG THIẾT KẾ HƯỚNG ĐỐI TƯỢNG (OOD)

Hoàn tất Chương 2, hệ thống **Survival Heroes 3D — Ruins of Avalon** đã được phân tích trọn vẹn theo đúng khung chuẩn OOA (Craig Larman) và bộ ký pháp UML `2.5.1`:
1. Xác định rõ **4 tác nhân**, **5 phân hệ chức năng**, **14 ca sử dụng tổng quan** (`Hình 2.1` – `Hình 2.2`) cùng **8 hồ sơ đặc tả Fully Dressed chuẩn Larman / IEEE 830**.
2. Mô hình hóa **15 lớp phân tích miền bài toán** (`Hình 2.3`), phân cấp kế thừa 4 hệ tướng, cấu trúc `74` vật phẩm 6 bậc, bản đồ `Map720` (`6` vùng / `22` POI) và **3 Aggregate Roots** theo Vaughn Vernon.
3. Làm rõ động học nghiệp vụ thông qua **2 Sơ đồ Hoạt động phân làn Swimlanes** (`Hình 2.4` – `Hình 2.5`), **3 Sơ đồ Tuần tự chi tiết** (`Hình 2.6` – `Hình 2.8`), **5 Hợp đồng Thao tác (`CO-01` – `CO-05`)** và **Sơ đồ Trạng thái kép** (`Hình 2.9`).

Toàn bộ kết quả phân tích trên là đầu vào trực tiếp cho **Chương 3: Thiết kế Hướng đối tượng (OOD)** — nơi nhóm chuyển hóa các thực thể miền thành kiến trúc phần mềm cụ thể bằng **9 nguyên lý GRASP**, hệ thống **Design Patterns (GoF & Game Programming Patterns)**, Sơ đồ Lớp Thiết kế (DCD), Sơ đồ Thành phần (Component) và Sơ đồ Triển khai (Deployment).

---

*Tài liệu tham khảo trực tiếp cho Chương 2:*
- *[1] Craig Larman — Applying UML and Patterns, 3rd ed. (2004), Chương 6 (Use Cases), Chương 9 (Domain Models), Chương 10 (System Sequence Diagrams), Chương 11 (Operation Contracts).*
- *[2] OMG — Unified Modeling Language (OMG UML) Specification, Version 2.5.1 (2017).*
- *[3] IEEE Std 830-1998 — IEEE Recommended Practice for Software Requirements Specifications.*
- *[4] Vaughn Vernon — Implementing Domain-Driven Design (2013), Chương 10 (Aggregates).*
