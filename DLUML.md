# DLUML — Dữ Liệu Tổng Hợp Để Vẽ Biểu Đồ UML (Survival Heroes 3D — Godot 4.7.2 Mono)

> Tài liệu này trích xuất trực tiếp từ mã nguồn thực tế trong `SurvivalHeroes_Godot/` (sau khi gỡ bỏ hệ thống `MainArena` cũ và tối ưu hiệu năng Map 720), cung cấp đầy đủ dữ liệu chuẩn UML 2.5 để vẽ các biểu đồ: **Package, Use Case, Class, Sequence, Activity, State Machine, Component, Deployment** và **Design Patterns** trên StarUML / Draw.io / PlantUML / Mermaid / Enterprise Architect.

---

## 1. TỔNG QUAN HỆ THỐNG & PACKAGE DIAGRAM

### 1.1. Thông tin nền tảng
* **Tên dự án:** Survival Heroes 3D (`SurvivalHeroesFresh.csproj`)
* **Engine & Runtime:** Godot `4.7.2-stable-mono` + `.NET 8.0` (C#) + GDScript + OpenGL 3.3 Compatibility (`gl_compatibility`) + Jolt Physics 3D
* **Scene khởi chạy chính (`project.godot`):** `res://scenes/ui/Login.tscn`
* **Autoloads toàn cục:**
  1. `GodotPhotonService` (`scripts/network/PhotonBridge/GodotPhotonService.cs`)
  2. `Talo` (`addons/talo` — Talo Godot Plugin)
  3. `TaloService` (`scripts/services/TaloService.cs`)

### 1.2. Cấu trúc Package / Namespace & Quan hệ phụ thuộc (`<<import>>` / `..>`)

| Package / Namespace | Thư mục mã nguồn | Vai trò chính | Phụ thuộc vào |
| --- | --- | --- | --- |
| `Godot3DArena.Core` | `scripts/core/Meta/` | Trạng thái Meta-game (Profile, HeroSelect, AetherCircuit, Inventory, ShopMarket, Settings, MatchTelemetry) & lưu trữ JSON cục bộ | `Godot` |
| `Godot3DArena.Core.Hybrid` | `scripts/core/Hybrid/` | CSDL trang bị Hybrid (`hybrid_items.json`), kho đồ trong trận, nhánh nâng cấp & công thức chỉ số/sát thương | `Godot`, `Godot3DArena.Core` |
| `Godot3DArena.Gameplay.Hybrid` | `scripts/gameplay/Hybrid/` | Điều phối trận đấu Battle Royale Map 720, chiến đấu, AI Bot/Quái, đạn/AoE, vòng bo, rương phá hủy, loot, ẩn thân bụi cỏ | `Godot`, `Godot3DArena.Core`, `Godot3DArena.Core.Hybrid` |
| `Godot3DArena.Services` | `scripts/services/` | Giao diện backend `ITaloBackendService`, dịch vụ `TaloService`, đồng bộ `CloudSaveCoordinator` & bridge GDScript sang Talo plugin | `Godot`, `Godot3DArena.Core`, `Talo Addon` |
| `Godot3DArena.UI` | `scripts/ui/` & `scripts/ui/hud/` | Toàn bộ màn hình Meta UI (Login, Lobby, HeroSelect, AetherCircuit, ShopMarket, Inventory, Settings) và In-Game HUD (Minimap, TacticalMap, Zero-Stop, Inventory, MatchStats) | `Godot`, `Godot3DArena.Core`, `Godot3DArena.Core.Hybrid`, `Godot3DArena.Gameplay.Hybrid`, `Godot3DArena.Services` |
| `GDScript.WorldAndPlaytest` | `scripts/playtest/`, `scripts/gameplay/Hero/`, `scripts/gameplay/World/`, `scripts/map_builder/` | Điều khiển nhân vật/camera MOBA (`Map720PlaytestController`), animation 3D (`MaleRoverVisual`), cắt mái nhà (`BuildingPrefabController`), công cụ dựng map (`MapBuilder720`) | `Godot` (`Node3D`, `CharacterBody3D`, `Camera3D`, `AnimationPlayer`) |
| `Photon.Pun.GodotBridge` | `scripts/network/PhotonBridge/` + `PhotonRealtime/` | Hạ tầng mạng Photon Cloud / Loopback (Autoload sẵn sàng mở rộng Multiplayer) | `Godot`, `Photon3Unity3D.dll`, `Photon.Realtime` |

```mermaid
flowchart TB
    UI["Godot3DArena.UI\n(Screens + In-Game HUD)"]
    GP["Godot3DArena.Gameplay.Hybrid\n(Director, Bots, Stealth, Zone, Loot)"]
    GD["GDScript Controllers\n(Map720Playtest, MaleRoverVisual, BuildingPrefab)"]
    SRV["Godot3DArena.Services\n(ITaloBackendService, TaloService, CloudSave)"]
    HYB["Godot3DArena.Core.Hybrid\n(HybridInventory, HybridItemDatabase)"]
    META["Godot3DArena.Core\n(Meta States, MatchTelemetry, LocalJsonStorage)"]
    NET["Photon.Pun.GodotBridge\n(GodotPhotonService Autoload)"]

    UI --> GP
    UI --> SRV
    UI --> HYB
    UI --> META
    UI -.-> GD
    GP --> HYB
    GP --> META
    GP -.-> GD
    SRV --> META
    HYB --> META
```

---

## 2. USE CASE DIAGRAM — TÁC NHÂN & DANH SÁCH USE CASE

### 2.1. Actors (Tác nhân)
1. **Người chơi (`Player`)** — Tác nhân chính tương tác qua màn hình Login, Lobby, HeroSelect, AetherCircuit, Shop, Inventory và trận đấu Map 720.
2. **AI Bot & Quái Rừng (`AI Combatant / Jungle Monster`)** — Tác nhân hệ thống tự động di chuyển, chạy bo, đánh rương, nhặt đồ, nâng cấp trang bị và giao tranh.
3. **Talo Cloud Backend (`Talo Service`)** — Hệ thống ngoài xử lý xác thực tài khoản, lưu trữ đám mây (Aether/Inventory/Profile) và ghi nhận sự kiện (Analytics).
4. **Hệ thống lưu trữ cục bộ (`Local Storage - user://`)** — Hệ thống ngoài lưu file JSON fallback khi offline.

### 2.2. Danh sách Use Cases theo phân hệ

| Phân hệ                       | Mã UC | Tên Use Case                                                               | Actor                | Quan hệ (`<<include>>` / `<<extend>>`)                       |
| ----------------------------- | ----- | -------------------------------------------------------------------------- | -------------------- | ------------------------------------------------------------ |
| **Xác thực & Tài khoản**      | UC01  | Đăng nhập tài khoản                                                        | Player, Talo         | `<<include>>` UC04 (Tải dữ liệu Cloud/Local)                 |
|                               | UC02  | Đăng ký tài khoản mới                                                      | Player, Talo         | `<<extend>>` UC01                                            |
|                               | UC03  | Quên mật khẩu / Đặt lại mật khẩu                                           | Player, Talo         | `<<extend>>` UC01                                            |
|                               | UC04  | Đồng bộ hồ sơ & dữ liệu lưu (Cloud/Local)                                  | Talo, LocalStorage   | Được `<<include>>` bởi UC01, UC07, UC09                      |
|                               | UC05  | Đăng xuất / Đổi chế độ điều khiển (Cài đặt)                                | Player, Talo         | —                                                            |
| **Sảnh & Chuẩn bị (Meta)**    | UC06  | Chọn chế độ chơi (Solo / Duo / Squad)                                      | Player               | —                                                            |
|                               | UC07  | Chọn lớp nhân vật & đặt tên tướng (Warrior/Mage/Assassin/Archer)           | Player, LocalStorage | `<<include>>` Xem trước mô hình 3D & Biểu đồ Radar           |
|                               | UC08  | Quản lý Mạch Aether (lắp/tháo/ghép ngọc, đổi lõi, lưu trang)               | Player, Talo         | `<<include>>` UC04                                           |
|                               | UC09  | Quản lý Kho đồ Meta & Gắn thắt lưng (`[F][G][C]`)                          | Player, Talo         | `<<include>>` UC04                                           |
|                               | UC10  | Mua vật phẩm / Mở rương bí ẩn / Đổi Token / Đấu giá (ShopMarket)           | Player, Talo         | `<<include>>` Cập nhật tiền tệ (`Gold/Diamond/Token`)        |
| **Trận đấu Sinh tồn Map 720** | UC11  | Vào trận & Di chuyển (WASD / Chuột phải / Chạy nhanh / Lướt `[Space]`)     | Player               | `<<extend>>` Tự động cắt mái nhà khi vào trong nhà           |
|                               | UC12  | Tấn công cơ bản (`LMB`) & Tung 3 kỹ năng lớp (`Q / E / R`)                 | Player, AI           | `<<include>>` Tạo đạn/AoE & Tính sát thương giảm giáp        |
|                               | UC13  | Ẩn thân trong bụi cỏ xanh đậm (Stealth)                                    | Player, AI           | `<<extend>>` Bị lộ khi chung bụi (≤24m) hoặc bắn từ bụi (3s) |
|                               | UC14  | Phá rương/thùng gỗ & Nhặt vật phẩm / Hòm thính đỏ / Hòm xác                | Player, AI           | `<<extend>>` Phân giải đồ thừa lấy vàng (`Salvage`)          |
|                               | UC15  | Nâng cấp / Đổi nhánh trang bị Zero-Stop (`F1–F4`)                          | Player, AI           | `<<include>>` Tính lại chỉ số & kích hoạt Nội tại (Passives) |
|                               | UC16  | Sử dụng vật phẩm tiêu hao trên thanh phím tắt (`1–6`)                      | Player               | —                                                            |
|                               | UC17  | Xem Minimap, Bản đồ chiến thuật (`M`), đặt Ping & xem Thống kê (`I`/`Tab`) | Player               | —                                                            |
|                               | UC18  | Sinh tồn trong Vòng bo thu hẹp & Kết thúc trận (Victory / Defeat)          | Player, AI           | `<<include>>` Ghi nhận bảng xếp hạng & lịch sử trận          |

---

## 3. CLASS DIAGRAM — DỮ LIỆU CHI TIẾT TỪNG LỚP, GIAO DIỆN, ENUM & QUAN HỆ

> Quy ước ký hiệu UML: `+` public, `-` private, `#` protected, `<<interface>>`, `<<abstract>>`, `<<static>>`, `<<singleton>>`, `<<enum>>`, `<<record>>`, `<<struct>>`, `<<gdscript>>`.

### 3.1. Bảng toàn bộ Enums & Value Objects / Records

#### A. Enums (`<<enum>>`)
| Enum | Namespace | Giá trị |
| --- | --- | --- |
| `HeroClassType` | `Godot3DArena.Core` | `Warrior`, `Mage`, `Assassin`, `Archer` |
| `MatchMode` | `Godot3DArena.Core` | `Solo` (1), `Duo` (2), `Squad` (4) |
| `MovementControlMode` | `Godot3DArena.Core` | `Mouse`, `Keyboard` |
| `GraphicsQualityPreset` | `Godot3DArena.Core` | `Low` (`72% 3D`, tắt bóng), `Medium` (`85% 3D`, bóng 42m), `High` (`100% 3D`, bóng 58m) |
| `CurrencyType` | `Godot3DArena.Core` | `Gold`, `Diamond`, `Token` |
| `ItemRarity` | `Godot3DArena.Core` | `Common`, `Uncommon`, `Rare`, `Epic`, `Legendary` |
| `AetherGemBranch` | `Godot3DArena.Core` | `Attack`, `Magic`, `Defense` |
| `InventoryCategory` | `Godot3DArena.Core` | `All`, `Potion`, `Tactical`, `AetherGem`, `Chest` |
| `ShopTabType` | `Godot3DArena.Core` | `Shop`, `AuctionMarket`, `MysteryChest`, `TokenExchange` |
| `MatchLogCategory` | `Godot3DArena.Core` | `All`, `Eliminations`, `Squad`, `System` |
| `RadarBlipKind` | `Godot3DArena.Core` | `Chest`, `DeathBox`, `Airdrop`, `Monster`, `Enemy` |
| `HiddenItemTag` | `Godot3DArena.Core` | `None=0`, `Consumable=1`, `Material=2`, `Equipment=4` (`[Flags]`) |
| `CombatantVisibilityMode` | `Godot3DArena.Gameplay.Hybrid` | `Hidden=0`, `SemiTransparent=1`, `VisibleSolid=2` |
| `DestructiblePropKind` | `Godot3DArena.Gameplay.Hybrid` | `WoodenCrate=0`, `WoodenBarrel=1`, `IronChest=2`, `GoldenChest=3`, `WoodenBarricade=4` |
| `HybridLootSourceType` | `Godot3DArena.Gameplay.Hybrid` | `Ground=0`, `Chest=1`, `Airdrop=2`, `DeathBox=3` |
| `RpcTarget` | `Photon.Pun` | `All`, `Others`, `MasterClient`, `AllBuffered`, `OthersBuffered`, `AllViaServer`, `AllBufferedViaServer` |
| `ViewSynchronization` | `Photon.Pun` | `Off`, `ReliableDeltaCompressed`, `Unreliable`, `UnreliableOnChange` |
| `OwnershipOption` | `Photon.Pun` | `Fixed`, `Takeover`, `Request` |
| `ConnectMethod` | `Photon.Pun` | `NotCalled`, `ConnectToMaster`, `ConnectToRegion`, `ConnectToBest` |

#### B. Value Objects / Records / Structs (`<<record>>` / `<<struct>>`)
* `AuthActionResult(bool Success, string Message, bool VerificationRequired)`
* `StealthVisualStatus(bool IsInBush, bool IsConcealed, bool IsRevealedByEnemyInSameBush, bool IsRevealedByCombatHit)` + `IsRevealed`
* `RadarBlipSnapshot(Vector3 WorldPos, RadarBlipKind Kind)`
* `MatchLogEntry(...)`
* `HeroSkillDefinition(...)`, `HeroClassDefinition(...)`
* `AetherGemDefinition(...)`, `AetherCoreDefinition(...)`, `AetherTotalStats(...)`
* `InventoryItemDefinition(...)`, `ShopOfferDefinition(...)`
* `ShortTagInfo(string Tag, Color Color)`
* `PhotonMessageInfo(Player Sender, int timestamp, GodotPhotonView PhotonView)`

---

### 3.2. Module 1 — Meta & State (`Godot3DArena.Core`)

#### `PlayerProfileState` `<<singleton>>`
* **Attributes:**
  * `+ {static} Instance : PlayerProfileState`
  * `+ Identifier : string`
  * `+ DisplayName : string`
  * `+ Level : int`
  * `+ ExpPercent : float`
  * `+ Gold : int`, `+ Diamonds : int`, `+ Tokens : int`
  * `+ IsOnlineSynced : bool`, `+ SyncStatusText : string`
* **Events:** `+ ProfileChanged : Action`
* **Methods:** `+ ApplyProfile(...)`, `+ SetDisplayName(string)`, `+ SetSyncStatus(bool, string)`, `+ AddCurrency(CurrencyType, int) : bool`, `+ GrantMatchRewards(int, int, float) : MatchRewardSummary`, `+ ResetLevelProgress()`, `+ {static} FormatAmount(int) : string`

#### `GameSettings` `<<singleton>>`
* **Attributes:** `+ {static} Instance : GameSettings`, `+ MovementMode : MovementControlMode`, `+ SelectedMatchMode : MatchMode`, `+ GraphicsQuality : GraphicsQualityPreset`
* **Events:** `+ MovementModeChanged : Action<MovementControlMode>`, `+ MatchModeChanged : Action<MatchMode>`, `+ GraphicsQualityChanged : Action<GraphicsQualityPreset>`
* **Methods:** `+ ApplyGraphicsToTree(SceneTree)` (áp dụng tức thì `Scaling3DScale`, bóng đổ `DirectionalLight3D` & tầm nhìn `Camera3D`, tự lưu vào `user://game_settings_local.json`)

#### `HeroSelectState` `<<singleton>>`
* **Attributes:** `+ {static} Instance : HeroSelectState`, `+ Catalog : IReadOnlyList<HeroClassDefinition>`, `+ SelectedClass : HeroClassType`, `+ CharacterName : string`, `+ CurrentHero : HeroClassDefinition`
* **Events:** `+ SelectionChanged : Action`
* **Methods:** `+ SelectClass(HeroClassType)`, `+ SetCharacterName(string)`, `+ GenerateRandomName() : string`, `+ SaveToDisk()`, `+ SerializeToJson() : string`, `+ TryLoadFromJson(string) : bool`

#### `AetherCircuitState` `<<singleton>>`
* **Attributes:** `+ {static} Instance : AetherCircuitState`, `+ GemCatalog : IReadOnlyList<AetherGemDefinition>`, `+ CoreCatalog : IReadOnlyList<AetherCoreDefinition>`, `+ ActivePageIndex : int`, `+ PageCount : int`, `- _savedPages : List<AetherPageData>`
* **Events:** `+ StateReloaded : Action`
* **Methods:** `+ GetWorkingCopy(int) : AetherPageData`, `+ TryEquipGem(...) : bool`, `+ TryUnequipGem(...) : bool`, `+ TryCraftGem(...) : bool`, `+ CommitState(int, AetherPageData, Dictionary<string,int>)`, `+ CalculateStats(AetherPageData) : AetherTotalStats`, `+ SerializeToJson() : string`, `+ TryLoadFromJson(string) : bool`

#### `AetherPageData`
* **Attributes:** `+ PageName : string`, `+ CoreId : string`, `+ SlotGemIds : string[12]`
* **Methods:** `+ Clone() : AetherPageData`

#### `InventoryState` `<<singleton>>`
* **Attributes:** `+ {static} Instance : InventoryState`, `+ ItemCatalog : IReadOnlyList<InventoryItemDefinition>`, `+ BeltSlotCount = 3`
* **Events:** `+ InventoryChanged : Action`
* **Methods:** `+ FindItem(string)`, `+ GetItemCount(string) : int`, `+ AddItem(string, int)`, `+ TryConsumeItem(string, int) : bool`, `+ TryEquipToBelt(string, int, out string) : bool`, `+ TryUnequipBeltSlot(int, out string) : bool`, `+ SerializeToJson() : string`, `+ TryLoadFromJson(string) : bool`

#### `ShopMarketState` `<<singleton>>`
* **Attributes:** `+ {static} Instance : ShopMarketState`, `+ InitialTab : ShopTabType`, `+ FeaturedChest : ShopOfferDefinition`, `+ ShopOffers`, `+ MysteryChests`, `+ TokenExchanges`, `+ AuctionListings : List<AuctionListing>`
* **Methods:** `+ AddOwnedItem(string, int)`, `+ GetOwnedItemCount(string) : int`, `+ CreatePlayerGemListing(string, int, string) : AuctionListing`, `+ CancelOwnListing(AuctionListing) : bool`

#### `AuctionListing`
* **Attributes:** `+ ListingId : string`, `+ ItemName : string`, `+ SellerName : string`, `+ Currency : CurrencyType`, `+ Price : int`, `+ Rarity : ItemRarity`, `+ GrantGemId : string`, `+ IsOwnListing : bool`, `+ IsSold : bool`

#### `MatchTelemetryState`
* **Attributes:**
  * `+ IsGameplayDriven : bool`, `+ WorldHalfExtent : float`, `+ MatchElapsedSeconds : float`
  * `+ CurrentCircle : int`, `+ CircleShrinkRemaining : float`, `+ IsZoneShrinking : bool`, `+ SafeZoneRadius : float`, `+ SafeZoneCenter : Vector2`
  * `+ PlayersAlive : int`, `+ TotalPlayers : int`, `+ PersonalKills : int`, `+ HeroLevel : int`, `+ CurrentHp/MaxHp/ShieldAmount : int`, `+ CurrentMp/MaxMp : float`
  * `+ IsMatchEnded : bool`, `+ IsVictory : bool`, `+ FinalRank : int`, `+ MatchGoldEarned : int`, `+ DamageDealt/DamageTaken/HealingDone : int`
  * `+ SquadMembers : List<SquadMemberSnapshot>`, `+ RadarBlips : List<RadarBlipSnapshot>`, `+ MatchLogs : List<MatchLogEntry>`
  * `+ Backpack : List<MatchItemStack>`, `+ GroundLoot : List<MatchItemStack>`, `+ HotbarSlots : MatchItemStack[6]`
* **Events:** `+ TelemetryChanged : Action`, `+ InventoryUpdated : Action`, `+ LogUpdated : Action`, `+ ConsumableActivated : Action<string>`
* **Methods:** `+ Initialize(Node3D, float)`, `+ ResetMatch()`, `+ Tick(float)`, `+ SyncLiveGameplayState(...)`, `+ SyncNearbyGroundLoot(...)`, `+ SyncEquippedGearFromHybrid(...)`, `+ TryLootGroundItem(...) : bool`, `+ TryUseHotbarSlot(int, out string) : bool`, `+ TryUseBackpackItem(...) : bool`, `+ DropBackpackItem(MatchItemStack)`, `+ SortBackpackByRarity()`, `+ PlaceMapPing(Vector3)`, `+ SetMatchOutcome(bool, int)`

#### `SquadMemberSnapshot` & `MatchItemStack`
* `SquadMemberSnapshot`: `Name, Level, CurrentHp, MaxHp, Kills, Assists, Damage, Healing, Status, IsLocalPlayer, WorldPos`
* `MatchItemStack`: `ItemId, Name, TypeLabel, Rarity, Description, CooldownSeconds, Quantity, IconPath, IsConsumable, GearSlotKey, HiddenTags, ExternalUid` + `MatchesFilterTag(HiddenItemTag)`

#### `LocalJsonStorage` `<<static>>`
* **Methods:** `+ {static} SaveText(string, string)`, `+ {static} TryReadText(string, out string) : bool`

---

### 3.3. Module 2 — Hybrid Economy & Items (`Godot3DArena.Core.Hybrid`)

#### `HybridItemDatabase` `<<singleton>>`
* **Attributes:** `+ {static} Instance : HybridItemDatabase`, `+ {const} ItemsJsonPath = "res://assets/data/hybrid_items.json"`, `+ {static} SlotOrder = {"WEAPON","ARMOR","BOOTS","ACCESSORY"}`
* **Methods:** `+ EnsureLoaded()`, `+ GetItem(string) : HybridItemDefinition`, `+ GetBranchSiblings(string) : List<string>`, `+ GetShortTagInfo(string) : ShortTagInfo`, `+ {static} GetTierColor(int) : Color`, `+ {static} GetTierName(int) : string`, `+ {static} GetPassiveDescription(string) : string`, `+ {static} ClassToRoleCode(HeroClassType) : string`, `+ {static} SummarizeStats(IEnumerable<HybridStatMod>) : string`

#### `HybridItemDefinition` & `HybridStatMod`
* `HybridItemDefinition`: `Id, Name, Category, Tier, BranchGroup, RecommendedRoles, BuyPrice, UpgradeCost, SalvageGold, SwitchCost, MaxStack, ActiveCooldown, NextTierIds, Stats : List<HybridStatMod>, PassiveId`
* `HybridStatMod`: `Stat, Type ("FLAT"/"PERCENT_ADD"), Value`

#### `HybridItemInstance`
* **Attributes:** `+ Uid : string`, `+ ItemId : string`, `+ StackCount : int`, `+ VictimId : int`, `+ VictimTeamId : int`
* **Methods:** `+ GetData() : HybridItemDefinition`, `+ MarkAsDeathLoot(int, int)`, `+ ClearLootOrigin()`

#### `HybridTimedBuff`
* **Attributes:** `+ Stat : string`, `+ CalcType : string`, `+ Value : float`, `+ Remaining : float`

#### `HybridInventory`
* **Attributes:** `+ PlayerId : int`, `+ TeamId : int`, `+ HeroClass : HeroClassType`, `+ UseAetherCircuitBonuses : bool`, `+ Gold : int`, `+ TotalGoldEarned : int`, `+ Equipped : Dictionary<string, HybridItemInstance>`, `+ ActivePassives : HashSet<string>`, `+ TimedBuffs : List<HybridTimedBuff>`
* **Events:** `+ GoldChanged : Action<int>`, `+ EquipmentChanged : Action`, `+ StatsRecalculated : Action`, `+ SlotUpgraded : Action<string, string, bool>`
* **Methods:** `+ Reset(HeroClassType, int)`, `+ Tick(float)`, `+ AddGold(int)`, `+ AddTimedBuff(...)`, `+ BuyBaseItem(string) : bool`, `+ UpgradeSlot(string, string) : bool`, `+ SwitchBranch(string, string) : bool`, `+ EquipAndReturnOld(HybridItemInstance) : HybridItemInstance`, `+ PickSuggestedBranch(IReadOnlyList<string>) : string`, `+ RecalculateStats()`, `+ GetStat(string, float) : float`, `+ HasPassive(string) : bool`, `+ {static} CalcMitigatedDamage(float, float, float, float) : float`

---

### 3.4. Module 3 — Gameplay 3D, Combat, Stealth & World (`Godot3DArena.Gameplay.Hybrid` + GDScript)

#### `IHybridCombatTarget` `<<interface>>`
* **Properties:** `FighterId : int`, `TeamId : int`, `DisplayName : string`, `IsAlive : bool`, `IsMonster : bool`, `IsStealthed : bool`, `IsInBush : bool`, `BushPatchId : int`, `HasActiveStealth : bool`, `CurrentHp : float`, `MaxHp : float`, `WorldPosition : Vector3`, `Inventory : HybridInventory`
* **Methods:**
  * `+ ReceiveDamage(rawDamage, isMagic, attacker, pctPen, applyAntiHeal, slowPct, isSkill, attackerFromBush)`
  * `+ ReceiveTrueDamage(rawDamage, reason)`
  * `+ HealTarget(amount)`
  * `+ ApplySlow(factor, duration)`

#### `HybridMatchDirector` *(inherits `Node3D`, implements `IHybridCombatTarget`)*
* **Vai trò:** Trung tâm điều phối toàn bộ trận Battle Royale (Local Player stats/skills, 11 Bot địch + Đồng đội Duo/Squad + Quái rừng, 251 Rương/Thùng phá hủy, Hòm Thính Đỏ, Hòm Xác, Vòng Bo, Ẩn thân bụi cỏ, Đạn/AoE).
* **Attributes:**
  * `+ Inventory : HybridInventory`, `+ SafeZone : HybridSafeZone3D`, `+ ActiveContainer : HybridLootContainer3D`
  * `+ SkillCooldowns : float[3]`, `+ SkillMaxCooldowns : float[3]`, `+ MapHalfExtent : float`, `+ IsInputBlocked : bool`
  * `- _telemetry : MatchTelemetryState`, `- _bushStealth : BushStealthSystem`
  * `- _combatants : List<HybridCombatant3D>`, `- _containers : List<HybridLootContainer3D>`, `- _destructibleProps : List<HybridDestructibleProp>`
* **Events:** `+ ActiveContainerChanged : Action<HybridLootContainer3D>`, `+ KillFeedPushed : Action<string,string,string>`, `+ ToastRequested : Action<string>`, `+ MatchEnded : Action<bool,int,int>`
* **Methods:** `+ Initialize(Node3D, Node, MatchTelemetryState, float)`, `+ StartNewMatch()`, `+ PerformPlayerBasicAttack()`, `+ CastPlayerSkill(int) : bool`, `+ ApplyHotbarConsumableEffect(string)`, `+ SpawnBolt(...)`, `+ SpawnAoe(...)`, `+ SpawnFloatingText(...)`, `+ SpawnAirdrop(Vector3?)`, `+ FindNearestEnemy(...)`, `+ FindNearestLoot(...)`, `+ FindNearestDestructibleProp(...)`, `+ NotifyCombatHit(...)`, `+ GetVisibilityForLocalPlayer(IHybridCombatTarget) : CombatantVisibilityMode`, `+ GetPlayerStealthStatus() : StealthVisualStatus`, `+ PickConsumablesFromActiveContainer()`

#### `HybridCombatant3D` *(inherits `CharacterBody3D`, implements `IHybridCombatTarget`)*
* **Attributes:** `+ FighterId`, `+ TeamId`, `+ DisplayName`, `+ IsMonster`, `+ HeroClass`, `+ IsDead`, `+ CurrentHp/MaxHp/Shield`, `+ Inventory : HybridInventory`, `+ Kills`, `+ KillStreak`, `+ DamageDealt`, `+ HealingDone`, `+ HomePosition`, `- _director : HybridMatchDirector`
* **Events:** `+ Died : Action<HybridCombatant3D, IHybridCombatTarget, string>`
* **Methods:** `+ Initialize(...)`, `+ _PhysicsProcess(double)` (gồm tối ưu giảm tần suất AI >75m), `- ProcessAi(float, out bool) : Vector3`, `- AiSpendGoldAndLootNearby()`, `- PerformBasicAttack()`, `- CastClassSkill(int)`, `+ ReceiveDamage(...)`, `+ ReceiveTrueDamage(...)`, `+ HealTarget(float)`, `+ ApplySlow(float, float)`

#### `HybridDestructibleProp` *(implements `IHybridCombatTarget`)*
* **Attributes:** `+ PropNode : Node3D`, `+ Kind : DestructiblePropKind`, `+ LootTier : string`, `+ HitRadius : float`, `+ CurrentHp/MaxHp`, `+ IsBroken : bool`, `- _director : HybridMatchDirector`
* **Methods:** `+ GetCollisionBodyIds()`, `+ ResetProp()`, `+ ReceiveDamage(...)`, `+ ReceiveTrueDamage(...)`

#### `HybridLootContainer3D` *(inherits `Node3D`)*
* **Attributes:** `+ SourceType : HybridLootSourceType`, `+ ContainerTitle : string`, `+ StoredGold : int`, `+ LootItems : List<HybridItemInstance>`, `+ InteractRadius : float`
* **Events:** `+ LootChanged : Action<HybridLootContainer3D>`, `+ ContainerDepleted : Action<HybridLootContainer3D>`
* **Methods:** `+ SetupAsChest(...)`, `+ SetupAsGround(...)`, `+ SetupAsAirdrop(...)`, `+ SetupAsDeathBox(...)`, `+ CanSalvageItem(...) : bool`, `+ IsRecommendedUpgrade(...) : bool`, `+ SwapItem(string, HybridInventory) : bool`, `+ TrySalvage(string, HybridInventory) : int`, `+ SalvageAllInferior(HybridInventory) : int`

#### `HybridProjectile3D` *(inherits `Node3D`)*
* **Attributes:** `- _attacker : IHybridCombatTarget`, `- _damage : float`, `- _isMagic : bool`, `- _isPiercing : bool`, `- _isAoePulse : bool`, `- _aoeRadius : float`, `- _aoeDelay : float`, `- _firedFromBush : bool`
* **Methods:** `+ SetupBolt(...)`, `+ SetupAoe(...)`, `+ _PhysicsProcess(double)`

#### `HybridSafeZone3D` *(inherits `Node3D`)*
* **Attributes:** `+ CenterXz / NextCenterXz : Vector2`, `+ CurrentRadius / NextRadius : float`, `+ IsShrinking : bool`, `+ CurrentCircle : int`, `+ DamagePerSecond : float`
* **Events:** `+ PhaseChanged : Action<int, bool>`
* **Methods:** `+ Configure(float, Func<IReadOnlyList<IHybridCombatTarget>>)`, `+ ResetZone()`, `+ IsOutside(Vector3) : bool`, `+ GetTimeRemaining() : float`

#### `BushStealthSystem`
* **Constants:** `GridSize = 512`, `GrassMaskThreshold = 0.45f`, `RoadExcludeThreshold = 0.35f`, `SameBushRevealMaxDist = 24.0f`, `HitRevealDurationSec = 3.0f`
* **Methods:** `+ BuildFromScene(SceneTree, float)`, `+ ResetMatchState()`, `+ Tick(float)`, `+ GetBushPatchId(Vector3) : int`, `+ IsInBush(Vector3) : bool`, `+ NotifyCombatHit(...)`, `+ RevealTargetToTeam(int, int, float)`, `+ AreInSameBush(...) : bool`, `+ CanTeamSeeTarget(...) : bool`, `+ CanObserverSeeTarget(...) : bool`, `+ EvaluateOwnStealthStatus(...) : StealthVisualStatus`, `+ GetVisibilityForLocalPlayer(...) : CombatantVisibilityMode`

#### GDScript Controllers (`<<gdscript>>`)
* **`Map720PlaytestController` (`extends Node3D`)**: Quản lý `Map720`, `PlaytestHero : CharacterBody3D`, `MobaPlaytestCamera : Camera3D`, di chuyển WASD/RMB/Dash, mở khóa collider cỏ xanh đậm, tạo collider đá & thân cây, tối ưu chia ô MultiMesh 60×60m & shadow, cắt mái nhà khi vào trong nhà.
  * Public methods: `trigger_dash()`, `is_dash_landing_safe()`, `resolve_phase_dash_destination()`, `teleport_hero_to(Vector2)`, `apply_stealth_visual_state(bool, bool, bool, String)`
* **`MaleRoverVisual` (`extends Node3D`)**: Điều khiển model 3D nhân vật chính, blend animation (`idle`, `run`, `sprint`, `dash`, `attack`) và hiệu ứng mờ ẩn thân.
  * Public methods: `play_animation()`, `set_locomotion_state()`, `play_attack()`, `set_stealth(bool)`, `set_visual_visible(bool)`
* **`BuildingPrefabController` (`extends Node3D`)**: Điều khiển ẩn/hiện mái của 106 công trình (`set_roof_hidden(bool)`, `is_roof_hidden()`, `get_roof_nodes()`).
* **`MapBuilder720` (`extends Node3D`)**: Công cụ `@tool` sinh toàn bộ địa hình/đường/công trình/cây/đá Map 720 (`rebuild_map()`, `prepare_for_scene_save()`, `restore_shader_textures()`).

---

### 3.5. Module 4 — UI & In-Game HUD (`Godot3DArena.UI`)

#### Nhóm Screen Controllers (kế thừa `BaseUiScreenController : Control`)
* **`BaseUiScreenController` `<<abstract>>`** (`extends Control`): Cung cấp animation hover/press nút, Toast thông báo, `SettingsOverlay` chung (`ToggleSettingsOverlay()`, `BindActionButton()`, `AttachButtonFeedback()`).
  * **`LoginController`**: Xử lý Đăng nhập / Đăng ký / Quên mật khẩu qua `TaloService`, tải Cloud Save rồi chuyển sang `Lobby.tscn`.
  * **`LobbyController`**: Hiển thị hồ sơ, tiền tệ (`CurrencyTopBarBinder`), mô hình 3D (`HeroStagePreview`), chọn chế độ (`Solo/Duo/Squad`), điều hướng sang HeroSelect / AetherCircuit / ShopMarket / Inventory và mở `LoadingScreen.tscn` khi vào trận.
* **`LoadingScreenController` (`extends Control`)**: Màn hình tải trận `LoadingScreen.tscn` với nền toàn cảnh Map 720 (`loading_map720_bg.png`), hiển thị chế độ/tướng đã chọn, mẹo chơi luân phiên và thanh tiến trình tải từng giai đoạn (`0% → 100%`) trước khi chuyển sang `PlaytestMap720.tscn`.
  * **`HeroSelectController`**: Chọn 4 lớp tướng, đặt tên, xem trước 3D + biểu đồ mạng nhện (`HeroRadarChartView`).
  * **`AetherCircuitController`**: Quản lý 12 ô ngọc Aether, chọn lõi, lọc/ghép ngọc, lưu qua `CloudSaveCoordinator`.
  * **`ShopMarketController`**: 4 tab (Shop, AuctionMarket, MysteryChest, TokenExchange), mua/đăng bán/hủy đấu giá.
  * **`InventoryController`**: Quản lý kho đồ Meta và gắn vật phẩm vào 3 ô thắt lưng.

#### Nhóm In-Game HUD & Overlays
* **`ArenaHudHost` (`extends Node`)**: Gắn trong `PlaytestMap720.tscn`; khởi tạo và kết nối `HybridMatchDirector` + `ArenaHud` + `SettingsOverlay` với `Map720PlaytestController`; xử lý phím `ESC` (thoát thẳng về `Lobby.tscn` khi `IsMatchEndedState == true`, ngược lại đóng overlay hoặc mở Settings) và nhận `ReturnToLobbyRequested` để chuyển về sảnh (`LeaveMatchToLobby(bool isCompletedMatch)`).
* **`ArenaHud` (`extends CanvasLayer`)**: HUD cố định trong trận (FPS/Perf, Minimap `ArenaMapView`, Squad Panel tự ẩn khi chơi Solo, Top Safe Zone Banner, Dragon Action Bar với `HpMpOrbView`, 6 ô Hotbar, 3 kỹ năng Q/E/R, Dash, Banner kết trận đếm ngược `30s` `PostMatchStaySeconds` — phát `ReturnToLobbyRequested`, có thuộc tính `IsMatchEndedState`, không còn nút Chơi lại) + quản lý 4 Overlay con:
  1. `TacticalMapOverlay` (phím `M`, chứa `ArenaMapView` chế độ toàn màn hình)
  2. `InGameInventoryOverlay` (phím `Tab`, hiển thị trang bị, balo, đồ dưới đất, lọc tag)
  3. `MatchStatisticsOverlay` (phím `I`/`X`, thống kê trận, radar biểu diễn `HeroRadarChartView`, nhật ký trận)
  4. `HybridZeroStopOverlay` (4 thẻ mua/nâng cấp nhanh `F1–F4`, popup chọn nhánh tiến hóa, Kill Feed)
* **View & Helper Components:**
  * `ArenaMapView` (`extends Control`): Vẽ bản đồ Map 720, lưới 8×8, vòng bo, chấm Radar, đồng đội, hướng nhìn nhân vật, Ping (làm mới 10Hz).
  * `HpMpOrbView` (`extends Control`): Vẽ cầu HP/MP/Shield với cơ chế dirty-check.
  * `HeroStagePreview` (`extends Control`): SubViewport 3D xoay nhân vật.
  * `HeroRadarChartView` (`extends Control`): Biểu đồ 5 chỉ số hình ngũ giác.
  * `SettingsOverlay` (`extends CanvasLayer`): Cài đặt điều khiển Chuột/Bàn phím, Đăng xuất / Rời trận.
  * `CurrencyTopBarBinder` (`implements IDisposable`), `UiIconHelper` `<<static>>`, `UiStyleFactory` `<<static>>`.

---

### 3.6. Module 5 — Backend Services & Network (`Godot3DArena.Services` & `Photon.Pun.GodotBridge`)

* **`ITaloBackendService` `<<interface>>`**: Định nghĩa hợp đồng xác thực (`IdentifyPlayerAsync`, `LoginAsync`, `RegisterAsync`, `RequestPasswordResetAsync`, `LogoutAsync`), lưu đám mây (`Load/SaveAetherSaveJsonAsync`, `Load/SaveInventorySaveJsonAsync`), đẩy hồ sơ (`PushProfilePropsToCloud`), điều chỉnh tiền tệ (`TryAdjustCurrencyAndSync`), analytics (`TrackEvent`).
* **`TaloService` (`extends Node`, `implements ITaloBackendService`, `<<singleton>>`)**: Autoload triển khai `ITaloBackendService`, giao tiếp với plugin GDScript qua `talo_auth_bridge.gd` và `talo_saves_bridge.gd`, đồng bộ `PlayerProfileState`.
* **`CloudSaveCoordinator` `<<static>>`**: Điều phối đọc/ghi song song Local JSON (`LocalJsonStorage`) và Cloud (`TaloService`) cho `AetherCircuitState` & `InventoryState`.
* **`GodotPhotonService` (`extends Node`, `implements IConnectionCallbacks, IMatchmakingCallbacks, IInRoomCallbacks, IOnEventCallback`, `<<singleton>>`)**: Autoload cầu nối Photon Cloud/Loopback, quản lý `GodotPhotonView`, `GodotPhotonTransformView3D/2D`, `PhotonStream`, `GodotCullArea`, `GodotScenePool` (`IGodotPunScenePool`).

---

### 3.7. Bảng tổng hợp quan hệ UML (Class Relationships Matrix)

| Lớp nguồn | Loại quan hệ UML | Lớp đích | Multiplicity | Mô tả |
| --- | --- | --- | --- | --- |
| `LoginController`, `LobbyController`, `HeroSelectController`, `AetherCircuitController`, `ShopMarketController`, `InventoryController` | Inheritance (`--|>`) | `BaseUiScreenController` | — | Kế thừa điều khiển màn hình UI chuẩn |
| `HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp` | Realization (`..|>`) | `IHybridCombatTarget` | — | Thống nhất nhận sát thương/hồi máu/làm chậm |
| `TaloService` | Realization (`..|>`) | `ITaloBackendService` | — | Triển khai backend Talo theo DIP |
| `GodotPhotonTransformView3D`, `GodotPhotonTransformView2D` | Realization (`..|>`) | `IPunObservable` | — | Đồng bộ Transform qua PhotonStream |
| `GodotScenePool` | Realization (`..|>`) | `IGodotPunScenePool` | — | Pool tạo/hủy node mạng |
| `ArenaHudHost` | Composition (`*--`) | `ArenaHud`, `HybridMatchDirector`, `SettingsOverlay` | `1` : `1` | Tạo và sở hữu vòng đời HUD & Director trong trận |
| `ArenaHud` | Composition (`*--`) | `MatchTelemetryState`, `ArenaMapView`, `HpMpOrbView`, `TacticalMapOverlay`, `InGameInventoryOverlay`, `MatchStatisticsOverlay`, `HybridZeroStopOverlay` | `1` : `1` | Cấu thành giao diện trong trận |
| `HybridMatchDirector` | Composition (`*--`) | `HybridInventory`, `HybridSafeZone3D`, `BushStealthSystem` | `1` : `1` | Sở hữu hệ thống cốt lõi của trận |
| `HybridMatchDirector` | Composition (`*--`) | `HybridCombatant3D` | `1` : `0..*` | Quản lý toàn bộ Bot địch, Đồng đội & Quái rừng |
| `HybridMatchDirector` | Composition (`*--`) | `HybridDestructibleProp`, `HybridLootContainer3D` | `1` : `0..*` | Quản lý rương phá hủy, thính đỏ, hòm xác |
| `HybridMatchDirector` | Dependency (`..>`) | `HybridProjectile3D` | — | Sinh đạn bay & vùng nổ AoE |
| `HybridCombatant3D` | Composition (`*--`) | `HybridInventory` | `1` : `1` | Mỗi Bot sở hữu kho đồ & vàng riêng |
| `HybridInventory` | Aggregation (`o--`) | `HybridItemInstance` | `1` : `0..4` | 4 ô trang bị (WEAPON, ARMOR, BOOTS, ACCESSORY) |
| `HybridInventory` | Composition (`*--`) | `HybridTimedBuff` | `1` : `0..*` | Danh sách buff tạm thời theo thời gian |
| `HybridItemInstance` | Association (`-->`) | `HybridItemDefinition` | `0..*` : `1` | Tra cứu định nghĩa qua `HybridItemDatabase.Instance` |
| `HybridLootContainer3D` | Aggregation (`o--`) | `HybridItemInstance` | `1` : `0..*` | Chứa vật phẩm rơi trong rương/thính/hòm xác |
| `AetherCircuitState` | Composition (`*--`) | `AetherPageData` | `1` : `1..*` | Quản lý các trang ngọc Aether |
| `ShopMarketState` | Composition (`*--`) | `AuctionListing` | `1` : `0..*` | Danh sách đấu giá trên sàn |
| `MatchTelemetryState` | Composition (`*--`) | `SquadMemberSnapshot`, `MatchItemStack`, `RadarBlipSnapshot`, `MatchLogEntry` | `1` : `0..*` | Dữ liệu ảnh chụp thời gian thực cho HUD |
| `Map720PlaytestController` | Composition (`*--`) | `MaleRoverVisual` | `1` : `1` | Điều khiển model & animation của Hero chính |
| `Map720PlaytestController` | Association (`-->`) | `BuildingPrefabController` | `1` : `0..*` | Cắt mái khi nhân vật bước vào nhà |
| `TaloService` | Association (`-->`) | `talo_auth_bridge.gd`, `talo_saves_bridge.gd` | `1` : `1` | Gọi hàm bất đồng bộ của plugin Talo GDScript |
| `CloudSaveCoordinator` | Dependency (`..>`) | `TaloService`, `LocalJsonStorage`, `AetherCircuitState`, `InventoryState` | — | Phối hợp lưu cục bộ + đám mây |

```mermaid
classDiagram
    class IHybridCombatTarget {
        <<interface>>
        +int FighterId
        +int TeamId
        +bool IsAlive
        +bool IsInBush
        +int BushPatchId
        +float CurrentHp
        +float MaxHp
        +Vector3 WorldPosition
        +HybridInventory Inventory
        +ReceiveDamage(...)
        +ReceiveTrueDamage(...)
        +HealTarget(amount)
        +ApplySlow(factor, duration)
    }

    class HybridMatchDirector {
        +HybridInventory Inventory
        +HybridSafeZone3D SafeZone
        +HybridLootContainer3D ActiveContainer
        +StartNewMatch()
        +PerformPlayerBasicAttack()
        +CastPlayerSkill(slotIdx) bool
        +SpawnBolt(...)
        +SpawnAoe(...)
        +SpawnAirdrop(pos)
    }

    class HybridCombatant3D {
        +HeroClassType HeroClass
        +bool IsMonster
        +float Shield
        +Initialize(...)
        -ProcessAi(dt) Vector3
    }

    class HybridDestructibleProp {
        +DestructiblePropKind Kind
        +string LootTier
        +bool IsBroken
        +ResetProp()
    }

    class HybridInventory {
        +int Gold
        +HashSet~string~ ActivePassives
        +BuyBaseItem(category) bool
        +UpgradeSlot(category, targetId) bool
        +SwitchBranch(category, siblingId) bool
        +RecalculateStats()
    }

    class HybridItemDatabase {
        <<singleton>>
        +GetItem(id) HybridItemDefinition
        +GetBranchSiblings(id) List~string~
    }

    class BushStealthSystem {
        +BuildFromScene(tree, halfExtent)
        +GetBushPatchId(pos) int
        +NotifyCombatHit(...)
        +GetVisibilityForLocalPlayer(...) CombatantVisibilityMode
    }

    class HybridSafeZone3D {
        +int CurrentCircle
        +float CurrentRadius
        +bool IsShrinking
        +IsOutside(pos) bool
    }

    class HybridLootContainer3D {
        +HybridLootSourceType SourceType
        +int StoredGold
        +SwapItem(uid, looter) bool
        +TrySalvage(uid, looter) int
    }

    class HybridProjectile3D {
        +SetupBolt(...)
        +SetupAoe(...)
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
    HybridCombatant3D *-- HybridInventory
    HybridInventory ..> HybridItemDatabase : queries
    HybridLootContainer3D o-- "0..*" HybridItemInstance
```

---

## 4. SEQUENCE DIAGRAMS — CÁC KỊCH BẢN TƯƠNG TÁC CHÍNH

### 4.1. Sequence 1: Đăng nhập & Đồng bộ Cloud Save
* **Lifelines:** `Player` → `LoginController` → `TaloService` → `talo_auth_bridge.gd` → `Talo Cloud` → `CloudSaveCoordinator` → `PlayerProfileState` → `LobbyController`
* **Trình tự thông điệp:**
  1. `Player` nhập tài khoản/mật khẩu và bấm Đăng nhập → `LoginController.OnLoginPressed()`.
  2. `LoginController` gọi `await TaloService.Instance.LoginAsync(identifier, password)`.
  3. `TaloService` gọi `talo_auth_bridge.login_async(...)` → gửi yêu cầu tới `Talo Cloud`.
  4. `Talo Cloud` phản hồi signal `login_completed(success, code, msg)` → `TaloService` cập nhật `PlayerProfileState.Instance.ApplyProfile(...)` và trả `AuthActionResult`.
  5. **[alt: success == true]**
     * `LoginController` gọi `CloudSaveCoordinator.PullAetherFromCloudAsync()` và `PullInventoryFromCloudAsync()` (nếu offline fallback sang `LocalJsonStorage.TryReadText`).
     * Chuyển scene `GetTree().ChangeSceneToFile("res://scenes/ui/Lobby.tscn")`.
  6. **[else]** Hiển thị thông báo lỗi qua Toast trên màn hình Login.

### 4.2. Sequence 2: Khởi tạo trận đấu Map 720
* **Lifelines:** `LobbyController` → `PlaytestMap720 (Scene)` → `Map720PlaytestController` → `ArenaHudHost` → `HybridMatchDirector` → `BushStealthSystem` → `ArenaHud`
* **Trình tự thông điệp:**
  1. `LobbyController` lưu `GameSettings.SelectedMatchMode` (`Solo`/`Duo`/`Squad`) → chuyển sang `PlaytestMap720.tscn`.
  2. `Map720PlaytestController._ready()`:
     * Nạp `Map720`, gỡ collider vô hình trên cỏ xanh đậm (`_unlock_grass_bush_colliders`), tạo collider đá/thân cây, chia nhỏ MultiMesh 60×60m + tối ưu bóng đổ (`_optimize_map_for_performance`).
     * Spawn `PlaytestHero` (`MaleRoverVisual`) + `MobaPlaytestCamera` (`far = 92m`) + teleport đến Quảng Trường `(4, -65)`.
  3. `ArenaHudHost._Ready()`:
     * Tạo `ArenaHud`, `SettingsOverlay`, `HybridMatchDirector`.
     * Gọi `HybridMatchDirector.Initialize(hero, controller, hud.Telemetry, 360f)`.
  4. `HybridMatchDirector.StartNewMatch()`:
     * `BushStealthSystem.BuildFromScene(...)` (xây lưới 512×512 vùng cỏ ẩn thân).
     * Khám phá 251 `HybridDestructibleProp` trên bản đồ.
     * Spawn đồng đội theo `SelectedMatchMode.GetTeamSize() - 1` (`0` khi Solo, `1` khi Duo, `3` khi Squad) + `11` Bot địch + Quái rừng.
     * Khởi động `HybridSafeZone3D.ResetZone()`.
  5. `ArenaHud.BindMatchDirector(director)` → bật HUD cố định, ẩn debug panel của controller.

### 4.3. Sequence 3: Chiến đấu, Đập rương & Rơi đồ
* **Lifelines:** `Player` → `HybridMatchDirector` → `HybridProjectile3D` → `IHybridCombatTarget (Bot / DestructibleProp)` → `HybridLootContainer3D` → `ArenaHud`
* **Trình tự thông điệp:**
  1. `Player` bấm `LMB` hoặc `Q / E / R` → `HybridMatchDirector.PerformPlayerBasicAttack()` hoặc `CastPlayerSkill(slot)`.
  2. `HybridMatchDirector` tính sát thương từ `Inventory.GetStat(...)`, kiểm tra `IsInBush`, gọi `SpawnBolt(...)` hoặc `SpawnAoe(...)`.
  3. `HybridProjectile3D._PhysicsProcess()` di chuyển đạn / đếm trễ AoE → va chạm mục tiêu `target : IHybridCombatTarget`.
  4. Gọi `target.ReceiveDamage(dmg, isMagic, attacker, ..., firedFromBush)`.
  5. `target` gọi `HybridMatchDirector.NotifyCombatHit(attacker, target, firedFromBush)` (nếu bắn từ bụi → lộ hình 3 giây với team nạn nhân).
  6. **[alt: target là `HybridDestructibleProp` và HP ≤ 0]** → phát vỡ hộp, gọi `OnDestructiblePropBroken` → tạo `HybridLootContainer3D.SetupAsGround(...)`.
  7. **[alt: target là `HybridCombatant3D` và HP ≤ 0]** → phát event `Died` → `HybridMatchDirector` thưởng Vàng/EXP/Kill, đẩy `KillFeedPushed` sang `ArenaHud` & `HybridZeroStopOverlay`, thả `HybridLootContainer3D.SetupAsDeathBox(...)`, kiểm tra điều kiện thắng (`PlayersAlive <= 1`).

### 4.4. Sequence 4: Nâng cấp trang bị Zero-Stop (`F1–F4`)
* **Lifelines:** `Player` → `HybridZeroStopOverlay` → `HybridInventory` → `HybridItemDatabase` → `HybridMatchDirector` → `MatchTelemetryState` → `ArenaHud`
* **Trình tự thông điệp:**
  1. `Player` nhấn nhanh `F1..F4` (hoặc giữ để đổi nhánh) trên `HybridZeroStopOverlay`.
  2. Nếu ô trống → gọi `HybridInventory.BuyBaseItem(category)`; nếu đã có đồ và có 1 nhánh lên đời → gọi `UpgradeSlot(category, nextId)`; nếu có ≥2 nhánh → mở popup chọn nhánh (`_openBranchTargets`).
  3. `HybridInventory` tra cứu `HybridItemDatabase.Instance.GetItem(...)`, trừ `Gold`, gắn `HybridItemInstance`, gọi `RecalculateStats()` (cộng thêm chỉ số `AetherCircuitState` nếu bật) và kích hoạt `ActivePassives`.
  4. `HybridInventory` phát các event `GoldChanged`, `EquipmentChanged`, `StatsRecalculated`, `SlotUpgraded`.
  5. `HybridMatchDirector` nhận event → cập nhật `MaxHp`, tốc độ di chuyển sang `Map720PlaytestController` và đồng bộ `MatchTelemetryState` → `ArenaHud` cập nhật hiển thị.

---

## 5. ACTIVITY DIAGRAMS — LUỒNG HOẠT ĐỘNG

### 5.1. Activity 1: Vòng đời một phiên chơi hoàn chỉnh
1. **Khởi động game** → Nạp Autoloads (`TaloService`, `GodotPhotonService`) → Mở `Login.tscn`.
2. **Xác thực** → *[Quyết định]* Thành công? (Sai → Hiện lỗi, nhập lại | Đúng → Tải Cloud/Local Save).
3. **Sảnh chính (`Lobby.tscn`)** → *[Rẽ nhánh]*:
   * Chọn Tướng (`HeroSelect`) / Lắp Ngọc (`AetherCircuit`) / Mua Sắm (`ShopMarket`) / Kho Đồ (`Inventory`) / Cài Đặt (`SettingsOverlay`) → Lưu trạng thái → Quay lại Sảnh.
   * Chọn chế độ (`Solo / Duo / Squad`) & Bấm **VÀO TRẬN**.
4. **Trong trận (`PlaytestMap720.tscn`)** — *[Fork: Chạy song song]*:
   * **Luồng Người chơi:** Di chuyển, Ẩn thân bụi cỏ, Phá rương/Nhặt đồ, Mua/Nâng cấp Zero-Stop, Giao tranh (`LMB/Q/E/R`), Dùng vật phẩm (`1–6`).
   * **Luồng Thế giới & AI:** Vòng bo đếm ngược → Thu hẹp → Gây sát thương ngoài bo; Thả Hòm Thính Đỏ định kỳ; AI Bot & Quái rừng hành động tự chủ.
5. **Điều kiện kết thúc** → *[Quyết định]* `Player HP == 0` (Thua, hiện Hạng `#FinalRank`) **HOẶC** `PlayersAlive == 1` (Chiến thắng `TOP #1`).
6. **Giai đoạn hậu trận (30s)** → Hiện banner thông báo kết quả (không chặn di chuyển/tầm nhìn) và đếm ngược `30s`:
   * *[Hết 30s]* → `ArenaHud` phát `ReturnToLobbyRequested` → tự động chuyển về `Lobby.tscn`.
   * *[Bấm `ESC`]* → `ArenaHudHost` gọi ngay `LeaveMatchToLobby(isCompletedMatch: true)` → thoát map về `Lobby.tscn`.

### 5.2. Activity 2: Cây quyết định AI Bot (`HybridCombatant3D.ProcessAi`)
1. Kiểm tra `IsMonster`? → *[Đúng]* Đánh địch trong bán kính `9m` (không rời quá `16m` khỏi `HomePosition`), ngược lại quay về gốc & hồi máu.
2. *[Sai — AI Hero Bot]* Định kỳ mỗi `0.75s`: tự nhặt loot gần (`≤3m`), đổi đồ tốt hơn, phân giải đồ yếu, tự mua/nâng cấp 4 ô trang bị khi đủ vàng.
3. Nếu `HP < 45%` và còn bình hồi máu → tự hồi `240 HP`.
4. **Ưu tiên 1 (Chạy bo):** Nếu cách tâm bo > `88%` bán kính hiện tại (hoặc bo đang thu và ngoài `90%` bo kế tiếp) → Chạy nhanh (`15 m/s`) về tâm bo kế tiếp.
5. **Ưu tiên 2 (Giao tranh):** Nếu thấy kẻ địch trong `18m` (đã qua kiểm tra ẩn thân bụi cỏ) → Áp sát, tung kỹ năng theo thứ tự `R → Q → E`, đánh thường (Pháp sư/Xạ thủ tự thả diều lùi lại nếu địch < `4.5m`).
6. **Ưu tiên 3 (Bám đồng đội):** Nếu cùng Team với Player và cách > `22m` → Chạy theo Player.
7. **Ưu tiên 4 (Nhặt Loot / Đập Rương):** Tìm `HybridLootContainer3D` trong `65m` → nếu không có, tìm `HybridDestructibleProp` trong `48m` (ưu tiên Rương Vàng > Rương Sắt > Thùng gỗ) để đánh vỡ.
8. **Ưu tiên 5 (Tuần tra):** Chọn ngẫu nhiên điểm mới bên trong `78%` vòng bo và di chuyển tới đó.

---

## 6. STATE MACHINE DIAGRAMS — MÁY TRẠNG THÁI

### 6.1. Máy trạng thái Ẩn thân bụi cỏ (`BushStealthSystem`)
* **Trạng thái:**
  1. `VisibleSolid (Ngoài bụi)`: Không đứng trên ô cỏ xanh đậm (`BushPatchId == 0`) và không có skill tàng hình.
  2. `Concealed / SemiTransparent (Đang ẩn thân)`: Đứng trong vùng cỏ (`BushPatchId > 0`, không trên đường, không trong nhà) → Địch thấy là `Hidden`, bản thân & đồng đội thấy `SemiTransparent (alpha = 0.42)`.
  3. `Revealed_SameBush (Bị lộ — Chung bụi)`: Đang trong bụi nhưng có kẻ địch cùng `BushPatchId` và khoảng cách ≤ `24m` → Cả hai bên nhìn thấy nhau (`VisibleSolid`).
  4. `Revealed_CombatHit (Bị lộ — Tấn công từ bụi)`: Bắn/gây sát thương từ trong bụi → Bị lộ với team nạn nhân trong `HitRevealDurationSec = 3.0s`, hết 3s tự quay lại `Concealed`.

### 6.2. Máy trạng thái Vòng bo (`HybridSafeZone3D`)
* `CircleWaiting (Chờ thu bo)`: Đếm ngược `_phaseTimer` (30s → …), hiển thị vòng bo hiện tại (tím) và vòng kế tiếp (nét đứt trắng).
* `CircleShrinking (Đang thu bo)`: Nội suy tuyến tính `CenterXz` và `CurrentRadius` về `NextCenterXz / NextRadius` trong `_shrinkDuration`, tăng `DamagePerSecond` theo số vòng, mỗi giây gây `ReceiveTrueDamage` cho mục tiêu `IsOutside(pos) == true`.
* Chuyển đổi: `CircleWaiting` --[`_phaseTimer <= 0`]--> `CircleShrinking` --[`_shrinkElapsed >= _shrinkDuration`]--> `CircleWaiting (CurrentCircle + 1)` (lặp đến vòng cuối).

### 6.3. Máy trạng thái Chiến binh (`HybridCombatant3D` / Local Player)
* `Alive_Normal` ↔ `Alive_Stealthed` ↔ `Alive_Revealed`
* `Alive_*` --[`HP < 25%` & có `passive_stasis_guard` & CD=0]--> kích hoạt giáp Băng Sương (`+350 Shield`)
* `Alive_*` --[`HP <= 0` & có `passive_revive_angel` & CD=0]--> hồi sinh `40% MaxHp` (`CD = 45s`)
* `Alive_*` --[`HP <= 0` & không còn hồi sinh]--> `Dead` (phát sự kiện `Died`, thả `DeathBox`).

### 6.4. Máy trạng thái Điều hướng Scene UI
`Login` --[Login OK]--> `Lobby` ↔ `{HeroSelect, AetherCircuit, ShopMarket, Inventory}`
`Lobby` / `HeroSelect` --[Start Match]--> `LoadingScreen (0%→100%)` --[Loaded]--> `PlaytestMap720 (InMatch)` --[Victory / Defeat]--> `PlaytestMap720 (PostMatch 30s)`
`PlaytestMap720 (PostMatch 30s)` --[Hết 30s / Bấm ESC]--> `Lobby`
`PlaytestMap720 (InMatch)` --[ESC → Settings → Leave Match]--> `Lobby`
`Lobby` --[Settings → Logout]--> `Login`

---

## 7. COMPONENT & DEPLOYMENT DIAGRAM

### 7.1. Components (Thành phần phần mềm)
1. **UI Presentation Component (`SurvivalHeroesFresh.dll :: Godot3DArena.UI`)**: 6 Scene Meta UI (`.tscn`) + HUD trong trận + 4 Overlay.
2. **Core Domain & State Component (`Godot3DArena.Core` & `Core.Hybrid`)**: Quản lý dữ liệu thuần C#, đọc `assets/data/hybrid_items.json`.
3. **3D Gameplay Engine Component (`Godot3DArena.Gameplay.Hybrid` + GDScript)**: `Map720.tscn` (720×720m), shaders tối ưu (`terrain_720.gdshader`, `building_floor_720.gdshader`), physics Jolt 3D, MultiMesh chunking 60m.
4. **Persistence & Backend Bridge Component (`Godot3DArena.Services` + `addons/talo`)**: Đồng bộ REST/WebSocket với Talo Cloud + lưu dự phòng JSON tại `user://`.
5. **Networking Bridge Component (`Photon.Pun.GodotBridge` + `Photon3Unity3D.dll`)**: Autoload sẵn sàng kết nối Photon Cloud (hiện chạy chế độ Loopback cục bộ).

### 7.2. Deployment Nodes (Nút triển khai)
* **Node 1 — Client Device (Windows PC — Godot 4.7.2 Mono / .NET 8 / OpenGL 3.3):**
  * Artifact: `SurvivalHeroesFresh.dll`, `Photon3Unity3D.dll`, `Map720.tscn`, `assets/data/hybrid_items.json`, `assets/maps/map720/*.png|json`
  * Local Filesystem (`user://`): `aether_circuit_local.json`, `inventory_local.json`, `hero_select_local.json`
* **Node 2 — Talo Backend Cloud Server (HTTPS / REST API):**
  * Dịch vụ: Player Authentication, Player Props, Cloud Saves (`aether_circuit`, `inventory_data`), Event Analytics.
* **Node 3 — Photon Cloud Server (Optional / Multiplayer Ready — UDP/TCP):**
  * Dịch vụ: NameServer, MasterServer, GameServer (Region `asia`).

---

## 8. BẢNG TỔNG HỢP DESIGN PATTERNS TRONG MÃ NGUỒN (DÙNG CHO BÁO CÁO & GHI CHÚ UML)

| Design Pattern | Nhóm | Lớp cài đặt thực tế | Mục đích áp dụng |
| --- | --- | --- | --- |
| **Singleton** | Creational | `PlayerProfileState`, `GameSettings`, `HeroSelectState`, `AetherCircuitState`, `InventoryState`, `ShopMarketState`, `HybridItemDatabase`, `TaloService`, `GodotPhotonService` | Duy trì duy nhất một nguồn trạng thái dùng chung xuyên suốt giữa các Scene |
| **Prototype (Clone)** | Creational | `AetherPageData.Clone()` | Tạo bản nháp trang ngọc (`_workingPage`) để chỉnh sửa/hủy trước khi `CommitState` |
| **Template Method** | Behavioral | `BaseUiScreenController` + 6 lớp `*Controller` con | Chuẩn hóa vòng đời màn hình, hiệu ứng nút, Toast, Settings Overlay |
| **Observer (Event-Driven)** | Behavioral | C# `event Action<...>` trong `HybridInventory`, `HybridMatchDirector`, `HybridCombatant3D`, `MatchTelemetryState`, `GameSettings`, `PlayerProfileState` + GDScript `signal` trong `talo_*_bridge.gd` | Tách rời logic tính toán khỏi lớp giao diện HUD/Overlay, cập nhật theo sự kiện |
| **Strategy / Polymorphism** | Behavioral | `IHybridCombatTarget` (`HybridMatchDirector`, `HybridCombatant3D`, `HybridDestructibleProp`) | `HybridProjectile3D` và `HybridSafeZone3D` xử lý chung mọi mục tiêu mà không phụ thuộc lớp cụ thể |
| **Adapter / Bridge** | Structural | `TaloService` ↔ `talo_auth_bridge.gd` / `talo_saves_bridge.gd`; `GodotPhotonService` ↔ `Photon3Unity3D.dll` | Bọc API GDScript/SDK bên ngoài thành giao diện C# `async Task` chuẩn |
| **Facade / Coordinator** | Structural | `CloudSaveCoordinator`, `ArenaHudHost` | Che giấu sự phức tạp đồng bộ song song Local JSON + Talo Cloud và khởi tạo HUD/Director |
| **Dependency Inversion (DIP)** | SOLID | `ITaloBackendService` ← `TaloService` | Cho phép thay thế backend xác thực/lưu trữ mà không phải sửa UI Controllers |
| **Object Pool (Network)** | Creational | `IGodotPunScenePool` ← `GodotScenePool` | Chuẩn hóa cơ chế tạo và hủy node đồng bộ mạng qua Photon |
