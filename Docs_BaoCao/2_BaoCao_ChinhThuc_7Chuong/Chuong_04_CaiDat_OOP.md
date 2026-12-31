# CHƯƠNG 4: CÀI ĐẶT HƯỚNG ĐỐI TƯỢNG VÀ HƯỚNG DẪN SỬ DỤNG CHƯƠNG TRÌNH

> **Học phần**: Lập trình Hướng đối tượng (Object-Oriented Programming — OOP)  
> **Đơn vị**: Trường Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm thực hiện (Nhóm 1)**:  
> 1. **Trung Kiên** *(Trưởng nhóm)* — GĐ1: `Src_Game/Combat/` (`CombatEngine`, `ISkillAction`, `SpatialGridAoI`); GĐ2: Toàn bộ hệ thống UI/UX 7 màn hình, HUD, Meta State (`scripts/core/Meta/`) & Talo Cloud (`TaloService`).  
> 2. **Duy Nam** *(Kiến trúc sư trưởng)* — GĐ1: `Src_Game/Core/`, `Android_Game/`; GĐ2: `SurvivalHeroes_Godot/` (`Map720`, C# `.NET 8`, `Jolt Physics`, Hybrid Combat, tối ưu `Intel UHD 31.0 → 79.7 FPS`).  
> 3. **Nguyễn Đức Huy** *(Kỹ sư Mạng)* — GĐ1: `DedicatedGameServer`, `Hybrid LAN + MQTT 4G Relay`, `SnapshotInterpolator`; GĐ2: Cầu nối `Photon Cloud` (`GodotPhotonService`, `GodotCullArea`).  
> 4. **Đức Anh** *(Kỹ sư Đồ họa)* — GĐ1: `Src_Game/Render/` (`Camera2D`, `Arena3DSceneRenderer`, `LPC Sprite`); GĐ2: 24 model quái/Boss 3D có xương & 6 concept art.  
> 5. **Huy Hoàng** *(Kỹ sư Dữ liệu & QA)* — GĐ1: `IMatchRepository`, `JsonFileMatchRepository`, `Tests/GameUnitTestSuite.java` (`15/15 PASS`); GĐ2: Kiểm thử hồi quy & nghiệm thu.  
> **Môi trường cài đặt đã kiểm chứng (nhánh `main`, commit `c5e2223`)**:  
> - **Giai đoạn 1**: Pure Java SE (`javac`/`java`, kiểm chứng trên `JDK 17–26`) + `Android_Game/` Multi-Touch, không phụ thuộc Game Engine ngoài.  
> - **Giai đoạn 2**: `Godot 4.7.2-stable Mono`, `C# .NET 8` (`Godot.NET.Sdk/4.7.2`), `Jolt Physics 3D`, `GL Compatibility (OpenGL 3.3)`, `Talo Game Services v1.3.0`, `Photon3Unity3D.dll`.

---

# PHẦN A — MÔ TẢ CÀI ĐẶT KỸ THUẬT VÀ LẬP TRÌNH HƯỚNG ĐỐI TƯỢNG

## 4.1. CẤU TRÚC TỔ CHỨC MÃ NGUỒN THỰC TẾ

Toàn bộ mã nguồn trên kho lưu trữ GitHub [`UML-Patterns-Mastery`](https://github.com/Tran1209/UML-Patterns-Mastery) được tổ chức minh bạch theo hai giai đoạn phát triển độc lập nhưng thống nhất tư duy OOP. Số liệu dưới đây được thống kê trực tiếp từ nhánh `main` (`commit c5e2223`).

### 4.1.1. Giai đoạn 1 — Lõi Pure OOP Java SE & Android (`56` tệp `.java`, `10,210` dòng)

| Phân hệ / Thư mục | Số tệp | Số dòng | Các lớp thực tế tiêu biểu | Thành viên phụ trách |
|:---|---:|---:|:---|:---|
| [`Src_Game/`](../../Src_Game/) *(Root)* | 1 | 106 | `Main.java` (khởi chạy Desktop Client / Dedicated Server / Test) | Duy Nam |
| [`Src_Game/Core/`](../../Src_Game/Core/) | 7 | 855 | `Vector2D`, `LivingEntity`, `Player`, `Monster`, `IPlayerState`, `GameWorld`, `GameEngineLoop` | Duy Nam |
| [`Src_Game/Combat/`](../../Src_Game/Combat/) | 10 | 771 | `CombatEngine`, `CombatEffects`, `ISkillAction`, `DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`, `IDamageStrategy`, `PhysicalDamageStrategy`, `Hitbox`, `SpatialGridAoI` | Trung Kiên |
| [`Src_Game/Network/`](../../Src_Game/Network/) | 9 | 1,395 | `NetworkGameClient`, `LanDiscovery`, `MiniMqttClient`, `CloudServerBridge`, `SnapshotInterpolator`, `GamePacket`, `PacketType`, `PlayerInputPayload`, `WorldSnapshotPayload` | Nguyễn Đức Huy |
| [`Src_Game/Server/`](../../Src_Game/Server/) | 1 | 351 | `DedicatedGameServer` (Headless Authoritative TCP Server `33ms` / ~`30.3 Hz`) | Nguyễn Đức Huy |
| [`Src_Game/Render/`](../../Src_Game/Render/) | 12 | 1,488 | `Camera2D`, `Arena3DSceneRenderer`, `LpcCanvasRenderer`, `LpcSpriteSheet`, `CompositeCharacterVisual`, `LpcCharacterBuilder`, `CharacterRenderer`, `SpriteLayer`, `Direction`, `FrameBounds`, `LayerType`, `LpcAnimationType` | Đức Anh |
| [`Src_Game/UI/`](../../Src_Game/UI/) | 6 | 2,041 | `GameWindow`, `LobbyPanel`, `GameCanvas`, `DesktopHudRenderer`, `HudObserver`, `IEntityEventListener` | Đức Anh |
| [`Src_Game/Persistence/`](../../Src_Game/Persistence/) | 3 | 96 | `IMatchRepository`, `JsonFileMatchRepository`, `MatchSummary` | Huy Hoàng |
| [`Android_Game/`](../../Android_Game/) | 6 | 2,878 | `MainActivity`, `AndroidLobbyView`, `AndroidGameView`, `AndroidGameRenderer`, `VirtualJoystick`, `TouchButton` | Duy Nam |
| [`Tests/`](../../Tests/) | 1 | 229 | `GameUnitTestSuite` (`11` test methods / **`15/15` assertions PASS**) | Huy Hoàng |
| **Tổng cộng Giai đoạn 1** | **56** | **10,210** | *(Pure Java OOP — Zero external game engine)* | **Nhóm 1** |

### 4.1.2. Giai đoạn 2 — Phiên bản Studio 3D Godot 4.7.2 Mono (`89` kịch bản lõi = `32,836` dòng + `addons/talo` `5,757` dòng)

Ngoài `15` tệp SDK `PhotonRealtime` thô của bên thứ ba và `15` script tiện ích/kiểm thử trong `tools/`, toàn bộ mã nguồn nhóm xây dựng tại [`SurvivalHeroes_Godot/`](../../SurvivalHeroes_Godot/) gồm **89 kịch bản (`80` tệp `.cs` = `25,589` dòng và `9` tệp `.gd` = `7,247` dòng)**, **18 scene `.tscn`** và **74 vật phẩm JSON (`1,354` dòng)**:

| Phân hệ / Thư mục | Số tệp | Số dòng | Các lớp / kịch bản tiêu biểu |
|:---|---:|---:|:---|
| **`scripts/core/`** *(C#)* | 22 | 3,527 | `HybridInventory`, `HybridItemDatabase`, `HybridItemInstance`, `AetherCircuitState`, `PlayerProfileState`, `HeroSelectState`, `ShopMarketState`, `InventoryState`, `MatchTelemetryState`, `SceneLoadingRequest`, `LocalJsonStorage`, `GodotNodePool`, `HeroStateMachine`, `InputBufferQueue`, `ArenaEventBus`, `PlanarConstraintXZ`, `IDamageable`/`IExplodable`/`ISwitchable` |
| **`scripts/gameplay/`** *(C# + GDScript)* | 27 | 10,671 | `HybridMatchDirector` (`1,591L`), `HybridCombatant3D` (`805L`), `HybridLootContainer3D`, `HybridProjectile3D`, `HybridDestructibleProp`, `HybridSafeZone3D`, `IHybridCombatTarget`, `Map720RuntimeOptimizer` (`1,070L`), `DarkAvalonAtmosphere` (`927L`), `BuildingPrefabController.gd`, `FogOfWarSystem`, `ArenaGameManager` (`1,551L`), `HeroCharacter`, `WeaponSkillSystem`, `EquipmentSystem` |
| **`scripts/ui/`** *(C#)* | 23 | 9,324 | `BaseUiScreenController`, `LoginController`, `LobbyController`, `HeroSelectController`, `AetherCircuitController`, `ShopMarketController`, `InventoryController`, `MatchmakingOverlay` (`607L`), `LoadingScreenController`, `SettingsOverlay`, `ArenaHudHost`, `ArenaHud` (`1,070L`), `HybridZeroStopOverlay` (`843L`), `InGameInventoryOverlay` (`940L`), `TacticalMapOverlay`, `MatchStatisticsOverlay`, `UiStyleFactory` |
| **`scripts/map_builder/`** *(GDScript)* | 2 | 5,294 | `MapBuilder720.gd` (`4,392L` — dựng `Map720.tscn` 106 nhà, 1,926 cây, 12,453 đá), `ModelPreviewStage.gd` (`902L`) |
| **`scripts/network/PhotonBridge/`** *(C#)* | 8 | 1,758 | `GodotPhotonService` (`673L`), `GodotPhotonView`, `GodotPhotonTransformViews`, `GodotPhotonStream`, `GodotCustomTypes`, `GodotPunUtilities` (`GodotCullArea`) |
| **`scripts/playtest/`** *(GDScript)* | 1 | 1,059 | `Map720PlaytestController.gd` (camera `-48°`, WASD/RMB/Dash, 160 bụi rậm tàng hình, ẩn mái nội thất) |
| **`scripts/services/`** *(C# + GDScript)* | 5 | 966 | `ITaloBackendService`, `TaloService` (`711L`), `CloudSaveCoordinator`, `talo_auth_bridge.gd`, `talo_saves_bridge.gd` |
| **`scripts/legacy/`** *(GDScript)* | 1 | 237 | `MapGenerator3D.gd` |
| **Tổng mã nguồn lõi GĐ2 (`scripts/`)** | **89** | **32,836** | **80 `.cs` (`25,589` dòng) + 9 `.gd` (`7,247` dòng)** |
| **`addons/talo/`** *(Plugin v1.3.0)* | 55 | 5,757 | Plugin Talo Game Services (Player Auth, Player Props, Cloud Saves, Events) |

---

## 4.2. THỂ HIỆN 4 TRỤ CỘT OOP TRONG MÃ NGUỒN THỰC TẾ

Để minh chứng kiến thức học phần không nằm trên giấy mà đi sâu vào từng dòng mã chạy thật, dưới đây là 4 trụ cột lập trình hướng đối tượng được trích xuất nguyên bản từ mã nguồn Java và C# của dự án.

### 4.2.1. Tính Đóng gói (Encapsulation) — Bảo vệ Bất biến Dữ liệu

Mọi thuộc tính nhạy cảm (`x, y`, `currentHp`, `Gold`, `Equipped`) đều được ẩn giấu bằng `private`/`protected` và chỉ thay đổi qua các phương thức nghiệp vụ kiểm soát điều kiện biên (**Information Expert**):

```java
// Trích từ Src_Game/Core/LivingEntity.java (dòng 80–91)
public int takeDamage(int incomingDamage) {
    if (!isAlive()) {
        return 0;
    }
    int effectiveDamage = Math.max(1, incomingDamage - (defense / 2));
    currentHp = Math.max(0, currentHp - effectiveDamage);
    if (currentHp == 0) {
        isAlive = false;
        onDeath();
    }
    return effectiveDamage;
}
```

Tương tự, [`Src_Game/Core/Vector2D.java`](../../Src_Game/Core/Vector2D.java) là một **Value Object bất biến** (`public final class`, các trường `private final double x, y` không có setter, mọi phép toán `add/multiply` trả về đối tượng mới), triệt tiêu lỗi thay đổi tọa độ ngoài ý muốn trong môi trường đa luồng. Ở GĐ2 C#, [`HybridInventory.cs`](../../SurvivalHeroes_Godot/scripts/core/Hybrid/HybridInventory.cs) khóa `public int Gold { get; private set; }` và chỉ cho phép biến động vàng/trang bị thông qua `AddGold`, `BuyBaseItem`, `UpgradeSlot`, `SwitchBranch` rồi tự động tính lại chỉ số và phát sự kiện `GoldChanged`/`StatsRecalculated`.

### 4.2.2. Tính Kế thừa (Inheritance) — Tái sử dụng Bộ khung Hành vi

Thay vì viết lặp lại mã quản lý hiệu ứng nút bấm, thông báo Toast, cửa sổ cài đặt và đăng xuất trên cả 6 màn hình giao diện, nhóm xây dựng lớp cơ sở trừu tượng [`BaseUiScreenController.cs`](../../SurvivalHeroes_Godot/scripts/ui/BaseUiScreenController.cs) làm cha chung cho `LoginController`, `LobbyController`, `HeroSelectController`, `AetherCircuitController`, `ShopMarketController` và `InventoryController`:

```csharp
// Trích từ SurvivalHeroes_Godot/scripts/ui/BaseUiScreenController.cs (dòng 15–61)
public abstract partial class BaseUiScreenController : Control
{
    public float ButtonHoverScale { get; set; } = 1.04f;
    public float ButtonPressScale { get; set; } = 0.95f;
    protected bool IsTransitioning { get; set; }
    protected SettingsOverlay SettingsOverlay { get; private set; }
    protected CurrencyTopBarBinder CurrencyTopBar { get; private set; }

    public override void _ExitTree()
    {
        OnScreenExit(); // Hook Template Method để lớp con hủy đăng ký sự kiện riêng
        CurrencyTopBar?.Dispose();
        foreach (Tween tween in _buttonTweens.Values)
            if (IsInstanceValid(tween)) tween.Kill();
        _buttonTweens.Clear();
    }

    protected virtual void OnScreenExit() { }
}
```

Ở GĐ1 Java, `Player` và `Monster` cùng kế thừa lớp trừu tượng `LivingEntity`, thừa hưởng trọn vẹn thuộc tính sinh tồn và chỉ ghi đè hành vi chuyên biệt (`onDeath()`, máy trạng thái `IPlayerState` ở `Player` và `updateAI(Player, dt)` ở `Monster`).

### 4.2.3. Tính Đa hình (Polymorphism) — Mở rộng Kỹ năng & Mục tiêu Không Sửa Lõi

Tại GĐ1 Java, `CombatEngine` không cần biết chiêu 1/2/3 hoạt động thế nào mà chỉ gọi phương thức đa hình trên giao diện [`ISkillAction.java`](../../Src_Game/Combat/ISkillAction.java):

```java
// Trích từ Src_Game/Combat/ISkillAction.java (dòng 12–27)
public interface ISkillAction {
    int getSkillId();
    double getMaxRange();
    double getAoeRadius();

    int execute(Player caster, double aimX, double aimY, List<Monster> monsters,
                IDamageStrategy damageStrategy, CombatEngine engine);

    void spawnVisuals(double startX, double startY, double aimX, double aimY, CombatEngine engine);
}
```

Ba lớp cụ thể (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) được đăng ký vào `skillRegistry`; khi thực thi, JVM tự định tuyến động (dynamic dispatch) tới đúng thuật toán va chạm và hiệu ứng thị giác của từng chiêu. Tại GĐ2 C#, đa hình tiếp tục phát huy sức mạnh qua giao diện [`IHybridCombatTarget.cs`](../../SurvivalHeroes_Godot/scripts/gameplay/Hybrid/IHybridCombatTarget.cs): một quả cầu lửa `HybridProjectile3D` hay một đòn `Q/E/R` có thể gây sát thương đồng nhất lên **Người chơi cục bộ** (`HybridMatchDirector`), **AI Bot / Quái rừng** (`HybridCombatant3D`), và **Thùng gỗ / Rào chắn / Rương sắt** (`HybridDestructibleProp`) mà không cần một dòng `if (node is ...)` nào.

### 4.2.4. Tính Trừu tượng hóa (Abstraction) — Cô lập Hạ tầng & Phụ thuộc Giao diện

Tầng UI Godot hoàn toàn không biết đến cấu trúc nội bộ phức tạp của plugin GDScript `addons/talo` hay cơ chế lưu file cục bộ. Toàn bộ tương tác đám mây được trừu tượng hóa sau giao diện [`ITaloBackendService.cs`](../../SurvivalHeroes_Godot/scripts/services/ITaloBackendService.cs):

```csharp
// Trích từ SurvivalHeroes_Godot/scripts/services/ITaloBackendService.cs (dòng 13–33)
public interface ITaloBackendService
{
    bool IsPluginReady { get; }
    bool HasAccessKey { get; }
    bool IsIdentified { get; }
    event Action<bool, string> IdentificationCompleted;

    Task<AuthActionResult> LoginAsync(string identifier, string password);
    Task<AuthActionResult> RegisterAsync(string identifier, string password, string email = "");
    Task<string> LoadAetherSaveJsonAsync();
    Task<AuthActionResult> SaveAetherSaveJsonAsync(string contentJson);
    Task<string> LoadInventorySaveJsonAsync();
    Task<AuthActionResult> SaveInventorySaveJsonAsync(string contentJson);
    void PushProfilePropsToCloud();
    bool TryAdjustCurrencyAndSync(CurrencyType type, int delta);
}
```

Tương tự, ở GĐ1 Java, `IMatchRepository` trừu tượng hóa lưu trữ thành tích (ẩn chi tiết tệp JSON của `JsonFileMatchRepository`) và `GameEngineLoop` trừu tượng hóa vòng lặp Fixed Timestep (`1/60s` kẹp chống *spiral of death*), giúp các lớp con chỉ tập trung vào logic cập nhật và vẽ khung hình.

---

## 4.3. CÀI ĐẶT CÁC PHÂN HỆ TRỌNG TÂM BẢN GODOT 4.7.2 `main`

### 4.3.1. (a) Xác thực Talo Cloud, Offline Fallback & Hồ sơ Meta

- **Cầu nối bất đồng bộ C# ↔ GDScript**: Trong [`TaloService.cs`](../../SurvivalHeroes_Godot/scripts/services/TaloService.cs) (`711` dòng, đăng ký Autoload), hệ thống khởi tạo hai nút con mỏng [`talo_auth_bridge.gd`](../../SurvivalHeroes_Godot/scripts/services/talo_auth_bridge.gd) và [`talo_saves_bridge.gd`](../../SurvivalHeroes_Godot/scripts/services/talo_saves_bridge.gd) để gọi các hàm bất đồng bộ của `addons/talo` (`Talo.player_auth.login/register/forgot_password/logout`, `Talo.saves.get_saves/create_save/replace_save_with_offline_save`). Mỗi yêu cầu được bọc bởi `TaskCompletionSource<T>` kèm **timeout an toàn `8–10 giây`**.
- **Cơ chế Offline Fallback không gián đoạn**: Nếu máy không có kết nối Internet, chưa cấu hình Access Key hoặc máy chủ Talo phản hồi quá hạn, `TaloService` tự động chuyển sang `ApplyLocalOfflineLogin(...)`, giữ nguyên trải nghiệm chơi đầy đủ mà không làm treo màn hình đăng nhập.
- **Đồng bộ thuộc tính gom lô & Ghi kép Dual-Write**: Khi người chơi mua vật phẩm tại `ShopMarketController` hoặc thay đổi Mạch Aether tại `AetherCircuitController`, `TaloService` gom lô 7 thuộc tính (`display_name`, `level`, `exp`, `level_v2`, `gold`, `diamonds`, `tokens`) qua `_playersApi.Call("debounce_update")`; đồng thời [`CloudSaveCoordinator.cs`](../../SurvivalHeroes_Godot/scripts/services/CloudSaveCoordinator.cs) ghi tức thì xuống đĩa cục bộ (`user://aether_circuit_local.json`, `user://inventory_local.json`) trước khi đẩy bản lưu JSON lên Talo Cloud.

### 4.3.2. (b) Giao diện 9-Slice, Ghép trận 2 Pha (`MatchmakingOverlay`) & Tải Bất đồng bộ (`LoadingScreenController`)

- **Hệ thống Ghép trận 2 Pha (`MatchmakingOverlay.cs` — `607` dòng)**:
  - Khi người chơi bấm `BẮT ĐẦU` tại `Lobby.tscn`, FSM chuyển sang `QueueState.Searching` (**Pha 1**): thanh nổi viền vàng xuất hiện ở mép trên với `MouseFilter = Ignore` trên vùng trống, cho phép người chơi vẫn tương tác tự do ở Sảnh trong lúc đếm thời gian và số chiến binh (`X / 12` — tự đọc `GodotPhotonService.CurrentRoom.PlayerCount` nếu đang kết nối phòng Photon).
  - Khi đủ `12/12` chiến binh, FSM chuyển sang `QueueState.MatchFound` (**Pha 2**): bung popup khung 9-slice viền vàng cổ kèm hoạt ảnh Tween `TransitionType.Back`, hiển thị lưới 12 ô sẵn sàng (`BẠN`, `#2..#12`) và thanh đếm ngược `10.0s`. Khi người chơi bấm `SẴN SÀNG` và cả 12 ô chuyển xanh, FSM chuyển sang `AcceptedLaunching` và phát sự kiện `MatchAccepted`.
- **Tải Bản đồ Bất đồng bộ (`LoadingScreenController.cs` — `260` dòng)**:
  - Nhận ngữ cảnh trận đấu từ DTO tĩnh `SceneLoadingRequest` (`TargetScenePath = "res://scenes/playtest/PlaytestMap720.tscn"`, chế độ Đơn/Đôi/Tổ đội, tên tướng, tên người chơi).
  - Gọi `ResourceLoader.LoadThreadedRequest(_targetScenePath)` và theo dõi tiến độ qua `LoadThreadedGetStatus`, kết hợp fallback an toàn sang `ChangeSceneToFile` để phòng tránh lỗi biên dịch shader OpenGL trên một số GPU tích hợp. Luôn duy trì hiệu ứng Ken Burns nhẹ, tối thiểu `1.65s` hiển thị và xoay vòng 8 mẹo sinh tồn mỗi `2.8s`.

### 4.3.3. (c) Hệ thống Chiến đấu Hybrid (`HybridMatchDirector`, `HybridCombatant3D`, `HybridInventory` & Khóa DeathBox)

Lõi chiến đấu của bản `main` kết hợp chiều sâu lên đồ MOBA với nhịp độ sinh tồn Battle Royale:

- **Tính toán chỉ số & Giảm trừ giáp (`HybridInventory.cs` — `441` dòng)**: Nạp `74` vật phẩm từ `assets/data/hybrid_items.json` qua `HybridItemDatabase`, quy đổi `ADAPTIVE_POWER` (`×1.75` cho Pháp Sư, `×1.0` cho hệ Vật Lý), cộng chỉ số trang Mạch Aether đang kích hoạt (`UseAetherCircuitBonuses`), và áp dụng công thức giảm trừ giáp/kháng phép với hằng số `ArmorConstantK = 100f`:

```csharp
// Trích từ SurvivalHeroes_Godot/scripts/core/Hybrid/HybridInventory.cs (dòng 362–369)
public static float CalcMitigatedDamage(float rawDamage, float defense, float flatPen = 0f, float pctPen = 0f)
{
    float effDef = defense * (1f - Mathf.Clamp(pctPen, 0f, 0.9f)) - flatPen;
    float mult = effDef >= 0f
        ? ArmorConstantK / (ArmorConstantK + effDef)
        : 2f - (ArmorConstantK / (ArmorConstantK - effDef));
    return MathF.Max(1f, rawDamage * mult);
}
```

- **Khóa cứng chống Swap-Laundering (`HybridLootContainer3D.cs` — `336` dòng)**: Khi chiến binh tử vong, trang bị rơi ra mang dấu ấn `VictimId` và `VictimTeamId`. Hàm kiểm tra phân rã ngăn triệt để hành vi đánh tráo đồ cá nhân vào hòm xác để rửa vàng:

```csharp
// Trích từ SurvivalHeroes_Godot/scripts/gameplay/Hybrid/HybridLootContainer3D.cs (dòng 122–130)
public bool CanSalvageItem(HybridItemInstance inst, HybridInventory looter)
{
    if (inst == null || looter == null) return false;
    if (SourceType != HybridLootSourceType.DeathBox) return false;
    if (inst.VictimId == -1) return false;
    if (inst.VictimId == looter.PlayerId) return false;
    if (!AllowSalvageTeammate && looter.TeamId != -1 && inst.VictimTeamId == looter.TeamId) return false;
    return true;
}
```

- **Điều phối chiến trường & AI (`HybridMatchDirector.cs` `1,591L` & `HybridCombatant3D.cs` `805L`)**:
  - Hỗ trợ đầy đủ đòn đánh thường (`LMB`, bạo kích `1.75×`), 3 kỹ năng `Q/E/R` (MP `18/22/35`, hồi chiêu giảm theo `CDR` tối đa `45%`), 14 nội tại trang bị T4–T6 (như `passive_sunfire_aura` đốt `48 DPS`, `passive_revive_angel` hồi sinh `40% HP`, `passive_dragon_slayer` `+6% MaxHp`), 4 vật phẩm tiêu hao chủ động (`con_heal_scroll`, `con_speed_scroll`, `con_shield_ward`, `con_stealth_pot`), 8 bãi quái rừng hồi sinh mỗi `22s`, Hòm Thính Đỏ thả từ độ cao `18m` và vòng bo 5 pha `HybridSafeZone3D` (`345.6m → 5m`, `16 → 120 DPS`).
  - Mỗi trong 11 AI Bot thực thi vòng lặp 5 ưu tiên (Chạy Bo → Giao tranh/Thả diều → Bám đội trưởng → Nhặt đồ/Đập thùng/Tự nâng cấp trang bị → Tuần tra) và tự hạ tần suất cập nhật xuống `1/4` khi ở xa người chơi `> 65m`.

### 4.3.4. (d) Hệ thống Tối ưu Hiệu năng 6 Kỹ thuật `UltraLowPotato [F8]` (`Map720RuntimeOptimizer` & `DarkAvalonAtmosphere`)

Để bản đồ `720×720m` (106 nhà, 1,926 cây, 12,453 đá, 160 bụi rậm) vận hành mượt trên laptop phổ thông dùng GPU tích hợp `Intel(R) UHD Graphics`, nhóm cài đặt [`Map720RuntimeOptimizer.cs`](../../SurvivalHeroes_Godot/scripts/gameplay/World/Map720RuntimeOptimizer.cs) (`1,070` dòng) kết hợp [`DarkAvalonAtmosphere.cs`](../../SurvivalHeroes_Godot/scripts/gameplay/World/DarkAvalonAtmosphere.cs) (`927` dòng) với **phân mảnh không gian runtime `10×10` (`72×72m/ô`)** và **6 kỹ thuật tối ưu chuyên sâu** có thể bật/tắt nóng ngay trong trận bằng phím **`[F8]`** (`UltraLowPotato ↔ LowIntelUhd ↔ High`):

| Kỹ thuật tối ưu | Lớp & cơ chế cài đặt thực tế | Tác dụng trực tiếp lên CPU / GPU |
|:---|:---|:---|
| **0. Runtime `10×10` Spatial Chunking** | `Map720RuntimeOptimizer` & `DarkAvalonAtmosphere` tách `RocksMultiMesh`, `TreeVariants`, `MapProps720`, `DividerWallsVisuals` và cỏ 3D thành lưới `10×10` ô `72×72m` có `CustomAabb` chính xác. | Kích hoạt Frustum Culling theo từng ô nhỏ; cắt mạnh số đỉnh & draw call ngoài tầm camera mà không sửa `Map720.tscn` trên đĩa. |
| **1. Depth Distance Fog + Short Camera Far** | Thu hẹp `Camera3D.Far` từ `165m` (`High`) xuống `115m` (`LowIntelUhd`) và `74m` (`UltraLowPotato`), phủ sương chiều sâu `46..74m`. | Giảm mạnh lượng hình học phải chiếu sáng và rasterize ở chân trời. |
| **2. Tắt Dynamic Shadow + Procedural Blob Shadows** | Trong `UltraLowPotato`, tắt `DirectionalLight3D.ShadowEnabled`, gắn bóng tròn alpha `64×64` (`PotatoBlobShadow`) dưới chân các chiến binh; tắt `ShadowCastingSetting` cho đá, nền, bụi cỏ, rào chắn. | Triệt tiêu hoàn toàn chi phí render Shadow Map pass nặng nhất trên GPU tích hợp. |
| **3. Sub-Native 3D Render Scale (`78%`) — Giữ 2D UI `100%`** | Đặt `Viewport.Scaling3DScale = 0.78f` (`Bilinear`) và `Msaa3D = Disabled` cho thế giới 3D trong khi `CanvasLayer` UI/HUD vẫn dựng ở độ phân giải gốc `100%`. | Giảm `~39%` tổng số pixel shader 3D phải tính mỗi khung hình nhưng chữ và biểu tượng HUD vẫn sắc nét tuyệt đối. |
| **4. 4-Corner Atmospheric Vignette Overlay** | Sinh texture `128×128` phủ 4 góc trên `CanvasLayer 1`. | Làm mềm ranh giới sương mù tầm gần `74m`, tăng chiều sâu thị giác mà gần như không tốn chi phí GPU. |
| **5. Stylized Ambient Lift + Fast PBR Terrain Shader** | Nâng `AmbientLightEnergy >= 0.88`, tắt Glow/SSAO/SSIL/SDFGI/VolumetricFog, bật uniform `low_spec_fast_pbr = true` trong `terrain_720.gdshader`; giới hạn ngân sách đèn đuốc `OmniLight3D` (`Potato: 2`, `LowIntelUhd: 4`, `High: 8`). | Giảm số lần lấy mẫu texture và phép tính PBR trên mặt đất `720×720m`. |
| **6. Distant AI/Physics Throttling (`> 65m`)** | Trong `HybridCombatant3D.cs`, các bot/quái cách người chơi `> 65m` bỏ qua 3/4 tick vật lý (`_farSkipTicks < 4`, cộng dồn `_farAccumDt`). | Cắt giảm tải `Jolt Physics` và vòng lặp AI cho CPU 2–4 nhân giá rẻ. |

> **Ghi chú về hạ tầng Mạng Song song (GĐ1 Java & GĐ2 Photon)**: Ngoài chế độ chơi đơn/11 bot trên `PlaytestMap720.tscn`, kho mã nguồn còn cài đặt hoàn chỉnh **GĐ1 Headless Server** (`DedicatedGameServer.java` chạy tick thực tế `33 ms` / ~`30.3 Hz`, `TCP_NODELAY`, `SnapshotInterpolator` LERP đệm `100 ms`, `LanDiscovery` UDP `8888`, `MiniMqttClient` vượt 4G NAT, `AndroidGameRenderer` zero-allocation) và **GĐ2 Photon Bridge** (`GodotPhotonService.cs` dual-mode Photon Cloud `asia` + Local Loopback `"SH-8899"`, `GodotPhotonView.cs` có `StaticTypeRpcCache` quét Reflection 1 lần mỗi kiểu C#, và `GodotCullArea` lưới `6×6` quản lý Interest Group).

---

## 4.4. NHẬT KÝ KỸ THUẬT: 5 CA "VỠ TRẬN → GIẢI CỨU" THỰC TẾ CỦA NHÓM

Giá trị thực tiễn của tư duy hướng đối tượng thể hiện rõ nhất khi sản phẩm gặp sự cố ngoài dự kiến trong quá trình tích hợp và thử nghiệm thực địa. Dưới đây là **5 ca sự cố thực tế** và giải pháp OOP tương ứng của Nhóm 1:

### Ca 1 — Spam đánh thường trên Android gây crash và `CombatEngine` phình `528` dòng
- **Sự cố thực tế**: Khi người chơi bấm liên tục nút tấn công trên màn hình cảm ứng Android, trò chơi văng ngay ngoại lệ `ConcurrentModificationException`; đồng thời việc nhồi Chiêu 1/2/3 vào `CombatEngine.java` khiến tệp phình tới `528` dòng đầy rẽ nhánh `if (skillId == ...)`.
- **Giải cứu bằng OOP**: Áp dụng **Strategy/Command Pattern** tách [`ISkillAction.java`](../../Src_Game/Combat/ISkillAction.java) cùng 3 lớp kỹ năng độc lập (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`), tách 4 lớp VFX sang [`CombatEffects.java`](../../Src_Game/Combat/CombatEffects.java), chuyển danh sách hiệu ứng sang `CopyOnWriteArrayList`, và thiết kế `AndroidGameView` chỉ bật cờ `pendingSkillCast` trên UI Thread để `GameLoopThread` thực thi an toàn. `CombatEngine.java` rút gọn sạch còn **`275` dòng**, `0%` crash.

### Ca 2 — Màn hình `2400×1080` lệch tâm chiêu & Mạng 4G NAT chặn TCP LAN
- **Sự cố thực tế**: Trên điện thoại màn hình rộng (`halfW = 1200 > worldW - halfW`), công thức kẹp biên cũ khóa cứng `Camera2D` làm vòng ngắm chiêu bị lệch khỏi nhân vật; khi mang máy ra quán cà phê thử nghiệm qua mạng 4G, Carrier-Grade NAT chặn hoàn toàn kết nối TCP LAN.
- **Giải cứu bằng OOP**: Nâng cấp [`Camera2D.java`](../../Src_Game/Render/Camera2D.java) sang chế độ **MOBA Center-Follow** bám `getLocalPlayerWorldPos()`; nhờ tầng `Network` được tách lỏng (**Low Coupling**), nhóm bổ sung [`MiniMqttClient.java`](../../Src_Game/Network/MiniMqttClient.java) và [`CloudServerBridge.java`](../../Src_Game/Network/CloudServerBridge.java) tự động chuyển tiếp qua MQTT Broker mà **không phải sửa một dòng nào trong `Core` hay `Combat`**.

### Ca 3 — Bẫy ẩn mái `.glb`: "Bước vào nhà `.glb`, bước ra hiện hộp mái nâu khổng lồ!"
- **Sự cố thực tế**: Khi thay các khối nhà placeholder trên `Map720` bằng mô hình `.glb` thật (`square_building`, `l_house`, `tribal_hut`), Godot không bảo toàn nhóm `"building_roof"` nằm sâu bên trong `PackedScene` lồng nhau. Hệ quả: khi nhân vật bước vào nhà thì **mái ngói `.glb` không ẩn**, còn khi bước ra thì **hộp mái placeholder màu nâu lại tự hiện ngược đè kín công trình**!
- **Giải cứu bằng OOP**: Xây dựng bộ điều khiển thống nhất [`BuildingPrefabController.gd`](../../SurvivalHeroes_Godot/scripts/gameplay/World/BuildingPrefabController.gd) (`271` dòng) cho toàn bộ **21 prefab wrapper `.tscn`**: quét đệ quy đúng các nút `Roof`, `Roof_Upper`, bản lề cửa `DoorPivot*` (xoay `100°` trong `0.25s`), cổng trượt `GatePivot*` (`+2.0m`), và dùng **`InteriorTrigger` đa hộp con** để nhà chữ L không bị ẩn nhầm mái khi nhân vật đi qua góc sân khuyết bên ngoài (`0/24` lỗi sân chữ L, `106/106` công trình vận hành chuẩn).

<p align="center">
  <img src="../images/Hinh_08_Before_Loi_AnMai_HopNau.jpg" alt="Before - Lỗi hộp mái placeholder màu nâu hiện ngược đè lên nhà .glb" width="47%"/>
  &nbsp;&nbsp;
  <img src="../images/Hinh_09_After_AnMai_GLB_NoiThat.png" alt="After - Mái nhà tách bộ phận ẩn sạch lộ sàn gỗ, thảm, rương sắt và nhân vật" width="47%"/>
</p>
<p align="center"><i>Hình 4.1: Trái (Before) — Lỗi thực tế hộp mái placeholder nâu hiện ngược đè lên nhà .glb. Phải (After) — Sau khi chuẩn hóa BuildingPrefabController.gd, mái nhà ẩn sạch lộ toàn bộ nội thất và rương đồ.</i></p>

Cơ chế điều khiển tương tác thế giới tiếp tục được kiểm chứng trực quan trên toàn bộ `Map720`, bao gồm hệ thống **160 bụi rậm tàng hình** (shader `ALPHA_HASH` tại Tàng Kim Trấn) và **lều tròn tách bộ phận** mở cửa bản lề tại Bộ Lạc Man Tộc:

<p align="center">
  <img src="../images/Hinh_11_Map720_TangKimTran_TangHinh.png" alt="Minh chứng tàng hình bụi rậm tại Tàng Kim Trấn trên Map720" width="47%"/>
  &nbsp;&nbsp;
  <img src="../images/Hinh_12_Map720_BoLac_LeuTachBoPhan.png" alt="Minh chứng lều tròn tách bộ phận mở cửa tại Bộ Lạc Man Tộc" width="47%"/>
</p>
<p align="center"><i>Hình 4.2: Minh chứng vận hành thực tế trên Map720 — Trái: Hiệu ứng tàng hình trong bụi rậm tại Tàng Kim Trấn. Phải: Lều tròn tách bộ phận tự động mở cửa bản lề tại Bộ Lạc Man Tộc.</i></p>

### Ca 4 — "Bật nét căng tụt còn `31.0 FPS` trên Intel UHD" (Đánh đổi Đồ họa ↔ Hiệu năng)
- **Sự cố thực tế**: Khi chạy cấu hình đồ họa cao (`1920×1080 + MSAA 4x + Shadow 2048`) trên laptop phổ thông trang bị `Intel(R) UHD Graphics`, khung hình tụt xuống **`31.0 FPS`** (`p95 = 53.95 ms`), không đủ mượt cho giao tranh MOBA thời gian thực.
- **Giải cứu bằng OOP**: Thay vì hạ chất lượng vĩnh viễn hay phá hỏng cấu trúc `Map720.tscn`, nhóm tách lớp Pure Fabrication [`Map720RuntimeOptimizer.cs`](../../SurvivalHeroes_Godot/scripts/gameplay/World/Map720RuntimeOptimizer.cs) chạy độc lập lúc runtime (phân mảnh `10×10`, `low_spec_fast_pbr`, tắt `_Process` cho `131` node rảnh của `GodotNodePool` và bổ sung chế độ `UltraLowPotato [F8]`), đẩy hiệu năng thực đo từ **`31.0 FPS` lên `79.7 FPS`** (phân tích định lượng đầy đủ tại Chương 5).

### Ca 5 — Làm việc nhóm song song trên 3 nhánh lớn & Tích hợp sạch bằng Adapter
- **Tình huống thực tế**: Ngày `28/12/2026`, ba thành viên đồng thời hoàn thiện ba phân hệ quy mô lớn trên 3 nhánh Git độc lập: nhánh lõi chiến đấu/tối ưu `Map720` (**Duy Nam**), nhánh toàn bộ UI/UX 7 màn hình + Meta + Talo Cloud (`origin/Kien`, `381` file, `+26,636` dòng — **Trung Kiên**), và nhánh 24 model quái/Boss 3D có xương (`origin/Anh`, `+4,341` dòng — **Đức Anh**). Khi ghép mã, xung đột Git chỉ xảy ra ở đúng `3` tệp (`project.godot`, `Map720PlaytestController.gd`, `Nguoi3_GiaoDuong_TangKim.tscn`).
- **Giải cứu bằng OOP**: Nhờ tuân thủ **Model-View Separation**, nhóm xây dựng cầu nối Composition Root [`ArenaHudHost.cs`](../../SurvivalHeroes_Godot/scripts/ui/ArenaHudHost.cs) và mô hình quan sát `MatchTelemetryState` làm **Adapter**, gắn trọn bộ 7 màn hình UI + `ArenaHud` + `TaloService` của Kiên làm tầng Presentation cho lõi chiến đấu `HybridMatchDirector` + `Map720RuntimeOptimizer` trên nhánh `main` (`c5e2223`) mà không phải viết lại logic chiến đấu.

### 4.4.1. Tự Đánh giá Chất lượng Mã nguồn theo SOLID & GRASP (Trung thực Kỹ thuật)

| Nguyên lý | Minh chứng đạt tốt trên bản `main` (`c5e2223`) | Điểm còn cần tái cấu trúc trong giai đoạn kế tiếp |
|:---|:---|:---|
| **SRP** | `SnapshotInterpolator`, `SpatialGridAoI`, `HudObserver`, `DesktopHudRenderer`, `LocalJsonStorage`, `CloudSaveCoordinator`, `UiStyleFactory`, `PlanarConstraintXZ` gọn, đơn trách nhiệm. | `HybridMatchDirector.cs` (`1,591L`), `ArenaGameManager.cs` (`1,551L`) và `MapBuilder720.gd` (`4,392L`) vẫn còn lớn; nên tách tiếp bộ sinh AI/Airdrop và bộ xử lý kỹ năng thành dịch vụ con. |
| **OCP** | `ISkillAction` (Java), `LobbyController.RegisterFeatureScene`, và kho `74` vật phẩm đọc từ `assets/data/hybrid_items.json` mở rộng không cần sửa mã lõi. | Bảng thông số vũ khí/giáp của nhánh legacy `WeaponSkillSystem.cs` và `EquipmentSystem.cs` vẫn còn cấu hình trong C#, nên đồng bộ hóa về JSON như nhánh Hybrid. |
| **LSP** | `Player`/`Monster` kế thừa `LivingEntity`; 6 màn hình kế thừa `BaseUiScreenController`; 3 nhóm thực thể chiến đấu thực thi `IHybridCombatTarget` thay thế nhau an toàn. | Đạt chuẩn tốt xuyên suốt cả GĐ1 và GĐ2. |
| **ISP** | Các interface nhỏ, sắc nét: `IPlayerState`, `IDamageStrategy`, `IEntityEventListener`, `IMatchRepository`, `IDamageable`, `IExplodable`, `ISwitchable`, `IHybridCombatTarget`. | Đạt chuẩn tốt xuyên suốt cả GĐ1 và GĐ2. |
| **DIP** | Phụ thuộc trừu tượng hóa qua `IMatchRepository`, `ITaloBackendService`, `ISkillAction`, `ICombatCommand`. | Tầng Meta C# còn dùng nhiều Singleton tĩnh (`.Instance`); giai đoạn mở rộng có thể thay bằng Dependency Injection container nhẹ để tăng khả năng unit test tự động cho C#. |

---

# PHẦN B — HƯỚNG DẪN CÀI ĐẶT MÔI TRƯỜNG VÀ HƯỚNG DẪN SỬ DỤNG CHƯƠNG TRÌNH

## 4.5. YÊU CẦU CẤU HÌNH PHẦN CỨNG VÀ HƯỚNG DẪN CÀI ĐẶT / KHỞI CHẠY

### 4.5.1. Yêu cầu Phần cứng & Phần mềm

| Thành phần | Cấu hình Tối thiểu (Chạy mượt `UltraLowPotato [F8]`) | Cấu hình Khuyến nghị (`LowIntelUhd` / `High`) |
|:---|:---|:---|
| **Hệ điều hành** | Windows 10 / 11 (64-bit) | Windows 11 (64-bit) |
| **CPU** | Intel Core i3 / AMD Ryzen 3 (2–4 nhân) | Intel Core i5 / AMD Ryzen 5 (4+ nhân) |
| **RAM** | 8 GB | 16 GB |
| **GPU** | Card tích hợp `Intel(R) UHD Graphics` hỗ trợ OpenGL 3.3 | GPU rời GTX 1050 / RX 560 hoặc Intel Iris Xe trở lên |
| **Dung lượng ổ cứng** | 2.5 GB trống (gồm dự án + bộ đệm `.godot/`) | 5 GB trống trên SSD |
| **Công cụ GĐ2 (Godot)** | **Godot `4.7.2-stable Mono` (`.NET`)** + **`.NET 8.0 SDK`** | Như cấu hình tối thiểu + kết nối Internet (nếu dùng Talo/Photon Cloud) |
| **Công cụ GĐ1 (Java)** | **JDK 17+** (`javac` / `java` trong `PATH`) | JDK 21 / 26 |

### 4.5.2. Hướng dẫn Cài đặt & Khởi chạy theo 3 Cách

Trước tiên, sao chép mã nguồn từ kho GitHub chính thức về máy cục bộ:

```powershell
git clone https://github.com/Tran1209/UML-Patterns-Mastery.git
cd UML-Patterns-Mastery
```

#### Cách 1 — Khởi chạy Nhanh 1-Click qua Bộ Launcher (Khuyến nghị khi Demo / Chấm bài)

Trong thư mục [`SurvivalHeroes_Godot\launchers\`](../../SurvivalHeroes_Godot/launchers/) có sẵn **5 tệp `.bat`** phục vụ từng kịch bản chạy thực tế:

| Tệp Launcher | Chức năng & Kịch bản sử dụng |
|:---|:---|
| **`SurvivalHeroes_Godot\launchers\Chay_Game_Full.bat`** | **Chạy trọn vẹn sản phẩm chính** từ màn hình đăng nhập `Login.tscn` → `Lobby.tscn` → Ghép trận → `PlaytestMap720.tscn`. |
| `SurvivalHeroes_Godot\launchers\Chay_Playtest_Map720.bat` | Vào thẳng đấu trường `PlaytestMap720.tscn` để kiểm thử nhanh chiến đấu, HUD Zero-Stop và tối ưu `[F8]`. |
| `SurvivalHeroes_Godot\launchers\Chay_2_Nguoi_Choi_Photon.bat` | Mở đồng thời 2 cửa sổ client để trình diễn đồng bộ đa người chơi qua `Photon Cloud` / Loopback. |
| `SurvivalHeroes_Godot\launchers\Chay_Game_MainArena.bat` | Chạy scene ngăn xếp mạng Photon `scenes/legacy/MainArena.tscn`. |
| `SurvivalHeroes_Godot\launchers\Mo_Godot_Editor.bat` | Mở nhanh dự án trong giao diện Godot Editor 4.7.2 Mono. |

> **Lưu ý cấu hình đường dẫn**: Nếu cài đặt Godot 4.7.2 Mono ở thư mục khác, mở tệp `.bat` bằng Notepad và cập nhật biến `GODOT_EXE` ở dòng 3 trỏ đúng tới `Godot_v4.7.2-stable_mono_win64.exe`, sau đó nhấp đúp **`Chay_Game_Full.bat`**.

#### Cách 2 — Biên dịch & Chạy qua Godot 4.7.2 Mono + `.NET 8 SDK`

1. Cài đặt **`.NET 8.0 SDK`** và giải nén **`Godot_v4.7.2-stable_mono_win64`**.
2. Kiểm tra biên dịch C# trước bằng PowerShell:
   ```powershell
   cd D:\5_Projcet\UML-Patterns-Mastery\SurvivalHeroes_Godot
   dotnet build SurvivalHeroesFresh.csproj
   ```
3. Mở **Godot 4.7.2 Mono** → chọn **Import** → trỏ tới tệp `SurvivalHeroes_Godot\project.godot` → nhấn **Import & Edit**.
4. Nhấn **`F5`** (Play Project) để khởi chạy toàn bộ luồng từ `res://scenes/ui/Login.tscn` (hoặc mở `scenes/playtest/PlaytestMap720.tscn` và nhấn **`F6`** để chạy thẳng đấu trường).

#### Cách 3 — Biên dịch & Chạy Lõi Pure OOP Java + Bộ 15/15 Unit Tests (Giai đoạn 1)

Sử dụng Windows PowerShell tại thư mục gốc dự án (`D:\5_Projcet\UML-Patterns-Mastery`):

```powershell
# 1. Tạo thư mục đầu ra và biên dịch toàn bộ 49 tệp Src_Game + bộ Test
New-Item -ItemType Directory -Force -Path out_classes | Out-Null
$javaFiles = Get-ChildItem -Path Src_Game, Tests -Filter *.java -Recurse | ForEach-Object { $_.FullName }
javac -encoding UTF-8 -d out_classes $javaFiles

# 2. Chạy bộ kiểm thử đơn vị (kỳ vọng 15/15 assertions PASS)
java -cp out_classes GameUnitTestSuite

# 3. Khởi chạy ứng dụng PC 2.5D Java (Main -> LobbyPanel / GameWindow)
java -cp out_classes Main
```

---

## 4.6. HƯỚNG DẪN SỬ DỤNG CHI TIẾT TỪNG MÀN HÌNH (12 BƯỚC TRỰC QUAN)

Toàn bộ ảnh chụp trong mục này được ghi lại trực tiếp từ bản dựng thực tế `Survival Heroes 3D — Ruins of Avalon` trên nhánh `main`, minh họa từng bước trải nghiệm khép kín từ lúc mở ứng dụng đến khi giao tranh trên `Map720`.

### Bước 1 — Đăng nhập / Đăng ký Tài khoản (`Login.tscn`)
- **Mục đích**: Xác thực tài khoản người chơi qua **Talo Cloud** (hoặc tự động kích hoạt chế độ Offline cục bộ khi không có mạng) và nạp đồng bộ hồ sơ, tiền tệ, Mạch Aether, Túi đồ.
- **Thao tác thực hiện**:
  1. Nhập tên tài khoản vào ô **`ID`** và mật khẩu vào ô **`MK`** (có thể bấm nút **`HIỆN`** để kiểm tra mật khẩu và tick **`Ghi nhớ mật khẩu`** lưu vào `user://login_prefs.cfg`).
  2. Nhấn nút vàng **`ĐĂNG NHẬP`** để vào Sảnh chờ. Nếu chưa có tài khoản, nhấn **`Đăng ký ngay`** để chuyển form tạo tài khoản mới (hỗ trợ cả luồng **`Quên mật khẩu?`** qua email Talo).
  3. Biểu tượng bánh răng ở góc phải trên mở nhanh bảng Cài đặt (`SettingsOverlay`).

<p align="center">
  <img src="../images/hdsd/01_login.png" alt="Bước 1 - Màn hình Đăng nhập Ruins of Avalon (Login.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.3 (Bước 1): Màn hình Đăng nhập tài khoản Talo Cloud / Offline (`Login.tscn`) với khung 9-slice viền vàng cổ.</i></p>

### Bước 2 — Làm quen Sảnh chờ Chính & Chọn Chế độ Chơi (`Lobby.tscn`)
- **Mục đích**: Trung tâm điều hướng toàn bộ tính năng Meta Game và chọn chế độ thi đấu trước khi tìm trận.
- **Thành phần trên màn hình**:
  - **Góc trái trên**: Khung hồ sơ chiến binh (Cấp độ, Tên hiển thị, nút `RANK`).
  - **Thanh điều hướng bên trái**: 7 nút chức năng chính (`NHÂN VẬT`, `MẠCH AETHER`, `CỬA HÀNG`, `TÚI ĐỒ`, `NHIỆM VỤ`, `SỰ KIỆN`, `TỔ ĐỘI (+)`).
  - **Góc phải trên (`CurrencyTopBarBinder`)**: Hiển thị đồng bộ 3 loại tài nguyên (**Vàng**, **Kim Cương**, **Huy Hiệu**), Hòm thư và Cài đặt.
  - **Trung tâm**: Sân khấu trưng bày nhân vật hệ phái đang chọn (`PHÁP SƯ (MAGE)`).
  - **Góc phải dưới**: Hộp **`— ĐẤU TRƯỜNG CỔ —`** cho phép chuyển đổi 3 chế độ **`ĐƠN` (Solo)**, **`ĐÔI` (Duo)**, **`TỔ ĐỘI` (Squad)** và nút **`BẮT ĐẦU`** để vào hàng đợi ghép trận.

<p align="center">
  <img src="../images/hdsd/02_lobby.png" alt="Bước 2 - Màn hình Sảnh chờ Chính (Lobby.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.4 (Bước 2): Sảnh chờ chính (`Lobby.tscn`) với thanh tiền tệ đồng bộ Talo, 7 nút điều hướng và bộ chọn chế độ ĐƠN / ĐÔI / TỔ ĐỘI.</i></p>

### Bước 3 — Chọn Hệ phái Nhân vật & Xem Bộ Kỹ năng (`HeroSelect.tscn`)
- **Mục đích**: Chọn 1 trong 4 hệ phái chiến đấu, đặt tên chiến binh và nghiên cứu thông số/bộ kỹ năng trước khi xuất trận.
- **Thao tác thực hiện**:
  1. Từ Sảnh chờ nhấn **`NHÂN VẬT`**; bên phải hiển thị 4 thẻ hệ phái: **`CHIẾN BINH (WARRIOR)`**, **`PHÁP SƯ (MAGE)`**, **`SÁT THỦ (ASSASSIN)`**, và **`XẠ THỦ (ARCHER)`**.
  2. Quan sát biểu đồ đa giác 5 trục (`HeroRadarChartView`: `ATK / DEF / DIF / SPD / MAG`) và 4 thanh phân đoạn chỉ số ở khung trái; bấm vào từng ô **`Q / W / E / R`** trong mục **`BỘ KỸ NĂNG`** để đọc mô tả chi tiết từng chiêu thức.
  3. Kéo thả chuột trên bệ đứng trung tâm để xoay quan sát mô hình 3D; nhập tên vào ô **`TÊN NHÂN VẬT`** (hoặc bấm **`NGẪU`** để sinh tên ngẫu nhiên), sau đó bấm **`VÀO GAME`** (hoặc mũi tên quay lại góc trái trên).

<p align="center">
  <img src="../images/hdsd/03_hero_select.png" alt="Bước 3 - Màn hình Chọn Nhân vật 4 hệ phái (HeroSelect.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.5 (Bước 3): Màn hình Chọn Nhân vật (`HeroSelect.tscn`) với biểu đồ Radar 5 trục, mô tả bộ chiêu Q/W/E/R và bệ xoay 3D.</i></p>

### Bước 4 — Khảm Ngọc Cổ ngữ & Lưu Trang Mạch Aether (`AetherCircuit.tscn`)
- **Mục đích**: Tùy biến bảng bổ trợ trước trận (12 ô ngọc + 1 ô Lõi Aether) mang trực tiếp chỉ số cộng thêm vào chiến đấu (`HybridInventory.UseAetherCircuitBonuses`).
- **Thao tác thực hiện**:
  1. Từ Sảnh chờ nhấn **`MẠCH AETHER`**; chọn 1 trong 3 trang cấu hình ở góc trái trên (ví dụ: `Trang 1: Pháp Sư`).
  2. Dùng 4 tab lọc bên trái (`Tất cả`, `Công`, `Phép`, `Thủ`) để duyệt kho **30 loại ngọc** (6 dòng × 5 bậc `I..V`); chọn ngọc và khảm vào 12 ô quanh bia đá cổ ngữ trung tâm, hoặc nhấn vào ô trung tâm để đổi 1 trong 3 Lõi (`Sét Dây Chuyền`, `Hỏa Bạo Nổ`, `Khiên Aether`).
  3. Nhấn **`GHÉP NGỌC`** để hợp thành 2 viên bậc thấp thành 1 viên bậc cao hơn; kiểm tra bảng **`TỔNG THUỘC TÍNH`** bên phải rồi nhấn **`LƯU MẠCH`** để ghi kép xuống đĩa cục bộ và Talo Cloud.

<p align="center">
  <img src="../images/hdsd/04_aether_circuit.png" alt="Bước 4 - Màn hình Mạch Aether khảm ngọc cổ ngữ (AetherCircuit.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.6 (Bước 4): Màn hình Mạch Aether (`AetherCircuit.tscn`) với bia đá 12 ô ngọc, Lõi Sét Dây Chuyền và bảng tính tổng chỉ số chống gian lận.</i></p>

### Bước 5 — Mua sắm tại Cửa hàng & Chợ Đấu giá (`ShopMarket.tscn`)
- **Mục đích**: Trao đổi tài nguyên (Vàng, Kim Cương, Huy Hiệu) lấy bình thuốc, bùa chiến thuật, ngọc Aether bậc cao hoặc mở Rương Huyền Thoại.
- **Thao tác thực hiện**:
  1. Từ Sảnh chờ nhấn **`CỬA HÀNG`**; chuyển đổi qua 4 tab chính ở phía trên: **`CỬA HÀNG`** (6 mặt hàng tiêu chuẩn + gói nổi bật `RƯƠNG HUYỀN THOẠI -30%`), **`CHỢ ĐẤU GIÁ`** (mua bán & đăng bán ngọc P2P với người chơi khác), **`RƯƠNG BÍ ẨN`**, và **`ĐỔI HUY HIỆU`**.
  2. Nhấn **`MUA`** hoặc **`MỞ NGAY`**; số dư trên thanh tiền tệ góc phải trên lập tức cập nhật và đồng bộ qua `TaloService.TryAdjustCurrencyAndSync`, vật phẩm mới tự động chuyển vào Túi đồ hoặc Kho Ngọc.

<p align="center">
  <img src="../images/hdsd/05_shop_market.png" alt="Bước 5 - Màn hình Cửa hàng và Chợ đấu giá (ShopMarket.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.7 (Bước 5): Màn hình Cửa hàng & Chợ (`ShopMarket.tscn`) với 4 tab chức năng và gói ưu đãi Rương Huyền Thoại.</i></p>

### Bước 6 — Quản lý Túi đồ Meta & Chuẩn bị Đai Tiếp tế 3 Ô (`Inventory.tscn`)
- **Mục đích**: Kiểm kê vật phẩm, mở rương thưởng và lắp tối đa 3 vật phẩm hỗ trợ vào **Đai tiếp tế mang vào trận** theo đúng cơ chế *Đấu trường Công bằng* (Giáp & Vũ khí vẫn nhặt/nâng cấp công bằng trong trận).
- **Thao tác thực hiện**:
  1. Từ Sảnh chờ nhấn **`TÚI ĐỒ`**; dùng 5 tab lọc bên phải (`Tất cả`, `Thuốc`, `Chiến thuật`, `Ngọc Aether`, `Rương`) để chọn vật phẩm.
  2. Xem thông số ở bảng chi tiết góc phải dưới: nhấn **`GẮN VÀO ĐAI`** / **`THÁO KHỎI ĐAI`** để sắp xếp 3 ô tiếp tế `[F]`, `[G]`, `[C]` ở góc trái dưới (vật phẩm chỉ tiêu hao khi bấm dùng trong trận, chưa dùng được giữ lại), hoặc nhấn **`BÁN`** để thu hồi Vàng.

<p align="center">
  <img src="../images/hdsd/06_inventory_meta.png" alt="Bước 6 - Màn hình Túi đồ và Đai tiếp tế 3 ô (Inventory.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.8 (Bước 6): Màn hình Túi đồ & Đai tiếp tế (`Inventory.tscn`) quản lý kho 5 danh mục và 3 ô Đai tiếp tế [F] / [G] / [C].</i></p>

### Bước 7 — Ghép trận Pha 1: Hàng đợi Tìm trận Không chặn Thao tác (`MatchmakingOverlay`)
- **Mục đích**: Ghép đủ `12` chiến binh cho bản đồ Tàn Tích Avalon `720×720m` mà không làm đóng băng giao diện Sảnh.
- **Thao tác thực hiện**: Quay lại `Lobby.tscn`, chọn chế độ mong muốn (`ĐƠN` / `ĐÔI` / `TỔ ĐỘI`) rồi nhấn **`BẮT ĐẦU`**. Thanh nổi ở mép trên lập tức hiển thị **`ĐANG TÌM TRẬN • ĐẤU TRƯỜNG CỔ • Thời gian chờ • Đã ghép: X / 12 chiến binh`**. Người chơi có thể nhấn **`HỦY`** (hoặc **`HỦY TÌM TRẬN`** ở góc phải dưới) bất kỳ lúc nào để rời hàng đợi.

<p align="center">
  <img src="../images/hdsd/07_matchmaking_searching.png" alt="Bước 7 - Ghép trận Pha 1: Thanh trạng thái Đang tìm trận" width="88%"/>
</p>
<p align="center"><i>Hình 4.9 (Bước 7): Ghép trận Pha 1 (`QueueState.Searching`) — thanh trạng thái nổi phía trên không chặn thao tác Sảnh.</i></p>

### Bước 8 — Ghép trận Pha 2: Xác nhận `12/12` Chiến binh (`MatchmakingOverlay`)
- **Mục đích**: Đảm bảo tất cả chiến binh đều đang sẵn sàng trước khi nạp cảnh 3D nặng.
- **Thao tác thực hiện**: Khi đủ `12/12` người, cửa sổ modal viền vàng **`ĐÃ TÌM THẤY TRẬN ĐẤU!`** xuất hiện với 12 ô trạng thái (`BẠN`, `#2..#12`) và thanh đếm ngược **`10 giây`**. Nhấn nút vàng **`SẴN SÀNG`** để xác nhận bước vào màn hình tải (hoặc **`TỪ CHỐI`** để hủy trận và quay về Sảnh).

<p align="center">
  <img src="../images/hdsd/08_matchmaking_found.png" alt="Bước 8 - Ghép trận Pha 2: Popup 12 ô Sẵn sàng và đếm ngược 10 giây" width="88%"/>
</p>
<p align="center"><i>Hình 4.10 (Bước 8): Ghép trận Pha 2 (`QueueState.MatchFound`) — popup 9-slice 12 ô sẵn sàng kèm thanh đếm ngược 10 giây.</i></p>

### Bước 9 — Màn hình Tải Bản đồ Bất đồng bộ (`LoadingScreen.tscn`)
- **Mục đích**: Nạp tài nguyên 3D của `PlaytestMap720.tscn` trên luồng nền (`ResourceLoader.LoadThreadedRequest`) giúp cửa sổ không bị đơ ("Not Responding"), đồng thời cung cấp mẹo chiến thuật cho người chơi mới.
- **Quan sát trên màn hình**: Tiêu đề **`TÀN TÍCH AVALON • 720M`** kèm tóm tắt chế độ & hệ phái ở phía trên; thanh tiến trình vàng ánh kim hiển thị phần trăm (`0% → 100%`) từng giai đoạn dựng địa hình và xoay vòng 8 mẹo sinh tồn (núp bụi cỏ, ẩn mái nhà, đổi vũ khí, chạy Vòng Bo Aether, lướt `Space` né chiêu).

<p align="center">
  <img src="../images/hdsd/09_loading_screen.png" alt="Bước 9 - Màn hình tải bản đồ bất đồng bộ (LoadingScreen.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.11 (Bước 9): Màn hình tải bản đồ bất đồng bộ (`LoadingScreen.tscn`) hiển thị tiến độ dựng Map720 và mẹo sinh tồn.</i></p>

### Bước 10 — Chiến đấu trên Đấu trường Map720 & Làm chủ HUD Zero-Stop (`PlaytestMap720.tscn`)
- **Mục đích**: Sinh tồn trước 11 đối thủ, thu thập vàng từ quái rừng / rương / hòm xác, nâng cấp nhanh 4 ô trang bị và trụ vững trong Vòng Bo cuối cùng.
- **Hướng dẫn đọc 6 cụm HUD thực tế**:
  1. **Góc trái trên**: Chỉ số độ trễ/FPS, **Minimap** trực tiếp và nút **`[M] Map`** (cùng thẻ máu đồng đội khi chơi Đôi/Tổ đội).
  2. **Giữa trên**: Bảng trạng thái Vòng Bo (**`Safe area shrinks in [00:xx]`**, **`[12] Players Remaining`**, `Circle #1..#5`, `Kills`).
  3. **Góc phải trên**: Cụm tiện ích nhanh (`Ping`, `[I]` Thống kê, `[Tab]` Túi đồ trong trận, `[M]` Bản đồ, `[ESC]` Cài đặt/Rời trận).
  4. **Góc trái dưới — Lưới 2×2 Zero-Stop (`[F1..F4]`)**: 4 thẻ **`[F1] VŨ KHÍ`**, **`[F2] GIÁP`**, **`[F3] GIÀY`**, **`[F4] PHỤ KIỆN`**. Khi đủ vàng (`+400G`), chỉ cần **nhấn nhanh `F1..F4`** ngay khi đang chạy để mua phôi T1 hoặc nâng cấp thẳng T2→T5; **nhấn giữ `0.40s` hoặc click phải** để mở thẻ chuyển nhánh khắc chế.
  5. **Giữa dưới — Thanh Dragon-Wing HUD**: Cầu máu/năng lượng (`HpMpOrbView`), cấp độ, số vàng hiện có, 6 ô vật phẩm dùng nhanh **`[1..6]`**, 3 ô kỹ năng **`[Q][E][R]`**, lướt **`DASH [Space]`**, đánh thường **`ATK [LMB]`** và di chuyển **`MOVE [RMB]`**.
  6. **Góc phải dưới (Khối QA/Kiểm thử nhanh)**: 3 nút **`+1000G`**, **`Thính Đỏ`**, **`Hòm Xác`** cho phép giảng viên và sinh viên kiểm chứng tức thì luồng mua/nâng cấp trang bị T1→T6 và khóa chống rửa đồ DeathBox trong buổi bảo vệ.

<p align="center">
  <img src="../images/hdsd/10_gameplay_map720_hud.png" alt="Bước 10 - Đấu trường Map720 và HUD Zero-Stop (PlaytestMap720.tscn)" width="88%"/>
</p>
<p align="center"><i>Hình 4.12 (Bước 10): Đấu trường 3D `PlaytestMap720.tscn` với cụm HUD Dragon-Wing, 4 thẻ nâng cấp Zero-Stop [F1..F4], Minimap và cụm kiểm thử nhanh.</i></p>

### Bước 11 — Sử dụng Bản đồ Chiến thuật Toàn cảnh `[M]` (`TacticalMapOverlay`)
- **Mục đích**: Quan sát toàn bộ chiến trường `720×720m` để hoạch định lộ trình chạy bo, săn Hòm Thính Đỏ và tránh ổ phục kích.
- **Thao tác thực hiện**:
  1. Nhấn **`[M]`** trong trận để mở toàn màn hình **`[M] TACTICAL MAP`** với hệ tọa độ lưới `A–H × 1–8` và đủ **22 địa danh tiếng Việt** (từ *Nhà Giam*, *Quảng Trường Trung Tâm*, *Giáo Đường Huyết Sắc*, *Tàng Kim Trấn* đến *Thần Điện Hắc Ám*).
  2. Dùng phím **`[+]` / `[-]`** để thu phóng, **kéo chuột trái** để lia bản đồ, nhấn **`[R]`** để đưa tâm về vị trí hiện tại, và **click chuột phải hoặc nhấn `[F]`** để đặt điểm đánh dấu chiến thuật (`Ping`).
  3. Nhấn **`[M]`** hoặc **`[ESC]`** để đóng bản đồ và lập tức trở lại chiến đấu.

<p align="center">
  <img src="../images/hdsd/11_gameplay_tactical_map.png" alt="Bước 11 - Bản đồ chiến thuật toàn cảnh [M] với 22 địa danh" width="88%"/>
</p>
<p align="center"><i>Hình 4.13 (Bước 11): Bản đồ chiến thuật toàn cảnh `[M]` (`TacticalMapOverlay`) hiển thị 22 địa danh, vòng bo hiện tại/kế tiếp, tổ đội và chú giải.</i></p>

### Bước 12 — Kích hoạt Chế độ Tối ưu Máy yếu `UltraLowPotato [F8]`
- **Mục đích**: Chuyển đổi nóng cấu hình đồ họa ngay giữa trận đấu để tối đa hóa FPS trên laptop mỏng nhẹ hoặc máy dùng card onboard `Intel(R) UHD Graphics`.
- **Thao tác thực hiện**: Trong trận đấu, nhấn phím **`[F8]`** để xoay vòng qua 3 cấu hình: **`LowIntelUhd` (Mặc định) → `High` → `UltraLowPotato` (Siêu Nhẹ)**. Khi chuyển sang chế độ Siêu Nhẹ, thanh Toast viền vàng lập tức xác nhận: **`Đồ họa [F8]: Siêu Nhẹ (UltraLowPotato — Tắt bóng động + BlobShadow + 3D 78%)`**, tắt bóng đổ động nặng, thay bằng bóng tròn dưới chân nhân vật, hạ tỷ lệ dựng 3D còn `78%` nhưng vẫn giữ toàn bộ chữ và biểu tượng HUD sắc nét `100%`.

<p align="center">
  <img src="../images/hdsd/12_gameplay_f8_ultralow.png" alt="Bước 12 - Chế độ tối ưu máy yếu UltraLowPotato kích hoạt bằng phím [F8]" width="88%"/>
</p>
<p align="center"><i>Hình 4.14 (Bước 12): Kích hoạt nóng chế độ Siêu Nhẹ `UltraLowPotato [F8]` với thông báo Toast xác nhận trực tiếp trong trận.</i></p>

---

## 4.7. BẢNG TỔNG HỢP PHÍM TẮT, ĐIỀU KHIỂN VÀ XỬ LÝ SỰ CỐ (TROUBLESHOOTING)

### 4.7.1. Bảng Tổng hợp Phím tắt & Điều khiển Đầy đủ

| Nhóm chức năng | Phím / Chuột | Hành động trong chương trình | Ngữ cảnh áp dụng |
|:---|:---|:---|:---|
| **Di chuyển** | `W / A / S / D` | Di chuyển nhân vật theo 8 hướng trên mặt phẳng XZ | `PlaytestMap720` & GĐ1 Java |
| | `Chuột phải (RMB)` | Di chuyển theo điểm click (Click-to-Move chuẩn MOBA) | `PlaytestMap720` & GĐ1 Java |
| | `Giữ Shift` | Chạy nhanh (Sprint `8.4 m/s`) | `PlaytestMap720` |
| | `Space` | Lướt né chiêu (Dash `26 m/s`, thời gian `0.16s`, hồi `0.90s`) | `PlaytestMap720` |
| **Chiến đấu** | `Chuột trái (LMB)` | Đánh thường (nhấn hoặc giữ liên tục, hỗ trợ bạo kích `1.75×`) | `PlaytestMap720` |
| | `Q` | Thi triển Kỹ năng 1 (`18 MP`, CD cơ bản `4.5s`) | `PlaytestMap720` & GĐ1 Java |
| | `E` | Thi triển Kỹ năng 2 (`22 MP`, CD cơ bản `7.5s`) | `PlaytestMap720` & GĐ1 Java |
| | `R` | Thi triển Tuyệt chiêu Ultimate (`35 MP`, CD cơ bản `14.0s`) | `PlaytestMap720` & GĐ1 Java |
| **Trang bị Zero-Stop & Vật phẩm** | `F1 / F2 / F3 / F4` *(nhấn nhanh)* | Mua phôi T1 (`400G`) hoặc nâng cấp thẳng Vũ Khí / Giáp / Giày / Phụ Kiện không cần dừng di chuyển | `HybridZeroStopOverlay` |
| | `F1..F4` *(giữ `0.40s` / RMB trên thẻ)* | Xem chi tiết chỉ số & chuyển nhánh trang bị (`SwitchBranch`) | `HybridZeroStopOverlay` |
| | `1 .. 6` *(ô Hotbar HUD)* | Kích hoạt vật phẩm tiêu hao (Cuộn Hồi Máu, Cuộn Tốc Hành, Khiên Chiến Thuật, Thuốc Ngụy Trang) | `ArenaHud` |
| **Bản đồ & Lớp phủ HUD** | `M` | Bật / tắt Bản đồ Chiến thuật toàn cảnh (`TacticalMapOverlay`) | Trong trận `PlaytestMap720` |
| | `+ / - / F / R` *(khi mở `[M]`)* | Phóng to / Thu nhỏ / Đặt Ping / Đưa tâm về nhân vật | `TacticalMapOverlay` |
| | `Tab` | Mở / đóng Túi đồ & Trang bị trong trận (`InGameInventoryOverlay`) | Trong trận `PlaytestMap720` |
| | `I` hoặc `X` | Mở / đóng Bảng Thống kê trận đấu (`MatchStatisticsOverlay`) | Trong trận `PlaytestMap720` |
| | `ESC` | Đóng lớp phủ đang mở, hoặc bật `SettingsOverlay` (Cài đặt / Rời trận) | Mọi màn hình |
| **Đồ họa & Camera** | `F8` | Chuyển nóng cấu hình đồ họa: `LowIntelUhd ↔ High ↔ UltraLowPotato` | `ArenaHudHost` |
| | `V` *(GĐ1 Java)* | Chuyển mượt 3 góc nhìn `Camera2D` (MOBA 2.5D / Low / 2D Classic) | GĐ1 `Src_Game/` |
| **Kiểm thử nhanh (Playtest / QA)** | `Phím số 1..6` *(trên `Map720PlaytestController`)* | Dịch chuyển nhanh kiểm tra 6 vùng POI trên `Map720` | Chế độ Playtest Map720 |
| | Nút `+1000G` / `Thính Đỏ` / `Hòm Xác` | Cộng vàng test nâng đồ, thả Hòm Thính T6, tạo Hòm Xác test chống Swap-Laundering | Góc phải dưới `ArenaHud` |

### 4.7.2. Xử lý Sự cố Thường gặp (Troubleshooting)

| Sự cố có thể gặp | Nguyên nhân phổ biến | Cách khắc phục nhanh |
|:---|:---|:---|
| **1. Chạy `Chay_Game_Full.bat` báo `[LOI] Khong tim thay Godot`** | Máy khác cài `Godot 4.7.2 Mono` ở ổ đĩa hoặc thư mục khác đường dẫn mặc định. | Mở `SurvivalHeroes_Godot\launchers\Chay_Game_Full.bat` bằng Notepad, sửa dòng `set "GODOT_EXE=..."` trỏ đúng tới tệp `Godot_v4.7.2-stable_mono_win64.exe` trên máy rồi lưu lại. |
| **2. Godot báo lỗi biên dịch C# hoặc không nhận `.NET`** | Máy chưa cài `.NET 8.0 SDK` hoặc mở nhầm bản Godot Standard (không có chữ `mono`). | Tải đúng bản **Godot 4.7.2 `.NET` (Mono)** và cài đặt **`.NET 8.0 SDK`**, sau đó chạy `dotnet build SurvivalHeroesFresh.csproj` để xác nhận `0 Error(s)`. |
| **3. Không có Internet khi bấm `ĐĂNG NHẬP`** | Không thể kết nối máy chủ Talo Cloud hoặc chưa nhập Access Key. | Hệ thống **đã hỗ trợ tự động Offline Fallback**: chỉ cần nhập bất kỳ tên tài khoản nào (ví dụ `KNHHA`) và nhấn `ĐĂNG NHẬP`, `TaloService` tự chuyển sang phiên cục bộ và vẫn cho phép chơi đủ 100% tính năng. |
| **4. FPS thấp hoặc quạt laptop quay mạnh khi vào `Map720`** | Máy chạy card onboard Intel UHD đang ở mức `High` hoặc mở nhiều ứng dụng nền. | Nhấn phím **`[F8]`** ngay trong trận để chuyển sang **`UltraLowPotato`** (tắt bóng động, 3D Render Scale `78%`, giữ nguyên độ nét 2D HUD) — giúp FPS tăng vọt rõ rệt. |
| **5. Muốn kiểm tra nhanh đồ T5/T6 và Hòm Xác trong buổi demo** | Thời gian trình bày ngắn, không kịp farm đủ vàng và chờ Hòm Thính tự rơi. | Bấm trực tiếp 3 nút QA ở góc phải dưới màn hình trận đấu: **`+1000G`** để nâng thử chuỗi `F1..F4`, **`Thính Đỏ`** để gọi Hòm Thính T6, và **`Hòm Xác`** để kiểm chứng khóa chống rửa đồ DeathBox. |
| **6. Biên dịch Java GĐ1 báo lỗi tiếng Việt hoặc không tìm thấy `javac`** | Terminal thiếu cờ UTF-8 hoặc chưa cấu hình biến môi trường `JAVA_HOME`. | Chạy đúng cờ `javac -encoding UTF-8 -d out_classes ...` và xác minh `java -version` đã hiển thị JDK 17 trở lên. |

---

## 4.8. TỔNG KẾT CHƯƠNG 4

Chương 4 đã trình bày đầy đủ cả hai mặt kỹ thuật và vận hành theo đúng yêu cầu đề cương học phần: (1) chứng minh trực tiếp **4 trụ cột OOP** và kiến trúc cài đặt thực tế trên `10,210` dòng mã Java/Android cùng `32,836` dòng mã Godot 4.7.2 C#/GDScript + `Talo Cloud` + `74` vật phẩm JSON + `6` kỹ thuật tối ưu `UltraLowPotato [F8]`, đi kèm **5 ca "vỡ trận → giải cứu"** chân thực; và (2) cung cấp trọn bộ **Hướng dẫn Cài đặt & Sử dụng 12 bước trực quan có ảnh chụp thật**, bảng phím tắt đầy đủ và sổ tay xử lý sự cố. Các kết quả kiểm thử tự động, đo đạc băng thông mạng và thực nghiệm tối ưu hiệu năng sẽ được chứng minh định lượng ở **Chương 5**.
