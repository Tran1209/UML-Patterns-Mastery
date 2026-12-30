@tool
extends Node3D
class_name ModelPreviewStage

## Interactive 3D Isometric Asset Preview Stage for testing integrated buildings, trees,
## landmarks, props, modular walls, and MaleRoverMage character against Solmourne's 6 biome
## ground palettes, interior floor styles, 4.0m modular grid, 1.8m Hero reference dummy,
## and >= 3.0m doorway clearance gauge.
##
## Runtime hotkeys:
##   [N] / [P] : Next / Previous asset in catalog
##   [1]..[6]  : Switch Solmourne biome palette (Prison / Tribal / Citadel / Cathedral / Goldtown / Crypt)
##   [F]       : Cycle interior floor style (0 Timber Planks / 1 Stone Flagstones / 2 Citadel Tiles)
##   [R]       : Toggle Roof visibility (test interior roof-fade & floor look)
##   [G]       : Toggle 4.0m modular grid overlay on terrain
##   [Q] / [E] : Rotate model turntable (-/+ 45 deg)

const REGION_COLORS := [
	Color8(72, 110, 88),   # 0: nw_exile_prison
	Color8(64, 152, 168),  # 1: ne_tribal_ruins
	Color8(148, 138, 120), # 2: center_citadel
	Color8(138, 66, 74),   # 3: west_cathedral
	Color8(178, 134, 72),  # 4: sw_goldtown_mine
	Color8(96, 82, 128),   # 5: se_crypt_temple
]

const REGION_NAMES := [
	"0: NW Exile Prison (Ngục Lưu Đày)",
	"1: NE Tribal Ruins (Phế Tích Bộ Lạc)",
	"2: Center Citadel (Quảng Trường Hoàng Thành)",
	"3: West Cathedral (Giáo Đường Đỏ)",
	"4: SW Goldtown Mine (Tàng Kim Trấn)",
	"5: SE Crypt Temple (Hầm Mộ Cổ Điện)",
]

const CATALOG_ITEMS := [
	# 21 Integrated Building Wrappers
	{"name": "Citadel Central Hall (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_central_hall_dark.tscn", "region": 2},
	{"name": "Citadel Crimson Cathedral", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_crimson_cathedral.tscn", "region": 3},
	{"name": "Citadel Crimson Cathedral (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_crimson_cathedral_dark.tscn", "region": 3},
	{"name": "Citadel Crypt Keep", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_crypt_keep.tscn", "region": 5},
	{"name": "Citadel Crypt Keep (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_crypt_keep_dark.tscn", "region": 5},
	{"name": "Citadel Prison Keep", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_prison_keep.tscn", "region": 0},
	{"name": "Citadel Prison Keep (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/citadel_prison_keep_dark.tscn", "region": 0},
	{"name": "L-Shape Ruin 16x8 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/lshape_ruin_16x8_dark.tscn", "region": 4},
	{"name": "L-Shape Townhouse 16x16", "category": "Building", "path": "res://assets/models/buildings/wrappers/lshape_townhouse_16x16.tscn", "region": 2},
	{"name": "L-Shape Townhouse 16x16 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/lshape_townhouse_16x16_dark.tscn", "region": 0},
	{"name": "Rect Barracks 16x8", "category": "Building", "path": "res://assets/models/buildings/wrappers/rect_barracks_16x8.tscn", "region": 2},
	{"name": "Rect Barracks 16x8 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/rect_barracks_16x8_dark.tscn", "region": 5},
	{"name": "Round Hut 6m", "category": "Building", "path": "res://assets/models/buildings/wrappers/round_hut_6m.tscn", "region": 1},
	{"name": "Round Hut Chief 8m", "category": "Building", "path": "res://assets/models/buildings/wrappers/round_hut_chief_8m.tscn", "region": 1},
	{"name": "Round Rotunda 12m", "category": "Building", "path": "res://assets/models/buildings/wrappers/round_rotunda_12m.tscn", "region": 5},
	{"name": "Square Guardhouse 8x8", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_guardhouse_8x8.tscn", "region": 2},
	{"name": "Square Guardhouse 8x8 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_guardhouse_8x8_dark.tscn", "region": 0},
	{"name": "Square House 8x8", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_house_8x8.tscn", "region": 2},
	{"name": "Square House 8x8 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_house_8x8_dark.tscn", "region": 3},
	{"name": "Square Ruin 8x8", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_ruin_8x8.tscn", "region": 0},
	{"name": "Square Ruin 8x8 (Dark)", "category": "Building", "path": "res://assets/models/buildings/wrappers/square_ruin_8x8_dark.tscn", "region": 4},
	# 9 Tree Variants
	{"name": "Tree Ashen Oak (Gold)", "category": "Tree", "path": "res://assets/models/scatter/trees/20_foliage_tree_ashen_oak_gold.glb", "region": 4},
	{"name": "Tree Ashen Oak (Green)", "category": "Tree", "path": "res://assets/models/scatter/trees/20_foliage_tree_ashen_oak_green.glb", "region": 0},
	{"name": "Tree Ashen Oak (Red)", "category": "Tree", "path": "res://assets/models/scatter/trees/20_foliage_tree_ashen_oak_red.glb", "region": 5},
	{"name": "Tree Crimson Cypress (Gold)", "category": "Tree", "path": "res://assets/models/scatter/trees/21_foliage_tree_crimson_cypress_gold.glb", "region": 2},
	{"name": "Tree Crimson Cypress (Green)", "category": "Tree", "path": "res://assets/models/scatter/trees/21_foliage_tree_crimson_cypress_green.glb", "region": 1},
	{"name": "Tree Crimson Cypress (Red)", "category": "Tree", "path": "res://assets/models/scatter/trees/21_foliage_tree_crimson_cypress_red.glb", "region": 3},
	{"name": "Tree Tribal Pine (Gold)", "category": "Tree", "path": "res://assets/models/scatter/trees/22_foliage_tree_tribal_pine_gold.glb", "region": 1},
	{"name": "Tree Tribal Pine (Green)", "category": "Tree", "path": "res://assets/models/scatter/trees/22_foliage_tree_tribal_pine_green.glb", "region": 1},
	{"name": "Tree Tribal Pine (Red)", "category": "Tree", "path": "res://assets/models/scatter/trees/22_foliage_tree_tribal_pine_red.glb", "region": 5},
	# 2 Landmarks
	{"name": "Landmark Runic Altar Pedestal", "category": "Landmark", "path": "res://assets/models/props/environment/18_runic_altar_pedestal.glb", "region": 5},
	{"name": "Landmark Knight Statue", "category": "Landmark", "path": "res://assets/models/props/environment/19_knight_statue.glb", "region": 2},
	# 18 Props (Interactables + Environment)
	{"name": "Prop Gold Chest (Closed)", "category": "Prop", "path": "res://assets/models/props/interactables/12_gold_chest_closed.glb", "region": 4},
	{"name": "Prop Gold Chest (Open)", "category": "Prop", "path": "res://assets/models/props/interactables/13_gold_chest_open.glb", "region": 4},
	{"name": "Prop Iron Chest", "category": "Prop", "path": "res://assets/models/props/interactables/10_iron_chest.glb", "region": 2},
	{"name": "Prop Wooden Crate", "category": "Prop", "path": "res://assets/models/props/interactables/08_wooden_crate.glb", "region": 2},
	{"name": "Prop Wooden Barrel", "category": "Prop", "path": "res://assets/models/props/interactables/09_wooden_barrel.glb", "region": 2},
	{"name": "Prop Wooden Barricade", "category": "Prop", "path": "res://assets/models/props/interactables/17_wooden_barricade.glb", "region": 0},
	{"name": "Prop Market Counter", "category": "Prop", "path": "res://assets/models/props/environment/prop_market_counter.glb", "region": 2},
	{"name": "Prop Stone Planter Bed", "category": "Prop", "path": "res://assets/models/props/environment/prop_stone_planter_bed.glb", "region": 2},
	{"name": "Prop Cliff Spire 12m", "category": "Prop", "path": "res://assets/models/props/environment/prefab_cliff_spire_12m.glb", "region": 5},
	{"name": "Prop Potted Plants", "category": "Prop", "path": "res://assets/models/props/environment/potted_plants.glb", "region": 2},
	{"name": "Prop Street Lamp", "category": "Prop", "path": "res://assets/models/props/environment/street_lamp.glb", "region": 2},
	{"name": "Prop Park Bench", "category": "Prop", "path": "res://assets/models/props/environment/01_park_bench.glb", "region": 2},
	{"name": "Prop Rocks & Pillar", "category": "Prop", "path": "res://assets/models/props/environment/02_rocks_and_pillar.glb", "region": 1},
	{"name": "Prop Magma Rock", "category": "Prop", "path": "res://assets/models/props/environment/03_magma_rock.glb", "region": 4},
	{"name": "Prop Mine Cart", "category": "Prop", "path": "res://assets/models/props/environment/04_mine_cart.glb", "region": 4},
	{"name": "Prop Hanging Cage", "category": "Prop", "path": "res://assets/models/props/environment/05_hanging_cage.glb", "region": 0},
	{"name": "Prop Tombstones", "category": "Prop", "path": "res://assets/models/props/environment/06_tombstones.glb", "region": 5},
	{"name": "Prop Beast Skeleton", "category": "Prop", "path": "res://assets/models/props/environment/07_beast_skeleton.glb", "region": 1},
	# 5 Modular Walls
	{"name": "Wall Corner 4m (Dark)", "category": "Wall", "path": "res://assets/models/walls/prefab_wall_corner_4m_dark.glb", "region": 2},
	{"name": "Wall Divider 4m A", "category": "Wall", "path": "res://assets/models/walls/13_wall_divider_4m_a.glb", "region": 2},
	{"name": "Wall Gate 4m Open", "category": "Wall", "path": "res://assets/models/walls/14_wall_gate_4m_open.glb", "region": 2},
	{"name": "Wall Divider 4m B", "category": "Wall", "path": "res://assets/models/walls/15_wall_divider_4m_b.glb", "region": 2},
	{"name": "Wall Gate 4m Closed", "category": "Wall", "path": "res://assets/models/walls/16_wall_gate_4m_closed.glb", "region": 2},
	# 1 Character
	{"name": "Male Rover Mage (1.80m)", "category": "Character", "path": "res://assets/models/characters/MaleRoverMage.tscn", "region": 2},
]

@export var use_catalog: bool = true:
	set(value):
		use_catalog = value
		if is_inside_tree():
			rebuild_stage()

@export var catalog_index: int = 0:
	set(value):
		var count := CATALOG_ITEMS.size()
		catalog_index = posmod(value, count) if count > 0 else 0
		if _syncing_catalog:
			return
		if use_catalog and count > 0:
			_syncing_catalog = true
			var item: Dictionary = CATALOG_ITEMS[catalog_index]
			preview_model_path = str(item["path"])
			preview_region_id = int(item.get("region", preview_region_id))
			_syncing_catalog = false
		if is_inside_tree():
			rebuild_stage()

@export_file("*.glb", "*.gltf", "*.tscn", "*.scn") var preview_model_path: String = "":
	set(value):
		preview_model_path = value
		if not _syncing_catalog:
			_syncing_catalog = true
			_sync_catalog_index_from_path()
			_syncing_catalog = false
		if is_inside_tree():
			rebuild_stage()

@export_enum(
	"NW Exile Prison:0",
	"NE Tribal Ruins:1",
	"Center Citadel:2",
	"West Cathedral:3",
	"SW Goldtown Mine:4",
	"SE Crypt Temple:5"
) var preview_region_id: int = 2:
	set(value):
		preview_region_id = clampi(value, 0, 5)
		if is_inside_tree() and not _syncing_catalog:
			_refresh_materials()

@export_enum(
	"Timber Planks:0",
	"Stone Flagstones:1",
	"Citadel Grand Tiles:2"
) var preview_floor_style: int = 1:
	set(value):
		preview_floor_style = clampi(value, 0, 2)
		if is_inside_tree():
			_refresh_materials()

@export var pad_width_m: float = 12.0:
	set(value):
		pad_width_m = maxf(4.0, value)
		if is_inside_tree():
			rebuild_stage()

@export var pad_depth_m: float = 12.0:
	set(value):
		pad_depth_m = maxf(4.0, value)
		if is_inside_tree():
			rebuild_stage()

@export var show_modular_grid: bool = true:
	set(value):
		show_modular_grid = value
		if is_inside_tree():
			_refresh_materials()

@export var hide_roof_preview: bool = false:
	set(value):
		hide_roof_preview = value
		if is_inside_tree():
			_apply_roof_visibility()

@export var show_scale_guides: bool = true:
	set(value):
		show_scale_guides = value
		if is_inside_tree():
			var guides := get_node_or_null("Turntable/ScaleGuides") as Node3D
			if guides != null:
				guides.visible = show_scale_guides

var _terrain_smat: ShaderMaterial = null
var _floor_smat: ShaderMaterial = null
var _foundation_mat: StandardMaterial3D = null
var _status_label: Label3D = null
var _hud_title_label: Label = null
var _hud_detail_label: Label = null
var _hud_controls_label: Label = null
var _effective_pad_w: float = 12.0
var _effective_pad_d: float = 12.0
var _active_category: String = "Building"
var _active_item_name: String = "Sample Pavilion"
var _active_controller: Node = null
var _syncing_catalog: bool = false
var _pbr_tex_cache: Dictionary = {}


func _ready() -> void:
	if preview_model_path.is_empty() and use_catalog and not CATALOG_ITEMS.is_empty():
		var item: Dictionary = CATALOG_ITEMS[clampi(catalog_index, 0, CATALOG_ITEMS.size() - 1)]
		preview_model_path = str(item["path"])
		preview_region_id = int(item.get("region", preview_region_id))
	else:
		_sync_catalog_index_from_path()
	rebuild_stage()


func _sync_catalog_index_from_path() -> void:
	if preview_model_path.is_empty():
		return
	for idx in range(CATALOG_ITEMS.size()):
		if str(CATALOG_ITEMS[idx]["path"]) == preview_model_path:
			catalog_index = idx
			return


func get_catalog_count() -> int:
	return CATALOG_ITEMS.size()


func get_catalog_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in CATALOG_ITEMS:
		out.append(item)
	return out


func select_catalog_item(idx: int) -> void:
	if CATALOG_ITEMS.is_empty():
		return
	use_catalog = true
	catalog_index = posmod(idx, CATALOG_ITEMS.size())


func next_catalog_item() -> void:
	select_catalog_item(catalog_index + 1)


func prev_catalog_item() -> void:
	select_catalog_item(catalog_index - 1)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_N:
				next_catalog_item()
			KEY_P:
				prev_catalog_item()
			KEY_1:
				preview_region_id = 0
			KEY_2:
				preview_region_id = 1
			KEY_3:
				preview_region_id = 2
			KEY_4:
				preview_region_id = 3
			KEY_5:
				preview_region_id = 4
			KEY_6:
				preview_region_id = 5
			KEY_F:
				preview_floor_style = (preview_floor_style + 1) % 3
			KEY_R:
				hide_roof_preview = not hide_roof_preview
			KEY_G:
				show_modular_grid = not show_modular_grid
			KEY_V:
				_cycle_character_animation()
			KEY_Q:
				_rotate_turntable(-PI * 0.25)
			KEY_E:
				_rotate_turntable(PI * 0.25)


func _rotate_turntable(delta_rad: float) -> void:
	var tt := get_node_or_null("Turntable") as Node3D
	if tt != null:
		tt.rotate_y(delta_rad)


func rebuild_stage() -> void:
	for child in get_children():
		remove_child(child)
		child.free()

	_active_controller = null
	_status_label = null
	_hud_title_label = null
	_hud_detail_label = null
	_hud_controls_label = null

	var resolved := _resolve_active_metadata()
	_active_category = str(resolved["category"])
	_active_item_name = str(resolved["name"])

	_build_environment()
	_build_ground_and_road()
	_build_turntable_and_model()
	_update_camera_framing()
	if not Engine.is_editor_hint():
		_build_hud()
	_refresh_materials()
	_apply_roof_visibility()


func _resolve_active_metadata() -> Dictionary:
	var target_path := _get_resolved_model_path()
	if not target_path.is_empty():
		for item in CATALOG_ITEMS:
			if str(item["path"]) == target_path:
				return item
		return {
			"name": target_path.get_file(),
			"category": _infer_category_from_path(target_path),
			"path": target_path,
		}
	return {
		"name": "Sample Open Pavilion",
		"category": "Building",
		"path": "",
	}


func _infer_category_from_path(path: String) -> String:
	var lp := path.to_lower()
	if lp.contains("/buildings/"):
		return "Building"
	if lp.contains("/trees/"):
		return "Tree"
	if lp.contains("18_runic_altar") or lp.contains("19_knight_statue"):
		return "Landmark"
	if lp.contains("/walls/"):
		return "Wall"
	if lp.contains("/characters/") or lp.contains("malerover"):
		return "Character"
	return "Prop"


func _get_resolved_model_path() -> String:
	if not preview_model_path.is_empty():
		return preview_model_path
	if use_catalog and not CATALOG_ITEMS.is_empty():
		return str(CATALOG_ITEMS[clampi(catalog_index, 0, CATALOG_ITEMS.size() - 1)]["path"])
	return ""


func _build_environment() -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	add_child(env_root)

	var sun := DirectionalLight3D.new()
	sun.name = "DirectionalLight3D"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	env_root.add_child(sun)

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.38)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	env_root.add_child(world_env)

	var cam := Camera3D.new()
	cam.name = "IsometricCamera3D"
	cam.fov = 40.0
	cam.near = 0.3
	cam.far = 250.0
	env_root.add_child(cam)


func _update_camera_framing() -> void:
	var cam := get_node_or_null("Environment/IsometricCamera3D") as Camera3D
	if cam == null:
		return
	var span := maxf(_effective_pad_w, _effective_pad_d)
	var dist_scale := 1.0
	var target_y := 1.8
	if _active_category == "Character":
		dist_scale = 0.42
		target_y = 1.0
	elif _active_category in ["Prop", "Landmark", "Wall"]:
		dist_scale = 0.56
		target_y = 1.2
	elif _active_category == "Tree":
		dist_scale = 0.68
		target_y = 2.4
	else:
		dist_scale = clampf(span / 12.0, 0.95, 1.85)
		target_y = 2.2
	var cam_pos := Vector3(0.0, 21.0 * dist_scale, 16.0 * dist_scale)
	cam.transform = Transform3D(Basis.looking_at((Vector3(0.0, target_y, 0.0) - cam_pos).normalized(), Vector3.UP), cam_pos)


func _build_ground_and_road() -> void:
	var ground_inst := MeshInstance3D.new()
	ground_inst.name = "PreviewTerrainPad"
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(56.0, 56.0)
	pmesh.subdivide_width = 24
	pmesh.subdivide_depth = 24
	ground_inst.mesh = pmesh

	var t_shader := load("res://shaders/terrain/terrain_720.gdshader") as Shader
	if t_shader != null:
		_terrain_smat = ShaderMaterial.new()
		_terrain_smat.shader = t_shader
		_terrain_smat.set_shader_parameter("world_size_meters", 56.0)
		_terrain_smat.set_shader_parameter("max_cliff_height", 16.0)
		_terrain_smat.set_shader_parameter("region_blend_radius_m", 2.0)
		_terrain_smat.set_shader_parameter("region_warp_meters", 0.5)
		ground_inst.material_override = _terrain_smat
	add_child(ground_inst)


func _build_turntable_and_model() -> void:
	var tt := Node3D.new()
	tt.name = "Turntable"
	add_child(tt)

	# Load model first to inspect footprint / category for clean clutter-free staging
	var slot := Node3D.new()
	slot.name = "ModelSlot"

	var target_path := _get_resolved_model_path()
	var loaded_custom := false
	var inst_node: Node = null
	if not target_path.is_empty() and ResourceLoader.exists(target_path):
		var packed := ResourceLoader.load(target_path)
		if packed is PackedScene:
			inst_node = (packed as PackedScene).instantiate()
			if inst_node != null:
				slot.add_child(inst_node)
				_tag_roof_nodes_recursive(inst_node)
				_ensure_submeshes_visible_recursive(inst_node)
				_active_controller = _find_building_controller(inst_node)
				loaded_custom = true

	if not loaded_custom:
		_build_sample_open_pavilion(slot)

	_effective_pad_w = pad_width_m
	_effective_pad_d = pad_depth_m
	if _active_category == "Building":
		if inst_node != null and inst_node.has_meta("source_footprint_xz"):
			var fp: Vector2 = inst_node.get_meta("source_footprint_xz")
			_effective_pad_w = maxf(pad_width_m, fp.x)
			_effective_pad_d = maxf(pad_depth_m, fp.y)
	elif _active_category == "Character":
		_effective_pad_w = 4.0
		_effective_pad_d = 4.0
	else:
		var bounds := _compute_visible_aabb(slot)
		_effective_pad_w = clampf(maxf(4.5, bounds.size.x + 1.5), 4.5, 14.0)
		_effective_pad_d = clampf(maxf(4.5, bounds.size.z + 1.5), 4.5, 14.0)

	var is_building_pad := (_active_category == "Building")

	# 1. Foundation Plinth (Y = 0.00..0.06m, buildings only for clean non-cluttered prop/tree/character ground contact)
	var foundation := MeshInstance3D.new()
	foundation.name = "Foundation"
	var fbox := BoxMesh.new()
	fbox.size = Vector3(_effective_pad_w + 0.56, 0.06, _effective_pad_d + 0.56)
	foundation.mesh = fbox
	foundation.position = Vector3(0.0, 0.03, 0.0)
	_foundation_mat = StandardMaterial3D.new()
	_foundation_mat.roughness = 0.90
	foundation.material_override = _foundation_mat
	foundation.visible = is_building_pad
	tt.add_child(foundation)

	# 2. Interior Floor Slab (Y = 0.06..0.08m, buildings only)
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "Floor"
	var flbox := BoxMesh.new()
	flbox.size = Vector3(_effective_pad_w - 0.12, 0.02, _effective_pad_d - 0.12)
	floor_inst.mesh = flbox
	floor_inst.position = Vector3(0.0, 0.07, 0.0)
	var fl_shader := load("res://shaders/buildings/building_floor_720.gdshader") as Shader
	if fl_shader != null:
		_floor_smat = ShaderMaterial.new()
		_floor_smat.shader = fl_shader
		floor_inst.material_override = _floor_smat
	floor_inst.visible = is_building_pad
	tt.add_child(floor_inst)

	# 3. ModelSlot added after floor so visual hierarchy stays clean
	tt.add_child(slot)

	# 4. ScaleGuides (1.8m Hero Dummy + 3.0m x 3.2m Doorway Gauge + StageInfoLabel)
	var guides := Node3D.new()
	guides.name = "ScaleGuides"
	guides.visible = show_scale_guides
	tt.add_child(guides)

	var door_z := _effective_pad_d * 0.5
	var dummy_pos := Vector3(0.0, 0.98, door_z + 1.4)
	var gauge_offset_x := 0.0
	if _active_category != "Building":
		# Place 1.8m reference and 3.0m doorway gauge beside the centered model so it stays unobstructed
		door_z = 0.0
		var side_x := maxf(2.1, _effective_pad_w * 0.5 + 0.6)
		dummy_pos = Vector3(-side_x, 0.90, 0.0)
		gauge_offset_x = side_x + 1.2 if _active_category != "Character" else 2.2

	var hero_dummy := MeshInstance3D.new()
	hero_dummy.name = "HeroDummy_1m80"
	var cap := CapsuleMesh.new()
	cap.radius = 0.38
	cap.height = 1.80
	hero_dummy.mesh = cap
	hero_dummy.position = dummy_pos
	var hero_mat := StandardMaterial3D.new()
	hero_mat.albedo_color = Color(0.25, 0.82, 0.95)
	hero_mat.roughness = 0.45
	hero_dummy.material_override = hero_mat
	guides.add_child(hero_dummy)

	var hero_lbl := Label3D.new()
	hero_lbl.text = "Hero 1.8m"
	hero_lbl.pixel_size = 0.011
	hero_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hero_lbl.position = Vector3(dummy_pos.x, dummy_pos.y + 1.27, dummy_pos.z)
	guides.add_child(hero_lbl)

	# 3.0m Minimum Doorway Clearance Frame
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = Color(0.20, 0.95, 0.55)
	gate_mat.emission_enabled = true
	gate_mat.emission = Color(0.10, 0.55, 0.30)
	gate_mat.roughness = 0.40

	for side_sign in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.10, 3.2, 0.10)
		post.mesh = p_box
		post.position = Vector3(gauge_offset_x + side_sign * 1.5, 1.60, door_z)
		post.material_override = gate_mat
		guides.add_child(post)

	var lintel := MeshInstance3D.new()
	var l_box := BoxMesh.new()
	l_box.size = Vector3(3.10, 0.10, 0.10)
	lintel.mesh = l_box
	lintel.position = Vector3(gauge_offset_x, 3.20, door_z)
	lintel.material_override = gate_mat
	guides.add_child(lintel)

	var door_lbl := Label3D.new()
	door_lbl.text = "Chuẩn Cửa >= 3.0m"
	door_lbl.pixel_size = 0.011
	door_lbl.modulate = Color(0.35, 1.0, 0.65)
	door_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	door_lbl.position = Vector3(gauge_offset_x, 3.55, door_z)
	guides.add_child(door_lbl)

	var model_bounds := _compute_visible_aabb(slot)
	var label_y := maxf(4.6, model_bounds.position.y + model_bounds.size.y + 1.2)
	_status_label = Label3D.new()
	_status_label.name = "StageInfoLabel"
	_status_label.pixel_size = 0.013
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.no_depth_test = true
	_status_label.outline_size = 5
	_status_label.modulate = Color(0.96, 0.92, 0.78)
	_status_label.position = Vector3(0.0, label_y, -_effective_pad_d * 0.5 - 0.8)
	_status_label.visible = Engine.is_editor_hint()
	tt.add_child(_status_label)


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "PreviewHUD"
	add_child(hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 14.0)
	panel.custom_minimum_size = Vector2(460.0, 0.0)
	var style_box := StyleBoxFlat.new()
	style_box.bg_color = Color(0.06, 0.08, 0.11, 0.80)
	style_box.border_color = Color(0.22, 0.78, 0.92, 0.70)
	style_box.set_border_width_all(1)
	style_box.set_corner_radius_all(8)
	style_box.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style_box)
	hud_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_hud_title_label = Label.new()
	_hud_title_label.add_theme_font_size_override("font_size", 15)
	_hud_title_label.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	vbox.add_child(_hud_title_label)

	_hud_detail_label = Label.new()
	_hud_detail_label.add_theme_font_size_override("font_size", 13)
	_hud_detail_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	vbox.add_child(_hud_detail_label)

	_hud_controls_label = Label.new()
	_hud_controls_label.text = "[N]/[P] Next/Prev | [R] Roof Toggle | [1-6] Biome | [F] Floor | [G] Grid | [Q/E] Rotate"
	_hud_controls_label.add_theme_font_size_override("font_size", 11)
	_hud_controls_label.add_theme_color_override("font_color", Color(0.74, 0.88, 0.78))
	vbox.add_child(_hud_controls_label)


func _build_sample_open_pavilion(parent: Node3D) -> void:
	var wall_h := 4.0
	var roof_h := 2.5
	var hw := pad_width_m * 0.5
	var hd := pad_depth_m * 0.5
	var wall_t := 0.36
	var door_half := 1.65

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.39, 0.36, 0.33)
	wmat.roughness = 0.84

	var walls_root := Node3D.new()
	walls_root.name = "Walls"
	parent.add_child(walls_root)

	var segments := [
		[Vector3(0.0, wall_h * 0.5, -hd + wall_t * 0.5), Vector3(pad_width_m, wall_h, wall_t)],
		[Vector3(-hw + wall_t * 0.5, wall_h * 0.5, 0.0), Vector3(wall_t, wall_h, pad_depth_m - wall_t * 2.0)],
		[Vector3(hw - wall_t * 0.5, wall_h * 0.5, 0.0), Vector3(wall_t, wall_h, pad_depth_m - wall_t * 2.0)],
	]
	var wing_w := maxf(0.4, hw - door_half)
	segments.append([Vector3(-door_half - wing_w * 0.5, wall_h * 0.5, hd - wall_t * 0.5), Vector3(wing_w, wall_h, wall_t)])
	segments.append([Vector3(door_half + wing_w * 0.5, wall_h * 0.5, hd - wall_t * 0.5), Vector3(wing_w, wall_h, wall_t)])

	for seg in segments:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = seg[1]
		mi.mesh = bm
		mi.position = seg[0]
		mi.material_override = wmat
		walls_root.add_child(mi)

	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var rbox := BoxMesh.new()
	rbox.size = Vector3(pad_width_m * 1.08, roof_h, pad_depth_m * 1.08)
	roof.mesh = rbox
	roof.position = Vector3(0.0, wall_h + roof_h * 0.5, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.55, 0.43, 0.26)
	rmat.roughness = 0.62
	roof.material_override = rmat
	roof.add_to_group("preview_roof")
	parent.add_child(roof)


func _find_building_controller(node: Node) -> Node:
	if node.has_method("set_roof_hidden"):
		return node
	for child in node.get_children():
		var found := _find_building_controller(child)
		if found != null:
			return found
	return null


func _tag_roof_nodes_recursive(node: Node) -> void:
	var n_low := node.name.to_lower()
	if node.is_in_group("building_roof") or n_low == "roof" or n_low.ends_with("_roof") or n_low.begins_with("roof_"):
		node.add_to_group("preview_roof")
	for child in node.get_children():
		_tag_roof_nodes_recursive(child)


func _ensure_submeshes_visible_recursive(node: Node) -> void:
	if _active_category == "Character":
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not mi.is_in_group("preview_roof"):
			mi.visible = true
	for child in node.get_children():
		_ensure_submeshes_visible_recursive(child)


func _compute_visible_aabb(root_node: Node) -> AABB:
	var combined := AABB()
	var has_aabb := false
	var queue: Array[Dictionary] = [{"node": root_node, "xform": Transform3D.IDENTITY}]
	while not queue.is_empty():
		var item: Dictionary = queue.pop_back()
		var n: Node = item["node"]
		var xform: Transform3D = item["xform"]
		if n is Node3D and n != root_node:
			var n3 := n as Node3D
			if not n3.visible:
				continue
			xform = xform * n3.transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var ma := xform * mi.mesh.get_aabb()
				if not has_aabb:
					combined = ma
					has_aabb = true
				else:
					combined = combined.merge(ma)
		for child in n.get_children():
			queue.append({"node": child, "xform": xform})
	return combined if has_aabb else AABB()


var _preview_anim_idx: int = 0


func _cycle_character_animation() -> void:
	var slot := get_node_or_null("Turntable/ModelSlot")
	if slot == null:
		return
	for ch in slot.get_children():
		if ch.has_method("get_animation_names") and ch.has_method("play_animation"):
			var names: PackedStringArray = ch.call("get_animation_names")
			if not names.is_empty():
				_preview_anim_idx = (_preview_anim_idx + 1) % names.size()
				var anim_name: String = names[_preview_anim_idx]
				ch.call("play_animation", anim_name, 0.20, true)
				if _hud_detail_label != null:
					_hud_detail_label.text = "Animation [V]: %s (%d/%d)" % [anim_name, _preview_anim_idx + 1, names.size()]
				return


func get_visible_mesh_count() -> int:
	var slot := get_node_or_null("Turntable/ModelSlot")
	if slot == null:
		return 0
	return _count_meshes_recursive(slot)


func _count_meshes_recursive(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.visible and mi.mesh != null:
			total += 1
	for child in node.get_children():
		total += _count_meshes_recursive(child)
	return total


func _apply_roof_visibility() -> void:
	if _active_controller != null and is_instance_valid(_active_controller) and _active_controller.has_method("set_roof_hidden"):
		_active_controller.call("set_roof_hidden", hide_roof_preview)
	var slot := get_node_or_null("Turntable/ModelSlot")
	if slot != null:
		_set_roof_vis_recursive(slot, not hide_roof_preview)
	_update_status_text()


func _set_roof_vis_recursive(node: Node, vis: bool) -> void:
	if node is Node3D and node.is_in_group("preview_roof"):
		(node as Node3D).visible = vis
	for child in node.get_children():
		_set_roof_vis_recursive(child, vis)


func _refresh_materials() -> void:
	if _terrain_smat != null:
		var h_img := Image.create(16, 16, false, Image.FORMAT_RF)
		h_img.fill(Color(0.0, 0.0, 0.0, 1.0))

		var reg_img := Image.create(16, 16, false, Image.FORMAT_RGB8)
		reg_img.fill(REGION_COLORS[preview_region_id])

		var road_img := Image.create(16, 16, false, Image.FORMAT_RF)
		road_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		for y in range(11, 14):
			for x in range(16):
				road_img.set_pixel(x, y, Color(0.9, 0.0, 0.0, 1.0))

		_terrain_smat.set_shader_parameter("heightmap", ImageTexture.create_from_image(h_img))
		_terrain_smat.set_shader_parameter("region_mask", ImageTexture.create_from_image(reg_img))
		_terrain_smat.set_shader_parameter("road_mask", ImageTexture.create_from_image(road_img))
		_terrain_smat.set_shader_parameter("build_grid_opacity", 0.28 if show_modular_grid else 0.0)
		_bind_optional_pbr_triplet(_terrain_smat, "ground", "use_ground_pbr")
		_bind_optional_pbr_triplet(_terrain_smat, "grass", "use_grass_pbr")
		_bind_optional_pbr_triplet(_terrain_smat, "road", "use_road_pbr")
		_bind_optional_pbr_triplet(_terrain_smat, "cliff", "use_cliff_pbr")
		var lay_img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		var pad_hw := _effective_pad_w * 0.5 + 0.28
		var pad_hd := _effective_pad_d * 0.5 + 0.28
		var b_style := 1.0 if preview_region_id in [0, 2, 3] else 0.0
		for ly in range(32):
			for lx in range(32):
				var dx := absf(float(lx) - 15.5) / 15.5
				var dy := absf(float(ly) - 15.5) / 15.5
				var dist := sqrt(dx * dx + dy * dy)
				var r_grass := clampf((dist - 0.55) / 0.35, 0.0, 1.0)
				var wx := ((float(lx) + 0.5) / 32.0 - 0.5) * 56.0
				var wz := ((float(ly) + 0.5) / 32.0 - 0.5) * 56.0
				var sd := maxf(absf(wx) - pad_hw, absf(wz) - pad_hd)
				var g_ao := 1.0 if sd <= 0.0 else clampf(1.0 - sd / 2.2, 0.0, 1.0)
				lay_img.set_pixel(lx, ly, Color(r_grass, g_ao, b_style, 1.0))
		_terrain_smat.set_shader_parameter("ground_layout_mask", ImageTexture.create_from_image(lay_img))
		_terrain_smat.set_shader_parameter("use_layout_mask", true)
		_terrain_smat.set_shader_parameter("use_style_mask_b", true)

	if _foundation_mat != null:
		var rc: Color = REGION_COLORS[preview_region_id]
		_foundation_mat.albedo_color = Color(rc.r * 0.45 + 0.10, rc.g * 0.45 + 0.10, rc.b * 0.45 + 0.10)

	if _floor_smat != null:
		_floor_smat.set_shader_parameter("floor_style", preview_floor_style)
		var p_col := Color(0.34, 0.32, 0.29)
		var a_col := Color(0.24, 0.22, 0.20)
		if preview_floor_style == 0:
			p_col = Color(0.38, 0.28, 0.19)
			a_col = Color(0.25, 0.18, 0.12)
		elif preview_floor_style == 2:
			p_col = Color(0.42, 0.39, 0.34) if preview_region_id != 5 else Color(0.34, 0.30, 0.42)
			a_col = Color(0.26, 0.24, 0.22)
		_floor_smat.set_shader_parameter("primary_color", p_col)
		_floor_smat.set_shader_parameter("accent_color", a_col)
		_floor_smat.set_shader_parameter("floor_half_size", Vector2(maxf(0.4, (_effective_pad_w - 0.12) * 0.5), maxf(0.4, (_effective_pad_d - 0.12) * 0.5)))
		_floor_smat.set_shader_parameter("floor_is_round", false)
		_bind_optional_floor_pbr(_floor_smat)

	_update_status_text()


func _update_status_text() -> void:
	var floor_names := ["Sàn Gỗ (Timber)", "Sàn Đá Phiến (Flagstone)", "Sàn Hoàng Thành (Citadel Tile)"]
	var target_path := _get_resolved_model_path()
	var model_lbl := target_path.get_file() if not target_path.is_empty() else "Nhà Khung Mẫu"
	var idx_text := "[%d/%d]" % [catalog_index + 1, CATALOG_ITEMS.size()] if (use_catalog and not CATALOG_ITEMS.is_empty()) else "[Custom]"
	if _status_label != null:
		_status_label.text = "%s %s (%s)\n%s | Vùng [1-6]: %s\nẨn Mái [R]: %s | Lưới 4m [G]: %s | [N]/[P] Đổi Model" % [
			idx_text,
			_active_item_name,
			_active_category,
			model_lbl,
			REGION_NAMES[preview_region_id],
			"BẬT" if hide_roof_preview else "TẮT",
			"BẬT" if show_modular_grid else "TẮT",
		]
	if _hud_title_label != null:
		_hud_title_label.text = "MODEL PREVIEW %s — %s [%s]" % [idx_text, _active_item_name, _active_category]
	if _hud_detail_label != null:
		_hud_detail_label.text = "File: %s | Vùng: %s | %s | Mái ẩn: %s" % [
			model_lbl,
			REGION_NAMES[preview_region_id],
			floor_names[preview_floor_style],
			"BẬT" if hide_roof_preview else "TẮT",
		]


func _bind_optional_pbr_triplet(smat: ShaderMaterial, prefix: String, toggle_param: String) -> void:
	var base_dir := "res://assets/textures/terrain720"
	var alb := _load_optional_texture(base_dir.path_join(prefix + "_albedo.png"))
	if alb == null:
		smat.set_shader_parameter(toggle_param, false)
		return
	smat.set_shader_parameter(prefix + "_albedo_tex", alb)
	var nrm := _load_optional_texture(base_dir.path_join(prefix + "_normal.png"))
	if nrm != null:
		smat.set_shader_parameter(prefix + "_normal_tex", nrm)
	var rgh := _load_optional_texture(base_dir.path_join(prefix + "_roughness.png"))
	if rgh != null:
		smat.set_shader_parameter(prefix + "_roughness_tex", rgh)
	smat.set_shader_parameter(toggle_param, true)


func _bind_optional_floor_pbr(smat: ShaderMaterial) -> void:
	var base_dir := "res://assets/textures/terrain720"
	var alb := _load_optional_texture(base_dir.path_join("floor_albedo.png"))
	if alb == null:
		smat.set_shader_parameter("use_floor_pbr", false)
		return
	smat.set_shader_parameter("floor_albedo_tex", alb)
	var nrm := _load_optional_texture(base_dir.path_join("floor_normal.png"))
	if nrm != null:
		smat.set_shader_parameter("floor_normal_tex", nrm)
	var rgh := _load_optional_texture(base_dir.path_join("floor_roughness.png"))
	if rgh != null:
		smat.set_shader_parameter("floor_roughness_tex", rgh)
	smat.set_shader_parameter("use_floor_pbr", true)


func _load_optional_texture(res_path: String) -> Texture2D:
	if _pbr_tex_cache.has(res_path):
		return _pbr_tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if not img.has_mipmaps():
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	_pbr_tex_cache[res_path] = tex
	return tex
