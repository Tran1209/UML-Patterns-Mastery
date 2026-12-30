extends Node3D
class_name Map720PlaytestController

## Interactive MOBA Playtest Mode for 720x720m Map720.tscn
## Fixed -55 deg Survival Heroes isometric camera, WASD + Right-Click Click-to-Move + Space Dash,
## live Stealth Bush concealment (160 zones), interior Roof Cutaway, live Grayscale Readability toggle,
## and clickable 720m Minimap + 1..6 POI Quick-Teleport HUD.

const MAP_SCENE_PATH := "res://scenes/world/Map720.tscn"
const ROVER_SCENE_PATH := "res://assets/models/characters/MaleRoverMage.tscn"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const MINIMAP_TEX_PATH := "res://assets/maps/map720/debug_preview.png"
const WORLD_SIZE_M := 720.0
const HALF_WORLD_M := 360.0

const WALK_SPEED := 7.6
const SPRINT_SPEED := 15.0
const DASH_SPEED := 42.0
const DASH_DURATION := 0.16
const DASH_DISTANCE := 6.8
const DASH_OVERFLOW_MAX := 3.6
const DASH_STEP_M := 0.35
const DASH_CLIFF_HEIGHT_MAX := 0.14
const DASH_COOLDOWN := 0.90
const CAM_PITCH_DEG := -55.0
const CAM_Z_RATIO := 15.0 / 22.0 # Exact ArenaGameManager offset ratio (0, +22, +15)

const PRESET_POIS := [
	{"key": "1", "label": "Quảng Trường (Đô thị)", "pos": Vector2(4.0, -65.0)},
	{"key": "2", "label": "Khu Chợ (Đô thị)", "pos": Vector2(-50.0, 35.0)},
	{"key": "3", "label": "Nhà Giam (Đô thị)", "pos": Vector2(-96.0, -200.0)},
	{"key": "4", "label": "Tàng Kim Trấn (Tàn tích)", "pos": Vector2(-205.0, 118.0)},
	{"key": "5", "label": "Bộ Lạc (Tàn tích)", "pos": Vector2(45.0, -315.0)},
	{"key": "6", "label": "Phế Thôn (Tàn tích)", "pos": Vector2(190.0, 175.0)},
]

var map_root: Node3D = null
var hero: CharacterBody3D = null
var hero_visual_root: Node3D = null
var hero_ring_mesh: MeshInstance3D = null
var hero_ring_mat: StandardMaterial3D = null
var hero_body_mats: Array[StandardMaterial3D] = []
var moba_cam: Camera3D = null
var click_marker: MeshInstance3D = null
var click_marker_timer: float = 0.0

var cam_height: float = 22.0
var dynamic_walk_speed: float = WALK_SPEED
var dynamic_sprint_speed: float = SPRINT_SPEED
var move_target: Vector3 = Vector3.ZERO
var has_move_target: bool = false
var rmb_held: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var dash_start_pos: Vector3 = Vector3.ZERO
var dash_end_pos: Vector3 = Vector3.ZERO
var _dash_probe_cap: CapsuleShape3D = null
var walk_bob_phase: float = 0.0
var is_in_stealth_bush: bool = false
var is_stealth_concealed: bool = false
var is_stealth_revealed: bool = false
var stealth_reveal_reason: String = ""
var external_stealth_driven: bool = false
var _stealth_visual_initialized: bool = false
var grayscale_enabled: bool = false
var hud_visible: bool = true
var hud_blocks_input: bool = false
var poi_labels_visible: bool = false
var debug_panels: Array[Control] = []

var stealth_zones: Array[Dictionary] = []
var _layout_mask_img: Image = null
var _road_mask_img: Image = null
var _heightmap_img: Image = null
var pois_22: Array[Dictionary] = []
var building_roof_entries: Array[Dictionary] = []
var _perf_tick_counter: int = 0

# HUD widgets
var hud_layer: CanvasLayer = null
var hud_root: Control = null
var grayscale_rect: ColorRect = null
var status_label: Label = null
var stealth_banner: PanelContainer = null
var stealth_banner_label: Label = null
var _stealth_banner_style: StyleBoxFlat = null
var minimap_rect: TextureRect = null
var minimap_hero_dot: ColorRect = null
var zoom_label: Label = null


func _ready() -> void:
	_ensure_map_loaded()
	_load_manifest_data()
	_collect_stealth_bushes()
	_collect_building_roofs()
	_spawn_test_hero()
	_spawn_moba_camera()
	_spawn_click_marker()
	_build_hud()
	teleport_hero_to(Vector2(4.0, -65.0))


func _ensure_map_loaded() -> void:
	var existing := get_node_or_null("Map720")
	if existing is Node3D:
		map_root = existing as Node3D
	else:
		var packed := ResourceLoader.load(MAP_SCENE_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				inst.name = "Map720"
				add_child(inst)
				map_root = inst as Node3D
	if map_root != null:
		var static_cam := map_root.get_node_or_null("Environment/Camera3D") as Camera3D
		if static_cam != null:
			static_cam.current = false
		var poi_lbls := map_root.get_node_or_null("POILabels") as Node3D
		if poi_lbls != null:
			poi_lbls.visible = poi_labels_visible
		_unlock_grass_bush_colliders()
		_optimize_map_for_performance()


func _optimize_map_for_performance() -> void:
	if map_root == null:
		return

	# 1. DirectionalLight3D: chuyen 4-cascade -> 1 orthogonal shadow pass phu vua tam nhin MOBA (~58m)
	for dl in map_root.find_children("", "DirectionalLight3D", true, false):
		var light := dl as DirectionalLight3D
		if light != null:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			light.directional_shadow_blend_splits = false
			light.shadow_blur = 0.0
			light.directional_shadow_max_distance = 48.0

	# 2. Tat cast_shadow tren cac TerrainChunk phang (mat dat chi nhan bong, khong can do bong)
	var terrain_chunks := map_root.get_node_or_null("Terrain720/TerrainChunks")
	if terrain_chunks != null:
		for ch in terrain_chunks.get_children():
			if ch is GeometryInstance3D:
				(ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 3. Chia nho cac MultiMeshInstance3D toan map (720x720m) thanh cac o khong gian 60x60m
	#    de Godot frustum culling loai bo >95% cay/da/tuong nam ngoai man hinh moi khung hinh.
	_chunk_large_multimeshes(60.0)


func _chunk_large_multimeshes(cell_size: float) -> void:
	if map_root == null or cell_size <= 1.0:
		return
	var all_mmis := map_root.find_children("", "MultiMeshInstance3D", true, false)
	var chunked_sources := 0
	var total_chunks := 0

	for node in all_mmis:
		var mmi := node as MultiMeshInstance3D
		if mmi == null or not is_instance_valid(mmi):
			continue
		var src_mm := mmi.multimesh
		if src_mm == null or src_mm.mesh == null or src_mm.instance_count <= 16:
			continue
		if src_mm.transform_format != MultiMesh.TRANSFORM_3D:
			continue

		var name_low := mmi.name.to_lower()
		var disable_shadow := (
			name_low.contains("rocksmultimesh")
			or name_low.contains("stealthbush")
			or name_low.contains("bush")
			or name_low.contains("tombstone")
			or name_low.contains("hangingcage")
		)

		var count := src_mm.instance_count
		var use_colors := src_mm.use_colors
		var use_custom := src_mm.use_custom_data
		var g_xform := mmi.global_transform
		var buckets := {}

		for i in range(count):
			var xf := src_mm.get_instance_transform(i)
			var wp := g_xform * xf.origin
			var key := Vector2i(int(floor(wp.x / cell_size)), int(floor(wp.z / cell_size)))
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(i)

		if buckets.size() <= 1:
			if disable_shadow:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue

		var parent := mmi.get_parent()
		if parent == null:
			continue

		var container := Node3D.new()
		container.name = "%s_Chunks" % mmi.name
		container.transform = mmi.transform
		container.visible = mmi.visible
		parent.add_child(container)

		var target_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if disable_shadow else mmi.cast_shadow

		for key in buckets.keys():
			var idxs: Array = buckets[key]
			var chunk_mm := MultiMesh.new()
			chunk_mm.transform_format = MultiMesh.TRANSFORM_3D
			chunk_mm.use_colors = use_colors
			chunk_mm.use_custom_data = use_custom
			chunk_mm.mesh = src_mm.mesh
			chunk_mm.instance_count = idxs.size()

			for j in range(idxs.size()):
				var src_i: int = int(idxs[j])
				chunk_mm.set_instance_transform(j, src_mm.get_instance_transform(src_i))
				if use_colors:
					chunk_mm.set_instance_color(j, src_mm.get_instance_color(src_i))
				if use_custom:
					chunk_mm.set_instance_custom_data(j, src_mm.get_instance_custom_data(src_i))

			var chunk_mmi := MultiMeshInstance3D.new()
			chunk_mmi.name = "C_%d_%d" % [key.x, key.y]
			chunk_mmi.multimesh = chunk_mm
			chunk_mmi.material_override = mmi.material_override
			chunk_mmi.layers = mmi.layers
			chunk_mmi.gi_mode = mmi.gi_mode
			chunk_mmi.cast_shadow = target_shadow
			container.add_child(chunk_mmi)
			total_chunks += 1

		mmi.visible = false
		mmi.queue_free()
		chunked_sources += 1

	print("[Map720Playtest] Spatial chunked %d map-wide MultiMeshes into %d culled %.0fm chunks." % [chunked_sources, total_chunks, cell_size])


func _unlock_grass_bush_colliders() -> void:
	if map_root == null:
		return

	# 1. Loai bo 3.442 box collider vo hinh bao quanh cac mang co xanh dam (LargeClusterColliders)
	#    de nhan vat va bot di chuyen & an than tu do trong toan bo vung co xanh dam.
	var removed_cluster_shapes := 0
	var cluster_bodies := map_root.find_children("LargeClusterColliders", "StaticBody3D", true, false)
	for cb in cluster_bodies:
		var body := cb as StaticBody3D
		if body == null:
			continue
		body.collision_layer = 0
		body.collision_mask = 0
		for ch in body.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = true
				removed_cluster_shapes += 1
		body.queue_free()

	# 2. Loai bo 711 collider vo hinh "neg_z_occluder" (style == "natural") nam tren co xanh dam,
	#    nhung GIU NGUYEN 159 tuong da/hang rao co hinh that ("tight_barrier") + nui bien + tuong ngan.
	var natural_neg_z_indices := {}
	var obs_json_path := "res://assets/maps/map720/obstacle_colliders.json"
	if FileAccess.file_exists(obs_json_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(obs_json_path))
		if parsed is Dictionary:
			var col_list = (parsed as Dictionary).get("colliders", [])
			if col_list is Array:
				for i in range(col_list.size()):
					var entry = col_list[i]
					if entry is Dictionary:
						var kind := str((entry as Dictionary).get("kind", ""))
						var style := str((entry as Dictionary).get("style", ""))
						if kind == "neg_z_occluder" and style != "tight_barrier":
							natural_neg_z_indices[i] = true

	var removed_neg_z := 0
	if not natural_neg_z_indices.is_empty():
		var obs_bodies := map_root.find_children("ObstacleColliders", "StaticBody3D", true, false)
		for ob in obs_bodies:
			for ch in ob.get_children():
				if not (ch is CollisionShape3D):
					continue
				var cname := ch.name
				if cname.begins_with("Obstacle_neg_z_occluder_"):
					var idx_str := cname.trim_prefix("Obstacle_neg_z_occluder_")
					if idx_str.is_valid_int() and natural_neg_z_indices.has(int(idx_str)):
						(ch as CollisionShape3D).disabled = true
						ch.queue_free()
						removed_neg_z += 1

	print("[Map720Playtest] Unlocked dark-green grass stealth zones: removed %d LargeCluster shapes + %d natural neg_z shapes (kept cliffs, walls, tight_barriers, buildings)." % [removed_cluster_shapes, removed_neg_z])
	_ensure_rock_and_tree_colliders()


func _ensure_rock_and_tree_colliders() -> void:
	if map_root == null:
		return
	var scatter_root := map_root.get_node_or_null("StaticScatter") as Node3D
	if scatter_root == null:
		return

	# 1. Tao collider vat ly (StaticBody3D) khop sat tung tang da trong RocksMultiMesh
	#    de nguoi choi, AI Bot va dan deu bi tang da can duong (lam vat can chien thuat that)
	var rock_cols_added := 0
	if scatter_root.get_node_or_null("RockColliders") == null:
		var rocks_mmi := scatter_root.get_node_or_null("RocksMultiMesh") as MultiMeshInstance3D
		if rocks_mmi != null and rocks_mmi.multimesh != null and rocks_mmi.multimesh.mesh != null:
			var mm := rocks_mmi.multimesh
			var mesh_aabb := mm.mesh.get_aabb()
			var rock_body := StaticBody3D.new()
			rock_body.name = "RockColliders"
			rock_body.transform = rocks_mmi.transform
			rock_body.collision_layer = 1
			rock_body.collision_mask = 0

			var aabb_center := mesh_aabb.get_center()
			for i in range(mm.instance_count):
				var xf := mm.get_instance_transform(i)
				var sx := xf.basis.x.length()
				var sy := xf.basis.y.length()
				var sz := xf.basis.z.length()
				if sx < 0.05 or sy < 0.05 or sz < 0.05:
					continue

				var rot_basis := xf.basis.orthonormalized()
				var w := maxf(0.45, mesh_aabb.size.x * sx * 0.86)
				var d := maxf(0.45, mesh_aabb.size.z * sz * 0.86)
				var h := maxf(1.85, mesh_aabb.size.y * sy)

				var col := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(w, h, d)
				col.shape = box
				var center_xz := xf * Vector3(aabb_center.x, 0.0, aabb_center.z)
				col.transform = Transform3D(rot_basis, Vector3(center_xz.x, xf.origin.y + h * 0.5, center_xz.z))
				rock_body.add_child(col)
				rock_cols_added += 1
			scatter_root.add_child(rock_body)

	# 2. Tao collider goc cay (hinh tru gon) cho cac cay trong TreeVariants de khong di xuyen than cay
	var tree_cols_added := 0
	if scatter_root.get_node_or_null("TreeTrunkColliders") == null:
		var variants_root := scatter_root.get_node_or_null("TreeVariants") as Node3D
		if variants_root != null:
			var tree_body := StaticBody3D.new()
			tree_body.name = "TreeTrunkColliders"
			tree_body.collision_layer = 1
			tree_body.collision_mask = 0

			var shared_cyl := CylinderShape3D.new()
			shared_cyl.radius = 0.52
			shared_cyl.height = 3.2

			for ch in variants_root.get_children():
				if not (ch is MultiMeshInstance3D):
					continue
				var tmmi := ch as MultiMeshInstance3D
				if tmmi.multimesh == null:
					continue
				var tmm := tmmi.multimesh
				for i in range(tmm.instance_count):
					var txf := tmm.get_instance_transform(i)
					var col := CollisionShape3D.new()
					col.shape = shared_cyl
					col.position = Vector3(txf.origin.x, txf.origin.y + 1.6, txf.origin.z)
					tree_body.add_child(col)
					tree_cols_added += 1
			scatter_root.add_child(tree_body)

	if rock_cols_added > 0 or tree_cols_added > 0:
		print("[Map720Playtest] Built solid obstacles: %d RockColliders + %d TreeTrunkColliders (grass remains walkable for stealth)." % [rock_cols_added, tree_cols_added])


func _load_manifest_data() -> void:
	pois_22.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var raw_pois = (parsed as Dictionary).get("pois_22", [])
	if raw_pois is Array:
		for p in raw_pois:
			if p is Dictionary:
				pois_22.append(p as Dictionary)


func _collect_stealth_bushes() -> void:
	stealth_zones.clear()
	for node in get_tree().get_nodes_in_group("stealth_bush_zone"):
		if node is Node3D:
			var n3 := node as Node3D
			var rad: float = float(n3.get_meta("bush_radius", 2.2))
			stealth_zones.append({
				"pos": Vector2(n3.global_position.x, n3.global_position.z),
				"radius": maxf(1.2, rad),
			})
	_layout_mask_img = _load_mask_image_safe("res://assets/maps/map720/ground_layout_mask.png")
	_road_mask_img = _load_mask_image_safe("res://assets/maps/map720/road_mask.png")
	_heightmap_img = _load_mask_image_safe("res://assets/maps/map720/heightmap.png")


func _load_mask_image_safe(res_path: String) -> Image:
	if FileAccess.file_exists(res_path):
		var raw := Image.new()
		if raw.load(ProjectSettings.globalize_path(res_path)) == OK and not raw.is_empty():
			return raw
	if ResourceLoader.exists(res_path):
		var tex := ResourceLoader.load(res_path) as Texture2D
		if tex != null:
			var img := tex.get_image()
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				return img
	return null


func _collect_building_roofs() -> void:
	building_roof_entries.clear()
	if map_root == null:
		return
	var pois_node := map_root.get_node_or_null("POIs")
	if pois_node == null:
		return
	for region_node in pois_node.get_children():
		for b_node in region_node.get_children():
			if not (b_node is Node3D):
				continue
			var bn := b_node as Node3D
			var roofs: Array[Node3D] = []
			var controller: BuildingPrefabController = null
			var bw: float = float(bn.get_meta("width_m", 6.0))
			var bd: float = float(bn.get_meta("depth_m", 6.0))
			var shape_cat := str(bn.get_meta("shape_category", ""))
			var is_round := (shape_cat in ["round_hut_cluster", "circular_temple"])
			var prefab_slot := bn.get_node_or_null("PrefabSlot") as Node3D
			if prefab_slot != null and prefab_slot.get_child_count() > 0:
				var first_prefab := prefab_slot.get_child(0) as Node3D
				if first_prefab != null:
					controller = _find_building_controller_recursive(first_prefab)
					if first_prefab.has_meta("source_footprint_xz"):
						var fp: Vector2 = first_prefab.get_meta("source_footprint_xz")
						bw = fp.x * absf(first_prefab.scale.x)
						bd = fp.y * absf(first_prefab.scale.z)
				if controller != null:
					for rf in controller.get_roof_nodes():
						if is_instance_valid(rf) and not roofs.has(rf):
							roofs.append(rf)
				_find_prefab_roofs_recursive(prefab_slot, roofs)
			else:
				_find_roofs_recursive(bn, roofs)
			if controller == null and roofs.is_empty():
				continue
			var interior_shapes: Array[Dictionary] = []
			if controller != null:
				interior_shapes = _collect_interior_shapes(bn, controller)
			var entry := {
				"pos": Vector2(bn.global_position.x, bn.global_position.z),
				"hw": bw * 0.5 + 0.35,
				"hd": bd * 0.5 + 0.35,
				"is_round": is_round,
				"rot_y": bn.rotation.y,
				"roofs": roofs,
				"interior_shapes": interior_shapes,
				"hidden": false,
			}
			if controller != null:
				entry["controller"] = controller
			building_roof_entries.append(entry)


func _collect_interior_shapes(bn: Node3D, controller: BuildingPrefabController) -> Array[Dictionary]:
	var shapes: Array[Dictionary] = []
	var trigger := controller.interior_trigger
	if trigger == null:
		trigger = controller.get_node_or_null("InteriorTrigger") as Area3D
	if trigger == null:
		return shapes
	var bn_inv := bn.global_transform.affine_inverse()
	for ch in trigger.get_children():
		if not (ch is CollisionShape3D):
			continue
		var cs := ch as CollisionShape3D
		if cs.disabled or cs.shape == null:
			continue
		var rel_xform := bn_inv * cs.global_transform
		var rel_inv := rel_xform.affine_inverse()
		var sx := maxf(rel_xform.basis.x.length(), 0.01)
		var sz := maxf(rel_xform.basis.z.length(), 0.01)
		if cs.shape is BoxShape3D:
			var bshape := cs.shape as BoxShape3D
			shapes.append({
				"type": "box",
				"rel_inv": rel_inv,
				"origin_y": rel_xform.origin.y,
				"hx": bshape.size.x * 0.5 + 0.20 / sx,
				"hz": bshape.size.z * 0.5 + 0.20 / sz,
			})
		elif cs.shape is CylinderShape3D:
			var cshape := cs.shape as CylinderShape3D
			shapes.append({
				"type": "cylinder",
				"rel_inv": rel_inv,
				"origin_y": rel_xform.origin.y,
				"r": cshape.radius + 0.20 / maxf(sx, sz),
			})
	return shapes


func _find_building_controller_recursive(node: Node) -> BuildingPrefabController:
	if node is BuildingPrefabController:
		return node as BuildingPrefabController
	for ch in node.get_children():
		var found := _find_building_controller_recursive(ch)
		if found != null:
			return found
	return null


func _find_roofs_recursive(node: Node, out: Array[Node3D]) -> void:
	if node is Node3D and node.is_in_group("building_roof") and (node as Node3D).visible:
		var n3 := node as Node3D
		if not out.has(n3):
			out.append(n3)
	for ch in node.get_children():
		_find_roofs_recursive(ch, out)


func _find_prefab_roofs_recursive(node: Node, out: Array[Node3D]) -> void:
	if node is Node3D:
		var n_low := node.name.to_lower()
		if node.is_in_group("building_roof") or n_low == "roof" or n_low.ends_with("_roof") or n_low.begins_with("roof_"):
			var n3 := node as Node3D
			if not out.has(n3):
				out.append(n3)
	for ch in node.get_children():
		_find_prefab_roofs_recursive(ch, out)


func _spawn_test_hero() -> void:
	hero = CharacterBody3D.new()
	hero.name = "PlaytestHero"
	hero.add_to_group("player")
	hero.floor_max_angle = deg_to_rad(50.0)
	hero.floor_snap_length = 0.4
	hero.wall_min_slide_angle = deg_to_rad(10.0)
	add_child(hero)

	var col := CollisionShape3D.new()
	col.name = "HeroCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.90, 0.0)
	hero.add_child(col)

	hero_body_mats.clear()
	var loaded_rover := false
	if ResourceLoader.exists(ROVER_SCENE_PATH):
		var rover_packed := ResourceLoader.load(ROVER_SCENE_PATH) as PackedScene
		if rover_packed != null:
			var rover_inst := rover_packed.instantiate()
			if rover_inst is Node3D:
				hero_visual_root = rover_inst as Node3D
				hero_visual_root.name = "HeroVisuals"
				hero.add_child(hero_visual_root)
				loaded_rover = true
			elif rover_inst != null:
				rover_inst.queue_free()

	if not loaded_rover:
		hero_visual_root = Node3D.new()
		hero_visual_root.name = "HeroVisuals"
		hero_visual_root.scale = Vector3(1.12, 1.12, 1.12)
		hero.add_child(hero_visual_root)

		# High-contrast Tier-3 hero palette so silhouette reads sharply over muted ground
		var torso_mat := _make_hero_mat(Color(0.14, 0.62, 0.98), Color(0.06, 0.22, 0.40))
		var trim_mat := _make_hero_mat(Color(0.98, 0.80, 0.20), Color(0.32, 0.22, 0.04))
		var head_mat := _make_hero_mat(Color(0.96, 0.90, 0.80), Color(0.10, 0.08, 0.06))
		var blade_mat := _make_hero_mat(Color(0.35, 0.95, 1.0), Color(0.25, 0.78, 0.95))

		# Body capsule
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.36
		torso_mesh.height = 1.15
		torso.mesh = torso_mesh
		torso.position = Vector3(0.0, 0.68, 0.0)
		torso.material_override = torso_mat
		hero_visual_root.add_child(torso)

		# Shoulders bar
		var shoulders := MeshInstance3D.new()
		var sh_mesh := BoxMesh.new()
		sh_mesh.size = Vector3(0.96, 0.26, 0.40)
		shoulders.mesh = sh_mesh
		shoulders.position = Vector3(0.0, 1.05, 0.0)
		shoulders.material_override = trim_mat
		hero_visual_root.add_child(shoulders)

		# Head sphere
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.28
		head_mesh.height = 0.56
		head.mesh = head_mesh
		head.position = Vector3(0.0, 1.48, 0.0)
		head.material_override = head_mat
		hero_visual_root.add_child(head)

		# Forward-facing energy blade (+Z local = forward after atan2(dir.x, dir.z))
		var blade := MeshInstance3D.new()
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.12, 0.14, 1.15)
		blade.mesh = blade_mesh
		blade.position = Vector3(0.46, 0.92, 0.52)
		blade.material_override = blade_mat
		hero_visual_root.add_child(blade)

	# Dark Avalon Glowing Dual-Layer MOBA Aura Ring + Rising Energy Sparks + Ambient Fireflies
	hero_ring_mesh = MeshInstance3D.new()
	hero_ring_mesh.name = "SelectionRing"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.78
	ring.outer_radius = 0.91
	ring.rings = 32
	ring.ring_segments = 8
	hero_ring_mesh.mesh = ring
	hero_ring_mesh.position = Vector3(0.0, 0.07, 0.0)
	hero_ring_mesh.scale = Vector3(1.0, 0.14, 1.0)
	hero_ring_mat = StandardMaterial3D.new()
	hero_ring_mat.albedo_color = Color(0.28, 0.96, 1.0, 0.95)
	hero_ring_mat.emission_enabled = true
	hero_ring_mat.emission = Color(0.18, 0.94, 1.0)
	hero_ring_mat.emission_energy_multiplier = 2.6
	hero_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hero_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hero_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hero_ring_mat.no_depth_test = false
	hero_ring_mat.render_priority = 4
	hero_ring_mesh.material_override = hero_ring_mat
	hero.add_child(hero_ring_mesh)

	# Outer soft secondary halo ring
	var outer_ring := MeshInstance3D.new()
	outer_ring.name = "SelectionOuterRing"
	var oring := TorusMesh.new()
	oring.inner_radius = 0.96
	oring.outer_radius = 1.03
	oring.rings = 32
	oring.ring_segments = 6
	outer_ring.mesh = oring
	outer_ring.position = Vector3(0.0, 0.06, 0.0)
	outer_ring.scale = Vector3(1.0, 0.10, 1.0)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.16, 0.78, 1.0, 0.55)
	outer_mat.emission_enabled = true
	outer_mat.emission = Color(0.16, 0.85, 1.0)
	outer_mat.emission_energy_multiplier = 1.8
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_ring.material_override = outer_mat
	hero.add_child(outer_ring)

	# Vertical translucent cyan aura curtain rising from the ring
	var aura_wall := MeshInstance3D.new()
	aura_wall.name = "SelectionAuraCurtain"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.88
	cyl.bottom_radius = 0.86
	cyl.height = 0.85
	cyl.radial_segments = 28
	cyl.cap_top = false
	cyl.cap_bottom = false
	aura_wall.mesh = cyl
	aura_wall.position = Vector3(0.0, 0.48, 0.0)
	aura_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var aura_shader := Shader.new()
	aura_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float fade = pow(v, 1.9);
	float pulse = 0.86 + 0.14 * sin(TIME * 3.4 + UV.x * 12.566);
	ALBEDO = vec3(0.20, 0.88, 1.0) * 1.55 * pulse;
	ALPHA = fade * 0.42;
}
"""
	var aura_mat := ShaderMaterial.new()
	aura_mat.shader = aura_shader
	aura_wall.material_override = aura_mat
	hero.add_child(aura_wall)

	# Rising cyan arcane sparks around hero ring
	var sparks := CPUParticles3D.new()
	sparks.name = "AuraRisingSparks"
	sparks.amount = 16
	sparks.lifetime = 1.45
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_radius = 0.86
	sparks.emission_ring_inner_radius = 0.72
	sparks.emission_ring_height = 0.15
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 12.0
	sparks.gravity = Vector3(0.0, 0.18, 0.0)
	sparks.initial_velocity_min = 0.45
	sparks.initial_velocity_max = 0.95
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.09, 0.09)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(0.45, 0.98, 1.0, 0.92)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(0.30, 0.95, 1.0)
	spark_mat.emission_energy_multiplier = 2.6
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mesh.material = spark_mat
	sparks.mesh = spark_mesh
	sparks.position = Vector3(0.0, 0.12, 0.0)
	hero.add_child(sparks)

	# Subtle warm twilight fireflies drifting around the courtyard
	var fireflies := CPUParticles3D.new()
	fireflies.name = "AmbientFireflies"
	fireflies.amount = 26
	fireflies.lifetime = 4.2
	fireflies.preprocess = 2.0
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(14.0, 2.2, 14.0)
	fireflies.direction = Vector3(0.0, 1.0, 0.0)
	fireflies.spread = 180.0
	fireflies.gravity = Vector3(0.0, 0.04, 0.0)
	fireflies.initial_velocity_min = 0.12
	fireflies.initial_velocity_max = 0.35
	var ff_mesh := QuadMesh.new()
	ff_mesh.size = Vector2(0.11, 0.11)
	var ff_mat := StandardMaterial3D.new()
	ff_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.85)
	ff_mat.emission_enabled = true
	ff_mat.emission = Color(1.0, 0.82, 0.32)
	ff_mat.emission_energy_multiplier = 2.8
	ff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ff_mesh.material = ff_mat
	fireflies.mesh = ff_mesh
	fireflies.position = Vector3(0.0, 1.6, 0.0)
	hero.add_child(fireflies)


func _make_hero_mat(albedo: Color, emission_col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.35
	mat.metallic = 0.15
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = 0.85
	hero_body_mats.append(mat)
	return mat


func _spawn_moba_camera() -> void:
	moba_cam = Camera3D.new()
	moba_cam.name = "MobaPlaytestCamera"
	moba_cam.fov = 50.0
	moba_cam.near = 0.5
	moba_cam.far = 92.0
	moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	add_child(moba_cam)
	moba_cam.current = true


func _spawn_click_marker() -> void:
	click_marker = MeshInstance3D.new()
	click_marker.name = "ClickMoveRing"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.58
	ring.rings = 20
	ring.ring_segments = 6
	click_marker.mesh = ring
	click_marker.scale = Vector3(1.0, 0.12, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 1.0, 0.45, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 1.0, 0.45)
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	click_marker.material_override = mat
	click_marker.visible = false
	add_child(click_marker)


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "PlaytestHUD"
	add_child(hud_layer)

	# Fullscreen optional Grayscale Readability shader overlay (toggle [G])
	grayscale_rect = ColorRect.new()
	grayscale_rect.name = "GrayscaleOverlay"
	grayscale_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grayscale_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grayscale_rect.visible = false
	var gshader := Shader.new()
	gshader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(l), 1.0);
}
"""
	var gmat := ShaderMaterial.new()
	gmat.shader = gshader
	grayscale_rect.material = gmat
	hud_layer.add_child(grayscale_rect)

	hud_root = Control.new()
	hud_root.name = "HudRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud_root)

	# Top-left status & controls panel
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(14.0, 14.0)
	top_panel.custom_minimum_size = Vector2(410.0, 0.0)
	var style_box := StyleBoxFlat.new()
	style_box.bg_color = Color(0.06, 0.08, 0.11, 0.78)
	style_box.border_color = Color(0.20, 0.75, 0.92, 0.65)
	style_box.set_border_width_all(1)
	style_box.set_corner_radius_all(8)
	style_box.set_content_margin_all(10)
	top_panel.add_theme_stylebox_override("panel", style_box)
	hud_root.add_child(top_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	top_panel.add_child(vbox)

	var title := Label.new()
	title.text = "MAP 720 — CHẾ ĐỘ CHƠI THỬ MOBA (Góc nhìn -55°)"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	vbox.add_child(title)

	status_label = Label.new()
	status_label.text = "Đang tải..."
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	vbox.add_child(status_label)

	zoom_label = Label.new()
	zoom_label.text = "WASD / Chuột phải: Di chuyển | Shift: Chạy nhanh | Space: Lướt | Cuộn chuột: Zoom"
	zoom_label.add_theme_font_size_override("font_size", 12)
	zoom_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
	vbox.add_child(zoom_label)

	var sub_hint := Label.new()
	sub_hint.text = "[1-6] Nhảy POI | Click Minimap: Dịch chuyển | [G] Thang xám | [L] Nhãn 3D | [H] Ẩn HUD"
	sub_hint.add_theme_font_size_override("font_size", 11)
	sub_hint.add_theme_color_override("font_color", Color(0.70, 0.85, 0.74))
	vbox.add_child(sub_hint)

	# Bottom-center Stealth Banner (raised above Bottom Dragon Action Bar)
	stealth_banner = PanelContainer.new()
	stealth_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stealth_banner.offset_left = -230.0
	stealth_banner.offset_right = 230.0
	stealth_banner.offset_top = -134.0
	stealth_banner.offset_bottom = -96.0
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.06, 0.24, 0.12, 0.86)
	sb_style.border_color = Color(0.32, 0.95, 0.48, 0.90)
	sb_style.set_border_width_all(2)
	sb_style.set_corner_radius_all(10)
	sb_style.set_content_margin_all(6)
	_stealth_banner_style = sb_style
	stealth_banner.add_theme_stylebox_override("panel", sb_style)
	stealth_banner.visible = false
	hud_root.add_child(stealth_banner)

	stealth_banner_label = Label.new()
	stealth_banner_label.text = "🌿 ĐANG ẨN THÂN TRONG BỤI CỎ (STEALTH)"
	stealth_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stealth_banner_label.add_theme_font_size_override("font_size", 14)
	stealth_banner_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	stealth_banner.add_child(stealth_banner_label)

	# Top-right Quick POI Teleport Buttons
	var poi_panel := PanelContainer.new()
	poi_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	poi_panel.offset_left = -255.0
	poi_panel.offset_right = -14.0
	poi_panel.offset_top = 14.0
	poi_panel.offset_bottom = 245.0
	poi_panel.add_theme_stylebox_override("panel", style_box)
	hud_root.add_child(poi_panel)

	var poi_box := VBoxContainer.new()
	poi_box.add_theme_constant_override("separation", 4)
	poi_panel.add_child(poi_box)

	var poi_title := Label.new()
	poi_title.text = "Dịch chuyển nhanh (Phím 1–6)"
	poi_title.add_theme_font_size_override("font_size", 13)
	poi_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	poi_box.add_child(poi_title)

	for item_entry in PRESET_POIS:
		var item: Dictionary = item_entry
		var btn := Button.new()
		btn.text = "[%s] %s" % [str(item["key"]), str(item["label"])]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		var target_pos: Vector2 = item["pos"]
		btn.pressed.connect(func() -> void: teleport_hero_to(target_pos))
		poi_box.add_child(btn)

	# Bottom-right Interactive 720m Minimap (click to teleport anywhere!)
	var mm_panel := PanelContainer.new()
	mm_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mm_panel.offset_left = -238.0
	mm_panel.offset_right = -14.0
	mm_panel.offset_top = -238.0
	mm_panel.offset_bottom = -14.0
	mm_panel.add_theme_stylebox_override("panel", style_box)
	hud_root.add_child(mm_panel)

	minimap_rect = TextureRect.new()
	minimap_rect.name = "MinimapRect"
	minimap_rect.custom_minimum_size = Vector2(204.0, 204.0)
	minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	minimap_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(MINIMAP_TEX_PATH):
		minimap_rect.texture = ResourceLoader.load(MINIMAP_TEX_PATH) as Texture2D
	minimap_rect.gui_input.connect(_on_minimap_gui_input)
	mm_panel.add_child(minimap_rect)

	minimap_hero_dot = ColorRect.new()
	minimap_hero_dot.name = "HeroDot"
	minimap_hero_dot.size = Vector2(8.0, 8.0)
	minimap_hero_dot.color = Color(0.15, 0.98, 1.0, 1.0)
	minimap_hero_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_rect.add_child(minimap_hero_dot)

	debug_panels = [top_panel, poi_panel, mm_panel]
	if get_node_or_null("ArenaHudHost") != null:
		hud_visible = false
		for dp in debug_panels:
			dp.visible = false


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var sz := minimap_rect.size
			if sz.x > 1.0 and sz.y > 1.0:
				var u := clampf(mb.position.x / sz.x, 0.03, 0.97)
				var v := clampf(mb.position.y / sz.y, 0.03, 0.97)
				var wx := (u - 0.5) * WORLD_SIZE_M
				var wz := (v - 0.5) * WORLD_SIZE_M
				teleport_hero_to(Vector2(wx, wz))
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if hud_blocks_input:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var allow_poi_tp := hud_visible or get_node_or_null("ArenaHudHost") == null
			match ke.keycode:
				KEY_1:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[0]["pos"])
				KEY_2:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[1]["pos"])
				KEY_3:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[2]["pos"])
				KEY_4:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[3]["pos"])
				KEY_5:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[4]["pos"])
				KEY_6:
					if allow_poi_tp: teleport_hero_to(PRESET_POIS[5]["pos"])
				KEY_SPACE:
					trigger_dash()
				KEY_G:
					grayscale_enabled = not grayscale_enabled
					if grayscale_rect != null:
						grayscale_rect.visible = grayscale_enabled
				KEY_L:
					poi_labels_visible = not poi_labels_visible
					if map_root != null:
						var poi_lbls := map_root.get_node_or_null("POILabels") as Node3D
						if poi_lbls != null:
							poi_lbls.visible = poi_labels_visible
				KEY_H:
					hud_visible = not hud_visible
					if debug_panels.size() > 0:
						for dp in debug_panels:
							if is_instance_valid(dp):
								dp.visible = hud_visible
					elif hud_root != null:
						hud_root.visible = hud_visible
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			rmb_held = mb.pressed
			if mb.pressed:
				_set_click_move_from_mouse()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_height = clampf(cam_height - 2.0, 12.0, 38.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_height = clampf(cam_height + 2.0, 12.0, 38.0)


func _set_click_move_from_mouse() -> void:
	var hit_pt := _raycast_mouse_to_ground()
	if hit_pt.y > -900.0:
		move_target = Vector3(clampf(hit_pt.x, -345.0, 345.0), 0.0, clampf(hit_pt.z, -345.0, 345.0))
		has_move_target = true
		if click_marker != null:
			click_marker.global_position = Vector3(move_target.x, hit_pt.y + 0.09, move_target.z)
			click_marker.visible = true
			click_marker_timer = 0.55


func _raycast_mouse_to_ground() -> Vector3:
	if moba_cam == null:
		return Vector3(0.0, -999.0, 0.0)
	var mpos := get_viewport().get_mouse_position()
	var origin := moba_cam.project_ray_origin(mpos)
	var dir := moba_cam.project_ray_normal(mpos)
	if absf(dir.y) < 0.001:
		return Vector3(0.0, -999.0, 0.0)
	var t := -origin.y / dir.y
	if t <= 0.0:
		return Vector3(0.0, -999.0, 0.0)
	return origin + dir * t


func trigger_dash() -> void:
	if hero == null or dash_cd_timer > 0.0:
		return
	var dir_vec := _read_wasd_dir()
	if dir_vec.length_squared() < 0.01:
		var mpt := _raycast_mouse_to_ground()
		if mpt.y > -900.0:
			var diff := Vector3(mpt.x - hero.global_position.x, 0.0, mpt.z - hero.global_position.z)
			if diff.length_squared() > 0.05:
				dir_vec = diff.normalized()
	if dir_vec.length_squared() < 0.01:
		dir_vec = Vector3(sin(hero_visual_root.rotation.y), 0.0, cos(hero_visual_root.rotation.y)).normalized()
	dash_dir = dir_vec.normalized()
	dash_start_pos = hero.global_position
	dash_end_pos = resolve_phase_dash_destination(dash_start_pos, dash_dir, DASH_DISTANCE)
	if hero_visual_root != null:
		hero_visual_root.rotation.y = atan2(dash_dir.x, dash_dir.z)
	dash_timer = DASH_DURATION
	dash_cd_timer = DASH_COOLDOWN
	has_move_target = false


func _is_heightmap_flat_walkable(wx: float, wz: float) -> bool:
	if _heightmap_img == null:
		return true
	var hw := _heightmap_img.get_width()
	var hh := _heightmap_img.get_height()
	if hw <= 0 or hh <= 0:
		return true
	var offsets := [
		Vector2.ZERO,
		Vector2(0.45, 0.0),
		Vector2(-0.45, 0.0),
		Vector2(0.0, 0.45),
		Vector2(0.0, -0.45),
	]
	for off: Vector2 in offsets:
		var u := clampf((wx + off.x + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 0.9999)
		var v := clampf((wz + off.y + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 0.9999)
		var px := clampi(int(u * hw), 0, hw - 1)
		var py := clampi(int(v * hh), 0, hh - 1)
		if _heightmap_img.get_pixel(px, py).r >= DASH_CLIFF_HEIGHT_MAX:
			return false
	return true


func is_dash_landing_safe(wx: float, wz: float, out_y: Array = []) -> bool:
	if wx < -346.0 or wx > 346.0 or wz < -346.0 or wz > 346.0:
		return false
	if not _is_heightmap_flat_walkable(wx, wz):
		return false
	var w3d := get_world_3d()
	if w3d == null or hero == null:
		if out_y.size() > 0:
			out_y[0] = 0.05
		return true

	var space := w3d.direct_space_state
	var hero_rids: Array[RID] = [hero.get_rid()]

	# Ray tu Y=2.55 (duoi mai nha) xuong mat dat/san nha de cho phep luot xuyen tuong vao trong nha
	var q_ground := PhysicsRayQueryParameters3D.create(Vector3(wx, 2.55, wz), Vector3(wx, -2.5, wz))
	q_ground.collision_mask = 1
	q_ground.collide_with_areas = false
	q_ground.collide_with_bodies = true
	q_ground.hit_from_inside = false
	q_ground.exclude = hero_rids
	var ghit: Dictionary = space.intersect_ray(q_ground)
	if ghit.is_empty():
		return false
	var hy: float = (ghit["position"] as Vector3).y
	if hy < -0.15 or hy > 0.45:
		return false

	# Kiem tra khong nam ben trong bat ky tuong, da, goc cay, hang rao hay vat can ran nao
	if _dash_probe_cap == null:
		_dash_probe_cap = CapsuleShape3D.new()
		_dash_probe_cap.radius = 0.52
		_dash_probe_cap.height = 1.62
	var q_shape := PhysicsShapeQueryParameters3D.new()
	q_shape.shape = _dash_probe_cap
	q_shape.transform = Transform3D(Basis.IDENTITY, Vector3(wx, hy + 0.98, wz))
	q_shape.collision_mask = 1
	q_shape.collide_with_areas = false
	q_shape.collide_with_bodies = true
	q_shape.exclude = hero_rids
	if not space.intersect_shape(q_shape, 4).is_empty():
		return false

	# Kiem tra chong ket trong mesh rong (hit_from_inside) ngay tai than nhan vat
	var q_inside := PhysicsRayQueryParameters3D.create(Vector3(wx, hy + 1.72, wz), Vector3(wx, hy + 0.22, wz))
	q_inside.collision_mask = 1
	q_inside.collide_with_areas = false
	q_inside.collide_with_bodies = true
	q_inside.hit_from_inside = true
	q_inside.exclude = hero_rids
	if not space.intersect_ray(q_inside).is_empty():
		return false

	if out_y.size() > 0:
		out_y[0] = hy + 0.05
	return true


func _try_dash_spot_with_lateral(start_pos: Vector3, dir: Vector3, perp: Vector3, dist_m: float, laterals: Array[float], out_pos: Array) -> bool:
	var y_holder := [0.05]
	for lat: float in laterals:
		var cx := start_pos.x + dir.x * dist_m + perp.x * lat
		var cz := start_pos.z + dir.z * dist_m + perp.z * lat
		if is_dash_landing_safe(cx, cz, y_holder):
			out_pos[0] = Vector3(cx, float(y_holder[0]), cz)
			return true
	return false


func resolve_phase_dash_destination(start_pos: Vector3, dir_xz: Vector3, dash_dist: float) -> Vector3:
	var flat := Vector3(dir_xz.x, 0.0, dir_xz.z)
	if flat.length_squared() < 0.0001 or dash_dist <= 0.05:
		return start_pos
	var dir := flat.normalized()
	var perp := Vector3(-dir.z, 0.0, dir.x)
	var found := [start_pos]

	# 1. Thu dap dung cu ly mong muon (cho phep luot xuyen qua moi tuong/da/cay nam giua duong di)
	var tight_lats: Array[float] = [0.0, 0.55, -0.55]
	if _try_dash_spot_with_lateral(start_pos, dir, perp, dash_dist, tight_lats, found):
		return found[0] as Vector3

	# 2. Neu diem dap roi dung vao giua tuong/da/cay -> day them toi da +3.6m de luot thoat han sang ben kia
	var hop_lats: Array[float] = [0.0, 0.65, -0.65, 1.25, -1.25]
	var d_fwd := dash_dist + DASH_STEP_M
	while d_fwd <= dash_dist + DASH_OVERFLOW_MAX + 0.01:
		if _try_dash_spot_with_lateral(start_pos, dir, perp, d_fwd, hop_lats, found):
			return found[0] as Vector3
		d_fwd += DASH_STEP_M

	# 3. Neu phia truoc la nui bien / vat can qua day khong the xuyen het -> lui ve diem an toan xa nhat tren tia luot
	var back_lats: Array[float] = [0.0, 0.65, -0.65]
	var d_back := dash_dist - DASH_STEP_M
	while d_back >= 0.45:
		if _try_dash_spot_with_lateral(start_pos, dir, perp, d_back, back_lats, found):
			return found[0] as Vector3
		d_back -= DASH_STEP_M

	return start_pos


func teleport_hero_to(target_xz: Vector2) -> void:
	if hero == null:
		return
	var clamped_x := clampf(target_xz.x, -345.0, 345.0)
	var clamped_z := clampf(target_xz.y, -345.0, 345.0)
	var safe_pos := _find_safe_teleport_pos(clamped_x, clamped_z)
	hero.global_position = safe_pos
	hero.velocity = Vector3.ZERO
	has_move_target = false
	dash_timer = 0.0
	if moba_cam != null:
		moba_cam.global_position = hero.global_position + Vector3(0.0, cam_height, cam_height * CAM_Z_RATIO)
		moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)


func _find_safe_teleport_pos(wx: float, wz: float) -> Vector3:
	var w3d := get_world_3d()
	if w3d == null:
		return Vector3(wx, 0.05, wz)
	var space := w3d.direct_space_state
	var probe_cap := CapsuleShape3D.new()
	probe_cap.radius = 0.55
	probe_cap.height = 1.60
	var hero_rids: Array[RID] = [hero.get_rid()]

	var radii: Array[float] = [0.0, 1.0, 1.75, 2.5, 5.0, 8.0, 12.0, 17.0, 23.0, 30.0, 38.0]
	for r: float in radii:
		var steps: int = 1 if r <= 0.01 else 16
		for k in range(steps):
			var ang := float(k) * (TAU / float(steps))
			var cx := clampf(wx + cos(ang) * r, -345.0, 345.0)
			var cz := clampf(wz + sin(ang) * r, -345.0, 345.0)
			var q_ray := PhysicsRayQueryParameters3D.create(Vector3(cx, 35.0, cz), Vector3(cx, -5.0, cz))
			q_ray.exclude = hero_rids
			var hit: Dictionary = space.intersect_ray(q_ray)
			if hit.is_empty():
				continue
			var hy: float = (hit["position"] as Vector3).y
			if hy < -0.15 or hy > 0.35:
				continue
			var q_shape := PhysicsShapeQueryParameters3D.new()
			q_shape.shape = probe_cap
			q_shape.transform = Transform3D(Basis.IDENTITY, Vector3(cx, hy + 1.05, cz))
			q_shape.exclude = hero_rids
			var overlaps: Array[Dictionary] = space.intersect_shape(q_shape, 4)
			if overlaps.is_empty():
				return Vector3(cx, hy + 0.05, cz)
	return Vector3(wx, 0.05, wz)


func _read_wasd_dir() -> Vector3:
	var d := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	return d.normalized() if d.length_squared() > 0.001 else Vector3.ZERO


func _physics_process(delta: float) -> void:
	if hero == null:
		return
	if hud_blocks_input:
		rmb_held = false
		has_move_target = false
		hero.velocity = Vector3.ZERO
		if hero_visual_root != null and hero_visual_root.has_method("set_locomotion_state"):
			hero_visual_root.call("set_locomotion_state", 0.0, false, false)
		_update_camera(delta)
		return
	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
	if rmb_held:
		_set_click_move_from_mouse()

	var wasd := _read_wasd_dir()
	if wasd.length_squared() > 0.01:
		has_move_target = false

	var horiz_vel := Vector3.ZERO
	var is_dashing_now := dash_timer > 0.0
	if is_dashing_now:
		dash_timer = maxf(0.0, dash_timer - delta)
		var raw_t := clampf(1.0 - (dash_timer / DASH_DURATION), 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - raw_t, 2.0)
		hero.global_position = dash_start_pos.lerp(dash_end_pos, ease_t)
		hero.velocity = Vector3.ZERO
		horiz_vel = dash_dir * DASH_SPEED
		if dash_timer <= 0.0:
			var final_y := [dash_end_pos.y]
			if is_dash_landing_safe(dash_end_pos.x, dash_end_pos.z, final_y):
				hero.global_position = Vector3(dash_end_pos.x, float(final_y[0]), dash_end_pos.z)
			else:
				hero.global_position = _find_safe_teleport_pos(dash_end_pos.x, dash_end_pos.z)
			_update_building_roof_cutaway()
	else:
		if wasd.length_squared() > 0.01:
			var spd := dynamic_sprint_speed if Input.is_key_pressed(KEY_SHIFT) else dynamic_walk_speed
			horiz_vel = wasd * spd
		elif has_move_target:
			var diff := Vector3(move_target.x - hero.global_position.x, 0.0, move_target.z - hero.global_position.z)
			var dist := diff.length()
			if dist <= 0.35:
				has_move_target = false
			else:
				var spd_m := dynamic_sprint_speed if Input.is_key_pressed(KEY_SHIFT) else dynamic_walk_speed
				horiz_vel = (diff / dist) * minf(spd_m, dist / maxf(delta, 0.016))

		var vy := hero.velocity.y
		if hero.is_on_floor():
			vy = -0.5
		else:
			vy = maxf(-28.0, vy - 32.0 * delta)

		hero.velocity = Vector3(horiz_vel.x, vy, horiz_vel.z)
		hero.move_and_slide()

	# Keep hero within walkable map interior bounds
	hero.global_position.x = clampf(hero.global_position.x, -352.0, 352.0)
	hero.global_position.z = clampf(hero.global_position.z, -352.0, 352.0)
	if hero.global_position.y < -2.0:
		hero.global_position.y = 0.05

	# Rotate hero smoothly toward movement velocity + drive MaleRoverMage animations (idle_breathe / idle_arcane / run / sprint)
	var flat_speed := Vector2(horiz_vel.x, horiz_vel.z).length()
	if hero_visual_root != null:
		if flat_speed > 0.25:
			var target_yaw := atan2(horiz_vel.x, horiz_vel.z)
			hero_visual_root.rotation.y = lerp_angle(hero_visual_root.rotation.y, target_yaw, clampf(delta * 14.0, 0.0, 1.0))

		if hero_visual_root.has_method("set_locomotion_state"):
			hero_visual_root.position.y = 0.0
			var sprinting := Input.is_key_pressed(KEY_SHIFT) or flat_speed > 10.5
			hero_visual_root.call("set_locomotion_state", flat_speed, sprinting, is_dashing_now)
		elif flat_speed > 0.25:
			walk_bob_phase += delta * (14.0 if flat_speed > 10.0 else 10.0)
			hero_visual_root.position.y = absf(sin(walk_bob_phase)) * 0.12
		else:
			hero_visual_root.position.y = lerpf(hero_visual_root.position.y, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	_update_camera(delta)
	_perf_tick_counter += 1
	if (_perf_tick_counter & 3) == 0:
		_update_stealth_state()
		_update_building_roof_cutaway()
	_update_click_marker(delta)
	if hud_visible and (_perf_tick_counter % 6) == 0:
		_update_hud()


func _update_camera(delta: float) -> void:
	if moba_cam == null or hero == null:
		return
	var desired := hero.global_position + Vector3(0.0, cam_height, cam_height * CAM_Z_RATIO)
	var t := 1.0 - exp(-9.5 * delta)
	moba_cam.global_position = moba_cam.global_position.lerp(desired, t)
	moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)


func _update_stealth_state() -> void:
	if external_stealth_driven:
		return
	var hxz := Vector2(hero.global_position.x, hero.global_position.z)
	var inside := false
	for sb in stealth_zones:
		var sp: Vector2 = sb["pos"]
		var sr: float = float(sb["radius"])
		if hxz.distance_squared_to(sp) <= sr * sr:
			inside = true
			break
	if not inside and _layout_mask_img != null and not _is_hero_inside_any_building():
		var u := clampf((hxz.x + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 0.9999)
		var v := clampf((hxz.y + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 0.9999)
		var lx := clampi(int(u * _layout_mask_img.get_width()), 0, _layout_mask_img.get_width() - 1)
		var ly := clampi(int(v * _layout_mask_img.get_height()), 0, _layout_mask_img.get_height() - 1)
		if _layout_mask_img.get_pixel(lx, ly).r >= 0.45:
			var on_road := false
			if _road_mask_img != null:
				var rx := clampi(int(u * _road_mask_img.get_width()), 0, _road_mask_img.get_width() - 1)
				var ry := clampi(int(v * _road_mask_img.get_height()), 0, _road_mask_img.get_height() - 1)
				on_road = _road_mask_img.get_pixel(rx, ry).r >= 0.35
			if not on_road:
				inside = true
	apply_stealth_visual_state(inside, inside, false, "")


func _is_hero_inside_any_building() -> bool:
	for entry in building_roof_entries:
		if bool(entry.get("hidden", false)):
			return true
	return false


func apply_stealth_visual_state(in_bush: bool, concealed: bool, revealed: bool, reason: String = "") -> void:
	if _stealth_visual_initialized \
		and in_bush == is_in_stealth_bush \
		and concealed == is_stealth_concealed \
		and revealed == is_stealth_revealed \
		and reason == stealth_reveal_reason:
		return

	_stealth_visual_initialized = true
	is_in_stealth_bush = in_bush
	is_stealth_concealed = concealed
	is_stealth_revealed = revealed
	stealth_reveal_reason = reason

	if hero_visual_root != null and hero_visual_root.has_method("set_stealth"):
		hero_visual_root.call("set_stealth", concealed)

	for mat in hero_body_mats:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if concealed else BaseMaterial3D.TRANSPARENCY_DISABLED
		var c := mat.albedo_color
		c.a = 0.42 if concealed else 1.0
		mat.albedo_color = c

	if hero_ring_mat != null:
		var rcol: Color
		if concealed:
			rcol = Color(0.22, 1.0, 0.48, 0.95)
		elif revealed:
			rcol = Color(1.0, 0.62, 0.16, 0.96)
		else:
			rcol = Color(0.10, 0.92, 1.0, 0.92)
		hero_ring_mat.albedo_color = rcol
		hero_ring_mat.emission = Color(rcol.r, rcol.g, rcol.b)

	if stealth_banner != null:
		stealth_banner.visible = concealed or revealed
		if stealth_banner_label != null:
			if revealed:
				stealth_banner_label.text = "👁 ĐỐI THỦ TRONG CÙNG BỤI — HIỆN NGUYÊN HÌNH" if reason == "same_bush" else "👁 BỊ LỘ TẦM NHÌN TRONG BỤI — HIỆN HÌNH"
				stealth_banner_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.36))
			else:
				stealth_banner_label.text = "🌿 ĐANG ẨN THÂN TRONG BỤI CỎ (STEALTH)"
				stealth_banner_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
		if _stealth_banner_style != null:
			if revealed:
				_stealth_banner_style.bg_color = Color(0.30, 0.14, 0.05, 0.88)
				_stealth_banner_style.border_color = Color(1.0, 0.62, 0.18, 0.95)
			else:
				_stealth_banner_style.bg_color = Color(0.06, 0.24, 0.12, 0.86)
				_stealth_banner_style.border_color = Color(0.32, 0.95, 0.48, 0.90)


func _update_building_roof_cutaway() -> void:
	var hx := hero.global_position.x
	var hz := hero.global_position.z
	for entry in building_roof_entries:
		var bp: Vector2 = entry["pos"]
		var hw: float = float(entry["hw"])
		var hd: float = float(entry["hd"])
		var is_round: bool = bool(entry.get("is_round", false))
		var interior_shapes: Array = entry.get("interior_shapes", [])
		var dx := hx - bp.x
		var dz := hz - bp.y
		var should_hide := false
		if not interior_shapes.is_empty():
			var max_r := hw + hd + 1.0
			if absf(dx) <= max_r and absf(dz) <= max_r:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				for sh in interior_shapes:
					var rel_inv: Transform3D = sh["rel_inv"]
					var pt_cs := rel_inv * Vector3(lx, float(sh["origin_y"]), lz)
					if str(sh["type"]) == "box":
						if absf(pt_cs.x) <= float(sh["hx"]) and absf(pt_cs.z) <= float(sh["hz"]):
							should_hide = true
							break
					elif str(sh["type"]) == "cylinder":
						var r_cyl := float(sh["r"])
						if pt_cs.x * pt_cs.x + pt_cs.z * pt_cs.z <= r_cyl * r_cyl:
							should_hide = true
							break
		elif is_round:
			var r := maxf(hw, hd)
			if absf(dx) <= r + 1.0 and absf(dz) <= r + 1.0:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				should_hide = (lx * lx + lz * lz <= r * r)
		else:
			var max_r := hw + hd + 1.0
			if absf(dx) <= max_r and absf(dz) <= max_r:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				should_hide = (absf(lx) <= hw and absf(lz) <= hd)
		if should_hide != bool(entry["hidden"]):
			entry["hidden"] = should_hide
			if entry.has("controller"):
				var ctrl: BuildingPrefabController = entry["controller"] as BuildingPrefabController
				if is_instance_valid(ctrl):
					ctrl.set_roof_hidden(should_hide)
			else:
				var roofs: Array[Node3D] = entry["roofs"]
				for rf in roofs:
					if is_instance_valid(rf):
						rf.visible = not should_hide


func _update_click_marker(delta: float) -> void:
	if click_marker == null or not click_marker.visible:
		return
	click_marker_timer -= delta
	if click_marker_timer <= 0.0 and not has_move_target:
		click_marker.visible = false
	else:
		var pulse := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.015)
		click_marker.scale = Vector3(pulse, 0.12, pulse)


func _update_hud() -> void:
	if hero == null:
		return
	var hx := hero.global_position.x
	var hy := hero.global_position.y
	var hz := hero.global_position.z
	var nearest_name := "Trung tâm"
	var nearest_style := ""
	var best_d2 := 1e12
	for p in pois_22:
		var dx := hx - float(p.get("x", 0.0))
		var dz := hz - float(p.get("z", 0.0))
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			nearest_name = str(p.get("name", ""))
			var st := str(p.get("area_style", ""))
			nearest_style = "Tàn tích/Rìa" if st == "ruin_rim" else "Đô thị"
	if status_label != null:
		var dash_txt := "Sẵn sàng" if dash_cd_timer <= 0.0 else ("Hồi %.1fs" % dash_cd_timer)
		var mode_txt := " | 🎞 THANG XÁM" if grayscale_enabled else ""
		status_label.text = "Khu vực: %s (%s) | Tọa độ: (%.1f, %.1f, %.1f) | Cam: %.0fm | Lướt: %s%s" % [
			nearest_name, nearest_style, hx, hy, hz, cam_height, dash_txt, mode_txt
		]
	if minimap_rect != null and minimap_hero_dot != null:
		var u := clampf((hx + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 1.0)
		var v := clampf((hz + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 1.0)
		var sz := minimap_rect.size
		minimap_hero_dot.position = Vector2(u * sz.x - 4.0, v * sz.y - 4.0)
