# 2D-to-3D Map Conversion Strategy & 3D Asset Request Specification (`720 × 720 m` — *Vương Đô Tro Tàn – Solmourne*)

**Project**: `D:\5_Projcet\SurvivalHeroes_Godot`  
**Target Engine**: Godot `4.7.2.stable.mono` (`GL Compatibility`, `Jolt Physics`, C# `.NET 8.0` + GDScript `@tool`)  
**World Scale**: `720.0 × 720.0 m` (`X, Z ∈ [-360.0, +360.0]`, `1 unit = 1 meter`)  
**Primary Mask Source**: `media_1796554074706_a4048122.jpg` (`1024 × 957` RGB semantic mask)  
**Automation Contract**: `media_1796554390382_791f15d8.png` (5-layer 2D-to-3D automation table)  
**POI & Region Authority**: `Assets/MapData/source_map_2d.png` (`700 × 350` 22-POI reference map)

---

## 1. End-to-End 2D-to-3D Map Conversion Strategy

### 1.1 Architecture & Data Flow Overview

The `720 × 720 m` map pipeline separates **automated spatial extraction & grayboxing** (Python + Godot 4.7.2) from **AI-assisted 3D asset production & PBR optimization** (Kaggle GPU T4 × 2 + Blender 4.x), converging cleanly at a deterministic `PrefabSlot` hot-swap boundary inside `Scenes/Map720.tscn`. The legacy `180 × 180 m` prototype (`Scenes/MainArena.tscn`, `Tools/extract_map_data.py`, `Assets/MapData/`, `Scripts/Tools/MapGenerator3D.gd`) remains intact and unbroken while the new `720 × 720 m` pipeline writes strictly into `Assets/MapData720/` and `Scenes/Map720.tscn`.

```text
[1] 2D Semantic Inputs
    ├── media_1796554074706_a4048122.jpg (1024x957: White ground, Black cliffs/walls, Thin yellow roads, Solid yellow buildings)
    ├── media_1796554390382_791f15d8.png (5-row Automation Spec Table)
    └── Assets/MapData/source_map_2d.png (6 Regions, 22 Vietnamese POIs, 3 Mystery Shops, 4 Golden Chests)
            │
            ▼
[2] Python 3.14 Extraction Pipeline (Tools/extract_semantic_map_720.py + validate_semantic_map_720.py)
    ├── Resample mask -> 1024x1024 (0.703125 m/px)
    ├── Luminance partition (lum < 128 obstacle vs lum >= 128 non-obstacle) + border flood-fill (4 exterior corners)
    ├── Morphological disk(r=4) opening + bounded dilation -> separate solid buildings vs thin road network
    ├── Rotating-calipers ConvexHull OBB -> exact (x, z, width_m, depth_m, rot_y = -angle_rad) & shape_category
    ├── 2.0 m cell (360x360) greedy rectangle merge -> obstacle_colliders.json
    └── Outputs -> Assets/MapData720/{heightmap.png, road_mask.png, region_mask.png, walkable_mask.png,
                                       poi_manifest.json, obstacle_colliders.json, debug_preview.png}
            │
            ▼
[3] Godot 4.7.2 GL Compatibility Scene Builder (Scripts/Tools/MapBuilder720.gd + Shaders/terrain_720.gdshader)
    ├── Terrain720: 3x3 chunked ArrayMesh (120x120 quads/chunk = 14,641 verts < 65,535 16-bit limit)
    │              + HeightMapShape3D (361x361, scale=(2, 1, 2)) + 6-biome & road GL Compatibility shader
    ├── ObstacleColliders: StaticBody3D + BoxShape3D barriers from obstacle_colliders.json
    ├── POIs/Region_<id>_<key>/<BuildingName>/: separated Walls + WallCollider + Roof + PrefabSlot
    └── POILabels: 22 Label3D markers (including Mystery Shops #1-#3 and 4 Golden Chests)
            │
            ▼
[4] External AI 3D Generation & Blender PBR Pipeline (User Workflow)
    ├── Kaggle T4 x2 (TRELLIS / Hi3DGen / Hunyuan3D) -> raw high-poly meshes (neutral overcast lighting)
    ├── Blender 4.x cleanup -> 4.0m grid snap, part separation (Roof/Walls, Lid/Body), pivots, decimation
    ├── Cycles bake -> BaseColor (no cast shadows), Normal (+Y OpenGL), packed ORM (R=AO, G=Roughness, B=Metallic)
    └── Export .glb (glTF 2.0, 1 unit = 1m, Ctrl+A All Transforms) -> res://assets/models/
            │
            ▼
[5] Prefab Hot-Swapping & Gameplay Automation Hooks
    ├── MapBuilder720.prefab_library[prefab_slot] replaces placeholder Walls/Roof meshes inside PrefabSlot
    ├── Interior Roof-Hide / Fade trigger on separated Roof node
    ├── Destructible crates/barrels & rear-hinged openable Golden Chests
    ├── Stealth bushes (Fog-of-War concealment Area3D), Safe Zone (720m), Tactical Minimap
    └── MultiMeshInstance3D procedural foliage, rock & prop scatter masked by walkable_mask & road_mask
```

### 1.2 Mapping the 5 Automation Specification Layers (`media_1796554390382_791f15d8.png`)

| # | 2D Mask Element | Semantic Rule & Python Extraction | Godot 4.7.2 Automation (`GL Compatibility`) |
| :--- | :--- | :--- | :--- |
| **1** | **White Ground** (*Nền trắng — Mặt đất đi lại*) | `lum >= 128` inside octagonal perimeter (`walkable_mask = 255`), strictly clamped to `heightmap = 0` (`Y = 0.0 m`). Nearest-anchor Voronoi partition across 6 canonical biomes (`region_mask.png`). | **`720 × 720 m` Native Heightmap Terrain** (`Terrain720` `3×3` chunked `ArrayMesh` + `HeightMapShape3D`) because `Terrain3D` addon is not installed and `GL Compatibility` requires lightweight 16-bit indexed meshes. `Shaders/terrain_720.gdshader` paints 6 distinct dirt/grass biome palettes via `region_mask.png` (`filter_nearest` / 4-tap blend). |
| **2** | **Black Regions & Lines** (*Mảng & nét đen — Núi, vách đá, tường bao*) | Non-yellow pixels with `lum < 128` become `obstacle`; exterior 4 triangular corners outside the octagonal border are flood-filled from image edges and elevated to `235–255` (`heightmap.png`), interior cliffs/walls to `160–225`. Greedy `2.0 m` (`360×360`) merge outputs `obstacle_colliders.json`. | **1:1 Cliff Relief & Auto Collision Barriers**: Vertex shader / CPU height displacement elevates mountains, canyon ridges, and perimeter walls `1:1` (`max_cliff_height = 16.0 m`), while `ObstacleColliders` (`StaticBody3D` + `BoxShape3D`) automatically seals every cliff, canyon wall, and perimeter boundary. |
| **3** | **Thin Yellow Strokes** (*Vạch vàng mảnh — Đường đi*) | Yellow mask `(R>155) & (G>115) & (B<115) & ((R-B)>65)` minus dilated solid building cores (`disk(r=4)` + geodesic reconstruction), speck-filtered (`>= 12 px`) into `road_mask.png` with `0` overlap on building cores. | **Auto-Painted Road Surface**: `terrain_720.gdshader` blends compacted dirt trails (outer/tribal/crypt regions) and weathered cobblestone flagstones (Central Citadel, Gold Town, Cathedral) strictly along `road_mask.png`, with subtle edge curb/wear variation. |
| **4** | **Solid Yellow Blocks** (*Khối vàng đặc — Nhà cửa, pháo đài, điện*) | Morphological opening (`r=4`) + bounded reconstruction extracts every distinct structure (`~106–111` footprints). Rotating calipers on `ConvexHull` compute `(x, z)`, `(width_m, depth_m)`, `rot_y = -angle_rad`, `shape_category`, and `prefab_slot` into `poi_manifest.json`. | **Oriented Placeholders & `.glb` Prefab Slots**: `MapBuilder720.gd` spawns `<BuildingName>` under `POIs/Region_<id>_<key>/` at exact `(x, 0, z)` and `rotation.y = rot_y`, with separated `Walls`, `WallCollider`, `Roof`, and `PrefabSlot` ready for `.glb` replacement. |
| **5** | **Unmapped Props & Gameplay** (*Đồ trang trí & Gameplay — Chưa vẽ trên ảnh 2D*) | `walkable_mask.png`, `road_mask.png`, `region_mask.png`, and building OBBs define valid scatter zones (`walkable && !road && !inside_building_obb`). | **Gameplay & Scatter Plan (Section 5)**: Roof-hide on entry, destructible crates/barrels, openable Golden Chests, stealth bushes, Safe Zone (`360 m` half-extent), minimap, and seeded `MultiMeshInstance3D` tree/bush/rock scatter. |

### 1.3 Coordinate, Grid & Rotation Contract

- **World Space**: Centered at `(0.0, 0.0, 0.0)`; `WORLD_SIZE_METERS = 720.0`, `HALF_WORLD = 360.0`; `X ∈ [-360, +360]` (West → East), `Z ∈ [-360, +360]` (North → South), `Y` up (`0.0 m` walkable plane).
- **UV / Pixel Correspondence (`OUT_RES = 1024`)**: `0.703125 m/px`; `u = (x + 360) / 720`, `v = (z + 360) / 720`.
- **Rotation (`rot_y`)**: Primary axis angle `angle_rad` from minimum-area OBB (`width_m >= depth_m`) in image coordinates (`+x` right, `+y` down) maps to Godot right-handed `+Y` rotation via `rot_y = -angle_rad`, normalized to `[-π, +π]`, applied as `Basis(Vector3.UP, rot_y)`.
- **Modular Architectural Grid**: `4.0 m × 4.0 m` bay grid. All enterable doorways, archways, and colonnade passages MUST maintain **`>= 3.0 m` clear width** and **`>= 3.2 m` clear height** to accommodate top-down hero capsules, collision tolerances, and combat dashes without snagging.

---

## 2. Canonical 6 Regions & 22 POIs Reference Map (`source_map_2d.png`)

All `poi_manifest.json` entries, `region_mask.png` biome zones, Kaggle asset prompts, and Godot prefab libraries MUST conform to these exact 6 region IDs, lossless `region_mask.png` RGB colors, and 22 POI names (with coordinates anchored to actual walkable/landmark centroids on `media_1796554074706_a4048122.jpg`):

| `region_id` | `region_key` | Region Name (VN / EN) | `region_mask.png` RGB | Assigned POIs (22 Total) | Biome Ground & Atmospheric Palette | Dominant Mask Categories |
| :---: | :--- | :--- | :--- | :--- | :--- | :--- |
| **`0`** | `nw_exile_prison` | **Tây Bắc**: Pháo Đài & Ngục Lưu Đày (*NW Exile & Prison*) | `(72, 110, 88)` | **NƠI LƯU ĐÀY** *(Golden Chest #1)*, **NHÀ GIAM** *(Mystery Shop #3)*, **VƯỜN HOA** | Cold damp slate-moss grass, prison flagstones, iron-stained dirt | `square_building`, `rectangular_hall`, `l_shaped_building`, `citadel_fortress`, `cliff_wall_barrier` |
| **`1`** | `ne_tribal_ruins` | **Bắc & Đông Bắc**: Bộ Lạc & Di Tích Tiên Tổ (*NE Tribal & Ruins*) | `(64, 152, 168)` | **BỘ LẠC MAN TỘC** *(Golden Chest #2)*, **DI TÍCH THẤT LẠC**, **DI TÍCH TIÊN TỔ** *(Golden Chest #3)*, **VỰC SÂU HOANG VU** | Teal-moss highland grass, packed earth trails, ancient carved rune stone | `round_hut_cluster`, `square_building`, `cliff_wall_barrier` |
| **`2`** | `center_citadel` | **Trung Tâm**: Quảng Trường & Thành Cổ (*Central Citadel*) | `(148, 138, 120)` | **QUẢNG TRƯỜNG TRUNG TÂM**, **KHU XƯỞNG**, **KHU NHÀ Ở**, **KHU CHỢ** | Ash-gray royal flagstones, cracked plaster courtyards, soot-dusted stone | `citadel_fortress`, `square_building`, `rectangular_hall`, `l_shaped_building`, `cliff_wall_barrier` |
| **`3`** | `west_cathedral` | **Tây**: Giáo Đường Huyết Sắc (*West Crimson Cathedral*) | `(138, 66, 74)` | **GIÁO ĐƯỜNG HUYẾT SẮC** | Crimson-ochre parched soil, dark gothic slate, dried blood-iron stone trim | `citadel_fortress`, `l_shaped_building`, `square_building`, `cliff_wall_barrier` |
| **`4`** | `sw_goldtown_mine` | **Tây Nam**: Tàng Kim Trấn & Khu Mỏ (*SW Gold Town & Mines*) | `(178, 134, 72)` | **TÀNG KIM TRẤN** *(Mystery Shop #2)*, **MỎ KHO BÁU**, **ĐƯỜNG RAY** | Warm ochre mining gravel, timber plank walkways, gilded ore dust | `l_shaped_building`, `square_building`, `rectangular_hall`, `cliff_wall_barrier` |
| **`5`** | `se_crypt_temple` | **Đông & Đông Nam**: Phế Thôn, Nghĩa Địa & Thần Điện (*SE Crypt & Dark Temple*) | `(96, 82, 128)` | **ĐƯỜNG MÒN U ÁM**, **ĐỊA LAO** *(Golden Chest #4)*, **TRẠM GÁC**, **MÊ CUNG HÀI CỐT**, **PHẾ THÔN**, **NGHĨA ĐỊA** *(Mystery Shop #1)*, **THẦN ĐIỆN HẮC ÁM** *(Circular Temple)* | Ashen violet-gray crypt loam, bone-strewn flagstones, obsidian basalt | `circular_temple`, `citadel_fortress`, `l_shaped_building`, `rectangular_hall`, `square_building`, `cliff_wall_barrier` |

---

## 3. Kaggle T4 × 2 AI Generation + Blender PBR Optimization Workflow

### 3.1 Kaggle Dual-T4 (`2 × 16 GB VRAM`) AI 3D Generation Pipeline

1. **Model Selection by Asset Class**:
   - **TRELLIS** (*Microsoft TRELLIS-image-large*): Best for structured architectural silhouettes (`square_building`, `rectangular_hall`, `l_shaped_building`, `circular_temple`, `round_hut_cluster`, Mystery Shop tents). Supports multi-view or clean single-image conditioning with high-precision silhouette fidelity.
   - **Hi3DGen**: Best for crisp hard-surface relief, stone masonry reliefs, modular cliff/wall panels, Golden Chests (`Body` + `Lid`), crates, mining rails, and iron prison cages (strong normal-map surface fidelity).
   - **Hunyuan3D-2 / 2.1**: Best for organic & hero sculpted assets (`Altar`, `Monument`, gnarled trees, stealth bushes, rock clusters, cathedral gargoyle/arch details).
2. **Input Conditioning Rules (Preventing Baked Shadows)**:
   - When generating 2D reference images first (e.g., SDXL / Flux) or passing text/image prompts to TRELLIS / Hunyuan3D / Hi3DGen, enforce **neutral overcast studio lighting (`50%` gray background, soft ambient light, zero harsh sun/cast shadows, zero floor contact shadow baked onto meshes)**.
   - Generate **isolated individual parts** whenever mandatory separation applies: generate `Walls`/`Body` without roof overhang shadows, and generate `Roof` separately (or split cleanly in Blender and repaint/re-bake the occluded top wall rim).
   - On Kaggle `T4 x2`: run inference in `float16`/`bfloat16`, offload unused pipeline stages to CPU, and export raw high-poly meshes as `.glb` or `.obj` + raw textures.

### 3.2 Blender 4.x Optimization, Pivot & PBR Baking Checklist

Execute this exact sequence on every raw AI-generated mesh before exporting to `D:\5_Projcet\SurvivalHeroes_Godot\Assets\Models\Map720\`:

1. **Cleanup & Topology Repair**:
   - Import raw `.glb`/`.obj` -> `Edit Mode` -> `A` -> `M -> Merge by Distance` (`0.002 m`) -> `Mesh -> Clean Up -> Delete Loose` -> `Shift+N` (`Recalculate Outside` normals).
   - Remove internal non-visible floating blobs, thin spikes, or bottom cap faces that clip underground.
2. **Metric Scaling & `4.0 m` Grid Alignment**:
   - Set Scene Units to `Metric`, `Unit Scale = 1.0` (`1 unit = 1 meter`).
   - Resize asset to match its exact target footprint (`width_m × depth_m × height_m`, snapped to `4.0 m` bays for modular walls/buildings; doorways/archways verified `>= 3.0 m` wide × `>= 3.2 m` tall using a `3.0 × 3.2 m` reference cube).
3. **Mandatory Part Separation**:
   - **All enterable buildings**: Separate (`P -> Selection`) into two distinct mesh objects inside the `.glb` root: `Walls` (walls + floor slab + interior trim, with solid inward-facing wall geometry so interiors look complete when the roof hides) and `Roof` (roof shell + eaves + chimney/spire).
   - **All openable chests**: Separate into `Body` (lower chest + iron bands) and `Lid` (upper arched cover + clasp).
4. **Exact Origin / Pivot Placement**:
   - **Modular Wall Pieces & Modular Mining Rails**: Origin `(0, 0, 0)` at **bottom-left front corner** (`min X`, `min Y = 0`, `min Z` or front-left corner of the `4.0 m` bay) so pieces snap edge-to-edge on the `4.0 m` grid without offset math.
   - **Props, Destructibles, Trees, Bushes, Rocks, Huts & Standalone Buildings**: Origin `(0, 0, 0)` at **bottom-center** (`center X`, `min Y = 0`, `center Z`).
   - **Openable Chest `Lid`**: Origin placed precisely on the **rear-hinge axis** (back-bottom edge of `Lid` where it meets `Body` back rim), so local `X`-axis rotation (`0°` closed → `-110°` open) swings cleanly without intersecting `Body`.
5. **Decimation / Retopology to Triangle Budget**:
   - Apply `Decimate` (`Collapse` + `Planar` at `5°`) or `QuadRemesh` + manual bevel/silhouette preservation to hit exact budgets:
     - **Tier 1 (`500–1,200 tris`)**: Crates, barrels, stealth bushes, grass/rock clusters, tombstones, small debris.
     - **Tier 2 (`1,500–3,500 tris`)**: Modular walls, roofs, openable Golden Chests, Mystery Shop tents, biome trees, round huts, small/medium houses.
     - **Tier 3 (`4,000–6,000 tris`)**: Hero assets (`Mystery Shop` full stall, `Altar`, `Monument`, `Thần Điện Hắc Ám` centerpiece, `Giáo Đường Huyết Sắc` facade, `Quảng Trường Trung Tâm` citadel hall).
6. **Non-Overlapping UV Unwrap**:
   - Create a single clean UV map (`UVMap`) with **zero overlapping islands** inside `[0, 1] × [0, 1]` (`Smart UV Project`, Angle Limit `66°`, Island Margin `0.005`, or manual seams along architectural creases).
7. **Cycles PBR Baking (`BaseColor`, `Normal +Y`, `ORM`)**:
   - **Albedo (`*_albedo.png`, sRGB)**: Bake `Diffuse` with **`Color` ONLY** (uncheck `Direct` and `Indirect` lighting passes!). This guarantees **even diffuse lighting with zero baked hard cast shadows**, allowing Godot 4's `DirectionalLight3D` and dynamic lights to cast crisp real-time shadows.
   - **Normal (`*_normal.png`, Linear)**: Bake `Normal` in `Tangent` space with Swizzle **`+X, +Y, +Z`** (OpenGL `+Y` up, required by glTF 2.0 and Godot 4).
   - **ORM (`*_orm.png`, Linear)**: Bake `Ambient Occlusion` (subtle crevice AO only, `Distance = 0.35 m`—never dark cast shadows), `Roughness`, and `Metallic` maps, then pack into RGB channels:
     - **Red (`R`)** = `Ambient Occlusion`
     - **Green (`G`)** = `Roughness`
     - **Blue (`B`)** = `Metallic`
   - Texture sizes: `512 × 512` (Tier 1), `1024 × 1024` (Tier 2), `2048 × 2048` (Tier 3 Hero Assets).
8. **Apply Transforms & glTF 2.0 `.glb` Export**:
   - Select all objects -> `Ctrl + A` -> **All Transforms** (or `Rotation & Scale` after setting exact pivot positions, verifying `Location` is at intended local offset relative to root `(0,0,0)`, `Rotation = (0, 0, 0)`, `Scale = (1, 1, 1)`).
   - Export **glTF 2.0 (`.glb` binary)**: `+Y Up` checked, `Apply Modifiers` checked, `Normals` & `Tangents` checked, `Materials: Export`, using Blender's `Principled BSDF` -> `glTF Material Output` node so `ORM` maps directly to `occlusionTexture` (`R`) and `metallicRoughnessTexture` (`G/B`).

---

## 4. Global Art Direction & Mandatory Technical Rules

### 4.1 Visual Identity — *Vương Đô Tro Tàn – Solmourne*
- **Theme**: Medieval / High–Dark Fantasy (*Ruined Ashen Capital*).
- **Primary Palette**: Weathered ash-gray limestone (`#5B5E63`–`#7C7E80`), soot-stained granite (`#36383D`), charred/dark aged oak (`#3B2D23`–`#4E3A2C`), tarnished antique bronze & muted gold trim (`#8C7042`–`#B9964F`), oxidized iron (`#45494F`), plus restrained biome accents (crimson banners in `west_cathedral`, teal moss/jade totems in `ne_tribal_ruins`, violet-slate crypt moss in `se_crypt_temple`).
- **Lighting Integrity Rule**: **No baked directional cast shadows, ground shadows, or harsh highlights in any Albedo/BaseColor texture.** Surface crevices use subtle high-frequency micro-AO in the `ORM.R` channel only; all macro shadows come dynamically from Godot 4 `DirectionalLight3D` and local point lights.

### 4.2 Non-Negotiable Technical Contract (Enforced Across Every Category)
- **Format**: `.glb` (glTF 2.0 binary), `+Y Up`, embedded or linked PBR (`BaseColor`, `Normal +Y`, `ORM`).
- **Scale & Transforms**: `1 unit = 1 meter`; `Ctrl+A` **All Transforms** applied (`Scale = (1,1,1)`, `Rotation = (0,0,0)`).
- **Pivots**:
  - Modular wall pieces & modular rails: **bottom-left corner** `(0, 0, 0)`.
  - Props, destructibles, trees, bushes, rocks, round huts, standalone buildings: **bottom-center** `(0, 0, 0)` (`Y = 0` ground plane).
  - Openable chest lids: **rear-hinge pivot** on back seam edge.
- **Part Separation**:
  - Enterable buildings: **mandatory** separate `Walls` and `Roof` child nodes.
  - Openable chests: **mandatory** separate `Body` and `Lid` child nodes.
- **Modular Grid & Doorway Clearance**: `4.0 m` modular bay grid; every doorway, archway, and passage **`>= 3.0 m` wide** (`>= 3.2 m` tall).

---

## 5. Complete 3D Asset Request Catalog & AI Prompt Templates

### Part A — Masked Structural Categories (Yellow & Black Mask Regions)

---

#### Category A1: `square_building` — Modular & Compact Stone/Timber Houses
- **Mapped Regions & POIs**: All 6 regions (`Khu Nhà Ở`, `Khu Chợ`, `Tàng Kim Trấn`, `Phế Thôn`, `Trạm Gác`, `Nơi Lưu Đày`, `Đường Mòn U Ám`, `Vườn Hoa`, `Giáo Đường Huyết Sắc`).
- **Manifest `prefab_slot` Key**: `square_building_slot`
- **Asset Variant IDs**: `prefab_square_house_8x8`, `prefab_square_guardhouse_8x8`, `prefab_square_market_stall_8x8`, `prefab_square_ruin_8x8`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, `Scale = (1,1,1)`, `Rotation = (0,0,0)`.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` for standalone `8 × 8 m` / `12 × 12 m` footprints; **bottom-left corner** `(0, 0, 0)` for individual `4.0 m` modular wall segments (`wall_straight_4m`, `wall_doorway_4m`, `wall_window_4m`, `wall_corner_4m`).
- **Part Separation**: Mandatory **`Walls`** (stone plinth, timber-framed plaster walls, interior stone floor, `>= 3.0 m` wide arched doorway) and **`Roof`** (pitched weathered slate/shingle roof + dormer + eaves overhang). Both sit inside `PrefabSlot`.
- **Modular Grid & Clearance**: `8.0 × 8.0 m` or `12.0 × 12.0 m` (`2×2` / `3×3` bays on `4.0 m` grid); doorway width **`3.2 m`**, height **`3.4 m`**.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** total (`Walls <= 2,200 tris`, `Roof <= 1,300 tris`). Textures: `1024 × 1024` `BaseColor`, `Normal (+Y)`, `ORM (R=AO, G=Rough, B=Metal)`.
- **Art Direction**: *Solmourne* weathered gray ashlar stone base, dark charred oak half-timbering, cracked muted beige plaster, mossy slate roof tiles, tarnished bronze lanterns (unlit or emissive mask).
- **AI Prompt Template (TRELLIS / Hi3DGen)**:
  > *"Medieval dark fantasy small square stone-and-timber house, Solmourne ruined capital style, weathered gray stone base, dark charred oak beams, cracked plaster walls, wide arched doorway opening on front face, modular game asset, clean flat bottom, neutral overcast diffuse studio lighting, no cast shadows, no ground plane, orthogonal 3/4 view, realistic PBR material separation."* *(Generate Roof separately as: "Steep pitched medieval slate shingle roof cap with weathered dark wood eaves and stone chimney, hollow underside, neutral diffuse lighting, no shadows.")*

---

#### Category A2: `rectangular_hall` — Long Workshops, Barracks & Storage Halls
- **Mapped Regions & POIs**: `Khu Xưởng`, `Nơi Lưu Đày`, `Mỏ Kho Báu`, `Phế Thôn`, `Đường Mòn U Ám`, `Khu Chợ`, `Vườn Hoa`, `Mê Cung Hài Cốt`.
- **Manifest `prefab_slot` Key**: `rectangular_hall_slot`
- **Asset Variant IDs**: `prefab_rect_workshop_16x8`, `prefab_rect_barracks_16x8`, `prefab_rect_minehouse_12x8`, `prefab_rect_crypt_hall_12x8`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied (`Scale = 1,1,1`, `Rotation = 0,0,0`).
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`) for assembled hall prefab; **bottom-left corner** `(0, 0, 0)` for `4.0 m` modular wall bays used to extend halls (`12×8 m`, `16×8 m`, `20×12 m`).
- **Part Separation**: Mandatory **`Walls`** (stone buttresses, double entrance portals on long & short axes, interior timber support pillars, plank floor) and **`Roof`** (gabled slate/corrugated metal-trimmed roof with ridge beam & vents).
- **Modular Grid & Clearance**: `12 × 8 m` (`3×2` bays) or `16 × 8 m` (`4×2` bays) on `4.0 m` grid; double-door archways **`3.4 m` wide × `3.5 m` tall** on at least two opposite faces for smooth traversal.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** (`Walls <= 2,300 tris`, `Roof <= 1,200 tris`). Textures: `1024 × 1024` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Heavy weathered stone buttresses, soot-darkened workshop beams, tarnished bronze rivets, chipped roof shingles; zero baked directional cast shadows in Albedo.
- **AI Prompt Template (Hi3DGen / TRELLIS)**:
  > *"Medieval dark fantasy rectangular stone guild hall and smithy workshop, Solmourne style, 2:1 rectangular footprint, thick weathered gray stone buttresses, dark aged oak timber framing, two wide 3.4m arched doorways on front and back, flat stone interior floor, even overcast lighting, zero cast shadows, clean game-ready 3D asset."*

---

#### Category A3: `l_shaped_building` — L-Shaped Courtyard Compounds & Corner Ruins
- **Mapped Regions & POIs**: `Khu Nhà Ở`, `Tàng Kim Trấn`, `Khu Chợ`, `Giáo Đường Huyết Sắc`, `Mê Cung Hài Cốt`, `Phế Thôn`, `Nơi Lưu Đày`.
- **Manifest `prefab_slot` Key**: `l_shaped_building_slot`
- **Asset Variant IDs**: `prefab_lshape_townhouse_16x16`, `prefab_lshape_tavern_16x12`, `prefab_lshape_ruin_12x12`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` of the L-shape bounding box (`Y = 0`) matching `poi_manifest.json` OBB center; **bottom-left corner** for modular `4.0 m` L-corner wall pieces (`wall_corner_inner_4m`, `wall_corner_outer_4m`).
- **Part Separation**: Mandatory **`Walls`** (both wings + inner courtyard corner + interior flagged floor + `>= 3.0 m` courtyard doorway) and **`Roof`** (intersecting L-hipped/gabled slate roof assembly).
- **Modular Grid & Clearance**: Built strictly on `4.0 m` bays (`12×12 m` or `16×12 m` L-wing thickness `4.0 m` or `8.0 m`); inner courtyard corner clearance and doorways **`>= 3.0 m` wide**.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** (`Walls <= 2,200 tris`, `Roof <= 1,300 tris`). Textures: `1024 × 1024` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Asymmetric medieval burgher house / ruined manor wing, weathered limestone quoins, dark oak balcony brackets, tarnished brass signage brackets, neutral even lighting.
- **AI Prompt Template (TRELLIS)**:
  > *"L-shaped medieval dark fantasy courtyard townhouse, Solmourne aesthetic, weathered gray stone walls with dark wood upper framing, inner corner arched doorway 3m wide, flat base, isolated on neutral gray background, soft uniform ambient lighting without shadows."*

---

#### Category A4: `round_hut_cluster` — Tribal Round Huts & Totem Shelters
- **Mapped Regions & POIs**: Region `1` (`ne_tribal_ruins`): `BỘ LẠC MAN TỘC`, `DI TÍCH THẤT LẠC`, `DI TÍCH TIÊN TỔ`, `VỰC SÂU HOANG VU`.
- **Manifest `prefab_slot` Key**: `round_hut_cluster_slot`
- **Asset Variant IDs**: `prefab_round_hut_single_6m`, `prefab_round_hut_chief_8m`, `prefab_round_ruin_pavilion_8m`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`) for each circular hut/pavilion.
- **Part Separation**: Mandatory **`Walls`** (circular stone-and-mud low wall, rough-hewn timber posts, woven reed/hide wall panels, `3.0 m` wide entrance gap) and **`Roof`** (conical thatched/hide-and-timber roof with bone/bronze finial).
- **Modular Grid & Clearance**: Sized to `6.0 m` (`1.5` bays) or `8.0 m` (`2.0` bays) diameter; wide tribal entrance gap **`>= 3.0 m` wide × `3.2 m` tall**; cluster spacing leaves `>= 3.0 m` walkways between adjacent huts.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** (`Walls <= 1,900 tris`, `Roof <= 1,400 tris`). Textures: `1024 × 1024` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: *Solmourne* northern barbarian/ancestral style—moss-tinted weathered granite plinths, dark charred pine logs, muted weathered leather/thatch, tarnished bronze totem rings, zero baked shadows.
- **AI Prompt Template (Hunyuan3D / TRELLIS)**:
  > *"Dark fantasy tribal round hut, low weathered mossy stone base wall with dark timber posts and 3m wide entrance opening, dark weathered wood interior floor, neutral overcast lighting, no cast shadows, game-ready 3D model."* *(Roof separately: "Conical dark fantasy thatched and hide tribal hut roof with wooden rafters and tarnished bronze ring apex, neutral diffuse lighting, no shadows.")*

---

#### Category A5: `circular_temple` — *Thần Điện Hắc Ám* (Sun-Ray Circular Dark Temple)
- **Mapped Regions & POIs**: Region `5` (`se_crypt_temple`): **`THẦN ĐIỆN HẮC ÁM`** (SE landmark, `~(+289, +309)` on `720 m` mask, `~7,896 px` notched sun-ray circular footprint `~72 × 70 m` outer precinct).
- **Manifest `prefab_slot` Key**: `circular_temple_slot`
- **Asset Variant IDs**: `prefab_circular_temple_sunray` (plus modular `4.0 m` curved outer colonnade pier `prefab_temple_radial_pier_4m`).
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` at the exact center of the circular temple sanctuary (`Y = 0`).
- **Part Separation**: Mandatory **`Walls`** (notched sun-ray stepped stone dais, 12–16 radial obsidian-granite buttress piers with `>= 4.0 m` radial walkways between every ray, carved central sunken ring floor) and **`Roof`** (segmented dark bronze & obsidian dome/ring canopy with central oculus, hides cleanly when heroes enter the inner sanctuary).
- **Modular Grid & Clearance**: Built on concentric `4.0 m` radial rings; radial sun-ray passages between pillars **`>= 3.5 m`–`4.5 m` wide** (`>= 4.0 m` tall) so multi-hero teamfights flow seamlessly through all 12/16 spokes.
- **Triangle Budget**: **Tier 3 Hero Asset (`4,000–6,000 tris`)** for central sanctuary (`Walls <= 3,800 tris`, `Roof <= 2,200 tris`); radial modular piers **Tier 2 (`1,500–2,500 tris`)**. Textures: `2048 × 2048` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Monumental *Solmourne* dark-fantasy obsidian-gray masonry, tarnished antique gold sun-ray inlays, cracked violet-slate dais steps, bronze brazier pedestals (no baked shadow gradients).
- **AI Prompt Template (TRELLIS / Hunyuan3D)**:
  > *"Monumental dark fantasy circular sun-ray stone temple sanctuary, Solmourne style, 12 radial weathered dark gray granite buttress piers spaced widely around a central circular dais, tarnished antique bronze rune inlays, wide 4m arched passages between every pier, flat stepped stone floor, even ambient lighting, no baked shadows."*

---

#### Category A6: `citadel_fortress` — Royal Citadels, Crimson Cathedral & Prison Keeps
- **Mapped Regions & POIs**:
  - Region `2`: **`QUẢNG TRƯỜNG TRUNG TÂM`** (Central Grand Hall)
  - Region `3`: **`GIÁO ĐƯỜNG HUYẾT SẮC`** (West Crimson Cathedral)
  - Region `0`: **`NHÀ GIAM`** / **`VƯỜN HOA`** Fortress Hall
  - Region `5`: **`ĐỊA LAO`** Sunken Keep
- **Manifest `prefab_slot` Key**: `citadel_fortress_slot`
- **Asset Variant IDs**: `prefab_citadel_central_hall`, `prefab_citadel_crimson_cathedral`, `prefab_citadel_prison_keep`, `prefab_citadel_crypt_keep`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` for landmark centerpiece assemblies; **bottom-left corner** `(0, 0, 0)` for modular `4.0 m` fortress wall bays (`wall_citadel_4m`, `gate_citadel_4m`, `buttress_4m`).
- **Part Separation**: Mandatory **`Walls`** (fortified stone bastions, arched nave/hallways, interior checkered stone floor, `>= 3.6 m` wide grand portal archways) and **`Roof`** (ribbed gothic slate roof, broken parapet crowns, tarnished gold spire/cupola).
- **Modular Grid & Clearance**: Footprint built on `4.0 m` multiples (`24×24 m` to `48×36 m`); all doorways, nave aisles, and courtyard gates **`>= 3.5 m` wide × `>= 4.0 m` tall**.
- **Triangle Budget**: **Tier 3 Hero Asset (`4,000–6,000 tris`)** (`Walls <= 3,800 tris`, `Roof <= 2,200 tris`). Textures: `2048 × 2048` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: *Solmourne* grandeur in ruin—tall ash-gray gothic arches, scorched marble inlays, tarnished gold relief trim, weathered crimson-dyed slate accents (`Giáo Đường Huyết Sắc`), rusted iron portcullis frames (`Nhà Giam`/`Địa Lao`), neutral diffuse lighting.
- **AI Prompt Template (Hunyuan3D / Hi3DGen)**:
  > *"Grand medieval dark fantasy gothic cathedral and ruined royal citadel keep, Solmourne style, weathered ash-gray carved stone buttresses, tall 4m wide pointed archways, tarnished bronze trim, interior flagged stone floor, neutral overcast lighting, zero cast shadows, clean modular game architecture."*

---

#### Category A7: `cliff_wall_barrier` — Perimeter Cliffs, Canyon Ridges & Interior Divider Walls
- **Mapped Regions & POIs**: All black mask pixels (`lum < 128`)—octagonal outer mountain rim, canyon walls around `Vực Sâu Hoang Vu` & `Mê Cung Hài Cốt`, and straight interior city divider walls around `Quảng Trường Trung Tâm`, `Khu Nhà Ở`, `Khu Chợ`, and `Đường Mòn U Ám`.
- **Manifest Binding**: Environmental / `ObstacleColliders` barrier kit (not emitted as a `poi_manifest.json` `prefab_slot`).
- **Asset Variant IDs**: `prefab_wall_divider_4m`, `prefab_wall_gate_4m`, `prefab_wall_corner_4m`, `prefab_cliff_outcrop_8m`, `prefab_cliff_spire_12m`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**:
  - Modular city/citadel divider walls (`4.0 m` long × `1.5–2.0 m` thick × `4.0–6.0 m` tall): **Bottom-left corner** `(0, 0, 0)`.
  - Cliff/boulder barrier meshes (placed along `obstacle_colliders.json` borders): **Bottom-center** `(0, 0, 0)`.
- **Part Separation**: Single exterior hull mesh (`Walls` or `CliffBody`)—non-enterable solid barrier; gate segments (`prefab_wall_gate_4m`) leave a **`>= 3.2 m` clear arched passage**.
- **Modular Grid & Clearance**: Exact `4.0 m` bay length (`4.0 m`, `8.0 m`, `12.0 m` multiples); corner pieces snap cleanly at `90°` and `45°` octagonal angles.
- **Triangle Budget**: Modular `4.0 m` wall pieces **Tier 2 (`1,500–2,500 tris` max, ideally `800–1,600 tris` for instancing)**; cliff clusters **Tier 1–2 (`800–2,400 tris`)**. Textures: `1024 × 1024` tileable `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Fractured dark basalt & weathered limestone strata, jagged cliff silhouettes matching `Terrain720` cliff shader tones, crenellated dark fortress parapets, even diffuse lighting.
- **AI Prompt Template (Hi3DGen)**:
  > *"Modular 4-meter medieval dark fantasy ruined fortress stone wall segment, Solmourne style, weathered ash-gray ashlar blocks, broken crenellated top, square 4m footprint aligned to grid, neutral flat lighting, no shadows, tileable PBR game asset."*

---

### Part B — Unmapped Gameplay Props, Hero Interactables & Foliage (Not Drawn on 2D Mask)

---

#### Category B1: Destructible Crates, Barrels & Wooden Barricades
- **Mapped Regions & POIs**: Scattered in `Khu Xưởng`, `Khu Chợ`, `Tàng Kim Trấn`, `Mỏ Kho Báu`, `Phế Thôn`, `Trạm Gác`, and alleyways across all 6 regions.
- **`prefab_slot` / Asset IDs**: `prop_destructible_crate`, `prop_destructible_barrel`, `prop_destructible_barricade`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`~1.0 × 1.0 × 1.1 m` crate/barrel; `~2.4 × 0.8 × 1.2 m` barricade), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Intact `Body` mesh (plus optional pre-fractured `DebrisPieces` node or swap-on-destroy fragment `.glb`).
- **Modular Grid & Clearance**: Placed clear of `>= 3.0 m` doorway centers so pathing remains unobstructed.
- **Triangle Budget**: **Tier 1 (`500–1,200 tris`)** per prop. Textures: `512 × 512` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Charred dark oak planks, rusted iron bands, tarnished bronze nail heads, subtle ash dust; neutral diffuse albedo.
- **AI Prompt Template (Hi3DGen)**:
  > *"Medieval dark fantasy wooden supply crate with rusted iron straps and corner brackets, weathered dark oak planks, compact 1m cube, clean flat bottom, neutral overcast studio lighting, no cast shadows, low-poly game prop."*

---

#### Category B2: Openable Golden Chests (*Hòm Hoàng Kim*)
- **Mapped Regions & POIs**: **4 Canonical Locations**: `NƠI LƯU ĐÀY` (Region 0), `BỘ LẠC MAN TỘC` (Region 1), `DI TÍCH TIÊN TỔ` (Region 1), `ĐỊA LAO` (Region 5).
- **`prefab_slot` / Asset IDs**: `prop_golden_chest`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`~1.6 × 1.0 × 1.15 m`), All Transforms applied.
- **Pivot Placement**:
  - `Body`: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
  - `Lid`: **Exact rear-hinge pivot** on the back hinge pin axis `(0, 0.68, -0.46)` so rotating `Lid.rotation_degrees.x` from `0°` to `-110°` opens cleanly.
- **Part Separation**: **Mandatory separation** of **`Body`** (ornate chest basin + interior gold-coin/velvet recess) and **`Lid`** (domed lid + bronze lockplate + lion/sun crest).
- **Modular Grid & Clearance**: Centered inside `>= 4.0 m` plaza alcoves with `>= 3.0 m` player interaction clearance around it.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** (`Body <= 2,000 tris`, `Lid <= 1,500 tris`). Textures: `1024 × 1024` `BaseColor`, `Normal (+Y)`, `ORM` (high Metallic `B` on gold filigree).
- **Art Direction**: Heavy dark ebony-oak body wrapped in tarnished antique gold reliefs and Solmourne royal crests, jewel/runic clasp, even diffuse lighting without baked glow or cast shadows.
- **AI Prompt Template (Hi3DGen / Hunyuan3D)**:
  > *"Ornate medieval fantasy royal golden treasure chest, dark ebony wood planks bound in heavy carved antique gold filigree and tarnished bronze hinges, arched lid, flat base, neutral studio lighting without shadows, clean game asset."* *(Separate `Lid` and `Body` in Blender and set rear-hinge pivot on `Lid`.)*

---

#### Category B3: Mystery Shop Tents & Hero Stall (*Lều Thần Bí #1, #2, #3*)
- **Mapped Regions & POIs**: **3 Canonical Locations**: `#1 NGHĨA ĐỊA` (Region 5), `#2 TÀNG KIM TRẤN` (Region 4), `#3 NHÀ GIAM` (Region 0) — matching `MysteryShopTent3D` (`ISwitchable`).
- **`prefab_slot` / Asset IDs**: `hero_mystery_shop_tent_tier2` (standard tent shell), `hero_mystery_shop_full_stall` (hero landmark stall).
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`~4.5 × 4.5 × 4.2 m`), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Separate **`Body`** (timber counter, arcane lantern racks, potion crates, rugs) and **`Roof`** (ornate peaked blue-and-gold mystic canopy, supporting optional rotation/fade or hover animation like `MysteryShopTent3D`).
- **Modular Grid & Clearance**: `4.0 × 4.0 m` footprint pad with `>= 3.0 m` open shopfront approach.
- **Triangle Budget**:
  - Tent shell variant: **Tier 2 (`1,500–3,500 tris`)**.
  - Full Hero Mystery Shop Stall: **Tier 3 (`4,000–6,000 tris`)**. Textures: `1024 × 1024` (Tier 2) / `2048 × 2048` (Tier 3).
- **Art Direction**: Weathered dark oak merchant wagon/stall frame, deep cerulean-blue & muted gold cloth canopy (echoing the signature blue Mystery Shop icon on `source_map_2d.png`), tarnished brass scales & relic shelves, neutral diffuse albedo.
- **AI Prompt Template (TRELLIS / Hunyuan3D)**:
  > *"Medieval fantasy traveling mystic merchant stall and peaked tent, dark oak wooden counter with potion jars and weapon racks, deep blue and tarnished gold trimmed canvas awning, Solmourne dark fantasy style, neutral overcast lighting, no cast shadows."*

---

#### Category B4: Hero Landmarks — Ancient Altar & Fallen Kingdom Monument
- **Mapped Regions & POIs**: `QUẢNG TRƯỜNG TRUNG TÂM` (Region 2 centerpiece), `DI TÍCH TIÊN TỔ` (Region 1), `VƯỜN HOA` (Region 0), `THẦN ĐIỆN HẮC ÁM` (Region 5).
- **`prefab_slot` / Asset IDs**: `hero_ancient_altar`, `hero_solmourne_monument`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`Altar ~4.0 × 4.0 × 2.8 m`; `Monument ~6.0 × 6.0 × 8.0 m`), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Single `Body` mesh (plus optional `RuneRing` sub-node for emissive pulse in Godot).
- **Modular Grid & Clearance**: Stepped circular/octagonal plinth (`4.0 m` or `8.0 m` diameter) leaving `>= 3.0 m` walkway rings around the monument.
- **Triangle Budget**: **Tier 3 Hero Asset (`4,000–6,000 tris`)**. Textures: `2048 × 2048` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Cracked ash-gray marble & obsidian dais, tarnished bronze rune rings, weathered headless/sword-bearing knight statue (*Vương Đô Tro Tàn*), moss-filled fissures, zero baked cast shadows.
- **AI Prompt Template (Hunyuan3D)**:
  > *"Dark fantasy ruined royal monument statue on stepped octagonal ash-gray stone plinth, headless armored knight holding a greatsword, Solmourne ruined capital aesthetic, tarnished bronze inlays, weathered cracked stone, neutral overcast diffuse lighting, no cast shadows."*

---

#### Category B5: Biome Trees (*Cây Rừng & Cây Khô*)
- **Mapped Regions & POIs**: Unmapped walkable clearings across all 6 regions (avoiding `road_mask` and building OBBs).
- **`prefab_slot` / Asset IDs**: `foliage_tree_ashen_oak` (Regions 0, 2, 4), `foliage_tree_crimson_cypress` (Region 3), `foliage_tree_tribal_pine` (Region 1), `foliage_tree_dead_crypt` (Region 5).
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`4.5–7.5 m` tall, trunk radius `<= 0.6 m`), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` at trunk base (`Y = 0`).
- **Part Separation**: Single mesh with two material slots (`TrunkBark` opaque PBR, `CanopyLeaves` alpha-scissor cut-out cards) — enables Godot `GL Compatibility` vertex wind sway on leaves without moving the trunk base.
- **Modular Grid & Clearance**: Trunk collision cylinder `0.8 m` diameter; spaced `>= 3.5 m` apart and `>= 3.0 m` from doorways/roads.
- **Triangle Budget**: **Tier 2 (`1,500–3,500 tris`)** per tree (`Trunk ~700–1,400`, `Leaf Cards ~800–2,000`). Textures: `1024 × 1024`.
- **Art Direction**: Gnarled dark charcoal bark, muted desaturated olive/ash-green or crimson-rust foliage cards, twisted leafless branches in `Nghĩa Địa` / `Mê Cung Hài Cốt`, neutral diffuse albedo.
- **AI Prompt Template (Hunyuan3D)**:
  > *"Dark fantasy gnarled ash-oak tree with dark weathered charcoal bark and sparse muted olive-green foliage clusters, tall clear trunk base, flat bottom root flare, neutral overcast diffuse lighting, no shadows, game-ready tree."*

---

#### Category B6: Stealth Bushes (*Bụi Cỏ Tàng Hình*) & Ground Grass Clusters
- **Mapped Regions & POIs**: Strategic flank corners, road bends, and POI perimeters across all 6 regions (critical MOBA ambush mechanic).
- **`prefab_slot` / Asset IDs**: `foliage_stealth_bush_2m`, `foliage_grass_cluster_1m`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (Stealth bush: `~2.2 × 2.2 × 1.6 m` dome; grass tuft: `~1.0 × 1.0 × 0.6 m`), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Single lightweight crossed-card/cluster mesh suitable for `MultiMeshInstance3D` instancing and proximity alpha-fade shader when heroes enter.
- **Modular Grid & Clearance**: Placed in `2.0–3.0 m` ambush pockets beside `>= 3.0 m` roads and doorways without blocking movement (no solid collision body—uses `Area3D` stealth trigger).
- **Triangle Budget**: **Tier 1 (`500–1,200 tris`)** for dense stealth bush; `80–250 tris` for grass tuft scatter. Textures: `512 × 512` (`ALPHA_SCISSOR`).
- **Art Direction**: Dense dark moss-green / muted violet-sage / dry ochre scrub foliage (tinted per region via instance color or material variant), zero baked cast shadows.
- **AI Prompt Template (Hunyuan3D / TRELLIS)**:
  > *"Low rounded dense dark fantasy shrub bush for top-down game stealth cover, broad muted olive-green and mossy leaves, 2m wide x 1.5m tall dome silhouette, neutral diffuse lighting, no shadows."*

---

#### Category B7: Rock & Rubble Scatter (*Đá Tảng & Đống Đổ Nát*)
- **Mapped Regions & POIs**: Cliff bases, `Vực Sâu Hoang Vu`, `Mỏ Kho Báu`, `Phế Thôn`, `Di Tích Thất Lạc`, perimeter edges.
- **`prefab_slot` / Asset IDs**: `prop_rock_cluster_small`, `prop_rubble_ruin_pile`, `prop_gold_ore_vein` (Region 4).
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m` (`1.2–2.8 m`), All Transforms applied.
- **Pivot Placement**: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Single closed mesh (underside closed cleanly so slight ground slopes never expose hollow backfaces).
- **Modular Grid & Clearance**: Placed as non-blocking cliff-toe dressing or with `>= 3.0 m` clearance from narrow canyon paths.
- **Triangle Budget**: **Tier 1 (`500–1,200 tris`)**. Textures: `512 × 512` `BaseColor`, `Normal (+Y)`, `ORM`.
- **Art Direction**: Sharp fractured ash-gray granite, tumbled brick/column rubble, subtle gold-quartz veins in `Mỏ Kho Báu`, neutral diffuse albedo.
- **AI Prompt Template (Hi3DGen)**:
  > *"Cluster of fractured dark fantasy ash-gray stone boulders and broken carved pillar rubble, mossy crevices, flat bottom, neutral overcast studio lighting, no cast shadows, low-poly game rock."*

---

#### Category B8: Biome Storytelling Props (Mining Rails, Prison Cages, Tombstones)
- **Mapped Regions & POIs**:
  - **Mining Rails & Ore Carts**: Region `4` (`ĐƯỜNG RAY`, `MỎ KHO BÁU`).
  - **Prison Cages & Iron Pillories**: Regions `0` & `5` (`NHÀ GIAM`, `NƠI LƯU ĐÀY`, `ĐỊA LAO`).
  - **Tombstones, Crypt Sarcophagi & Bone Piles**: Region `5` (`NGHĨA ĐỊA`, `MÊ CUNG HÀI CỐT`).
- **`prefab_slot` / Asset IDs**: `prop_mine_rail_straight_4m`, `prop_mine_rail_curve_4m`, `prop_mine_ore_cart`, `prop_prison_cage`, `prop_tombstone_pack`, `prop_bone_pile`.
- **Format & Transforms**: `.glb` (glTF 2.0), `1 unit = 1 m`, All Transforms applied.
- **Pivot Placement**:
  - `prop_mine_rail_straight_4m` / `prop_mine_rail_curve_4m`: **Bottom-left / start-end tie corner** `(0, 0, 0)` on the `4.0 m` grid so track segments chain seamlessly.
  - `prop_mine_ore_cart`, `prop_prison_cage`, `prop_tombstone_pack`, `prop_bone_pile`: **Bottom-center** `(0, 0, 0)` (`Y = 0`).
- **Part Separation**: Single mesh (`Body`), except optional hanging cage door/chain if animated.
- **Modular Grid & Clearance**: `4.0 m` rail length (`1.4 m` gauge width, flush `0.08 m` height so heroes walk smoothly across tracks without snagging); cages and tombstones leave `>= 3.0 m` lanes.
- **Triangle Budget**:
  - Tombstones, bone piles, `4.0 m` rail segments: **Tier 1 (`500–1,200 tris`)**.
  - Ore carts & iron prison cages: **Tier 2 (`1,500–2,800 tris`)**. Textures: `512 × 512` (Tier 1) / `1024 × 1024` (Tier 2).
- **Art Direction**: Rusted wrought iron, rotting dark pine sleepers, weathered crooked headstones with worn reliefs, bleached ivory-gray bone mounds, neutral diffuse lighting.
- **AI Prompt Template (Hi3DGen)**:
  > *"4-meter modular medieval mine rail track segment with weathered dark wood sleepers and rusted iron rails, flat low profile, aligned straight to grid, neutral overcast lighting, no cast shadows."* / *"Weathered medieval wrought-iron hanging prison cage on stone base, rusted dark metal bars, Solmourne dark fantasy style, neutral diffuse lighting, no shadows."* / *"Assortment of three crooked weathered stone tombstones with mossy cracks and tarnished bronze plaques, neutral diffuse lighting, no cast shadows."*

---

### Summary Matrix of Asset Tiers, Pivots & Separations

| Category | `shape_category` / Prefix | Pivot Rule | Mandatory Part Separation | Grid / Doorway | Tri Budget Tier | Texture Res |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Square Houses | `square_building` | Bottom-center (or bottom-left for `4m` wall bays) | `Walls` + `Roof` | `4.0 m` grid, door `>= 3.0 m` | Tier 2 (`1,500–3,500`) | `1024²` |
| Rectangular Halls | `rectangular_hall` | Bottom-center (or bottom-left for `4m` wall bays) | `Walls` + `Roof` | `4.0 m` grid, door `>= 3.4 m` | Tier 2 (`1,500–3,500`) | `1024²` |
| L-Shaped Buildings | `l_shaped_building` | Bottom-center (or bottom-left for `4m` corners) | `Walls` + `Roof` | `4.0 m` grid, door `>= 3.0 m` | Tier 2 (`1,500–3,500`) | `1024²` |
| Round Huts | `round_hut_cluster` | Bottom-center (`Y=0`) | `Walls` + `Roof` | `6–8 m` dia, entry `>= 3.0 m` | Tier 2 (`1,500–3,500`) | `1024²` |
| Circular Temple | `circular_temple` | Bottom-center (`Y=0`) | `Walls` + `Roof` | `4.0 m` radial, bay `>= 3.5 m` | Tier 3 (`4,000–6,000`) | `2048²` |
| Citadels & Cathedral | `citadel_fortress` | Bottom-center (or bottom-left for `4m` bays) | `Walls` + `Roof` | `4.0 m` grid, gate `>= 3.5 m` | Tier 3 (`4,000–6,000`) | `2048²` |
| Cliffs & Divider Walls | `cliff_wall_barrier` | Bottom-left (`4m` wall) / Bottom-center (cliff) | Solid `Walls` / `CliffBody` | `4.0 m` bay, gate `>= 3.2 m` | Tier 1–2 (`800–2,400`) | `1024²` |
| Crates / Barrels | `prop_destructible_*` | Bottom-center (`Y=0`) | `Body` (+ debris swap) | Clear of `3.0 m` doors | Tier 1 (`500–1,200`) | `512²` |
| Golden Chests (×4) | `prop_golden_chest` | `Body`: Bottom-center / `Lid`: **Rear-hinge** | **`Body` + `Lid`** | `>= 3.0 m` alcove access | Tier 2 (`1,500–3,500`) | `1024²` |
| Mystery Shops (×3) | `hero_mystery_shop_*` | Bottom-center (`Y=0`) | `Body` + `Roof` (canopy) | `4.0 m` pad, `>= 3.0 m` entry | Tier 2 (`1,500–3,500`) / Tier 3 (`4,000–6,000`) | `1024²` / `2048²` |
| Altar & Monument | `hero_ancient_altar` / `monument` | Bottom-center (`Y=0`) | `Body` (+ `RuneRing`) | `4.0 m` plinth, `>= 3.0 m` ring | Tier 3 (`4,000–6,000`) | `2048²` |
| Biome Trees | `foliage_tree_*` | Bottom-center (`Y=0`) | Single mesh (`Bark` + `Leaves`) | `>= 3.0 m` road clearance | Tier 2 (`1,500–3,500`) | `1024²` |
| Stealth Bushes & Grass | `foliage_stealth_bush_*` | Bottom-center (`Y=0`) | Single mesh (`ALPHA_SCISSOR`) | Non-blocking `Area3D` | Tier 1 (`500–1,200`) | `512²` |
| Rock / Rubble Scatter | `prop_rock_*` / `rubble` | Bottom-center (`Y=0`) | Single closed mesh | Non-blocking perimeter | Tier 1 (`500–1,200`) | `512²` |
| Rails / Cages / Tombs | `prop_mine_*` / `cage` / `tomb` | Bottom-left (`4m` rail) / Bottom-center (others) | Single mesh | `4.0 m` rail, `>= 3.0 m` lanes | Tier 1–2 (`500–2,800`) | `512²`–`1024²` |

---

## 6. Godot 4.7.2 `.glb` Prefab Hot-Swap & Gameplay Automation Plan

### 6.1 Node Hierarchy & `.glb` Hot-Swapping Contract (`MapBuilder720.gd`)

Every detected yellow structure in `poi_manifest.json` is instantiated in `Scenes/Map720.tscn` with this exact node contract:

```text
Map720 (MapBuilder720)
├── Environment (DirectionalLight3D, WorldEnvironment, Camera3D)
├── Terrain720 (StaticBody3D -> TerrainChunks [3x3 ArrayMesh], TerrainCollider [HeightMapShape3D])
├── ObstacleColliders (StaticBody3D -> CollisionShape3D [BoxShape3D] per obstacle_colliders.json)
├── POIs (Node3D)
│   └── Region_<id>_<region_key> (Node3D)
│       └── <BuildingName> (Node3D, pos=(x,0,z), rot.y=rot_y, meta: poi_id, shape_category, prefab_slot, region_id, nearest_poi)
│           ├── Walls (MeshInstance3D + WallCollider StaticBody3D/CollisionShape3D)
│           ├── Roof (MeshInstance3D)
│           └── PrefabSlot (Node3D)
└── POILabels (Node3D -> 22 Label3D markers)
```

**Hot-Swap Workflow**:
1. Import `.glb` files into `res://assets/models/` with Godot's `GL Compatibility` import settings (`sRGB` on `BaseColor`, `Linear` + `VRAM Compressed` or `Lossless` on `Normal` & `ORM`).
2. Populate `@export var prefab_library: Dictionary` on `MapBuilder720` mapping the manifest `prefab_slot` keys (`"square_building_slot"`, `"rectangular_hall_slot"`, `"l_shaped_building_slot"`, `"round_hut_cluster_slot"`, `"circular_temple_slot"`, `"citadel_fortress_slot"`) or `shape_category` fallbacks (e.g., `"round_hut_cluster"`) -> `PackedScene` (assigning the `.glb` or wrapped `.tscn` variant assets such as `prefab_circular_temple_sunray`, `prefab_square_house_8x8`, etc. as values; per-POI variants can also be swapped directly inside individual `PrefabSlot` nodes).
3. When `prefab_library` contains a match during `rebuild_map()`, `MapBuilder720` instantiates the prefab inside `PrefabSlot`, hides the graybox `Walls` and `Roof` `MeshInstance3D` nodes (while retaining `WallCollider` or swapping to the prefab's custom doorway colliders), and binds the prefab's separated `Roof` child node to the interior visibility controller.

### 6.2 Gameplay Automation Hooks (Layer 5 of `media_1796554390382_791f15d8.png`)

1. **Roof-Hide / Fade on Interior Entry**:
   - Attach an `Area3D` matching each building's `(width_m, height_m, depth_m)` interior footprint to `<BuildingName>` (or `PrefabSlot`).
   - On `body_entered` (when the local `HeroCharacter` enters), tween the separated `Roof` node's transparency (`StandardMaterial3D.TRANSPARENCY_ALPHA`, `albedo_color.a -> 0.12` or `Roof.visible = false`) over `0.18 s`, restoring it on `body_exited`. Because every `.glb` enforces separated `Walls` and `Roof` nodes, both graybox placeholders and final AI-generated meshes work identically with zero code changes.
2. **Destructible Crates/Barrels & Openable Golden Chests**:
   - **Destructibles**: Spawn `DestructibleProp3D` (`IDamageable`) at seeded `walkable && !road` alleyway offsets around `Khu Xưởng`, `Khu Chợ`, `Tàng Kim Trấn`, and `Phế Thôn`; on HP `<= 0`, swap to debris/play burst VFX and drop gold/consumables.
   - **Golden Chests (`×4`)**: Spawn `GoldenChest3D` (`ISwitchable`) at the 4 `poi_manifest.json` `pois_22` entries where `golden_chest == true` (`NƠI LƯU ĐÀY`, `BỘ LẠC MAN TỘC`, `DI TÍCH TIÊN TỔ`, `ĐỊA LAO`). On activation (`[F]` or proximity channel), tween the rear-hinged `Lid` child (`rotation_degrees.x: 0 -> -110`) and grant mythic loot.
3. **Stealth Bushes (*Bụi Cỏ Tàng Hình*)**:
   - Scatter `StealthBush3D` (`Area3D` + `foliage_stealth_bush_2m.glb`) along tactical road flanks and POI outskirts. Heroes inside set a stealth state (`IsVisibleInFogOfWar = false` to non-allied teams outside `3.5 m` true-sight radius, matching `SurvivalHeroesWorldMap.cs` FoW checks), while the bush material fades to `0.45` alpha for the local player inside it.
4. **Safe Zone (*Vòng Bo*) & Tactical Minimap (`720 × 720 m`)**:
   - Parameterize `SafeZoneController` and `TacticalMapCanvas.WorldHalfExtent` to `360.0f` (`720 × 720 m` vs legacy `90.0f`), backing `TacticalMapCanvas` with `Assets/MapData720/region_mask.png` / `road_mask.png` composited minimap texture and loading `pois_22` directly from `Assets/MapData720/poi_manifest.json` so all 22 labels, 3 Mystery Shops, and 4 Golden Chests align `1:1` with the `720 × 720 m` world.
5. **Procedural Foliage, Rock & Biome Prop Scatter**:
   - A deterministic seeded scatter pass reads `walkable_mask.png`, `road_mask.png`, `region_mask.png`, and `poi_manifest.json` OBBs:
     - Rejection filter: `walkable == 255` AND `road == 0` AND distance to nearest building OBB `>= 2.0 m` AND distance to nearest `pois_22` center `>= 4.0 m` (keeping main plazas and `>= 3.0 m` doorways clear).
     - Populates `MultiMeshInstance3D` batches per region (`region_id 0..5`) for biome trees, grass tufts, rock/rubble clusters, tombstones (`Nghĩa Địa`), prison cages (`Nhà Giam`/`Địa Lao`), and mining rails (`Đường Ray`).
---

## 7. Addendum: Scale, Gameplay Mechanics & Photon Sync Contract

### 7.1 Character & Structural Height Standards (1 unit = 1m)
- **HeroCharacter**: `height = 1.8 m`, `CapsuleShape3D(radius = 0.45 m, height = 1.8 m)`, `move_speed = 5.0–5.5 m/s` (up to `6.0 m/s` with boots). Top-down camera `45°–55°` showing `~26 × 15 m` viewport.
- **Building Vertical Dimensions**:
  - `square_building` / `round_hut_cluster`: `Walls = 3.8 m`, `Roof = 2.2 m`.
  - `rectangular_hall` / `l_shaped_building`: Outer `Walls = 4.0 m` (`0.6–0.8 m` thick), interior divider walls `3.0 m` tall × `0.4 m` thick (prevents camera occlusion when roof hides), `Roof = 2.5 m`.
  - `citadel_fortress` / `circular_temple`: `Walls = 6.0 m`, `Roof = 4.5 m`.
  - All enterable doorways & interior passages: `>= 3.0 m` clear width × `>= 3.2 m` clear height.

### 7.2 Normal Chests & Interior Loot Markers
- **New Asset — `prop_normal_chest`** (Tier 2: `1,200–2,000 tris`, `1024²` PBR): `1.2 × 0.8 × 0.9 m` weathered wood & iron chest; separated `Body` (bottom-center pivot) and `Lid` (rear-hinge pivot).
- **Interior Spawning**: Every enterable `<BuildingName>` prefab includes 2–4 `LootMarker` (`Marker3D`) nodes placed along interior walls/corners (keeping 80% center floor clear for combat) to spawn Normal Chests or floor loot.

### 7.3 Loot Container Interaction & Interruptible Channeling
- **Destructibles** (`prop_destructible_crate`, `barrel`, `barricade`): `IDamageable`, breaks in 1–3 hits (fast, emits combat sound), drops gold, consumables, wards, common gear.
- **Normal Chest** (`prop_normal_chest`): Breaks in 3–4 hits OR quick channel (`1.5 s`), drops primary weapons & armor.
- **Golden Chest** (`prop_golden_chest`, ×4): Mandatory **Interruptible Channel (`3.0–5.0 s`)** with overhead circular progress bar. Moving out of range, casting a skill, or taking damage immediately resets channel progress to `0`.

### 7.4 Mid-Game PvE Objectives (60 Players / 20-Min Match)
- **Dark Dragon Boss Nests (×3)**: Placed in open clearings (`>= 20 m` diameter) across mid-map sectors; Boss scale `~5.0 m` tall, `8–10 m` wingspan. Safe Zone logic prioritizes keeping at least 1–2 Dragon Nests & Mystery Shops inside Circle 1–2.
- **Neutral Creep Camps**: Placed along connecting yellow roads between POIs for early-to-mid leveling.

### 7.5 Photon Realtime Network Sync Rules (720 × 720 m)
- **Interest Management**: Reconfigure `CullArea` to a `6 × 6` grid (`120 × 120 m` per cell) to stay strictly under Photon Cloud's `500 msg/s/room` limit with 60 entities.
- **Interactable Authority**: `MasterClient` (or deterministic room event) validates chest/crate state transitions (`Intact -> Channeling -> Opened/Broken`) so two players cannot duplicate loot from the same container.
- **Stealth Bush Sync**: Bush concealment state (`Area3D`) is evaluated per team; enemy players outside `3.5 m` true-sight radius stop receiving/rendering the hidden hero's visual mesh.