# Survival Heroes 3D — Hồ Sơ Phiên Bản & Danh Mục Tài Nguyên Dự Án

> **Vị trí dự án:** `D:\5_Projcet\SurvivalHeroes_Godot`  
> **Phiên bản hiện tại:** `v2.2-integrated` *(Tích hợp đầy đủ bộ model `d:\output\*`, Wrappers tách phần, 9 biến thể cây & `MaleRoverMage`)*  
> **Trạng thái kiểm thử:** `dotnet build` **0 lỗi** · Python Validation & Acceptance **PASS** · Godot Acceptance (`AC-1..AC-17`) **PASS** · Asset Integration & Playtest **PASS**

---

## 1. Ma Trận Phiên Bản Công Nghệ (Tech Stack & Versions)

| Thành phần | Phiên bản chính xác | Cấu hình / Ghi chú |
|---|---|---|
| **Game Engine** | `Godot Engine 4.7.2-stable Mono` | `config_version=5`, bật tính năng `4.7`, `C#`, `GL Compatibility` |
| **Rendering Pipeline** | `GL Compatibility` (OpenGL 3.3) | Tối ưu cho GPU tích hợp (Intel UHD) & mobile; `shadow_size=1024`, `shadow_max_distance=95m` |
| **Physics Engine** | `Jolt Physics 3D` | `3d/physics_engine="Jolt Physics"` trong `project.godot` |
| **Ngôn ngữ C# / .NET** | `TargetFramework: net8.0` · `SDK: 10.0.302` | `Godot.NET.Sdk/4.7.2`, `LangVersion=latest`, `RootNamespace=SurvivalHeroes` |
| **Multiplayer SDK** | `Photon3Unity3D.dll v4.1.4.5` | Tích hợp cùng `PhotonRealtime` + `PhotonBridge` (`GodotPhotonService` Autoload) |
| **Python Map Pipeline** | `Python 3.14.7` | `NumPy 2.5.4` · `SciPy 1.18.1` · `Pillow 12.3.0` · `scikit-image 0.26.0` |
| **Định dạng 3D chuẩn** | `glTF 2.0 (.glb)` | Tỉ lệ `1 unit = 1m`, texture nhúng sẵn (Godot tự tách PBR khi `--import`) |

---

## 2. Tiến Hóa Các Phiên Bản Dự Án (`v1.0` → `v2.2`)

```mermaid
flowchart LR
    V1["v1.0 Legacy — Map 180x180m / MainArena.tscn / C# + Photon"]
    V20["v2.0 Map720 Base — 720x720m / 22 POIs / 106 Buildings / 18 GLB"]
    V21["v2.1 Studio — Playtest MOBA / Fix GLB Roof / D: Studio Layout"]
    V22["v2.2 Integrated — 21 Building Wrappers / 9 Tree GLBs / 14 Prop Batches / MaleRoverMage"]

    V1 --> V20 --> V21 --> V22
```

### So sánh nhanh giữa các phiên bản còn tồn tại trong dự án

| Hạng mục | `v1.0` Legacy (`legacy_180`) | `v2.2` Chính thức (`Map720`) |
|---|---|---|
| **Kích thước bản đồ** | `180 × 180 m` (`512×512` mask) | `720 × 720 m` (`1024×1024` mask, `3×3` terrain chunks) |
| **Scene chính** | `scenes/legacy/MainArena.tscn` | `scenes/world/Map720.tscn` + `scenes/playtest/PlaytestMap720.tscn` |
| **Builder Script** | `scripts/legacy/MapGenerator3D.gd` | `scripts/map_builder/MapBuilder720.gd` |
| **Hệ thống Biome & POI** | 1 bản đồ phẳng đơn giản | **6 vùng sinh thái**, **22 địa danh Việt hóa**, **106 công trình** chia 2 phong cách (`63 ruin_rim`, `43 urban_compound`) |
| **Công trình kiến trúc** | Khối hộp procedural | **106/106** công trình dùng **21 Wrapper `.tscn`** (`buildings/wrappers/`) bọc model tách phần `buildings/split/`, gắn `BuildingPrefabController.gd` + `HollowWallColliders` + `InteriorTrigger` |
| **Vật cản & Che góc khuất** | Hộp tường cơ bản | **1,542** `ObstacleColliders` (`585` núi biên, `37` tường chia khu, `50` tường sân đô thị, `870` vật cản góc khuất `-Z`) + `WallCornerMultiMesh` |
| **Cây cối, Đá, Bụi ẩn thân** | Không có hệ thống bụi 720m | **12,453** đá, **1,926** cây qua **9 biến thể `.glb` 2-surface** (`StaticScatter/TreeVariants/`), **160** bụi cỏ núp tàng hình (`132` tàn tích + `28` đô thị) |
| **Đạo cụ & Tương tác** | Hộp cơ bản | **14 MultiMesh batch** (`212` đạo cụ) trong `MapProps720` (gồm `MarketCounters`, `StonePlanterBeds`, `CliffSpires`, `StreetLamps`, `PottedPlants` cho `urban_compound`), `245` mô-đun tường/cổng, `158` NormalChests, `4` GoldenChests, `28` SupplyClusters, `19` Barricades |
| **Nhân vật anh hùng** | Capsule placeholder | **`MaleRoverMage.tscn`** (`male_rover_mage_final.glb` + `MaleRoverVisual.gd`, cao `1.80m`, chân `Y=0`, stealth `ALPHA_HASH`) gắn cả Playtest lẫn `HeroCharacter.cs` |

---

## 3. Sơ Đồ Kiến Trúc & Luồng Dữ Liệu Tổng Thể

```mermaid
flowchart TD
    SRC["assets/maps/map720/source/map_2d_source.jpg (2D Source)"]
    PY["tools/map_pipeline/extract_semantic_map_720.py (Python 3.14)"]
    DATA["assets/maps/map720/ (Masks + 3 JSON)"]
    VAL["validate_semantic_map_720.py + test_acceptance_720.py (43/43)"]

    MODELS["assets/models/ (wrappers, split buildings, 9 trees, 20 props, 5 walls, MaleRoverMage)"]
    TEX["assets/textures/terrain720/ (5 PBR sets / 15 PNG)"]
    SHAD["shaders/ (terrain_720 + building_floor_720 + hut_cutaway)"]

    BUILDER["scripts/map_builder/MapBuilder720.gd + verify_map_720.gd"]
    MAP["scenes/world/Map720.tscn (720x720m 3D World)"]

    PLAY["scenes/playtest/PlaytestMap720.tscn (MOBA Playtest)"]
    PREV["scenes/tools/ModelPreviewStage.tscn (56-item Visual Catalog)"]
    CS["scripts/core + gameplay + network (C# .NET 8 + Photon 4.1.4.5)"]
    TEST["test_acceptance_720.gd + test_asset_integration_720.gd + test_playtest_map720.gd"]

    SRC --> PY --> DATA
    DATA --> VAL
    DATA --> BUILDER
    MODELS --> BUILDER
    TEX --> BUILDER
    SHAD --> BUILDER
    BUILDER --> MAP
    MAP --> PLAY
    MAP --> CS
    MAP --> TEST
    PLAY --> TEST
    MODELS --> PREV
```

---

## 4. Kiểm Toán Đầy Đủ Toàn Bộ 45 Thư Mục `d:\output\*` + Cây & Nhân Vật

### 4.1. Bảng Ánh Xạ 45 Thư Mục Nguồn `d:\output\*` → `assets/models/`

| # | Thư mục nguồn `d:\output\<folder>` | Nội dung / Cấu trúc tách phần | Tris / Kích thước (`W×H×D` m) | Đường dẫn tích hợp trong `assets/models/` | Trạng thái / Vị trí trên `Map720` |
|---:|---|---|---|---:|---|
| 1 | `` `prefab_square_guardhouse_8x8` `` | `parts/square_guardhouse_8x8{_dark}.glb` (`Roof`, `Base_Static`, `Wall_*`, `Corner_*`, `DoorPivot`) | `1,888` tris; `7.02×7.22×6.88` | `buildings/split/town/square_guardhouse_8x8{_dark}.glb` + `wrappers/square_guardhouse_8x8{_dark}.tscn` | 🟢 Active (`TRẠM GÁC`, `NƠI LƯU ĐÀY`, `NHÀ GIAM`) |
| 2 | `20_ashen_oak` | `20_foliage_tree_ashen_oak_{gold,green,red}.glb` (2 mesh: `Leaves` + `Trunk`) | `1,772` tris; `6.26×5.87×4.22` | `scatter/trees/20_foliage_tree_ashen_oak_{gold,green,red}.glb` | 🟢 Active (`StaticScatter/TreeVariants`) |
| 3 | `21_crimson_cypress` | `21_foliage_tree_crimson_cypress_{gold,green,red}.glb` (2 mesh: `Leaves` + `Trunk`) | `824` tris; `2.01×5.78×2.01` | `scatter/trees/21_foliage_tree_crimson_cypress_{gold,green,red}.glb` | 🟢 Active (`StaticScatter/TreeVariants`) |
| 4 | `22_tribal_pine` | `22_foliage_tree_tribal_pine_{gold,green,red}.glb` (2 mesh: `Leaves` + `Trunk`) | `1,560` tris; `4.73×5.71×4.51` | `scatter/trees/22_foliage_tree_tribal_pine_{gold,green,red}.glb` | 🟢 Active (`StaticScatter/TreeVariants`) |
| 5 | `citadel_prison_keep` | `parts/citadel_prison_keep{_dark}.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot_Side_L/R`, `GatePivot_Portcullis`) | `22,634` tris; `19.94×10.57×20.60` | `buildings/split/citadel/citadel_prison_keep{_dark}.glb` + `wrappers/citadel_prison_keep{_dark}.tscn` | 🟢 Active (`poi_id=10` `NHÀ GIAM`) |
| 6 | `đỉnh cổ` | `parts/round_rotunda_12m.glb` (`Roof`, `Base_Static`, `Wall_N/S/E/W`, `Corner_*`) | `18,999` tris; `13.22×7.04×12.84` | `buildings/split/temple/round_rotunda_12m.glb` + `wrappers/round_rotunda_12m.tscn` | 🟢 Active (`poi_id=106` `THẦN ĐIỆN HẮC ÁM`) |
| 7 | `hero_ancient_altar` | `18_runic_altar_pedestal.glb` (Emissive) | `2,048` tris; `3.03×1.85×2.95` | `props/environment/18_runic_altar_pedestal.glb` | 🟢 Active (`RunicAltarsMultiMesh`) |
| 8 | `hero_mystery_shop_full_` | Chỉ có `sheet03_model01.png` (**không có `.glb`**) | — | *(Thiếu `.glb`)* | 🔴 Thiếu `.glb` (dùng `prop_market_counter.glb` tạm tại 3 Mystery Shop) |
| 9 | `hero_solmoure_monument` | `19_knight_statue.glb` | `2,338` tris; `1.41×3.13×1.54` | `props/environment/19_knight_statue.glb` | 🟢 Active (`KnightStatuesMultiMesh`) |
| 10 | `male_rover_edit` | `mage_final.glb`, `male_rover_mage_final.glb`, `male_rover_no_ponytail.glb`, `.fbx`, `.blend`, **`_scripts/*.py` (14 script)** | `123,363` tris; raw Y `~4.026m`; `skins=0, anims=[]` | `characters/male_rover_mage_final.glb` + `characters/MaleRoverMage.tscn` *(đã xóa bản trùng `mage_final.glb`)* | 🟢 Active (`PlaytestMap720` + `HeroCharacter.cs`, cao `1.80m`) |
| 11 | `New folder (10)` | `citadel_central_hall_dark.glb` + `parts/*.glb` (`Roof`, `Roof_Upper`, `Walls`, `Floor`, `DoorFrame`, `DoorPivot_L/R`) | `22,745` tris; `22.54×13.17×17.39` | `buildings/split/citadel/citadel_central_hall_dark.glb` + `wrappers/citadel_central_hall_dark.tscn` | 🟢 Active (`poi_id=30` `QUẢNG TRƯỜNG TRUNG TÂM`) |
| 12 | `prefab_citadel_crimson_cathedral` | `parts/citadel_crimson_cathedral{_dark}.glb` (`Roof`, `Roof_Upper`, `Base_Static`, `Wall_*`, `DoorPivot_*`) | `35,641` tris; `21.55×15.74×18.00` | `buildings/split/citadel/citadel_crimson_cathedral{_dark}.glb` + `wrappers/citadel_crimson_cathedral{_dark}.tscn` | 🟢 Active (`poi_id=61` `GIÁO ĐƯỜNG HUYẾT SẮC`) |
| 13 | `prefab_citadel_crypt_keep` | `parts/citadel_crypt_keep{_dark}.glb` (`Roof_Dome`, `Roof_Pillars`, `Base_Static`, `Wall_*`, `DoorPivot_*`) | `12,846` tris; `18.47×13.19×18.47` | `buildings/split/citadel/citadel_crypt_keep{_dark}.glb` + `wrappers/citadel_crypt_keep{_dark}.tscn` | 🟢 Active (`poi_id=96` `ĐỊA LAO`) |
| 14 | `prefab_cliff_spire` | `prefab_cliff_spire_12m.glb` | `1,774` tris; `8.59×12.08×7.61` | `props/environment/prefab_cliff_spire_12m.glb` | 🟢 Active (`CliffSpiresMultiMesh` trên núi biên) |
| 15 | `prefab_ishaperuin_16x8` | `lshape_ruin_16x8_dark.glb` + `parts/*.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot_*`) | `8,682` tris; `15.92×8.06×8.38` | `buildings/split/town/lshape_ruin_16x8_dark.glb` + `wrappers/lshape_ruin_16x8_dark.tscn` | 🟢 Active (`ruin_rim` L-shape & hall dài) |
| 16 | `prefab_lshape_townhouse_16x8` | `lshape_townhouse_16x16{_dark}.glb` (`Roof`, `Roof_UpperFloor`, `Base_Static`, `Wall_*`, `DoorPivot`) | `18,596` tris; `15.76×8.28×14.08` | `buildings/split/town/lshape_townhouse_16x16{_dark}.glb` + `wrappers/lshape_townhouse_16x16{_dark}.tscn` | 🟢 Active (`urban_compound` L-shape) |
| 17 | `prefab_round_hut` | `parts/round_hut_6m.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot`) | `11,458` tris; `8.07×4.92×8.07` | `buildings/split/tribal/round_hut_6m.glb` + `wrappers/round_hut_6m.tscn` | 🟢 Active (`round_hut_cluster` chuẩn) |
| 18 | `prefab_round_hut_chief_8m` | `parts/round_hut_chief_8m.glb` (`Roof`, `Base_Static`, `Wall_N/S/E/W`) | `12,468` tris; `9.08×5.78×9.08` | `buildings/split/tribal/round_hut_chief_8m.glb` + `wrappers/round_hut_chief_8m.tscn` | 🟢 Active (`round_hut_cluster` thủ lĩnh lớn nhất POI) |
| 19 | `prefab_square_house_8x8` | `parts/square_house_8x8{_dark}.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot_L/R`) | `8,845` tris; `8.16×5.66×7.36` | `buildings/split/town/square_house_8x8{_dark}.glb` + `wrappers/square_house_8x8{_dark}.tscn` | 🟢 Active (`urban_compound` `square_building` & `055`) |
| 20 | `prefab_square_ruin_8x8` | `parts/square_ruin_8x8{_dark}.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot`) | `8,742` tris; `6.59×6.07×7.29` | `buildings/split/town/square_ruin_8x8{_dark}.glb` + `wrappers/square_ruin_8x8{_dark}.tscn` | 🟢 Active (`ruin_rim` `square_building`, đã xóa bản cũ `prefab_square_ruin_8x8.glb`/`square_building.tscn`) |
| 21 | `prefab_wall_` | `prefab_wall_corner_4m_dark.glb` (`WallCorner_4m`) | `1,080` tris; `4.57×3.95×4.57` | `walls/prefab_wall_corner_4m_dark.glb` | 🟢 Active (`DividerWallsVisuals/WallCornerMultiMesh`) |
| 22 | `prefab_wall_divider` | `15_wall_divider_4m_b.glb` | `880` tris; `4.00×1.77×0.86` | `walls/15_wall_divider_4m_b.glb` | 🟢 Active (`WallDividerBMultiMesh`) |
| 23 | `prefab_wall_driver` | `13_wall_divider_4m_a.glb` | `924` tris; `4.00×1.77×0.86` | `walls/13_wall_divider_4m_a.glb` | 🟢 Active (`WallDividerAMultiMesh`) |
| 24 | `prefab_wall_gate_4m` | `14_wall_gate_4m_open.glb`, `16_wall_gate_4m_closed.glb` | `1,268` / `1,868` tris; `4.00×3.16×1.22` | `walls/14_wall_gate_4m_open.glb`, `walls/16_wall_gate_4m_closed.glb` | 🟢 Active (`WallGateOpen/ClosedMultiMesh`) |
| 25 | `prep_market_counter` | `prop_market_counter.glb` | `1,166` tris; `2.36×2.61×1.15` | `props/environment/prop_market_counter.glb` | 🟢 Active (`MarketCountersMultiMesh` tại `KHU CHỢ` & 3 Mystery Shop) |
| 26 | `prop_bone_pile` | `07_beast_skeleton.glb` | `2,702` tris; `2.41×0.90×1.37` | `props/environment/07_beast_skeleton.glb` | 🟢 Active (`BeastSkeletonsMultiMesh`) |
| 27 | `prop_destrcutible_barrel` | `09_wooden_barrel.glb` | `1,776` tris; `1.04×1.18×1.04` | `props/interactables/09_wooden_barrel.glb` | 🟢 Active (`SupplyClusters`) |
| 28 | `prop_destructible_` | `17_wooden_barricade.glb` | `1,888` tris; `2.24×1.37×1.27` | `props/interactables/17_wooden_barricade.glb` | 🟢 Active (`Barricades`) |
| 29 | `prop_destructible_crate` | `08_wooden_crate.glb` | `2,156` tris; `1.21×1.21×1.21` | `props/interactables/08_wooden_crate.glb` | 🟢 Active (`SupplyClusters`) |
| 30 | `prop_gold_ore_vein` | `prop_gold.glb` (`MagmaRock_Low`) | `2,072` tris; `1.88×1.65×1.84` | `props/environment/03_magma_rock.glb` | 🟢 Active (`MagmaRocksMultiMesh`) |
| 31 | `prop_golden_chest` | `12_gold_chest_closed.glb` | `7,688` tris; `2.00×1.56×1.48` | `props/interactables/12_gold_chest_closed.glb` | 🟢 Active (`Interactables720/GoldenChests` — 4 POI rương vàng) |
| 32 | `prop_golden_chset_open` | `13_gold_chest_open.glb` | `7,688` tris; `1.98×2.00×1.72` | `props/interactables/13_gold_chest_open.glb` | 🟡 Imported (dùng cho preview & trạng thái mở rương) |
| 33 | `prop_mine_rail_straight_4m` | `04_mine_cart.glb` (không có mesh đường ray rời) | `2,476` tris; `0.99×1.33×3.10` | `props/environment/04_mine_cart.glb` | 🟢 Active (`MineCartsMultiMesh`); 🔴 thiếu mesh ray rời |
| 34 | `prop_normal_chest` | `10_iron_chest.glb` | `2,250` tris; `1.23×0.96×1.02` | `props/interactables/10_iron_chest.glb` | 🟢 Active (`NormalChests`) |
| 35 | `prop_potted_plant` | `potted_plants.glb` | `940` tris; `1.98×1.26×0.92` | `props/environment/potted_plants.glb` *(chuyển từ `staging/`)* | 🟢 Active (`PottedPlantsMultiMesh` — **chỉ đặt ở `urban_compound`**) |
| 36 | `prop_prison_cage` | `05_hanging_cage.glb` | `2,760` tris; `1.75×2.14×0.94` | `props/environment/05_hanging_cage.glb` | 🟢 Active (`HangingCagesMultiMesh`) |
| 37 | `prop_rock_cluster_small` | Chỉ có `prop_rock_cluster_small.png` (**không có `.glb`**) | — | *(Thiếu `.glb`)* | 🔴 Thiếu `.glb` (dùng `_create_rock_array_mesh()`) |
| 38 | `prop_rubble_ruin_pile` | `02_rocks_and_pillar.glb` | `2,662` tris; `2.34×1.48×1.58` | `props/environment/02_rocks_and_pillar.glb` | 🟢 Active (`RocksAndPillarsMultiMesh`) |
| 39 | `prop_stone_planter_bed` | `prop_stone_planter_bed.glb` (2 mesh: `Planter_Base` + `Planter_Tree`) | `2,075` tris; `2.46×2.67×2.46` | `props/environment/prop_stone_planter_bed.glb` | 🟢 Active (`StonePlanterBedsMultiMesh`, giữ nguyên 2 surface) |
| 40 | `prop_street_lamp` | `street_lamp.glb` | `880` tris; `1.10×2.74×0.46` | `props/environment/street_lamp.glb` *(chuyển từ `staging/`)* | 🟢 Active (`StreetLampsMultiMesh` — **chỉ đặt ở `urban_compound`**) |
| 41 | `prop_tombstone_pack` | `06_tombstones.glb` | `1,952` tris; `1.98×1.15×1.08` | `props/environment/06_tombstones.glb` | 🟢 Active (`TombstonesMultiMesh`) |
| 42 | `prop_wooden_bench` | `01_park_bench.glb` | `2,488` tris; `1.65×1.17×1.02` | `props/environment/01_park_bench.glb` | 🟢 Active (`ParkBenchesMultiMesh`) |
| 43 | `prop_wooden_cart` | `sample.glb` (`geometry_0` dài 0.5m) | `850` tris; `0.50×0.43×0.79` | `staging/sample.glb` | ⚫ Staging & **Cấm đặt lên `Map720`** (`AC-15`) |
| 44 | `rect_barracl` | `parts/rect_barracks_16x8{_dark}.glb` (`Roof`, `Base_Static`, `Wall_*`, `DoorPivot_{Front,Back}_{L,R}`) | `15,281` tris; `9.26×6.07×16.36` | `buildings/split/town/rect_barracks_16x8{_dark}.glb` + `wrappers/rect_barracks_16x8{_dark}.tscn` | 🟢 Active (`rectangular_hall`, xoay `90° Y` trong wrapper để `16.36m` theo trục X) |
| 45 | `rect_work_shop` | `square_house_8x8{_dark}.glb` | `8,845` tris | Trùng MD5 hoàn toàn với #19 `prefab_square_house_8x8` | 🔁 Deduplicate vào `buildings/split/town/square_house_8x8{_dark}.glb` |

### 4.2. Mã Nguồn Nhúng Phát Hiện Trong Bộ Model & Cách Tích Hợp

1. **Bộ script & shader của nhà tách phần (`tribal_hut_godot` → repo)**:
   - `scripts/gameplay/World/tribal_hut_controller.gd` + `shaders/buildings/hut_cutaway.gdshader` + `shaders/buildings/hut_outline.gdshader`: giữ nguyên để tương thích ngược.
   - `scripts/gameplay/World/BuildingPrefabController.gd`: tổng quát hóa từ `tribal_hut_controller.gd` cho toàn bộ 21 wrapper `.tscn` — tự dò mọi node mái (`Roof`, `Roof_Upper`, `Roof_*`, `*_Roof`), cửa xoay (`DoorPivot*`), cổng trượt (`GatePivot*`), vùng `InteriorTrigger` (`layer=0, mask=1, monitorable=false`), và cấp API `set_roof_hidden()` thống nhất với `Map720PlaytestController.gd`.
2. **Script Blender trong `d:\output\male_rover_edit\_scripts\*.py` (14 file Python)**:
   - Tài liệu hóa chính xác 3 mesh morph nội bộ cần ẩn (`bai2_bai2Mat*`, `Cheek_CheekMat*`, `MI_Eyes__MI_Eyes_Mat*`) và hệ số quy đổi chiều cao gốc (`~4.026m` → `1.80m`).
   - Đã chuyển hóa thành `scripts/gameplay/Hero/MaleRoverVisual.gd` gắn trên `assets/models/characters/MaleRoverMage.tscn` (scale & đặt chân `Y = 0.0` trên child `Model`, xử lý `TRANSPARENCY_ALPHA_HASH` khi tàng hình).

### 4.3. 7 Tài Nguyên Nhỏ Còn Thiếu (So với `Map_2D_to_3D_Strategy_And_Asset_Spec.md`)

1. **`hero_mystery_shop_full_` `.glb`**: Thư mục nguồn chỉ có ảnh PNG (`sheet03_model01.png`), đang thay thế bằng `prop_market_counter.glb`.
2. **`prop_rock_cluster_small` `.glb` (`scatter/rock.glb`)**: Thư mục nguồn chỉ có ảnh PNG, đang dùng `_create_rock_array_mesh()`.
3. **`stealth_bush.glb`**: Không có trong `d:\output`, đang dùng `_create_stealth_bush_array_mesh()`.
4. **`courtyard_low_wall_4m.glb`**: Không có trong `d:\output`, đang dùng tường đá + song sắt procedural (`CourtyardWallsMultiMesh`).
5. **Đoạn ray mỏ rời 4m (`prop_mine_rail_straight_4m`)**: Thư mục chỉ chứa `04_mine_cart.glb`.
6. **6 biến thể cây bổ sung (6/15)**: Hiện chỉ có 9 biến thể từ `20_ashen_oak`, `21_crimson_cypress`, `22_tribal_pine` (`gold/green/red`); chưa có loài cây thứ 4/5 (ví dụ cây khô vùng hầm mộ).
7. **Rig xương & animation Mixamo trên `male_rover_edit`**: Cả `.glb` và `.fbx` hiện có `skins=0, anims=[]` (chỉ có mesh tĩnh, chưa gắn skeleton/animation).

---

## 5. Cấu Trúc Thư Mục Chính Trong Dự Án

- **`launchers/`**: `Mo_Godot_Editor.bat`, `Chay_Playtest_Map720.bat`, `Chay_Game_MainArena.bat`, `Chay_2_Nguoi_Choi_Photon.bat`.
- **`assets/maps/map720/`**: `source/map_2d_source.jpg`, 6 ảnh mask (`heightmap`, `walkable_mask`, `road_mask`, `region_mask`, `ground_layout_mask`, `debug_preview`), 3 file JSON (`poi_manifest`, `obstacle_colliders`, `scatter_zones`).
- **`assets/models/`**:
  - `buildings/wrappers/*.tscn` (**21** wrapper scene chính thức)
  - `buildings/split/{citadel,temple,town,tribal}/*.glb` (**21** model tách phần)
  - `buildings/{classic,dark_fantasy}/` (**19** model gộp dự phòng)
  - `scatter/trees/*.glb` (**9** biến thể cây 2-surface)
  - `walls/` (**5** `.glb`: `13, 14, 15, 16`, `prefab_wall_corner_4m_dark.glb`)
  - `props/environment/` (**14** `.glb`, gồm `potted_plants.glb` và `street_lamp.glb`)
  - `props/interactables/` (**6** `.glb`, gồm `12_gold_chest_closed.glb` & `13_gold_chest_open.glb`)
  - `characters/` (`MaleRoverMage.tscn` + `male_rover_mage_final.glb`, `male_rover_no_ponytail.glb`, v.v.)
  - `staging/sample.glb` (loại trừ theo `AC-15`)
- **`scenes/`**:
  - `scenes/world/Map720.tscn` — Scene bản đồ 720×720m hoàn chỉnh.
  - `scenes/playtest/PlaytestMap720.tscn` — Main Scene Playtest MOBA (`F5`).
  - `scenes/tools/ModelPreviewStage.tscn` — Sân khấu soi toàn bộ **56 mục** catalog (`[N]/[P]`, `[R]`, `[1-6]`, `[F]`, `[G]`, `[Q/E]`).
  - `scenes/legacy/MainArena.tscn` — Đấu trường 180m cũ (`AC-9.4`).
- **`scripts/`**:
  - `scripts/core/` (8 C#), `scripts/gameplay/` (15 C#, gồm `HeroCharacter.cs` tích hợp `MaleRoverMage.tscn` & `"player"` group), `scripts/network/` (23 C# Photon).
  - `scripts/gameplay/World/BuildingPrefabController.gd`, `scripts/gameplay/World/tribal_hut_controller.gd`, `scripts/gameplay/Hero/MaleRoverVisual.gd`.
  - `scripts/map_builder/MapBuilder720.gd`, `scripts/map_builder/ModelPreviewStage.gd`, `scripts/playtest/Map720PlaytestController.gd`, `scripts/legacy/MapGenerator3D.gd`.
- **`shaders/`**: `terrain/terrain_720.gdshader`, `buildings/building_floor_720.gdshader`, `buildings/hut_cutaway.gdshader`, `buildings/hut_outline.gdshader`, `terrain/terrain_map.gdshader`, `terrain/river_water.gdshader`.
- **`tools/`**:
  - `tools/map_pipeline/`: `extract_semantic_map_720.py`, `validate_semantic_map_720.py`, `verify_map_720.gd`
  - `tools/tests/`: `test_acceptance_720.py`, `test_acceptance_720.gd`, `test_asset_integration_720.gd`, `test_playtest_map720.gd`
  - `tools/preview/`: `capture_moba_judge_renders.gd`, `capture_walls_landmarks_preview.gd`, `capture_props_preview.gd`, `capture_paving_preview.gd`, `capture_square_building_preview.gd`, `inspect_ruin_glb.gd`
- **`docs/`**: `PROJECT_CATALOG.md`, `DROP_IN_GUIDE.md`, `Map_2D_to_3D_Strategy_And_Asset_Spec.md`.

---

## 6. Bảng Lệnh Nhanh (Quick Reference)

| Mục đích | Lệnh chạy (PowerShell) |
|---|---|
| **Mở Godot Editor** | `.\launchers\Mo_Godot_Editor.bat` |
| **Chơi thử MOBA Map 720m** | `.\launchers\Chay_Playtest_Map720.bat` |
| **Build mã nguồn C#** | `dotnet build "D:\5_Projcet\SurvivalHeroes_Godot\SurvivalHeroesFresh.csproj"` |
| **Import & Dựng lại `Map720.tscn`** | `Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/map_pipeline/verify_map_720.gd` |
| **Kiểm định dữ liệu Python** | `C:\Users\nam\AppData\Local\Python\pythoncore-3.14-64\python.exe D:\5_Projcet\SurvivalHeroes_Godot\tools\map_pipeline\validate_semantic_map_720.py` |
| **Kiểm thử hộp đen Python (43 test)** | `C:\Users\nam\AppData\Local\Python\pythoncore-3.14-64\python.exe D:\5_Projcet\SurvivalHeroes_Godot\tools\tests\test_acceptance_720.py` |
| **Kiểm thử Godot + Jolt + C# (`AC-1..AC-17`)** | `Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/tests/test_acceptance_720.gd` |
| **Kiểm thử Tích hợp Asset M1–M3** | `Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/tests/test_asset_integration_720.gd` |
| **Kiểm thử Playtest & Ẩn mái đa loại nhà** | `Godot_v4.7.2-stable_mono_win64_console.exe --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/tests/test_playtest_map720.gd` |
| **Chụp kiểm tra Render MOBA / Props / Walls** | `Godot_v4.7.2-stable_mono_win64_console.exe --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/preview/capture_moba_judge_renders.gd` *(tương tự cho `capture_props_preview.gd`, `capture_walls_landmarks_preview.gd`, `inspect_ruin_glb.gd`)* |
