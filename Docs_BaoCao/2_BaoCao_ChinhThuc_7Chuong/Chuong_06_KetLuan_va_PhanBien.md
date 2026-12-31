# CHƯƠNG 6: KẾT LUẬN, ĐÓNG GÓP NHÓM, HẠN CHẾ & PHẢN BIỆN HỘI ĐỒNG OOP

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Đối chiếu đề cương học phần**: Mục *"Kết luận"*  
> **Tư tưởng chủ đạo**: Tổng kết khách quan bằng số liệu kiểm chứng thực tế trên nhánh `main` (`c5e2223`), phản biện học thuật sắc bén và nhìn nhận thẳng thắn mọi giới hạn kỹ thuật từ đợt kiểm toán kiến trúc tĩnh (**Static Audit `21/12/2026`**).

---

## 6.1. TỔNG KẾT KẾT QUẢ ĐẠT ĐƯỢC

Sau quá trình triển khai theo quy trình lặp **Unified Process (UP)** qua 5 cột mốc (`M1` – `M5`, từ `17/10/2026` đến `30/12/2026`), nhóm đã hoàn thành trọn vẹn cả hai giai đoạn từ nền tảng **Java Pure OOP** đến trò chơi 3D thực chiến **Survival Heroes 3D — Ruins of Avalon (`Godot 4.7.2 Mono` + `C# .NET 8`)**.

### Bảng đối chiếu Mục tiêu Đề cương học phần HUCE và Sản phẩm Thực tế

| Hạng mục theo Đề cương học phần | Mục tiêu đề ra đầu học kỳ | Kết quả thực tế đã nghiệm thu trên nhánh `main` (`c5e2223`) | Mức đạt |
|:---|:---|:---|:---:|
| **1. Phát biểu bài toán & Đặc tả yêu cầu** | Đặc tả rõ ngữ cảnh, phạm vi, yêu cầu chức năng & phi chức năng | Hoàn thiện đặc tả `FURPS+` định lượng, câu chuyện tiến hóa 4 đời sản phẩm và lộ trình 5 mốc `M1–M5` | **Đạt 100%** |
| **2. Phân tích hướng đối tượng (OOA)** | Use Case, SSD, Operation Contracts, Domain Model thuần không method | Đầy đủ Use Case Diagram, Fully Dressed Use Cases (`UC-01..UC-08`), `4` SSD, `5` Operation Contracts (`CO-01..CO-05`), Domain Model thuần & Aggregate Roots DDD | **Đạt 100%** |
| **3. Thiết kế hướng đối tượng (OOD)** | Áp dụng GRASP, GoF, DCD, Component & Deployment Diagrams | Triển khai trọn vẹn `9` nguyên lý GRASP, `12+` mẫu GoF/Game Patterns, trọn bộ biểu đồ UML 2.5 chuẩn hóa cho cả GĐ1 (Java) và GĐ2 (Godot C# + Photon + Talo) | **Đạt 100%** |
| **4. Cài đặt hướng đối tượng (OOP)** | Mã nguồn sạch, tách lớp, biên dịch không lỗi, chạy thực tế | **GĐ1 Java**: `56` tệp `.java` (`10,210` dòng: `Src_Game/` `49` tệp `7,103L`, `Android_Game/` `6` tệp `2,878L`, `Tests/` `1` tệp `229L`). **GĐ2 Godot**: `89` tệp mã nguồn (`32,836` dòng: `80` `.cs` `25,589L` + `9` `.gd` `7,247L`), `55` tệp plugin Talo (`5,757L`), `18` scene `.tscn`, `74` vật phẩm JSON, `30` ngọc Aether + `3` Lõi, bản đồ `720×720 m` (`22` địa danh, `106` công trình, `1,542` colliders, `160` bụi cỏ) | **Vượt mục tiêu** |
| **5. Kiểm thử & Thử nghiệm dữ liệu** | Thiết kế bộ dữ liệu thử nghiệm, chạy test và đo hiệu năng | `5` bộ dữ liệu thực tế (`DS-01..DS-05`); **Java Unit Tests `15/15 PASS` (`262 ms`)**; **`dotnet build` `0W/0E` (`2.49 s`)**; **Python `validate_semantic_map_720.py` PASS & `test_acceptance_720.py` `43/43 PASS`**; `18/18` kịch bản E2E; **Benchmark 4 POI Intel UHD**: `49.3 → 66.0 FPS` (`+33.9%`), P95 `-32.3%`, Max Spike `-51.9%`, Draw Calls `-27.5%` | **Đạt 100%** |
| **6. Giao diện, Hướng dẫn & Hồ sơ bảo vệ** | Báo cáo chuẩn học thuật, ảnh chụp thật, tài liệu hướng dẫn | Báo cáo 7 chương hoàn chỉnh, bộ ảnh chụp thực tế 12 màn hình HDSD, 5 ảnh kiểm chứng bản đồ/nội thất, 2 biểu đồ benchmark 2× DPI và kho tri thức 5 sách nền tảng | **Đạt 100%** |

---

## 6.2. ĐÓNG GÓP CHUYÊN MÔN VỀ OOP, UML & KIẾN TRÚC GAME

### 6.2.1. Chứng minh khả năng sống sót của Kiến trúc Hướng đối tượng qua hai hệ sinh thái
Điểm đóng góp học thuật rõ nét nhất của đồ án là minh chứng thực tế rằng **tư duy phân tích – thiết kế hướng đối tượng tốt không bị trói buộc vào một ngôn ngữ hay Game Engine cụ thể**:
- Các nguyên lý **GRASP** (*Information Expert, Creator, Controller, Low Coupling, High Cohesion, Polymorphism, Pure Fabrication, Indirection, Protected Variations*) và bộ mẫu thiết kế (*State, Strategy, Command, Observer, Template Method, Adapter, Facade, Flyweight, Composite, Builder, Repository, Object Pool*) được xây dựng từ Giai đoạn 1 trên **Java thuần** đã được chuyển giao mạch lạc sang Giai đoạn 2 trên **Godot 4.7.2 + C# `.NET 8`**:
  - `LivingEntity` / `IPlayerState` (Java) $\rightarrow$ `IHybridCombatTarget` / `HeroStateMachine` / `MatchmakingOverlay` FSM 4 trạng thái (C#).
  - `ISkillAction` / `CombatEngine` (Java) $\rightarrow$ `HybridInventory` (`74` vật phẩm JSON hướng dữ liệu, `14` nội tại) & `HybridMatchDirector` (C#).
  - `IEntityEventListener` / `HudObserver` (Java) $\rightarrow$ `ArenaEventBus`, `MatchTelemetryState`, `PlayerProfileState.ProfileChanged` (C# Events).
  - `IMatchRepository` / `JsonFileMatchRepository` (Java) $\rightarrow$ `ITaloBackendService` / `TaloService` (Adapter + Facade qua 2 cầu nối GDScript) & `CloudSaveCoordinator` (Dual-Write Local + Cloud).
  - `BaseUiScreenController` (Template Method) chuẩn hóa hành vi cho toàn bộ `6` màn hình Meta UI (`Login`, `Lobby`, `HeroSelect`, `AetherCircuit`, `ShopMarket`, `Inventory`).
  - Phân hoạch không gian thích ứng từng bài toán: `combat.SpatialGridAoI` cho tìm mục tiêu cục bộ ở Java, `GodotCullArea` (`6×6` Interest Groups) cho giảm tải băng thông Photon, và `Map720RuntimeOptimizer` (`10×10` ô `72×72 m`) cho Frustum Culling GPU.

### 6.2.2. Đối thoại học thuật: Craig Larman (2004) ↔ Kỹ nghệ Phần mềm Hiện đại (2026)

```mermaid
flowchart TD
    subgraph COMPARISON["DOI THOAI HOC THUAT: LARMAN 2004 vs KY NGHE 2026"]
        C1["1. Quy trinh: Heavyweight UP Docs <-> Automated Tests & Living Docs"]
        C2["2. Yeu cau: FURPS+ dinh tinh <-> Telemetry, FPS P95 & SLO/SLI dinh luong"]
        C3["3. Kien truc: Cay ke thua sau <-> Composition & Component Pattern"]
        C4["4. Mien nghiep vu: Anemic Model <-> DDD Rich Aggregates & Value Objects"]
        C5["5. He thong phan tan: Request-Response POS <-> Real-time Netcode & LERP"]
    end
```

1. **Tài liệu tĩnh UP $\leftrightarrow$ Tài liệu sống & Kiểm thử tự động**: Thay vì để biểu đồ UML tách rời mã nguồn dẫn tới lỗi thời (*Document Rot*), nhóm kết hợp sơ đồ UML chuẩn hóa với lưới kiểm thử tự động (`15/15` Java Unit Tests, `dotnet build 0W/0E`, Python `43/43`) để mọi thay đổi kiến trúc đều được kiểm chứng tức thì.
2. **FURPS+ định tính $\leftrightarrow$ Chỉ tiêu SLO/SLI định lượng**: Thay vì đánh giá cảm tính *"ứng dụng chạy mượt"*, nhóm lượng hóa thành ngưỡng `Avg FPS ≥ 45`, `P95 ≤ 22.2 ms`, `Draw Calls ≤ 400`, đo đạc lặp lại trên `480` khung hình/cấu hình tại `4` POI thực tế trên `Intel(R) UHD Graphics`.
3. **Kế thừa sâu $\leftrightarrow$ Composition over Inheritance**: Tránh phình to cây kế thừa bằng cách ghép các thành phần chuyên trách (`HeroStateMachine`, `InputBufferQueue`, `HybridInventory`, `BuildingPrefabController`, `CurrencyTopBarBinder`, `CloudSaveCoordinator`).
4. **Anemic Domain Model $\leftrightarrow$ Rich Aggregates & Value Objects (DDD)**: `Vector2D` bất biến, `LivingEntity` tự tính sát thương trừ giáp, `AetherCircuitState` chống gian lận chỉ số bằng cách chỉ đồng bộ ID/số lượng ngọc và tự tính tổng chỉ số cục bộ, còn `HybridLootContainer3D` tự bảo vệ bất biến chống rửa đồ bằng `VictimId`.
5. **Ứng dụng POS tuần tự $\leftrightarrow$ Trò chơi mạng thời gian thực**: Bổ sung lý thuyết *Glazer & Madhav* (`DedicatedGameServer`, `SnapshotInterpolator` LERP, `GodotPhotonService`, `GodotCullArea`) để mở rộng khung OOAD của Larman sang miền ứng dụng có độ trễ thấp và đa luồng.

---

## 6.3. CHÂN DUNG ĐÓNG GÓP CỦA 5 THÀNH VIÊN NHÓM 1

Toàn bộ `5` thành viên đều tham gia tích cực xuyên suốt từ phân tích, cài đặt đến kiểm thử và hoàn thiện hồ sơ bảo vệ (tỷ lệ hoàn thành trách nhiệm **`100%`**):

| STT | Họ và Tên | GitHub | Vai trò & Phân hệ phụ trách | Trụ cột học thuật | Dấu ấn kỹ nghệ nổi bật & Bài học rút ra |
|:---:|:---|:---|:---|:---|:---|
| **1** | **Trung Kiên** *(Trưởng nhóm)* | `KienEsto` | **Team Leader & Combat / UI / Meta Architect** — GĐ1: `Src_Game/Combat/` (`CombatEngine`, `ISkillAction`, `3` kỹ năng AOV, `Hitbox`, `SpatialGridAoI`), Click-to-Move; GĐ2 (`c10685e`): Toàn bộ hệ UI/UX, HUD, Meta State (`scripts/core/Meta/`), `scripts/ui/`, `TaloService`, `7` scene UI & `~90` tài nguyên đồ họa UI | Craig Larman & Robert Nystrom | **Dấu ấn**: Tách `ISkillAction` giảm `CombatEngine` từ `528` → `275` dòng; xây dựng hoàn chỉnh luồng 7 màn hình UI + Talo Cloud Fallback + HUD Cánh Rồng.<br/>**Bài học**: Tách biệt sạch tầng Meta State (`Godot3DArena.Core`) khỏi View giúp nâng cấp giao diện liên tục mà không ảnh hưởng lõi chiến đấu. |
| **2** | **Duy Nam** | `Tran1209` | **Lead Software Architect & Core / 3D / Mobile Engineer** — Clean Architecture, `Src_Game/Core/`, `Android_Game/` (`6` tệp Multi-Touch), GĐ2 `SurvivalHeroes_Godot/`: Pipeline bản đồ `Map720` (`MapBuilder720.gd` `4,392L`), hệ Hybrid MOBA×BR (`74` vật phẩm, `HybridMatchDirector`), tối ưu GPU Intel UHD (`Map720RuntimeOptimizer`) | Craig Larman & Vaughn Vernon (IDDD) | **Dấu ấn**: Thiết kế khung xương sống xuyên suốt 4 đời tiến hóa; dựng bản đồ `720×720 m` (`106` nhà tách bộ phận tự ẩn mái) và bộ 6 kỹ thuật tối ưu `[F8]` đạt `66.0 FPS` thực chiến trên Intel UHD.<br/>**Bài học**: Đo đạc thực nghiệm bằng số liệu (`P95`, `Draw Calls`, `Primitives`) luôn chính xác hơn cảm tính khi tối ưu đồ họa. |
| **3** | **Nguyễn Đức Huy** | `nguyenduchuy20070406-oss` | **Network & Distributed Systems Engineer** — GĐ1: `Src_Game/Server/` (`DedicatedGameServer`), `Src_Game/Network/` (`LanDiscovery`, `MiniMqttClient`, `CloudServerBridge`, `SnapshotInterpolator` LERP); GĐ2: Kiến trúc đồng bộ mạng `PhotonBridge` (`GodotPhotonService`, `GodotCullArea`) | Joshua Glazer & Sanjay Madhav | **Dấu ấn**: Tự cài đặt giao thức `MiniMqttClient` MQTT 3.1.1 vượt tường lửa NAT 4G không cần mở port; triển khai LERP giảm giật từ `16.6 px` xuống `≤ 0.5 px`.<br/>**Bài học**: Lập trình mạng phải luôn thiết kế sẵn cho mất gói, biến thiên độ trễ (*jitter*) và ranh giới thẩm quyền máy chủ. |
| **4** | **Đức Anh** | `Alonee-code` | **Client Graphics, Camera & UX Engineer** — GĐ1: `Src_Game/Render/` (`Camera2D` 2.5D Dimetric, `Arena3DSceneRenderer`, bộ Flyweight/Builder/Composite `LpcSpriteSheet`), `Src_Game/UI/`, chủ trì trích xuất `10` đợt sách *Vaughn Vernon IDDD*; GĐ2 (`4f84d90`): `24` mô hình quái/Boss 3D có xương + hoạt ảnh & `6` concept art | Robert Nystrom & GoF | **Dấu ấn**: Hoàn thiện chuỗi Flyweight + Composite + Fluent Builder cho nhân vật LPC và bộ tài nguyên 24 quái/Boss 3D có xương ở GĐ2.<br/>**Bài học**: Nguyên lý *Model-View Separation* cho phép thay toàn bộ tầng hiển thị từ 2D Sprite lên 3D Rig mà không sửa đổi luật trò chơi. |
| **5** | **Huy Hoàng** | `KienFake` | **Data Persistence, Mobs & QA/QC Engineer** — GĐ1: `Src_Game/Persistence/` (`IMatchRepository`, `JsonFileMatchRepository`, `MatchSummary`), bộ kiểm thử `Tests/GameUnitTestSuite.java` (`15/15 PASS`); GĐ2: Xây dựng kịch bản kiểm thử hồi quy, kiểm định bộ dữ liệu và đối soát báo cáo | Martin Fowler (PoEAA) & SOLID | **Dấu ấn**: Thiết kế lớp lưu trữ tách biệt theo Repository Pattern và duy trì lưới an toàn kiểm thử đơn vị Java `15/15 PASS` cùng ma trận kiểm thử E2E.<br/>**Bài học**: Kiểm thử tự động là chỗ dựa quyết định giúp cả nhóm mạnh dạn tái cấu trúc mã nguồn lớn mà không lo hồi quy tính năng cũ. |

---

## 6.4. ĐÁNH GIÁ TRUNG THỰC CÁC HẠN CHẾ HIỆN TẠI

Trên tinh thần khoa học trung thực, nhóm đối chiếu kết quả đợt **Static Architecture Audit ngày `21/12/2026`** với trạng thái hiện tại trên nhánh `main` (`c5e2223`) để chỉ rõ các hạn chế kỹ thuật chưa được xử lý triệt để:

### 6.4.1. Hạn chế ở Giai đoạn 1 (`Java Pure OOP`)
1. **Giao thức truyền tải TCP**: `DedicatedGameServer` dùng TCP Socket nên dễ chịu hiện tượng nghẽn đầu hàng (*Head-of-Line Blocking*) khi đường truyền WAN mất gói liên tục.
2. **Độ lệch thông điệp nhật ký tick**: Lịch vòng lặp máy chủ đã nâng lên chu kỳ `33 ms (~30.3 Hz)`, nhưng một vài chuỗi log cũ vẫn ghi `20 Hz` cần được đồng bộ hoàn toàn.

### 6.4.2. Hạn chế ở Giai đoạn 2 (`SurvivalHeroes_Godot` — C# `.NET 8` + `Photon` + `Talo`)
1. **`[P0]` Thẩm quyền chiến đấu trên mạng WAN & Song song hai ngăn xếp Arena**:
   - Trong ngăn xếp Photon (`HeroCharacter.cs`, `ArenaGameManager.cs`), tương tác rương và quái rừng đã áp dụng xác thực 2 pha bởi `MasterClient`, nhưng phán quyết sát thương kỹ năng vẫn mô phỏng cục bộ và `OnPhotonSerializeView` đang ghi đè trực tiếp `Health`/`Shield`/`Kills`, dễ gây lệch trạng thái (*desync*) khi ping WAN cao.
   - Đồng thời, trên `main` hiện tồn tại song song hai ngăn xếp đấu trường: ngăn xếp trải nghiệm chính `PlaytestMap720.tscn` (`HybridMatchDirector` + `11` AI Bot cục bộ) và ngăn xếp mạng Photon (`MainArena.tscn` / `ArenaGameManager.cs`). Việc hợp nhất `HybridMatchDirector` thành máy chủ phán quyết `MasterClient` qua Photon chưa hoàn tất.
2. **`[P0]` An toàn đa luồng & vi sai đồng bộ trong `PhotonBridge`**:
   - Phương thức `SendAcksOnly()` trong `GodotPhotonService.cs` được kích hoạt từ `System.Threading.Timer` (`100 ms`) song song với luồng `_PhysicsProcess` nên cần bổ sung cơ chế khóa (`lock`) bảo vệ `LoadBalancingClient`.
   - `GodotPhotonTransformViews.cs` cần chuẩn hóa phép trừ phần dư `_serializeAccumulator -= serializeInterval` và rà soát hệ số tốc độ ở `TransformView2D`; cần đồng bộ danh sách nhóm RPC với `GodotCullArea`.
3. **`[P0]` Vòng bo cố định tâm trên nhánh Photon (`SafeZoneController.cs`)**:
   - Dù nhánh Hybrid (`HybridSafeZone3D.cs`) đã ngẫu nhiên hóa tâm vòng bo tiếp theo trong bán kính `(CurrentRadius - NextRadius) * 0.82`, lớp `SafeZoneController.cs` của nhánh Photon vẫn neo tâm cố định tại `(0, 0, 0)` và cần kiểm tra kiểu an toàn hơn khi đọc `Room.CustomProperties`.
4. **`[P1]` Dung lượng tài sản `.glb`, kích thước lớp điều phối & Tìm đường AI Bot**:
   - Thư mục tài sản mô hình công trình còn lưu song song cả biến thể `classic/` và `dark_fantasy/`, khiến thư mục bộ nhớ đệm `.godot/` chiếm dung lượng lớn (`~458.5 MB`).
   - Hai lớp điều phối trung tâm còn lớn (`HybridMatchDirector.cs`: `1,591` dòng; `ArenaGameManager.cs`: `1,551` dòng) và phụ thuộc nhiều vào truy cập Singleton cục bộ, cần tiếp tục tách nhỏ thành các dịch vụ con theo nguyên lý SRP.
   - **11 AI Bot** (`HybridCombatant3D.cs` & `HeroAiBotController.cs`) hiện né vật cản bằng cảm biến cục bộ/raycast, chưa dùng lưới tìm đường **A\*** hoặc `NavigationRegion3D` từ `walkable_mask.png`, nên có thể bị vướng góc khi di chuyển quanh công trình hình chữ L.
5. **`[P2]` Âm thanh, Hoạt ảnh xương nhân vật & Kiểm thử WAN nhiều máy**:
   - Trò chơi hiện chưa tích hợp tài nguyên âm thanh (`0` tệp SFX/BGM).
   - Mô hình 3D `MaleRoverMage` chưa được gắn bộ hoạt ảnh xương hoàn chỉnh (*Skeletal Animation*: `Idle/Run/Attack/Dash/Die`), và 3 hệ phái còn lại (`Warrior`, `Assassin`, `Archer`) trong `HeroSelectState` đang đánh dấu `Has3DModel = false` (dùng chung đại diện/tạo hình tạm trong trận).
   - Chưa thực hiện phiên kiểm thử chịu tải thực tế với `2–4` máy tính vật lý độc lập qua Photon Cloud WAN (hiện mới xác minh bằng Local Loopback và mạng LAN GĐ1).

---

## 6.5. HƯỚNG PHÁT TRIỂN TIẾP THEO

Dựa trực tiếp trên danh sách kiểm toán ở Mục 6.4, nhóm xây dựng lộ trình phát triển khả thi thành hai chặng rõ ràng:

### 6.5.1. Lộ trình ngắn hạn (`1 – 3 tháng` — Phiên bản `v2.2`)
1. **Hợp nhất thẩm quyền chiến đấu `MasterClient` & khóa luồng `PhotonBridge` (`[P0]`)**:
   - Gắn khóa đồng bộ `lock` quanh `LoadBalancingClient` cho `SendAcksOnly()` và `_PhysicsProcess`.
   - Đưa toàn bộ tính toán sát thương, hồi chiêu, mở `DeathBox` và vòng bo ngẫu nhiên của `HybridMatchDirector` về chế độ `MasterClient`-authoritative để chơi nhiều người thực qua Photon Cloud WAN (`2–4` máy kiểm thử thực tế).
2. **Tách lớp điều phối & gắn tìm đường A\* cho AI Bot (`[P1]`)**:
   - Tách `HybridMatchDirector.cs` (`1,591L`) thành các lớp chuyên biệt: `HybridCombatResolver`, `HybridLootSpawner`, `HybridBotCoordinator`, `HybridWaveAndAirdropService`.
   - Sinh lưới điều hướng A\* độ phân giải thô trực tiếp từ `walkable_mask.png` giúp 11 AI Bot vượt qua tường chữ L và cổng thành trơn tru.
3. **Bổ sung âm thanh & hoàn thiện hoạt ảnh 3D (`[P2]`)**:
   - Tích hợp `AudioManager` (Singleton/Observer) phát SFX kỹ năng, va chạm, nhặt rương và nhạc nền Dark Avalon.
   - Gắn hệ thống xương và hoạt ảnh (`AnimationTree`) cho `MaleRoverMage` cùng 3 hệ phái `Warrior/Assassin/Archer`, đồng thời tích hợp bộ `24` mô hình quái/Boss 3D có xương từ nhánh đồ họa vào `Map720` kèm tái đo benchmark Intel UHD.

### 6.5.2. Lộ trình dài hạn (`6 – 12 tháng` — Phiên bản `v3.0`)
1. **Máy chủ chuyên dụng Headless & Anti-Cheat chuyên sâu**: Chuyển từ mô hình `MasterClient` sang Godot Dedicated Headless Server (hoặc C# authoritative server trên Linux) với kiểm định vận tốc, tầm đánh và xác thực giao dịch vật phẩm phía máy chủ.
2. **Tối ưu đóng gói tài sản & Đa nền tảng (PC + Android)**: Dọn dẹp các tệp `.glb` trùng lặp, nén texture chuẩn Basis Universal / VRAM Compression để cắt giảm >`60%` dung lượng cài đặt, và mở rộng bản dựng Godot Mobile (`GL Compatibility`) kế thừa trải nghiệm phím cảm ứng đa chạm từ Giai đoạn 1.
3. **Hệ thống Mùa giải, Xếp hạng & Talo LiveOps đầy đủ**: Kích hoạt toàn bộ tính năng bảng xếp hạng (*Leaderboards*), thống kê hành vi trận đấu (*Events/Telemetry*) và hệ thống sự kiện theo mùa thông qua `TaloService`.

---

## 6.6. BỘ 10 CÂU HỎI & PHƯƠNG ÁN TRẢ LỜI PHẢN BIỆN HỘI ĐỒNG OOP

| # | Câu hỏi phản biện dự kiến từ Hội đồng | Phương án trả lời trọng tâm, bám sát mã nguồn thực tế |
|:---:|:---|:---|
| **1** | *Domain Model trong pha OOA khác gì Design Class Diagram (DCD) trong pha OOD? Nhóm thể hiện sự khác biệt này thế nào?* | Theo Craig Larman, **Domain Model (Chương 2)** chỉ mô hình hóa các khái niệm miền nghiệp vụ ngoài đời thực và quan hệ giữa chúng, tuyệt đối **không chứa phương thức hay kiểu dữ liệu lập trình**. Sang **DCD (Chương 3)**, nhóm mới ánh xạ thành lớp phần mềm cụ thể có thuộc tính, chữ ký phương thức, interface (`ISkillAction`, `IHybridCombatTarget`, `ITaloBackendService`) và mẫu thiết kế GRASP/GoF. |
| **2** | *Tại sao nhóm không dùng câu lệnh `if (skillId == 1)` ngay trong `CombatEngine` cho nhanh mà phải tách `ISkillAction`?* | Nhồi rẽ nhánh `if/else` vào `CombatEngine` vi phạm **OCP (Open/Closed)** và **SRP (Single Responsibility)**. Khi tách giao diện `ISkillAction` (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) kết hợp đăng ký động `registerSkill()`, muốn thêm chiêu thứ 4 chỉ cần tạo lớp mới mà không sửa lõi `CombatEngine` — thực tế đã rút gọn `CombatEngine.java` từ `528` xuống còn `275` dòng. |
| **3** | *Phương thức `LivingEntity.takeDamage()` minh họa những nguyên lý OOP/GRASP nào?* | Hội tụ 3 kỹ thuật: **(1) Information Expert (GRASP)** vì `LivingEntity` tự nắm giữ `currentHp` và `defense` nên tự tính sát thương trừ giáp (`incoming - defense/2`); **(2) Template Method** khi HP về `0` sẽ gọi hook trừu tượng `onDeath()` cho `Player` chuyển sang `DeadState` và `Monster` xử lý rơi thưởng; **(3) Bảo vệ bất biến Aggregate (DDD)** kẹp cứng `currentHp >= 0`. |
| **4** | *Vì sao `Vector2D` phải khai báo `final` (bất biến) và tại sao `CombatEngine` dùng `CopyOnWriteArrayList`?* | `Vector2D` cài đặt mẫu **Value Object (Vaughn Vernon)**: mọi phép cộng/trừ/nhân trả về thực thể mới, loại bỏ hoàn toàn lỗi ghi đè ngoài ý muốn giữa luồng vật lý, luồng mạng và luồng vẽ. Còn `CopyOnWriteArrayList` giải quyết trực tiếp lỗi `ConcurrentModificationException` xảy ra khi người chơi bấm đánh liên tục trên luồng UI trong lúc `GameEngineLoop` đang duyệt danh sách VFX để vẽ và xóa. |
| **5** | *Nhóm áp dụng nguyên lý SOLID và mẫu thiết kế gì ở tầng UI và dịch vụ đám mây Talo Giai đoạn 2?* | Tầng UI áp dụng **Template Method** qua lớp trừu tượng `BaseUiScreenController` (gom sẵn Tween nút bấm, Toast, Settings, Logout, chống double-click chuyển scene cho 6 màn hình con) và **Open/Closed** ở `LobbyController` (`RegisterFeatureScene`). Tầng dịch vụ áp dụng **DIP (Dependency Inversion)** qua giao diện `ITaloBackendService` kết hợp **Adapter + Facade** trong `TaloService` để bọc plugin GDScript `addons/talo` v1.3.0 thành `async Task` C# có timeout `8–10 s` và tự rơi về Offline an toàn. |
| **6** | *Nhóm giải quyết bài toán phân hoạch không gian (Spatial Partitioning) thế nào ở cả hai giai đoạn?* | Nhóm chọn cấu trúc phù hợp từng tầng thay vì dùng một lớp duy nhất: ở Java GĐ1 dùng **`combat.SpatialGridAoI`** (`cellSize=128`) để truy vấn thực thể lân cận gần $O(1)$; ở tầng mạng Photon GĐ2 dùng **`GodotCullArea`** (`6×6` ô trên `720 m`) ánh xạ thành Interest Groups chỉ nhận gói tin từ 5 ô lân cận hình chữ thập; ở tầng đồ họa GĐ2 dùng **`Map720RuntimeOptimizer`** chia lưới **`10×10` (`72×72 m`)** tạo `CustomAabb` cho Frustum Culling GPU. |
| **7** | *Làm sao ngăn người chơi lợi dụng hòm xác (`DeathBox`) để "rửa" đồ cá nhân thành Vàng, và ngăn 2 người nhặt cùng 1 rương qua mạng?* | Với chống rửa đồ (*Anti-Swap-Laundering*), mỗi `HybridItemInstance` mang dấu vết nguồn gốc `VictimId` và `VictimTeamId`: đồ tự mua/nhặt cá nhân luôn có `VictimId = -1`, nên khi bỏ vào hòm xác địch sẽ bị `HybridLootContainer3D.CanSalvageItem()` chặn rã tuyệt đối. Với tranh chấp rương qua mạng Photon, nhóm dùng xác thực **2 pha bởi `MasterClient`** (`EventRequestInteractable` → `EventGrantInteractable`) kèm tập khử trùng lặp `_rewardsGrantedIds`. |
| **8** | *Tại sao trong `SurvivalHeroes_Godot` có đồng thời `PlaytestMap720.tscn` (`HybridMatchDirector`) và `MainArena.tscn` (`ArenaGameManager` + Photon)?* | Đây là chiến lược tách nhánh rủi ro kỹ thuật có chủ đích trong học kỳ: `MainArena.tscn` bảo toàn nền tảng đồng bộ mạng Photon (`GodotPhotonService`, `GodotCullArea`, `SafeZoneController`), còn `PlaytestMap720.tscn` đóng vai trò luồng trải nghiệm chính kết nối trọn vẹn `Login → Lobby → Map720` cùng toàn bộ cơ chế Hybrid MOBA×BR (`74` vật phẩm, `12` đấu sĩ, `DarkAvalonAtmosphere`, `[F8]`). Ở phiên bản `v2.2`, cả hai sẽ hợp nhất qua giao diện cầu nối `MasterClient`. |
| **9** | *Cơ chế nào giúp nút `[F8]` tăng `+33.9%` FPS và giảm `-51.9%` độ trễ đỉnh ngay trên `Intel(R) UHD Graphics`?* | Chế độ `UltraLowPotato [F8]` kết hợp đồng bộ **6 kỹ thuật**: (1) rút `CameraFar` `115 m → 74 m` + sương mù `46–74 m` trên lưới `10×10`; (2) tắt `DirectionalLight.ShadowEnabled` thay bằng Quad `PotatoBlobShadow` unshaded (cắt `-27.5%` Draw Calls, `-22.7%` Primitives); (3) hạ `Scaling3DScale = 0.78` giảm `~39.2%` pixel tô bóng 3D nhưng giữ HUD 2D nét `100%`; (4) Vignette che rìa; (5) nâng `AmbientLightEnergy` + `low_spec_fast_pbr`; (6) giảm nhịp vật lý/AI ngoài `65 m` còn `1/4` tick, đẩy thực chiến 4 POI từ **`49.3 → 66.0 FPS`** và cắt Max Spike từ **`78.00 → 37.52 ms`**. |
| **10** | *Nếu có thêm 1 tháng phát triển sau bảo vệ, nhóm sẽ ưu tiên xử lý việc gì trước tiên?* | Nhóm sẽ xử lý thẳng nhóm lỗi **`[P0]` từ Static Audit `21/12/2026`**: khóa an toàn luồng `lock` cho `SendAcksOnly()` trong `GodotPhotonService.cs`, gom toàn bộ phán quyết sát thương/hạ gục về `MasterClient` để thử nghiệm `2–4` máy qua Photon Cloud WAN, sau đó tách nhỏ `HybridMatchDirector.cs` và bổ sung lưới tìm đường A\* + âm thanh SFX. |

---

*Tài liệu tham khảo cho chương này:*
- *[1] Craig Larman — Applying UML and Patterns, 3rd Edition (2004).*
- *[2] Martin Fowler — Refactoring: Improving the Design of Existing Code, 2nd Edition (2018).*
- *[3] Vaughn Vernon — Implementing Domain-Driven Design (2013).*
- *[4] Báo cáo kiểm toán kiến trúc nội bộ Nhóm 1 (`Static Architecture Audit`, 21/12/2026).*
