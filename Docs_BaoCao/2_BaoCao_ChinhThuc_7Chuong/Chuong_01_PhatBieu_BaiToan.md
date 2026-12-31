# CHƯƠNG 1: PHÁT BIỂU VÀ MÔ TẢ BÀI TOÁN

> **Học phần**: Lập trình Hướng đối tượng (Object-Oriented Programming — OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Đề tài**: *Thiết kế và Xây dựng Hệ thống Trò chơi Đấu trường Trực tuyến Nhiều người chơi — Survival Heroes 3D (Ruins of Avalon / Tàn Tích Avalon)*  
> **Nhóm thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Phiên bản mã nguồn đối chiếu**: Nhánh `main`, commit `c5e2223` (`https://github.com/Tran1209/UML-Patterns-Mastery.git`)  
> **Nền tảng cài đặt hai giai đoạn**:  
> - **Giai đoạn 1 (Pure OOP Core)**: Java SE 17/21+ (`Src_Game/` — 49 tệp, `7,103` dòng) & Android Multi-Touch (`Android_Game/` — 6 tệp, `2,878` dòng) + Unit Test (`Tests/` — 1 tệp, `229` dòng).  
> - **Giai đoạn 2 (Mở rộng 3D Studio)**: Godot `4.7.2` Mono, C# `.NET 8`, `Jolt Physics 3D`, `GL Compatibility`, Photon Cloud & Talo Cloud (`SurvivalHeroes_Godot/scripts/` — 89 tệp mã nguồn cốt lõi, `32,836` dòng + `addons/talo/` — 55 tệp, `5,757` dòng).

---

## 1.0. HÀNH TRÌNH TIẾN HÓA 4 THẾ HỆ THỰC TẾ CỦA NHÓM 1

Nếu nhìn vào một bản báo cáo đồ án lập trình hướng đối tượng chỉ như tập hợp khô khan của sơ đồ UML và bảng đặc tả, người đọc rất khó thấy hết giá trị thực chiến của các nguyên lý OOAD. Đằng sau 7 chương báo cáo này là **hành trình hơn 2,5 tháng liên tục xây dựng, va vấp, tái cấu trúc và mở rộng** của 5 sinh viên Khoa Công nghệ Thông tin — Trường Đại học Xây dựng Hà Nội (HUCE).

Thay vì lựa chọn bài toán CRUD quen thuộc (quản lý thư viện, bán hàng, sinh viên) vốn dễ bỏ qua hậu quả khi vi phạm nguyên lý thiết kế, Nhóm 1 chủ động chọn một bài toán thời gian thực đa người chơi có độ phức tạp cao: **Đấu trường Hành động lai Sinh tồn (MOBA × Battle Royale)**. Chính quá trình phát triển từ con số 0 cho đến phiên bản hoàn chỉnh tại commit `c5e2223` đã tạo nên **4 thế hệ tiến hóa rõ rệt**:

```mermaid
flowchart LR
    G1["THẾ HỆ 1 (17/10 - 29/10/2026)<br/>Java 2D Thuần & Android<br/>Crash đa luồng, lệch Camera 2400x1080,<br/>chặn NAT 4G -> MiniMqttClient & ISkillAction"]
    G2["THẾ HỆ 2 (31/10 - 05/11/2026)<br/>2.5D Dimetric & 4 Ngày Đóng Băng Code<br/>Trích xuất 5 sách kinh điển,<br/>SpatialGridAoI, 15/15 Java Unit Tests"]
    G3["THẾ HỆ 3 (17/11 - 14/12/2026)<br/>Studio 3D Map720 (Godot 4.7.2 + C# .NET 8)<br/>Bóc 2D->3D 720x720m, 22 POI, 106 nhà tách mái,<br/>GodotPhotonService & manual_team/"]
    G4["THẾ HỆ 4 (19/12 - 30/12/2026)<br/>Hợp Nhất Đa Nhánh (commit c5e2223)<br/>Hybrid 74 trang bị + Talo Cloud + 7 UI Scenes<br/>+ 24 Boss 3D + Intel UHD 31.0 -> 79.7 FPS"]

    G1 --> G2 --> G3 --> G4
```

* **Thế hệ 1 — Vỡ mộng lập trình cảm tính (`17/10 – 29/10/2026`)**: Phiên bản Java 2D và Android đầu tiên chạy được giao diện nhưng bộc lộ hàng loạt sự cố thực chiến: nhấn tấn công liên tục trên Android gây `ConcurrentModificationException`; màn hình tỉ lệ dài `2400×1080` khiến `Camera2D` kẹp biên đảo ngược; thử nghiệm mạng chéo Wi-Fi ↔ 4G bị Carrier-Grade NAT chặn kết nối TCP trực tiếp. Những cú vấp này buộc nhóm tự xây dựng `MiniMqttClient` (`254` dòng) kết hợp `CloudServerBridge` (`168` dòng), chuyển danh sách VFX sang `CopyOnWriteArrayList`, và tách `CombatEngine` từ khối `if-else` phình to thành giao diện đa hình `ISkillAction`.
* **Thế hệ 2 — Cú phanh gấp "4 ngày không viết code để chuẩn hóa từ gốc" (`31/10 – 05/11/2026`)**: Sau khi nâng cấp đồ họa lên góc nhìn **2.5D Dimetric `55°`** (`Camera2D`, `LpcSpriteSheet` Flyweight, `CompositeCharacterVisual`), cả nhóm thống nhất đóng băng mã nguồn trong 4 ngày (`01/11 – 04/11/2026`) để trích xuất có hệ thống 5 giáo trình kinh điển (*Craig Larman*, *Robert Nystrom*, *Glazer & Madhav*, *Martin Fowler*, *Vaughn Vernon*), hoàn thiện bộ phân vùng không gian `combat.SpatialGridAoI` và đạt `15/15 PASS` trên `Tests/GameUnitTestSuite.java`.
* **Thế hệ 3 — Bước nhảy vọt sang Studio 3D `SurvivalHeroes_Godot` (`17/11 – 14/12/2026`)**: Nhóm chuyển giao toàn bộ tư duy OOP/Design Patterns từ Java sang **Godot `4.7.2` Mono + C# `.NET 8` + `Jolt Physics` + Photon Cloud**. Nhóm tự xây dựng pipeline Python (`extract_semantic_map_720.py`, `validate_semantic_map_720.py`) kết hợp `MapBuilder720.gd` (`4,392` dòng) để chuyển đổi bản đồ tham chiếu 2D thành thế giới 3D `720×720m` gồm 6 vùng sinh thái, **22 địa danh tiếng Việt**, **106 công trình tách rời mái/cửa**, `1,926` cây, `12,453` khối đá và `160` bụi rậm ẩn thân; đồng thời xử lý dứt điểm lỗi ẩn mái `.glb` và tổ chức 6 scene làm việc song song trong `scenes/world/manual_team/`.
* **Thế hệ 4 — Bùng nổ đa nhánh và Hợp nhất hoàn chỉnh (`19/12 – 30/12/2026`, commit `c5e2223`)**:
  * **Duy Nam** hoàn thiện hệ thống chiến đấu lai MOBA × Battle Royale (`HybridMatchDirector`, `HybridCombatant3D`, `HybridInventory` với `74` vật phẩm 6 bậc, `HybridSafeZone3D`, `HybridLootContainer3D` chống Swap-Laundering), tích hợp lớp mạng `Photon.Pun.GodotBridge` (`GodotPhotonService`, `GodotCullArea`) và thực hiện tối ưu sâu trên GPU onboard `Intel(R) UHD Graphics` (`Map720RuntimeOptimizer` phân mảnh `10×10` ô `72×72m`, 6 kỹ thuật Potato đưa FPS trung bình từ `31.0` lên `79.7 FPS`, vượt qua `10/10` bộ kiểm thử tự động).
  * **Trung Kiên** (`origin/Kien`, commit `c10685e`, đã hợp nhất vào `main`) kiến trúc toàn bộ **Vòng lặp Ngoài trận (Meta Loop)**, hệ thống **UI/UX + HUD** (`scripts/core/Meta/`, `scripts/ui/`, `7` màn hình chính từ `Login.tscn` đến `LoadingScreen.tscn`, `ArenaHud`, `MatchmakingOverlay`, `HybridZeroStopOverlay`) và tích hợp **Talo Cloud Backend** (`TaloService`, `CloudSaveCoordinator`, `addons/talo` v1.3.0).
  * **Đức Anh** (`origin/Anh`, commit `4f84d90`) xây dựng `24` mô hình quái/Boss 3D có xương và hoạt ảnh, khu đấu trường Boss cùng `6` concept art theo 6 vùng sinh thái.

### Tổng quan quy mô mã nguồn thực tế được xác minh tại commit `c5e2223`

| Phân hệ mã nguồn | Thư mục / Ngôn ngữ | Số tệp | Tổng số dòng (LOC) | Vai trò kiến trúc chính |
|:---|:---|---:|---:|:---|
| **GĐ1 — Lõi OOP Thuần** | `Src_Game/` (`.java`, 7 packages) | 49 | 7,103 | Clean Architecture, Game Loop, `ISkillAction`, `SpatialGridAoI`, Dedicated Server, MQTT 4G, 2.5D LPC |
| **GĐ1 — Client Di động** | `Android_Game/` (`.java`) | 6 | 2,878 | Multi-touch Virtual Joystick, `AndroidGameRenderer` zero-allocation |
| **GĐ1 — Kiểm thử Đơn vị** | `Tests/GameUnitTestSuite.java` | 1 | 229 | 11 phương thức kiểm thử, `15/15` khẳng định (`PASS` trong `168 ms`) |
| **Tổng cộng Giai đoạn 1 (Java)** | **Java SE + Android** | **56** | **10,210** | **Nền tảng Pure OOP đối chiếu chuẩn Larman** |
| **GĐ2 — Lõi & Nghiệp vụ 3D** | `SurvivalHeroes_Godot/scripts/` (`80 .cs` + `9 .gd`)* | 89 | 32,836 | Meta State, Talo Service, 7 UI Scenes, HUD, Hybrid Combat 74 items, Photon Bridge, `Map720` Optimizer |
| **GĐ2 — Talo Game Services** | `SurvivalHeroes_Godot/addons/talo/` (`.gd`) | 55 | 5,757 | Plugin Talo Cloud v1.3.0 phục vụ xác thực, lưu trữ đám mây và sự kiện |
| **Tổng cộng toàn dự án (không tính SDK Photon thô)** | **Java + C# `.NET 8` + GDScript** | **200** | **48,803** | **Hệ sinh thái hoàn chỉnh từ OOAD lý thuyết đến sản phẩm 3D thực tế** |

*\*Ghi chú kiểm chứng: Thống kê `89` tệp (`32,836` dòng) trong `SurvivalHeroes_Godot/scripts/` đã loại trừ `15` tệp SDK thô của thư viện bên thứ ba `PhotonRealtime` để phản ánh trung thực 100% mã nguồn do nhóm xây dựng.*

### Tại sao báo cáo kết hợp khung chuẩn Larman với các bài học kỹ thuật thực tế?

Trong các hệ thống quản lý nghiệp vụ đơn giản, việc vi phạm nguyên lý SOLID hay GRASP thường chỉ làm mã nguồn khó đọc mà chương trình vẫn chạy bình thường. Trái lại, trong một tựa game 3D thời gian thực nhiều người chơi do 5 thành viên cùng phát triển trên hai nền tảng (Java và Godot C#), **mọi sai lầm kiến trúc đều bộc lộ hậu quả ngay lập tức** dưới dạng tụt khung hình (`31 FPS`), xung đột luồng (`ConcurrentModificationException`), mất đồng bộ trạng thái mạng hay xung đột mã nguồn khi gộp nhánh Git. Do đó, toàn bộ 7 chương báo cáo này trình bày chặt chẽ theo khung hàn lâm của Craig Larman nhưng mọi sơ đồ và mẫu thiết kế đều bám sát từng lớp mã nguồn thật trong kho lưu trữ.

---

## 1.1. ĐẶT VẤN ĐỀ VÀ BỐI CẢNH ĐỀ TÀI

### 1.1.1. Bài toán thực tiễn của thể loại MOBA × Battle Royale 3D Isometric

Thị trường game hiện đại chứng kiến sự giao thoa mạnh mẽ giữa hai thể loại có chiều sâu chiến thuật cao: **MOBA** (điều khiển góc nhìn nghiêng Isometric, định hướng kỹ năng `Q/E/R`, lên trang bị khắc chế theo tình huống) và **Battle Royale** (sinh tồn trên bản đồ rộng lớn, nhặt trang bị từ rương/thính/hòm xác đối thủ, vòng bo thu hẹp dần, ẩn nấp địa hình và tầm nhìn hạn chế). Tuy nhiên, việc hiện thực hóa đồng thời cả hai cơ chế trên một ứng dụng hướng đối tượng đòi hỏi giải quyết đồng loạt 5 nhóm vấn đề kỹ thuật nan giải:

| Nhóm vấn đề kiến trúc | Biểu hiện thường gặp khi thiết kế yếu | Hậu quả thực tế & Giải pháp hướng đối tượng của nhóm |
|:---|:---|:---|
| **1. Phình to God Object** | Dồn toàn bộ logic UI, tính sát thương, nhặt đồ, di chuyển và lưu dữ liệu vào một lớp điều khiển duy nhất | Không thể kiểm thử đơn vị, sửa HUD làm gãy logic chiến đấu. Giải pháp: Tách rạch ròi Pure C# State (`Godot3DArena.Core`), tầng dịch vụ (`Godot3DArena.Services`), UI (`Godot3DArena.UI`) và Gameplay (`Godot3DArena.Gameplay`). |
| **2. Nghịch lý "Lên đồ MOBA" trong nhịp độ "Sinh tồn BR"** | Nếu bắt người chơi mở cửa hàng toàn màn hình để chọn 74 món trang bị giữa bản đồ sinh tồn, nhân vật sẽ đứng yên và bị hạ gục ngay lập tức | Gây gãy trải nghiệm người dùng. Giải pháp: Thiết kế hệ thống **Zero-Stop `[F1–F4]`** (`HybridZeroStopOverlay` + `HybridInventory`) cho phép mua/nâng cấp/đổi nhánh ngay khi đang di chuyển và tự động gợi ý đồ khắc chế theo sát thương nhận trong `30s` gần nhất. |
| **3. Gian lận kinh tế & Lỗ hổng phân xử** | Client tự sửa chỉ số bảng ngọc, tự tính kết quả giao tranh, hoặc tráo đồ cá nhân vào `DeathBox` rồi rã lấy Vàng (*Swap-Laundering*) | Phá vỡ tính công bằng trận đấu. Giải pháp: Dedicated Authoritative Server ở GĐ1; tại GĐ2 gắn nguồn gốc `VictimId`/`VictimTeamId` lên `HybridItemInstance`, tính lại chỉ số `AetherCircuitState` từ ID/số lượng tại client, và chặn nạp dữ liệu bất hợp lệ. |
| **4. Giật hình mạng & Mất kết nối Cloud** | Server phát snapshot `12–20 Hz` trong khi màn hình vẽ `60 FPS`; hoặc mất kết nối Cloud Backend làm kẹt ngay tại màn hình đăng nhập | Nhân vật giật cục (*Micro-stutter*) hoặc người chơi không thể trải nghiệm game khi thiếu Internet. Giải pháp: Nội suy `SnapshotInterpolator` (LERP), cơ chế **Offline Fallback** tự động sau `8–10s` trên `TaloService` và `Local Simulation Mode` trên `GodotPhotonService`. |
| **5. Nút thắt hiệu năng trên GPU phổ thông (`Intel UHD`)** | Bản đồ `720×720m` chứa 106 công trình, 1,926 cây, 12,453 đá và 12 chiến binh 3D dễ đẩy draw call lên quá cao, tụt xuống `~31 FPS` trên laptop sinh viên không có card đồ họa rời | Không thể trình diễn mượt tại phòng máy/hội đồng bảo vệ HUCE. Giải pháp: Kiến trúc `GL Compatibility` kết hợp `Map720RuntimeOptimizer` phân mảnh không gian `10×10` (`72×72m`), chế độ `[F8] UltraLowPotato` với 6 kỹ thuật tối ưu đồ họa/CPU và `GodotNodePool`. |

### 1.1.2. Chiến lược học thuật "Ngoại Larman, Nội Hiện Đại"

Để bài toán đạt đồng thời hai tiêu chuẩn — **chuẩn mực học thuật OOP của HUCE** và **chất lượng kỹ nghệ phần mềm hiện đại** — nhóm xây dựng chiến lược kiến trúc gồm hai lớp bổ trợ lẫn nhau:

* **Lớp ngoài — Khung phương pháp luận OOAD (Craig Larman, 2004)**: Đảm bảo tính chặt chẽ xuyên suốt tiến trình phát triển lặp (Unified Process), đi từ phát biểu yêu cầu theo chuẩn `FURPS+`, phân tích OOA (Use Case, Activity, Sequence, Domain Model, State Machine) đến phân bổ trách nhiệm bằng 9 nguyên lý GRASP và thiết kế OOD.
* **Lớp trong — Bộ tứ kỹ nghệ phần mềm hiện đại (2002–2015)**: Giải quyết các bài toán thời gian thực, đồ họa 3D, mạng phân tán và lưu trữ mà một giáo trình hướng đối tượng nhập môn đơn thuần chưa bao phủ sâu.

| STT | Tài liệu nền tảng | Tác giả | Nội dung áp dụng trực tiếp vào mã nguồn | Thành viên phụ trách chính |
|:---:|:---|:---|:---|:---:|
| 1 | *Applying UML and Patterns* (3rd ed.) | Craig Larman | Khung phân tích OOA/OOD, 9 nguyên lý GRASP, Đặc tả Use Case & Operation Contract | Duy Nam & Trung Kiên |
| 2 | *Game Programming Patterns* | Robert Nystrom | Fixed Timestep Game Loop, State, Command (`InputBufferQueue`), Flyweight (`LpcSpriteSheet`), Object Pool (`GodotNodePool`), Spatial Partition (`SpatialGridAoI`, `Map720RuntimeOptimizer`) | Trung Kiên & Đức Anh |
| 3 | *Multiplayer Game Programming* | Joshua Glazer & Sanjay Madhav | Authoritative Server, Snapshot Interpolation (LERP), Interest Management (`GodotCullArea`), Replication (`GodotPhotonView`) | Nguyễn Đức Huy & Duy Nam |
| 4 | *Patterns of Enterprise Application Architecture* | Martin Fowler | Repository (`IMatchRepository`), Data Mapper (`JsonFileMatchRepository`), Service Layer & Facade (`TaloService`, `CloudSaveCoordinator`) | Huy Hoàng & Trung Kiên |
| 5 | *Implementing Domain-Driven Design* | Vaughn Vernon | Aggregate Root, Immutable Value Object (`Vector2D`), Domain Events (`ArenaEventBus`), Bounded Context giữa Meta & Combat | Duy Nam & Đức Anh |

### 1.1.3. Lý do chọn đề tài đối với học phần Lập trình Hướng đối tượng tại HUCE

1. **Bao phủ trọn vẹn 4 trụ cột OOP và hệ sinh thái Design Patterns**: Tính đóng gói, kế thừa, đa hình và trừu tượng hóa xuất hiện tự nhiên trong mọi tầng nghiệp vụ — từ hệ thống kỹ năng (`ISkillAction`), mục tiêu chiến đấu đa hình (`IHybridCombatTarget`), máy trạng thái (`IHeroState`, `IPlayerState`), mẫu khung màn hình (`BaseUiScreenController` Template Method) đến Adapter/Facade giao tiếp đa ngôn ngữ C# ↔ GDScript (`TaloService`).
2. **Chứng minh khả năng chuyển giao kiến trúc xuyên ngôn ngữ (Java → C# `.NET 8`)**: Việc giữ nguyên tư duy phân tách tầng nghiệp vụ thuần khỏi tầng hiển thị giúp nhóm phát triển thành công cả phiên bản Java/Android thuần (GĐ1) lẫn phiên bản Godot 4.7.2 3D hoàn chỉnh (GĐ2) mà không phải đánh đổi kỷ luật hướng đối tượng.
3. **Khả năng kiểm chứng trực quan trên thiết bị sinh viên phổ thông**: Sản phẩm chạy mượt ngay trên laptop sử dụng card tích hợp `Intel(R) UHD Graphics` mà không cần GPU rời đắt tiền, tạo điều kiện demo trực tiếp toàn bộ vòng đời người dùng từ đăng nhập đến kết thúc trận đấu trước hội đồng giảng viên.

---

## 1.2. MÔ TẢ CHI TIẾT BÀI TOÁN NGHIỆP VỤ

### 1.2.1. Thông tin nhận dạng sản phẩm và Tầm nhìn (Product Vision)

> **Tầm nhìn sản phẩm (Product Vision):**  
> *"Xây dựng một đấu trường sinh tồn kết hợp hành động MOBA góc nhìn 3D Isometric công bằng, mượt mà ngay trên phần cứng tích hợp Intel UHD Graphics, nơi người chơi trải nghiệm vòng lặp khép kín từ quản lý hồ sơ đám mây, xây dựng chiến thuật ngoài trận cho đến giao tranh thời gian thực nhịp độ cao mà không bị gián đoạn bởi thao tác mua bán cồng kềnh hay lỗi mất kết nối."*

| Thuộc tính hệ thống | Đặc tả thực tế theo mã nguồn (`c5e2223`) |
|:---|:---|
| **Tên hệ thống** | **Survival Heroes 3D — Ruins of Avalon (Tàn Tích Avalon)** (kế thừa từ **Aethelgard Engine 2.5D** ở GĐ1) |
| **Luồng chạy chính (Active Playable Flow)** | `Login.tscn` → `Lobby.tscn` (`HeroSelect`, `AetherCircuit`, `ShopMarket`, `Inventory`, `MatchmakingOverlay`) → `LoadingScreen.tscn` (`SceneLoadingRequest`) → `PlaytestMap720.tscn` (`Map720.tscn` + `ArenaHudHost` + `HybridMatchDirector`) |
| **Phân hệ mạng đồng song hành (Photon Stack)** | `GodotPhotonService` + `GodotPhotonView` + `GodotCullArea` + `ArenaGameManager` + `HeroCharacter` + `SafeZoneController` + `FogOfWarSystem` (hỗ trợ cả `Photon Cloud` khu vực `"asia"` lẫn `Local Simulation Mode` phòng `"SH-8899"` và dùng lại cho `scenes/legacy/MainArena.tscn`) |
| **Tích hợp Cloud Backend** | `Talo Game Services v1.3.0` (`TaloService` + `talo_auth_bridge.gd` + `talo_saves_bridge.gd` + `CloudSaveCoordinator`) có tự động chuyển sang Offline Fallback cục bộ (`user://*.json`) |
| **Cấu hình Engine GĐ2** | Godot `4.7.2` Mono (`Godot.NET.Sdk/4.7.2`), `net8.0`, `Jolt Physics`, renderer `GL Compatibility`, cửa sổ `1280×720` (viewport chuẩn `1366×768`, `canvas_items`/`expand`, `vsync_mode=0`) |
| **Cấu hình GĐ1 (Pure OOP)** | Java SE 17/21+ (`java.net.Socket`, `LanDiscovery` UDP `8888`, `MiniMqttClient` vượt 4G NAT, Dedicated Server `33ms` / `~30.3 Hz`) & Android Multi-Touch |

Để mô tả trọn vẹn nghiệp vụ của hệ thống, bài toán được phân tách thành **hai vòng lặp cốt lõi liên kết chặt chẽ với nhau**: **Vòng lặp Ngoài trận (Meta Loop)** và **Vòng lặp Trong trận (Core Battle Royale × MOBA Loop)**.

---

### 1.2.2. Vòng lặp Ngoài trận (Meta Loop — `scenes/ui/` & `Godot3DArena.Core`/`Services`)

Vòng lặp Ngoài trận chịu trách nhiệm định danh người chơi, cá nhân hóa lối chơi theo hướng công bằng (không Pay-to-Win), giao dịch kinh tế ảo và điều phối ghép trận trước khi nạp đấu trường 3D nặng:

1. **Xác thực Tài khoản & Đồng bộ Hồ sơ (`Login.tscn` — `LoginController`, `TaloService`, `PlayerProfileState`)**:
   * Người chơi có thể **Đăng nhập**, **Đăng ký tài khoản mới**, bật/tắt ẩn mật khẩu, gửi yêu cầu **Khôi phục mật khẩu qua Email** và lưu phiên ghi nhớ tại `user://login_prefs.cfg`.
   * Khi gọi `TaloService.LoginAsync` hoặc `RegisterAsync`, hệ thống trao đổi bất đồng bộ qua cầu nối `talo_auth_bridge.gd` tới `Talo Game Services` với ngưỡng chờ an toàn `8–10 giây`. Nếu máy không có kết nối mạng hoặc thiếu Access Key, hệ thống tự động kích hoạt `ApplyLocalOfflineLogin` để người chơi vẫn vào được game bằng hồ sơ cục bộ và đồng bộ lại 7 thuộc tính (`display_name`, `level`, `exp`, `level_v2`, `gold`, `diamonds`, `tokens`) khi có mạng.
   * Sau khi định danh thành công, `CloudSaveCoordinator` nạp song song dữ liệu `aether_circuit` và `inventory_data` từ Talo Cloud hoặc bản dự phòng `user://aether_circuit_local.json` và `user://inventory_local.json`.
2. **Sảnh chờ Trung tâm (`Lobby.tscn` — `LobbyController`, `GameSettings`, `CurrencyTopBarBinder`)**:
   * Hiển thị thanh tài nguyên 3 loại tiền tệ (`Gold`, `Diamonds`, `Tokens`) luôn đồng bộ tức thời qua sự kiện `PlayerProfileState.ProfileChanged`.
   * Cho phép chọn chế độ thi đấu qua `GameSettings`: **`Solo` (1 người)**, **`Duo` (2 người)** hoặc **`Squad` (4 người)** và chế độ điều khiển (`Mouse` hoặc `Keyboard`).
   * Cung cấp thanh điều hướng 8 tính năng bên trái được đăng ký linh hoạt theo Nguyên lý Đóng–Mở (`RegisterFeatureScene` / `RegisterFeaturePanel`) giúp mở nhanh `HeroSelect`, `AetherCircuit`, `ShopMarket`, `Inventory`, `SettingsOverlay` hoặc khởi chạy tìm trận.
3. **Chọn Hệ Tướng & Xem trước 3D (`HeroSelect.tscn` — `HeroSelectController`, `HeroSelectState`, `HeroStagePreview`)**:
   * Hỗ trợ **4 hệ phái nhân vật**: **`CHIẾN BINH` (`Warrior`)**, **`PHÁP SƯ` (`Mage`)**, **`SÁT THỦ` (`Assassin`)** và **`XẠ THỦ` (`Archer`)**.
   * Mỗi hệ phái có 5 chỉ số tổng quan (`Attack`, `Defense`, `Speed`, `Difficulty`, `Magic`) vẽ trực tiếp bằng biểu đồ đa giác 5 trục `HeroRadarChartView` cùng 4 mô tả kỹ năng (`Q/W/E/R`).
   * Riêng hệ `Mage` (`Has3DModel = true`) hỗ trợ sân khấu xem trước 3D `HeroStagePreview.tscn` (`SubViewport`) cho phép kéo chuột xoay mô hình `MageVisual3D` 360 độ. Người chơi có thể đặt tên tùy ý hoặc sinh tên ngẫu nhiên; tên mới được lưu tại `user://hero_select_local.json` và đồng bộ ngược lên `PlayerProfileState`.
4. **Bảng Ngọc Chiến thuật — Mạch Aether (`AetherCircuit.tscn` — `AetherCircuitController`, `AetherCircuitState`)**:
   * Hệ thống gồm **3 trang bảng ngọc mặc định** (*Pháp Sư*, *Đấu Sĩ*, *Sát Thủ*), mỗi trang có **12 ô ngọc** (`SlotCount = 12`, cấp tối đa `50`) và **1 ô Lõi Aether** chọn từ 3 lõi đặc trưng (`set_day_chuyen`, `hoa_bao_no`, `khien_aether`).
   * Kho danh mục gồm **30 loại ngọc** chia theo 6 dòng thuộc tính (`menh` HP, `vatly` Sát thương Vật lý, `gio` Tốc chạy %, `tg` Giảm hồi chiêu %, `hoa` Chí mạng %, `set` Sát thương Phép) × **5 bậc (I đến V)**, cho phép **ghép 2 viên bậc thấp thành 1 viên bậc cao kế tiếp** (`CraftCost = 2`).
   * **Quy tắc chống gian lận đám mây**: Dữ liệu đẩy lên Talo Cloud chỉ chứa `active_page`, `gem_inventory` và danh sách ID ngọc trong từng trang; tổng chỉ số cộng thêm (`AetherTotalStats`) luôn được tái tính toán phía client bằng `CalculateStats(AetherPageData)` để tránh can thiệp trực tiếp vào chỉ số chiến đấu.
5. **Cửa hàng & Chợ Đấu Giá (`ShopMarket.tscn` — `ShopMarketController`, `ShopMarketState`)**:
   * Gồm 4 phân khu kinh tế: **`Shop`** (`6` gói ưu đãi), **`AuctionMarket`** (`6` tin rao sẵn và cho phép người chơi tự đăng bán hoặc hủy bán viên ngọc Aether của mình theo cơ chế P2P `CreatePlayerGemListing`/`CancelOwnListing`), **`MysteryChest`** (nổi bật với `RƯƠNG HUYỀN THOẠI` giá `180 Diamonds` giảm `30%` cùng `3` loại rương) và **`TokenExchange`** (`6` gói quy đổi Token).
   * Mọi giao dịch đều kiểm tra số dư và đồng bộ ngay qua `TaloService.TryAdjustCurrencyAndSync` cùng `CloudSaveCoordinator`.
6. **Túi đồ Meta Công bằng (`Inventory.tscn` — `InventoryController`, `InventoryState`)**:
   * Phân loại vật phẩm thành 5 nhóm (`All`, `Potion`, `Tactical`, `AetherGem`, `Chest`) với `9` vật phẩm danh mục có thể mở rương, sử dụng hoặc bán lấy Vàng.
   * Cung cấp **Đai tiếp tế 3 ô (`BeltSlotCount = 3`)** gắn phím nhanh `[F]`, `[G]`, `[C]` chỉ cho phép mang vật phẩm tiêu hao/chiến thuật giới hạn vào trận nhằm giữ sự công bằng giữa người chơi mới và người chơi lâu năm.
7. **Ghép trận 2 Pha `12/12` & Tải Trận Bất đồng bộ (`MatchmakingOverlay`, `SceneLoadingRequest`, `LoadingScreen.tscn`)**:
   * **Pha 1 (`Searching`)**: Hiển thị thanh trạng thái ghép trận nhỏ gọn phía trên màn hình (`1/12 → 12/12` chiến binh, đọc `GodotPhotonService.CurrentRoom.PlayerCount` nếu đang kết nối phòng thật) mà **không khóa màn hình Sảnh chờ**, giúp người chơi vẫn chỉnh bảng ngọc hoặc xem tướng trong lúc đợi.
   * **Pha 2 (`MatchFound` → `AcceptedLaunching`)**: Khi đủ `12/12`, hộp thoại xác nhận trận hiện ra với 12 ô trạng thái sẵn sàng và bộ đếm ngược **`10 giây`**. Sau khi xác nhận, `LobbyController` đóng gói thông số trận vào `SceneLoadingRequest.PrepareMatch(...)` (đích `res://scenes/playtest/PlaytestMap720.tscn`), ghi nhận sự kiện phân tích `match_started` lên Talo, rồi chuyển qua `LoadingScreenController`.
   * Màn hình tải trận sử dụng `ResourceLoader.LoadThreadedRequest` đọc tiến độ không treo luồng chính (có cơ chế fallback an toàn về `ChangeSceneToFile` nếu trình biên dịch shader `GL Compatibility` chặn luồng phụ), duy trì tối thiểu `1.65s` hiển thị kèm `8` mẹo sinh tồn xoay vòng.

---

### 1.2.3. Vòng lặp Trong trận (Core Battle Royale × MOBA Loop — `PlaytestMap720.tscn`)

Khi hoàn tất nạp bản đồ, hệ thống bước vào đấu trường sinh tồn 3D `PlaytestMap720.tscn` do `Map720PlaytestController.gd`, `ArenaHudHost.cs` và `HybridMatchDirector.cs` phối hợp vận hành:

#### A. Không gian Đấu trường 3D `Map720` (`720m × 720m` — 6 vùng, 22 địa danh)

Thế giới chiến đấu có kích thước **`720m × 720m`** (`half = 360m`, bóc tách từ bản đồ ngữ nghĩa `1024×1024 px` với tỉ lệ `0.703125 m/px`), được phân thành **6 vùng sinh thái** và **22 địa danh tiếng Việt** định nghĩa trong `assets/maps/map720/poi_manifest.json`:

| STT | Mã vùng (`region_id`) | Tên vùng sinh thái | Danh sách địa danh (`22` POI tiếng Việt) | Đặc trưng thiết kế không gian |
|:---:|:---|:---|:---|:---|
| 1 | `nw_exile_prison` | Tây Bắc: Pháo Đài & Ngục Lưu Đày | Nơi Lưu Đày, Nhà Giam, Vườn Hoa | Tường đá dày, hành lang hẹp tạo điểm phục kích |
| 2 | `ne_tribal_ruins` | Bắc & Đông Bắc: Bộ Lạc & Di Tích Tiên Tổ | Bộ Lạc Man Tộc, Di Tích Thất Lạc, Di Tích Tiên Tổ, Vực Sâu Hoang Vu | Phong cách `ruin_rim`, lều tròn bộ lạc mở cửa bản lề, mật độ bụi cỏ cao |
| 3 | `center_citadel` | Trung Tâm: Quảng Trường & Thành Cổ | Khu Xưởng, Quảng Trường Trung Tâm, Khu Nhà Ở, Khu Chợ | Phong cách `urban_compound`, điểm nóng giao tranh giữa bản đồ |
| 4 | `west_cathedral` | Tây: Giáo Đường Huyết Sắc | Giáo Đường Huyết Sắc | Kiến trúc đại sảnh lớn, nhiều cột che tầm nhìn |
| 5 | `sw_goldtown_mine` | Tây Nam: Tàng Kim Trấn & Khu Mỏ | Tàng Kim Trấn, Mỏ Kho Báu, Đường Ray | Cụm nhà giao thương đậm tài nguyên, hành lang đường ray |
| 6 | `se_crypt_temple` | Đông & Đông Nam: Phế Thôn, Nghĩa Địa & Thần Điện | Đường Mòn U Ám, Địa Lao, Trạm Gác, Mê Cung Hài Cốt, Phế Thôn, Nghĩa Địa, Thần Điện Hắc Ám | Khu vực đa tầng chướng ngại, 7 POI liên hoàn thuận lợi rút lui |

![Bản đồ 22 địa danh Survival Heroes Map720](../images/BanDo_SurvivalHeroes_22_DiaDanh.png)

*Hình 1.1: Bản đồ chiến thuật tham chiếu 2D với 6 vùng sinh thái và 22 địa danh tiếng Việt — dữ liệu nguồn cho quy trình chuyển đổi 2D → 3D xây dựng đấu trường `Map720` (`720×720m`).*

Toàn bộ bản đồ được cấu thành từ **106 công trình kiến trúc tách bộ phận** (`63` tàn tích `ruin_rim` + `43` công trình đô thị `urban_compound`), `1,926` cây xanh, `12,453` khối đá, **160 bụi rậm tàng hình** (`132` bụi khu tàn tích + `28` bụi khu đô thị), `8` bãi quái rừng tái sinh sau `22s`, cùng các vật thể phá hủy được (`WoodenCrate`/`Barrel` `110 HP`, `WoodenBarricade` `180 HP`, `IronChest` `190 HP`, `GoldenChest` `280 HP`).

![Đấu trường 3D Map720 Quảng Trường Trung Tâm](../images/Hinh_10_Map720_QuangTruong_DoThi.png)

*Hình 1.2: Hình ảnh thực tế trong đấu trường 3D `PlaytestMap720.tscn` tại Quảng Trường Trung Tâm (`center_citadel`) với nhân vật `MaleRoverMage`, góc nhìn Isometric `-48°` và hệ thống ánh sáng/bóng đổ trên `GL Compatibility`.*

#### B. Điều khiển Isometric, Ẩn thân Bụi rậm và Cắt mái nhà Nội thất

* **Di chuyển kép linh hoạt (`Map720PlaytestController.gd`)**: Hỗ trợ đồng thời bàn phím `WASD` (kèm `Shift` chạy nhanh) và chuột phải **Click-to-Move**, camera góc nghiêng cố định `-48°` (`CAM_Z_RATIO = 10.8 / 13.0`), cùng kỹ năng né tránh **`Space` Dash** (tốc độ `26 m/s`, thời lượng `0.16s`, hồi chiêu `0.90s`).
* **Tàng hình trong 160 bụi rậm (`StealthBushZone3D` & `FogOfWarSystem`)**: Khi nhân vật bước vào vùng bụi rậm, nhân vật chuyển sang trạng thái bán trong suốt (`ALPHA_HASH`) và ẩn khỏi tầm nhìn đối thủ bên ngoài (trên stack Photon, `FogOfWarSystem` bổ sung thêm cơ chế che khuất tường Ray-AABB trong tầm nhìn `28.0m`, lộ diện ở khoảng cách `<= 3.2m` và mắt soi `ScoutWard3D` tầm `12m` xuyên tường/bụi).
* **Cắt mái nhà tự động (`BuildingPrefabController.gd` & `tribal_hut_controller.gd`)**: Mỗi công trình đều sở hữu vùng cảm biến `InteriorTrigger` (`Area3D`) cùng các nút mái tách riêng (`Roof`, `Roof_Upper`), cửa xoay bản lề (`DoorPivot*`, góc mở `100°` trong `0.25s`) và cổng trượt (`GatePivot*`, trượt `+2.0m`). Khi người chơi bước qua ngưỡng cửa, mái nhà lập tức mờ/ẩn để lộ trọn vẹn nội thất và rương đồ bên trong; khi rời khỏi nhà, mái khôi phục nguyên trạng.

#### C. Hệ thống Trang bị Hybrid 74 Vật phẩm 6 Bậc & Lên đồ Zero-Stop `[F1–F4]`

Trái tim nghiệp vụ của lối chơi lai MOBA × Battle Royale nằm tại tệp dữ liệu `res://assets/data/hybrid_items.json` do `HybridItemDatabase` nạp và `HybridInventory` tính toán:

* **Quy mô danh mục**: Tổng cộng **74 vật phẩm** phân bố trên 5 nhóm — **`WEAPON` (20 món)**, **`ARMOR` (16 món)**, **`BOOTS` (17 món)**, **`ACCESSORY` (17 món)** và **`CONSUMABLE` (4 món tiêu hao kích hoạt chủ động: Cuộn Hồi Máu, Cuộn Tốc Hành, Khiên Chiến Thuật, Thuốc Ngụy Trang)**.
* **Cây tiến hóa 6 bậc (`T1 → T6`) và quy tắc kinh tế**:
  * **T1 (Trắng — Phôi Thích Ứng)**: Mua nhanh `400G`, nâng lên T2 `400G`, rã nhận `100G`.
  * **T2 (Lục)** → **T3 (Lam)** → **T4 (Tím — mở khóa 14 Nội tại đặc biệt)** → **T5 (Cam — bậc chế tạo tối đa)**: Chi phí nâng bậc lần lượt `600G` / `900G` / `1,200G`; chi phí đổi nhánh ngang cùng bậc lần lượt `200G` / `300G` / `400G`.
  * **T6 (Đỏ Thính — Độc quyền Airdrop)**: Gồm *Long Đao Hủy Diệt* (`wpn_red_dragonblade`, `+92 ADAPTIVE`, `passive_dragon_slayer`) và *Giáp Titan Bất Diệt* (`arm_red_titan`, `+1,350 HP`, `+105 ARM/MR`, `passive_thorn_reflect`), chỉ rơi từ Thính đỏ thả từ bầu trời (đợt đầu sau `22s`, định kỳ mỗi `34s`), rã nhận `1,400G`.
* **Thao tác Zero-Stop `[F1–F4]` (`HybridZeroStopOverlay`)**: 4 thẻ trang bị góc dưới bên trái ứng với `[F1]` Vũ khí, `[F2]` Giáp, `[F3]` Giày, `[F4]` Phụ kiện. Nhấn nhanh (short tap, debounce `0.25s`) để mua phôi hoặc nâng thẳng lên nhánh gợi ý mà **không dừng di chuyển**; giữ phím `0.40s` hoặc chuột phải để mở bảng soi/đổi nhánh khắc chế.
* **Hệ thống Gợi ý Khắc chế Suy giảm Mũ 30 giây (`PickSuggestedBranch`)**: Mỗi khung hình, `HybridInventory` cập nhật lượng sát thương vật lý và sát thương phép vừa gánh chịu theo hệ số suy giảm $e^{-\Delta t / 30}$. Khi chênh lệch vượt ngưỡng `+20`, hệ thống tự động đề xuất nhánh Giáp Vật lý hoặc Kháng Phép tương ứng ngay trên nút nâng cấp `[F2]`.

#### D. Công thức Chiến đấu Hybrid (Adaptive Power, Giảm trừ Giáp `K=100`, 14 Nội tại)

Mọi mục tiêu trong đấu trường — Người chơi cục bộ (`HybridMatchDirector`), `11` AI Bot có tên riêng (`Vân Tiễn`, `Huyền Hỏa`, `Ảnh Sát`, `Thiết Quyền`, `Lôi Thần`, `Huyết Kiếm`, `Bạch Long`, `Minh Nguyệt`, `Bão Vũ`, `Hoàng Kim`, `Tinh Vân`), quái rừng (`HybridCombatant3D`) và rương/thùng phá hủy (`HybridDestructibleProp`) — đều triển khai giao diện chung `IHybridCombatTarget`.

1. **Tổng hợp chỉ số & Chuyển đổi Adaptive Power (`HybridInventory`)**:
   * Chỉ số cuối cùng của nhân vật được cộng dồn từ chỉ số gốc, trang bị và bảng ngọc `AetherCircuitState` (nếu bật `UseAetherCircuitBonuses`: `MaxHp×2.5`, `PhysicalDamage×1.4`, `MagicDamage×1.8`, `Crit%`, `MoveSpeed%`) theo công thức:
     $$\text{Stat}_{final} = \text{Clamp}\Bigl((\text{Base} + \text{FlatAdd}) \times (1 + \text{PctAdd}) \times \text{PctMult},\; \text{Min},\; \text{Max}\Bigr)$$
     với các ngưỡng giới hạn cứng (`CDR` $\in [0, 0.45]$, `LIFESTEAL` $\in [0, 0.60]$, `MOVE_SPEED` $\in [180, 650]$, `CRIT_RATE` $\in [0, 1.0]$).
   * Thuộc tính **`ADAPTIVE_POWER`** tự động chuyển hóa theo hệ phái nhân vật: hệ Phép (`Mage`) nhận **`1.75×`** `MAGIC_POWER`, trong khi các hệ Vật lý (`Warrior`, `Assassin`, `Archer`) nhận **`1.0×`** `ATTACK`.
2. **Đòn đánh thường & Kỹ năng `Q / E / R`**:
   * Đòn đánh thường (`LMB`): Hệ Phép tính `0.55×ATK + 0.75×MP`, hệ Vật lý tính `1.0×ATK`; đòn chí mạng nhân **`1.75×`**.
   * Bộ 3 kỹ năng **`Q` / `E` / `R`**: Tiêu hao năng lượng `18 / 22 / 35 MP`, thời gian hồi chiêu cơ bản `4.5s / 7.5s / 14.0s` nhân `(1 - CDR)` (tối thiểu `1.2s`), sát thương `Base (90/85/195) + Scale × Ratio (1.35/1.15/2.15)`.
3. **Công thức Giảm trừ Giáp / Kháng phép (`ArmorConstantK = 100`)**:
   $$\text{effDef} = \text{Defense} \times \bigl(1 - \text{Clamp}(\text{PctPen}, 0, 0.9)\bigr) - \text{FlatPen}$$
   $$\text{Mult} = \begin{cases} \dfrac{100}{100 + \text{effDef}} & \text{nếu } \text{effDef} \ge 0 \\[10pt] 2 - \dfrac{100}{100 - \text{effDef}} & \text{nếu } \text{effDef} < 0 \end{cases}, \qquad \text{FinalDmg} = \max\bigl(1,\; \text{RawDmg} \times \text{Mult}\bigr)$$
4. **Thực thi đủ 14 Nội tại bậc T4–T6**: Bao gồm giảm hồi máu `40%` (`passive_anti_heal_40`), xuyên giáp `35%` (`passive_armor_pen_35`), bùng nổ phép (`passive_spell_burst`), trảm sát mục tiêu dưới `35%` máu (`passive_execute_slash`), phản `22%` sát thương chuẩn (`passive_thorn_reflect`), làm chậm `25%` (`passive_frost_shield`), hào quang lửa `48 DPS` (`passive_sunfire_aura`), khiên phép `260` (`passive_magic_barrier`), tăng tốc chạy sau khi tung chiêu (`passive_sprint_boost`), khiên sinh mệnh dưới `25%` HP (`passive_stasis_guard`), hào quang giáp đồng đội (`passive_team_aegis`), hồi sinh `40%` HP (`passive_revive_angel`), hút máu kỹ năng/đánh thường (`passive_vamp_frenzy`) và sát thương theo `6%` máu tối đa mục tiêu (`passive_dragon_slayer`).

#### E. Hòm Xác (`DeathBox`), Chống Swap-Laundering & Vòng Bo 5 Giai đoạn

* **Cơ chế Nhặt đồ & Khóa chống Swap-Laundering (`HybridLootContainer3D`)**: Khi một chiến binh bị hạ gục, toàn bộ trang bị và tiền thưởng (`StoredGold = 200 + 30% vàng nạn nhân + thưởng chuỗi hạ gục`) rơi ra thành một `DeathBox`. Mỗi `HybridItemInstance` mang hai trường truy xuất nguồn gốc bất biến là `VictimId` và `VictimTeamId` (đồ tự mua hoặc mở rương mang giá trị `-1`). Phương thức `CanSalvageItem` chỉ cho phép rã lấy Vàng đối với vật phẩm nằm trong `DeathBox` có `VictimId != -1`, `VictimId != looter.PlayerId` và thuộc đội địch — triệt tiêu hoàn toàn hành vi tráo đồ cá nhân vào hòm xác để "rửa vàng".
* **Vòng bo thu hẹp 5 giai đoạn (`HybridSafeZone3D`)**: Khởi tạo với bán kính `345.6m` (`360 × 0.96`), tâm vòng bo tiếp theo dịch chuyển ngẫu nhiên trong ngưỡng `0.82 × (CurrentRadius - NextRadius)`, gây sát thương chuẩn mỗi `1.0s` cho mọi chiến binh đứng ngoài vùng an toàn:
  * **Pha 1**: Tỉ lệ `0.68` (tối thiểu `28m`), chờ `34s`, co `32s`, sát thương **`16 DPS`**.
  * **Pha 2**: Tỉ lệ `0.42` (tối thiểu `18m`), chờ `32s`, co `28s`, sát thương **`28 DPS`**.
  * **Pha 3**: Tỉ lệ `0.22` (tối thiểu `12m`), chờ `28s`, co `24s`, sát thương **`48 DPS`**.
  * **Pha 4**: Tỉ lệ `0.10` (tối thiểu `8m`), chờ `24s`, co `22s`, sát thương **`76 DPS`**.
  * **Pha 5**: Tỉ lệ `0.03` (tối thiểu `5m`), chờ `20s`, co `20s`, sát thương **`120 DPS`**.
* **Tối ưu phần cứng máy yếu tức thời `[F8]` (`Map720RuntimeOptimizer` & `DarkAvalonAtmosphere`)**: Nhấn `[F8]` trong trận cho phép xoay vòng trực tiếp 3 cấu hình `UltraLowPotato → LowIntelUhd → High` không cần tải lại cảnh. Tại chế độ `UltraLowPotato`, hệ thống áp dụng đồng bộ 6 kỹ thuật tối ưu: (1) Cắt `Camera Far = 74m` kèm sương mù chiều sâu `46–74m`; (2) Tắt bóng động `DirectionalLight3D` và thay bằng `PotatoBlobShadow` 64×64; (3) Hạ tỷ lệ render 3D xuống `78%` (`Bilinear`, tắt MSAA) nhưng giữ nguyên độ nét 100% cho 2D HUD; (4) Lớp phủ tối 4 góc `128×128` che mép sương mù; (5) Bật shader địa hình nhanh `low_spec_fast_pbr = true` và tắt hiệu ứng hậu kỳ nặng; (6) Tiết lưu vật lý/AI của bot và quái ở khoảng cách `> 65m` xuống còn `1/4` tần số tick (`HybridCombatant3D`), kết hợp phân mảnh `10×10` ô (`72×72m`) và pool tối đa `2–8` đèn đuốc `OmniLight3D`.

---

### 1.2.4. Tính kế thừa từ Nền tảng Giai đoạn 1 (`Aethelgard Engine` — Java SE & Android)

Song song với bản 3D hoàn chỉnh ở Giai đoạn 2, kho mã nguồn vẫn duy trì trọn vẹn Giai đoạn 1 (`Src_Game/` + `Android_Game/` + `Tests/`) làm đối chứng học thuật OOP thuần không dùng engine:

* **Kiến trúc Server Phán quyết (Authoritative Server)**: `DedicatedGameServer` chạy vòng lặp vật lý độc lập với chu kỳ `33 ms` (`~30.3 Hz`), kiểm soát đăng ký người chơi, va chạm `Hitbox` AABB, phân vùng `combat.SpatialGridAoI`, kỹ năng AOV (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) và phát sóng `WorldSnapshotPayload`.
* **Mạng lai LAN + 4G MQTT & Nội suy LERP**: Hỗ trợ tìm phòng tự động trong mạng LAN qua `LanDiscovery` (UDP cổng `8888`) và chơi xuyên 4G NAT qua `MiniMqttClient` + `CloudServerBridge`. Phía Client dùng `SnapshotInterpolator` nội suy tuyến tính vị trí:
  $$P_{\text{render}}(t) = P_{\text{old}} + \bigl(P_{\text{new}} - P_{\text{old}}\bigr) \times \alpha, \qquad \alpha = \frac{t - t_{\text{old}}}{t_{\text{new}} - t_{\text{old}}}$$
* **Lưu trữ Lịch sử trận đấu**: Tầng `persistence` áp dụng Repository Pattern (`IMatchRepository` / `JsonFileMatchRepository`) lưu đối tượng `MatchSummary` an toàn luồng xuống tệp JSON.

---

## 1.3. DANH SÁCH YÊU CẦU CHỨC NĂNG (FUNCTIONAL REQUIREMENTS)

Bảng dưới đây đặc tả đầy đủ **16 yêu cầu chức năng (`FR-01` đến `FR-16`)** bao phủ toàn bộ vòng đời ứng dụng từ xác thực đám mây, chuẩn bị ngoài trận, ghép trận, chiến đấu sinh tồn 3D đến lưu trữ lịch sử, gắn trực tiếp với tác nhân và phân hệ cài đặt thực tế trong mã nguồn `c5e2223`:

| Mã YC | Nhóm & Mô tả Yêu cầu Chức năng | Tác nhân | Mức ưu tiên | Module / Lớp cài đặt thực tế |
|:---:|:---|:---|:---:|:---|
| `FR-01` | **Đăng nhập, Đăng ký & Quên mật khẩu**: Cho phép tạo tài khoản mới, đăng nhập bằng định danh/mật khẩu, lưu ghi nhớ đăng nhập cục bộ, gửi yêu cầu khôi phục mật khẩu và tự động chuyển sang chế độ Offline Fallback nếu mất mạng hoặc quá thời gian chờ `8–10s`. | Người chơi, Talo Cloud | Bắt buộc | `LoginController`, `TaloService`, `talo_auth_bridge.gd`, `PlayerProfileState` |
| `FR-02` | **Quản lý Hồ sơ & Tiền tệ Đa loại**: Hiển thị và đồng bộ đồng nhất tên nhân vật, cấp độ, tiến trình kinh nghiệm và 3 loại tiền tệ (`Gold`, `Diamonds`, `Tokens`) trên toàn bộ 7 màn hình UI; tự động gom gói đẩy 7 thuộc tính hồ sơ lên Talo Cloud (`debounce_update`). | Người chơi, Talo Cloud | Bắt buộc | `PlayerProfileState`, `CurrencyTopBarBinder`, `TaloService` |
| `FR-03` | **Chọn Hệ phái Nhân vật & Xem trước 3D**: Cho phép chọn 1 trong 4 hệ tướng (`Warrior`, `Mage`, `Assassin`, `Archer`), xem biểu đồ radar 5 trục, đọc thông tin 4 kỹ năng, xoay mô hình 3D `MageVisual3D` trong `SubViewport` và đổi tên nhân vật tùy chỉnh/ngẫu nhiên. | Người chơi | Bắt buộc | `HeroSelectController`, `HeroSelectState`, `HeroRadarChartView`, `HeroStagePreview` |
| `FR-04` | **Tùy biến Bảng ngọc Mạch Aether & Ghép ngọc**: Quản lý 3 trang bảng ngọc (12 ô ngọc + 1 Lõi Aether), lọc 30 loại ngọc theo 3 nhánh, ghép `2` viên bậc thấp thành `1` viên bậc cao kế tiếp (`I→V`), tính lại chỉ số tổng ngay tại client và lưu kép cục bộ + Talo Cloud. | Người chơi, Talo Cloud | Bắt buộc | `AetherCircuitController`, `AetherCircuitState`, `CloudSaveCoordinator` |
| `FR-05` | **Giao dịch Cửa hàng, Chợ Đấu Giá & Túi đồ Đai tiếp tế**: Cho phép mua gói ưu đãi, mở Rương Huyền Bí, quy đổi Token, đăng/hủy bán ngọc Aether P2P trên `AuctionMarket`, quản lý túi đồ 5 danh mục và trang bị tối đa 3 vật phẩm vào Đai tiếp tế `[F]/[G]/[C]`. | Người chơi, Talo Cloud | Cao | `ShopMarketController`, `ShopMarketState`, `InventoryController`, `InventoryState` |
| `FR-06` | **Chọn Chế độ Đấu & Ghép trận 2 Pha (`12/12`)**: Chọn chế độ `Solo`/`Duo`/`Squad`, tìm trận không khóa thao tác UI ở Pha 1 (`Searching`, đọc số người thật nếu có phòng Photon), xác nhận sẵn sàng `12/12` trong `10s` ở Pha 2 (`MatchFound`) và phát sự kiện `match_started`. | Người chơi, Photon Cloud | Bắt buộc | `LobbyController`, `GameSettings`, `MatchmakingOverlay`, `GodotPhotonService` |
| `FR-07` | **Tải Đấu trường Bất đồng bộ (Async Loading)**: Đóng gói thông tin trận vào `SceneLoadingRequest` và nạp `PlaytestMap720.tscn` trên luồng nền qua `ResourceLoader.LoadThreadedRequest` (có fallback `ChangeSceneToFile`) kèm thanh tiến trình và `8` mẹo sinh tồn. | Người chơi | Bắt buộc | `SceneLoadingRequest`, `LoadingScreenController` |
| `FR-08` | **Kết nối Đa người chơi & Đồng bộ Mạng (GĐ1 & GĐ2)**: Hỗ trợ ghép phòng LAN UDP (`8888`), vượt NAT 4G qua MQTT (`MiniMqttClient`, `DedicatedGameServer` `~30 Hz`, `SnapshotInterpolator` LERP) ở GĐ1; và cầu nối `Photon Cloud` (`GodotPhotonService`, `GodotPhotonView`, `GodotCullArea` lưới `6×6` / `3×3`, `Local Simulation Mode`) ở GĐ2. | Người chơi, Photon Cloud | Bắt buộc | `DedicatedGameServer`, `NetworkGameClient`, `GodotPhotonService`, `GodotCullArea` |
| `FR-09` | **Di chuyển Isometric, Lướt né & Điều khiển Kép**: Điều khiển nhân vật trên bản đồ `720×720m` bằng `WASD` + `Shift` hoặc chuột phải Click-to-Move, thực hiện kỹ năng né `Space` Dash (`26 m/s`, `0.16s`, CD `0.90s`), kẹp chuyển động mặt phẳng `XZ`. | Người chơi | Bắt buộc | `Map720PlaytestController.gd`, `PlanarConstraintXZ`, `HeroLocalInputController` |
| `FR-10` | **Tàng hình Bụi rậm, Cắt mái nhà & Mở cửa Nội thất**: Kích hoạt trạng thái ẩn thân khi vào `160` bụi rậm (`StealthBushZone3D`, soi phá bằng `ScoutWard3D` / `FogOfWarSystem` trên stack Photon); tự động ẩn/mờ mái `106` công trình và xoay mở cửa bản lề `100°` khi bước vào vùng `InteriorTrigger`. | Người chơi, Bot AI | Bắt buộc | `BuildingPrefabController.gd`, `tribal_hut_controller.gd`, `StealthBushZone3D`, `FogOfWarSystem` |
| `FR-11` | **Hệ thống Trang bị 74 Món & Nâng cấp Zero-Stop `[F1–F4]`**: Nạp `74` vật phẩm 6 bậc từ `hybrid_items.json`, cho phép mua phôi (`400G`), nâng cấp `T1→T5`, đổi nhánh khắc chế khi giữ phím `0.40s`/chuột phải mà không dừng di chuyển, đồng thời tự động gợi ý nhánh phòng thủ theo sát thương nhận trong `30s`. | Người chơi, Bot AI | Bắt buộc | `HybridItemDatabase`, `HybridInventory`, `HybridZeroStopOverlay` |
| `FR-12` | **Chiến đấu MOBA, Kỹ năng `Q/E/R` & 14 Nội tại**: Thực thi đánh thường (`LMB`), 3 kỹ năng định hướng/diện rộng (`Q/E/R`), tính `Adaptive Power` (`1.0×`/`1.75×`), giảm trừ Giáp/Kháng phép (`K=100`), chí mạng `1.75×` và đầy đủ 14 nội tại bậc `T4–T6` trên mọi `IHybridCombatTarget`. | Người chơi, Bot AI | Bắt buộc | `HybridMatchDirector`, `HybridCombatant3D`, `HybridProjectile3D`, `ISkillAction` (GĐ1) |
| `FR-13` | **Nhặt Vật phẩm, Thính Đỏ Airdrop & Khóa DeathBox**: Sinh chiến lợi phẩm từ rương/thùng phá hủy (`HybridDestructibleProp`), quái rừng (`8` bãi), Thính đỏ thả định kỳ (`34s`, chứa đồ `T6`) và `DeathBox` khi hạ gục địch; thực thi luật `CanSalvageItem` khóa rã đồ cá nhân chống Swap-Laundering. | Người chơi, Bot AI | Bắt buộc | `HybridLootContainer3D`, `HybridItemInstance`, `HybridDestructibleProp` |
| `FR-14` | **AI Sinh tồn 5 Mức ưu tiên & Vòng bo 5 Giai đoạn**: Điều khiển `11` AI Bot tự biết chạy bo, giao tranh thả diều, theo đội trưởng Duo/Squad, tự nhặt/nâng đồ và phá thùng; thu hẹp Vòng bo qua `5` pha (`345.6m → 5m`, sát thương chuẩn `16 → 120 DPS`) cho tới khi phân định người sống sót cuối cùng. | Bot AI, Người chơi | Bắt buộc | `HybridCombatant3D`, `HybridSafeZone3D`, `SafeZoneController` (Photon) |
| `FR-15` | **HUD Chiến thuật, Bản đồ `[M]`, Túi đồ `[Tab]` & Thống kê `[I/X]`**: Hiển thị thanh máu/năng lượng dạng cầu (`HpMpOrbView`), `6` ô tiêu hao `[1–6]`, minimap `ArenaMapView`, bản đồ toàn khu 22 POI (`[M]`), túi đồ trong trận (`[Tab]`), bảng chỉ số/thống kê (`[I]`/`[X]`) và Kill Feed thời gian thực. | Người chơi | Bắt buộc | `ArenaHudHost`, `ArenaHud`, `MatchTelemetryState`, `TacticalMapOverlay`, `InGameInventoryOverlay`, `MatchStatisticsOverlay` |
| `FR-16` | **Cài đặt Hệ thống, Tối ưu `[F8]` & Lưu lịch sử**: Chuyển nóng cấu hình đồ họa `[F8]` (`UltraLowPotato`/`LowIntelUhd`/`High`), quản lý cài đặt điều khiển/đăng xuất qua `SettingsOverlay` (`[ESC]`), lưu kết quả trận đấu `MatchSummary` xuống JSON (GĐ1) và đồng bộ hồ sơ sau trận lên Talo Cloud (GĐ2). | Người chơi, Talo Cloud | Cao | `Map720RuntimeOptimizer`, `SettingsOverlay`, `BaseUiScreenController`, `JsonFileMatchRepository` |

---

## 1.4. YÊU CẦU PHI CHỨC NĂNG (NON-FUNCTIONAL REQUIREMENTS — CHUẨN FURPS+)

Áp dụng mô hình chất lượng **FURPS+** (*Functionality, Usability, Reliability, Performance, Supportability + Constraints*) của Craig Larman (Chương 5), hệ thống xác lập **8 nhóm yêu cầu phi chức năng (`NFR-01` đến `NFR-08`)** có tiêu chí đo lường rõ ràng:

| Mã NFR | Thuộc tính chất lượng (FURPS+) | Tiêu chuẩn định lượng & Ràng buộc kỹ thuật bắt buộc | Cơ chế đáp ứng trong kiến trúc thực tế |
|:---:|:---|:---|:---|
| `NFR-01` | **Hiệu năng đồ họa & Khung hình (`Performance`)** | Đạt tối thiểu **`45–60 FPS`** trên GPU tích hợp `Intel(R) UHD Graphics` (`1280×720`, không yêu cầu card đồ họa rời); không gây khựng khung hình kéo dài khi sinh hiệu ứng chiến đấu. | Renderer `GL Compatibility`, phân mảnh `10×10` (`72×72m`) qua `Map720RuntimeOptimizer`, 6 kỹ thuật `[F8] UltraLowPotato` (Render Scale `78%`, Blob Shadows, tiết lưu AI `>65m` còn `1/4` tick), tái sử dụng bộ nhớ `GodotNodePool<T>`. Thực nghiệm đạt trung bình **`79.7 FPS`** (`p50 = 12.18 ms`, `p95 = 19.95 ms`). |
| `NFR-02` | **Độ trễ mạng & Khả năng chịu lỗi ngoại tuyến (`Performance` / `Reliability`)** | Độ trễ mạng LAN `< 50 ms`; tần số đồng bộ trạng thái `12–20 Hz` kết hợp nội suy `60 FPS` mượt mà; không bao giờ bị khóa cứng ứng dụng khi mất Internet hoặc mất kết nối Cloud. | `SnapshotInterpolator` (LERP) + `MiniMqttClient` vượt 4G NAT (GĐ1); `GodotPhotonService` (`SendRate = 20 Hz`, `SerializationRate = 12 Hz`, `Local Simulation Mode`) + `GodotCullArea` lọc vùng `5` ô chữ thập; `TaloService` tự động chuyển sang `ApplyLocalOfflineLogin` sau timeout `8–10s`. |
| `NFR-03` | **Bảo mật xác thực & Chống gian lận nghiệp vụ (`Reliability` / `Security`)** | Bảo vệ mật khẩu và phiên xác thực qua Talo Cloud; ngăn chặn gian lận tốc độ/tọa độ, gian lận chỉ số bảng ngọc và gian lận rửa vàng từ hòm xác. | Dedicated Authoritative Server (GĐ1); `AetherCircuitState` chỉ tuần tự hóa ID và số lượng ngọc lên Cloud, luôn tính lại chỉ số tại client bằng `CalculateStats`; `HybridLootContainer3D.CanSalvageItem` đối chiếu `VictimId`/`VictimTeamId` trên `HybridItemInstance` chặn Swap-Laundering. |
| `NFR-04` | **Độ tin cậy & Toàn vẹn dữ liệu (`Reliability`)** | Ngắt kết nối đột ngột của một người chơi không làm sập trận đấu; dữ liệu bảng ngọc và túi đồ không bị thất thoát khi đóng ứng dụng hoặc lỗi mạng. | Xử lý ngắt kết nối mềm (*Graceful Disconnection*), danh sách VFX an toàn đa luồng `CopyOnWriteArrayList` (GĐ1); cơ chế ghi kép cục bộ (`LocalJsonStorage` vào `user://`) song song Talo Cloud qua `CloudSaveCoordinator`; fallback `ChangeSceneToFile` trên `LoadingScreenController`. |
| `NFR-05` | **Khả năng bảo trì & Tuân thủ OOP/SOLID/GRASP (`Supportability`)** | Tách biệt hoàn toàn logic nghiệp vụ khỏi lớp hiển thị; mở rộng thêm kỹ năng, vật phẩm hoặc màn hình UI mới mà không phá vỡ mã nguồn hiện hữu (OCP). | 9 nguyên lý GRASP và mẫu GoF xuyên suốt hai giai đoạn: `ISkillAction` (Strategy/Command), `IHybridCombatTarget` (Polymorphism), `BaseUiScreenController` (Template Method), `ITaloBackendService` (DIP), `TaloService` (Adapter/Facade), dữ liệu 74 vật phẩm data-driven hoàn toàn trong `hybrid_items.json`. |
| `NFR-06` | **Tương thích đa nền tảng & Ràng buộc công nghệ (`+ Constraints`)** | Chạy ổn định trên máy tính Windows phổ thông (không cần Vulkan) và hỗ trợ phiên bản Android Multi-Touch (GĐ1); dùng hoàn toàn công cụ mã nguồn mở/học thuật chuẩn. | GĐ1: Java SE 17/21+ thuần & Android SDK không dùng engine; GĐ2: Godot `4.7.2` Mono (`net8.0`), `Jolt Physics`, `GL Compatibility` tương thích rộng OpenGL 3.3/ES 3.0. |
| `NFR-07` | **Khả năng sử dụng & UI/UX Tiếng Việt (`Usability`)** | Toàn bộ 7 màn hình Meta và HUD chiến đấu hiển thị tiếng Việt có dấu sắc nét, bố cục co giãn thích ứng (`canvas_items`/`expand`), hỗ trợ thao tác chiến đấu một chạm không che khuất góc nhìn. | Hệ thống phong cách thống nhất `UiStyleFactory` (9-slice, Navy + Gold), phản hồi nút bấm mượt bằng Tween trên `BaseUiScreenController`, thông báo Toast rõ ràng, hệ thống lên đồ Zero-Stop `[F1–F4]` tối giản diện tích màn hình. |
| `NFR-08` | **Khả năng kiểm thử tự động & Truy vết chất lượng (`Supportability`)** | Các lớp lõi Domain/State không phụ thuộc Engine để dễ viết Unit Test; kiểm chứng tự động cấu trúc bản đồ và luồng vận hành trước khi bàn giao. | Bộ kiểm thử Java `Tests/GameUnitTestSuite.java` đạt **`15/15 PASS`** (`168 ms`); `10/10` bộ kiểm thử tự động GĐ2 (`tools/tests/`, `validate_semantic_map_720.py`, `verify_map_720.gd`) và biên bản Static Audit trung thực ngày `21/12/2026`. |

---

## 1.5. PHẠM VI ĐỒ ÁN, GIỚI HẠN HỆ THỐNG, PHÂN CÔNG & LỘ TRÌNH M1–M5

### 1.5.1. Phạm vi thực hiện và Giới hạn hệ thống được ghi nhận trung thực

Nhóm phân định rõ ràng ranh giới những gì đã hoàn thành và kiểm chứng thực tế tại commit `c5e2223` so với các hạng mục kỹ thuật cần tiếp tục phát triển ở phiên bản thương mại hóa:

* **Trong phạm vi đã hoàn thành và kiểm chứng (`In-Scope`)**:
  1. Hoàn thiện toàn bộ lõi Pure OOP Java (`49` tệp), Android Multi-Touch (`6` tệp), Dedicated Authoritative Server + MQTT 4G Relay và `15/15` Unit Tests ở Giai đoạn 1.
  2. Hoàn thiện toàn bộ luồng trải nghiệm 3D Giai đoạn 2 (`SurvivalHeroes_Godot/`): Đăng nhập/Đăng ký Talo Cloud + Offline Fallback → Sảnh chờ → 4 Hệ tướng (có 3D Turntable) → Mạch Aether 30 ngọc → Cửa hàng & Đấu giá → Túi đồ Đai tiếp tế 3 ô → Ghép trận 2 pha `12/12` → Tải bất đồng bộ → Đấu trường `Map720` (`720×720m`, 22 POI, 106 công trình cắt mái, 160 bụi rậm, 74 vật phẩm 6 bậc, 14 nội tại, DeathBox chống Swap-Laundering, 11 AI Bot, 8 bãi quái, Vòng bo 5 pha, tối ưu `[F8]` đạt `79.7 FPS`).
  3. Xây dựng hoàn chỉnh tầng cầu nối mạng `Photon.Pun.GodotBridge` (`GodotPhotonService`, `GodotPhotonView`, `GodotCullArea`) và `ArenaGameManager` hỗ trợ kiểm thử đồng bộ mạng và phòng giả lập cục bộ.
* **Giới hạn kỹ thuật ghi nhận trung thực từ Static Audit (`21/12/2026` — `Out-of-Scope` / Hướng phát triển)**:
  1. **Kiến trúc song hành hai stack gameplay**: Luồng chơi chính `PlaytestMap720.tscn` (`HybridMatchDirector`) hiện thực đầy đủ lối chơi Hybrid 74 vật phẩm với 11 AI Bot cục bộ; trong khi tầng đồng bộ nhiều người chơi qua `Photon Cloud` đang nằm trên stack `ArenaGameManager` / `HeroCharacter` / `GodotPhotonService`. Hợp nhất toàn bộ Hybrid Combat sang mô hình **WAN Authoritative Server** cho 12 người chơi thật và khóa đồng bộ luồng cho bộ đếm `SendAcksOnly()` là ưu tiên `[P0]` cho giai đoạn sau đồ án.
  2. **Tài nguyên đa phương tiện & AI nâng cao**: Hiện tại chưa tích hợp hệ thống âm thanh SFX/BGM, chưa gắn đầy đủ bộ animation chiến đấu Mixamo cho cả 4 hệ tướng (`HeroSelect` mới có sẵn mô hình 3D `MageVisual3D`), và AI Bot hiện dùng điều hướng vector né vật cản cục bộ thay vì lưới tìm đường `NavigationMesh` / A* toàn bản đồ.

### 1.5.2. Phân tích Rủi ro Kỹ thuật và Phương án Giảm thiểu

| STT | Rủi ro kỹ thuật trọng yếu | Mức độ | Biện pháp xử lý đã áp dụng thực tế |
|:---:|:---|:---:|:---|
| 1 | **Tụt FPS nặng trên laptop `Intel UHD Graphics`** khi tải `Map720` (`106` nhà, `1,926` cây, `12,453` đá) | Rất cao | Viết `Map720RuntimeOptimizer` tự phân mảnh `10×10` (`72×72m`) tại runtime mà không phá hỏng `Map720.tscn`, thêm `[F8] UltraLowPotato` tăng từ `31.0 → 79.7 FPS`. |
| 2 | **Tắc nghẽn khi mất mạng Internet hoặc lỗi dịch vụ Cloud** trong lúc chấm bài bảo vệ | Cao | Cài đặt timeout `8–10s` kèm `ApplyLocalOfflineLogin` trên `TaloService`, ghi kép `LocalJsonStorage` qua `CloudSaveCoordinator` và `Local Simulation Mode` trên `GodotPhotonService`. |
| 3 | **Xung đột nhánh Git khi 5 thành viên code song song** trên cùng dự án Godot & Java | Trung bình | Tách rạch ròi thư mục theo trách nhiệm (`core/Meta/`, `gameplay/Hybrid/`, `ui/`, `network/PhotonBridge/`) và tạo 6 scene độc lập trong `scenes/world/manual_team/`. |
| 4 | **Mất cân bằng kinh tế hoặc lỗi đồng bộ đa luồng** (`ConcurrentModificationException`, Swap-Laundering) | Cao | Dùng `CopyOnWriteArrayList` cho VFX Java, bất biến nguồn gốc `VictimId` trên `HybridItemInstance` và tái tính toán chỉ số `AetherCircuitState` tại client. |

### 1.5.3. Bảng phân công nhiệm vụ 5 thành viên Nhóm 1

| STT | Họ và Tên | MSSV | Tài khoản GitHub | Vai trò & Phân hệ Mã nguồn phụ trách | Trụ cột Học thuật | Tỷ lệ đóng góp |
|:---:|:---|:---:|:---|:---|:---|:---:|
| 1 | **Trung Kiên** *(Trưởng nhóm)* | `[Điền MSSV]` | `KienEsto` | **Team Leader & Combat / UI / Meta Architect** — GĐ1: `Src_Game/Combat/` (`CombatEngine`, `ISkillAction`, 3 kỹ năng AOV, `Hitbox`, `SpatialGridAoI`), Click-to-Move; GĐ2 (`c10685e`): Toàn bộ UI/UX + HUD + Meta (`scripts/core/Meta/`, `scripts/ui/`, `TaloService`, 7 scenes, `~90` art UI) | Craig Larman & Robert Nystrom | 100% |
| 2 | **Duy Nam** | `[Điền MSSV]` | `Tran1209` | **Lead Software Architect & Core / 3D / Mobile Engineer** — Clean Architecture, `Src_Game/Core/`, `Android_Game/`; GĐ2: `SurvivalHeroes_Godot/` (`Map720`, C# `.NET 8`, `Jolt Physics`, Hybrid Combat 74 items, tối ưu `Intel UHD 31.0 → 79.7 FPS`) | Craig Larman & Vaughn Vernon (IDDD) | 100% |
| 3 | **Nguyễn Đức Huy** | `[Điền MSSV]` | `nguyenduchuy20070406-oss` | **Network & Distributed Systems Engineer** — `Src_Game/Server/` (`DedicatedGameServer`), `Src_Game/Network/` (Hybrid LAN + `MiniMqttClient` 4G Relay, `SnapshotInterpolator` LERP), nghiên cứu và tích hợp đồng bộ Photon | Joshua Glazer & Sanjay Madhav | 100% |
| 4 | **Đức Anh** | `[Điền MSSV]` | `Alonee-code` | **Client Graphics, Camera & UX Engineer** — GĐ1: `Src_Game/Render/` (`Camera2D` 2.5D Dimetric, `Arena3DSceneRenderer`, `LpcSpriteSheet` Flyweight, `CompositeCharacterVisual`), `Src_Game/UI/`, trích xuất 10 đợt IDDD; GĐ2 (`4f84d90`): `24` model quái/Boss 3D có xương & hoạt ảnh + `6` concept art | Robert Nystrom & GoF | 100% |
| 5 | **Huy Hoàng** | `[Điền MSSV]` | `KienFake` | **Data Persistence, Mobs & QA/QC Engineer** — `Src_Game/Persistence/` (`IMatchRepository`, `JsonFileMatchRepository`), `Monster` AI, `Tests/GameUnitTestSuite.java` (`15/15 PASS`), kiểm thử hồi quy | Martin Fowler (PoEAA) & SOLID | 100% |

### 1.5.4. Lộ trình phát triển lặp theo 5 Cột mốc Thực tế (M1 – M5)

| Cột mốc | Thời gian thực hiện | Nội dung & Sản phẩm bàn giao xác thực | Trạng thái |
|:---:|:---:|:---|:---:|
| **M1 — Inception** | `17/10 – 20/10/2026` | Chốt đề tài, thiết lập kho Git đa nhánh, xây dựng Vision Document và đặc tả yêu cầu `FURPS+`. | Hoàn thành |
| **M2 — GĐ1 Java & Android** | `21/10 – 05/11/2026` | Hoàn thiện `7` package Java thuần (`49` tệp), `Android_Game/` (`6` tệp), góc nhìn 2.5D Dimetric `55°`, Hybrid LAN + MQTT 4G, đạt **`15/15 PASS`** Unit Tests. | Hoàn thành |
| **M3 — Kho Lý thuyết 5 Sách** | `01/11 – 04/11/2026` | Đóng băng code 4 ngày trích xuất hệ thống 5 đầu sách (*Larman 38 chương*, *Nystrom*, *Glazer & Madhav*, *Fowler*, *Vernon IDDD 14 chương*). | Hoàn thành |
| **M4 — GĐ2 `SurvivalHeroes_Godot` 3D** | `17/11 – 28/12/2026` | Xây dựng `Map720` (`720×720m`, 6 vùng, 22 POI, 106 nhà tách mái, 1,926 cây, 12,453 đá, 160 bụi rậm), Hybrid MOBA×BR 74 vật phẩm, Photon Cloud + Talo Cloud, 7 màn hình UI, tối ưu `Intel UHD` (`31.0 → 79.7 FPS`), **`10/10`** test suites PASS, Static Audit `21/12/2026`. | Hoàn thành |
| **M5 — Hoàn thiện Hồ sơ Bảo vệ** | `29/12 – 30/12/2026` | Hợp nhất toàn bộ mã nguồn về `main` (`c5e2223`), chuẩn hóa báo cáo 7 chương chính thức, xuất bộ sơ đồ UML 2.5 sắc nét và đối chiếu số liệu 100% với mã nguồn thật. | Hoàn thành |

```mermaid
gantt
    title LỘ TRÌNH PHÁT TRIỂN THỰC TẾ 5 CỘT MỐC (M1 - M5) — NHÓM 1 HUCE
    dateFormat  YYYY-MM-DD
    axisFormat  %d/%m

    section M1 — Inception
    Chốt đề tài, Git đa nhánh & FURPS+                  :done, m1, 2026-10-17, 4d

    section M2 — GĐ1 Java Pure OOP & Android
    Java 7 Packages, 2.5D Dimetric & Hybrid LAN/MQTT    :done, m2a, 2026-10-21, 13d
    Android Multi-Touch & 15/15 Java Unit Tests         :done, m2b, 2026-10-28, 9d

    section M3 — Chuẩn hóa Lý thuyết
    Đóng băng code 4 ngày trích xuất 5 giáo trình       :done, m3, 2026-11-01, 4d

    section M4 — GĐ2 SurvivalHeroes_Godot 3D
    Pipeline Map720 (22 POI, 106 nhà, 160 bụi)          :done, m4a, 2026-11-17, 22d
    Photon Bridge, Hybrid 74 Items & Intel UHD 79.7 FPS :done, m4b, 2026-12-08, 15d
    Hợp nhất Kiên (UI/Talo) & Anh (24 Boss 3D)          :done, m4c, 2026-12-19, 10d

    section M5 — Hoàn thiện Bảo vệ
    Static Audit, UML 2.5 & Báo cáo 7 Chương (c5e2223)  :done, m5, 2026-12-28, 3d
```

---

*Tài liệu tham khảo trực tiếp cho Chương 1:*
- *[1] Craig Larman — Applying UML and Patterns, 3rd ed. (2004), Chương 2, 4, 5 (Evolutionary Requirements & FURPS+), Chương 7 (Vision).*
- *[2] Robert Nystrom — Game Programming Patterns (2014), Chương 9 (Game Loop), Chương 19 (Object Pool), Chương 20 (Spatial Partition).*
- *[3] Joshua Glazer & Sanjay Madhav — Multiplayer Game Programming (2015), Chương 7 (Latency, Jitter & Reliability).*
- *[4] Martin Fowler — Patterns of Enterprise Application Architecture (2002), Chương 10 (Data Source Architectural Patterns).*
- *[5] Vaughn Vernon — Implementing Domain-Driven Design (2013), Chương 10 (Aggregates).*
