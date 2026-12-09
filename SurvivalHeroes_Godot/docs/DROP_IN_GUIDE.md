# Hướng Dẫn Thả Model `.glb` & Texture PBR Tự Động (`Map720`)

Hệ thống `MapBuilder720.gd` đã thiết lập sẵn **Sàn nhà (`Floor`)**, **Bệ móng (`Foundation`)**, **Điểm rải đồ (`LootMarkers`)**, **Bụi tàng hình (`StealthBushes`)**, **Tường sân thấp (`CourtyardWallsMultiMesh`)**, và **Shader mặt đất PBR (`terrain_720.gdshader`)**. Khi có model `.glb` hoặc ảnh texture PBR mới, bạn chỉ cần thả đúng tên file vào các thư mục dưới đây rồi tick `Rebuild Map In Editor` trên node gốc `Map720` (hoặc chạy `tools/map_pipeline/verify_map_720.gd`).

---

## 1. Thư mục Model Công trình (`res://assets/models/buildings/`)
Cấu trúc chuẩn hiện tại:
- **`wrappers/*.tscn` (21 Wrapper Scene chính thức)**: Bọc các model tách phần trong `split/{citadel,temple,town,tribal}/`, gắn sẵn `BuildingPrefabController.gd`, `HollowWallColliders` (chừa cửa `>= 3.0m`, tâm `(0, 0)` thông thoáng cho raycast `AC-2`), `InteriorTrigger` (`layer=0, mask=1, monitorable=false`), và metadata `source_footprint_xz`, `min_uniform_scale`, `max_uniform_scale`.
- **`split/{citadel,temple,town,tribal}/*.glb`**: Các model `.glb` tách phần (`Roof`, `Roof_Upper`, `Walls`/`Wall_*`, `Base_Static`, `DoorPivot*`, `GatePivot*`).
- **`classic/` & `dark_fantasy/`**: Bộ model gộp lưu dự phòng theo từng phong cách.

`MapBuilder720._resolve_prefab_scene()` tự động chọn wrapper theo thứ tự ưu tiên:
1. Override trong Inspector `prefab_library` (`poi_id`, `region_<id>_<shape_category>`, `prefab_slot`, `shape_category`).
2. **Override Landmark theo `poi_id`**:
   - `"10"` (`NHÀ GIAM`) -> `wrappers/citadel_prison_keep_dark.tscn`
   - `"30"` (`QUẢNG TRƯỜNG TRUNG TÂM`) -> `wrappers/citadel_central_hall_dark.tscn`
   - `"61"` (`GIÁO ĐƯỜNG HUYẾT SẮC`) -> `wrappers/citadel_crimson_cathedral_dark.tscn`
   - `"96"` (`ĐỊA LAO`) -> `wrappers/citadel_crypt_keep_dark.tscn`
   - `"106"` (`THẦN ĐIỆN HẮC ÁM`) -> `wrappers/round_rotunda_12m.tscn`
   - `"55"` (`KHU NHÀ Ở`) -> `wrappers/square_house_8x8.tscn`
3. **Theo `area_style` (`ruin_rim` vs `urban_compound`), `nearest_poi`, `region_id` và `shape_category`**:
   - `square_building` (Tường `3.8m`, Mái `2.2m`)
   - `round_hut_cluster` (Tường `3.8m`, Mái `2.2m` — tự chọn `round_hut_chief_8m.tscn` cho nhà thủ lĩnh lớn nhất mỗi POI Region 1)
   - `rectangular_hall` (Tường `4.0m`, Mái `2.5m` — `rect_barracks_16x8` xoay sẵn `90° Y` trong wrapper)
   - `l_shaped_building` (Tường `4.0m`, Mái `2.5m`)
   - `citadel_fortress` (Tường `6.0m`, Mái `4.5m`)
   - `circular_temple` (Tường `6.0m`, Mái `4.5m`)

### Quy ước tự động khi gắn `.glb`/`.tscn` vào `PrefabSlot`:
- Khối giữ chỗ `Walls` và `Roof` tự động ẩn đi (`visible = false`).
- **Sàn (`Floor` tại `Y = 0.08m`) & Bệ móng (`Foundation` tại `Y = 0.00..0.06m`)** mặc định **giữ lại** bên dưới model trừ khi prefab có sẵn node `Floor` hoặc `Foundation`.
- `BuildingPrefabController.gd` tự dò tất cả node mái (`Roof`, `Roof_Upper`, `Roof_*`, `*_Roof`) đưa vào group `"building_roof"` và ẩn/hiện đồng bộ khi nhân vật bước vào vùng `InteriorTrigger` hoặc qua `set_roof_hidden()`.
- Khi prefab có `StaticBody3D` (`HollowWallColliders`), `MapBuilder720` tự tắt `Walls/WallCollider/CollisionShape3D` đặc của placeholder.

---

## 2. Thư mục Cây, Đá & Bụi Tàng Hình (`res://assets/models/scatter/`)
- **9 biến thể cây 2-surface chính thức (`assets/models/scatter/trees/`)**:
  - `20_foliage_tree_ashen_oak_{gold,green,red}.glb`
  - `21_foliage_tree_crimson_cypress_{gold,green,red}.glb`
  - `22_foliage_tree_tribal_pine_{gold,green,red}.glb`
  - Được ghép đủ 2 surface (`Trunk` + `Leaves`, `use_colors = false`), phân bổ theo chủ đề 6 vùng vào `StaticScatter/TreeVariants/TreeVariant_*` với công thức chiều cao `trunk_h + canopy_r * 1.4` (`TreeTrunksMultiMesh` & `TreeCanopiesMultiMesh` vẫn giữ đủ `1,926` instance ở trạng thái ẩn để bảo toàn `AC-5`). *(Còn thiếu 6/15 biến thể cây theo spec gốc.)*
- **`stealth_bush.glb`** *(tùy chọn — hiện đang thiếu `.glb`, dùng `ArrayMesh` bụi cây mặc định)*:
  - Pivot đáy-tâm `(0, 0, 0)`, không có collider (`StealthBushes` xử lý vùng ẩn thân `160` bụi).
- **`rock.glb`** *(tùy chọn — `prop_rock_cluster_small` chưa có `.glb`, dùng `_create_rock_array_mesh()`)*.

---

## 3. Thư mục Tường & Cổng (`res://assets/models/walls/`)
- **Tường chia khu (`divider_wall`)**:
  - `13_wall_divider_4m_a.glb`, `15_wall_divider_4m_b.glb`, `16_wall_gate_4m_closed.glb`, `14_wall_gate_4m_open.glb` (đoạn chuẩn dài `4.0m`, gốc đáy-trái tại `X = 0..4m, Y = 0`).
  - `prefab_wall_corner_4m_dark.glb` (`WallCornerMultiMesh`): Tự động đặt tại các góc nối/chuyển hướng của `divider_wall` (tránh cổng mở và `road_mask.png`).
- **Tường sân thấp đô thị (`courtyard_low_wall_4m.glb`, tùy chọn — chưa có `.glb`, dùng tường đá + song sắt procedural)**.

---

## 4. Thư mục Vật Thể Gameplay & Bối Cảnh (`res://assets/models/props/`)
- **Vật thể tương tác (`props/interactables/`, `Interactables720`)**:
  - `10_iron_chest.glb` (`NormalChests`), `12_gold_chest_closed.glb` (`GoldenChests` — 4 rương vàng tại 4 POI chuẩn), `13_gold_chest_open.glb` (trạng thái mở / preview), `08_wooden_crate.glb`, `09_wooden_barrel.glb`, `17_wooden_barricade.glb`.
- **Vật thể môi trường & Landmark (`props/environment/`, `MapProps720` — 14 MultiMesh batch)**:
  - Nhóm cơ bản (9): `01_park_bench.glb`, `02_rocks_and_pillar.glb`, `03_magma_rock.glb`, `04_mine_cart.glb`, `05_hanging_cage.glb`, `06_tombstones.glb`, `07_beast_skeleton.glb`, `18_runic_altar_pedestal.glb`, `19_knight_statue.glb`.
  - Nhóm mở rộng (5): `prop_market_counter.glb` (`KHU CHỢ` & 3 Mystery Shop), `prop_stone_planter_bed.glb` (2-surface `Planter_Base` + `Planter_Tree` tại quảng trường `urban_compound`), `prefab_cliff_spire_12m.glb` (đỉnh núi biên không đi được), `street_lamp.glb`, `potted_plants.glb`.
- **Quy tắc `AC-15` cập nhật**:
  - **`sample.glb`** (`res://assets/models/staging/sample.glb`) vẫn bị **cấm tuyệt đối** khỏi `Map720.tscn` và scene tree.
  - **`street_lamp.glb` (`StreetLampsMultiMesh`)** và **`potted_plants.glb` (`PottedPlantsMultiMesh`)** được phép đặt **chỉ trong các POI `urban_compound`** (tuyệt đối không đặt sang `ruin_rim` hoặc lấn `road_mask.png` / `-Z` blind alleys).

---

## 5. Thư mục Nhân vật (`res://assets/models/characters/`)
- **`MaleRoverMage.tscn`** bọc `male_rover_mage_final.glb` và gắn `scripts/gameplay/Hero/MaleRoverVisual.gd`:
  - Tự ẩn 3 mesh morph nội bộ (`bai2_bai2Mat*`, `Cheek_CheekMat*`, `MI_Eyes__MI_Eyes_Mat*`).
  - Chuẩn hóa chiều cao `1.80m` trên node con `Model` với bàn chân chạm `Y = 0.0` (giữ root `(0, 0, 0)` cho walk-bobbing).
  - Hỗ trợ `set_stealth(bool)` bằng `TRANSPARENCY_ALPHA_HASH` (`alpha = 0.42`) tương thích `GL Compatibility`.

---

## 6. Thư mục Texture PBR Mặt Đất & Sàn (`res://assets/textures/terrain720/`)
Khi chưa có ảnh, `terrain_720.gdshader` và `building_floor_720.gdshader` tự dựng vân đá lát, vân gỗ, cỏ và vách đá kèm Normal/Roughness giả lập (và tự trộn Contact-AO + vùng `urban_compound` vs `ruin_rim` từ `ground_layout_mask.png`). Bộ 5 texture PBR seamless hiện có:
- **Đất/Cỏ**: `ground_albedo.png`, `ground_normal.png`, `ground_roughness.png`, `grass_albedo.png`, `grass_normal.png`, `grass_roughness.png`
- **Đường đá lát**: `road_albedo.png`, `road_normal.png`, `road_roughness.png`
- **Vách núi/Đá**: `cliff_albedo.png`, `cliff_normal.png`, `cliff_roughness.png`
- **Sàn nhà**: `floor_albedo.png`, `floor_normal.png`, `floor_roughness.png`
