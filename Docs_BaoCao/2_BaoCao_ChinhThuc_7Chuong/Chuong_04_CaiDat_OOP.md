# PHẦN IV: CÀI ĐẶT HƯỚNG ĐỐI TƯỢNG (OOP IMPLEMENTATION, ANDROID & GODOT 4 C# NETCODE)

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện (Nhóm 1)**:  
> 1. **Trung Kiên** (Trưởng nhóm / Team Leader) — *Phụ trách Combat Engine, Kỹ năng AOV & Điều khiển Click-to-Move*  
> 2. **Duy Nam** (Kiến trúc sư trưởng / Lead Architect) — *Phụ trách Core Domain, Android Port & mở rộng 3D `SurvivalHeroes_Godot`*  
> 3. **Nguyễn Đức Huy** (Kỹ sư Mạng / Network Engineer) — *Phụ trách Dedicated Server, Hybrid LAN/MQTT 4G Relay & Photon*  
> 4. **Đức Anh** (Kỹ sư Đồ họa / 2.5D Graphics Engineer) — *Phụ trách Đồ họa 2.5D Dimetric, LPC Sprite, Z-Sorting & Camera2D*  
> 5. **Huy Hoàng** (Kỹ sư Quái vật & QA / Mobs & QA Engineer) — *Phụ trách Lưu trữ JSON, Quái vật & Bộ 15/15 Unit Tests*  
> **Môi trường cài đặt thực tế**:  
> - **Giai đoạn 1**: Pure Java SE (`javac`/`java`, đã kiểm chứng chạy trên `JDK 26.0.2.1`) + Android Multi-Touch (`Android_Game/`), không dùng Game Engine ngoài.  
> - **Giai đoạn 2**: `Godot 4.7.2-stable Mono`, `C# .NET 8`, `Jolt Physics 3D`, `GL Compatibility` (OpenGL 3.3), `Photon3Unity3D.dll v4.1.4.5`.

---

## 4.1. TỔNG QUAN KIẾN TRÚC MÃ NGUỒN VÀ THỐNG KÊ THỰC TẾ

### 4.1.1. Giai đoạn 1 — Cấu trúc 7 Package Java thuần + Android (`56` file `.java`, `10,210` dòng)

Toàn bộ mã nguồn Java được tổ chức tại [`Src_Game/`](../../Src_Game/), [`Android_Game/`](../../Android_Game/) và [`Tests/`](../../Tests/):

| Phân hệ / Thư mục | Số file `.java` | Số dòng | Các lớp tiêu biểu | Thành viên chính |
|:---|---:|---:|:---|:---|
| **`Src_Game/` (Root)** | 1 | 106 | `Main.java` (điểm vào PC / Server / Test) | Duy Nam |
| **`Src_Game/Core/`** | 7 | 855 | `Vector2D`, `LivingEntity`, `Player`, `Monster`, `IPlayerState`, `GameWorld`, `GameEngineLoop` | Duy Nam |
| **`Src_Game/Combat/`** | 10 | 771 | `CombatEngine`, `CombatEffects`, `ISkillAction`, `DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`, `IDamageStrategy`, `PhysicalDamageStrategy`, `Hitbox`, `SpatialGridAoI` | Trung Kiên |
| **`Src_Game/Network/`** | 9 | 1,395 | `NetworkGameClient`, `LanDiscovery`, `MiniMqttClient`, `CloudServerBridge`, `SnapshotInterpolator`, `GamePacket`, `PacketType`, `PlayerInputPayload`, `WorldSnapshotPayload` | Nguyễn Đức Huy |
| **`Src_Game/Server/`** | 1 | 351 | `DedicatedGameServer` (Headless Authoritative Server) | Nguyễn Đức Huy |
| **`Src_Game/Render/`** | 12 | 1,488 | `Camera2D`, `Arena3DSceneRenderer`, `LpcCanvasRenderer`, `LpcSpriteSheet`, `CompositeCharacterVisual`, `LpcCharacterBuilder`, `CharacterRenderer`, `SpriteLayer`, `Direction`, `FrameBounds`, `LayerType`, `LpcAnimationType` | Đức Anh |
| **`Src_Game/UI/`** | 6 | 2,041 | `GameWindow`, `LobbyPanel`, `GameCanvas`, `DesktopHudRenderer`, `HudObserver`, `IEntityEventListener` | Đức Anh |
| **`Src_Game/Persistence/`** | 3 | 96 | `IMatchRepository`, `JsonFileMatchRepository`, `MatchSummary` | Huy Hoàng |
| **`Android_Game/`** | 6 | 2,878 | `MainActivity`, `AndroidLobbyView`, `AndroidGameView`, `AndroidGameRenderer`, `VirtualJoystick`, `TouchButton` | Duy Nam |
| **`Tests/`** | 1 | 229 | `GameUnitTestSuite` (11 phương thức test / **15 assertions PASS**) | Huy Hoàng |
| **Tổng cộng GĐ1** | **56** | **10,210** | *(Kiến trúc Pure OOP + Zero external game engine)* | **Cả nhóm 1** |

### 4.1.2. Nguyên tắc "Pure OOP" (Giai đoạn 1) và "Multi-Engine Portability" (Giai đoạn 2)
* **Giai đoạn 1**: Nhóm tự cài đặt toàn bộ Game Loop, va chạm AABB, phân vùng lưới `SpatialGridAoI`, phép chiếu 2.5D Dimetric + Z-Sorting, bộ đệm nội suy LERP, UDP LAN Discovery và MQTT Cloud Client hoàn toàn bằng thư viện chuẩn Java (`java.net.*`, `java.io.*`, `java.util.concurrent.*`).
* **Giai đoạn 2**: Chuyển thể nguyên lý thiết kế sang **Godot 4.7.2 + C# `.NET 8`** (`SurvivalHeroes_Godot/` — **15,357 dòng** code cốt lõi `core` + `gameplay` + `PhotonBridge`), minh chứng Clean Architecture không bị trói buộc vào một ngôn ngữ hay framework duy nhất.

---

## 4.2. CÀI ĐẶT MODULE `Core` (`Src_Game/Core/`)

*(Phụ trách: **Duy Nam**)*

### 4.2.1. `Vector2D` — Đối tượng Giá trị Bất biến (Value Object)
Theo DDD (Vaughn Vernon), tọa độ không gian là một **Value Object** — bất biến (`final` field, không setter) nhằm triệt tiêu race condition khi nhiều luồng truy cập:

```java
// File: Src_Game/Core/Vector2D.java
public final class Vector2D {
    private final double x;
    private final double y;

    public Vector2D(double x, double y) {
        this.x = x;
        this.y = y;
    }

    public Vector2D add(Vector2D other) {
        return new Vector2D(this.x + other.x, this.y + other.y);
    }

    public Vector2D multiply(double scalar) {
        return new Vector2D(this.x * scalar, this.y * scalar);
    }
}
```

### 4.2.2. `LivingEntity` & `Player` — Kế thừa, Information Expert & State Pattern
Lớp trừu tượng [`LivingEntity`](../../Src_Game/Core/LivingEntity.java) tự đóng gói quy tắc trừ máu & bảo vệ bất biến `HP >= 0`, sau đó gọi hook trừu tượng `onDeath()` (**Template Method Pattern**). Lớp [`Player`](../../Src_Game/Core/Player.java) kế thừa `LivingEntity` và quản lý trạng thái qua [`IPlayerState`](../../Src_Game/Core/IPlayerState.java):
* `IdleState`: Đứng yên, cho phép di chuyển & tấn công.
* `MovingState`: Đang di chuyển theo vector hướng.
* `AttackingState`: Tạm khóa di chuyển để tạo "trọng lượng" ra đòn.
* `DeadState`: Khóa toàn bộ di chuyển và tấn công khi `HP == 0`.

### 4.2.3. `GameEngineLoop` — Vòng lặp Fixed Timestep (Robert Nystrom)
[`GameEngineLoop.java`](../../Src_Game/Core/GameEngineLoop.java) tách bước cập nhật vật lý cố định (`1/60s`, có kẹp `Math.min(elapsedTime, 0.25)` chống *spiral of death*) khỏi pha render kèm hệ số nội suy `alpha`.

---

## 4.3. CÀI ĐẶT MODULE `Combat` (`Src_Game/Combat/`)

*(Phụ trách: **Trung Kiên**)*

### 4.3.1. `ISkillAction` — Strategy / Command Pattern cho 3 Kỹ năng AOV (OCP)
Trước khi tái cấu trúc, `CombatEngine.java` dài `528` dòng chứa nhiều nhánh `if-else`. Nhóm đã tách thành giao diện [`ISkillAction.java`](../../Src_Game/Combat/ISkillAction.java) và **3 lớp kỹ năng độc lập** được đăng ký vào `Map<Integer, ISkillAction> skillRegistry`:
1. [`DashStrikeSkill.java`](../../Src_Game/Combat/DashStrikeSkill.java) (`82` dòng) — Chiêu 1: Xung Kích (`SKILL1_MAX_RANGE = 165`, `CORRIDOR_WIDTH = 64`).
2. [`FireWhirlwindSkill.java`](../../Src_Game/Combat/FireWhirlwindSkill.java) (`65` dòng) — Chiêu 2: Vòng Xoáy Lửa (`SKILL2_MAX_RANGE = 210`, `AOE_RADIUS = 120`).
3. [`MeteorUltimateSkill.java`](../../Src_Game/Combat/MeteorUltimateSkill.java) (`78` dòng) — Chiêu 3: Thiên Phạt Ultimate (`SKILL3_MAX_RANGE = 280`, `AOE_RADIUS = 165`).

Kết hợp tách 4 lớp hiệu ứng sang [`CombatEffects.java`](../../Src_Game/Combat/CombatEffects.java) (`117` dòng) và chuyển danh sách hiệu ứng sang **`CopyOnWriteArrayList`** để triệt tiêu hoàn toàn lỗi `ConcurrentModificationException` khi spam chiêu đa luồng — giúp [`CombatEngine.java`](../../Src_Game/Combat/CombatEngine.java) rút gọn sạch còn **`275` dòng**.

### 4.3.2. `Hitbox`, `PhysicalDamageStrategy` & `SpatialGridAoI`
* [`Hitbox.java`](../../Src_Game/Combat/Hitbox.java) tự kiểm tra giao cắt AABB (`intersects(Hitbox other)`).
* [`PhysicalDamageStrategy.java`](../../Src_Game/Combat/PhysicalDamageStrategy.java) cài đặt [`IDamageStrategy`](../../Src_Game/Combat/IDamageStrategy.java), dễ mở rộng sát thương phép/chuẩn mà không đụng `LivingEntity`.
* [`SpatialGridAoI.java`](../../Src_Game/Combat/SpatialGridAoI.java) chia bản đồ thành các ô `128×128 px`, chỉ quét 9 ô lân cận thay vì duyệt cặp đôi toàn bản đồ ($O(N^2) \rightarrow O(N)$ cục bộ).

---

## 4.4. CÀI ĐẶT MODULE `Server`, `Network` & `Android_Game`

*(Phụ trách: **Nguyễn Đức Huy** & **Duy Nam**)*

### 4.4.1. `DedicatedGameServer` — Headless Authoritative Server
[`DedicatedGameServer.java`](../../Src_Game/Server/DedicatedGameServer.java) (`351` dòng) vận hành hoàn toàn không GUI, tắt thuật toán Nagle (`setTcpNoDelay(true)`) và bật cờ `IPTOS_LOWDELAY` (`0x10`) giảm độ trễ Wi-Fi.
> **Ghi chú kỹ thuật trung thực (đối soát trực tiếp mã nguồn dòng 62):** Dù tên hàm và dòng log ban đầu ghi `20 Hz (50ms)`, lịch chạy thực tế hiện tại là `scheduleAtFixedRate(this::tickServer20Hz, 33, 33, TimeUnit.MILLISECONDS)` — tức **`~30.3 Hz` (`33 ms/tick`)** nhằm tăng độ mượt khi đánh nhau nhanh. Client chỉ gửi ý định thô (`PlayerInputPayload`), còn Server giữ toàn quyền phán quyết va chạm, sinh quái và phát `WorldSnapshotPayload`.

### 4.4.2. `SnapshotInterpolator` (LERP) & Mạng Hybrid LAN + 4G Cloud MQTT Relay
* [`SnapshotInterpolator.java`](../../Src_Game/Network/SnapshotInterpolator.java) (`96` dòng) giữ hàng đợi lịch sử trạng thái và nội suy tuyến tính với độ trễ đệm `100 ms`:
  $$P_{render}(t) = P_{old} + (P_{new} - P_{old}) \times \alpha, \quad \alpha = \text{clamp}\left(\frac{t_{render} - t_{old}}{t_{new} - t_{old}}, 0, 1\right)$$
* [`LanDiscovery.java`](../../Src_Game/Network/LanDiscovery.java) (`370` dòng) dò phòng tự động qua UDP Broadcast trong cùng mạng Wi-Fi; nếu khác mạng hoặc dùng 4G, [`MiniMqttClient.java`](../../Src_Game/Network/MiniMqttClient.java) (`254` dòng) + [`CloudServerBridge.java`](../../Src_Game/Network/CloudServerBridge.java) (`168` dòng) tự chuyển tiếp qua MQTT Cloud Broker (không cần mở port Router).

### 4.4.3. `Android_Game/` — Zero-Allocation Render & Multi-Touch (`2,878` dòng)
* [`AndroidGameRenderer.java`](../../Android_Game/src/com/huce/oop/game/AndroidGameRenderer.java) tái sử dụng toàn bộ `Paint`/`RectF`/`Path` được cấp phát trước để tránh GC Pause khi vẽ `60 FPS` trên điện thoại.
* [`AndroidGameView.java`](../../Android_Game/src/com/huce/oop/game/AndroidGameView.java) chỉ bật cờ tín hiệu (`pendingSkillCast`) trên UI Thread và để `GameLoopThread` thực thi logic chiến đấu an toàn.
* [`VirtualJoystick.java`](../../Android_Game/src/com/huce/oop/game/VirtualJoystick.java) và [`TouchButton.java`](../../Android_Game/src/com/huce/oop/game/TouchButton.java) hỗ trợ kéo thả định hướng chiêu `360°` & nút hủy chiêu.

---

## 4.5. CÀI ĐẶT MODULE `Render`, `UI` & `Persistence`

*(Phụ trách: **Đức Anh** & **Huy Hoàng**)*

* **Hệ thống 2.5D Dimetric & LPC Character** (`Src_Game/Render/`):
  * [`Camera2D.java`](../../Src_Game/Render/Camera2D.java) (`171` dòng): chiếu Dimetric MOBA (`currentPitchTilt ≈ 0.68`, góc nhìn `55°`), nội suy mượt 3 chế độ khi bấm `[V]` và khóa tâm theo nhân vật chính (`getLocalPlayerWorldPos()`).
  * [`Arena3DSceneRenderer.java`](../../Src_Game/Render/Arena3DSceneRenderer.java) (`377` dòng): vẽ địa hình, sông, cầu đá, trụ thánh tích & cây cổ thụ 2.5D kết hợp **Z-Sorting**.
  * **Flyweight + Builder + Composite**: [`LpcSpriteSheet.java`](../../Src_Game/Render/LpcSpriteSheet.java) chia sẻ cắt frame `64×64`, [`LpcCharacterBuilder.java`](../../Src_Game/Render/LpcCharacterBuilder.java) lắp ráp Fluent API (ném `IllegalStateException` nếu thiếu `BODY`), [`CompositeCharacterVisual.java`](../../Src_Game/Render/CompositeCharacterVisual.java) tự sắp xếp Z-Index (`BODY → HAIR → WEAPON`).
* **Observer & Tách HUD**: [`HudObserver.java`](../../Src_Game/UI/HudObserver.java) hiện thực [`IEntityEventListener`](../../Src_Game/UI/IEntityEventListener.java); [`DesktopHudRenderer.java`](../../Src_Game/UI/DesktopHudRenderer.java) (`262` dòng) được tách khỏi `GameCanvas.java` để tuân thủ SRP.
* **Data Mapper / Repository**: [`JsonFileMatchRepository.java`](../../Src_Game/Persistence/JsonFileMatchRepository.java) hiện thực [`IMatchRepository`](../../Src_Game/Persistence/IMatchRepository.java), tuần tự hóa [`MatchSummary`](../../Src_Game/Persistence/MatchSummary.java) xuống tệp JSON độc lập thư viện ngoài.

---

## 4.6. CÀI ĐẶT GIAI ĐOẠN 2: `SurvivalHeroes_Godot` (Godot 4.7.2 + C# `.NET 8` + Jolt + Photon)

Mở rộng toàn diện đặt tại [`SurvivalHeroes_Godot/`](../../SurvivalHeroes_Godot/) (tổng cộng **`15,357` dòng** code lõi `core` + `gameplay` + `PhotonBridge`, ngoài `PhotonRealtime` SDK và công cụ build map):

| Phân hệ C# / GDScript | File tiêu biểu | Điểm kỹ thuật nổi bật |
|:---|:---|:---|
| **`scripts/core/`** (`614` dòng) | `SpatialHashGrid2D.cs`, `GodotNodePool.cs`, `HeroStateMachine.cs`, `InputBufferQueue.cs`, `ArenaEventBus.cs`, `PlanarConstraintXZ.cs`, `IDamageable`/`IExplodable`/`ISwitchable` | **Zero `System.Linq`** trên toàn bộ code game; `SpatialHashGrid2D` dùng flat array + stamp-dedup + Liang-Barsky/DDA; `GodotNodePool` tắt `_Process` cho `131` node rảnh |
| **`scripts/gameplay/`** (`12,910` dòng) | `ArenaGameManager.cs` (`2,695L`), `HeroCharacter.cs` (`1,515L`), `WeaponSkillSystem.cs`, `CombatProjectilesAndVfx.cs`, `HeroAiBotController.cs`, `HeroLocalInputController.cs`, `Map720HudAndLobbyController.cs` (`1,623L`) | Đủ vòng lặp `Lobby → AirshipDrop → ActiveCombat → MatchEnded`; 11 AI Bot có timer lệch pha chống spike; 6 slot giáp/hiếm; đổi 2 vũ khí; Boss Hắc Long |
| **Tối ưu `Intel(R) UHD`** | `World/Map720RuntimeOptimizer.cs` (`848L`) + `shaders/terrain/terrain_720.gdshader` (`615L`) | Phân mảnh **`10×10` (`72×72m`)** cho đá/cây/prop/tường tại runtime (không sửa `Map720.tscn` trên đĩa), `CameraFar = 115m`, `ShadowMaxDistance = 38m`, cờ `low_spec_fast_pbr` |
| **Tương tác `Map720`** | `Items/Map720InteractablesManager.cs` (`753L`) + `Map720Interactable3D.cs` | Nối sống `158` rương thường, `4` rương vàng (đóng → mở), `29` cụm thùng gỗ/rượu, `21` rào chắn; xác nhận **2 pha `MasterClient`** (`Event 12/13`) chống dupe đồ |
| **Tầm nhìn & Công trình** | `World/FogOfWarSystem.cs`, `World/BuildingPrefabController.gd`, `Hero/MaleRoverVisual.gd` | Ray-AABB qua lưới tường `SpatialHashGrid2D` + `160` bụi cỏ + `ScoutWard3D`; ẩn đồng thời `Roof` & `Roof_Upper` (không ẩn nhầm sân chữ L); chuẩn hóa `MaleRoverMage` `2.15m` + `ALPHA_HASH` |
| **`scripts/network/PhotonBridge/`** (`1,833` dòng) | `GodotPhotonService.cs`, `GodotPhotonView.cs` (`StaticTypeRpcCache`), `GodotPhotonTransformViews.cs`, `GodotPunUtilities.cs` (`GodotCullArea 6×6`) | Hỗ trợ song song **Local Loopback Room** (chạy offline ngay không cần AppId) & **Photon Cloud thật**; cache `[PunRPC]` reflection 1 lần mỗi `Type`; mã sự kiện `10..18` |
| **Pipeline Map 2D → 3D** | `tools/map_pipeline/extract_semantic_map_720.py` + `scripts/map_builder/MapBuilder720.gd` | Tự bóc ảnh 2D thành `heightmap`, `road`, `region`, `walkable`, `ground_layout_mask` + 3 JSON; dựng `Map720.tscn` (`106` nhà tách bộ phận, `9` mẫu cây `.glb`, `1,926` cây, `12,453` đá) |

---

## 4.7. PHÒNG MỔ KỸ THUẬT: 5 CA "VỠ TRẬN → GIẢI CỨU" BẰNG TƯ DUY OOP

Điểm khác biệt giữa "chép mẫu từ sách" và "làm game thực chiến" nằm ở những lần hệ thống **vỡ trận ngoài dự kiến** và cách nhóm dùng đúng nguyên lý OOP để giải cứu:

### Ca 1 — Spam đánh thường trên Android làm văng game & `CombatEngine` phình `528` dòng
* **Nỗi đau thực tế**: Bấm liên hoàn nút đánh thường trên điện thoại lập tức văng `ConcurrentModificationException`; thêm Chiêu 1/2/3 khiến `CombatEngine.java` phình lên `528` dòng toàn `if (skillId == ...)`.
* **Giải cứu bằng OOP**: Tách [`ISkillAction.java`](../../Src_Game/Combat/ISkillAction.java) (**Strategy/Command**) + 3 lớp kỹ năng riêng, chuyển danh sách hiệu ứng sang `CopyOnWriteArrayList` và để UI Thread chỉ bật cờ cho `GameLoopThread` xử lý. `CombatEngine.java` gọn còn **`275` dòng**, 0% crash.

### Ca 2 — Màn hình `2400×1080` làm lệch vòng ngắm chiêu & 4G chặn kết nối LAN
* **Nỗi đau thực tế**: Khi màn hình rộng hơn map (`halfW = 1200 > worldW - halfW`), công thức kẹp biên cũ khóa chết `Camera2D` ở giữa màn hình; mang ra quán cafe dùng 4G thì tường lửa NAT chặn TCP LAN.
* **Giải cứu bằng OOP**: Chuyển `Camera2D` sang **MOBA Center-Follow** + `getLocalPlayerWorldPos()`; tách lớp truyền tải mạng để thêm [`MiniMqttClient.java`](../../Src_Game/Network/MiniMqttClient.java) & [`CloudServerBridge.java`](../../Src_Game/Network/CloudServerBridge.java) tự động fallback sang 4G Relay sau `1.4s` mà **không sửa một dòng code nào trong `Core` hay `Combat`**.

### Ca 3 — Bẫy ẩn mái `.glb` ("Bước vào nhà `.glb`, bước ra hiện hộp mái nâu khổng lồ!")
* **Nỗi đau thực tế**: Khi gắn model nhà `.glb` thật (`square_building`) lên `Map720`, Godot không lưu nhóm `"building_roof"` trên node con nằm sâu trong nested `PackedScene`. Kết quả khi nhân vật bước vào nhà thì **mái ngói thật không ẩn**, còn lúc bước ra thì **hộp mái placeholder màu nâu lại tự bật ngược lên che kín nhà**!
* **Giải cứu bằng OOP**: Thiết kế bộ điều khiển thống nhất [`BuildingPrefabController.gd`](../../SurvivalHeroes_Godot/scripts/gameplay/World/BuildingPrefabController.gd) cho toàn bộ **21 prefab wrapper `.tscn`**: gỡ sạch group cũ khỏi placeholder, tự quét đệ quy `Roof` + `Roof_Upper` + bản lề cửa `DoorPivot*` + cổng trượt `GatePivot*`, và dùng **`InteriorTrigger` nhiều hộp con** để nhà chữ L không bị ẩn nhầm mái khi đứng ở góc sân khuyết bên ngoài (`0/24` lỗi sân chữ L, `106/106` công trình hoạt động chuẩn).

<p align="center">
  <img src="../images/Hinh_08_Before_Loi_AnMai_HopNau.jpg" alt="Before - Lỗi hộp mái placeholder nâu hiện ngược đè lên nhà .glb" width="46%"/>
  &nbsp;&nbsp;
  <img src="../images/Hinh_09_After_AnMai_GLB_NoiThat.png" alt="After - Mái nhà tách bộ phận ẩn sạch lộ sàn gỗ, thảm, rương sắt và MaleRoverMage" width="46%"/>
</p>
<p align="center"><i>Trái (Before): Lỗi thực tế hộp mái placeholder nâu hiện ngược đè lên nhà .glb. Phải (After): Sau khi chuẩn hóa 21 wrapper + BuildingPrefabController.gd, mái ẩn sạch lộ nội thất & rương đồ.</i></p>

### Ca 4 — "Bật nét căng thì tụt `31 FPS` trên Intel UHD" (Bài toán đánh đổi Đồ họa ↔ Hiệu năng)
* **Nỗi đau thực tế**: Khi nâng `1920×1080 + MSAA 4x + Shadow 2048 + AF 16x`, ảnh chụp rất nét nhưng vào trận thật trên card onboard `Intel(R) UHD Graphics` chỉ còn **`31.0 FPS`** (`p95 = 53.95 ms`).
* **Giải cứu bằng OOP**: Thay vì hạ thấp chất lượng vĩnh viễn hay phá file `Map720.tscn`, nhóm tách [`Map720RuntimeOptimizer.cs`](../../SurvivalHeroes_Godot/scripts/gameplay/World/Map720RuntimeOptimizer.cs) chạy độc lập lúc runtime: chia `10×10` ô `72×72m`, bật `low_spec_fast_pbr`, giới hạn `ShadowMaxDistance = 38m` & `CameraFar = 115m`, tắt `_Process` trên `131` node rảnh của `GodotNodePool` → FPS tăng từ **`31.0` → `79.7 FPS`** (xem biểu đồ chi tiết ở Chương 5).

### Ca 5 — Làm việc nhóm song song ngày `28/12/2026`: 3 Nhánh độc lập & Bài toán Tích hợp bằng Adapter
Một minh chứng sống động nhất cho sức mạnh của **tách module & Git đa nhánh** là ngày `28/12/2026`, ba thành viên cùng tạo ra 3 khối đột phá lớn hoàn toàn song song mà **chỉ đụng nhau ở đúng 3 file**:
1. **Nhánh `Local` (Duy Nam)**: Hoàn thiện chiến đấu Battle Royale `BattleRoyaleMap720.tscn` + tối ưu `Intel UHD 79.7 FPS` + `10/10` suite PASS.
2. **Nhánh `origin/Kien` (`c10685e`, Trung Kiên — `381` file, `+26,636` dòng)**: Xây dựng trọn bộ **UI/UX + HUD + Meta Game + Talo Cloud** gồm 7 scene (`Login`, `Lobby` tự ẩn slot squad ở chế độ Solo, `HeroSelect` + `HeroStagePreview` + `HeroRadarChartView`, `Inventory`, `ShopMarket`, `AetherCircuit`), hệ thống `ArenaHud.cs` (`993L`), `InGameInventoryOverlay.cs` (`940L`), `~90` art UI, `scripts/core/Meta/` (`10` file) và tích hợp backend `addons/talo/` + `TaloService.cs`.
3. **Nhánh `origin/Anh` (`4f84d90`, Đức Anh — `+4,341` dòng)**: Xây dựng **24 model quái & Boss 3D có xương + hoạt ảnh mượt**, đấu trường Boss, VFX chiến đấu (`scripts/gameplay/Monsters/`: `MonsterVisualBuilder.gd`, `MonsterEntity3D.gd`, `MonsterCampManager.gd`, `MonsterZoneCatalog.gd`) cùng **6 bức concept art quái/Boss theo 6 vùng**.

> **Bài học kiến trúc khi ghép 3 nhánh (`Local` + `Kien` + `Anh`)**: Xung đột thực sự không nằm ở Git (chỉ trùng `project.godot`, `Map720PlaytestController.gd` và `Nguoi3_GiaoDuong_TangKim.tscn`), mà nằm ở **2 tầng View song song** (HUD `Godot3DArena.UI` của Kiên vs HUD `SurvivalHeroes.Gameplay.UI` của Nam; rig quái GDScript của Anh vs `JungleMonster3D.cs` của Nam). Nhờ tuân thủ **Model-View Separation**, hướng ghép sạch nhất là dùng **Adapter** cắm UI của Kiên và bộ rig 3D của Anh làm tầng **View** cho lõi chiến đấu/Photon C# của `BattleRoyaleMap720.tscn` mà không phải viết lại logic chiến đấu!

---

## 4.8. TỰ ĐÁNH GIÁ CHẤT LƯỢNG MÃ NGUỒN THEO SOLID & GRASP (TRUNG THỰC KỸ THUẬT)

| Nguyên lý | Minh chứng đạt tốt | Điểm còn cần tái cấu trúc (Audit `21/12/2026`) |
|:---|:---|:---|
| **SRP** | `SnapshotInterpolator`, `SpatialGridAoI`, `SpatialHashGrid2D`, `HudObserver`, `DesktopHudRenderer` đều tách nhiệm vụ rất gọn | `ArenaGameManager.cs` (`2,695L`) và `MapBuilder720.gd` (`4,392L`) vẫn còn lớn, cần tách thêm `MatchFlowController`, `CombatResolver` |
| **OCP** | Thêm kỹ năng Java mới chỉ cần tạo lớp mới implement `ISkillAction` (không sửa `CombatEngine`) | Cân bằng vũ khí/giáp/quái ở GĐ2 đang hardcode trong C# (`WeaponSkillSystem.cs`, `EquipmentSystem.cs`), nên chuyển sang `.tres`/JSON |
| **LSP** | Mọi lớp con `LivingEntity` (`Player`, `Monster`) đều thay thế an toàn cho lớp cha | Đạt chuẩn tốt ở cả GĐ1 & GĐ2 |
| **ISP** | Tách nhỏ `IPlayerState`, `IDamageStrategy`, `IEntityEventListener`, `IMatchRepository`, `IDamageable`, `IExplodable`, `ISwitchable` | Đạt chuẩn tốt ở cả GĐ1 & GĐ2 |
| **DIP** | Tầng nghiệp vụ gọi qua interface trừu tượng (`IMatchRepository`, `ISkillAction`, `ICombatCommand`) | GĐ2 còn `6` Singleton (`168` điểm gọi `.Instance.`), cần thay dần bằng dependency injection / `ArenaEventBus` |

---

*Tài liệu tham khảo cho chương này:*
- *[1] Joshua Glazer & Sanjay Madhav — Multiplayer Game Programming (2015), Ch. 6–8.*
- *[2] Robert Nystrom — Game Programming Patterns (2014), Ch. 9 (Game Loop) & Ch. 19 (Spatial Partition).*
- *[3] Martin Fowler — Patterns of Enterprise Application Architecture (2002), Ch. 10 (Data Mapper).*
- *[4] Godot Engine 4.7.2 & Exit Games Photon Realtime Documentation.*
