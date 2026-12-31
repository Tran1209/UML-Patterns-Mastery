# CHƯƠNG 3: THIẾT KẾ HƯỚNG ĐỐI TƯỢNG (OBJECT-ORIENTED DESIGN — OOD)

> **Học phần**: Lập trình Hướng đối tượng (Object-Oriented Programming — OOP)  
> **Đơn vị**: Trường Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm thực hiện (Nhóm 1)**:  
> 1. **Trung Kiên** *(Trưởng nhóm)* — GĐ1: `Src_Game/Combat/` (`CombatEngine`, `ISkillAction`, `SpatialGridAoI`); GĐ2: Toàn bộ hệ thống UI/UX 7 màn hình, HUD, Meta State (`scripts/core/Meta/`) & Talo Cloud (`TaloService`).  
> 2. **Duy Nam** *(Kiến trúc sư trưởng)* — GĐ1: Clean Architecture, `Src_Game/Core/`, `Android_Game/`; GĐ2: Kiến trúc 3D `SurvivalHeroes_Godot/` (`Map720`, C# `.NET 8`, `Jolt Physics`, Hybrid MOBA×BR Combat, tối ưu `Intel UHD 31.0 → 79.7 FPS`).  
> 3. **Nguyễn Đức Huy** *(Kỹ sư Mạng)* — GĐ1: `DedicatedGameServer`, `Hybrid LAN + MQTT 4G Relay`, `SnapshotInterpolator` LERP; GĐ2: Đồng bộ `Photon Cloud` (`GodotPhotonService`, `GodotCullArea`).  
> 4. **Đức Anh** *(Kỹ sư Đồ họa 2.5D/3D)* — GĐ1: `Camera2D`, `Arena3DSceneRenderer`, hệ thống `LPC Sprite` (Flyweight + Composite + Builder); GĐ2: 24 model quái/Boss 3D có xương & 6 concept art.  
> 5. **Huy Hoàng** *(Kỹ sư Dữ liệu & QA)* — GĐ1: `IMatchRepository`, `JsonFileMatchRepository`, `Tests/GameUnitTestSuite.java` (`15/15 PASS`); GĐ2: Kiểm thử hồi quy & xác minh chấp nhận.  
> **Tài liệu chuẩn hóa**: Craig Larman (*Applying UML and Patterns*, 3rd ed.), Erich Gamma et al. (*GoF Design Patterns*), Robert Nystrom (*Game Programming Patterns*), Joshua Glazer & Sanjay Madhav (*Multiplayer Game Programming*), Martin Fowler (*PoEAA*), Vaughn Vernon (*IDDD*).

---

## 3.1. KIẾN TRÚC TỔNG THỂ VÀ SƠ ĐỒ GÓI (PACKAGE DIAGRAM)

### 3.1.1. Bước chuyển từ Phân tích (OOA) sang Thiết kế (OOD)

Trong tiến trình phát triển lặp **Unified Process (UP)** của Craig Larman, pha **Phân tích Hướng đối tượng (OOA)** tại Chương 2 đã làm rõ hệ thống *cần làm gì* thông qua tập Use Cases, System Sequence Diagrams (SSD), Operation Contracts và Domain Model thuần khái niệm. Sang pha **Thiết kế Hướng đối tượng (OOD)**, mục tiêu cốt lõi là trả lời câu hỏi kiến trúc:

$$\text{OOD: "Phân rã hệ thống thành các gói, thành phần, giao diện và phân bổ trách nhiệm cho từng lớp phần mềm như thế nào để dễ mở rộng, dễ kiểm thử và đạt hiệu năng thời gian thực?"}$$

Khác với nhiều đồ án chỉ dừng ở một bản mẫu đơn lẻ, **Survival Heroes 3D (Ruins of Avalon)** được thiết kế xuyên suốt qua **hai giai đoạn tiến hóa kế thừa kiến trúc**:
- **Giai đoạn 1 — Lõi Pure OOP Java & Android (`56` tệp `.java` — `10,210` dòng mã)**: Tự cài đặt toàn bộ Game Loop, máy trạng thái, hệ thống kỹ năng đa hình, phân vùng không gian `SpatialGridAoI`, máy chủ thẩm quyền `DedicatedGameServer`, nội suy LERP `SnapshotInterpolator`, truyền tải Hybrid LAN/MQTT và đồ họa 2.5D Dimetric không phụ thuộc Game Engine ngoài.
- **Giai đoạn 2 — Phiên bản Studio 3D Godot 4.7.2 Mono (`89` kịch bản lõi — `32,836` dòng mã gồm `80` tệp `.cs` = `25,589` dòng và `9` tệp `.gd` = `7,247` dòng, chưa tính `15` tệp SDK `PhotonRealtime` thô; cùng plugin `addons/talo` v1.3.0 gồm `55` tệp `.gd` = `5,757` dòng)**: Chuyển thể nguyên vẹn các mẫu thiết kế từ Java sang C# `.NET 8`, bổ sung hệ sinh thái **Meta Game + Talo Cloud**, cơ chế chiến đấu **Hybrid MOBA × Battle Royale** (74 vật phẩm JSON + HUD Zero-Stop `[F1–F4]`), bản đồ **Map720 (`720×720m`)** và bộ tối ưu runtime cho GPU tích hợp `Intel(R) UHD Graphics`.

### 3.1.2. Kiến trúc Phân tầng 6 Lớp & Sơ đồ Gói Toàn Hệ thống

Nhằm đảm bảo nguyên lý **Phân tách Mối quan tâm (Separation of Concerns)** và **Phụ thuộc một chiều (Acyclic Dependencies)**, toàn bộ mã nguồn của cả hai giai đoạn được tổ chức thành **6 tầng kiến trúc logical** như thể hiện trong Sơ đồ Gói chuẩn UML 2.5 dưới đây:

<p align="center">
  <img src="../images/uml/uml_14_package_cau_truc_du_an.png" alt="Sơ đồ Gói (Package Diagram) cấu trúc toàn hệ thống 2 giai đoạn Java Pure OOP và Godot 4.7.2 C#" width="96%"/>
</p>
<p align="center"><i>Hình 3.1: Sơ đồ Gói (UML 2.5 Package Diagram) mô tả cấu trúc phân tầng và mối quan hệ phụ thuộc giữa Giai đoạn 1 (Java SE + Android) và Giai đoạn 2 (Godot 4.7.2 Mono + C# .NET 8 + Talo + Photon).</i></p>

Chi tiết trách nhiệm từng tầng kiến trúc và ánh xạ trực tiếp sang gói mã nguồn thực tế được tổng hợp tại **Bảng 3.1**:

| Tầng kiến trúc | Gói mã nguồn GĐ1 (`Java` / `Android`) | Gói mã nguồn GĐ2 (`Godot 4.7.2` C# / GDScript) | Trách nhiệm cốt lõi |
|:---|:---|:---|:---|
| **1. Presentation & UI/UX** | `package ui` (`Src_Game/UI/`), `package render` (`Src_Game/Render/`), `Android_Game/` | `Godot3DArena.UI` (`scripts/ui/`, `scripts/ui/hud/`), `scenes/ui/` (8 scenes) | Hiển thị đồ họa 2.5D/3D, 7 màn hình Meta (9-slice Navy+Gold), Matchmaking 2 pha, Loading bất đồng bộ, HUD Zero-Stop `[F1–F4]`, bản đồ chiến thuật `[M]`. |
| **2. Meta Services & Backend Adapter** | *(Quản lý phiên cơ bản qua `LobbyPanel`)* | `Godot3DArena.Core` (`scripts/core/Meta/`), `Godot3DArena.Services` (`scripts/services/`), `addons/talo/` | Quản lý trạng thái hồ sơ người chơi (`PlayerProfileState`), chọn hệ phái (`HeroSelectState`), Mạch Aether 30 ngọc (`AetherCircuitState`), Cửa hàng/Đấu giá (`ShopMarketState`), Túi đồ & Đai tiếp tế (`InventoryState`), đồng bộ đám mây Talo Cloud + Offline Fallback. |
| **3. Gameplay & Hybrid Combat Core** | `package core` (`Src_Game/Core/`), `package combat` (`Src_Game/Combat/`) | `Godot3DArena.Core.Hybrid` (`scripts/core/Hybrid/`), `Godot3DArena.Gameplay.Hybrid` (`scripts/gameplay/Hybrid/`), `SurvivalHeroes.Core.*`, `SurvivalHeroes.Gameplay.*` | Vòng lặp chiến đấu thời gian thực, quy đổi chỉ số `HybridInventory` (74 vật phẩm JSON), 14 nội tại T4–T6, điều phối 12 chiến binh (`HybridMatchDirector`), AI 5 mức ưu tiên (`HybridCombatant3D`), vòng bo 5 giai đoạn (`HybridSafeZone3D`) và lõi Photon Arena (`ArenaGameManager`, `HeroCharacter`). |
| **4. World, Spatial Partition & Performance** | `combat.SpatialGridAoI` (`128px`), `render.Camera2D` | `SurvivalHeroes.Gameplay.World` (`Map720RuntimeOptimizer`, `DarkAvalonAtmosphere`, `BuildingPrefabController.gd`, `FogOfWarSystem`), `scripts/playtest/Map720PlaytestController.gd`, `scripts/map_builder/MapBuilder720.gd` | Dựng bản đồ `720×720m` (22 địa danh, 106 nhà tách bộ phận), phân mảnh runtime `10×10` (`72×72m`), 6 kỹ thuật `UltraLowPotato [F8]`, ẩn mái nội thất chữ L, tàng hình 160 bụi rậm, Ray-AABB Line-of-Sight. |
| **5. Networking & Distributed Sync** | `package server` (`DedicatedGameServer`), `package network` (`NetworkGameClient`, `LanDiscovery`, `MiniMqttClient`, `CloudServerBridge`, `SnapshotInterpolator`) | `Photon.Pun.GodotBridge` (`scripts/network/PhotonBridge/`: `GodotPhotonService`, `GodotPhotonView`, `GodotCullArea`, `GodotPhotonTransformViews`), `libs/photon/Photon3Unity3D.dll` | Đồng bộ trạng thái đa người chơi: Authoritative TCP `33ms` (~30.3Hz) + LERP `100ms` + Hybrid LAN/MQTT 4G ở GĐ1; Photon Cloud (`SendRate 20Hz / Serialize 12Hz`, `GodotCullArea 6×6`) + Local Loopback `"SH-8899"` ở GĐ2. |
| **6. Data & Persistence** | `package persistence` (`IMatchRepository`, `JsonFileMatchRepository`, `MatchSummary`), `Tests/` | `assets/data/hybrid_items.json` (74 vật phẩm), `assets/maps/map720/poi_manifest.json`, `LocalJsonStorage`, `CloudSaveCoordinator`, `user://*.json` | Lưu trữ cục bộ không phụ thuộc thư viện nặng, đặc tả dữ liệu cân bằng bằng JSON (Data-Driven Design), ghi kép Dual-Write cục bộ + Talo Cloud Saves. |

### 3.1.3. Cầu nối Kiến trúc Xuyên Nền tảng (Java Pure OOP ↔ Godot 4.7.2 C#)

Một kết quả học thuật đáng giá của đồ án là minh chứng **kiến trúc hướng đối tượng tốt có tính di động cao (Engine-Agnostic Architecture)**. Khi mở rộng từ Java sang C# `.NET 8` trên Godot 4.7.2, nhóm không phải "đập đi xây lại tư duy", mà ánh xạ có hệ thống từng cơ chế thiết kế sang biểu đạt tương ứng trong C#/.NET và Godot SceneTree (**Bảng 3.2**):

| Cơ chế Thiết kế | Cài đặt GĐ1 (`Src_Game/` — Java SE) | Cài đặt GĐ2 (`SurvivalHeroes_Godot/` — C# `.NET 8` / GDScript) | Giá trị tái sử dụng kiến trúc |
|:---|:---|:---|:---|
| **State Machine (FSM)** | `core.IPlayerState`, inner classes `IdleState / MovingState / AttackingState / DeadState` trong `Player` | `SurvivalHeroes.Core.StateMachine.HeroStateMachine` (`IHeroState`) & `MatchmakingOverlay.QueueState` (`Idle / Searching / MatchFound / AcceptedLaunching`) | Loại bỏ hoàn toàn cờ `boolean` chồng chéo gây kẹt trạng thái nhân vật và luồng ghép trận. |
| **Strategy / Command** | `combat.IDamageStrategy`, `combat.ISkillAction` (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) | `SurvivalHeroes.Core.Command.InputBufferQueue` (`ICombatCommand`, cửa sổ `180ms`), `WeaponSkillSystem` | Mở rộng chiêu thức mới theo đúng chuẩn OCP mà không phình khối `if-else` ở bộ xử lý trung tâm. |
| **Observer / Event Bus** | `ui.IEntityEventListener`, `ui.HudObserver` | `ArenaEventBus`, C# `event Action` trong `PlayerProfileState`, `HybridInventory`, `MatchTelemetryState` | Tách triệt để mô hình dữ liệu/chiến đấu khỏi giao diện HUD (Model-View Separation). |
| **Spatial Partitioning** | `combat.SpatialGridAoI` (lưới ô `128×128 px` đồng bộ hóa truy vấn 9 ô lân cận) | `GodotCullArea` (lưới `6×6` trên `720m` hoặc `3×3` trên `180m` cho Photon Interest Group) & phân mảnh **`10×10` (`72×72m`)** trong `Map720RuntimeOptimizer` và `DarkAvalonAtmosphere` | Giảm độ phức tạp tương tác từ $O(N^2)$ xuống $O(N)$ cục bộ, đồng thời cắt giảm cả băng thông mạng lẫn draw calls GPU. |
| **Object Pooling** | Cấp phát trước `Paint`/`RectF`/`Path` trong `AndroidGameRenderer` (Zero-Allocation) | `GodotNodePool<T>` (`131` node VFX/text tắt `_Process` khi rảnh) & pool `8` ngọn đuốc `OmniLight3D` trong `DarkAvalonAtmosphere` | Ngăn chặn GC spike gây khựng khung hình (frame-time p95 ổn định trên thiết bị cấu hình thấp). |
| **Repository & Data-Driven** | `persistence.IMatchRepository` & `JsonFileMatchRepository` | `ITaloBackendService`, `CloudSaveCoordinator`, `LocalJsonStorage`, `HybridItemDatabase` nạp `assets/data/hybrid_items.json` | Bảo vệ tầng nghiệp vụ trước sự biến động của nguồn lưu trữ (File JSON cục bộ ↔ Talo Cloud). |

---

## 3.2. THIẾT KẾ SƠ ĐỒ LỚP CHI TIẾT — LÕI OOP JAVA VÀ NGUYÊN LÝ SOLID + GRASP

### 3.2.1. Biểu đồ Lớp Thiết kế Chi tiết Lõi Java (`Design Class Diagram — DCD`)

Từ Domain Model không chứa phương thức ở Chương 2, nhóm áp dụng **Thiết kế Hướng Trách nhiệm (Responsibility-Driven Design — RDD)** để hình thành bản vẽ **Biểu đồ Lớp Thiết kế Chi tiết (DCD)** cho lõi Java Pure OOP. Sơ đồ mô tả đầy đủ tên gói, kiểu dữ liệu, tầm vực truy cập (`+`, `#`, `-`), giao diện và mối quan hệ kế thừa/hợp thành/phụ thuộc cho toàn bộ lõi thực thi:

<p align="center">
  <img src="../images/uml/uml_10_class_thiet_ke_java_patterns.png" alt="Sơ đồ Lớp Thiết kế Chi tiết (DCD) — Lõi OOP Java và các Mẫu Thiết kế GoF/GRASP" width="96%"/>
</p>
<p align="center"><i>Hình 3.2: Biểu đồ Lớp Thiết kế Chi tiết (DCD) của lõi OOP Java (`Src_Game/`) thể hiện các lớp cốt lõi, giao diện đa hình và các mẫu thiết kế GoF/GRASP.</i></p>

### 3.2.2. Đối chiếu 5 Nguyên lý SOLID với Mã nguồn Thực tế

Mọi quyết định tách lớp và tạo giao diện trong cả Giai đoạn 1 (Java) và Giai đoạn 2 (Godot C#) đều được kiểm chứng theo bộ 5 nguyên lý **SOLID** của Robert C. Martin (**Bảng 3.3**):

| Nguyên lý SOLID | Định nghĩa cốt lõi | Lớp & Phương thức hiện thực thực tế (GĐ1 Java & GĐ2 Godot C#) | Tác động kỹ thuật đo được |
|:---|:---|:---|:---|
| **S — Single Responsibility Principle (SRP)** | Mỗi lớp chỉ có một lý do duy nhất để thay đổi. | • `SnapshotInterpolator.java` chỉ lo hàng đợi và nội suy LERP.<br/>• `SpatialGridAoI.java` chỉ lo phân ô không gian 2D.<br/>• `DesktopHudRenderer.java` tách hoàn toàn phần vẽ HUD khỏi `GameCanvas.java`.<br/>• `LocalJsonStorage.cs` chỉ lo đọc/ghi file `user://`; `CloudSaveCoordinator.cs` chỉ điều phối ghi kép Local + Talo; `UiStyleFactory.cs` chỉ tạo `StyleBoxFlat` và bảng màu. | Giảm phình lớp (`CombatEngine.java` giảm từ `528` xuống `275` dòng sau khi tách `ISkillAction` và `CombatEffects`). |
| **O — Open/Closed Principle (OCP)** | Mở rộng hành vi bằng cách thêm lớp mới, đóng việc sửa mã cũ. | • `ISkillAction` (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) đăng ký động vào `CombatEngine.registerSkill(...)`.<br/>• `LobbyController.RegisterFeatureScene(...)` / `RegisterFeaturePanel(...)` cho phép thêm tính năng Sảnh mới mà không sửa bộ định tuyến.<br/>• `HybridItemDatabase` nạp 74 vật phẩm từ `hybrid_items.json` — thêm trang bị T1–T6 chỉ cần cập nhật JSON. | Thêm chiêu thức, màn hình Sảnh hoặc vật phẩm mới với **0 dòng sửa đổi** trong vòng lặp điều phối chính. |
| **L — Liskov Substitution Principle (LSP)** | Đối tượng lớp con thay thế được lớp cha mà không phá vỡ tính đúng đắn. | • `Player` và `Monster` kế thừa `LivingEntity`, đều tuân thủ hợp đồng `takeDamage(int)` (`HP >= 0`, tự kích hoạt `onDeath()`).<br/>• Cả 6 màn hình (`LoginController`, `LobbyController`, `HeroSelectController`, `AetherCircuitController`, `ShopMarketController`, `InventoryController`) kế thừa `BaseUiScreenController` đều dùng chung an toàn vòng đời `_ExitTree()`, Toast, Tween và `SettingsOverlay`.<br/>• `HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp` đều thay thế nhau qua `IHybridCombatTarget`. | Bộ xử lý sát thương diện rộng (`Q/E/R`) và hệ thống chuyển cảnh UI hoạt động đồng nhất trên mọi kiểu thực thể. |
| **I — Interface Segregation Principle (ISP)** | Chia nhỏ giao diện theo vai trò thay vì một giao diện "béo" ép cài đặt thừa. | • Java: `IPlayerState` (3 hàm), `IDamageStrategy` (1 hàm), `IEntityEventListener` (2 hàm), `IMatchRepository` (2 hàm).<br/>• Godot C#: `IDamageable`, `IExplodable`, `ISwitchable` (mỗi interface 1–2 hàm); `IHybridCombatTarget` chỉ gồm đúng các thành phần phục vụ ngắm bắn/nhận sát thương. | Đạo cụ tĩnh như thùng gỗ (`HybridDestructibleProp`) chỉ cài đặt `IHybridCombatTarget` mà không bị ép mang logic di chuyển hay hồi chiêu của nhân vật. |
| **D — Dependency Inversion Principle (DIP)** | Tầng cao và tầng thấp cùng phụ thuộc vào lớp trừu tượng (interface). | • `GameWorld` / `DedicatedGameServer` phụ thuộc `IMatchRepository` thay vì phụ thuộc cứng `JsonFileMatchRepository`.<br/>• Tầng UI Godot (`LoginController`, `AetherCircuitController`, `ShopMarketController`) phụ thuộc giao diện `ITaloBackendService` thay vì phụ thuộc trực tiếp plugin GDScript `addons/talo`. | Dễ dàng chạy Unit Test cô lập (`GameUnitTestSuite`) và bật **Offline Fallback** khi không có kết nối Internet/Talo. |

### 3.2.3. Áp dụng Trọn vẹn 9 Nguyên lý GRASP (Craig Larman)

Theo Chương 17 giáo trình *Applying UML and Patterns* (Craig Larman), 9 nguyên lý **GRASP** đóng vai trò khung suy luận giúp nhóm bảo vệ quyết định *tại sao phương thức X thuộc về lớp A chứ không thuộc lớp B* (**Bảng 3.4**):

| # | Nguyên lý GRASP | Cách áp dụng cụ thể trong Dự án (Lớp & Phương thức thật) | Lý do thiết kế |
|:-:|:---|:---|:---|
| 1 | **Information Expert** *(Chuyên gia thông tin)* | `LivingEntity.takeDamage(int)` tự tính `effective = Math.max(1, incoming - defense/2)` và xét `currentHp == 0 → onDeath()`; `Hitbox.intersects(Hitbox)` tự xét giao cắt AABB; `HybridInventory.RecalculateStats()` tự tổng hợp chỉ số; `HybridLootContainer3D.CanSalvageItem(...)` tự xác thực nguồn gốc DeathBox. | Lớp nào sở hữu dữ liệu gốc thì lớp đó thực thi nghiệp vụ gắn với dữ liệu ấy, bảo toàn đóng gói (Encapsulation). |
| 2 | **Creator** *(Người khởi tạo)* | `GameWorld.startWave(...)` khởi tạo danh sách `Monster`; `DedicatedGameServer.registerNewPlayer(...)` khởi tạo `Player` & `ClientHandler`; `ArenaHudHost._Ready()` khởi tạo và kết nối `ArenaHud`, `HybridMatchDirector`, `Map720RuntimeOptimizer`, `SettingsOverlay`. | Lớp chứa/tổng hợp và sử dụng mật thiết đối tượng con là nơi tự nhiên nhất để khởi tạo nó. |
| 3 | **Controller** *(Bộ điều phối)* | `DedicatedGameServer.handleClientInput(...)` tiếp nhận gói tin mạng và ủy nhiệm sang `GameWorld` / `CombatEngine`; các màn hình `LobbyController`, `AetherCircuitController`, `HybridMatchDirector` tiếp nhận sự kiện UI/Input và điều phối sang tầng State/Model. | Tách biệt tầng giao tiếp (Socket/UI) khỏi logic nghiệp vụ lõi, ngăn chặn anti-pattern Fat Socket Handler. |
| 4 | **Low Coupling** *(Ghép nối lỏng)* | `GameCanvas` (UI) và `NetworkGameClient` (Mạng) giao tiếp gián tiếp qua `WorldSnapshotPayload` & `SnapshotInterpolator`; `ArenaHud` và `HybridMatchDirector` trao đổi qua mô hình quan sát độc lập `MatchTelemetryState`. | Thay đổi giao thức mạng (LAN TCP → MQTT 4G → Photon Cloud) không làm hỏng một dòng code render nào. |
| 5 | **High Cohesion** *(Độ gắn kết cao)* | Tách rạch ròi `PlanarConstraintXZ` (khóa mặt phẳng XZ), `LocalJsonStorage` (I/O đĩa), `CurrencyTopBarBinder` (hiển thị tiền tệ), `HeroRadarChartView` (vẽ đa giác 5 trục), `HpMpOrbView` (vẽ cầu máu/năng lượng). | Mỗi lớp gọn, tập trung một nhiệm vụ rõ ràng, dễ đọc và tái sử dụng đa màn hình. |
| 6 | **Polymorphism** *(Đa hình)* | `CombatEngine` gọi `skill.execute(...)` qua `ISkillAction` và `damageStrategy.calculateDamage(...)` qua `IDamageStrategy`; `HybridMatchDirector` áp sát thương diện rộng qua `IHybridCombatTarget.ReceiveDamage(...)`. | Loại bỏ các nhánh `if (type == ...)` lặp đi lặp lại ở nhiều nơi trong mã nguồn. |
| 7 | **Pure Fabrication** *(Chế tác thuần túy)* | Các lớp kỹ thuật không tồn tại trong miền nghiệp vụ thực tế nhưng thiết yếu cho chất lượng hệ thống: `SnapshotInterpolator`, `SpatialGridAoI`, `Map720RuntimeOptimizer`, `CloudSaveCoordinator`, `InputBufferQueue`, `SceneLoadingRequest`. | Giữ Domain Entity tinh gọn (High Cohesion) trong khi vẫn giải quyết bài toán mượt hình, tối ưu FPS và tải bất đồng bộ. |
| 8 | **Indirection** *(Chuyển tiếp gián tiếp)* | `TaloService` (+ `talo_auth_bridge.gd`, `talo_saves_bridge.gd`) trung gian giữa C# và plugin GDScript `addons/talo`; `ArenaEventBus` và `IEntityEventListener` trung gian giữa chiến đấu và UI; `CloudServerBridge` trung gian giữa TCP Server và MQTT Broker. | Cô lập sự phụ thuộc vào SDK bên thứ ba và hỗ trợ đa ngôn ngữ (C# ↔ GDScript). |
| 9 | **Protected Variations** *(Bảo vệ biến động)* | `IMatchRepository` bảo vệ tầng lưu trữ JSON/SQL; `ITaloBackendService` bảo vệ tầng tài khoản Online/Offline; `HybridItemDatabase` + `hybrid_items.json` bảo vệ công thức cân bằng 74 trang bị; `GodotPhotonService` bảo vệ giữa Photon Cloud thật và Local Loopback Room. | Mọi điểm dễ thay đổi (backend, cân bằng game, môi trường mạng) đều được bọc sau giao diện ổn định. |

### 3.2.4. Biểu đồ Tuần tự Thiết kế (White-box Design Sequence Diagram)

Khác với SSD hộp đen ở Chương 2, Biểu đồ Tuần tự Thiết kế (DSD) dưới đây đặc tả chính xác chuỗi gọi phương thức thực tế khi người chơi tung kỹ năng diện rộng trong lõi Java (`DedicatedGameServer` → `GameWorld` → `CombatEngine` → `ISkillAction` → `PhysicalDamageStrategy` → `LivingEntity` → `HudObserver`):

```mermaid
sequenceDiagram
    autonumber
    participant Client as :NetworkGameClient
    participant Server as :DedicatedGameServer
    participant World as :GameWorld
    participant Engine as :CombatEngine
    participant Skill as :MeteorUltimateSkill
    participant Strat as :PhysicalDamageStrategy
    participant Target as mob:Monster
    participant Obs as :HudObserver

    Client->>Server: send(GamePacket[PLAYER_INPUT, skillId=3, aimX, aimY])
    Server->>World: handlePlayerSkill(caster, 3, aimX, aimY)
    World->>Engine: castSkill(caster, 3, aimX, aimY, monsters)
    activate Engine
    Engine->>Engine: spatialGrid.queryNearby(aimX, aimY, aoeRadius)
    Engine->>Skill: execute(caster, aimX, aimY, candidates, damageStrategy, this)
    activate Skill
    Skill->>Strat: calculateDamage(baseDamage, caster, mob)
    Strat-->>Skill: rawDamage
    Skill->>Target: takeDamage(rawDamage)
    activate Target
    Target->>Target: effective = max(1, rawDamage - defense/2)
    Target->>Target: currentHp = max(0, currentHp - effective)
    opt currentHp == 0
        Target->>Target: isAlive = false; onDeath()
    end
    Target-->>Skill: effectiveDamage
    deactivate Target
    Skill->>Engine: notifyListeners(entityId, currentHp, maxHp)
    Engine->>Obs: onHealthChanged(entityId, currentHp, maxHp)
    Skill->>Skill: spawnVisuals(startX, startY, aimX, aimY, engine)
    Skill-->>Engine: hitCount
    deactivate Skill
    Engine-->>World: hitCount
    deactivate Engine
    Server->>Client: broadcast(WorldSnapshotPayload @ 33ms tick)
```

---

## 3.3. THIẾT KẾ 9 MẪU THIẾT KẾ (GoF & GAME PROGRAMMING PATTERNS)

Nhóm tích hợp **9 mẫu thiết kế kinh điển** (gồm các mẫu GoF và Game Programming Patterns của Robert Nystrom) vào cả hai giai đoạn mã nguồn. Dưới đây là phân tích chi tiết theo cấu trúc chuẩn: *Vấn đề → Giải pháp → Lớp cài đặt thật → Lợi ích bảo trì*.

### 3.3.1. Singleton Pattern (GoF — Creational)
- **Vấn đề**: Các dịch vụ toàn cục như phiên đăng nhập đám mây (`TaloService`), kết nối phòng mạng (`GodotPhotonService`), kho dữ liệu 74 vật phẩm tĩnh (`HybridItemDatabase`), và trạng thái hồ sơ xuyên suốt 7 màn hình (`PlayerProfileState`, `AetherCircuitState`, `HeroSelectState`, `InventoryState`, `ShopMarketState`) cần một điểm truy cập thống nhất duy nhất trong suốt vòng đời ứng dụng để tránh trùng lặp trạng thái hoặc mở nhiều kết nối mạng song song.
- **Giải pháp trong dự án**: Kết hợp **Godot Autoload Singleton** (đăng ký trong `project.godot` cho `GodotPhotonService`, `Talo`, `TaloService`) với **Pure C# Singleton** (`public static T Instance { get; }`) cho tầng Meta State và `HybridItemDatabase`.
- **Lớp cài đặt thật**: `TaloService` (`scripts/services/TaloService.cs`), `GodotPhotonService` (`scripts/network/PhotonBridge/GodotPhotonService.cs`), `HybridItemDatabase` (`scripts/core/Hybrid/HybridItemDatabase.cs`), `PlayerProfileState`, `HeroSelectState`, `AetherCircuitState`, `ShopMarketState`, `InventoryState`, `GameSettings` (`scripts/core/Meta/`), `Map720RuntimeOptimizer`.
- **Lợi ích bảo trì**: Giữ nhất quán trạng thái tiền tệ/tướng/Mạch Aether khi chuyển qua lại giữa 7 màn hình UI và vào trận `PlaytestMap720.tscn`; giảm chi phí truyền tham chiếu qua nhiều tầng SceneTree. *(Lưu ý kỹ thuật: Nhóm kết hợp Interface `ITaloBackendService` để hạn chế tác dụng phụ ghép nối chặt của Singleton).*

### 3.3.2. Factory Method & Simple Factory Pattern (GoF — Creational)
- **Vấn đề**: Giao diện 7 màn hình cần tạo hàng trăm `StyleBoxFlat` đồng bộ bảng màu Navy + Gold và màu độ hiếm (`Common → Legendary`); tương tự, hệ thống chiến đấu cần sinh vật phẩm có mã định danh `Uid` duy nhất và đồng bộ khởi tạo prefab qua mạng Photon. Nếu rải mã khởi tạo `new StyleBoxFlat { ... }` khắp 23 controller UI, chỉ cần đổi màu viền vàng sẽ phải sửa hàng trăm chỗ.
- **Giải pháp trong dự án**: Tập trung hóa logic khởi tạo vào các Factory chuyên biệt.
- **Lớp cài đặt thật**: `UiStyleFactory` (`CreateFlatBox`, `CreateToastStyle`, `GetRarityColor` trong `scripts/ui/UiStyleFactory.cs`), `HybridItemDatabase.CreateInstance(itemId, victimId, victimTeamId)` (`scripts/core/Hybrid/HybridItemDatabase.cs`), và `GodotPhotonService.InstantiateNetworked(...)` kết hợp `IGodotPunScenePool` (`GodotScenePool`).
- **Lợi ích bảo trì**: Đảm bảo tính nhất quán thị giác tuyệt đối trên toàn bộ 7 màn hình; dễ dàng hoán đổi cơ chế sinh đối tượng sang Object Pool mà không sửa phía gọi hàm.

### 3.3.3. Strategy Pattern (GoF — Behavioral)
- **Vấn đề**: Trong game Action RPG / MOBA, công thức sát thương (vật lý, phép thuật, sát thương chuẩn) và cơ chế thi triển từng kỹ năng (`DashStrike` lướt theo hành lang chữ nhật `165×64`, `FireWhirlwind` vòng tròn AOE `120`, `MeteorUltimate` gọi thiên thạch tầm `280` bán kính `165`) biến thiên mạnh. Viết bằng chuỗi `if-else` sẽ vi phạm nghiêm trọng nguyên lý OCP.
- **Giải pháp trong dự án**: Trừu tượng hóa thuật toán tính sát thương qua `IDamageStrategy` và hành vi kỹ năng qua `ISkillAction` (đăng ký trong `Map<Integer, ISkillAction> skillRegistry` của `CombatEngine`). Trên Godot, `WeaponSkillSystem` tách định nghĩa chiến lược chiêu thức theo từng loại vũ khí.
- **Lớp cài đặt thật**: `combat.IDamageStrategy`, `combat.PhysicalDamageStrategy`, `combat.ISkillAction`, `DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`, `CombatEngine` (`Src_Game/Combat/`); `WeaponSkillSystem` (`scripts/gameplay/WeaponSkillSystem.cs`).
- **Lợi ích bảo trì**: Thêm kỹ năng thứ 4, thứ 5 chỉ cần viết lớp mới cài đặt `ISkillAction` và gọi `registerSkill(...)` mà không đụng vào mã lõi `CombatEngine`.

### 3.3.4. State Pattern — Máy Trạng thái Hữu hạn FSM (GoF — Behavioral)
- **Vấn đề**: Nhân vật chiến đấu phải chuyển đổi liên tục giữa `Idle`, `Moving`, `Attacking`, `Dead` (hoặc `Cast`, `Dash`, `Stunned`), còn luồng ghép trận tại Sảnh phải chuyển mạch chặt chẽ qua `Idle → Searching → MatchFound → AcceptedLaunching`. Dùng nhiều biến cờ rời rạc rất dễ sinh lỗi logic (ví dụ: nhân vật đã chết vẫn xoay người ra chiêu, hoặc bấm nút Bắt đầu hai lần mở chồng popup).
- **Giải pháp trong dự án**: Đóng gói hành vi hợp lệ của từng trạng thái vào lớp/enum trạng thái riêng biệt với quy tắc chuyển trạng thái rõ ràng.
- **Lớp cài đặt thật**: `core.IPlayerState` và 4 lớp nội `IdleState / MovingState / AttackingState / DeadState` trong `Player.java`; `HeroStateMachine` + `IHeroState` + `HeroSimpleState` (`scripts/core/StateMachine/HeroStateMachine.cs`); `MatchmakingOverlay.QueueState` (`scripts/ui/MatchmakingOverlay.cs`).
- **Lợi ích bảo trì**: Ngăn chặn 100% lỗi xung đột hành vi (như đã kiểm chứng trong `testPlayerStateMachineTransitions` thuộc `GameUnitTestSuite.java`); dễ đọc và dễ thêm trạng thái khống chế mới (Choáng, Đóng băng).

### 3.3.5. Observer Pattern & Event Bus (GoF — Behavioral)
- **Vấn đề**: Khi máu nhân vật giảm, vàng tăng, trang bị thay đổi hoặc có chiến binh bị hạ gục, hàng loạt thành phần giao diện (`HudObserver`, `ArenaHud`, `CurrencyTopBarBinder`, `HybridZeroStopOverlay`, `TacticalMapOverlay`, `MatchStatisticsOverlay`) phải đồng loạt cập nhật tức thời. Nếu lớp nghiệp vụ giữ tham chiếu trực tiếp đến từng nút/nhãn UI thì kiến trúc sẽ rối vòng (circular dependency) và không thể viết Unit Test không có màn hình.
- **Giải pháp trong dự án**: Sử dụng Observer Pattern ở cả hai giai đoạn: tầng Model/Combat chỉ phát sự kiện, tầng UI đăng ký lắng nghe (và hủy đăng ký an toàn trong `_ExitTree()`).
- **Lớp cài đặt thật**: `ui.IEntityEventListener` & `ui.HudObserver` (`Src_Game/UI/`); `ArenaEventBus` (`scripts/core/Events/ArenaEventBus.cs`); C# events `PlayerProfileState.ProfileChanged`, `HeroSelectState.SelectionChanged`, `GameSettings.MovementModeChanged / MatchModeChanged`, `HybridInventory.GoldChanged / EquipmentChanged / StatsRecalculated / SlotUpgraded`, `MatchTelemetryState` events, `MatchmakingOverlay.QueueCancelled / MatchAccepted`.
- **Lợi ích bảo trì**: Tách biệt hoàn toàn tầng nghiệp vụ thuần C#/Java khỏi giao diện đồ họa, cho phép 2 thành viên làm việc song song (Combat của Nam và UI/HUD của Kiên) rồi ghép nối sạch qua sự kiện.

### 3.3.6. Object Pool Pattern (Nystrom — Optimization Pattern)
- **Vấn đề**: Trong giao tranh 12 chiến binh, hiệu ứng đạn bay, chữ sát thương nổi, tia lửa va chạm và ánh sáng đuốc động xuất hiện liên tục hàng chục lần mỗi giây. Việc gọi `new` / `QueueFree()` liên tục sẽ kích hoạt Garbage Collector (GC) của JVM/.NET và gây giật khung hình nghiêm trọng trên điện thoại Android và laptop dùng card onboard `Intel(R) UHD Graphics`.
- **Giải pháp trong dự án**: Cấp phát trước một hồ chứa đối tượng tái sử dụng; khi đối tượng rảnh thì ẩn và tắt hẳn callback `_Process` để không tốn chu kỳ CPU.
- **Lớp cài đặt thật**: `GodotNodePool<T> where T : Node3D` (`scripts/core/ObjectPool/GodotNodePool.cs`, quản lý `131` node VFX/floating text); hồ chứa `8` nguồn sáng động `OmniLight3D` (`DarkAvalonAtmosphere.cs`, tự động phân bổ lại tới các cổng/đèn đường gần camera nhất theo ngân sách Potato `2` / LowIntelUhd `4` / High `8`); kỹ thuật cấp phát trước `Paint`/`RectF`/`Path` trong `AndroidGameRenderer.java`.
- **Lợi ích bảo trì**: Giữ ổn định hoàn toàn số lượng đối tượng trong pool (`131 → 131`, không rò rỉ bộ nhớ) và loại bỏ hiện tượng micro-stutter trong giao tranh tổng.

### 3.3.7. Builder, Composite & Flyweight Patterns (GoF — Creational & Structural)
- **Vấn đề**: Trong GĐ1, nhân vật 2.5D chuẩn LPC gồm nhiều lớp chồng xếp (`BODY`, `PANTS`, `TORSO`, `HAIR`, `WEAPON`) cắt từ spritesheet `64×64`. Nếu mỗi nhân vật nạp lại ảnh gốc sẽ tốn RAM; nếu lắp ghép thiếu thứ tự Z-index hoặc thiếu phần thân (`BODY`) sẽ gây lỗi hiển thị nghiêm trọng. Trong GĐ2, màn hình trận đấu cần lắp ghép nhiều hệ thống con độc lập vào một nút điều phối.
- **Giải pháp trong dự án**: Phối hợp bộ ba **Flyweight** (chia sẻ dữ liệu cắt khung hình), **Composite** (tập hợp nhiều lớp sprite sắp xếp theo Z-index), và **Fluent Builder** (ràng buộc thứ tự khởi tạo hợp lệ, ném `IllegalStateException` nếu thiếu `BODY`).
- **Lớp cài đặt thật**: `LpcSpriteSheet` (Flyweight, `TILE_SIZE = 64`), `SpriteLayer implements Comparable<SpriteLayer>`, `CompositeCharacterVisual` (Composite), `LpcCharacterBuilder` (Fluent Builder) trong `Src_Game/Render/`; và mô hình Composition Root trong `ArenaHudHost.cs` (`scripts/ui/ArenaHudHost.cs`).
- **Lợi ích bảo trì**: Tiết kiệm bộ nhớ đồ họa, kiểm chứng toàn vẹn đối tượng ngay lúc khởi tạo (được phủ test bởi 3 test case riêng trong `GameUnitTestSuite.java`).

### 3.3.8. Template Method, Adapter & Facade Patterns (GoF — Behavioral & Structural)
- **Vấn đề**:
  1. Vòng lặp game cố định (`Fixed Timestep`) trong Java và vòng đời 6 màn hình UI trong Godot đều có bộ khung xử lý giống nhau (tính `dt` kẹp chống *spiral of death*; quản lý Tween nút, Toast, `SettingsOverlay`, dọn dẹp `_ExitTree()`), chỉ khác phần chi tiết từng màn hình.
  2. Plugin đám mây `addons/talo` v1.3.0 được viết hoàn toàn bằng GDScript bất đồng bộ (`await` signal), trong khi toàn bộ tầng UI và Meta của dự án viết bằng C# `.NET 8` hướng `Task<T>`.
- **Giải pháp trong dự án**:
  - Áp dụng **Template Method** cho `GameEngineLoop` (khung `run()` cố định gọi `fixedUpdate(dt)` và `render(alpha)`) và `BaseUiScreenController` (khung `_ExitTree()`, `NavigateToScene()`, `OnLogoutRequested()` cùng hook `protected virtual void OnScreenExit()`).
  - Áp dụng **Adapter + Facade** cho `TaloService`: bọc toàn bộ API GDScript phức tạp của `addons/talo` qua 2 cầu nối mỏng (`talo_auth_bridge.gd`, `talo_saves_bridge.gd`), chuyển đổi signal GDScript sang C# `TaskCompletionSource<T>` có timeout an toàn `8s–10s` và tự động rơi về chế độ Offline (`ApplyLocalOfflineLogin`).
- **Lớp cài đặt thật**: `core.GameEngineLoop`, `core.LivingEntity` (hook `onDeath()`), `Godot3DArena.UI.BaseUiScreenController`, `Godot3DArena.Services.TaloService` (`scripts/services/TaloService.cs`), `talo_auth_bridge.gd`, `talo_saves_bridge.gd`.
- **Lợi ích bảo trì**: Cắt giảm hàng trăm dòng mã trùng lặp giữa 6 màn hình UI; cô lập hoàn toàn sự khác biệt ngôn ngữ C# ↔ GDScript vào duy nhất một lớp dịch vụ `TaloService`.

### 3.3.9. Spatial Partitioning & Input Buffer / Command Pattern (Nystrom)
- **Vấn đề**:
  1. Trên chiến trường rộng `720×720m` với 12 chiến binh, 8 bãi quái, `1,926` cây, `12,453` tảng đá và `106` công trình, kiểm tra va chạm cặp đôi $O(N^2)$, gửi gói tin vị trí toàn bản đồ, hay dựng toàn bộ mesh trong 1 khối `MultiMesh` duy nhất sẽ khiến cả CPU, GPU và băng thông mạng quá tải.
  2. Khi người chơi bấm liên hoàn chiêu trong lúc đòn đánh trước chưa kết thúc animation, nếu bỏ qua input sẽ gây cảm giác "nuốt chiêu" khó chịu.
- **Giải pháp trong dự án**:
  - **Spatial Partitioning 3 cấp độ thực tế**: (i) `combat.SpatialGridAoI` (`128×128 px`) cho truy vấn va chạm cận kề trong Java; (ii) `GodotCullArea` (lưới `6×6` trên `720m` hoặc `3×3` trên `180m`) ánh xạ vị trí XZ sang Photon Interest Group (`1..36`) và chỉ đăng ký 5 ô lân cận hình chữ thập von Neumann (`|Δr| + |Δc| <= 1`); (iii) **Phân mảnh không gian `10×10` (`72×72m/ô`)** tại runtime trong `Map720RuntimeOptimizer` và `DarkAvalonAtmosphere` để Frustum Culling của Godot chỉ vẽ các ô nằm trong khung hình camera.
  - **Command + Input Buffer**: `InputBufferQueue` lưu trữ `ICombatCommand` trong cửa sổ thời gian **`180 ms`** để tự động xả chiêu ngay khung hình đầu tiên nhân vật rảnh tay.
- **Lớp cài đặt thật**: `combat.SpatialGridAoI` (`Src_Game/Combat/SpatialGridAoI.java`), `Photon.Pun.GodotBridge.GodotCullArea` (`scripts/network/PhotonBridge/GodotPunUtilities.cs`), `Map720RuntimeOptimizer` & `DarkAvalonAtmosphere` (`scripts/gameplay/World/`), `InputBufferQueue` (`scripts/core/Command/InputBufferQueue.cs`).
- **Lợi ích bảo trì**: Hạ tải mạng và tải GPU theo tỷ lệ diện tích khung nhìn thay vì diện tích toàn bản đồ, góp phần trực tiếp đưa FPS trên `Intel(R) UHD Graphics` từ `31.0` lên `79.7 FPS`.

---

## 3.4. THIẾT KẾ SƠ ĐỒ LỚP CHI TIẾT — KIẾN TRÚC GODOT 4.7.2 C# HIỆN HÀNH

Bản `main` hiện hành (`commit c5e2223`) của `SurvivalHeroes_Godot/` hợp nhất hoàn chỉnh thành quả của cả nhóm thành một kiến trúc C# `.NET 8` đa tầng rõ nét. Sơ đồ Lớp Thiết kế Chi tiết cho toàn bộ hệ thống Godot 4.7.2 được trình bày tại **Hình 3.3**:

<p align="center">
  <img src="../images/uml/uml_11_class_thiet_ke_godot_hybrid_meta.png" alt="Sơ đồ Lớp Thiết kế Chi tiết — Kiến trúc Godot 4.7.2 C# (Meta/Talo + Hybrid Combat + Perf Optimizer)" width="96%"/>
</p>
<p align="center"><i>Hình 3.3: Biểu đồ Lớp Thiết kế Chi tiết (DCD) của phiên bản Godot 4.7.2 C# hiện hành, gồm 3 phân hệ chính: Meta/UI/Talo Cloud, Hybrid MOBA×BR Combat, và World/Performance/Photon Bridge.</i></p>

> **Ghi chú trung thực về hai ngăn xếp gameplay cùng tồn tại trong kho mã nguồn**:
> - **Luồng chơi hoàn chỉnh mặc định (`project.godot` Main Scene → Đấu trường)**: `Login.tscn` → `Lobby.tscn` (kèm `MatchmakingOverlay` & 4 màn hình phụ `HeroSelect`, `AetherCircuit`, `ShopMarket`, `Inventory`) → `LoadingScreen.tscn` (`SceneLoadingRequest`) → **`PlaytestMap720.tscn`** (điều phối bởi `Map720PlaytestController.gd` + `Map720.tscn` + `ArenaHudHost.cs` → `HybridMatchDirector.cs` + `ArenaHud.cs` + `HybridZeroStopOverlay.cs` + `Map720RuntimeOptimizer.cs` + `DarkAvalonAtmosphere.cs`).
> - **Ngăn xếp Đấu trường Mạng Photon (`scenes/legacy/MainArena.tscn` & `scripts/gameplay/`)**: gồm `ArenaGameManager.cs`, `HeroCharacter.cs`, `WeaponSkillSystem.cs`, `EquipmentSystem.cs`, `SafeZoneController.cs`, `FogOfWarSystem.cs`, `GodotCullArea`, `GodotPhotonService.cs`, `GodotPhotonView.cs`, phục vụ kết nối 2 máy chơi qua Photon Cloud (`launchers/Chay_2_Nguoi_Choi_Photon.bat`).

### 3.4.1. Tầng Meta, Giao diện 7 Màn hình & Talo Cloud (`Godot3DArena.Core`, `Godot3DArena.Services`, `Godot3DArena.UI`)

- **Hệ phân cấp màn hình (`BaseUiScreenController`)**: Lớp trừu tượng `BaseUiScreenController : Control` (`279` dòng) tập trung toàn bộ cơ chế dùng chung: vòng đời Tween phản hồi nút (`ButtonHoverScale = 1.04`, `ButtonPressScale = 0.95`, `TweenDuration = 0.11s`), thông báo Toast Navy+Gold, thanh tiền tệ `CurrencyTopBarBinder`, cửa sổ cài đặt `SettingsOverlay` (gồm luồng đăng xuất `TaloService.LogoutAsync()` → quay về `Login.tscn`), và chuyển cảnh chống bấm đúp (`IsTransitioning`).
- **Xác thực & Lưu đám mây (`ITaloBackendService` → `TaloService` + `CloudSaveCoordinator`)**:
  - `TaloService` (`711` dòng) là Autoload Singleton khởi tạo `talo_auth_bridge.gd` và `talo_saves_bridge.gd`, đồng bộ 7 thuộc tính hồ sơ (`display_name`, `level`, `exp`, `level_v2`, `gold`, `diamonds`, `tokens`) qua cơ chế gom lô (`debounce_update`) và quản lý hai tệp lưu đám mây có tên cố định: `"aether_circuit"` và `"inventory_data"`.
  - `CloudSaveCoordinator` (`101` dòng) thực hiện **ghi kép (Dual-Write)**: luôn ghi trước xuống đĩa cục bộ (`user://aether_circuit_local.json`, `user://inventory_local.json`) qua `LocalJsonStorage`, sau đó đẩy bất đồng bộ lên Talo Cloud nếu người chơi đang đăng nhập trực tuyến.
- **Tầng Meta State thuần C# (Observer + Anti-Tamper)**:
  - `AetherCircuitState` (`586` dòng): Quản lý **30 viên ngọc** (`6 dòng × 5 bậc I..V`), **3 Lõi Aether** (`set_day_chuyen`, `hoa_bao_no`, `khien_aether`), `12` ô khảm + `3` trang mặc định, chế tạo ngọc tỷ lệ `2 → 1`. Để **chống gian lận chỉ số**, hệ thống chỉ tuần tự hóa danh sách ID và số lượng (`active_page`, `gem_inventory`, `pages`), còn tổng chỉ số `AetherTotalStats` luôn được tính lại cục bộ bằng `CalculateStats(AetherPageData)`.
  - `MatchmakingOverlay` (`607` dòng): Máy trạng thái 4 bước (`Idle`, `Searching`, `MatchFound`, `AcceptedLaunching`). Ở Pha 1 hiển thị thanh nổi trên đỉnh không khóa tương tác Sảnh (tự kiểm tra `GodotPhotonService.CurrentRoom.PlayerCount` nếu đang trong phòng Photon thật); ở Pha 2 bật modal 12 ô sẵn sàng đếm ngược `10s`.
  - `SceneLoadingRequest` (`40` dòng) & `LoadingScreenController` (`260` dòng): Truyền ngữ cảnh trận đấu qua DTO tĩnh và tải `PlaytestMap720.tscn` bất đồng bộ bằng `ResourceLoader.LoadThreadedRequest` (có fallback an toàn sang `ChangeSceneToFile` nếu shader GL Compatibility cần khởi tạo trên luồng chính), đảm bảo thời gian hiển thị tối thiểu `1.65s` kèm `8` mẹo sinh tồn xoay vòng.

### 3.4.2. Tầng Chiến đấu Hybrid MOBA × Battle Royale (`Godot3DArena.Core.Hybrid`, `Godot3DArena.Gameplay.Hybrid`)

- **`ArenaHudHost` (`203` dòng — Composition Root)**: Gắn trực tiếp vào `PlaytestMap720.tscn`, chịu trách nhiệm khởi tạo và đấu nối 4 trụ cột runtime: `ArenaHud`, `HybridMatchDirector`, `Map720RuntimeOptimizer`, và `SettingsOverlay`; đồng thời quản lý phím nóng `[F8]` đổi preset đồ họa, `[ESC]` đóng lớp phủ theo thứ tự ưu tiên và cờ `hud_blocks_input` chặn chuột/phím gameplay khi người chơi đang mở bản đồ hoặc túi đồ.
- **`HybridMatchDirector` (`1,591` dòng)**: Vừa là nhạc trưởng điều phối toàn trận đấu, vừa hiện thực `IHybridCombatTarget` đại diện cho nhân vật người chơi cục bộ. Quản lý đủ **12 chiến binh** (1 người chơi + 11 AI Bot có tên riêng: *Vân Tiễn, Huyền Hỏa, Ảnh Sát, Thiết Quyền, Lôi Thần, Huyết Kiếm, Bạch Long, Minh Nguyệt, Bão Vũ, Hoàng Kim, Tinh Vân*), `8` bãi quái rừng (hồi sinh sau `22s`), Hòm Thính Đỏ định kỳ (lần đầu `22s`, lặp mỗi `34s`), đạo cụ phá hủy (`WoodenCrate/Barrel 110 HP`, `WoodenBarricade 180 HP`, `IronChest 190 HP`, `GoldenChest 280 HP`), hệ thống chiêu `Q/E/R` (tiêu hao MP `18/22/35`, hồi chiêu cơ bản `4.5s/7.5s/14.0s` nhân `(1 - CDR)`, tối thiểu `1.2s`) và thực thi đầy đủ **14 nội tại trang bị T4–T6**.
- **`HybridCombatant3D` (`805` dòng)**: Kế thừa `CharacterBody3D`, cài đặt `IHybridCombatTarget`, thực thi vòng lặp AI **5 mức ưu tiên**: *(1) Thoát khỏi vùng độc Vòng Bo → (2) Giao chiến kẻ địch trong `18m` (tự giữ khoảng cách thả diều đối với tướng tầm xa) → (3) Bám sát đội trưởng khi cách `> 22m` ở chế độ Đôi/Tổ đội → (4) Tự nhặt hòm đồ (`<= 65m`), đập thùng (`<= 48m`) và tự động nâng cấp trang bị → (5) Tuần tra trong vòng bo kế tiếp*. Tích hợp **kỹ thuật Potato #6**: bot/quái cách người chơi `> 65m` chỉ chạy vật lý/AI **1/4 tần suất** (`_farSkipTicks < 4`, cộng dồn `_farAccumDt`).
- **`HybridSafeZone3D` (`211` dòng)**: Điều khiển vòng bo **5 giai đoạn** trên `Map720` (`InitialRadius = 345.6m`, tâm vòng bo kế tiếp dịch ngẫu nhiên trong phạm vi `(CurrentRadius - NextRadius) * 0.82`), gây sát thương chuẩn mỗi `1.0s` tăng dần `16 → 28 → 48 → 76 → 120 DPS`.
- **`HybridLootContainer3D` (`336` dòng)**: Thống nhất 4 loại hòm đồ (`Ground`, `Chest`, `Airdrop` thả từ độ cao `18m`, và `DeathBox` chứa `bounty 200G + 30% vàng nạn nhân + shutdownBonus`) với khóa cứng chống trục lợi Swap-Laundering.

### 3.4.3. Tầng Tối ưu Hiệu năng, Khí quyển & Cầu nối Mạng Photon

- **`Map720RuntimeOptimizer` (`1,070` dòng)**: Thực hiện tối ưu hoàn toàn lúc chạy (runtime-only, không làm biến đổi file `Map720.tscn` trên đĩa) với 4 mức cấu hình `GraphicsQualityPreset`: `LowIntelUhd` (mặc định), `Medium`, `High`, và `UltraLowPotato`. Tự động phân mảnh `10×10` (`72×72m`) cho `RocksMultiMesh`, `TreeVariants`, `MapProps720` và `DividerWallsVisuals`, đồng thời điều khiển **6 kỹ thuật tối ưu cho máy yếu** (trình bày chi tiết tại Mục 4.3.d).
- **`DarkAvalonAtmosphere` (`927` dòng)**: Kiến tạo bầu không khí kỳ ảo Dark Avalon lúc runtime — ánh trăng định hướng, tonemap ACES, hồ chứa `8` đèn đuốc `OmniLight3D` ấm áp di chuyển động theo vị trí camera, cỏ 3D alpha-cutout chia lưới `10×10` và màn sương vực thẳm bao biên bản đồ.
- **`GodotPhotonService` (`673` dòng) & `GodotPhotonView` (`201` dòng)**: Bọc `Photon3Unity3D.dll` với hai chế độ **Photon Cloud thật** (`region: "asia"`, `SendRate = 20Hz`, `SerializationRate = 12Hz`, `.NET 8 Timer 100ms` gửi `SendAcksOnly()`) và **Local Loopback Room** (`"SH-8899"`). Đặc biệt, `GodotPhotonView` sử dụng `StaticTypeRpcCache` quét Reflection cho `[PunRPC]` đúng **1 lần duy nhất cho mỗi kiểu C#** nhằm loại bỏ hoàn toàn GC spike khi gọi RPC trong trận.

---

## 3.5. THIẾT KẾ CƠ SỞ DỮ LIỆU VÀ CẤU TRÚC DỮ LIỆU JSON

### 3.5.1. Kiến trúc Data-Driven của Kho 74 Vật phẩm (`assets/data/hybrid_items.json`)

Thay vì cứng hóa (hardcode) thông số 74 trang bị vào mã nguồn C#, nhóm thiết kế tệp dữ liệu chuẩn JSON [`SurvivalHeroes_Godot/assets/data/hybrid_items.json`](../../SurvivalHeroes_Godot/assets/data/hybrid_items.json) (`1,354` dòng) được `HybridItemDatabase` giải mã một lần khi khởi động. Cấu trúc một bản ghi trang bị thực tế (trích mẫu `wpn_core_t1` và `wpn_crit_t2`):

```json
{
  "wpn_core_t1": {
    "name": "Phôi Vũ Khí",
    "category": "WEAPON",
    "tier": 1,
    "branch_group": "",
    "recommended_roles": ["AD", "MID", "SP", "JG", "TOP"],
    "buy_price": 400,
    "upgrade_cost": 400,
    "salvage_gold": 100,
    "switch_cost": 0,
    "max_stack": 1,
    "next_tier_ids": ["wpn_crit_t2", "wpn_lethality_t2", "wpn_staff_t2"],
    "stats": [{ "stat": "ADAPTIVE_POWER", "type": "FLAT", "value": 12 }],
    "passive_id": ""
  }
}
```

Cơ cấu **74 vật phẩm** phân bổ khoa học theo **5 nhóm** và **6 bậc phẩm chất (`T1 → T6`)** (**Bảng 3.5**):

| Nhóm vật phẩm (`category`) | T1 (Phôi) | T2 (Lục) | T3 (Lam) | T4 (Tím — Mở Nội tại) | T5 (Cam — Cực đại) | T6 (Đỏ — Thính độc quyền) | Tổng số |
|:---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **`WEAPON`** *(Vũ khí)* | 1 | 3 | 3 | 6 | 6 | 1 (`wpn_red_dragonblade`) | **20** |
| **`ARMOR`** *(Giáp)* | 1 | 3 | 3 | 4 | 4 | 1 (`arm_red_titan`) | **16** |
| **`BOOTS`** *(Giày)* | 1 | 4 | 4 | 4 | 4 | 0 | **17** |
| **`ACCESSORY`** *(Phụ kiện)* | 1 | 4 | 4 | 4 | 4 | 0 | **17** |
| **`CONSUMABLE`** *(Tiêu hao)* | 2 | 1 | 1 | 0 | 0 | 0 | **4** |
| **Tổng cộng toàn bộ JSON** | **6** | **15** | **15** | **18** | **18** | **2** | **74** |

- **Quy tắc kinh tế theo bậc**: Mua phôi T1 = `400G`; nâng cấp `T1→T2: 400G`, `T2→T3: 600G`, `T3→T4: 900G`, `T4→T5: 1200G`; chuyển nhánh ngang bậc (`SwitchBranch`) = `200G (T2)`, `300G (T3)`, `400G (T4)`; phân rã lấy vàng (`Salvage`) = `100G / 250G / 450G / 800G / 1200G / 1400G` (từ T1 đến T6).
- **14 Nội tại trang bị T4–T6 được thực thi thật trong `HybridMatchDirector`**: `passive_anti_heal_40` (-40% hồi máu 3s), `passive_armor_pen_35` (xuyên 35% giáp/kháng phép), `passive_spell_burst` (+90 + 35% MP), `passive_execute_slash` (+25% sát thương lên mục tiêu `<35%` HP), `passive_thorn_reflect` (phản 22% sát thương chuẩn), `passive_frost_shield` (làm chậm 25% trong 2s), `passive_sunfire_aura` (đốt 48 sát thương phép/giây bán kính `4.2–4.4m`), `passive_magic_barrier` (khiên phép 260 mỗi 12s), `passive_sprint_boost` (+12% tốc chạy 2.5s sau khi dùng chiêu), `passive_stasis_guard` (tạo khiên 350 khi `<25%` HP, CD 25s), `passive_team_aegis` (+15 Giáp & Kháng phép), `passive_revive_angel` (hồi sinh 40% HP, CD 45s), `passive_vamp_frenzy` (+15% hút máu kỹ năng / +8% đánh thường), và `passive_dragon_slayer` (+6% máu tối đa mục tiêu).

### 3.5.2. Cấu trúc Lưu trữ Hồ sơ Talo Cloud & Local Meta

Hệ thống kết hợp lưu trữ phân cấp giữa tệp cục bộ (`user://`) và **Talo Cloud** để đảm bảo chơi mượt cả khi có mạng lẫn ngoại tuyến:

| Dữ liệu | Vị trí lưu cục bộ (`LocalJsonStorage`) | Vị trí lưu đám mây (`TaloService`) | Cơ chế toàn vẹn & chống gian lận |
|:---|:---|:---|:---|
| **Phiên đăng nhập** | `user://login_prefs.cfg` | Talo Player Authentication (`login`/`register`) | Ghi nhớ tài khoản tùy chọn; tự rơi về `ApplyLocalOfflineLogin` sau timeout `8s–10s`. |
| **Hồ sơ & Tiền tệ** | Bộ nhớ phiên `PlayerProfileState` | 7 Player Props (`display_name`, `level`, `exp`, `level_v2`, `gold`, `diamonds`, `tokens`) | Gom lô qua `debounce_update` chống spam request REST API. |
| **Mạch Aether** | `user://aether_circuit_local.json` | Talo Save `"aether_circuit"` | Chỉ lưu ID ngọc/lõi & số lượng; tính lại tổng chỉ số bằng `CalculateStats` tại client để chặn sửa chỉ số trực tiếp trong JSON. |
| **Túi đồ & Đai tiếp tế** | `user://inventory_local.json` | Talo Save `"inventory_data"` | Ghi kép Dual-Write qua `CloudSaveCoordinator`; đồng bộ 3 ô Đai tiếp tế `[F]`, `[G]`, `[C]`. |
| **Tướng đang chọn** | `user://hero_select_local.json` | Đồng bộ tên hiển thị sang `PlayerProfileState` | Lưu hệ phái (`Warrior/Mage/Assassin/Archer`) và tên chiến binh tùy chỉnh. |
| **Lịch sử trận (GĐ1)** | `data/match_history.json` (`JsonFileMatchRepository`) | Cục bộ trên Dedicated Server | Khóa đồng bộ đa luồng (`synchronized`), chuẩn DTO `MatchSummary`. |

### 3.5.3. Cơ chế Khóa DeathBox Chống Swap-Laundering (Rửa đồ lấy Vàng)

Trong thể loại Battle Royale có phân rã đồ từ Hòm Xác (`DeathBox`), một lỗ hổng kinh tế kinh điển là *Swap-Laundering*: người chơi đổi món đồ cá nhân đã mua vào hòm xác kẻ địch rồi bấm "Phân rã" để rửa thành vàng chênh lệch hoặc trục lợi từ đồ đồng đội. Nhóm thiết kế trường nguồn gốc bất biến ngay trong `HybridItemInstance`:
- `VictimId` (`int`, mặc định `-1` với mọi vật phẩm mua từ shop, mở rương hoặc thuộc sở hữu cá nhân).
- `VictimTeamId` (`int`, mặc định `-1`).

Khi một chiến binh tử vong, `HybridInventory.ExtractAllLootOnDeath()` đóng dấu `VictimId` và `VictimTeamId` lên toàn bộ trang bị rơi vào `DeathBox`. Phương thức `HybridLootContainer3D.CanSalvageItem(inst, looter)` kiểm tra nghiêm ngặt **4 điều kiện khóa cứng**:
1. Hòm đồ phải đúng loại `HybridLootSourceType.DeathBox`.
2. `inst.VictimId != -1` (vật phẩm cá nhân người chơi tự đổi vào hòm mang `VictimId = -1` sẽ bị khóa nút Phân rã vĩnh viễn).
3. `inst.VictimId != looter.PlayerId` (không tự phân rã đồ của chính mình).
4. `inst.VictimTeamId != looter.TeamId` (khi `AllowSalvageTeammate = false`, chặn trục lợi đồ đồng đội).

### 3.5.4. Các Công thức Toán học Cốt lõi trong `HybridInventory`

1. **Quy đổi Phôi Thích Ứng (`ADAPTIVE_POWER`)**: Giúp phôi T1 dùng chung cho cả 4 hệ phái nhưng tự chuyển đổi đúng sức mạnh theo hồ sơ tướng:
   $$\text{ApplyMod}(\text{ADAPTIVE\_POWER}, v) = \begin{cases} \text{MAGIC\_POWER} \mathrel{+}= 1.75 \times v & \text{nếu hệ Pháp Sư (Magic)} \\ \text{ATTACK} \mathrel{+}= 1.0 \times v & \text{nếu hệ Chiến Binh / Sát Thủ / Xạ Thủ (Physical)} \end{cases}$$

2. **Tổng hợp Chỉ số & Giới hạn Cân bằng (`StatLimits`)**: Tích hợp chỉ số cơ bản hệ phái, Mạch Aether (`MaxHp×2.5`, `PhysDmg×1.4`, `MagicDmg×1.8`, `Crit%`, `MS%`), 4 ô trang bị và `TimedBuffs`:
   $$\text{Stat}_{\text{final}} = \text{clamp}\Big((\text{base} + \sum \text{flatAdd}) \times (1 + \sum \text{pctAdd}) \times \prod (1 + \text{pctMult}),\; \text{min},\; \text{max}\Big)$$
   với các ngưỡng kẹp chống phá vỡ cân bằng: `CDR ∈ [0, 0.45]`, `LIFESTEAL ∈ [0, 0.60]`, `MOVE_SPEED ∈ [180, 650]`, `CRIT_RATE ∈ [0, 1.0]`.

3. **Công thức Giảm trừ Giáp / Kháng Phép (`CalcMitigatedDamage`, hằng số `K = 100`)**:
   $$\text{effDef} = \text{defense} \times \big(1 - \text{clamp}(\text{pctPen}, 0, 0.9)\big) - \text{flatPen}$$
   $$\text{mult} = \begin{cases} \dfrac{100}{100 + \text{effDef}} & \text{khi } \text{effDef} \ge 0 \\[8pt] 2 - \dfrac{100}{100 - \text{effDef}} & \text{khi } \text{effDef} < 0 \end{cases}, \qquad \text{FinalDamage} = \max\big(1,\; \text{rawDamage} \times \text{mult}\big)$$

4. **Bộ gợi ý lên đồ khắc chế trượt hàm mũ 30 giây (`PickSuggestedBranch`)**: Mỗi khung hình `dt`, bộ đếm sát thương gánh chịu giảm dần theo quy luật suy rã hàm mũ $D(t + dt) = D(t) \cdot e^{-dt / 30}$. Khi độ chênh lệch $|D_{\text{magic}} - D_{\text{phys}}| > 20$, hệ thống tự động đánh dấu gợi ý nhánh Giáp Vật Lý hoặc Kháng Phép ngay trên thẻ Zero-Stop `[F2]`.

---

## 3.6. THIẾT KẾ KIẾN TRÚC THÀNH PHẦN — UML COMPONENT DIAGRAM

Để đáp ứng đầy đủ yêu cầu về biểu đồ kiến trúc cấp thành phần trong đề cương học phần, nhóm xây dựng **Sơ đồ Thành phần chuẩn UML 2.5 (Component Diagram)** với các giao diện cung cấp (**Provided Interfaces** — ký hiệu bóng tròn) và giao diện yêu cầu (**Required Interfaces** — ký hiệu ổ cắm) kết nối rõ ràng giữa 7 thành phần cốt lõi:

<p align="center">
  <img src="../images/uml/uml_12_component_kien_truc_he_thong.png" alt="Sơ đồ Thành phần (UML 2.5 Component Diagram) với Provided và Required Interfaces" width="96%"/>
</p>
<p align="center"><i>Hình 3.4: Sơ đồ Thành phần (UML 2.5 Component Diagram) mô tả biên giới các thành phần phần mềm và hợp đồng giao diện Provided/Required trong hệ thống Survival Heroes 3D.</i></p>

Chi tiết hợp đồng giao diện của từng thành phần được đặc tả tại **Bảng 3.6**:

| Thành phần (`«component»`) | Provided Interfaces *(Cung cấp)* | Required Interfaces *(Yêu cầu)* | Hiện thực tiêu biểu |
|:---|:---|:---|:---|
| **1. UI & HUD Presentation** | `IScreenNavigator`, `IHudTelemetryView`, `IZeroStopActions` | `ITaloBackendService`, `IMetaStateObserver`, `IHybridMatchQueries`, `IGraphicsPresetControl` | `BaseUiScreenController`, 6 Screen Controllers, `MatchmakingOverlay`, `LoadingScreenController`, `ArenaHudHost`, `ArenaHud`, `HybridZeroStopOverlay`, `TacticalMapOverlay`. |
| **2. Meta & Account Services** | `ITaloBackendService`, `IMetaStateObserver`, `ICloudSaveCoordinator` | `ITaloPluginGdBridge` (`addons/talo`), `ILocalStorage` | `TaloService`, `CloudSaveCoordinator`, `PlayerProfileState`, `HeroSelectState`, `AetherCircuitState`, `ShopMarketState`, `InventoryState`, `talo_auth_bridge.gd`, `talo_saves_bridge.gd`. |
| **3. Hybrid Combat Engine** | `IHybridCombatTarget`, `IHybridMatchQueries`, `IItemDatabase` | `IHybridLootRules`, `IAetherStatSource`, `IMapWorldQuery` | `HybridMatchDirector`, `HybridCombatant3D`, `HybridInventory`, `HybridItemDatabase`, `HybridLootContainer3D`, `HybridSafeZone3D`, `HybridProjectile3D`, `HybridDestructibleProp`. |
| **4. World Map720 & Perf Optimizer** | `IGraphicsPresetControl`, `IMapWorldQuery`, `IBuildingCutaway` | `IGodotSceneTree`, `ITerrainShaderUniforms` | `Map720RuntimeOptimizer`, `DarkAvalonAtmosphere`, `BuildingPrefabController.gd`, `Map720PlaytestController.gd`, `MapBuilder720.gd`, `FogOfWarSystem`. |
| **5. Photon Network Bridge** | `IPhotonRoomService`, `IPunObservable`, `IGodotPunScenePool` | `IPhotonRealtimeSdk` (`Photon3Unity3D.dll`) | `GodotPhotonService`, `GodotPhotonView`, `GodotCullArea`, `GodotPhotonTransformView3D`, `GodotCustomTypes`. |
| **6. Data & JSON Persistence** | `ILocalStorage`, `IItemCatalogAsset`, `IMatchRepository` | `FileSystem (user:// & res://)` | `LocalJsonStorage`, `assets/data/hybrid_items.json`, `poi_manifest.json`, `JsonFileMatchRepository` (GĐ1). |
| **7. Java Pure OOP & LAN/MQTT Engine *(GĐ1)*** | `ISkillAction`, `IDamageStrategy`, `IPlayerState`, `IEntityEventListener` | `IMatchRepository`, `TcpSocket / UdpBroadcast / MqttBroker` | `DedicatedGameServer`, `GameWorld`, `CombatEngine`, `SpatialGridAoI`, `SnapshotInterpolator`, `MiniMqttClient`, `AndroidGameView`. |

---

## 3.7. THIẾT KẾ KIẾN TRÚC TRIỂN KHAI — UML DEPLOYMENT DIAGRAM

Sơ đồ Triển khai (**UML 2.5 Deployment Diagram**) dưới đây mô tả các nút thực thi vật lý/đám mây (**Execution Nodes**), môi trường thời gian chạy (**Execution Environments**), các gói sản phẩm triển khai (**Artifacts**) và giao thức truyền thông thực tế của hệ thống trong cả hai chế độ vận hành (Trực tuyến qua Talo Cloud + Photon Cloud và Ngoại tuyến / LAN phòng máy):

<p align="center">
  <img src="../images/uml/uml_13_deployment_trien_khai.png" alt="Sơ đồ Triển khai (UML 2.5 Deployment Diagram) cho PC Client, Android Client, Talo Cloud, Photon Cloud và GitHub" width="96%"/>
</p>
<p align="center"><i>Hình 3.5: Sơ đồ Triển khai (UML 2.5 Deployment Diagram) thể hiện các nút vật lý, môi trường thực thi (Godot 4.7.2 Mono / .NET 8 / Jolt / JVM), dịch vụ đám mây (Talo Cloud, Photon Cloud) và giao thức mạng.</i></p>

Đặc tả chi tiết từng nút triển khai và giao thức kết nối được trình bày tại **Bảng 3.7**:

| Nút triển khai (`«device»` / `«executionEnvironment»`) | Môi trường thực thi & Cấu hình | Thành phần triển khai (`«artifact»`) | Giao thức & Cổng truyền thông |
|:---|:---|:---|:---|
| **PC Client (Windows 10/11 — Hỗ trợ cả Intel UHD)** | `Godot 4.7.2-stable Mono`, `.NET 8.0 Runtime`, `Jolt Physics 3D`, `GL Compatibility (OpenGL 3.3)` | `SurvivalHeroesFresh.dll`, `Photon3Unity3D.dll`, `Map720.tscn`, `hybrid_items.json`, `launchers\Chay_Game_Full.bat` | • `HTTPS / REST JSON` (Port 443) tới **Talo Cloud**<br/>• `UDP / ENet` tới **Photon Cloud** (`asia`, 20Hz/12Hz)<br/>• Chế độ nội bộ: **Local Loopback `"SH-8899"`** & **Offline Fallback** |
| **PC Client / Dedicated Server *(GĐ1 Java)*** | `Java SE (JDK 17 / 21 / 26)` | `Src_Game/` (`Main.class`, `DedicatedGameServer.class`), `data/match_history.json` | • `TCP Socket` (Port `8080`, `TCP_NODELAY`, `IPTOS_LOWDELAY`, tick `33ms`)<br/>• `UDP Broadcast` (Port `8888`, `LanDiscovery`) |
| **Android Mobile Client *(GĐ1)*** | `Android Runtime (ART)` | `Android_Game/` APK (`AndroidGameView`, `AndroidGameRenderer`, `VirtualJoystick`) | • `TCP LAN` (Wi-Fi nội bộ) hoặc `MQTT 3.1.1 over TCP` (vượt 4G Carrier-Grade NAT qua `MiniMqttClient`) |
| **Talo Game Services Cloud** | Cloud SaaS (`v1.3.0` API) | Player Auth, Player Props (7 trường), Cloud Saves (`aether_circuit`, `inventory_data`), Event Analytics (`match_started`) | `HTTPS / TLS 1.2+` (JSON REST, timeout client `8s–10s`) |
| **Photon Realtime Cloud** | Exit Games Cloud (`Region: asia`) | Room Matchmaking, Relay, Custom Properties, Interest Groups (`GodotCullArea 6×6`) | `UDP` (`SendRate 20Hz`, `Serialize 12Hz`, `SendAcksOnly 100ms`) |
| **GitHub Source & CI Storage** | `github.com/Tran1209/UML-Patterns-Mastery` | Mã nguồn nhánh `main` (`c5e2223`), bộ công cụ `tools/`, hồ sơ báo cáo 7 chương | `HTTPS / Git` |

---

## 3.8. THIẾT KẾ GIAO DIỆN NGƯỜI DÙNG (UI/UX DESIGN)

Thiết kế giao diện của **Survival Heroes 3D — Ruins of Avalon** được xây dựng theo triết lý **"Trực quan cổ điển — Thao tác không gián đoạn (Zero-Stop Combat UX)"**, đáp ứng đồng thời tính thẩm mỹ fantasy và tốc độ phản xạ của thể loại MOBA × Battle Royale:

### 3.8.1. Hệ thống Nhận diện Thị giác Navy + Gold & Khung 9-Slice
- **Bảng màu thống nhất (`UiStyleFactory.cs`)**: Nền xanh thẫm hoàng gia *Dark Navy* (`rgba(22, 33, 59, 0.96)`), viền và chữ tiêu đề ánh kim *Antique Gold* (`#FDE68A` / `#F3C969`), mã màu 5 bậc độ hiếm chuẩn RPG (`Common` xám bạc → `Uncommon` lục ngọc → `Rare` lam ngọc → `Epic` tím cổ ngữ → `Legendary` vàng cam).
- **Khung 9-Slice (`StyleBoxTexture`)**: Toàn bộ khung đăng nhập, modal xác nhận trận đấu 12 chiến binh và bảng tải bản đồ sử dụng kỹ thuật **9-slice texture** viền vàng có họa tiết góc, đảm bảo co giãn sắc nét trên mọi tỷ lệ màn hình (`1280×720`, `1366×768`, `1920×1080`, `stretch = canvas_items / expand`) mà không làm méo góc viền.
- **Vi tương tác (Micro-interactions)**: Mọi nút bấm đi qua `BaseUiScreenController.BindActionButton(...)` đều có hoạt ảnh Tween phóng nhẹ `1.04×` khi rê chuột (`HoverTintColor`) và nhún `0.95×` khi nhấn (`PressTintColor`) trong `0.11s`, giúp phản hồi xúc giác rõ rệt.

### 3.8.2. Kiến trúc Luồng Màn hình 7 Cảnh & Ghép trận 2 Pha
Luồng chuyển cảnh được tổ chức hình nan hoa xung quanh `Lobby.tscn` nhằm tối thiểu số lần nhấp chuột để vào trận:

```mermaid
flowchart LR
    LOGIN["1. Login.tscn<br/>(Talo Auth / Offline)"] --> LOBBY["2. Lobby.tscn<br/>(Sảnh chính + Chọn Đơn/Đôi/Tổ đội)"]
    LOBBY <--> HERO["3. HeroSelect.tscn<br/>(4 Hệ phái + 3D Turntable + Radar)"]
    LOBBY <--> AETHER["4. AetherCircuit.tscn<br/>(12 ô Ngọc + 3 Lõi + Ghép 2→1)"]
    LOBBY <--> SHOP["5. ShopMarket.tscn<br/>(Cửa hàng / Đấu giá / Rương / Huy hiệu)"]
    LOBBY <--> INV["6. Inventory.tscn<br/>(Kho đồ + Đai tiếp tế 3 ô F/G/C)"]
    LOBBY -->|"Bấm BẮT ĐẦU"| MM1["Pha 1: MatchmakingOverlay<br/>(Thanh nổi không chặn Sảnh)"]
    MM1 -->|"Đủ 12/12"| MM2["Pha 2: Popup 9-Slice<br/>(12 ô Sẵn sàng + Đếm ngược 10s)"]
    MM2 -->|"Bấm SẴN SÀNG"| LOAD["7. LoadingScreen.tscn<br/>(LoadThreadedRequest + 8 Mẹo)"]
    LOAD --> ARENA["PlaytestMap720.tscn<br/>(Map720 + ArenaHud + Zero-Stop)"]
```

### 3.8.3. Thiết kế HUD Zero-Stop `[F1–F4]` & Bản đồ Chiến thuật `[M]`
1. **Lưới 2×2 Zero-Stop (Góc trái dưới — `HybridZeroStopOverlay`)**: Giải quyết bài toán lớn nhất của game kết hợp MOBA và Battle Royale — *người chơi không thể đứng yên mở cửa hàng lớn giữa lúc đang chạy bo hoặc giao tranh*. Bốn ô cố định `[F1] Vũ Khí`, `[F2] Giáp`, `[F3] Giày`, `[F4] Phụ Kiện` luôn hiển thị giá vàng và nhánh gợi ý khắc chế theo sát thương 30 giây gần nhất:
   - **Bấm ngắn `[F1..F4]`** (hoặc click trái, có chống bấm lặp `0.25s`): Mua phôi T1 hoặc nâng cấp thẳng lên bậc kế tiếp ngay khi đang di chuyển/đánh nhau.
   - **Giữ `0.40s` hoặc click phải**: Mở thẻ soi chi tiết và chuyển nhánh trang bị (`SwitchBranch`).
2. **Thanh Dragon-Wing HUD (Giữa dưới — `ArenaHud`)**: Gom cầu sinh lực/năng lượng đôi (`HpMpOrbView`), cấp độ, lượng vàng, `6` ô vật phẩm tiêu hao `[1..6]`, `3` ô chiêu thức `[Q/E/R]` hiển thị đếm ngược hồi chiêu chính xác tới `0.1s`, và các nút hành động `DASH [Space]`, `ATK [LMB]`, `MOVE [RMB]`.
3. **Bản đồ Chiến thuật Toàn cảnh `[M]` (`TacticalMapOverlay`)**: Hiển thị toàn bộ bản đồ `720×720m` theo lưới tọa độ `A–H × 1–8` cùng 22 địa danh tiếng Việt, vòng bo hiện tại/kế tiếp, bảng chú giải (`MAP LEGEND`), mục tiêu trận đấu, hỗ trợ phóng to/thu nhỏ (`+/-`), kéo thả xem bản đồ và đặt đánh dấu chiến thuật (`Ping [F]` / chuột phải).
4. **Cơ chế Quản lý Ngăn xếp Overlay & Khóa Input**: `ArenaHudHost` lắng nghe `OverlayInputBlockingChanged` để bật cờ `hud_blocks_input` mỗi khi người chơi mở `[M]`, `[Tab]`, `[I]` hoặc `[ESC]`, đảm bảo thao tác chuột trên giao diện không kích hoạt nhầm đòn đánh hay bước di chuyển trong thế giới 3D.

---

## 3.9. TỔNG KẾT CHƯƠNG 3

Chương 3 đã hoàn thiện toàn bộ thiết kế hướng đối tượng (OOD) cho hệ thống **Survival Heroes 3D (Ruins of Avalon)** trên cả 5 góc nhìn kiến trúc chuẩn UML 2.5 (**Package Diagram**, **Design Class Diagrams** cho Java và Godot C#, **Design Sequence Diagram**, **Component Diagram**, và **Deployment Diagram**), kết hợp chặt chẽ **5 nguyên lý SOLID**, **9 nguyên lý GRASP**, **9 mẫu thiết kế GoF/Game Patterns**, cấu trúc dữ liệu **74 vật phẩm JSON** chống Swap-Laundering và thiết kế **UI/UX Zero-Stop**. Bản thiết kế chi tiết này là nền tảng trực tiếp để triển khai mã nguồn và hướng dẫn vận hành tại **Chương 4**.
