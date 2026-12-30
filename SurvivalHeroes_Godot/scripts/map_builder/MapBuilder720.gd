@tool
extends Node3D
class_name MapBuilder720

## Automated 720 x 720 m 3D Map, Floor Foundation & Drop-in GLB Builder for Godot 4.7.2 (GL Compatibility + Jolt Physics).
## Reads assets/maps/map720/{poi_manifest.json, obstacle_colliders.json, scatter_zones.json, heightmap.png, road_mask.png, region_mask.png}
## and auto-discovers optional .glb/.tscn models in assets/models/ and PBR textures in assets/textures/terrain720/.

const GRID_QUADS: int = 360
const GRID_VERTS: int = 361
const CHUNK_COUNT_AXIS: int = 3
const CHUNK_QUADS: int = 120
const CHUNK_VERTS: int = 121
const CELL_SIZE_M: float = 2.0
const WORLD_SIZE_M: float = 720.0
const HALF_WORLD_M: float = 360.0
const BUILDING_FLATTEN_MARGIN_M: float = 2.0
const PERIMETER_TEXEL_THRESHOLD: float = 159.5 / 255.0
const PLATEAU_MAX_HEIGHT_M: float = 1.20
const DIVIDER_WALL_MIN_H: float = 2.5
const DIVIDER_WALL_MAX_H: float = 3.5

const FOUNDATION_HEIGHT_M: float = 0.06
const FOUNDATION_OUTSET_M: float = 0.28
const FLOOR_THICKNESS_M: float = 0.02
const FLOOR_INSET_M: float = 0.06
const LOOT_MARKER_Y_M: float = 0.10

@export_dir var map_data_dir: String = "res://assets/maps/map720"
@export_dir var models_dir: String = "res://assets/models"
@export_dir var terrain_textures_dir: String = "res://assets/textures/terrain720"
@export var max_cliff_height: float = 16.0
@export var shadow_max_distance: float = 95.0
@export var auto_build_on_ready: bool = true
@export var keep_floor_under_prefabs: bool = true
@export var prefab_library: Dictionary = {}

@export var rebuild_map_in_editor: bool = false:
	set(value):
		if value:
			rebuild_map()
		rebuild_map_in_editor = false

var _cached_wall_materials: Dictionary = {}
var _cached_roof_materials: Dictionary = {}
var _cached_foundation_materials: Dictionary = {}
var _cached_floor_materials: Dictionary = {}
var _cached_divider_wall_material: StandardMaterial3D = null
var _stealth_bushes_cache: Array[Vector3] = []
var _open_gate_specs: Array[Dictionary] = []
var _open_gate_centers: Array[Vector2] = []
var _wall_endpoints_cache: Array[Dictionary] = []
var _doorway_exclusions: Array[Dictionary] = []
var _scaled_building_bounds: Dictionary = {}
var _manifest_buildings_cache: Array = []

func _ready() -> void:
	if auto_build_on_ready and get_child_count() == 0:
		rebuild_map()
	else:
		_apply_terrain_shader_textures()
		_apply_floor_shader_textures()
		_retag_all_prefab_roofs()

func rebuild_map() -> void:
	var owner_root: Node = owner if owner != null else self

	var existing_children := get_children()
	for child in existing_children:
		remove_child(child)
		child.free()

	_cached_wall_materials.clear()
	_cached_roof_materials.clear()
	_cached_foundation_materials.clear()
	_cached_floor_materials.clear()
	_cached_divider_wall_material = null
	_stealth_bushes_cache.clear()
	_open_gate_specs.clear()
	_open_gate_centers.clear()
	_doorway_exclusions.clear()
	_scaled_building_bounds.clear()
	_manifest_buildings_cache = []

	var manifest_path := map_data_dir.path_join("poi_manifest.json")
	var colliders_path := map_data_dir.path_join("obstacle_colliders.json")
	var scatter_path := map_data_dir.path_join("scatter_zones.json")
	var heightmap_path := map_data_dir.path_join("heightmap.png")

	var manifest_data = _load_json_dict(manifest_path)
	if manifest_data.is_empty():
		push_error("[MapBuilder720] Failed to load valid JSON dictionary from: " + manifest_path)
		return

	var colliders_list := _load_colliders_array(colliders_path)
	var scatter_data := _load_json_dict(scatter_path)
	var heightmap_img := _load_image_safe(heightmap_path)
	if heightmap_img == null or heightmap_img.is_empty():
		push_error("[MapBuilder720] Failed to load heightmap image from: " + heightmap_path)
		return

	var buildings: Array = manifest_data.get("buildings", [])
	var pois_22: Array = manifest_data.get("pois_22", [])
	_manifest_buildings_cache = buildings

	_build_environment(owner_root)
	var height_grid := _build_terrain(owner_root, heightmap_img, buildings)
	_build_pois(owner_root, manifest_data)
	_compute_open_gate_specs(colliders_list, buildings, height_grid)
	_build_obstacle_colliders(owner_root, colliders_list, height_grid)
	_build_divider_walls(owner_root, colliders_list, height_grid)
	_build_static_scatter(owner_root, scatter_data, colliders_list, height_grid)
	_build_map_props_720(owner_root, manifest_data, colliders_list, scatter_data, height_grid)
	_build_poi_labels(owner_root, pois_22)
	_apply_terrain_shader_textures()
	_apply_floor_shader_textures()

	print("[MapBuilder720] Built 720x720m map: %d chunks, %d obstacle colliders, %d buildings (+Foundation/Floor/LootMarkers), %d POI labels." % [
		CHUNK_COUNT_AXIS * CHUNK_COUNT_AXIS,
		colliders_list.size(),
		buildings.size(),
		pois_22.size()
	])

func prepare_for_scene_save() -> void:
	var smat := _find_terrain_shader_material()
	if smat != null:
		for param_name in [
			"heightmap", "road_mask", "region_mask", "ground_layout_mask",
			"ground_albedo_tex", "ground_normal_tex", "ground_roughness_tex",
			"grass_albedo_tex", "grass_normal_tex", "grass_roughness_tex",
			"road_albedo_tex", "road_normal_tex", "road_roughness_tex",
			"cliff_albedo_tex", "cliff_normal_tex", "cliff_roughness_tex",
		]:
			var val = smat.get_shader_parameter(param_name)
			if val is Texture2D:
				var tex := val as Texture2D
				if tex.resource_path.is_empty():
					smat.set_shader_parameter(param_name, null)

	for floor_smat in _collect_floor_shader_materials():
		for param_name in ["floor_albedo_tex", "floor_normal_tex", "floor_roughness_tex"]:
			var val = floor_smat.get_shader_parameter(param_name)
			if val is Texture2D:
				var tex := val as Texture2D
				if tex.resource_path.is_empty():
					floor_smat.set_shader_parameter(param_name, null)

func restore_shader_textures() -> void:
	_apply_terrain_shader_textures()
	_apply_floor_shader_textures()

func _attach_node(parent: Node, child: Node, owner_root: Node) -> void:
	parent.add_child(child)
	child.owner = owner_root

func _build_environment(owner_root: Node) -> void:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	_attach_node(self, env_root, owner_root)

	var sun := DirectionalLight3D.new()
	sun.name = "DirectionalLight3D"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	# Tuned for GL Compatibility MOBA viewport (~44x30m) to eliminate blocky shadow aliasing
	sun.directional_shadow_max_distance = shadow_max_distance
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 1.2
	_attach_node(env_root, sun, owner_root)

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
	_attach_node(env_root, world_env, owner_root)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	var cam_pos := Vector3(0.0, 360.0, 280.0)
	cam.transform = Transform3D(Basis.looking_at(-cam_pos.normalized(), Vector3.UP), cam_pos)
	cam.fov = 50.0
	cam.near = 1.0
	cam.far = 2000.0
	_attach_node(env_root, cam, owner_root)

func _build_terrain(owner_root: Node, heightmap_img: Image, buildings: Array = []) -> PackedFloat32Array:
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "Terrain720"
	_attach_node(self, terrain_body, owner_root)

	var chunks_root := Node3D.new()
	chunks_root.name = "TerrainChunks"
	_attach_node(terrain_body, chunks_root, owner_root)

	var height_grid := _sample_height_grid(heightmap_img, buildings)
	var smat := _create_terrain_shader_material()

	for cz in range(CHUNK_COUNT_AXIS):
		for cx in range(CHUNK_COUNT_AXIS):
			var chunk_mesh := _build_terrain_chunk_mesh(cx, cz, height_grid)
			var chunk_inst := MeshInstance3D.new()
			chunk_inst.name = "TerrainChunk_%d_%d" % [cx, cz]
			chunk_inst.mesh = chunk_mesh
			var chunk_center_x := -HALF_WORLD_M + (float(cx * CHUNK_QUADS) + float(CHUNK_QUADS) * 0.5) * CELL_SIZE_M
			var chunk_center_z := -HALF_WORLD_M + (float(cz * CHUNK_QUADS) + float(CHUNK_QUADS) * 0.5) * CELL_SIZE_M
			chunk_inst.position = Vector3(chunk_center_x, 0.0, chunk_center_z)
			if smat != null:
				chunk_inst.material_override = smat
			_attach_node(chunks_root, chunk_inst, owner_root)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "TerrainCollider"
	var hm_shape := HeightMapShape3D.new()
	hm_shape.map_width = GRID_VERTS
	hm_shape.map_depth = GRID_VERTS
	hm_shape.map_data = height_grid
	col_shape.shape = hm_shape
	col_shape.scale = Vector3(CELL_SIZE_M, 1.0, CELL_SIZE_M)
	col_shape.position = Vector3.ZERO
	_attach_node(terrain_body, col_shape, owner_root)
	return height_grid

func _world_to_obb_local(wx: float, wz: float, bx: float, bz: float, rot_y: float) -> Vector2:
	var dx := wx - bx
	var dz := wz - bz
	var c := cos(rot_y)
	var s := sin(rot_y)
	var lx := dx * c - dz * s
	var lz := dx * s + dz * c
	return Vector2(lx, lz)

func _point_in_building_obb(wx: float, wz: float, bx: float, bz: float, half_w: float, half_d: float, rot_y: float, margin_m: float) -> bool:
	var local_pt := _world_to_obb_local(wx, wz, bx, bz, rot_y)
	return absf(local_pt.x) <= half_w + margin_m and absf(local_pt.y) <= half_d + margin_m

func _quad_overlaps_obb_2d(qx0: float, qz0: float, qx1: float, qz1: float, bx: float, bz: float, half_w: float, half_d: float, rot_y: float) -> bool:
	var qcx := (qx0 + qx1) * 0.5
	var qcz := (qz0 + qz1) * 0.5
	var qhx := (qx1 - qx0) * 0.5
	var qhz := (qz1 - qz0) * 0.5
	var dx := qcx - bx
	var dz := qcz - bz
	var c := cos(rot_y)
	var s := sin(rot_y)
	var u_b := Vector2(c, -s)
	var v_b := Vector2(s, c)

	if absf(dx) > qhx + half_w * absf(u_b.x) + half_d * absf(v_b.x):
		return false
	if absf(dz) > qhz + half_w * absf(u_b.y) + half_d * absf(v_b.y):
		return false

	var d_vec := Vector2(dx, dz)
	if absf(d_vec.dot(u_b)) > half_w + qhx * absf(u_b.x) + qhz * absf(u_b.y):
		return false
	if absf(d_vec.dot(v_b)) > half_d + qhx * absf(v_b.x) + qhz * absf(v_b.y):
		return false
	return true

func _sample_height_grid(img: Image, buildings: Array = []) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(GRID_VERTS * GRID_VERTS)

	var w: int = img.get_width()
	var h: int = img.get_height()
	var max_x: float = float(maxi(1, w - 1))
	var max_y: float = float(maxi(1, h - 1))

	for gz in range(GRID_VERTS):
		var v: float = float(gz) / float(GRID_QUADS)
		var fy: float = clampf(v * max_y, 0.0, max_y)
		var y0: int = int(floor(fy))
		var y1: int = mini(y0 + 1, h - 1)
		var ty: float = fy - float(y0)

		for gx in range(GRID_VERTS):
			var u: float = float(gx) / float(GRID_QUADS)
			var fx: float = clampf(u * max_x, 0.0, max_x)
			var x0: int = int(floor(fx))
			var x1: int = mini(x0 + 1, w - 1)
			var tx: float = fx - float(x0)

			var h00: float = img.get_pixel(x0, y0).r
			var h10: float = img.get_pixel(x1, y0).r
			var h01: float = img.get_pixel(x0, y1).r
			var h11: float = img.get_pixel(x1, y1).r

			var hx0: float = lerpf(h00, h10, tx)
			var hx1: float = lerpf(h01, h11, tx)
			var h_norm: float = lerpf(hx0, hx1, ty)

			var has_perimeter_texel: bool = (
				h00 >= PERIMETER_TEXEL_THRESHOLD
				or h10 >= PERIMETER_TEXEL_THRESHOLD
				or h01 >= PERIMETER_TEXEL_THRESHOLD
				or h11 >= PERIMETER_TEXEL_THRESHOLD
			)
			var raw_h := h_norm * max_cliff_height
			if not has_perimeter_texel:
				raw_h = minf(raw_h, PLATEAU_MAX_HEIGHT_M)

			grid[gz * GRID_VERTS + gx] = raw_h

	# R1: Vertex-level OBB + 2.0m flattening and exact 4-axis SAT quad flattening
	var search_pad := BUILDING_FLATTEN_MARGIN_M + CELL_SIZE_M + 0.25
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var bw: float = maxf(1.0, float(b.get("width_m", 4.0)))
		var bd: float = maxf(1.0, float(b.get("depth_m", 4.0)))
		var half_w := bw * 0.5
		var half_d := bd * 0.5
		var rot_y: float = float(b.get("rot_y", 0.0))

		var ac := absf(cos(rot_y))
		var abs_s := absf(sin(rot_y))
		var ext_x := half_w * ac + half_d * abs_s
		var ext_z := half_w * abs_s + half_d * ac

		var gx_min := clampi(int(floor((bx - ext_x - search_pad + HALF_WORLD_M) / CELL_SIZE_M)), 0, GRID_QUADS)
		var gx_max := clampi(int(ceil((bx + ext_x + search_pad + HALF_WORLD_M) / CELL_SIZE_M)), 0, GRID_QUADS)
		var gz_min := clampi(int(floor((bz - ext_z - search_pad + HALF_WORLD_M) / CELL_SIZE_M)), 0, GRID_QUADS)
		var gz_max := clampi(int(ceil((bz + ext_z + search_pad + HALF_WORLD_M) / CELL_SIZE_M)), 0, GRID_QUADS)

		for gz in range(gz_min, gz_max + 1):
			var wz := -HALF_WORLD_M + float(gz) * CELL_SIZE_M
			for gx in range(gx_min, gx_max + 1):
				var wx := -HALF_WORLD_M + float(gx) * CELL_SIZE_M
				if _point_in_building_obb(wx, wz, bx, bz, half_w, half_d, rot_y, BUILDING_FLATTEN_MARGIN_M):
					grid[gz * GRID_VERTS + gx] = 0.0

		var qx_max := mini(gx_max, GRID_QUADS - 1)
		var qz_max := mini(gz_max, GRID_QUADS - 1)
		for gz in range(gz_min, qz_max + 1):
			var qz0 := -HALF_WORLD_M + float(gz) * CELL_SIZE_M
			for gx in range(gx_min, qx_max + 1):
				var qx0 := -HALF_WORLD_M + float(gx) * CELL_SIZE_M
				if _quad_overlaps_obb_2d(qx0, qz0, qx0 + CELL_SIZE_M, qz0 + CELL_SIZE_M, bx, bz, half_w, half_d, rot_y):
					grid[gz * GRID_VERTS + gx] = 0.0
					grid[gz * GRID_VERTS + (gx + 1)] = 0.0
					grid[(gz + 1) * GRID_VERTS + gx] = 0.0
					grid[(gz + 1) * GRID_VERTS + (gx + 1)] = 0.0

	return grid

func _sample_height_at_world(wx: float, wz: float, height_grid: PackedFloat32Array) -> float:
	if height_grid.size() != GRID_VERTS * GRID_VERTS:
		return 0.0
	var cx := clampf(wx, -HALF_WORLD_M, HALF_WORLD_M)
	var cz := clampf(wz, -HALF_WORLD_M, HALF_WORLD_M)
	var fx := (cx + HALF_WORLD_M) / CELL_SIZE_M
	var fz := (cz + HALF_WORLD_M) / CELL_SIZE_M
	var gx0 := clampi(int(floor(fx)), 0, GRID_QUADS - 1)
	var gz0 := clampi(int(floor(fz)), 0, GRID_QUADS - 1)
	var gx1 := gx0 + 1
	var gz1 := gz0 + 1
	var tx := clampf(fx - float(gx0), 0.0, 1.0)
	var tz := clampf(fz - float(gz0), 0.0, 1.0)
	var h00 := height_grid[gz0 * GRID_VERTS + gx0]
	var h10 := height_grid[gz0 * GRID_VERTS + gx1]
	var h01 := height_grid[gz1 * GRID_VERTS + gx0]
	var h11 := height_grid[gz1 * GRID_VERTS + gx1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func _build_terrain_chunk_mesh(cx: int, cz: int, height_grid: PackedFloat32Array) -> ArrayMesh:
	var vert_count := CHUNK_VERTS * CHUNK_VERTS
	var positions := PackedVector3Array()
	positions.resize(vert_count)
	var normals := PackedVector3Array()
	normals.resize(vert_count)
	var uvs := PackedVector2Array()
	uvs.resize(vert_count)

	var indices := PackedInt32Array()
	indices.resize(CHUNK_QUADS * CHUNK_QUADS * 6)

	var gx_offset := cx * CHUNK_QUADS
	var gz_offset := cz * CHUNK_QUADS
	var half_chunk_m := float(CHUNK_QUADS) * 0.5 * CELL_SIZE_M

	for lz in range(CHUNK_VERTS):
		var gz := gz_offset + lz
		var z_local := float(lz) * CELL_SIZE_M - half_chunk_m
		var v_coord := float(gz) / float(GRID_QUADS)

		var gz_prev := maxi(0, gz - 1)
		var gz_next := mini(GRID_QUADS, gz + 1)
		var dz_span := float(gz_next - gz_prev) * CELL_SIZE_M

		for lx in range(CHUNK_VERTS):
			var gx := gx_offset + lx
			var idx := lz * CHUNK_VERTS + lx

			var x_local := float(lx) * CELL_SIZE_M - half_chunk_m
			var y_world := height_grid[gz * GRID_VERTS + gx]
			positions[idx] = Vector3(x_local, y_world, z_local)
			uvs[idx] = Vector2(float(gx) / float(GRID_QUADS), v_coord)

			var gx_prev := maxi(0, gx - 1)
			var gx_next := mini(GRID_QUADS, gx + 1)
			var dx_span := float(gx_next - gx_prev) * CELL_SIZE_M

			var h_l := height_grid[gz * GRID_VERTS + gx_prev]
			var h_r := height_grid[gz * GRID_VERTS + gx_next]
			var h_u := height_grid[gz_prev * GRID_VERTS + gx]
			var h_d := height_grid[gz_next * GRID_VERTS + gx]

			var dh_dx := (h_r - h_l) / maxf(dx_span, 0.001)
			var dh_dz := (h_d - h_u) / maxf(dz_span, 0.001)
			normals[idx] = Vector3(-dh_dx, 1.0, -dh_dz).normalized()

	var write_idx := 0
	for lz in range(CHUNK_QUADS):
		for lx in range(CHUNK_QUADS):
			var i00 := lz * CHUNK_VERTS + lx
			var i10 := i00 + 1
			var i01 := (lz + 1) * CHUNK_VERTS + lx
			var i11 := i01 + 1

			# Clockwise winding viewed from +Y matching Godot PlaneMesh
			indices[write_idx] = i00
			indices[write_idx + 1] = i10
			indices[write_idx + 2] = i01
			indices[write_idx + 3] = i10
			indices[write_idx + 4] = i11
			indices[write_idx + 5] = i01
			write_idx += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _create_terrain_shader_material() -> ShaderMaterial:
	var shader := load("res://shaders/terrain/terrain_720.gdshader") as Shader
	if shader == null:
		push_error("[MapBuilder720] Missing shader: res://shaders/terrain/terrain_720.gdshader")
		return null
	var smat := ShaderMaterial.new()
	smat.shader = shader
	smat.set_shader_parameter("max_cliff_height", max_cliff_height)
	smat.set_shader_parameter("world_size_meters", WORLD_SIZE_M)
	return smat

func _find_terrain_shader_material() -> ShaderMaterial:
	var chunks_root := get_node_or_null("Terrain720/TerrainChunks")
	if chunks_root == null:
		return null
	for child in chunks_root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.material_override is ShaderMaterial:
				return mi.material_override as ShaderMaterial
	return null

func _apply_terrain_shader_textures() -> void:
	var smat := _find_terrain_shader_material()
	if smat == null:
		return
	var tex_height := _load_texture_safe(map_data_dir.path_join("heightmap.png"))
	var tex_road := _load_texture_safe(map_data_dir.path_join("road_mask.png"))
	var tex_region := _load_texture_safe(map_data_dir.path_join("region_mask.png"))
	var tex_layout := _load_optional_texture(map_data_dir.path_join("ground_layout_mask.png"))

	smat.set_shader_parameter("max_cliff_height", max_cliff_height)
	smat.set_shader_parameter("world_size_meters", WORLD_SIZE_M)
	if tex_height != null:
		smat.set_shader_parameter("heightmap", tex_height)
	if tex_road != null:
		smat.set_shader_parameter("road_mask", tex_road)
	if tex_region != null:
		smat.set_shader_parameter("region_mask", tex_region)
	if tex_layout != null:
		smat.set_shader_parameter("ground_layout_mask", tex_layout)
		smat.set_shader_parameter("use_layout_mask", true)
		smat.set_shader_parameter("use_style_mask_b", true)
	else:
		smat.set_shader_parameter("use_layout_mask", false)
		smat.set_shader_parameter("use_style_mask_b", false)

	# Auto-bind optional seamless PBR textures if dropped into res://assets/textures/terrain720/
	_bind_optional_pbr_triplet(smat, "ground", "use_ground_pbr")
	_bind_optional_pbr_triplet(smat, "grass", "use_grass_pbr")
	_bind_optional_pbr_triplet(smat, "road", "use_road_pbr")
	_bind_optional_pbr_triplet(smat, "cliff", "use_cliff_pbr")

func _bind_optional_pbr_triplet(smat: ShaderMaterial, prefix: String, toggle_param: String) -> void:
	var alb := _load_optional_texture(terrain_textures_dir.path_join(prefix + "_albedo.png"))
	if alb == null:
		smat.set_shader_parameter(toggle_param, false)
		return
	smat.set_shader_parameter(prefix + "_albedo_tex", alb)
	var nrm := _load_optional_texture(terrain_textures_dir.path_join(prefix + "_normal.png"))
	if nrm != null:
		smat.set_shader_parameter(prefix + "_normal_tex", nrm)
	var rgh := _load_optional_texture(terrain_textures_dir.path_join(prefix + "_roughness.png"))
	if rgh != null:
		smat.set_shader_parameter(prefix + "_roughness_tex", rgh)
	smat.set_shader_parameter(toggle_param, true)

func _collect_floor_shader_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var seen: Dictionary = {}
	var pois_root := get_node_or_null("POIs")
	if pois_root == null:
		return out
	for region_node in pois_root.get_children():
		for b_node in region_node.get_children():
			var fl := b_node.get_node_or_null("Floor") as MeshInstance3D
			if fl != null and fl.material_override is ShaderMaterial:
				var sm := fl.material_override as ShaderMaterial
				var id_key := sm.get_instance_id()
				if not seen.has(id_key):
					seen[id_key] = true
					out.append(sm)
	return out

func _apply_floor_shader_textures() -> void:
	var alb := _load_optional_texture(terrain_textures_dir.path_join("floor_albedo.png"))
	var nrm := _load_optional_texture(terrain_textures_dir.path_join("floor_normal.png"))
	var rgh := _load_optional_texture(terrain_textures_dir.path_join("floor_roughness.png"))
	for smat in _collect_floor_shader_materials():
		if alb == null:
			smat.set_shader_parameter("use_floor_pbr", false)
		else:
			smat.set_shader_parameter("floor_albedo_tex", alb)
			if nrm != null:
				smat.set_shader_parameter("floor_normal_tex", nrm)
			if rgh != null:
				smat.set_shader_parameter("floor_roughness_tex", rgh)
			smat.set_shader_parameter("use_floor_pbr", true)

func _build_obstacle_colliders(owner_root: Node, colliders_list: Array, height_grid: PackedFloat32Array) -> void:
	var obs_body := StaticBody3D.new()
	obs_body.name = "ObstacleColliders"
	_attach_node(self, obs_body, owner_root)

	for i in range(colliders_list.size()):
		var entry = colliders_list[i]
		if not (entry is Dictionary):
			continue
		var c: Dictionary = entry
		var cx: float = float(c.get("x", 0.0))
		var cz: float = float(c.get("z", 0.0))
		var cw: float = maxf(0.1, float(c.get("w", 2.0)))
		var cd: float = maxf(0.1, float(c.get("d", 2.0)))
		var raw_kind: String = str(c.get("kind", "obstacle"))
		var rot_y: float = float(c.get("rot_y", 0.0))
		var ch: float
		var y_base: float
		if raw_kind == "divider_wall":
			ch = clampf(float(c.get("h", 3.0)), DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
			y_base = _sample_height_at_world(cx, cz, height_grid)
		elif raw_kind == "courtyard_wall" or raw_kind == "neg_z_occluder":
			ch = maxf(0.5, float(c.get("h", 1.25)))
			y_base = _sample_height_at_world(cx, cz, height_grid)
		else:
			ch = maxf(1.0, float(c.get("h", max_cliff_height)))
			y_base = 0.0
		var kind := _sanitize_node_name(raw_kind)

		var col := CollisionShape3D.new()
		col.name = "Obstacle_%s_%d" % [kind, i]
		var box := BoxShape3D.new()
		box.size = Vector3(cw, ch, cd)
		col.shape = box
		col.position = Vector3(cx, y_base + ch * 0.5, cz)
		col.rotation = Vector3(0.0, rot_y, 0.0)
		_attach_node(obs_body, col, owner_root)

func _build_divider_walls(owner_root: Node, colliders_list: Array, height_grid: PackedFloat32Array) -> void:
	var divider_root := Node3D.new()
	divider_root.name = "DividerWalls"
	_attach_node(self, divider_root, owner_root)

	var wall_mat := _get_divider_wall_material()
	var has_modular_walls := ResourceLoader.exists(models_dir.path_join("walls/13_wall_divider_4m_a.glb"))
	var wall_idx := 0
	for i in range(colliders_list.size()):
		var entry = colliders_list[i]
		if not (entry is Dictionary):
			continue
		var c: Dictionary = entry
		if str(c.get("kind", "")) != "divider_wall":
			continue

		var cx: float = float(c.get("x", 0.0))
		var cz: float = float(c.get("z", 0.0))
		var cw: float = maxf(0.1, float(c.get("w", 2.0)))
		var cd: float = maxf(0.1, float(c.get("d", 2.0)))
		var ch: float = clampf(float(c.get("h", 3.0)), DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
		var rot_y: float = float(c.get("rot_y", 0.0))
		var y_base: float = _sample_height_at_world(cx, cz, height_grid)

		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(cw, ch, cd)

		var mi := MeshInstance3D.new()
		mi.name = "DividerWall_%d" % wall_idx
		mi.mesh = bmesh
		mi.material_override = wall_mat
		mi.position = Vector3(cx, y_base + ch * 0.5, cz)
		mi.rotation = Vector3(0.0, rot_y, 0.0)
		mi.visible = not has_modular_walls
		_attach_node(divider_root, mi, owner_root)
		wall_idx += 1

func _build_static_scatter(owner_root: Node, scatter_data: Dictionary, colliders_list: Array, height_grid: PackedFloat32Array) -> void:
	var scatter_root := Node3D.new()
	scatter_root.name = "StaticScatter"
	_attach_node(self, scatter_root, owner_root)

	var large_clusters: Array = scatter_data.get("large_clusters", [])
	var isolated_dots: Array = scatter_data.get("isolated_dots", [])
	var neg_z_clusters: Array = scatter_data.get("neg_z_clusters", [])
	var stealth_bushes: Array = scatter_data.get("stealth_bushes", [])

	var all_rocks: Array = []
	var all_trees: Array = []
	var road_img_scatter := _load_image_safe(map_data_dir.path_join("road_mask.png"))
	var dot_rock_idx_map: Dictionary = {}

	for cl_entry in large_clusters:
		if not (cl_entry is Dictionary):
			continue
		var cl: Dictionary = cl_entry
		for r_entry in cl.get("rocks", []):
			if r_entry is Dictionary:
				var r_copy: Dictionary = (r_entry as Dictionary).duplicate()
				var rx0: float = float(r_copy.get("x", 0.0))
				var rz0: float = float(r_copy.get("z", 0.0))
				var r_rad: float = maxf(float(r_copy.get("scale_x", 1.0)), float(r_copy.get("scale_z", 1.0))) * 0.85
				if _scatter_point_blocked(rx0, rz0, r_rad):
					var nudged_r := _nudge_scatter_point_clear(rx0, rz0, r_rad, _manifest_buildings_cache, road_img_scatter, height_grid)
					r_copy["x"] = nudged_r.x
					r_copy["z"] = nudged_r.y
				all_rocks.append(r_copy)
		for t_entry in cl.get("trees", []):
			if t_entry is Dictionary:
				all_trees.append(t_entry)

	for ncl_entry in neg_z_clusters:
		if not (ncl_entry is Dictionary):
			continue
		var ncl: Dictionary = ncl_entry
		for r_entry in ncl.get("rocks", []):
			if r_entry is Dictionary:
				var r_copy_n: Dictionary = (r_entry as Dictionary).duplicate()
				var rxn: float = float(r_copy_n.get("x", 0.0))
				var rzn: float = float(r_copy_n.get("z", 0.0))
				var r_rad_n: float = maxf(float(r_copy_n.get("scale_x", 1.0)), float(r_copy_n.get("scale_z", 1.0))) * 0.85
				if _scatter_point_blocked(rxn, rzn, r_rad_n):
					var nudged_rn := _nudge_scatter_point_clear(rxn, rzn, r_rad_n, _manifest_buildings_cache, road_img_scatter, height_grid)
					r_copy_n["x"] = nudged_rn.x
					r_copy_n["z"] = nudged_rn.y
				all_rocks.append(r_copy_n)
		for t_entry in ncl.get("trees", []):
			if t_entry is Dictionary:
				all_trees.append(t_entry)

	for di in range(isolated_dots.size()):
		var dot_entry = isolated_dots[di]
		if not (dot_entry is Dictionary):
			continue
		var dot: Dictionary = dot_entry
		var dkind: String = str(dot.get("kind", ""))
		var dx: float = float(dot.get("x", 0.0))
		var dz: float = float(dot.get("z", 0.0))
		var col_info_d: Dictionary = dot.get("collider", {})
		var dot_rad: float = float(col_info_d.get("radius", maxf(float(col_info_d.get("w", 1.2)), float(col_info_d.get("d", 1.2))) * 0.5))
		if _scatter_point_blocked(dx, dz, dot_rad):
			var nudged_d := _nudge_scatter_point_clear(dx, dz, dot_rad, _manifest_buildings_cache, road_img_scatter, height_grid)
			dx = nudged_d.x
			dz = nudged_d.y
		dot_rock_idx_map[di] = Vector2(dx, dz)
		var drot: float = float(dot.get("rot_y", 0.0))
		var drid: int = int(dot.get("region_id", 0))
		var dtier: String = str(dot.get("tier", "medium"))
		if dkind == "rock" and dot.get("rock") is Dictionary:
			var rinfo: Dictionary = dot["rock"]
			all_rocks.append({
				"x": dx,
				"z": dz,
				"rot_y": drot,
				"region_id": drid,
				"tier": dtier,
				"scale_x": float(rinfo.get("scale_x", 1.2)),
				"scale_y": float(rinfo.get("scale_y", 1.0)),
				"scale_z": float(rinfo.get("scale_z", 1.2)),
			})
		elif dkind == "tree" and dot.get("tree") is Dictionary:
			var tinfo: Dictionary = dot["tree"]
			all_trees.append({
				"x": dx,
				"z": dz,
				"rot_y": drot,
				"region_id": drid,
				"tier": dtier,
				"trunk_radius": float(tinfo.get("trunk_radius", 0.42)),
				"trunk_height": float(tinfo.get("trunk_height", 3.2)),
				"canopy_radius": float(tinfo.get("canopy_radius", 2.0)),
			})

	# Auto-discover optional .glb scatter meshes if placed in res://assets/models/scatter/
	var custom_rock_mesh := _extract_mesh_from_dropin(models_dir.path_join("scatter/rock.glb"))
	var custom_trunk_mesh := _extract_mesh_from_dropin(models_dir.path_join("scatter/tree_trunk.glb"))
	var custom_canopy_mesh := _extract_mesh_from_dropin(models_dir.path_join("scatter/tree_canopy.glb"))
	var combined_tree_mesh: Mesh = null
	var combined_tree_mat: Material = null
	var combined_tree_mesh_h: float = 1.0
	var combined_tree_y_offset: float = 0.0
	if custom_canopy_mesh == null:
		for tree_rel in ["scatter/tree.glb", "scatter/tree_ruin.glb", "scatter/tree_urban.glb", "scatter/tree.tscn"]:
			var tree_ext := _extract_mesh_and_mat_from_dropin(models_dir.path_join(tree_rel))
			var cand_mesh = tree_ext.get("mesh", null)
			if cand_mesh is Mesh:
				combined_tree_mesh = cand_mesh as Mesh
				if tree_ext.get("mat") is Material:
					combined_tree_mat = tree_ext["mat"] as Material
				var tree_aabb := combined_tree_mesh.get_aabb()
				combined_tree_mesh_h = maxf(tree_aabb.size.y, 0.25)
				combined_tree_y_offset = -tree_aabb.position.y
				break

	# 1. RocksMultiMesh (honors Big-Medium-Small tier scales)
	var rocks_mmi := MultiMeshInstance3D.new()
	rocks_mmi.name = "RocksMultiMesh"
	var rocks_mm := MultiMesh.new()
	rocks_mm.mesh = custom_rock_mesh if custom_rock_mesh != null else _create_rock_array_mesh()
	rocks_mm.transform_format = MultiMesh.TRANSFORM_3D
	rocks_mm.use_colors = true
	rocks_mm.instance_count = all_rocks.size()
	var rocks_buf := PackedFloat32Array()
	rocks_buf.resize(all_rocks.size() * 16)
	for i in range(all_rocks.size()):
		var r: Dictionary = all_rocks[i]
		var rx: float = float(r.get("x", 0.0))
		var rz: float = float(r.get("z", 0.0))
		var rtier: String = str(r.get("tier", "medium"))
		var xz_mult := 1.48
		var y_mult := 1.40
		if rtier == "big":
			xz_mult = 1.56
			y_mult = 1.50
		elif rtier == "small":
			xz_mult = 1.25
			y_mult = 1.15
		var sx: float = maxf(0.35, float(r.get("scale_x", 1.2)) * xz_mult)
		var sy: float = maxf(0.32, float(r.get("scale_y", 1.0)) * y_mult)
		var sz: float = maxf(0.35, float(r.get("scale_z", 1.2)) * xz_mult)
		var rot_y: float = float(r.get("rot_y", 0.0))
		var rid: int = int(r.get("region_id", 0))
		var y_base := _sample_height_at_world(rx, rz, height_grid)
		var xform := Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(Vector3(sx, sy, sz)), Vector3(rx, y_base, rz))
		var col := _get_region_rock_color(rid, i)
		rocks_mm.set_instance_transform(i, xform)
		rocks_mm.set_instance_color(i, col)
		_write_multimesh_instance_16(rocks_buf, i, xform, col)
	if all_rocks.size() > 0:
		rocks_mm.buffer = rocks_buf
	rocks_mmi.multimesh = rocks_mm
	if custom_rock_mesh == null:
		var rock_mat := StandardMaterial3D.new()
		rock_mat.vertex_color_use_as_albedo = true
		rock_mat.roughness = 0.88
		rock_mat.metallic = 0.02
		rocks_mmi.material_override = rock_mat
	_attach_node(scatter_root, rocks_mmi, owner_root)

	# 1B. RockColliders (StaticBody3D matching every individual rock instance tightly)
	var rock_cols_body := StaticBody3D.new()
	rock_cols_body.name = "RockColliders"
	_attach_node(scatter_root, rock_cols_body, owner_root)
	if rocks_mm.mesh != null and rocks_mm.instance_count > 0:
		var rock_aabb := rocks_mm.mesh.get_aabb()
		var rock_center := rock_aabb.get_center()
		for ri in range(rocks_mm.instance_count):
			var rxf := rocks_mm.get_instance_transform(ri)
			var rsx := rxf.basis.x.length()
			var rsy := rxf.basis.y.length()
			var rsz := rxf.basis.z.length()
			if rsx < 0.05 or rsy < 0.05 or rsz < 0.05:
				continue
			var rcol := CollisionShape3D.new()
			rcol.name = "RockCol_%d" % ri
			var rbox := BoxShape3D.new()
			var rw := maxf(0.45, rock_aabb.size.x * rsx * 0.86)
			var rd := maxf(0.45, rock_aabb.size.z * rsz * 0.86)
			var rh := maxf(1.85, rock_aabb.size.y * rsy)
			rbox.size = Vector3(rw, rh, rd)
			rcol.shape = rbox
			var rc_xz := rxf * Vector3(rock_center.x, 0.0, rock_center.z)
			rcol.transform = Transform3D(rxf.basis.orthonormalized(), Vector3(rc_xz.x, rxf.origin.y + rh * 0.5, rc_xz.z))
			_attach_node(rock_cols_body, rcol, owner_root)

	# 2. TreeTrunksMultiMesh & TreeCanopiesMultiMesh (supports combined Scatter/tree*.glb fallback)
	var trunks_mmi := MultiMeshInstance3D.new()
	trunks_mmi.name = "TreeTrunksMultiMesh"
	var trunks_mm := MultiMesh.new()
	var using_combined_tree := (combined_tree_mesh != null)
	if using_combined_tree:
		trunks_mm.mesh = combined_tree_mesh
	elif custom_trunk_mesh != null:
		trunks_mm.mesh = custom_trunk_mesh
	else:
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.7
		trunk_mesh.bottom_radius = 1.0
		trunk_mesh.height = 1.0
		trunk_mesh.radial_segments = 8
		trunks_mm.mesh = trunk_mesh
	trunks_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunks_mm.use_colors = true
	trunks_mm.instance_count = all_trees.size()
	var trunks_buf := PackedFloat32Array()
	trunks_buf.resize(all_trees.size() * 16)

	var canopies_mmi := MultiMeshInstance3D.new()
	canopies_mmi.name = "TreeCanopiesMultiMesh"
	var canopies_mm := MultiMesh.new()
	if custom_canopy_mesh != null:
		canopies_mm.mesh = custom_canopy_mesh
	else:
		var canopy_mesh := SphereMesh.new()
		canopy_mesh.radius = 1.0
		canopy_mesh.height = 1.6
		canopy_mesh.radial_segments = 8
		canopy_mesh.rings = 5
		canopies_mm.mesh = canopy_mesh
	canopies_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopies_mm.use_colors = true
	canopies_mm.instance_count = all_trees.size()
	var canopies_buf := PackedFloat32Array()
	canopies_buf.resize(all_trees.size() * 16)

	var tree_variant_specs := {
		"20_ashen_oak_gold": "scatter/trees/20_foliage_tree_ashen_oak_gold.glb",
		"20_ashen_oak_green": "scatter/trees/20_foliage_tree_ashen_oak_green.glb",
		"20_ashen_oak_red": "scatter/trees/20_foliage_tree_ashen_oak_red.glb",
		"21_crimson_cypress_gold": "scatter/trees/21_foliage_tree_crimson_cypress_gold.glb",
		"21_crimson_cypress_green": "scatter/trees/21_foliage_tree_crimson_cypress_green.glb",
		"21_crimson_cypress_red": "scatter/trees/21_foliage_tree_crimson_cypress_red.glb",
		"22_tribal_pine_gold": "scatter/trees/22_foliage_tree_tribal_pine_gold.glb",
		"22_tribal_pine_green": "scatter/trees/22_foliage_tree_tribal_pine_green.glb",
		"22_tribal_pine_red": "scatter/trees/22_foliage_tree_tribal_pine_red.glb",
	}
	var tree_variant_meshes: Dictionary = {}
	var tree_variant_heights: Dictionary = {}
	var tree_variant_y_offsets: Dictionary = {}
	var tree_variant_xforms: Dictionary = {}
	for vkey in tree_variant_specs.keys():
		var vpath := models_dir.path_join(str(tree_variant_specs[vkey]))
		var vmesh := _extract_multi_surface_mesh(vpath)
		if vmesh != null and vmesh.get_surface_count() > 0:
			var vaabb := vmesh.get_aabb()
			tree_variant_meshes[vkey] = vmesh
			tree_variant_heights[vkey] = maxf(vaabb.size.y, 0.25)
			tree_variant_y_offsets[vkey] = -vaabb.position.y
			tree_variant_xforms[vkey] = []
	var reg_tree_counters: Dictionary = {}
	var use_tree_variants := not tree_variant_meshes.is_empty()

	for i in range(all_trees.size()):
		var t: Dictionary = all_trees[i]
		var tx: float = float(t.get("x", 0.0))
		var tz: float = float(t.get("z", 0.0))
		var trunk_r: float = maxf(0.15, float(t.get("trunk_radius", 0.42)))
		var trunk_h: float = maxf(1.0, float(t.get("trunk_height", 3.2)))
		var canopy_r: float = maxf(0.5, float(t.get("canopy_radius", 2.0)))
		var rot_y: float = float(t.get("rot_y", 0.0))
		var rid: int = int(t.get("region_id", 0))
		var y_base := _sample_height_at_world(tx, tz, height_grid)

		var rot_basis := Basis(Vector3.UP, rot_y)
		var trunk_xform: Transform3D
		var trunk_col := Color(0.33, 0.24, 0.18)
		if using_combined_tree:
			var u_scale := trunk_h / combined_tree_mesh_h
			trunk_xform = Transform3D(
				rot_basis * Basis.from_scale(Vector3(u_scale, u_scale, u_scale)),
				Vector3(tx, y_base + combined_tree_y_offset * u_scale, tz)
			)
			trunk_col = _get_region_foliage_color(rid, i)
		else:
			trunk_xform = Transform3D(
				rot_basis * Basis.from_scale(Vector3(trunk_r, trunk_h, trunk_r)),
				Vector3(tx, y_base + 0.5 * trunk_h, tz)
			)
		trunks_mm.set_instance_transform(i, trunk_xform)
		trunks_mm.set_instance_color(i, trunk_col)
		_write_multimesh_instance_16(trunks_buf, i, trunk_xform, trunk_col)

		var canopy_xform := Transform3D(
			rot_basis * Basis.from_scale(Vector3(canopy_r, canopy_r * 0.85, canopy_r)),
			Vector3(tx, y_base + trunk_h + 0.25 * canopy_r, tz)
		)
		var canopy_col := _get_region_foliage_color(rid, i)
		canopies_mm.set_instance_transform(i, canopy_xform)
		canopies_mm.set_instance_color(i, canopy_col)
		_write_multimesh_instance_16(canopies_buf, i, canopy_xform, canopy_col)

		if use_tree_variants:
			var r_cnt := int(reg_tree_counters.get(rid, 0))
			reg_tree_counters[rid] = r_cnt + 1
			var vkey := _pick_tree_variant_for_region(rid, r_cnt)
			if not tree_variant_meshes.has(vkey):
				vkey = str(tree_variant_meshes.keys()[0])
			var target_tree_h := trunk_h + canopy_r * 1.4
			var mesh_h := float(tree_variant_heights[vkey])
			var y_off := float(tree_variant_y_offsets[vkey])
			var u_scale := target_tree_h / mesh_h
			var vxform := Transform3D(
				rot_basis * Basis.from_scale(Vector3(u_scale, u_scale, u_scale)),
				Vector3(tx, y_base + y_off * u_scale, tz)
			)
			(tree_variant_xforms[vkey] as Array).append(vxform)

	if all_trees.size() > 0:
		trunks_mm.buffer = trunks_buf
		canopies_mm.buffer = canopies_buf

	trunks_mmi.multimesh = trunks_mm
	if using_combined_tree:
		if combined_tree_mat != null:
			trunks_mmi.material_override = combined_tree_mat
	elif custom_trunk_mesh == null:
		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.vertex_color_use_as_albedo = true
		trunk_mat.roughness = 0.90
		trunks_mmi.material_override = trunk_mat
	_attach_node(scatter_root, trunks_mmi, owner_root)

	canopies_mmi.multimesh = canopies_mm
	if custom_canopy_mesh == null:
		var canopy_mat := StandardMaterial3D.new()
		canopy_mat.vertex_color_use_as_albedo = true
		canopy_mat.roughness = 0.85
		canopies_mmi.material_override = canopy_mat
	_attach_node(scatter_root, canopies_mmi, owner_root)

	var variants_built := 0
	if use_tree_variants:
		var variants_root := Node3D.new()
		variants_root.name = "TreeVariants"
		_attach_node(scatter_root, variants_root, owner_root)
		for vkey in tree_variant_specs.keys():
			if not tree_variant_xforms.has(vkey):
				continue
			var xforms: Array = tree_variant_xforms[vkey]
			if xforms.is_empty():
				continue
			var vmmi := MultiMeshInstance3D.new()
			vmmi.name = "TreeVariant_%s" % vkey
			var vmm := MultiMesh.new()
			vmm.mesh = tree_variant_meshes[vkey]
			vmm.transform_format = MultiMesh.TRANSFORM_3D
			vmm.use_colors = false
			vmm.instance_count = xforms.size()
			var vbuf := PackedFloat32Array()
			vbuf.resize(xforms.size() * 12)
			for vi in range(xforms.size()):
				var vxf: Transform3D = xforms[vi]
				vmm.set_instance_transform(vi, vxf)
				_write_multimesh_instance_12(vbuf, vi, vxf)
			vmm.buffer = vbuf
			vmmi.multimesh = vmm
			vmmi.material_override = null
			_attach_node(variants_root, vmmi, owner_root)
			variants_built += 1

	trunks_mmi.visible = (variants_built == 0)
	canopies_mmi.visible = (variants_built == 0) and (not using_combined_tree)

	# 2B. NegZBarriersMultiMesh (visual dark stone/hedge 2.4m barriers for neg_z_occluder tight_barrier entries)
	var tight_barriers: Array[Dictionary] = []
	for c_entry in colliders_list:
		if c_entry is Dictionary:
			var cd_entry: Dictionary = c_entry
			if str(cd_entry.get("kind", "")) == "neg_z_occluder" and str(cd_entry.get("style", "")) == "tight_barrier":
				tight_barriers.append(cd_entry)

	if not tight_barriers.is_empty():
		var nzb_segs: Array[Dictionary] = []
		for tb in tight_barriers:
			var tcx: float = float(tb.get("x", 0.0))
			var tcz: float = float(tb.get("z", 0.0))
			var tcw: float = maxf(0.5, float(tb.get("w", 2.0)))
			var tcd: float = maxf(0.4, float(tb.get("d", 0.85)))
			var tch: float = maxf(1.5, float(tb.get("h", 2.4)))
			var trot: float = float(tb.get("rot_y", 0.0))
			var seg_cnt := maxi(1, int(round(tcw / 3.0)))
			var seg_len := tcw / float(seg_cnt)
			var cos_t := cos(trot)
			var sin_t := sin(trot)
			for sk in range(seg_cnt):
				var lx := -tcw * 0.5 + (float(sk) + 0.5) * seg_len
				var wx := tcx + lx * cos_t
				var wz := tcz - lx * sin_t
				var wy := _sample_height_at_world(wx, wz, height_grid)
				nzb_segs.append({
					"xform": Transform3D(Basis(Vector3.UP, trot) * Basis.from_scale(Vector3(seg_len, tch, tcd)), Vector3(wx, wy, wz)),
					"col": Color(0.88, 0.90, 0.86) if (sk % 2 == 0) else Color(0.82, 0.85, 0.80),
				})

		var nzb_mmi := MultiMeshInstance3D.new()
		nzb_mmi.name = "NegZBarriersMultiMesh"
		var nzb_mm := MultiMesh.new()
		nzb_mm.mesh = _create_neg_z_barrier_array_mesh()
		nzb_mm.transform_format = MultiMesh.TRANSFORM_3D
		nzb_mm.use_colors = true
		nzb_mm.instance_count = nzb_segs.size()
		var nzb_buf := PackedFloat32Array()
		nzb_buf.resize(nzb_segs.size() * 16)
		for ni in range(nzb_segs.size()):
			var seg_d: Dictionary = nzb_segs[ni]
			var xf: Transform3D = seg_d["xform"]
			var col: Color = seg_d["col"]
			nzb_mm.set_instance_transform(ni, xf)
			nzb_mm.set_instance_color(ni, col)
			_write_multimesh_instance_16(nzb_buf, ni, xf, col)
		nzb_mm.buffer = nzb_buf
		nzb_mmi.multimesh = nzb_mm
		var nzb_mat := StandardMaterial3D.new()
		nzb_mat.vertex_color_use_as_albedo = true
		nzb_mat.roughness = 0.88
		nzb_mat.metallic = 0.02
		nzb_mmi.material_override = nzb_mat
		_attach_node(scatter_root, nzb_mmi, owner_root)

	# 2C. StealthBushesMultiMesh (non-blocking visual tufts) + StealthBushes gameplay zone nodes
	var bushes_root := Node3D.new()
	bushes_root.name = "StealthBushes"
	_attach_node(self, bushes_root, owner_root)

	var custom_bush_ext: Dictionary = {}
	for bush_rel in ["scatter/stealth_bush.glb", "scatter/stealth_bush.tscn", "scatter/stealth_bush.gltf"]:
		var candidate_ext := _extract_mesh_and_mat_from_dropin(models_dir.path_join(bush_rel))
		if candidate_ext.get("mesh", null) is Mesh:
			custom_bush_ext = candidate_ext
			break
	var custom_bush_mesh: Mesh = custom_bush_ext.get("mesh", null) as Mesh
	var bush_mesh_radius := 1.0
	var bush_mesh_y_offset := 0.0
	if custom_bush_mesh != null:
		var baabb := custom_bush_mesh.get_aabb()
		bush_mesh_radius = maxf(0.25, maxf(baabb.size.x, baabb.size.z) * 0.5)
		bush_mesh_y_offset = -baabb.position.y

	var bush_mmi := MultiMeshInstance3D.new()
	bush_mmi.name = "StealthBushesMultiMesh"
	var bush_mm := MultiMesh.new()
	bush_mm.mesh = custom_bush_mesh if custom_bush_mesh != null else _create_stealth_bush_array_mesh()
	bush_mm.transform_format = MultiMesh.TRANSFORM_3D
	bush_mm.use_colors = true
	bush_mm.instance_count = stealth_bushes.size()
	var bush_buf := PackedFloat32Array()
	bush_buf.resize(stealth_bushes.size() * 16)

	var used_bush_ids: Dictionary = {}
	for bi in range(stealth_bushes.size()):
		var sb_entry = stealth_bushes[bi]
		if not (sb_entry is Dictionary):
			continue
		var sb: Dictionary = sb_entry
		var sb_id: int = int(sb.get("id", bi + 1))
		var bx: float = float(sb.get("x", 0.0))
		var bz: float = float(sb.get("z", 0.0))
		var b_rad: float = maxf(0.5, float(sb.get("radius_m", 2.5)))
		var b_rid: int = int(sb.get("region_id", 0))
		var b_style: String = str(sb.get("area_style", "ruin_rim"))
		var b_poi: String = str(sb.get("nearest_poi", ""))
		var y_base := _sample_height_at_world(bx, bz, height_grid)

		var node_name := "StealthBush_%d" % sb_id
		if used_bush_ids.has(node_name):
			node_name = "StealthBush_%d_%d" % [sb_id, bi]
		used_bush_ids[node_name] = true

		var sb_node := Node3D.new()
		sb_node.name = node_name
		sb_node.position = Vector3(bx, y_base, bz)
		sb_node.add_to_group("stealth_bush_zone", true)
		sb_node.set_meta("bush_radius", b_rad)
		sb_node.set_meta("region_id", b_rid)
		sb_node.set_meta("area_style", b_style)
		sb_node.set_meta("nearest_poi", b_poi)
		_attach_node(bushes_root, sb_node, owner_root)

		var b_yaw := fmod(float(sb_id) * 1.6180339 + float(bi) * 0.73, TAU)
		var b_xform: Transform3D
		if custom_bush_mesh != null:
			var b_sc := (b_rad * 0.88) / bush_mesh_radius
			b_xform = Transform3D(Basis(Vector3.UP, b_yaw) * Basis.from_scale(Vector3(b_sc, b_sc, b_sc)), Vector3(bx, y_base + bush_mesh_y_offset * b_sc, bz))
		else:
			var sxz := b_rad * 0.88
			var sy := 1.32 + 0.18 * float(bi % 3)
			b_xform = Transform3D(Basis(Vector3.UP, b_yaw) * Basis.from_scale(Vector3(sxz, sy, sxz)), Vector3(bx, y_base, bz))
		var b_col := _get_region_stealth_bush_color(b_rid, bi)
		bush_mm.set_instance_transform(bi, b_xform)
		bush_mm.set_instance_color(bi, b_col)
		_write_multimesh_instance_16(bush_buf, bi, b_xform, b_col)

	if stealth_bushes.size() > 0:
		bush_mm.buffer = bush_buf
	bush_mmi.multimesh = bush_mm
	if custom_bush_mesh != null:
		var custom_bush_mat = custom_bush_ext.get("mat", null)
		if custom_bush_mat is Material:
			bush_mmi.material_override = custom_bush_mat as Material
	else:
		var bush_mat := StandardMaterial3D.new()
		bush_mat.vertex_color_use_as_albedo = true
		bush_mat.roughness = 0.88
		bush_mat.metallic = 0.0
		bush_mmi.material_override = bush_mat
	_attach_node(scatter_root, bush_mmi, owner_root)

	# 3. LargeClusterColliders (StaticBody3D)
	var large_cols_body := StaticBody3D.new()
	large_cols_body.name = "LargeClusterColliders"
	_attach_node(scatter_root, large_cols_body, owner_root)

	var lc_idx := 0
	for cl_entry in large_clusters:
		if not (cl_entry is Dictionary):
			continue
		var cl: Dictionary = cl_entry
		for pc_entry in cl.get("perimeter_colliders", []):
			if not (pc_entry is Dictionary):
				continue
			var pc: Dictionary = pc_entry
			var cx: float = float(pc.get("x", 0.0))
			var cz: float = float(pc.get("z", 0.0))
			var cw: float = maxf(0.2, float(pc.get("w", 2.0)))
			var cd: float = maxf(0.2, float(pc.get("d", 2.0)))
			var ch: float = maxf(0.5, float(pc.get("h", 2.8)))
			var rot_y: float = float(pc.get("rot_y", 0.0))
			var pc_rad := maxf(cw, cd) * 0.5
			if _scatter_point_blocked(cx, cz, pc_rad):
				var nudged_lc := _nudge_scatter_point_clear(cx, cz, pc_rad, _manifest_buildings_cache, road_img_scatter, height_grid)
				cx = nudged_lc.x
				cz = nudged_lc.y
			var y_base := _sample_height_at_world(cx, cz, height_grid)

			var col := CollisionShape3D.new()
			col.name = "LargeClusterCol_%d" % lc_idx
			var box := BoxShape3D.new()
			box.size = Vector3(cw, ch, cd)
			col.shape = box
			col.position = Vector3(cx, y_base + ch * 0.5, cz)
			col.rotation = Vector3(0.0, rot_y, 0.0)
			_attach_node(large_cols_body, col, owner_root)
			lc_idx += 1

	# 4. IsolatedDotColliders (StaticBody3D)
	var dot_cols_body := StaticBody3D.new()
	dot_cols_body.name = "IsolatedDotColliders"
	_attach_node(scatter_root, dot_cols_body, owner_root)

	for i in range(isolated_dots.size()):
		var dot_entry = isolated_dots[i]
		if not (dot_entry is Dictionary):
			continue
		var dot: Dictionary = dot_entry
		var col_info: Dictionary = dot.get("collider", {})
		var shape_kind: String = str(col_info.get("shape", "box"))
		var dx: float = float(dot.get("x", 0.0))
		var dz: float = float(dot.get("z", 0.0))
		if dot_rock_idx_map.has(i):
			var adj_p: Vector2 = dot_rock_idx_map[i]
			dx = adj_p.x
			dz = adj_p.y
		var rot_y: float = float(dot.get("rot_y", 0.0))
		var ch: float = maxf(0.5, float(col_info.get("h", 2.5)))
		var y_base := _sample_height_at_world(dx, dz, height_grid)

		var col := CollisionShape3D.new()
		col.name = "IsolatedDotCol_%d" % i
		if shape_kind == "cylinder":
			var cyl := CylinderShape3D.new()
			cyl.radius = maxf(0.15, float(col_info.get("radius", 0.42)))
			cyl.height = ch
			col.shape = cyl
			col.position = Vector3(dx, y_base + ch * 0.5, dz)
		else:
			var box := BoxShape3D.new()
			var cw: float = maxf(0.2, float(col_info.get("w", 1.2)))
			var cd: float = maxf(0.2, float(col_info.get("d", 1.2)))
			box.size = Vector3(cw, ch, cd)
			col.shape = box
			col.position = Vector3(dx, y_base + ch * 0.5, dz)
			col.rotation = Vector3(0.0, rot_y, 0.0)
		_attach_node(dot_cols_body, col, owner_root)

func _write_multimesh_instance_16(buf: PackedFloat32Array, idx: int, xform: Transform3D, col: Color) -> void:
	var base := idx * 16
	var b := xform.basis
	var o := xform.origin
	buf[base] = b.x.x
	buf[base + 1] = b.y.x
	buf[base + 2] = b.z.x
	buf[base + 3] = o.x
	buf[base + 4] = b.x.y
	buf[base + 5] = b.y.y
	buf[base + 6] = b.z.y
	buf[base + 7] = o.y
	buf[base + 8] = b.x.z
	buf[base + 9] = b.y.z
	buf[base + 10] = b.z.z
	buf[base + 11] = o.z
	buf[base + 12] = col.r
	buf[base + 13] = col.g
	buf[base + 14] = col.b
	buf[base + 15] = col.a

func _create_rock_array_mesh() -> ArrayMesh:
	# Multi-boulder natural rock outcrop (bottom strictly at Y = 0.0, peak at Y = 1.0)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()

	var add_tri := func(a: Vector3, b: Vector3, c: Vector3, mc: Vector3) -> void:
		var n := (c - a).cross(b - a)
		var tri_center := (a + b + c) / 3.0
		var v0 := a
		var v1 := b
		var v2 := c
		if n.dot(tri_center - mc) < 0.0:
			v1 = c
			v2 = b
			n = (v2 - v0).cross(v1 - v0)
		var n_norm := n.normalized()
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		norms.append(n_norm)
		norms.append(n_norm)
		norms.append(n_norm)
		uvs.append(Vector2(v0.x + 0.5, v0.z + 0.5))
		uvs.append(Vector2(v1.x + 0.5, v1.z + 0.5))
		uvs.append(Vector2(v2.x + 0.5, v2.z + 0.5))

	var append_boulder := func(offset: Vector3, rad_xz: Vector2, h: float, tilt: Vector2, phase: float) -> void:
		var segs := 7
		var b_pts: Array[Vector3] = []
		var m_pts: Array[Vector3] = []
		var t_pts: Array[Vector3] = []
		for i in range(segs):
			var ang := float(i) * (TAU / float(segs)) + phase
			var jag0 := 0.84 + 0.24 * sin(ang * 2.0 + phase)
			var jag1 := 0.90 + 0.22 * cos(ang * 3.0 - phase)
			var jag2 := 0.52 + 0.14 * sin(ang * 2.0 + 1.1)
			b_pts.append(offset + Vector3(cos(ang) * rad_xz.x * jag0, 0.0, sin(ang) * rad_xz.y * jag0))
			m_pts.append(offset + Vector3(cos(ang) * rad_xz.x * jag1 + tilt.x * 0.4, h * (0.42 + 0.08 * sin(ang + phase)), sin(ang) * rad_xz.y * jag1 + tilt.y * 0.4))
			t_pts.append(offset + Vector3(cos(ang) * rad_xz.x * jag2 + tilt.x, h * (0.78 + 0.07 * cos(ang * 2.0)), sin(ang) * rad_xz.y * jag2 + tilt.y))
		var peak := offset + Vector3(tilt.x * 1.1, h, tilt.y * 1.1)
		var bot := offset
		var mc := offset + Vector3(0.0, h * 0.42, 0.0)
		for i in range(segs):
			var j := (i + 1) % segs
			add_tri.call(bot, b_pts[j], b_pts[i], mc)
			add_tri.call(b_pts[i], b_pts[j], m_pts[i], mc)
			add_tri.call(b_pts[j], m_pts[j], m_pts[i], mc)
			add_tri.call(m_pts[i], m_pts[j], t_pts[i], mc)
			add_tri.call(m_pts[j], t_pts[j], t_pts[i], mc)
			add_tri.call(t_pts[i], t_pts[j], peak, mc)

	# Main angular crag + 2 nested flanking rocks
	append_boulder.call(Vector3(-0.06, 0.0, 0.04), Vector2(0.40, 0.36), 1.00, Vector2(0.05, -0.04), 0.2)
	append_boulder.call(Vector3(0.28, 0.0, -0.14), Vector2(0.29, 0.26), 0.62, Vector2(-0.04, 0.03), 1.4)
	append_boulder.call(Vector3(-0.22, 0.0, -0.26), Vector2(0.24, 0.22), 0.44, Vector2(0.03, 0.03), 2.7)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _append_colored_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	center: Vector3,
	half_extents: Vector3,
	col: Color
) -> void:
	var hx := half_extents.x
	var hy := half_extents.y
	var hz := half_extents.z
	var p := [
		center + Vector3(-hx, -hy, hz),
		center + Vector3(hx, -hy, hz),
		center + Vector3(hx, hy, hz),
		center + Vector3(-hx, hy, hz),
		center + Vector3(-hx, -hy, -hz),
		center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, hy, -hz),
		center + Vector3(-hx, hy, -hz),
	]
	var faces := [
		[0, 1, 2, 3, Vector3(0, 0, 1)],
		[5, 4, 7, 6, Vector3(0, 0, -1)],
		[4, 0, 3, 7, Vector3(-1, 0, 0)],
		[1, 5, 6, 2, Vector3(1, 0, 0)],
		[3, 2, 6, 7, Vector3(0, 1, 0)],
		[4, 5, 1, 0, Vector3(0, -1, 0)],
	]
	for f in faces:
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var c: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		var n: Vector3 = f[4]
		for tri_v in [a, c, b, a, d, c]:
			verts.append(tri_v)
			norms.append(n)
			uvs.append(Vector2(tri_v.x + 0.5, tri_v.y))
			cols.append(col)

func _create_stealth_bush_array_mesh() -> ArrayMesh:
	# Multi-tier stylized MOBA stealth shrub (bottom at Y = 0.0, radius ~1.0, height ~1.05)
	# Layered outer splayed fronds + inner crowns + upright accent blades for crisp -55 deg MOBA silhouette
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	var add_tri := func(a: Vector3, b: Vector3, c: Vector3, mc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		var n := (c - a).cross(b - a)
		var tri_center := (a + b + c) / 3.0
		var v0 := a
		var v1 := b
		var v2 := c
		var c0 := ca
		var c1 := cb
		var c2 := cc
		if n.dot(tri_center - mc) < 0.0:
			v1 = c
			v2 = b
			c1 = cc
			c2 = cb
			n = (v2 - v0).cross(v1 - v0)
		var n_norm := n.normalized()
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		norms.append(n_norm)
		norms.append(n_norm)
		norms.append(n_norm)
		uvs.append(Vector2(v0.x + 0.5, v0.z + 0.5))
		uvs.append(Vector2(v1.x + 0.5, v1.z + 0.5))
		uvs.append(Vector2(v2.x + 0.5, v2.z + 0.5))
		cols.append(c0)
		cols.append(c1)
		cols.append(c2)

	var append_tuft := func(offset: Vector3, rad_xz: Vector2, h: float, tilt: Vector2, phase: float, col_scale: float) -> void:
		var segs := 7
		var b_pts: Array[Vector3] = []
		var m_pts: Array[Vector3] = []
		var t_pts: Array[Vector3] = []
		var col_bot := Color(0.55, 0.62, 0.54) * col_scale
		var col_mid := Color(0.92, 0.98, 0.88) * col_scale
		var col_top := Color(1.16, 1.22, 1.08) * col_scale
		for i in range(segs):
			var ang := float(i) * (TAU / float(segs)) + phase
			var lobe := 0.84 + 0.24 * sin(ang * 3.0 + phase)
			b_pts.append(offset + Vector3(cos(ang) * rad_xz.x * 0.58 * lobe, 0.0, sin(ang) * rad_xz.y * 0.58 * lobe))
			m_pts.append(offset + Vector3(cos(ang) * rad_xz.x * lobe + tilt.x * 0.45, h * 0.46, sin(ang) * rad_xz.y * lobe + tilt.y * 0.45))
			t_pts.append(offset + Vector3(cos(ang) * rad_xz.x * 0.52 * lobe + tilt.x, h * 0.82, sin(ang) * rad_xz.y * 0.52 * lobe + tilt.y))
		var peak := offset + Vector3(tilt.x * 1.12, h, tilt.y * 1.12)
		var bot := offset
		var mc := offset + Vector3(0.0, h * 0.44, 0.0)
		for i in range(segs):
			var j := (i + 1) % segs
			add_tri.call(bot, b_pts[j], b_pts[i], mc, col_bot, col_bot, col_bot)
			add_tri.call(b_pts[i], b_pts[j], m_pts[i], mc, col_bot, col_bot, col_mid)
			add_tri.call(b_pts[j], m_pts[j], m_pts[i], mc, col_bot, col_mid, col_mid)
			add_tri.call(m_pts[i], m_pts[j], t_pts[i], mc, col_mid, col_mid, col_top)
			add_tri.call(m_pts[j], t_pts[j], t_pts[i], mc, col_mid, col_top, col_top)
			add_tri.call(t_pts[i], t_pts[j], peak, mc, col_top, col_top, col_top)

	# Outer splayed ring of 6 leaf clumps (frames the perimeter clearly against flat ground)
	for ti in range(6):
		var a := float(ti) * (TAU / 6.0) + 0.28
		var dist := 0.46
		var off := Vector3(cos(a) * dist, 0.0, sin(a) * dist)
		var tilt := Vector2(cos(a) * 0.26, sin(a) * 0.26)
		append_tuft.call(off, Vector2(0.48, 0.44), 0.72 + 0.10 * float(ti % 2), tilt, a, 0.94)

	# Inner mid-crown ring of 3 tall overlapping foliage plumes
	for ci in range(3):
		var ca := float(ci) * (TAU / 3.0) + 0.75
		var off_c := Vector3(cos(ca) * 0.20, 0.0, sin(ca) * 0.20)
		var tilt_c := Vector2(cos(ca) * 0.12, sin(ca) * 0.12)
		append_tuft.call(off_c, Vector2(0.46, 0.44), 0.96 + 0.07 * float(ci % 2), tilt_c, ca + 0.4, 1.02)

	# Central tall silhouette anchor + 2 subtle accent blades
	append_tuft.call(Vector3(0.0, 0.0, 0.0), Vector2(0.42, 0.42), 1.08, Vector2(0.03, -0.03), 0.15, 1.08)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _create_neg_z_barrier_array_mesh() -> ArrayMesh:
	# Unit dark stone plinth + dense hedge barrier (X in [-0.5..0.5], Y in [0..1], Z in [-0.5..0.5])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.21, 0.0), Vector3(0.50, 0.21, 0.50), Color(0.28, 0.27, 0.26))
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.67, 0.0), Vector3(0.48, 0.27, 0.44), Color(0.22, 0.30, 0.21))
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.96, 0.0), Vector3(0.42, 0.04, 0.34), Color(0.26, 0.35, 0.24))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _create_courtyard_wall_array_mesh() -> ArrayMesh:
	# Unit low stone + wrought-iron rail courtyard wall (X in [-0.5..0.5], Y in [0..1], Z in [-0.5..0.5])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	# Stone base & coping cap
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.26, 0.0), Vector3(0.50, 0.26, 0.50), Color(0.40, 0.38, 0.35))
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.56, 0.0), Vector3(0.50, 0.04, 0.56), Color(0.46, 0.44, 0.40))
	# Wrought-iron top & mid rails
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.965, 0.0), Vector3(0.50, 0.035, 0.12), Color(0.25, 0.27, 0.30))
	_append_colored_box(verts, norms, uvs, cols, Vector3(0.0, 0.785, 0.0), Vector3(0.50, 0.025, 0.09), Color(0.25, 0.27, 0.30))
	# Vertical iron pickets/posts
	for px in [-0.40, -0.20, 0.0, 0.20, 0.40]:
		_append_colored_box(verts, norms, uvs, cols, Vector3(px, 0.80, 0.0), Vector3(0.025, 0.20, 0.12), Color(0.23, 0.25, 0.28))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_pois(owner_root: Node, manifest_data: Dictionary) -> void:
	var pois_root := Node3D.new()
	pois_root.name = "POIs"
	_attach_node(self, pois_root, owner_root)

	var region_nodes: Dictionary = {}
	var regions_arr: Array = manifest_data.get("regions", [])
	for r_entry in regions_arr:
		if r_entry is Dictionary:
			var r_dict: Dictionary = r_entry
			var rid: int = int(r_dict.get("region_id", 0))
			var rkey: String = _sanitize_node_name(str(r_dict.get("region_key", "region_%d" % rid)))
			var rnode := Node3D.new()
			rnode.name = "Region_%d_%s" % [rid, rkey]
			_attach_node(pois_root, rnode, owner_root)
			region_nodes[rid] = rnode

	var used_names_per_region: Dictionary = {}
	var buildings: Array = manifest_data.get("buildings", [])

	var max_hut_ids: Dictionary = {}
	var reg1_best_area: Dictionary = {}
	var reg1_best_id: Dictionary = {}
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b_scan: Dictionary = b_entry
		if int(b_scan.get("region_id", -1)) == 1 and str(b_scan.get("shape_category", "")) == "round_hut_cluster":
			var p_name := str(b_scan.get("nearest_poi", ""))
			var b_area := float(b_scan.get("width_m", 4.0)) * float(b_scan.get("depth_m", 4.0))
			if not reg1_best_area.has(p_name) or b_area > float(reg1_best_area[p_name]):
				reg1_best_area[p_name] = b_area
				reg1_best_id[p_name] = int(b_scan.get("id", -1))
	for p_name in reg1_best_id.keys():
		max_hut_ids[int(reg1_best_id[p_name])] = true

	for i in range(buildings.size()):
		var b_entry = buildings[i]
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry

		var rid: int = int(b.get("region_id", 0))
		var rkey: String = _sanitize_node_name(str(b.get("region_key", "region_%d" % rid)))
		if not region_nodes.has(rid):
			var fallback_rnode := Node3D.new()
			fallback_rnode.name = "Region_%d_%s" % [rid, rkey]
			_attach_node(pois_root, fallback_rnode, owner_root)
			region_nodes[rid] = fallback_rnode
		var region_parent: Node3D = region_nodes[rid]

		var raw_name: String = str(b.get("name", b.get("id", "Building_%d" % i)))
		var safe_name := _sanitize_node_name(raw_name)
		if not used_names_per_region.has(rid):
			used_names_per_region[rid] = {}
		var name_counts: Dictionary = used_names_per_region[rid]
		if name_counts.has(safe_name):
			var count_n: int = int(name_counts[safe_name]) + 1
			name_counts[safe_name] = count_n
			safe_name = "%s_%d" % [safe_name, count_n]
		else:
			name_counts[safe_name] = 1

		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var bw: float = maxf(1.0, float(b.get("width_m", 4.0)))
		var bd: float = maxf(1.0, float(b.get("depth_m", 4.0)))
		var rot_y: float = float(b.get("rot_y", 0.0))
		var shape_category: String = str(b.get("shape_category", "square_building"))
		var b_dims := _get_building_dimensions(shape_category)
		var wall_h: float = b_dims.x
		var roof_h: float = b_dims.y
		var prefab_slot: String = str(b.get("prefab_slot", shape_category))
		var nearest_poi: String = str(b.get("nearest_poi", ""))
		var poi_id: String = str(b.get("id", safe_name))

		var b_node := Node3D.new()
		b_node.name = safe_name
		b_node.position = Vector3(bx, 0.0, bz)
		b_node.rotation = Vector3(0.0, rot_y, 0.0)
		b_node.set_meta("poi_id", poi_id)
		b_node.set_meta("shape_category", shape_category)
		b_node.set_meta("prefab_slot", prefab_slot)
		b_node.set_meta("region_id", rid)
		b_node.set_meta("nearest_poi", nearest_poi)
		b_node.set_meta("width_m", bw)
		b_node.set_meta("depth_m", bd)
		b_node.set_meta("height_m", wall_h)
		b_node.set_meta("wall_height_m", wall_h)
		b_node.set_meta("roof_height_m", roof_h)
		_attach_node(region_parent, b_node, owner_root)

		var is_round := (shape_category == "circular_temple" or shape_category == "round_hut_cluster")
		var radial_segs := 24 if shape_category == "circular_temple" else 14

		# 0A. Foundation Plinth (MeshInstance3D Y = 0.00..0.06m grounding building to Y=0 terrain)
		var foundation := MeshInstance3D.new()
		foundation.name = "Foundation"
		foundation.position = Vector3(0.0, FOUNDATION_HEIGHT_M * 0.5, 0.0)
		if is_round:
			var f_radius := minf(bw, bd) * 0.5 + FOUNDATION_OUTSET_M
			var fcyl := CylinderMesh.new()
			fcyl.top_radius = f_radius
			fcyl.bottom_radius = f_radius + 0.06
			fcyl.height = FOUNDATION_HEIGHT_M
			fcyl.radial_segments = radial_segs
			foundation.mesh = fcyl
		else:
			var fbox := BoxMesh.new()
			fbox.size = Vector3(bw + FOUNDATION_OUTSET_M * 2.0, FOUNDATION_HEIGHT_M, bd + FOUNDATION_OUTSET_M * 2.0)
			foundation.mesh = fbox
		foundation.material_override = _get_foundation_material(rid)
		_attach_node(b_node, foundation, owner_root)

		# 0B. Interior Floor Slab (MeshInstance3D Y = 0.06..0.08m covering outdoor grass when Roof hides)
		var floor_node := MeshInstance3D.new()
		floor_node.name = "Floor"
		floor_node.position = Vector3(0.0, FOUNDATION_HEIGHT_M + FLOOR_THICKNESS_M * 0.5, 0.0)
		var fl_hw := maxf(0.4, bw * 0.5 - FLOOR_INSET_M)
		var fl_hd := maxf(0.4, bd * 0.5 - FLOOR_INSET_M)
		if is_round:
			var fl_radius := maxf(0.4, minf(bw, bd) * 0.5 - FLOOR_INSET_M)
			fl_hw = fl_radius
			fl_hd = fl_radius
			var flcyl := CylinderMesh.new()
			flcyl.top_radius = fl_radius
			flcyl.bottom_radius = fl_radius
			flcyl.height = FLOOR_THICKNESS_M
			flcyl.radial_segments = radial_segs
			floor_node.mesh = flcyl
		else:
			var flbox := BoxMesh.new()
			flbox.size = Vector3(fl_hw * 2.0, FLOOR_THICKNESS_M, fl_hd * 2.0)
			floor_node.mesh = flbox
		var base_floor_mat := _get_floor_material(shape_category, rid)
		if base_floor_mat is ShaderMaterial:
			var per_bldg_floor_mat := (base_floor_mat as ShaderMaterial).duplicate() as ShaderMaterial
			per_bldg_floor_mat.set_shader_parameter("floor_half_size", Vector2(fl_hw, fl_hd))
			per_bldg_floor_mat.set_shader_parameter("floor_is_round", is_round)
			floor_node.material_override = per_bldg_floor_mat
		else:
			floor_node.material_override = base_floor_mat
		_attach_node(b_node, floor_node, owner_root)

		# 1. Walls (MeshInstance3D + WallCollider StaticBody3D/CollisionShape3D)
		var walls := MeshInstance3D.new()
		walls.name = "Walls"
		walls.position = Vector3(0.0, wall_h * 0.5, 0.0)
		if is_round:
			var radius := minf(bw, bd) * 0.5
			var cyl := CylinderMesh.new()
			cyl.top_radius = radius
			cyl.bottom_radius = radius
			cyl.height = wall_h
			cyl.radial_segments = radial_segs
			walls.mesh = cyl
		else:
			var wbox := BoxMesh.new()
			wbox.size = Vector3(bw, wall_h, bd)
			walls.mesh = wbox
		walls.material_override = _get_wall_material(shape_category, rid)
		_attach_node(b_node, walls, owner_root)

		var wall_col_body := StaticBody3D.new()
		wall_col_body.name = "WallCollider"
		_attach_node(walls, wall_col_body, owner_root)

		var wall_col_shape := CollisionShape3D.new()
		wall_col_shape.name = "CollisionShape3D"
		if is_round:
			var cshape := CylinderShape3D.new()
			cshape.radius = minf(bw, bd) * 0.5
			cshape.height = wall_h
			wall_col_shape.shape = cshape
		else:
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(bw, wall_h, bd)
			wall_col_shape.shape = bshape
		_attach_node(wall_col_body, wall_col_shape, owner_root)

		# 2. Separated Roof (MeshInstance3D for interior roof-hide/fade)
		var roof := MeshInstance3D.new()
		roof.name = "Roof"
		roof.position = Vector3(0.0, wall_h + roof_h * 0.5, 0.0)
		if is_round:
			var r_radius := minf(bw, bd) * 0.54
			var rcyl := CylinderMesh.new()
			rcyl.top_radius = r_radius * 0.18
			rcyl.bottom_radius = r_radius
			rcyl.height = roof_h
			rcyl.radial_segments = radial_segs
			roof.mesh = rcyl
		else:
			var rbox := BoxMesh.new()
			rbox.size = Vector3(bw * 1.08, roof_h, bd * 1.08)
			roof.mesh = rbox
		roof.material_override = _get_roof_material(shape_category)
		roof.add_to_group("building_roof", true)
		_attach_node(b_node, roof, owner_root)

		# 3. Interior LootMarkers (Marker3D spawn points ready for Normal Chests & floor loot)
		_build_building_loot_markers(b_node, bw, bd, shape_category, owner_root)

		# 4. PrefabSlot (Node3D ready for .glb/.tscn replacement via prefab_library or assets/models/Buildings/)
		var prefab_slot_node := Node3D.new()
		prefab_slot_node.name = "PrefabSlot"
		_attach_node(b_node, prefab_slot_node, owner_root)

		var prefab_scene := _resolve_prefab_scene(b, max_hut_ids)
		if prefab_scene != null:
			var inst := prefab_scene.instantiate()
			if inst != null:
				_attach_node(prefab_slot_node, inst, owner_root)
				_fit_prefab_scale(inst, bw, bd)
				_configure_dropped_in_building_model(inst, walls, wall_col_shape, roof, foundation, floor_node)
				if inst is Node3D:
					var s_val := (inst as Node3D).scale.x
					b_node.set_meta("prefab_scale", s_val)
					var eff_fp := Vector2(bw, bd)
					if inst.has_meta("source_footprint_xz"):
						var fp: Vector2 = inst.get_meta("source_footprint_xz")
						eff_fp = fp * s_val
						b_node.set_meta("scaled_footprint_xz", eff_fp)
					_scaled_building_bounds[poi_id] = eff_fp
					_register_building_doorway_exclusions(b_node, inst as Node3D, poi_id)

func _fit_prefab_scale(inst: Node, bw: float, bd: float) -> void:
	if not (inst is Node3D):
		return
	var n3 := inst as Node3D
	if not inst.has_meta("source_footprint_xz"):
		return
	var fp: Vector2 = inst.get_meta("source_footprint_xz")
	var min_s: float = float(inst.get_meta("min_uniform_scale")) if inst.has_meta("min_uniform_scale") else 1.0
	var max_s: float = float(inst.get_meta("max_uniform_scale")) if inst.has_meta("max_uniform_scale") else 2.0
	var s := clampf(minf(bw / maxf(fp.x, 1.0), bd / maxf(fp.y, 1.0)), min_s, max_s)
	n3.scale = Vector3(s, s, s)

func _build_building_loot_markers(b_node: Node3D, bw: float, bd: float, shape_category: String, owner_root: Node) -> void:
	var markers_root := Node3D.new()
	markers_root.name = "LootMarkers"
	_attach_node(b_node, markers_root, owner_root)

	var area := bw * bd
	var tier := "high" if (shape_category == "citadel_fortress" or shape_category == "circular_temple") else "normal"
	var offsets: Array[Vector3] = []

	if area >= 240.0 or tier == "high":
		var ox := maxf(1.2, bw * 0.22)
		var oz := maxf(1.2, bd * 0.22)
		offsets = [
			Vector3(-ox, LOOT_MARKER_Y_M, -oz),
			Vector3(ox, LOOT_MARKER_Y_M, -oz),
			Vector3(-ox, LOOT_MARKER_Y_M, oz),
			Vector3(ox, LOOT_MARKER_Y_M, oz),
		]
	elif area >= 90.0:
		if bw >= bd:
			var ox := maxf(1.0, bw * 0.24)
			offsets = [Vector3(-ox, LOOT_MARKER_Y_M, 0.0), Vector3(ox, LOOT_MARKER_Y_M, 0.0)]
		else:
			var oz := maxf(1.0, bd * 0.24)
			offsets = [Vector3(0.0, LOOT_MARKER_Y_M, -oz), Vector3(0.0, LOOT_MARKER_Y_M, oz)]
	else:
		offsets = [Vector3(0.0, LOOT_MARKER_Y_M, 0.0)]

	for idx in range(offsets.size()):
		var m := Marker3D.new()
		m.name = "LootMarker_%d" % idx
		m.position = offsets[idx]
		m.set_meta("loot_tier", tier)
		m.add_to_group("building_loot_marker", true)
		_attach_node(markers_root, m, owner_root)

func _configure_dropped_in_building_model(
	inst: Node,
	walls: MeshInstance3D,
	wall_col_shape: CollisionShape3D,
	roof: MeshInstance3D,
	foundation: MeshInstance3D,
	floor_node: MeshInstance3D
) -> void:
	walls.visible = false
	roof.visible = false
	if roof.is_in_group("building_roof"):
		roof.remove_from_group("building_roof")

	# If the imported .glb/.tscn carries its own physics body, disable the solid box WallCollider so doorways open
	if _subtree_has_collision_body(inst):
		wall_col_shape.disabled = true

	# Tag any separated Roof mesh inside the .glb so the interior roof-fade system works seamlessly
	_tag_glb_roof_nodes(inst)

	# Keep Foundation & Floor visible beneath open-bottom .glb shells unless the .glb includes its own Floor/Foundation
	if not keep_floor_under_prefabs or inst.find_child("Floor", true, false) != null:
		floor_node.visible = false
	if not keep_floor_under_prefabs or inst.find_child("Foundation", true, false) != null:
		foundation.visible = false

func _build_map_props_720(owner_root: Node, manifest_data: Dictionary, colliders_list: Array, scatter_data: Dictionary, height_grid: PackedFloat32Array) -> void:
	var props_root := Node3D.new()
	props_root.name = "MapProps720"
	_attach_node(self, props_root, owner_root)

	var props_col_body := StaticBody3D.new()
	props_col_body.name = "PropColliders"
	_attach_node(props_root, props_col_body, owner_root)

	var interactables_root := Node3D.new()
	interactables_root.name = "Interactables720"
	_attach_node(self, interactables_root, owner_root)

	var chests_root := Node3D.new()
	chests_root.name = "NormalChests"
	_attach_node(interactables_root, chests_root, owner_root)

	var golden_chests_root := Node3D.new()
	golden_chests_root.name = "GoldenChests"
	_attach_node(interactables_root, golden_chests_root, owner_root)

	var clusters_root := Node3D.new()
	clusters_root.name = "SupplyClusters"
	_attach_node(interactables_root, clusters_root, owner_root)

	var barricades_root := Node3D.new()
	barricades_root.name = "Barricades"
	_attach_node(interactables_root, barricades_root, owner_root)

	var wall_vis_root := Node3D.new()
	wall_vis_root.name = "DividerWallsVisuals"
	_attach_node(self, wall_vis_root, owner_root)

	var open_gate_cols := StaticBody3D.new()
	open_gate_cols.name = "OpenGateColliders"
	_attach_node(wall_vis_root, open_gate_cols, owner_root)

	var walkable_img := _load_image_safe(map_data_dir.path_join("walkable_mask.png"))
	var road_img := _load_image_safe(map_data_dir.path_join("road_mask.png"))
	var height_img := _load_image_safe(map_data_dir.path_join("heightmap.png"))
	var buildings: Array = manifest_data.get("buildings", [])
	var pois_22: Array = manifest_data.get("pois_22", [])

	_stealth_bushes_cache.clear()
	for sb_entry in scatter_data.get("stealth_bushes", []):
		if sb_entry is Dictionary:
			var sb_d: Dictionary = sb_entry
			_stealth_bushes_cache.append(Vector3(
				float(sb_d.get("x", 0.0)),
				float(sb_d.get("z", 0.0)),
				maxf(0.5, float(sb_d.get("radius_m", 2.5)))
			))

	var b_nodes_by_id: Dictionary = {}
	var pois_node := get_node_or_null("POIs")
	if pois_node != null:
		for reg_n in pois_node.get_children():
			for bn in reg_n.get_children():
				if bn.has_meta("poi_id"):
					b_nodes_by_id[str(bn.get_meta("poi_id"))] = bn

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208

	var placed_pts: Array[Vector2] = []
	# Pre-seed tree & big/medium rock positions ONLY (exclude tier == "small" pebble accents to avoid MapProps720 starvation)
	for src_key in ["large_clusters", "neg_z_clusters"]:
		for cl_entry in scatter_data.get(src_key, []):
			if cl_entry is Dictionary:
				for t_entry in cl_entry.get("trees", []):
					if t_entry is Dictionary:
						placed_pts.append(Vector2(float(t_entry.get("x", 0.0)), float(t_entry.get("z", 0.0))))
				for r_entry in cl_entry.get("rocks", []):
					if r_entry is Dictionary and str(r_entry.get("tier", "medium")) != "small":
						placed_pts.append(Vector2(float(r_entry.get("x", 0.0)), float(r_entry.get("z", 0.0))))
	for dot_entry in scatter_data.get("isolated_dots", []):
		if dot_entry is Dictionary and str(dot_entry.get("tier", "medium")) != "small":
			placed_pts.append(Vector2(float(dot_entry.get("x", 0.0)), float(dot_entry.get("z", 0.0))))
	var prop_defs := {
		"park_bench": {"file": "props/environment/01_park_bench.glb", "mm_name": "ParkBenchesMultiMesh", "col_size": Vector3(1.65, 1.15, 1.00)},
		"rocks_pillar": {"file": "props/environment/02_rocks_and_pillar.glb", "mm_name": "RocksAndPillarsMultiMesh", "col_size": Vector3(2.10, 1.50, 1.50)},
		"magma_rock": {"file": "props/environment/03_magma_rock.glb", "mm_name": "MagmaRocksMultiMesh", "col_size": Vector3(1.75, 1.65, 1.75)},
		"mine_cart": {"file": "props/environment/04_mine_cart.glb", "mm_name": "MineCartsMultiMesh", "col_size": Vector3(1.00, 1.35, 3.00)},
		"hanging_cage": {"file": "props/environment/05_hanging_cage.glb", "mm_name": "HangingCagesMultiMesh", "col_size": Vector3(1.60, 2.15, 0.95)},
		"tombstones": {"file": "props/environment/06_tombstones.glb", "mm_name": "TombstonesMultiMesh", "col_size": Vector3(1.90, 1.20, 1.05)},
		"beast_skeleton": {"file": "props/environment/07_beast_skeleton.glb", "mm_name": "BeastSkeletonsMultiMesh", "col_size": Vector3(2.20, 0.95, 1.30)},
		"runic_altar": {"file": "props/environment/18_runic_altar_pedestal.glb", "mm_name": "RunicAltarsMultiMesh", "col_size": Vector3(2.90, 1.85, 2.90)},
		"knight_statue": {"file": "props/environment/19_knight_statue.glb", "mm_name": "KnightStatuesMultiMesh", "col_size": Vector3(1.40, 3.15, 1.50)},
		"market_counter": {"file": "props/environment/prop_market_counter.glb", "mm_name": "MarketCountersMultiMesh", "col_size": Vector3(2.36, 2.61, 1.15)},
		"stone_planter_bed": {"file": "props/environment/prop_stone_planter_bed.glb", "mm_name": "StonePlanterBedsMultiMesh", "col_size": Vector3(2.46, 2.67, 2.46), "multi_surface": true},
		"cliff_spire": {"file": "props/environment/prefab_cliff_spire_12m.glb", "mm_name": "CliffSpiresMultiMesh", "col_size": Vector3(6.80, 12.00, 6.20)},
		"street_lamp": {"file": "props/environment/street_lamp.glb", "mm_name": "StreetLampsMultiMesh", "col_size": Vector3(1.10, 2.74, 0.46)},
		"potted_plant": {"file": "props/environment/potted_plants.glb", "mm_name": "PottedPlantsMultiMesh", "col_size": Vector3(1.98, 1.26, 0.92)},
	}

	var batches: Dictionary = {}
	for k in prop_defs.keys():
		batches[k] = []

	var add_vignette_item := func(bkey: String, wx: float, wy: float, wz: float, rot_y: float, sc: float) -> void:
		var xform := Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(Vector3(sc, sc, sc)), Vector3(wx, wy, wz))
		var csize: Vector3 = prop_defs[bkey]["col_size"] * sc
		(batches[bkey] as Array).append({"xform": xform, "col_size": csize, "pos": Vector3(wx, wy, wz), "rot_y": rot_y})
		placed_pts.append(Vector2(wx, wz))

	var get_poi_anchors := func(poi_names: Array) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for p_entry in pois_22:
			if p_entry is Dictionary and poi_names.has(str(p_entry.get("name", ""))):
				out.append(p_entry)
		return out

	# --------------------------------------------------------------------------
	# LAYER 2A: Park Benches (01_park_bench) — Paired along stone road edges, facing path
	# --------------------------------------------------------------------------
	var bench_anchors: Array[Dictionary] = get_poi_anchors.call(["VƯỜN HOA", "QUẢNG TRƯỜNG TRUNG TÂM", "KHU CHỢ", "KHU NHÀ Ở"])
	if road_img != null and not road_img.is_empty():
		var bench_pairs_target := 14
		var bench_pairs := 0
		var attempts := 0
		while bench_pairs < bench_pairs_target and attempts < 600 and not bench_anchors.is_empty():
			attempts += 1
			var a: Dictionary = bench_anchors[attempts % bench_anchors.size()]
			var ax: float = float(a.get("x", 0.0)) + rng.randf_range(-42.0, 42.0)
			var az: float = float(a.get("z", 0.0)) + rng.randf_range(-42.0, 42.0)
			if _sample_mask_at_world(road_img, ax, az) < 0.35:
				continue
			var grad := _sample_mask_gradient(road_img, ax, az, 2.5)
			if grad.length() < 0.05:
				continue
			var nrm_out := -grad.normalized()
			var tang := Vector2(-nrm_out.y, nrm_out.x)
			var bench_rot := atan2(grad.x, grad.y) # faces inward toward road
			var sc := rng.randf_range(1.08, 1.18)
			var bench_he := Vector2(0.83 * sc, 0.50 * sc)
			var placed_pair := false
			for step_b: float in [2.6, 3.0, 3.4, 3.8]:
				var base_pt := Vector2(ax, az) + nrm_out * step_b
				var p1 := base_pt - tang * 1.4
				var p2 := base_pt + tang * 1.4
				if not _is_prop_pos_safe(p1.x, p1.y, 2.2, 3.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, bench_he, bench_rot):
					continue
				if not _is_prop_pos_safe(p2.x, p2.y, 2.2, 2.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, bench_he, bench_rot):
					continue
				add_vignette_item.call("park_bench", p1.x, 0.0, p1.y, bench_rot, sc)
				add_vignette_item.call("park_bench", p2.x, 0.0, p2.y, bench_rot, sc)
				bench_pairs += 1
				placed_pair = true
				break
			if placed_pair:
				continue

	# --------------------------------------------------------------------------
	# LAYER 2B: Mine Cart Trains (04_mine_cart) — Nose-to-tail pairs beside mine roads/walls
	# --------------------------------------------------------------------------
	var mine_anchors: Array[Dictionary] = get_poi_anchors.call(["ĐƯỜNG RAY", "MỎ KHO BÁU", "TÀNG KIM TRẤN"])
	var mine_depots: Array[Vector2] = []
	var mine_attempts := 0
	while mine_depots.size() < 7 and mine_attempts < 550 and not mine_anchors.is_empty():
		mine_attempts += 1
		var a: Dictionary = mine_anchors[mine_attempts % mine_anchors.size()]
		var ax: float = float(a.get("x", 0.0)) + rng.randf_range(-46.0, 46.0)
		var az: float = float(a.get("z", 0.0)) + rng.randf_range(-46.0, 46.0)
		if road_img != null and _sample_mask_at_world(road_img, ax, az) < 0.25:
			continue
		var grad := _sample_mask_gradient(road_img, ax, az, 2.5)
		if grad.length() < 0.04:
			continue
		var nrm_out := -grad.normalized()
		var tang := Vector2(-nrm_out.y, nrm_out.x)
		var cart_rot := atan2(tang.x, tang.y)
		var cart_he := Vector2(0.50 * 1.08, 1.50 * 1.08)
		for step_m: float in [2.8, 3.2, 3.6, 4.0]:
			var depot := Vector2(ax, az) + nrm_out * step_m
			var c1 := depot - tang * 1.75
			var c2 := depot + tang * 1.75
			if not _is_prop_pos_safe(c1.x, c1.y, 2.4, 5.5, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, cart_he, cart_rot):
				continue
			if not _is_prop_pos_safe(c2.x, c2.y, 2.4, 2.5, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, cart_he, cart_rot):
				continue
			add_vignette_item.call("mine_cart", c1.x, 0.0, c1.y, cart_rot, 1.08)
			add_vignette_item.call("mine_cart", c2.x, 0.0, c2.y, cart_rot, 1.08)
			mine_depots.append(depot + nrm_out * 1.8)
			break

	# --------------------------------------------------------------------------
	# LAYER 2C: Cemetery Rows (06_tombstones) — Border/edge-anchored 2x3 / 2x2 grave grids
	# --------------------------------------------------------------------------
	var tomb_anchors: Array[Dictionary] = get_poi_anchors.call(["NGHĨA ĐỊA", "GIÁO ĐƯỜNG HUYẾT SẮC", "ĐƯỜNG MÒN U ÁM", "PHẾ THÔN"])
	var tomb_grids := 0
	var tomb_attempts := 0
	while tomb_grids < 8 and tomb_attempts < 950 and not tomb_anchors.is_empty():
		tomb_attempts += 1
		var a: Dictionary = tomb_anchors[tomb_attempts % tomb_anchors.size()]
		var cx: float = float(a.get("x", 0.0)) + rng.randf_range(-44.0, 44.0)
		var cz: float = float(a.get("z", 0.0)) + rng.randf_range(-44.0, 44.0)
		if not _is_near_border_or_edge(cx, cz, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0):
			continue
		var g_rot := atan2(float(a.get("x", 0.0)) - cx, float(a.get("z", 0.0)) - cz)
		var ux := Vector2(cos(g_rot), -sin(g_rot))
		var uz := Vector2(sin(g_rot), cos(g_rot))
		var valid_pts: Array[Vector2] = []
		for row in range(2):
			for col in range(3):
				var gx: float = cx + (float(col) - 1.0) * 3.1 * ux.x + (float(row) - 0.5) * 2.8 * uz.x
				var gz: float = cz + (float(col) - 1.0) * 3.1 * ux.y + (float(row) - 0.5) * 2.8 * uz.y
				if _is_prop_pos_safe(gx, gz, 2.0, 2.4, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
					if _is_near_border_or_edge(gx, gz, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0):
						valid_pts.append(Vector2(gx, gz))
		if valid_pts.size() >= 3:
			for pt in valid_pts:
				add_vignette_item.call("tombstones", pt.x, 0.0, pt.y, g_rot, rng.randf_range(1.10, 1.25))
			tomb_grids += 1

	# --------------------------------------------------------------------------
	# LAYER 2D: Prison Hanging Cages (05_hanging_cage) — Paired along prison/crypt walls
	# --------------------------------------------------------------------------
	var cage_pairs := 0
	for b_entry in buildings:
		if cage_pairs >= 9 or not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		var rid: int = int(b.get("region_id", 0))
		var poi_n: String = str(b.get("nearest_poi", ""))
		if rid != 0 and poi_n != "ĐỊA LAO" and poi_n != "GIÁO ĐƯỜNG HUYẾT SẮC":
			continue
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var bw: float = float(b.get("width_m", 6.0))
		var bd: float = float(b.get("depth_m", 6.0))
		var b_id: String = str(b.get("id", ""))
		var eff_fp: Vector2 = _scaled_building_bounds.get(b_id, Vector2(bw, bd))
		var eff_w: float = maxf(bw, eff_fp.x)
		var eff_d: float = maxf(bd, eff_fp.y)
		var rot_y: float = float(b.get("rot_y", 0.0))
		var c: float = cos(rot_y)
		var s: float = sin(rot_y)
		var pref_sign: float = 1.0 if (cage_pairs % 2 == 0) else -1.0
		var wall_candidates: Array[Dictionary] = [
			{"c1": Vector2(pref_sign * (eff_w * 0.5 + 1.45), -1.6), "c2": Vector2(pref_sign * (eff_w * 0.5 + 1.45), 1.4), "rot": rot_y + pref_sign * PI * 0.5},
			{"c1": Vector2(-pref_sign * (eff_w * 0.5 + 1.45), -1.6), "c2": Vector2(-pref_sign * (eff_w * 0.5 + 1.45), 1.4), "rot": rot_y - pref_sign * PI * 0.5},
			{"c1": Vector2(-1.6, eff_d * 0.5 + 1.45), "c2": Vector2(1.4, eff_d * 0.5 + 1.45), "rot": rot_y},
		]
		for wc_cand in wall_candidates:
			var lc1: Vector2 = wc_cand["c1"]
			var lc2: Vector2 = wc_cand["c2"]
			var w1 := Vector2(bx + lc1.x * c + lc1.y * s, bz - lc1.x * s + lc1.y * c)
			var w2 := Vector2(bx + lc2.x * c + lc2.y * s, bz - lc2.x * s + lc2.y * c)
			var cage_rot: float = float(wc_cand["rot"])
			var ok1 := _is_prop_pos_safe_ignore_buildings(w1.x, w1.y, 2.2, walkable_img, road_img, height_grid, placed_pts, Vector2(0.8, 0.8), cage_rot)
			var ok2 := _is_prop_pos_safe_ignore_buildings(w2.x, w2.y, 2.2, walkable_img, road_img, height_grid, placed_pts, Vector2(0.8, 0.8), cage_rot)
			if ok1 and ok2:
				add_vignette_item.call("hanging_cage", w1.x, 0.0, w1.y, cage_rot, 1.18)
				add_vignette_item.call("hanging_cage", w2.x, 0.0, w2.y, cage_rot, 1.18)
				cage_pairs += 1
				break

	# --------------------------------------------------------------------------
	# LAYER 2E: Enlarged Cliffside Magma Rocks (03_magma_rock, scale 1.85-2.75x)
	# --------------------------------------------------------------------------
	var magma_anchors: Array[Dictionary] = get_poi_anchors.call(["VỰC SÂU HOANG VU", "MỎ KHO BÁU", "ĐỊA LAO", "THẦN ĐIỆN HẮC ÁM"])
	var magma_clusters := 0
	var magma_attempts := 0
	while magma_clusters < 18 and magma_attempts < 950 and not magma_anchors.is_empty():
		magma_attempts += 1
		var a: Dictionary = magma_anchors[magma_attempts % magma_anchors.size()]
		var wx: float = float(a.get("x", 0.0)) + rng.randf_range(-56.0, 56.0)
		var wz: float = float(a.get("z", 0.0)) + rng.randf_range(-56.0, 56.0)
		# Require cliff toe / border_band nearby so magma boulders hug mountain/rock formations!
		if height_img != null and _max_mask_in_radius(height_img, wx, wz, 5.5) < 0.03:
			continue
		if not _is_near_border_or_edge(wx, wz, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0):
			continue
		if not _is_prop_pos_safe(wx, wz, 2.6, 5.5, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
			continue
		add_vignette_item.call("magma_rock", wx, 0.0, wz, rng.randf_range(0.0, TAU), rng.randf_range(2.05, 2.75))
		# Add 1-2 companion smaller boulders clustered tightly against the main magma rock
		var ang2 := rng.randf_range(0.0, TAU)
		var mx2 := wx + cos(ang2) * 2.5
		var mz2 := wz + sin(ang2) * 2.5
		if _is_near_border_or_edge(mx2, mz2, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0) and _is_prop_pos_safe(mx2, mz2, 2.4, 2.0, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
			add_vignette_item.call("magma_rock", mx2, 0.0, mz2, rng.randf_range(0.0, TAU), rng.randf_range(1.65, 2.15))
		magma_clusters += 1

	# --------------------------------------------------------------------------
	# LAYER 2F: Enlarged Ruin Rocks & Pillars (02_rocks_and_pillar, anchoring ruin/cliff borders)
	# --------------------------------------------------------------------------
	var pillar_anchors: Array[Dictionary] = get_poi_anchors.call(["DI TÍCH THẤT LẠC", "DI TÍCH TIÊN TỔ", "THẦN ĐIỆN HẮC ÁM", "GIÁO ĐƯỜNG HUYẾT SẮC", "VƯỜN HOA"])
	var pillar_clusters := 0
	var pillar_attempts := 0
	while pillar_clusters < 22 and pillar_attempts < 1100 and not pillar_anchors.is_empty():
		pillar_attempts += 1
		var a: Dictionary = pillar_anchors[pillar_attempts % pillar_anchors.size()]
		var wx: float = float(a.get("x", 0.0)) + rng.randf_range(-52.0, 52.0)
		var wz: float = float(a.get("z", 0.0)) + rng.randf_range(-52.0, 52.0)
		if not _is_near_border_or_edge(wx, wz, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0):
			continue
		if not _is_prop_pos_safe(wx, wz, 2.6, 5.8, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
			continue
		var prot := atan2(float(a.get("x", 0.0)) - wx, float(a.get("z", 0.0)) - wz) + rng.randf_range(-0.35, 0.35)
		add_vignette_item.call("rocks_pillar", wx, 0.0, wz, prot, rng.randf_range(1.70, 2.25))
		var wx2 := wx + cos(prot + PI * 0.5) * 2.8
		var wz2 := wz + sin(prot + PI * 0.5) * 2.8
		if _is_near_border_or_edge(wx2, wz2, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0) and _is_prop_pos_safe(wx2, wz2, 2.4, 2.4, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
			add_vignette_item.call("rocks_pillar", wx2, 0.0, wz2, prot + 0.25, rng.randf_range(1.45, 1.85))
		pillar_clusters += 1

	# --------------------------------------------------------------------------
	# LAYER 2G: Beast Lair Vignettes (07_beast_skeleton + surrounding large boulders)
	# --------------------------------------------------------------------------
	var skel_anchors: Array[Dictionary] = get_poi_anchors.call(["VỰC SÂU HOANG VU", "MÊ CUNG HÀI CỐT", "BỘ LẠC MAN TỘC", "THẦN ĐIỆN HẮC ÁM"])
	var lair_count := 0
	var skel_attempts := 0
	while lair_count < 8 and skel_attempts < 850 and not skel_anchors.is_empty():
		skel_attempts += 1
		var a: Dictionary = skel_anchors[skel_attempts % skel_anchors.size()]
		var wx: float = float(a.get("x", 0.0)) + rng.randf_range(-48.0, 48.0)
		var wz: float = float(a.get("z", 0.0)) + rng.randf_range(-48.0, 48.0)
		if not _is_near_border_or_edge(wx, wz, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0):
			continue
		if not _is_prop_pos_safe(wx, wz, 3.0, 9.0, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
			continue
		add_vignette_item.call("beast_skeleton", wx, 0.0, wz, rng.randf_range(0.0, TAU), rng.randf_range(1.55, 2.05))
		# Ring the skeleton with 2 large boulders/pillars so it reads as an intentional Monster Lair
		for ri in range(2):
			var bang := rng.randf_range(0.0, TAU)
			var bx_s := wx + cos(bang) * 3.6
			var bz_s := wz + sin(bang) * 3.6
			if _is_near_border_or_edge(bx_s, bz_s, walkable_img, road_img, buildings, colliders_list, 5.5, 4.0) and _is_prop_pos_safe(bx_s, bz_s, 2.2, 2.0, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts):
				var key_r := "magma_rock" if (str(a.get("name", "")) == "VỰC SÂU HOANG VU" or str(a.get("name", "")) == "THẦN ĐIỆN HẮC ÁM") else "rocks_pillar"
				add_vignette_item.call(key_r, bx_s, 0.0, bz_s, rng.randf_range(0.0, TAU), rng.randf_range(2.10, 2.75))
		lair_count += 1

	# --------------------------------------------------------------------------
	# LAYER 2H: Hero Landmarks — Runic Altar Pedestals (18) & Knight Statues (19)
	# --------------------------------------------------------------------------
	var altar_specs := [
		{"poi": "QUẢNG TRƯỜNG TRUNG TÂM", "offsets": [Vector2(-11.5, 0.0), Vector2(11.5, 0.0)], "sc": 1.38},
		{"poi": "DI TÍCH TIÊN TỔ", "offsets": [Vector2(0.0, 9.0)], "sc": 1.38},
		{"poi": "VƯỜN HOA", "offsets": [Vector2(0.0, 10.5)], "sc": 1.28},
		{"poi": "THẦN ĐIỆN HẮC ÁM", "offsets": [Vector2(-15.0, -34.0), Vector2(15.0, -34.0)], "sc": 1.45},
		{"poi": "DI TÍCH THẤT LẠC", "offsets": [Vector2(0.0, 10.0)], "sc": 1.32},
	]
	for spec in altar_specs:
		var anchors: Array[Dictionary] = get_poi_anchors.call([str(spec["poi"])])
		if anchors.is_empty():
			continue
		var a: Dictionary = anchors[0]
		var ax: float = float(a.get("x", 0.0))
		var az: float = float(a.get("z", 0.0))
		for off in spec["offsets"]:
			var pt := _find_nearest_safe_spot(ax + (off as Vector2).x, az + (off as Vector2).y, 16.0, 2.8, 3.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 2.8)
			if pt.x > -90000.0:
				var arot := atan2(ax - pt.x, az - pt.y)
				add_vignette_item.call("runic_altar", pt.x, _sample_height_at_world(pt.x, pt.y, height_grid), pt.y, arot, float(spec["sc"]))

	var statue_specs := [
		{"poi": "QUẢNG TRƯỜNG TRUNG TÂM", "pairs": [[Vector2(-14.0, -14.0), Vector2(14.0, -14.0)], [Vector2(-14.0, 14.0), Vector2(14.0, 14.0)]], "sc": 1.65},
		{"poi": "GIÁO ĐƯỜNG HUYẾT SẮC", "pairs": [[Vector2(-12.0, -28.0), Vector2(12.0, -28.0)]], "sc": 1.60},
		{"poi": "VƯỜN HOA", "pairs": [[Vector2(-8.0, -10.0), Vector2(8.0, -10.0)]], "sc": 1.48},
		{"poi": "NHÀ GIAM", "pairs": [[Vector2(-9.0, 16.0), Vector2(9.0, 16.0)]], "sc": 1.55},
		{"poi": "ĐỊA LAO", "pairs": [[Vector2(-9.0, -14.0), Vector2(9.0, -14.0)]], "sc": 1.55},
	]
	for sspec in statue_specs:
		var s_anchors: Array[Dictionary] = get_poi_anchors.call([str(sspec["poi"])])
		if s_anchors.is_empty():
			continue
		var sa: Dictionary = s_anchors[0]
		var sax: float = float(sa.get("x", 0.0))
		var saz: float = float(sa.get("z", 0.0))
		for pair in sspec["pairs"]:
			for off_v in pair:
				var pt := _find_nearest_safe_spot(sax + (off_v as Vector2).x, saz + (off_v as Vector2).y, 16.0, 2.8, 3.0, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 2.8)
				if pt.x > -90000.0:
					var srot := atan2(sax - pt.x, saz - pt.y)
					add_vignette_item.call("knight_statue", pt.x, _sample_height_at_world(pt.x, pt.y, height_grid), pt.y, srot, float(sspec["sc"]))

	# --------------------------------------------------------------------------
	# LAYER 2K: Market Counters (prop_market_counter.glb) at KHU CHỢ & 3 Mystery Shop POIs
	# --------------------------------------------------------------------------
	var market_anchors: Array[Dictionary] = get_poi_anchors.call(["KHU CHỢ", "NGHĨA ĐỊA", "TÀNG KIM TRẤN", "NHÀ GIAM"])
	var mc_half_ext := Vector2(1.25 * 1.15, 0.65 * 1.15)
	for ma in market_anchors:
		var m_name := str(ma.get("name", ""))
		var max_x := float(ma.get("x", 0.0))
		var maz := float(ma.get("z", 0.0))
		var target_cnt := 4 if m_name == "KHU CHỢ" else 2
		var placed_here := 0
		var cand_offsets := [
			Vector2(-7.5, -5.5), Vector2(7.5, -5.5), Vector2(-7.5, 6.5), Vector2(7.5, 6.5),
			Vector2(-12.0, 0.0), Vector2(12.0, 0.0), Vector2(0.0, -10.5), Vector2(0.0, 10.5),
			Vector2(-15.5, -9.0), Vector2(15.5, -9.0), Vector2(-15.5, 9.0), Vector2(15.5, 9.0),
		]
		for off_m in cand_offsets:
			if placed_here >= target_cnt:
				break
			var tx_m := max_x + (off_m as Vector2).x
			var tz_m := maz + (off_m as Vector2).y
			var pt_m := _find_nearest_safe_spot(tx_m, tz_m, 16.0, 2.8, 3.6, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.5)
			if pt_m.x <= -90000.0:
				continue
			if _is_in_building_neg_z_blind_zone(pt_m.x, pt_m.y, buildings):
				continue
			var mrot := atan2(max_x - pt_m.x, maz - pt_m.y)
			if not _is_prop_pos_safe(pt_m.x, pt_m.y, 2.8, 3.4, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.4, mc_half_ext, mrot):
				continue
			add_vignette_item.call("market_counter", pt_m.x, _sample_height_at_world(pt_m.x, pt_m.y, height_grid), pt_m.y, mrot, 1.15)
			placed_here += 1

	# --------------------------------------------------------------------------
	# LAYER 2L: Stone Planter Beds (prop_stone_planter_bed.glb, 2-surface) in urban plazas
	# --------------------------------------------------------------------------
	var planter_specs := [
		{"poi": "QUẢNG TRƯỜNG TRUNG TÂM", "pairs": [[Vector2(-10.0, -10.0), Vector2(10.0, -10.0)], [Vector2(-10.0, 10.0), Vector2(10.0, 10.0)]], "sc": 1.15},
		{"poi": "VƯỜN HOA", "pairs": [[Vector2(-6.5, -6.5), Vector2(6.5, -6.5)], [Vector2(-6.5, 6.5), Vector2(6.5, 6.5)]], "sc": 1.15},
		{"poi": "KHU NHÀ Ở", "pairs": [[Vector2(-8.0, -7.5), Vector2(8.0, -7.5)]], "sc": 1.12},
	]
	for pspec in planter_specs:
		var p_anchors: Array[Dictionary] = get_poi_anchors.call([str(pspec["poi"])])
		if p_anchors.is_empty():
			continue
		var pa: Dictionary = p_anchors[0]
		var pax := float(pa.get("x", 0.0))
		var paz := float(pa.get("z", 0.0))
		var psc := float(pspec["sc"])
		var p_he := Vector2(1.30 * psc, 1.30 * psc)
		for pair in pspec["pairs"]:
			for off_p in pair:
				var pt_p := _find_nearest_safe_spot(pax + (off_p as Vector2).x, paz + (off_p as Vector2).y, 16.0, 2.8, 3.6, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.8)
				if pt_p.x <= -90000.0:
					continue
				if _is_in_building_neg_z_blind_zone(pt_p.x, pt_p.y, buildings):
					continue
				var prot_p := atan2(pax - pt_p.x, paz - pt_p.y)
				if not _is_prop_pos_safe(pt_p.x, pt_p.y, 2.8, 3.6, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.6, p_he, prot_p):
					continue
				add_vignette_item.call("stone_planter_bed", pt_p.x, _sample_height_at_world(pt_p.x, pt_p.y, height_grid), pt_p.y, prot_p, psc)

	# --------------------------------------------------------------------------
	# LAYER 2M: Cliff Spires (prefab_cliff_spire_12m.glb) on non-walkable perimeter cliff peaks/corners
	# --------------------------------------------------------------------------
	var spire_pts: Array[Vector2] = []
	var spire_cands: Array[Vector2] = [
		Vector2(-342.0, -342.0), Vector2(342.0, -342.0), Vector2(-342.0, 342.0), Vector2(342.0, 342.0),
		Vector2(-340.0, -180.0), Vector2(-340.0, 0.0), Vector2(-340.0, 180.0),
		Vector2(340.0, -180.0), Vector2(340.0, 0.0), Vector2(340.0, 180.0),
		Vector2(-180.0, -340.0), Vector2(0.0, -340.0), Vector2(180.0, -340.0),
		Vector2(-180.0, 340.0), Vector2(0.0, 340.0), Vector2(180.0, 340.0),
	]
	for sy_g in range(-336, 337, 28):
		for sx_g in range(-336, 337, 28):
			spire_cands.append(Vector2(float(sx_g), float(sy_g)))
	for cand_sp in spire_cands:
		if spire_pts.size() >= 36:
			break
		if _is_cliff_spire_pos_safe(cand_sp.x, cand_sp.y, height_img, walkable_img, road_img, buildings, spire_pts, 36.0):
			var wy_sp := _sample_height_at_world(cand_sp.x, cand_sp.y, height_grid) - 0.35
			var sc_sp := rng.randf_range(1.05, 1.38)
			add_vignette_item.call("cliff_spire", cand_sp.x, wy_sp, cand_sp.y, rng.randf_range(0.0, TAU), sc_sp)
			spire_pts.append(cand_sp)

	# --------------------------------------------------------------------------
	# LAYER 2N: Street Lamps (street_lamp.glb) paired along urban_compound road edges
	# --------------------------------------------------------------------------
	var lamp_anchors: Array[Dictionary] = get_poi_anchors.call(["QUẢNG TRƯỜNG TRUNG TÂM", "KHU CHỢ", "KHU NHÀ Ở", "VƯỜN HOA", "GIÁO ĐƯỜNG HUYẾT SẮC"])
	if road_img != null and not road_img.is_empty():
		var lamp_pairs := 0
		var lamp_attempts := 0
		var lamp_pts: Array[Vector2] = []
		while lamp_pairs < 16 and lamp_attempts < 850 and not lamp_anchors.is_empty():
			lamp_attempts += 1
			var la: Dictionary = lamp_anchors[lamp_attempts % lamp_anchors.size()]
			var lx_s := float(la.get("x", 0.0)) + rng.randf_range(-44.0, 44.0)
			var lz_s := float(la.get("z", 0.0)) + rng.randf_range(-44.0, 44.0)
			if _sample_mask_at_world(road_img, lx_s, lz_s) < 0.35:
				continue
			var lgrad := _sample_mask_gradient(road_img, lx_s, lz_s, 2.5)
			if lgrad.length() < 0.05:
				continue
			var nrm_l := -lgrad.normalized()
			var lamp_rot := atan2(lgrad.x, lgrad.y)
			var lamp_he := Vector2(0.62, 0.30)
			for step_l: float in [2.6, 3.0, 3.4, 3.8]:
				var p_left := Vector2(lx_s, lz_s) + nrm_l * step_l
				var p_right := Vector2(lx_s, lz_s) - nrm_l * step_l
				if not _is_urban_compound_point(p_left.x, p_left.y, pois_22):
					continue
				if _is_in_building_neg_z_blind_zone(p_left.x, p_left.y, buildings):
					continue
				if not _is_prop_pos_safe(p_left.x, p_left.y, 2.2, 3.5, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, lamp_he, lamp_rot):
					continue
				var too_close_lamp := false
				for lp_prev in lamp_pts:
					if lp_prev.distance_squared_to(p_left) < 144.0:
						too_close_lamp = true
						break
				if too_close_lamp:
					continue
				add_vignette_item.call("street_lamp", p_left.x, _sample_height_at_world(p_left.x, p_left.y, height_grid), p_left.y, lamp_rot, 1.05)
				lamp_pts.append(p_left)
				if _is_urban_compound_point(p_right.x, p_right.y, pois_22) and not _is_in_building_neg_z_blind_zone(p_right.x, p_right.y, buildings):
					if _is_prop_pos_safe(p_right.x, p_right.y, 2.2, 3.5, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, lamp_he, lamp_rot + PI):
						add_vignette_item.call("street_lamp", p_right.x, _sample_height_at_world(p_right.x, p_right.y, height_grid), p_right.y, lamp_rot + PI, 1.05)
						lamp_pts.append(p_right)
				lamp_pairs += 1
				break

	# --------------------------------------------------------------------------
	# LAYER 2O: Potted Plants (potted_plants.glb) flanking urban building doorways/courtyards
	# --------------------------------------------------------------------------
	var plant_poi_set := {"VƯỜN HOA": true, "KHU NHÀ Ở": true, "QUẢNG TRƯỜNG TRUNG TÂM": true}
	var plant_he := Vector2(1.00, 0.50)
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		if str(b.get("area_style", "")) != "urban_compound":
			continue
		if not plant_poi_set.has(str(b.get("nearest_poi", ""))):
			continue
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var bw := float(b.get("width_m", 6.0))
		var bd := float(b.get("depth_m", 6.0))
		var b_id: String = str(b.get("id", ""))
		var eff_fp: Vector2 = _scaled_building_bounds.get(b_id, Vector2(bw, bd))
		var eff_w: float = maxf(bw, eff_fp.x)
		var eff_d: float = maxf(bd, eff_fp.y)
		var rot_y := float(b.get("rot_y", 0.0))
		var cb := cos(rot_y)
		var sb := sin(rot_y)
		var off_x := clampf(eff_w * 0.36, 4.4, 6.4)
		var off_z := eff_d * 0.5 + 1.15
		for sx_p: float in [-1.0, 1.0]:
			var lx_p: float = sx_p * off_x
			var wx_p: float = bx + lx_p * cb + off_z * sb
			var wz_p: float = bz - lx_p * sb + off_z * cb
			if _is_in_building_neg_z_blind_zone(wx_p, wz_p, buildings):
				continue
			if _is_prop_pos_safe(wx_p, wz_p, 0.75, 2.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.0, plant_he, rot_y):
				add_vignette_item.call("potted_plant", wx_p, _sample_height_at_world(wx_p, wz_p, height_grid), wz_p, rot_y, 1.0)

	# --------------------------------------------------------------------------
	# LAYER 2I: Carved Stone Modular Divider Walls (13, 15, 16) + Open Road Gates (14)
	# --------------------------------------------------------------------------
	var wall_batches := {"wall_a": [], "wall_b": [], "gate_closed": [], "gate_open": []}
	for i in range(colliders_list.size()):
		var entry = colliders_list[i]
		if not (entry is Dictionary):
			continue
		var c: Dictionary = entry
		if str(c.get("kind", "")) != "divider_wall":
			continue
		var cx: float = float(c.get("x", 0.0))
		var cz: float = float(c.get("z", 0.0))
		var cw: float = maxf(1.0, float(c.get("w", 4.0)))
		var cd: float = maxf(0.8, float(c.get("d", 2.0)))
		var ch: float = clampf(float(c.get("h", 3.0)), DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
		var rot_y: float = float(c.get("rot_y", 0.0))
		var y_base: float = _sample_height_at_world(cx, cz, height_grid)

		var seg_count := maxi(1, int(round(cw / 4.0)))
		var seg_len := cw / float(seg_count)
		var sx_wall := seg_len / 4.0
		var sz_wall := clampf(cd / 1.45, 1.02, 1.48)
		var cos_r: float = cos(rot_y)
		var sin_r: float = sin(rot_y)
		var mid_seg := seg_count / 2

		for k in range(seg_count):
			var lx: float = -cw * 0.5 + float(k) * seg_len
			var wx: float = cx + lx * cos_r
			var wz: float = cz - lx * sin_r
			var wx_mid: float = wx + (seg_len * 0.5) * cos_r
			var wz_mid: float = wz - (seg_len * 0.5) * sin_r
			var wy: float = _sample_height_at_world(wx, wz, height_grid)
			# Keep wall segment bottom grounded cleanly at the lower endpoint height
			wy = minf(y_base, wy)

			var near_other_wall := false
			if seg_count >= 4 and k == mid_seg and (i % 2 == 0):
				for oi in range(colliders_list.size()):
					if oi == i:
						continue
					var oe = colliders_list[oi]
					if not (oe is Dictionary):
						continue
					var oc: Dictionary = oe
					if str(oc.get("kind", "")) != "divider_wall":
						continue
					var oloc := _world_to_obb_local(wx_mid, wz_mid, float(oc.get("x", 0.0)), float(oc.get("z", 0.0)), float(oc.get("rot_y", 0.0)))
					if absf(oloc.x) <= float(oc.get("w", 2.0)) * 0.5 + 3.2 and absf(oloc.y) <= float(oc.get("d", 2.0)) * 0.5 + 3.2:
						near_other_wall = true
						break

			var use_closed_gate := (seg_count >= 4 and k == mid_seg and (i % 2 == 0) and not near_other_wall)
			if use_closed_gate:
				var sy_gate := clampf(ch / 3.16, 0.95, 1.12)
				var sz_gate := clampf(sz_wall * 0.76, 0.90, 1.32)
				var gxform := Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(Vector3(sx_wall, sy_gate, sz_gate)), Vector3(wx, wy, wz))
				(wall_batches["gate_closed"] as Array).append(gxform)
			else:
				var sy_wall := ch / 1.773
				var wxform := Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(Vector3(sx_wall, sy_wall, sz_wall)), Vector3(wx, wy, wz))
				var wk := "wall_b" if ((i + k) % 3 == 1) else "wall_a"
				(wall_batches[wk] as Array).append(wxform)

	# Bridge real facing DividerWall gaps cleanly with Open Stone Arch Gates (14_wall_gate_4m_open.glb)
	if _open_gate_specs.is_empty():
		_compute_open_gate_specs(colliders_list, buildings, height_grid)
	var open_gate_pts: Array[Vector2] = []
	for gspec in _open_gate_specs:
		var p1: Vector2 = gspec["p1"]
		var mid_pt: Vector2 = gspec["mid_pt"]
		var gap_len: float = float(gspec["gap_len"])
		var gate_rot: float = float(gspec["gate_rot"])
		var cos_g: float = cos(gate_rot)
		var sin_g: float = sin(gate_rot)
		var gh: float = float(gspec["gh"])
		var g_sz_wall: float = float(gspec["g_sz_wall"])
		var g_sz_gate: float = float(gspec["g_sz_gate"])
		var g_sy_gate: float = float(gspec["g_sy_gate"])
		var yg: float = float(gspec["yg"])

		if gap_len <= 9.8:
			var g_sx: float = gap_len / 4.0
			var xform_g := Transform3D(Basis(Vector3.UP, gate_rot) * Basis.from_scale(Vector3(g_sx, g_sy_gate, g_sz_gate)), Vector3(p1.x, yg, p1.y))
			(wall_batches["gate_open"] as Array).append(xform_g)
			var pier_w: float = 0.16 * gap_len
			var pier_fracs: Array[float] = [0.08 * gap_len, 0.92 * gap_len]
			for poff: float in pier_fracs:
				var px_p: float = p1.x + poff * cos_g
				var pz_p: float = p1.y - poff * sin_g
				var pcol := CollisionShape3D.new()
				pcol.name = "OpenGatePier_%d_%d" % [open_gate_pts.size(), int(round(poff * 10.0))]
				var pbox := BoxShape3D.new()
				pbox.size = Vector3(pier_w, gh, 1.15 * g_sz_gate)
				pcol.shape = pbox
				pcol.position = Vector3(px_p, yg + gh * 0.5, pz_p)
				pcol.rotation = Vector3(0.0, gate_rot, 0.0)
				_attach_node(open_gate_cols, pcol, owner_root)
		else:
			var gate_span: float = 9.0
			var wing_len: float = (gap_len - gate_span) * 0.5
			var g_sx_mid: float = gate_span / 4.0
			var wing_sx: float = wing_len / 4.0
			var sy_wing: float = gh / 1.773
			# Left stone wing from p1 to left pier
			var xform_wl := Transform3D(Basis(Vector3.UP, gate_rot) * Basis.from_scale(Vector3(wing_sx, sy_wing, g_sz_wall)), Vector3(p1.x, yg, p1.y))
			(wall_batches["wall_b"] as Array).append(xform_wl)
			# Center 6.2m open arch bridging the wings
			var gs_x: float = p1.x + wing_len * cos_g
			var gs_z: float = p1.y - wing_len * sin_g
			var xform_gc := Transform3D(Basis(Vector3.UP, gate_rot) * Basis.from_scale(Vector3(g_sx_mid, g_sy_gate, g_sz_gate)), Vector3(gs_x, yg, gs_z))
			(wall_batches["gate_open"] as Array).append(xform_gc)
			# Right stone wing from right pier to p2
			var rs_x: float = p1.x + (wing_len + gate_span) * cos_g
			var rs_z: float = p1.y - (wing_len + gate_span) * sin_g
			var xform_wr := Transform3D(Basis(Vector3.UP, gate_rot) * Basis.from_scale(Vector3(wing_sx, sy_wing, g_sz_wall)), Vector3(rs_x, yg, rs_z))
			(wall_batches["wall_b"] as Array).append(xform_wr)
			# Colliders for wing + pier on both sides, keeping center ~3.9m arch clear
			var wing_pier_w: float = wing_len + 0.18 * gate_span
			var wp_offsets: Array[float] = [wing_pier_w * 0.5, gap_len - wing_pier_w * 0.5]
			for woff: float in wp_offsets:
				var px_w: float = p1.x + woff * cos_g
				var pz_w: float = p1.y - woff * sin_g
				var wcol := CollisionShape3D.new()
				wcol.name = "OpenGateWingPier_%d_%d" % [open_gate_pts.size(), int(round(woff * 10.0))]
				var wbox := BoxShape3D.new()
				wbox.size = Vector3(wing_pier_w, gh, 1.15 * g_sz_wall)
				wcol.shape = wbox
				wcol.position = Vector3(px_w, yg + gh * 0.5, pz_w)
				wcol.rotation = Vector3(0.0, gate_rot, 0.0)
				_attach_node(open_gate_cols, wcol, owner_root)

		open_gate_pts.append(mid_pt)

	var wall_mm_specs := {
		"wall_a": {"file": "walls/13_wall_divider_4m_a.glb", "mm_name": "WallDividerAMultiMesh"},
		"wall_b": {"file": "walls/15_wall_divider_4m_b.glb", "mm_name": "WallDividerBMultiMesh"},
		"gate_closed": {"file": "walls/16_wall_gate_4m_closed.glb", "mm_name": "WallGateClosedMultiMesh"},
		"gate_open": {"file": "walls/14_wall_gate_4m_open.glb", "mm_name": "WallGateOpenMultiMesh"},
	}
	for wk in wall_mm_specs.keys():
		var xforms: Array = wall_batches[wk]
		if xforms.is_empty():
			continue
		var winfo: Dictionary = wall_mm_specs[wk]
		var w_ext := _extract_mesh_and_mat_from_dropin(models_dir.path_join(str(winfo["file"])))
		var w_mesh: Mesh = w_ext.get("mesh", null)
		if w_mesh == null:
			continue
		var wmmi := MultiMeshInstance3D.new()
		wmmi.name = str(winfo["mm_name"])
		var wmm := MultiMesh.new()
		wmm.mesh = w_mesh
		wmm.transform_format = MultiMesh.TRANSFORM_3D
		wmm.use_colors = false
		wmm.instance_count = xforms.size()
		var wbuf := PackedFloat32Array()
		wbuf.resize(xforms.size() * 12)
		for wi in range(xforms.size()):
			var wxf: Transform3D = xforms[wi]
			wmm.set_instance_transform(wi, wxf)
			_write_multimesh_instance_12(wbuf, wi, wxf)
		wmm.buffer = wbuf
		wmmi.multimesh = wmm
		var wmat = w_ext.get("mat", null)
		if wmat is Material:
			wmmi.material_override = wmat as Material
		_attach_node(wall_vis_root, wmmi, owner_root)

	# Modular Wall Corners (prefab_wall_corner_4m_dark.glb) ONLY at actual divider_wall bends/junctions
	var corner_ext := _extract_mesh_and_mat_from_dropin(models_dir.path_join("walls/prefab_wall_corner_4m_dark.glb"))
	var corner_mesh: Mesh = corner_ext.get("mesh", null)
	if corner_mesh != null:
		var corner_xforms: Array[Transform3D] = []
		var corner_pts: Array[Vector2] = []
		for ei in range(_wall_endpoints_cache.size()):
			var ep1: Dictionary = _wall_endpoints_cache[ei]
			var id1: int = int(ep1["id"])
			var p1: Vector2 = ep1["pos"]
			var d1: Vector2 = ep1["dir"]
			for ej in range(ei + 1, _wall_endpoints_cache.size()):
				var ep2: Dictionary = _wall_endpoints_cache[ej]
				var id2: int = int(ep2["id"])
				if id1 == id2:
					continue
				var p2: Vector2 = ep2["pos"]
				var d2: Vector2 = ep2["dir"]
				var gap_len: float = p1.distance_to(p2)
				if gap_len > 3.8:
					continue
				# Require an actual angle/bend (exclude straight colinear spans)
				if absf(d1.dot(d2)) >= 0.85:
					continue
				var mid_c := (p1 + p2) * 0.5
				var near_gate := false
				for gp in open_gate_pts:
					if gp.distance_to(mid_c) < 8.0:
						near_gate = true
						break
				if near_gate:
					continue
				var dup_corner := false
				for cp in corner_pts:
					if cp.distance_to(mid_c) < 3.0:
						dup_corner = true
						break
				if dup_corner:
					continue
				var c_rot := atan2(-d1.y, d1.x)
				if _obb_overlaps_road_mask(mid_c.x, mid_c.y, 2.0, 2.0, c_rot, road_img, 0.25):
					continue
				var ch_avg := clampf((float(ep1["h"]) + float(ep2["h"])) * 0.5, DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
				var sy_c := ch_avg / 3.95
				var sxz_c := clampf(((float(ep1["d"]) + float(ep2["d"])) * 0.5) / 2.2, 0.85, 1.0)
				var wy_c := _sample_height_at_world(mid_c.x, mid_c.y, height_grid)
				corner_xforms.append(Transform3D(Basis(Vector3.UP, c_rot) * Basis.from_scale(Vector3(sxz_c, sy_c, sxz_c)), Vector3(mid_c.x, wy_c, mid_c.y)))
				corner_pts.append(mid_c)
		if not corner_xforms.is_empty():
			var cmmi := MultiMeshInstance3D.new()
			cmmi.name = "WallCornerMultiMesh"
			var cmm := MultiMesh.new()
			cmm.mesh = corner_mesh
			cmm.transform_format = MultiMesh.TRANSFORM_3D
			cmm.use_colors = false
			cmm.instance_count = corner_xforms.size()
			var cbuf := PackedFloat32Array()
			cbuf.resize(corner_xforms.size() * 12)
			for ci in range(corner_xforms.size()):
				var cxf: Transform3D = corner_xforms[ci]
				cmm.set_instance_transform(ci, cxf)
				_write_multimesh_instance_12(cbuf, ci, cxf)
			cmm.buffer = cbuf
			cmmi.multimesh = cmm
			var cmat = corner_ext.get("mat", null)
			if cmat is Material:
				cmmi.material_override = cmat as Material
			_attach_node(wall_vis_root, cmmi, owner_root)

	# --------------------------------------------------------------------------
	# LAYER 2J: Selective Urban Courtyard Low Walls (1.25m stone + iron rail)
	# --------------------------------------------------------------------------
	var courtyard_entries: Array[Dictionary] = []
	for c_entry in colliders_list:
		if c_entry is Dictionary and str(c_entry.get("kind", "")) == "courtyard_wall":
			courtyard_entries.append(c_entry)

	if not courtyard_entries.is_empty():
		var custom_cw_ext: Dictionary = {}
		for cw_rel in ["walls/courtyard_low_wall_4m.glb", "walls/courtyard_low_wall_4m.tscn"]:
			var cand_ext := _extract_mesh_and_mat_from_dropin(models_dir.path_join(cw_rel))
			if cand_ext.get("mesh", null) is Mesh:
				custom_cw_ext = cand_ext
				break
		var custom_cw_mesh: Mesh = custom_cw_ext.get("mesh", null) as Mesh
		var cw_aabb := custom_cw_mesh.get_aabb() if custom_cw_mesh != null else AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
		var cw_mesh_center_off := Vector3(
			cw_aabb.position.x + cw_aabb.size.x * 0.5,
			cw_aabb.position.y,
			cw_aabb.position.z + cw_aabb.size.z * 0.5
		)
		var cw_base_dims := Vector3(maxf(cw_aabb.size.x, 0.25), maxf(cw_aabb.size.y, 0.25), maxf(cw_aabb.size.z, 0.15))

		var cw_segs: Array[Dictionary] = []
		for cw_d in courtyard_entries:
			var cwx: float = float(cw_d.get("x", 0.0))
			var cwz: float = float(cw_d.get("z", 0.0))
			var cww: float = maxf(0.5, float(cw_d.get("w", 4.0)))
			var cwd: float = maxf(0.25, float(cw_d.get("d", 0.5)))
			var cwh: float = maxf(0.8, float(cw_d.get("h", 1.25)))
			var cw_rot: float = float(cw_d.get("rot_y", 0.0))
			var seg_cnt := maxi(1, int(round(cww / 4.0)))
			var seg_len := cww / float(seg_cnt)
			var cos_c := cos(cw_rot)
			var sin_c := sin(cw_rot)
			for sk in range(seg_cnt):
				var lx := -cww * 0.5 + (float(sk) + 0.5) * seg_len
				var wx := cwx + lx * cos_c
				var wz := cwz - lx * sin_c
				var wy := _sample_height_at_world(wx, wz, height_grid)
				var sc_vec := Vector3(seg_len / cw_base_dims.x, cwh / cw_base_dims.y, cwd / cw_base_dims.z)
				var basis_cw := Basis(Vector3.UP, cw_rot) * Basis.from_scale(sc_vec)
				var pos_cw := Vector3(wx, wy, wz) - basis_cw * cw_mesh_center_off
				cw_segs.append({
					"xform": Transform3D(basis_cw, pos_cw),
					"col": Color(0.96, 0.94, 0.91) if (sk % 2 == 0) else Color(0.90, 0.88, 0.85),
				})

		var cw_mmi := MultiMeshInstance3D.new()
		cw_mmi.name = "CourtyardWallsMultiMesh"
		var cw_mm := MultiMesh.new()
		cw_mm.mesh = custom_cw_mesh if custom_cw_mesh != null else _create_courtyard_wall_array_mesh()
		cw_mm.transform_format = MultiMesh.TRANSFORM_3D
		cw_mm.use_colors = true
		cw_mm.instance_count = cw_segs.size()
		var cw_buf := PackedFloat32Array()
		cw_buf.resize(cw_segs.size() * 16)
		for cwi in range(cw_segs.size()):
			var seg_item: Dictionary = cw_segs[cwi]
			var xf: Transform3D = seg_item["xform"]
			var col: Color = seg_item["col"]
			cw_mm.set_instance_transform(cwi, xf)
			cw_mm.set_instance_color(cwi, col)
			_write_multimesh_instance_16(cw_buf, cwi, xf, col)
		cw_mm.buffer = cw_buf
		cw_mmi.multimesh = cw_mm
		if custom_cw_mesh != null:
			var cw_mat = custom_cw_ext.get("mat", null)
			if cw_mat is Material:
				cw_mmi.material_override = cw_mat as Material
		else:
			var cw_mat := StandardMaterial3D.new()
			cw_mat.vertex_color_use_as_albedo = true
			cw_mat.roughness = 0.78
			cw_mat.metallic = 0.08
			cw_mmi.material_override = cw_mat
		_attach_node(wall_vis_root, cw_mmi, owner_root)

	# --------------------------------------------------------------------------
	# LAYER 1A: Individual Normal Iron Chests (10_iron_chest.glb) inside scaled prefab bounds
	# --------------------------------------------------------------------------
	var chest_scene := _load_packed_scene_safe(models_dir.path_join("props/interactables/10_iron_chest.glb"))
	var chest_idx := 0
	var chest_local_pts_by_bid: Dictionary = {}
	if chest_scene != null:
		for i in range(buildings.size()):
			var b_entry = buildings[i]
			if not (b_entry is Dictionary):
				continue
			var b: Dictionary = b_entry
			var bid_str := str(b.get("id", ""))
			var b_node := b_nodes_by_id.get(bid_str, null) as Node3D
			var prefab_inst: Node3D = null
			if b_node != null:
				var pslot := b_node.get_node_or_null("PrefabSlot")
				if pslot != null and pslot.get_child_count() > 0:
					prefab_inst = pslot.get_child(0) as Node3D

			var bx: float = float(b.get("x", 0.0))
			var bz: float = float(b.get("z", 0.0))
			var bw: float = maxf(4.0, float(b.get("width_m", 6.0)))
			var bd: float = maxf(4.0, float(b.get("depth_m", 6.0)))
			var sw := bw
			var sd := bd
			if b_node != null and b_node.has_meta("scaled_footprint_xz"):
				var sfp: Vector2 = b_node.get_meta("scaled_footprint_xz")
				sw = sfp.x
				sd = sfp.y
			var rot_y: float = float(b.get("rot_y", 0.0))
			var cat: String = str(b.get("shape_category", ""))
			var rid: int = int(b.get("region_id", 0))
			var tier := "high" if (cat == "citadel_fortress" or cat == "circular_temple") else "normal"
			var desired_chests := 4 if (cat == "citadel_fortress" or cat == "circular_temple") else (2 if (cat == "rectangular_hall" or cat == "l_shaped_building") else 1)

			var local_spots := _find_building_interior_spots(prefab_inst, sw, sd, cat, i, desired_chests, 1.45, 2.8)
			var local_used: Array[Vector2] = []
			var c: float = cos(rot_y)
			var s: float = sin(rot_y)
			var y_floor := FOUNDATION_HEIGHT_M + FLOOR_THICKNESS_M
			for lp2 in local_spots:
				local_used.append(lp2)
				var wyaw: float = rot_y + atan2(-lp2.x, -lp2.y)
				var wx: float = bx + lp2.x * c + lp2.y * s
				var wz: float = bz - lp2.x * s + lp2.y * c
				var cnode := _spawn_interactable_node(
					chests_root,
					"IronChest_%03d" % chest_idx,
					chest_scene,
					Vector3(wx, y_floor, wz),
					wyaw,
					1.05,
					Vector3(1.25, 1.00, 1.02),
					owner_root,
					{
						"interactable_kind": "normal_chest",
						"loot_tier": tier,
						"region_id": rid,
						"max_hits": 4,
						"channel_sec": 1.5,
					},
					"interactable_chest"
				)
				if cnode != null:
					chest_idx += 1
			chest_local_pts_by_bid[bid_str] = local_used

	# --------------------------------------------------------------------------
	# LAYER 1D: 4 Golden Chests (12_gold_chest_closed.glb) at canonical golden_chest POIs
	# --------------------------------------------------------------------------
	var gold_chest_scene := _load_packed_scene_safe(models_dir.path_join("props/interactables/12_gold_chest_closed.glb"))
	var golden_chest_count := 0
	if gold_chest_scene != null:
		for p_entry in pois_22:
			if not (p_entry is Dictionary):
				continue
			var p: Dictionary = p_entry
			if not bool(p.get("golden_chest", false)):
				continue
			var px_g := float(p.get("x", 0.0))
			var pz_g := float(p.get("z", 0.0))
			var pt_g := Vector2(-99999.0, -99999.0)
			var g_he := Vector2(1.05, 0.80)
			if _is_prop_pos_safe(px_g, pz_g, 3.2, 3.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.8, g_he, 0.0) and not _obb_overlaps_road_mask(px_g, pz_g, g_he.x, g_he.y, 0.0, road_img, 3.0):
				pt_g = Vector2(px_g, pz_g)
			else:
				var r_search := 2.5
				while r_search <= 44.0 and pt_g.x < -90000.0:
					for k_ang in range(24):
						var ang_g := float(k_ang) * (TAU / 24.0)
						var cx_g := px_g + cos(ang_g) * r_search
						var cz_g := pz_g + sin(ang_g) * r_search
						if _is_prop_pos_safe(cx_g, cz_g, 3.2, 3.2, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.8, g_he, 0.0) and not _obb_overlaps_road_mask(cx_g, cz_g, g_he.x, g_he.y, 0.0, road_img, 3.0):
							pt_g = Vector2(cx_g, cz_g)
							break
					r_search += 2.5
			if pt_g.x <= -90000.0:
				continue
			var gy := _sample_height_at_world(pt_g.x, pt_g.y, height_grid)
			var gyaw := atan2(px_g - pt_g.x, pz_g - pt_g.y) if Vector2(px_g - pt_g.x, pz_g - pt_g.y).length() > 0.1 else 0.0
			var gnode := _spawn_interactable_node(
				golden_chests_root,
				"GoldenChest_%02d" % golden_chest_count,
				gold_chest_scene,
				Vector3(pt_g.x, gy, pt_g.y),
				gyaw,
				1.10,
				Vector3(2.00, 1.56, 1.48),
				owner_root,
				{
					"interactable_kind": "golden_chest",
					"loot_tier": "golden",
					"poi_name": str(p.get("name", "")),
					"region_id": int(p.get("region_id", 0)),
					"max_hits": 1,
					"channel_sec": 2.0,
				},
				"interactable_chest"
			)
			if gnode != null:
				placed_pts.append(pt_g)
				golden_chest_count += 1

	# --------------------------------------------------------------------------
	# LAYER 1B: Destructible Supply Clusters (08_wooden_crate + 09_wooden_barrel)
	# --------------------------------------------------------------------------
	var crate_scene := _load_packed_scene_safe(models_dir.path_join("props/interactables/08_wooden_crate.glb"))
	var barrel_scene := _load_packed_scene_safe(models_dir.path_join("props/interactables/09_wooden_barrel.glb"))
	var sc_counts := {"cluster": 0, "crate": 0, "barrel": 0}

	var spawn_supply_cluster := func(origin: Vector3, align_yaw: float, on_patio: bool) -> bool:
		if crate_scene == null or barrel_scene == null:
			return false
		var ux := Vector2(cos(align_yaw), -sin(align_yaw))
		var uz := Vector2(sin(align_yaw), cos(align_yaw))
		var p_crate := Vector2(origin.x, origin.z)
		var p_b1 := Vector2(origin.x, origin.z) + ux * 1.18
		var p_b2 := Vector2(origin.x, origin.z) + ux * 0.55 + uz * 1.12

		if on_patio:
			if not _is_prop_pos_safe_ignore_buildings(p_crate.x, p_crate.y, 1.8, walkable_img, road_img, height_grid, placed_pts, Vector2(0.60, 0.60), align_yaw):
				return false
		else:
			if not _is_prop_pos_safe(p_crate.x, p_crate.y, 0.85, 3.8, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, Vector2(0.60, 0.60), align_yaw):
				return false
		if not _is_prop_pos_safe_ignore_buildings(p_b1.x, p_b1.y, 0.5, walkable_img, road_img, height_grid, placed_pts, Vector2(0.55, 0.55), align_yaw):
			return false

		var cl_idx: int = int(sc_counts["cluster"])
		var cl_node := Node3D.new()
		cl_node.name = "SupplyCluster_%03d" % cl_idx
		cl_node.position = origin
		cl_node.rotation = Vector3(0.0, align_yaw, 0.0)
		_attach_node(clusters_root, cl_node, owner_root)

		var n1 := _spawn_interactable_node(cl_node, "Crate_%03d" % int(sc_counts["crate"]), crate_scene, Vector3(0.0, 0.0, 0.0), rng.randf_range(-0.12, 0.12), 0.90, Vector3(1.10, 1.12, 1.10), owner_root, {"interactable_kind": "wooden_crate", "max_hits": 2}, "destructible_loot")
		if n1 != null:
			sc_counts["crate"] = int(sc_counts["crate"]) + 1
		var n2 := _spawn_interactable_node(cl_node, "Barrel_%03d" % int(sc_counts["barrel"]), barrel_scene, Vector3(1.18, 0.0, 0.04), rng.randf_range(0.0, TAU), 0.92, Vector3(0.96, 1.10, 0.96), owner_root, {"interactable_kind": "wooden_barrel", "max_hits": 2}, "destructible_loot")
		if n2 != null:
			sc_counts["barrel"] = int(sc_counts["barrel"]) + 1
		if (cl_idx % 2 == 0) and _is_prop_pos_safe_ignore_buildings(p_b2.x, p_b2.y, 0.5, walkable_img, road_img, height_grid, placed_pts, Vector2(0.55, 0.55), align_yaw):
			var n3 := _spawn_interactable_node(cl_node, "Barrel_%03d" % int(sc_counts["barrel"]), barrel_scene, Vector3(0.55, 0.0, 1.12), rng.randf_range(0.0, TAU), 0.88, Vector3(0.92, 1.06, 0.92), owner_root, {"interactable_kind": "wooden_barrel", "max_hits": 2}, "destructible_loot")
			if n3 != null:
				sc_counts["barrel"] = int(sc_counts["barrel"]) + 1

		placed_pts.append(p_crate)
		placed_pts.append(p_b1)
		sc_counts["cluster"] = cl_idx + 1
		return true

	# Place neat wall-hugging supply clusters on alternating buildings (rear/side walls, clear of +Z doorways)
	for i in range(buildings.size()):
		if i % 2 != 0:
			continue
		var b: Dictionary = buildings[i]
		var bid_str := str(b.get("id", ""))
		var b_node := b_nodes_by_id.get(bid_str, null) as Node3D
		var prefab_inst: Node3D = null
		if b_node != null:
			var pslot := b_node.get_node_or_null("PrefabSlot")
			if pslot != null and pslot.get_child_count() > 0:
				prefab_inst = pslot.get_child(0) as Node3D
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var bw: float = float(b.get("width_m", 6.0))
		var bd: float = float(b.get("depth_m", 6.0))
		var sw := bw
		var sd := bd
		if b_node != null and b_node.has_meta("scaled_footprint_xz"):
			var sfp: Vector2 = b_node.get_meta("scaled_footprint_xz")
			sw = sfp.x
			sd = sfp.y
		var rot_y: float = float(b.get("rot_y", 0.0))
		var cat: String = str(b.get("shape_category", ""))
		var c: float = cos(rot_y)
		var s: float = sin(rot_y)

		var on_patio := (cat == "square_building" and bw >= 12.0)
		if on_patio:
			var chest_pts: Array = chest_local_pts_by_bid.get(bid_str, [])
			var patio_cands: Array[Vector2] = [
				Vector2(-sw * 0.24, -sd * 0.22),
				Vector2(sw * 0.14, -sd * 0.22),
				Vector2(-sw * 0.24, 0.0),
				Vector2(sw * 0.10, 0.0),
				Vector2(-sw * 0.18, -sd * 0.12),
			]
			for pcand in patio_cands:
				if prefab_inst != null:
					if not _is_local_point_inside_prefab_interior(prefab_inst, pcand, 1.15):
						continue
					if not _is_local_point_inside_prefab_interior(prefab_inst, pcand + Vector2(1.18, 0.04), 1.0):
						continue
					if not _is_local_point_inside_prefab_interior(prefab_inst, pcand + Vector2(0.55, 1.12), 1.0):
						continue
				var near_chest := false
				for ch_pt in chest_pts:
					if pcand.distance_to(ch_pt as Vector2) < 2.2:
						near_chest = true
						break
				if near_chest:
					continue
				var wx_p := bx + pcand.x * c + pcand.y * s
				var wz_p := bz - pcand.x * s + pcand.y * c
				if spawn_supply_cluster.call(Vector3(wx_p, FOUNDATION_HEIGHT_M + FLOOR_THICKNESS_M, wz_p), rot_y, true):
					break
		else:
			var lx := -bw * 0.32 if (cat != "round_hut_cluster") else -bw * 0.42
			var lz := -bd * 0.5 - 1.35
			var wx := bx + lx * c + lz * s
			var wz := bz - lx * s + lz * c
			var wy := _sample_height_at_world(wx, wz, height_grid)
			spawn_supply_cluster.call(Vector3(wx, wy, wz), rot_y, false)

	# Also place depot supply clusters right beside the Mine Carts and 10 roadside divider wall corners
	for depot in mine_depots:
		spawn_supply_cluster.call(Vector3(depot.x, 0.0, depot.y), rng.randf_range(0.0, TAU), false)

	var roadside_clusters := 0
	for c_entry in colliders_list:
		if roadside_clusters >= 12 or not (c_entry is Dictionary):
			continue
		var col_d: Dictionary = c_entry
		if str(col_d.get("kind", "")) != "divider_wall":
			continue
		var cx: float = float(col_d.get("x", 0.0))
		var cz: float = float(col_d.get("z", 0.0))
		var cd: float = float(col_d.get("d", 2.0))
		var croy: float = float(col_d.get("rot_y", 0.0))
		var wx := cx + (cd * 0.5 + 1.45) * sin(croy)
		var wz := cz + (cd * 0.5 + 1.45) * cos(croy)
		if spawn_supply_cluster.call(Vector3(wx, 0.0, wz), croy, false):
			roadside_clusters += 1

	# --------------------------------------------------------------------------
	# LAYER 1C: Destructible Wooden Barricades (17_wooden_barricade.glb)
	# --------------------------------------------------------------------------
	var barricade_scene := _load_packed_scene_safe(models_dir.path_join("props/interactables/17_wooden_barricade.glb"))
	var barricade_count := 0
	if barricade_scene != null:
		var bar_anchors: Array[Dictionary] = get_poi_anchors.call(["KHU XƯỞNG", "KHU CHỢ", "NHÀ GIAM", "TÀNG KIM TRẤN", "TRẠM GÁC", "PHẾ THÔN", "NƠI LƯU ĐÀY", "KHU NHÀ Ở", "ĐỊA LAO", "MỎ KHO BÁU"])
		var bar_pts: Array[Vector2] = []
		var bar_attempts := 0
		var bar_offsets: Array[float] = [4.9, 5.6, 6.4, 7.2, 4.3]
		var bar_half_ext := Vector2(2.24 * 1.38 * 0.5, 1.27 * 1.38 * 0.5)
		while barricade_count < 28 and bar_attempts < 2000 and not bar_anchors.is_empty():
			bar_attempts += 1
			var ba: Dictionary = bar_anchors[bar_attempts % bar_anchors.size()]
			var bx_s: float = float(ba.get("x", 0.0)) + rng.randf_range(-56.0, 56.0)
			var bz_s: float = float(ba.get("z", 0.0)) + rng.randf_range(-56.0, 56.0)
			if road_img == null or _sample_mask_at_world(road_img, bx_s, bz_s) < 0.25:
				continue
			var bgrad := _sample_mask_gradient(road_img, bx_s, bz_s, 2.5)
			if bgrad.length() < 0.03:
				continue
			var nrm_b := -bgrad.normalized()
			var b_yaw := atan2(bgrad.x, bgrad.y) + rng.randf_range(-0.22, 0.22)
			var b_pos := Vector2.ZERO
			var found_bar := false
			for step_d: float in bar_offsets:
				var cand := Vector2(bx_s, bz_s) + nrm_b * step_d
				if not _is_prop_pos_safe(cand.x, cand.y, 1.8, 3.4, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, 1.2, bar_half_ext, b_yaw):
					continue
				var too_close_bar := false
				for bp in bar_pts:
					if cand.distance_squared_to(bp) < 100.0:
						too_close_bar = true
						break
				if not too_close_bar:
					b_pos = cand
					found_bar = true
					break
			if not found_bar:
				continue
			var bnode := _spawn_interactable_node(
				barricades_root,
				"WoodenBarricade_%02d" % barricade_count,
				barricade_scene,
				Vector3(b_pos.x, _sample_height_at_world(b_pos.x, b_pos.y, height_grid), b_pos.y),
				b_yaw,
				1.38,
				Vector3(2.24, 1.37, 1.27),
				owner_root,
				{"interactable_kind": "wooden_barricade", "max_hits": 3},
				"destructible_loot"
			)
			if bnode != null:
				placed_pts.append(b_pos)
				bar_pts.append(b_pos)
				barricade_count += 1

	# --------------------------------------------------------------------------
	# Instantiate aligned Vignette MultiMeshInstance3D batches + PropColliders
	# --------------------------------------------------------------------------
	var col_idx := 0
	var total_vignette := 0
	for bkey in prop_defs.keys():
		var entries: Array = batches[bkey]
		if entries.is_empty():
			continue
		var info: Dictionary = prop_defs[bkey]
		var res_path := models_dir.path_join(str(info["file"]))
		var mesh: Mesh = null
		var override_mat: Variant = null
		if bool(info.get("multi_surface", false)):
			mesh = _extract_multi_surface_mesh(res_path)
		else:
			var extracted := _extract_mesh_and_mat_from_dropin(res_path)
			mesh = extracted.get("mesh", null)
			override_mat = extracted.get("mat", null)
		if mesh == null:
			push_warning("[MapBuilder720] Could not extract prop mesh: " + res_path)
			continue

		var mmi := MultiMeshInstance3D.new()
		mmi.name = str(info["mm_name"])
		var mm := MultiMesh.new()
		mm.mesh = mesh
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.instance_count = entries.size()

		var buf := PackedFloat32Array()
		buf.resize(entries.size() * 12)
		for idx in range(entries.size()):
			var item: Dictionary = entries[idx]
			var xf: Transform3D = item["xform"]
			mm.set_instance_transform(idx, xf)
			_write_multimesh_instance_12(buf, idx, xf)

			var csize: Vector3 = item["col_size"]
			var cpos: Vector3 = item["pos"]
			var croy: float = float(item["rot_y"])
			var col := CollisionShape3D.new()
			col.name = "%s_Col_%d" % [bkey, col_idx]
			var box := BoxShape3D.new()
			box.size = csize
			col.shape = box
			col.position = cpos + Vector3(0.0, csize.y * 0.5, 0.0)
			col.rotation = Vector3(0.0, croy, 0.0)
			_attach_node(props_col_body, col, owner_root)
			col_idx += 1

		mm.buffer = buf
		mmi.multimesh = mm
		if override_mat is Material and not bool(info.get("multi_surface", false)):
			mmi.material_override = override_mat as Material
		_attach_node(props_root, mmi, owner_root)
		total_vignette += entries.size()

	print("[MapBuilder720] Placed %d vignette props, %d modular walls/gates, %d NormalChests, %d GoldenChests, %d SupplyClusters (crates=%d, barrels=%d), %d Barricades." % [
		total_vignette,
		(wall_batches["wall_a"] as Array).size() + (wall_batches["wall_b"] as Array).size() + (wall_batches["gate_closed"] as Array).size() + (wall_batches["gate_open"] as Array).size(),
		chest_idx,
		golden_chest_count,
		int(sc_counts["cluster"]),
		int(sc_counts["crate"]),
		int(sc_counts["barrel"]),
		barricade_count
	])
	_stealth_bushes_cache.clear()

func _find_nearest_safe_spot(
	tx: float,
	tz: float,
	max_search_r: float,
	wall_pad: float,
	spacing_m: float,
	buildings: Array,
	colliders_list: Array,
	walkable_img: Image,
	road_img: Image,
	height_grid: PackedFloat32Array,
	placed_pts: Array[Vector2],
	obs_pad: float = 1.2
) -> Vector2:
	if _is_prop_pos_safe(tx, tz, wall_pad, spacing_m, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, obs_pad):
		return Vector2(tx, tz)
	var step := 2.5
	var r := step
	while r <= max_search_r:
		for k in range(12):
			var ang := float(k) * (TAU / 12.0)
			var cx := tx + cos(ang) * r
			var cz := tz + sin(ang) * r
			if _is_prop_pos_safe(cx, cz, wall_pad, spacing_m, buildings, colliders_list, walkable_img, road_img, height_grid, placed_pts, obs_pad):
				return Vector2(cx, cz)
		r += step
	return Vector2(-99999.0, -99999.0)

func _spawn_interactable_node(
	parent: Node,
	node_name: String,
	scene: PackedScene,
	pos: Vector3,
	yaw: float,
	uniform_scale: float,
	col_size: Vector3,
	owner_root: Node,
	metas: Dictionary,
	group_name: String
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation = Vector3(0.0, yaw, 0.0)
	for k in metas.keys():
		body.set_meta(str(k), metas[k])
	body.add_to_group(group_name, true)
	_attach_node(parent, body, owner_root)

	var inst := scene.instantiate()
	if inst != null:
		inst.name = "Model"
		if inst is Node3D:
			(inst as Node3D).scale = Vector3(uniform_scale, uniform_scale, uniform_scale)
		_attach_node(body, inst, owner_root)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = col_size * uniform_scale
	col.shape = box
	col.position = Vector3(0.0, col_size.y * uniform_scale * 0.5, 0.0)
	_attach_node(body, col, owner_root)
	return body

func _load_packed_scene_safe(res_path: String) -> PackedScene:
	if not ResourceLoader.exists(res_path):
		return null
	var loaded = ResourceLoader.load(res_path)
	if loaded is PackedScene:
		return loaded as PackedScene
	return null

func _sample_mask_at_world(img: Image, wx: float, wz: float) -> float:
	if img == null or img.is_empty():
		return 0.0
	var px := clampi(int(round(((wx + HALF_WORLD_M) / WORLD_SIZE_M) * float(img.get_width() - 1))), 0, img.get_width() - 1)
	var py := clampi(int(round(((wz + HALF_WORLD_M) / WORLD_SIZE_M) * float(img.get_height() - 1))), 0, img.get_height() - 1)
	return img.get_pixel(px, py).r

func _sample_mask_gradient(img: Image, wx: float, wz: float, step_m: float) -> Vector2:
	var gx := _sample_mask_at_world(img, wx + step_m, wz) - _sample_mask_at_world(img, wx - step_m, wz)
	var gz := _sample_mask_at_world(img, wx, wz + step_m) - _sample_mask_at_world(img, wx, wz - step_m)
	return Vector2(gx, gz)

func _max_mask_in_radius(img: Image, wx: float, wz: float, r_m: float) -> float:
	var best := 0.0
	for off in [Vector2.ZERO, Vector2(r_m, 0.0), Vector2(-r_m, 0.0), Vector2(0.0, r_m), Vector2(0.0, -r_m)]:
		best = maxf(best, _sample_mask_at_world(img, wx + off.x, wz + off.y))
	return best

func _is_near_border_or_edge(
	wx: float,
	wz: float,
	walkable_img: Image,
	road_img: Image,
	buildings: Array,
	colliders_list: Array,
	border_r: float = 5.5,
	road_r: float = 4.0
) -> bool:
	if walkable_img != null and not walkable_img.is_empty():
		for ang_i in range(8):
			var ang := float(ang_i) * (TAU / 8.0)
			if _sample_mask_at_world(walkable_img, wx + cos(ang) * border_r, wz + sin(ang) * border_r) < 0.35:
				return true
			if _sample_mask_at_world(walkable_img, wx + cos(ang) * (border_r * 0.55), wz + sin(ang) * (border_r * 0.55)) < 0.35:
				return true
	if road_img != null and not road_img.is_empty():
		if _max_mask_in_radius(road_img, wx, wz, road_r) >= 0.35:
			return true
	for b_entry in buildings:
		if b_entry is Dictionary:
			var b: Dictionary = b_entry
			var bx := float(b.get("x", 0.0))
			var bz := float(b.get("z", 0.0))
			var hw := float(b.get("width_m", 4.0)) * 0.5 + border_r
			var hd := float(b.get("depth_m", 4.0)) * 0.5 + border_r
			var loc := _world_to_obb_local(wx, wz, bx, bz, float(b.get("rot_y", 0.0)))
			if absf(loc.x) <= hw and absf(loc.y) <= hd:
				return true
	for c_entry in colliders_list:
		if c_entry is Dictionary:
			var c: Dictionary = c_entry
			var ck := str(c.get("kind", ""))
			if ck == "divider_wall" or ck == "courtyard_wall" or ck == "neg_z_occluder":
				var cx := float(c.get("x", 0.0))
				var cz := float(c.get("z", 0.0))
				var cw := float(c.get("w", 2.0)) * 0.5 + border_r
				var cd := float(c.get("d", 2.0)) * 0.5 + border_r
				var cloc := _world_to_obb_local(wx, wz, cx, cz, float(c.get("rot_y", 0.0)))
				if absf(cloc.x) <= cw and absf(cloc.y) <= cd:
					return true
	return false

func _write_multimesh_instance_12(buf: PackedFloat32Array, idx: int, xform: Transform3D) -> void:
	var base := idx * 12
	var b := xform.basis
	var o := xform.origin
	buf[base] = b.x.x
	buf[base + 1] = b.y.x
	buf[base + 2] = b.z.x
	buf[base + 3] = o.x
	buf[base + 4] = b.x.y
	buf[base + 5] = b.y.y
	buf[base + 6] = b.z.y
	buf[base + 7] = o.y
	buf[base + 8] = b.x.z
	buf[base + 9] = b.y.z
	buf[base + 10] = b.z.z
	buf[base + 11] = o.z

func _obb_overlaps_road_mask(
	cx: float,
	cz: float,
	hw: float,
	hd: float,
	rot_y: float,
	road_img: Image,
	pad_m: float = 0.75
) -> bool:
	if road_img == null or road_img.is_empty():
		return false
	var rw := road_img.get_width()
	var rh := road_img.get_height()
	var e_hw := hw + pad_m
	var e_hd := hd + pad_m
	var c := cos(rot_y)
	var s := sin(rot_y)
	var ex := e_hw * absf(c) + e_hd * absf(s)
	var ez := e_hw * absf(s) + e_hd * absf(c)
	var px0 := clampi(int(floor(((cx - ex) / WORLD_SIZE_M + 0.5) * float(rw))) - 1, 0, rw - 1)
	var px1 := clampi(int(ceil(((cx + ex) / WORLD_SIZE_M + 0.5) * float(rw))) + 1, 0, rw - 1)
	var py0 := clampi(int(floor(((cz - ez) / WORLD_SIZE_M + 0.5) * float(rh))) - 1, 0, rh - 1)
	var py1 := clampi(int(ceil(((cz + ez) / WORLD_SIZE_M + 0.5) * float(rh))) + 1, 0, rh - 1)
	for py in range(py0, py1 + 1):
		var wz := (float(py) / float(rh) - 0.5) * WORLD_SIZE_M
		for px in range(px0, px1 + 1):
			if road_img.get_pixel(px, py).r > 0.14:
				var wx := (float(px) / float(rw) - 0.5) * WORLD_SIZE_M
				var loc := _world_to_obb_local(wx, wz, cx, cz, rot_y)
				if absf(loc.x) <= e_hw and absf(loc.y) <= e_hd:
					return true
	return false

func _is_prop_pos_safe(
	wx: float,
	wz: float,
	wall_pad: float,
	spacing_m: float,
	buildings: Array,
	colliders_list: Array,
	walkable_img: Image,
	road_img: Image,
	height_grid: PackedFloat32Array,
	placed_pts: Array[Vector2],
	obs_pad: float = 1.2,
	half_extents: Vector2 = Vector2(1.65, 1.65),
	prop_rot_y: float = 0.0
) -> bool:
	if absf(wx) > HALF_WORLD_M - 16.0 or absf(wz) > HALF_WORLD_M - 16.0:
		return false
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var raw_w: float = float(b.get("width_m", 4.0))
		var raw_d: float = float(b.get("depth_m", 4.0))
		var b_id: String = str(b.get("id", ""))
		var eff_fp: Vector2 = _scaled_building_bounds.get(b_id, Vector2(raw_w, raw_d))
		var hw: float = maxf(raw_w, eff_fp.x) * 0.5
		var hd: float = maxf(raw_d, eff_fp.y) * 0.5
		var rot_y: float = float(b.get("rot_y", 0.0))
		var local := _world_to_obb_local(wx, wz, bx, bz, rot_y)
		if absf(local.x) <= hw + wall_pad and absf(local.y) <= hd + wall_pad:
			return false
		# Also protect the front +Z doorway approach zone
		if absf(local.x) <= 2.4 and local.y >= hd and local.y <= hd + 4.2:
			return false
	for c_entry in colliders_list:
		if not (c_entry is Dictionary):
			continue
		var c: Dictionary = c_entry
		var cx: float = float(c.get("x", 0.0))
		var cz: float = float(c.get("z", 0.0))
		var cw: float = float(c.get("w", 2.0)) * 0.5 + obs_pad
		var cd: float = float(c.get("d", 2.0)) * 0.5 + obs_pad
		var croy: float = float(c.get("rot_y", 0.0))
		var clocal := _world_to_obb_local(wx, wz, cx, cz, croy)
		if absf(clocal.x) <= cw and absf(clocal.y) <= cd:
			return false
	return _is_prop_pos_safe_ignore_buildings(wx, wz, spacing_m, walkable_img, road_img, height_grid, placed_pts, half_extents, prop_rot_y)

func _is_prop_pos_safe_ignore_buildings(
	wx: float,
	wz: float,
	spacing_m: float,
	walkable_img: Image,
	road_img: Image,
	height_grid: PackedFloat32Array,
	placed_pts: Array[Vector2],
	half_extents: Vector2 = Vector2(1.65, 1.65),
	prop_rot_y: float = 0.0
) -> bool:
	if absf(wx) > HALF_WORLD_M - 12.0 or absf(wz) > HALF_WORLD_M - 12.0:
		return false
	if absf(_sample_height_at_world(wx, wz, height_grid)) > 0.20:
		return false
	if walkable_img != null and not walkable_img.is_empty():
		var w_px := clampi(int(round(((wx + HALF_WORLD_M) / WORLD_SIZE_M) * float(walkable_img.get_width() - 1))), 0, walkable_img.get_width() - 1)
		var w_py := clampi(int(round(((wz + HALF_WORLD_M) / WORLD_SIZE_M) * float(walkable_img.get_height() - 1))), 0, walkable_img.get_height() - 1)
		if walkable_img.get_pixel(w_px, w_py).r < 0.72:
			return false
	if _obb_overlaps_road_mask(wx, wz, half_extents.x, half_extents.y, prop_rot_y, road_img, 0.75):
		return false
	if _overlaps_stealth_bush(wx, wz, half_extents, prop_rot_y, 0.85):
		return false
	if _overlaps_open_gate(wx, wz, half_extents, prop_rot_y, 4.5):
		return false
	if _overlaps_any_doorway(wx, wz, half_extents, prop_rot_y, 3.5):
		return false
	var min_sq := spacing_m * spacing_m
	var pos2 := Vector2(wx, wz)
	for p in placed_pts:
		if pos2.distance_squared_to(p) < min_sq:
			return false
	return true

func _overlaps_stealth_bush(
	wx: float,
	wz: float,
	half_extents: Vector2,
	prop_rot_y: float,
	margin_m: float = 0.85
) -> bool:
	for sb in _stealth_bushes_cache:
		var br := sb.z + margin_m
		var loc := _world_to_obb_local(sb.x, sb.y, wx, wz, prop_rot_y)
		var qx := clampf(loc.x, -half_extents.x, half_extents.x)
		var qz := clampf(loc.y, -half_extents.y, half_extents.y)
		var dx := loc.x - qx
		var dz := loc.y - qz
		if dx * dx + dz * dz <= br * br:
			return true
	return false

func _compute_open_gate_specs(colliders_list: Array, buildings: Array, height_grid: PackedFloat32Array) -> void:
	_open_gate_specs.clear()
	_open_gate_centers.clear()
	_wall_endpoints_cache.clear()
	var wall_endpoints: Array[Dictionary] = _wall_endpoints_cache
	for wi_e in range(colliders_list.size()):
		var we = colliders_list[wi_e]
		if not (we is Dictionary):
			continue
		var wc: Dictionary = we
		if str(wc.get("kind", "")) != "divider_wall":
			continue
		var wcx: float = float(wc.get("x", 0.0))
		var wcz: float = float(wc.get("z", 0.0))
		var wcw: float = maxf(1.0, float(wc.get("w", 4.0)))
		var wcd: float = maxf(0.8, float(wc.get("d", 2.0)))
		var wch: float = clampf(float(wc.get("h", 3.0)), DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
		var wry: float = float(wc.get("rot_y", 0.0))
		var wdir := Vector2(cos(wry), -sin(wry))
		wall_endpoints.append({"id": wi_e, "pos": Vector2(wcx, wcz) - wdir * (0.5 * wcw), "dir": -wdir, "h": wch, "d": wcd})
		wall_endpoints.append({"id": wi_e, "pos": Vector2(wcx, wcz) + wdir * (0.5 * wcw), "dir": wdir, "h": wch, "d": wcd})

	for ei in range(wall_endpoints.size()):
		var ep1: Dictionary = wall_endpoints[ei]
		var id1: int = int(ep1["id"])
		var p1: Vector2 = ep1["pos"]
		var d1: Vector2 = ep1["dir"]
		for ej in range(ei + 1, wall_endpoints.size()):
			var ep2: Dictionary = wall_endpoints[ej]
			var id2: int = int(ep2["id"])
			if id1 == id2:
				continue
			var p2: Vector2 = ep2["pos"]
			var d2: Vector2 = ep2["dir"]
			var gap_len: float = p1.distance_to(p2)
			if gap_len < 4.5 or gap_len > 15.0:
				continue
			var gap_dir: Vector2 = (p2 - p1) / gap_len
			if d1.dot(gap_dir) < 0.65 or d2.dot(-gap_dir) < 0.65:
				continue
			var lat_off: float = absf(-d1.y * (p2.x - p1.x) + d1.x * (p2.y - p1.y))
			if lat_off > 2.6:
				continue
			var mid_pt: Vector2 = (p1 + p2) * 0.5
			if absf(_sample_height_at_world(mid_pt.x, mid_pt.y, height_grid)) > 0.25:
				continue
			var too_close_gate := false
			for gp in _open_gate_centers:
				if gp.distance_to(mid_pt) < 18.0:
					too_close_gate = true
					break
			if too_close_gate:
				continue
			var inside_bldg := false
			for b_entry in buildings:
				if b_entry is Dictionary:
					var bd_c: Dictionary = b_entry
					if _point_in_building_obb(mid_pt.x, mid_pt.y, float(bd_c.get("x", 0.0)), float(bd_c.get("z", 0.0)), float(bd_c.get("width_m", 4.0)) * 0.5, float(bd_c.get("depth_m", 4.0)) * 0.5, float(bd_c.get("rot_y", 0.0)), 2.2):
						inside_bldg = true
						break
			if inside_bldg:
				continue
			var blocked_obs := false
			for ci_o in range(colliders_list.size()):
				if ci_o == id1 or ci_o == id2:
					continue
				var coe = colliders_list[ci_o]
				if coe is Dictionary:
					var coc: Dictionary = coe
					var cloc := _world_to_obb_local(mid_pt.x, mid_pt.y, float(coc.get("x", 0.0)), float(coc.get("z", 0.0)), float(coc.get("rot_y", 0.0)))
					if absf(cloc.x) <= float(coc.get("w", 2.0)) * 0.5 + 1.8 and absf(cloc.y) <= float(coc.get("d", 2.0)) * 0.5 + 1.8:
						blocked_obs = true
						break
			if blocked_obs:
				continue

			var gate_rot: float = atan2(-gap_dir.y, gap_dir.x)
			var gh: float = clampf((float(ep1["h"]) + float(ep2["h"])) * 0.5, DIVIDER_WALL_MIN_H, DIVIDER_WALL_MAX_H)
			var gd_avg: float = (float(ep1["d"]) + float(ep2["d"])) * 0.5
			var g_sz_wall: float = clampf(gd_avg / 1.45, 1.02, 1.48)
			var g_sz_gate: float = clampf(g_sz_wall * 0.82, 0.92, 1.28)
			var g_sy_gate: float = clampf(gh / 2.85, 1.02, 1.22)
			var yg: float = minf(_sample_height_at_world(p1.x, p1.y, height_grid), _sample_height_at_world(p2.x, p2.y, height_grid))
			var perp := Vector2(-gap_dir.y, gap_dir.x)
			_open_gate_specs.append({
				"p1": p1,
				"p2": p2,
				"mid_pt": mid_pt,
				"perp": perp,
				"gap_len": gap_len,
				"gate_rot": gate_rot,
				"gh": gh,
				"g_sz_wall": g_sz_wall,
				"g_sz_gate": g_sz_gate,
				"g_sy_gate": g_sy_gate,
				"yg": yg,
			})
			_open_gate_centers.append(mid_pt)

func _register_building_doorway_exclusions(b_node: Node3D, inst: Node3D, poi_id: String) -> void:
	if b_node == null or inst == null:
		return
	var slot_xf: Transform3D = Transform3D.IDENTITY
	var pnode := inst.get_parent()
	if pnode is Node3D and pnode != b_node:
		slot_xf = (pnode as Node3D).transform
	var base_xf: Transform3D = b_node.transform * slot_xf * inst.transform
	var found_pivots: Array[Vector3] = []
	_collect_doorway_world_positions(inst, base_xf, found_pivots)
	var b_center := Vector2(b_node.position.x, b_node.position.z)
	var b_rot := b_node.rotation.y
	var fwd_fallback := Vector2(sin(b_rot), cos(b_rot))
	for wp in found_pivots:
		var door_xz := Vector2(wp.x, wp.z)
		var out_dir := door_xz - b_center
		if out_dir.length() > 0.25:
			out_dir = out_dir.normalized()
		else:
			out_dir = fwd_fallback
		_doorway_exclusions.append({
			"pos": door_xz,
			"out_dir": out_dir,
			"building_id": poi_id,
		})

func _collect_doorway_world_positions(node: Node, acc_xf: Transform3D, out_pts: Array[Vector3]) -> void:
	var nname: String = node.name
	var is_pivot := nname.begins_with("DoorPivot") or nname.begins_with("GatePivot")
	var is_door_leaf := (nname == "Door_L" or nname == "Door_R" or nname == "Door_Main")
	if is_pivot or is_door_leaf:
		out_pts.append(acc_xf.origin)
		if is_pivot:
			return
	for child in node.get_children():
		var cxf: Transform3D = acc_xf
		if child is Node3D:
			cxf = acc_xf * (child as Node3D).transform
		_collect_doorway_world_positions(child, cxf, out_pts)

func _overlaps_open_gate(
	wx: float,
	wz: float,
	half_extents: Vector2,
	prop_rot_y: float,
	clearance_m: float = 4.5
) -> bool:
	for gs in _open_gate_specs:
		var mid_pt: Vector2 = gs["mid_pt"]
		var perp: Vector2 = gs["perp"]
		var loc := _world_to_obb_local(mid_pt.x, mid_pt.y, wx, wz, prop_rot_y)
		var qx := clampf(loc.x, -half_extents.x, half_extents.x)
		var qz := clampf(loc.y, -half_extents.y, half_extents.y)
		var dx := loc.x - qx
		var dz := loc.y - qz
		if dx * dx + dz * dz <= clearance_m * clearance_m:
			return true
		var approach_r: float = maxf(2.6, clearance_m - 1.1)
		for sgn: float in [-1.0, 1.0]:
			var ap := mid_pt + perp * (sgn * 2.4)
			var aloc := _world_to_obb_local(ap.x, ap.y, wx, wz, prop_rot_y)
			var aqx := clampf(aloc.x, -half_extents.x, half_extents.x)
			var aqz := clampf(aloc.y, -half_extents.y, half_extents.y)
			var adx := aloc.x - aqx
			var adz := aloc.y - aqz
			if adx * adx + adz * adz <= approach_r * approach_r:
				return true
	return false

func _overlaps_any_doorway(
	wx: float,
	wz: float,
	half_extents: Vector2,
	prop_rot_y: float,
	clearance_m: float = 3.5
) -> bool:
	for de in _doorway_exclusions:
		var dpos: Vector2 = de["pos"]
		var dout: Vector2 = de["out_dir"]
		var loc := _world_to_obb_local(dpos.x, dpos.y, wx, wz, prop_rot_y)
		var qx := clampf(loc.x, -half_extents.x, half_extents.x)
		var qz := clampf(loc.y, -half_extents.y, half_extents.y)
		var dx := loc.x - qx
		var dz := loc.y - qz
		if dx * dx + dz * dz <= clearance_m * clearance_m:
			return true
		var approach_pt := dpos + dout * 1.8
		var approach_r: float = maxf(2.6, clearance_m - 0.5)
		var aloc := _world_to_obb_local(approach_pt.x, approach_pt.y, wx, wz, prop_rot_y)
		var aqx := clampf(aloc.x, -half_extents.x, half_extents.x)
		var aqz := clampf(aloc.y, -half_extents.y, half_extents.y)
		var adx := aloc.x - aqx
		var adz := aloc.y - aqz
		if adx * adx + adz * adz <= approach_r * approach_r:
			return true
	return false

func _scatter_point_blocked(wx: float, wz: float, radius_m: float) -> bool:
	var he := Vector2(radius_m, radius_m)
	if _overlaps_open_gate(wx, wz, he, 0.0, 4.5):
		return true
	if _overlaps_any_doorway(wx, wz, he, 0.0, 3.5):
		return true
	return false

func _nudge_scatter_point_clear(
	wx: float,
	wz: float,
	radius_m: float,
	buildings: Array,
	road_img: Image,
	height_grid: PackedFloat32Array
) -> Vector2:
	var he := Vector2(radius_m, radius_m)
	for step_r: float in [4.0, 5.5, 7.0, 8.5, 10.5, 13.0, 16.0]:
		for ai in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var nx: float = wx + cos(ang) * step_r
			var nz: float = wz + sin(ang) * step_r
			if absf(nx) > HALF_WORLD_M - 14.0 or absf(nz) > HALF_WORLD_M - 14.0:
				continue
			if absf(_sample_height_at_world(nx, nz, height_grid)) > 0.25:
				continue
			if _scatter_point_blocked(nx, nz, radius_m):
				continue
			if road_img != null and not road_img.is_empty():
				if _obb_overlaps_road_mask(nx, nz, radius_m, radius_m, 0.0, road_img, 0.75):
					continue
			if _overlaps_stealth_bush(nx, nz, he, 0.0, 0.5):
				continue
			var inside_bldg := false
			for b_entry in buildings:
				if not (b_entry is Dictionary):
					continue
				var b: Dictionary = b_entry
				var b_id: String = str(b.get("id", ""))
				var raw_w: float = float(b.get("width_m", 4.0))
				var raw_d: float = float(b.get("depth_m", 4.0))
				var eff_fp: Vector2 = _scaled_building_bounds.get(b_id, Vector2(raw_w, raw_d))
				var hw: float = maxf(raw_w, eff_fp.x) * 0.5
				var hd: float = maxf(raw_d, eff_fp.y) * 0.5
				if _point_in_building_obb(nx, nz, float(b.get("x", 0.0)), float(b.get("z", 0.0)), hw, hd, float(b.get("rot_y", 0.0)), radius_m + 1.5):
					inside_bldg = true
					break
			if inside_bldg:
				continue
			return Vector2(nx, nz)
	return Vector2(wx, wz)

func _extract_mesh_and_mat_from_dropin(res_path: String) -> Dictionary:
	if not ResourceLoader.exists(res_path):
		return {}
	var loaded = ResourceLoader.load(res_path)
	if loaded is Mesh:
		return {"mesh": loaded as Mesh, "mat": null}
	if loaded is PackedScene:
		var inst := (loaded as PackedScene).instantiate()
		if inst != null:
			var mi := _find_first_mesh_instance_in_tree(inst)
			var res := {}
			if mi != null and mi.mesh != null:
				var mat = mi.material_override
				if mat == null and mi.mesh.get_surface_count() > 0:
					mat = mi.get_surface_override_material(0)
				res = {"mesh": mi.mesh, "mat": mat}
			inst.free()
			return res
	return {}

func _find_first_mesh_instance_in_tree(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_first_mesh_instance_in_tree(child)
		if found != null:
			return found
	return null

func _subtree_has_collision_body(node: Node) -> bool:
	if node is CollisionObject3D:
		return true
	for child in node.get_children():
		if _subtree_has_collision_body(child):
			return true
	return false

func _tag_glb_roof_nodes(node: Node) -> void:
	var n_low := node.name.to_lower()
	if n_low == "roof" or n_low.ends_with("_roof") or n_low.begins_with("roof_"):
		node.add_to_group("building_roof", true)
	for child in node.get_children():
		_tag_glb_roof_nodes(child)

func _retag_all_prefab_roofs() -> void:
	var pois_node := get_node_or_null("POIs")
	if pois_node == null:
		return
	for region_node in pois_node.get_children():
		for b_node in region_node.get_children():
			var slot := b_node.get_node_or_null("PrefabSlot")
			if slot != null and slot.get_child_count() > 0:
				var ph_roof := b_node.get_node_or_null("Roof")
				if ph_roof != null and ph_roof.is_in_group("building_roof"):
					ph_roof.remove_from_group("building_roof")
				_tag_glb_roof_nodes(slot)

func _build_poi_labels(owner_root: Node, pois_22: Array) -> void:
	var labels_root := Node3D.new()
	labels_root.name = "POILabels"
	_attach_node(self, labels_root, owner_root)

	for i in range(pois_22.size()):
		var p_entry = pois_22[i]
		if not (p_entry is Dictionary):
			continue
		var p: Dictionary = p_entry
		var poi_name: String = str(p.get("name", "POI_%d" % i))
		var shop_idx: int = int(p.get("mystery_shop", 0))
		var has_chest: bool = bool(p.get("golden_chest", false))
		var is_temple: bool = bool(p.get("is_circular_temple", false))

		var tag := ""
		if shop_idx > 0:
			tag = "\n[LỀU THẦN BÍ #%d]" % shop_idx
		elif has_chest:
			tag = "\n[HÒM HOÀNG KIM]"

		var lbl := Label3D.new()
		lbl.name = "POI_%02d_%s" % [i, _sanitize_node_name(poi_name)]
		lbl.text = poi_name + tag
		lbl.pixel_size = 0.038
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.outline_size = 6
		lbl.outline_modulate = Color(0.05, 0.05, 0.07, 0.92)
		if shop_idx > 0:
			lbl.modulate = Color(0.45, 0.95, 1.0)
		elif has_chest:
			lbl.modulate = Color(1.0, 0.86, 0.30)
		elif is_temple:
			lbl.modulate = Color(0.95, 0.55, 0.85)
		else:
			lbl.modulate = Color(0.94, 0.91, 0.82)
		lbl.position = Vector3(float(p.get("x", 0.0)), 12.5, float(p.get("z", 0.0)))
		_attach_node(labels_root, lbl, owner_root)

func _get_building_dimensions(shape_category: String) -> Vector2:
	match shape_category:
		"square_building", "round_hut_cluster":
			return Vector2(3.8, 2.2)
		"rectangular_hall", "l_shaped_building":
			return Vector2(4.0, 2.5)
		"citadel_fortress", "circular_temple":
			return Vector2(6.0, 4.5)
		_:
			return Vector2(4.0, 2.5)

func _get_divider_wall_material() -> StandardMaterial3D:
	if _cached_divider_wall_material != null:
		return _cached_divider_wall_material
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.35, 0.30)
	mat.roughness = 0.86
	mat.metallic = 0.03
	_cached_divider_wall_material = mat
	return mat

func _get_foundation_material(region_id: int) -> StandardMaterial3D:
	if _cached_foundation_materials.has(region_id):
		return _cached_foundation_materials[region_id]
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.88
	mat.metallic = 0.03
	match region_id:
		0:
			mat.albedo_color = Color(0.24, 0.30, 0.27)
		1:
			mat.albedo_color = Color(0.24, 0.32, 0.31)
		2:
			mat.albedo_color = Color(0.33, 0.30, 0.25)
		3:
			mat.albedo_color = Color(0.31, 0.23, 0.23)
		4:
			mat.albedo_color = Color(0.36, 0.30, 0.22)
		5:
			mat.albedo_color = Color(0.26, 0.23, 0.31)
		_:
			mat.albedo_color = Color(0.30, 0.28, 0.24)
	_cached_foundation_materials[region_id] = mat
	return mat

func _get_floor_material(shape_category: String, region_id: int) -> Material:
	var floor_style := 1
	if shape_category == "citadel_fortress" or shape_category == "circular_temple":
		floor_style = 2
	elif shape_category == "round_hut_cluster" or (shape_category == "square_building" and (region_id == 0 or region_id == 4)):
		floor_style = 0

	var key := "%d_%d" % [floor_style, region_id]
	if _cached_floor_materials.has(key):
		return _cached_floor_materials[key]

	var shader := load("res://shaders/buildings/building_floor_720.gdshader") as Shader
	if shader == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.30, 0.28, 0.25)
		fallback.roughness = 0.80
		_cached_floor_materials[key] = fallback
		return fallback

	var primary := Color(0.32, 0.30, 0.28)
	var accent := Color(0.23, 0.21, 0.20)
	if floor_style == 0:
		# Timber planks tinted slightly per biome
		primary = Color(0.37, 0.28, 0.19) if region_id != 0 else Color(0.30, 0.25, 0.20)
		accent = Color(0.25, 0.18, 0.12)
	elif floor_style == 1:
		# Carved stone flagstones matched to Solmourne region stone
		match region_id:
			0:
				primary = Color(0.27, 0.30, 0.29)
				accent = Color(0.19, 0.22, 0.21)
			1:
				primary = Color(0.28, 0.34, 0.33)
				accent = Color(0.20, 0.25, 0.25)
			2:
				primary = Color(0.36, 0.34, 0.31)
				accent = Color(0.27, 0.25, 0.22)
			3:
				primary = Color(0.33, 0.24, 0.25)
				accent = Color(0.23, 0.16, 0.17)
			4:
				primary = Color(0.39, 0.33, 0.24)
				accent = Color(0.29, 0.24, 0.17)
			5:
				primary = Color(0.28, 0.26, 0.34)
				accent = Color(0.20, 0.18, 0.25)
	else:
		# Sanctuary / Citadel ceremonial diamond stone tiles
		if region_id == 5:
			primary = Color(0.34, 0.30, 0.42)
			accent = Color(0.21, 0.19, 0.28)
		else:
			primary = Color(0.42, 0.39, 0.34)
			accent = Color(0.27, 0.25, 0.22)

	var smat := ShaderMaterial.new()
	smat.shader = shader
	smat.set_shader_parameter("floor_style", floor_style)
	smat.set_shader_parameter("primary_color", primary)
	smat.set_shader_parameter("accent_color", accent)
	_cached_floor_materials[key] = smat
	return smat

func _get_region_rock_color(region_id: int, idx: int) -> Color:
	var base := Color(0.40, 0.38, 0.32)
	match region_id:
		0:
			base = Color(0.30, 0.38, 0.33)
		1:
			base = Color(0.31, 0.40, 0.41)
		2:
			base = Color(0.43, 0.39, 0.32)
		3:
			base = Color(0.43, 0.31, 0.31)
		4:
			base = Color(0.47, 0.39, 0.28)
		5:
			base = Color(0.34, 0.31, 0.41)
	var shade := 0.90 + 0.14 * float(idx % 5) / 4.0
	return Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0))

func _get_region_foliage_color(region_id: int, idx: int) -> Color:
	var base := Color(0.26, 0.38, 0.22)
	match region_id:
		0:
			base = Color(0.22, 0.36, 0.24)
		1:
			base = Color(0.21, 0.39, 0.32)
		2:
			base = Color(0.28, 0.39, 0.23)
		3:
			base = Color(0.39, 0.24, 0.21)
		4:
			base = Color(0.35, 0.37, 0.21)
		5:
			base = Color(0.25, 0.29, 0.38)
	var shade := 0.88 + 0.18 * float(idx % 6) / 5.0
	return Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0))

func _get_region_stealth_bush_color(region_id: int, idx: int) -> Color:
	# Tier-2 readable stealth shrub palette (avg lum ~0.24..0.32 against desaturated Tier-1 ground)
	var base := Color(0.24, 0.36, 0.20)
	match region_id:
		0:
			base = Color(0.22, 0.35, 0.22)
		1:
			base = Color(0.20, 0.38, 0.29)
		2:
			base = Color(0.26, 0.37, 0.21)
		3:
			base = Color(0.35, 0.24, 0.20)
		4:
			base = Color(0.32, 0.35, 0.19)
		5:
			base = Color(0.24, 0.28, 0.36)
	var shade := 0.90 + 0.14 * float(idx % 5) / 4.0
	return Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0))

func _resolve_prefab_scene(b: Dictionary, max_hut_ids: Dictionary) -> PackedScene:
	var raw_id = b.get("id", "")
	var poi_id: String = str(int(raw_id)) if (raw_id is int or raw_id is float) else str(raw_id)
	var region_id := int(b.get("region_id", 0))
	var prefab_slot := str(b.get("prefab_slot", ""))
	var shape_category := str(b.get("shape_category", "square_building"))
	var area_style := str(b.get("area_style", "ruin_rim"))
	var nearest_poi := str(b.get("nearest_poi", ""))
	var bw := float(b.get("width_m", 6.0))
	var bd := float(b.get("depth_m", 6.0))

	# 1. Explicit dictionary override in Inspector (prefab_library)
	for dict_key in [poi_id, "region_%d_%s" % [region_id, shape_category], prefab_slot, shape_category]:
		if prefab_library.has(dict_key):
			var candidate = prefab_library[dict_key]
			if candidate is PackedScene:
				return candidate as PackedScene
			if candidate is String:
				var p_str := str(candidate)
				if not p_str.is_empty() and ResourceLoader.exists(p_str):
					var loaded = ResourceLoader.load(p_str)
					if loaded is PackedScene:
						return loaded as PackedScene

	var w_dir := models_dir.path_join("buildings/wrappers")
	var explicit_overrides := {
		"10": "citadel_prison_keep_dark.tscn",
		"30": "citadel_central_hall_dark.tscn",
		"61": "citadel_crimson_cathedral_dark.tscn",
		"96": "citadel_crypt_keep_dark.tscn",
		"106": "round_rotunda_12m.tscn",
		"55": "square_house_8x8.tscn",
	}
	if explicit_overrides.has(poi_id):
		var ov_path := w_dir.path_join(str(explicit_overrides[poi_id]))
		if ResourceLoader.exists(ov_path):
			var loaded_ov = ResourceLoader.load(ov_path)
			if loaded_ov is PackedScene:
				return loaded_ov as PackedScene

	var wrapper_name := ""
	match shape_category:
		"square_building":
			if nearest_poi == "TRẠM GÁC" or nearest_poi == "NƠI LƯU ĐÀY" or nearest_poi == "NHÀ GIAM":
				wrapper_name = "square_guardhouse_8x8_dark.tscn" if (area_style == "ruin_rim" or region_id == 0 or region_id == 5) else "square_guardhouse_8x8.tscn"
			elif area_style == "ruin_rim":
				wrapper_name = "square_ruin_8x8_dark.tscn" if (region_id == 4 or region_id == 5) else "square_ruin_8x8.tscn"
			elif nearest_poi == "VƯỜN HOA" or region_id == 2:
				wrapper_name = "square_house_8x8.tscn"
			else:
				wrapper_name = "square_house_8x8_dark.tscn"
		"round_hut_cluster":
			var bid_int := int(b.get("id", -1))
			if max_hut_ids.has(bid_int) or (area_style == "urban_compound" and region_id == 2 and bw >= 23.0):
				wrapper_name = "round_hut_chief_8m.tscn"
			else:
				wrapper_name = "round_hut_6m.tscn"
		"rectangular_hall":
			if area_style == "ruin_rim":
				wrapper_name = "lshape_ruin_16x8_dark.tscn" if (bw / maxf(bd, 1.0) >= 1.80) else "rect_barracks_16x8_dark.tscn"
			else:
				wrapper_name = "rect_barracks_16x8.tscn" if (region_id == 2 or region_id == 3) else "rect_barracks_16x8_dark.tscn"
		"l_shaped_building":
			if area_style == "ruin_rim":
				wrapper_name = "lshape_ruin_16x8_dark.tscn"
			else:
				wrapper_name = "lshape_townhouse_16x16.tscn" if (region_id == 2 or region_id == 3) else "lshape_townhouse_16x16_dark.tscn"
		"citadel_fortress":
			wrapper_name = "citadel_central_hall_dark.tscn"
		"circular_temple":
			wrapper_name = "round_rotunda_12m.tscn"

	if not wrapper_name.is_empty():
		var w_path := w_dir.path_join(wrapper_name)
		if ResourceLoader.exists(w_path):
			var loaded_w = ResourceLoader.load(w_path)
			if loaded_w is PackedScene:
				return loaded_w as PackedScene

	# Fallback auto-discovery in res://assets/models/buildings/wrappers/ then buildings/
	var stems := [
		poi_id,
		"region_%d_%s" % [region_id, prefab_slot],
		"region_%d_%s" % [region_id, shape_category],
		prefab_slot,
		shape_category,
	]
	for base_dir: String in [w_dir, models_dir.path_join("buildings")]:
		for stem: String in stems:
			if stem.is_empty():
				continue
			for ext: String in [".tscn", ".scn", ".glb", ".gltf"]:
				var candidate_path: String = base_dir.path_join(stem + ext)
				if ResourceLoader.exists(candidate_path):
					var loaded = ResourceLoader.load(candidate_path)
					if loaded is PackedScene:
						return loaded as PackedScene
	return null

func _pick_tree_variant_for_region(region_id: int, local_idx: int) -> String:
	var roll := (local_idx * 73) % 100
	match region_id:
		0:
			if roll < 65:
				return "20_ashen_oak_green"
			if roll < 95:
				return "22_tribal_pine_green"
			return "21_crimson_cypress_green"
		1:
			if roll < 60:
				return "22_tribal_pine_green"
			if roll < 85:
				return "22_tribal_pine_gold"
			return "20_ashen_oak_green"
		2:
			if roll < 50:
				return "20_ashen_oak_gold"
			if roll < 85:
				return "20_ashen_oak_green"
			return "21_crimson_cypress_gold"
		3:
			if roll < 65:
				return "21_crimson_cypress_red"
			if roll < 90:
				return "20_ashen_oak_red"
			return "21_crimson_cypress_gold"
		4:
			if roll < 50:
				return "20_ashen_oak_gold"
			if roll < 80:
				return "22_tribal_pine_gold"
			return "21_crimson_cypress_gold"
		5:
			if roll < 45:
				return "21_crimson_cypress_red"
			if roll < 80:
				return "22_tribal_pine_red"
			return "20_ashen_oak_red"
		_:
			return "20_ashen_oak_green"

func _extract_multi_surface_mesh(res_path: String) -> ArrayMesh:
	if not ResourceLoader.exists(res_path):
		return null
	var loaded = ResourceLoader.load(res_path)
	if loaded is ArrayMesh:
		return loaded as ArrayMesh
	if loaded is Mesh:
		var out_m := ArrayMesh.new()
		var src_m := loaded as Mesh
		for si in range(src_m.get_surface_count()):
			var arrs := src_m.surface_get_arrays(si)
			out_m.add_surface_from_arrays(src_m.surface_get_primitive_type(si), arrs)
			var mat := src_m.surface_get_material(si)
			if mat != null:
				out_m.surface_set_material(out_m.get_surface_count() - 1, mat)
		return out_m
	if loaded is PackedScene:
		var inst := (loaded as PackedScene).instantiate()
		if inst != null:
			var combined := ArrayMesh.new()
			_append_meshes_recursive(inst, Transform3D.IDENTITY, combined)
			inst.free()
			if combined.get_surface_count() > 0:
				return combined
	return null

func _append_meshes_recursive(node: Node, parent_xform: Transform3D, combined: ArrayMesh) -> void:
	var local_xf := parent_xform
	if node is Node3D and node.get_parent() != null:
		local_xf = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var nrm_basis := local_xf.basis.inverse().transposed()
			var apply_xf := not local_xf.is_equal_approx(Transform3D.IDENTITY)
			for si in range(mi.mesh.get_surface_count()):
				var arrs := mi.mesh.surface_get_arrays(si)
				if apply_xf and arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					var verts: PackedVector3Array = (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
					for vi in range(verts.size()):
						verts[vi] = local_xf * verts[vi]
					arrs[Mesh.ARRAY_VERTEX] = verts
					if arrs.size() > Mesh.ARRAY_NORMAL and arrs[Mesh.ARRAY_NORMAL] is PackedVector3Array:
						var norms: PackedVector3Array = (arrs[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
						for ni in range(norms.size()):
							norms[ni] = (nrm_basis * norms[ni]).normalized()
						arrs[Mesh.ARRAY_NORMAL] = norms
				var new_idx := combined.get_surface_count()
				combined.add_surface_from_arrays(mi.mesh.surface_get_primitive_type(si), arrs)
				var mat := mi.get_active_material(si)
				if mat != null:
					combined.surface_set_material(new_idx, mat)
	for child in node.get_children():
		_append_meshes_recursive(child, local_xf, combined)

func _is_in_building_neg_z_blind_zone(wx: float, wz: float, buildings: Array) -> bool:
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var hw := float(b.get("width_m", 4.0)) * 0.5
		var hd := float(b.get("depth_m", 4.0)) * 0.5
		var rot_y := float(b.get("rot_y", 0.0))
		var loc := _world_to_obb_local(wx, wz, bx, bz, rot_y)
		if absf(loc.x) <= hw + 1.2 and loc.y >= -hd - 4.4 and loc.y <= -hd + 0.2:
			return true
	return false

func _is_urban_compound_point(wx: float, wz: float, pois_22: Array) -> bool:
	var best_d2 := 1e18
	var best_style := ""
	for p_entry in pois_22:
		if not (p_entry is Dictionary):
			continue
		var p: Dictionary = p_entry
		var dx := wx - float(p.get("x", 0.0))
		var dz := wz - float(p.get("z", 0.0))
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_style = str(p.get("area_style", ""))
	return best_style == "urban_compound"

func _is_cliff_spire_pos_safe(
	wx: float,
	wz: float,
	height_img: Image,
	walkable_img: Image,
	road_img: Image,
	buildings: Array,
	spire_pts: Array[Vector2],
	min_spacing: float
) -> bool:
	if absf(wx) > HALF_WORLD_M - 10.0 or absf(wz) > HALF_WORLD_M - 10.0:
		return false
	if height_img == null or height_img.is_empty():
		return false
	if _sample_mask_at_world(height_img, wx, wz) < PERIMETER_TEXEL_THRESHOLD:
		return false
	if walkable_img != null and _max_mask_in_radius(walkable_img, wx, wz, 4.5) > 0.10:
		return false
	if road_img != null and _max_mask_in_radius(road_img, wx, wz, 6.0) > 0.05:
		return false
	if _overlaps_stealth_bush(wx, wz, Vector2(3.5, 3.5), 0.0, 0.85):
		return false
	if _overlaps_open_gate(wx, wz, Vector2(3.5, 3.5), 0.0, 4.5):
		return false
	if _overlaps_any_doorway(wx, wz, Vector2(3.5, 3.5), 0.0, 3.5):
		return false
	for b_entry in buildings:
		if not (b_entry is Dictionary):
			continue
		var b: Dictionary = b_entry
		var loc := _world_to_obb_local(wx, wz, float(b.get("x", 0.0)), float(b.get("z", 0.0)), float(b.get("rot_y", 0.0)))
		if absf(loc.x) <= float(b.get("width_m", 4.0)) * 0.5 + 4.5 and absf(loc.y) <= float(b.get("depth_m", 4.0)) * 0.5 + 4.5:
			return false
	# Keep clear of AC-1 corner & perimeter probe coordinates so 12m spire colliders never alter terrain-top Y probes
	for corner_pt in [Vector2(-355.0, -355.0), Vector2(355.0, -355.0), Vector2(-355.0, 355.0), Vector2(355.0, 355.0)]:
		if Vector2(wx, wz).distance_to(corner_pt) < 10.0:
			return false
	for py_p in range(24, 1000, 96):
		var wz_p := (float(py_p) / 1024.0 - 0.5) * WORLD_SIZE_M
		if absf(wz - wz_p) < 8.5:
			for px_p in range(24, 1000, 96):
				var wx_p := (float(px_p) / 1024.0 - 0.5) * WORLD_SIZE_M
				if Vector2(wx - wx_p, wz - wz_p).length() < 8.5:
					return false
	var min_sq := min_spacing * min_spacing
	var pt := Vector2(wx, wz)
	for sp in spire_pts:
		if pt.distance_squared_to(sp) < min_sq:
			return false
	return true

func _find_building_interior_spots(
	prefab_inst: Node3D,
	sw: float,
	sd: float,
	cat: String,
	b_idx: int,
	desired_count: int,
	wall_clearance_m: float,
	min_spacing_m: float
) -> Array[Vector2]:
	var cands: Array[Vector2] = []
	var side: float = 1.0 if (b_idx % 2 == 0) else -1.0
	match cat:
		"square_building":
			cands = [
				Vector2(side * sw * 0.20, -sd * 0.22),
				Vector2(-side * sw * 0.20, -sd * 0.22),
				Vector2(side * sw * 0.18, -sd * 0.14),
				Vector2(0.0, -sd * 0.18),
				Vector2(side * sw * 0.16, 0.0),
			]
		"round_hut_cluster":
			var rad := minf(sw, sd) * 0.5
			cands = [
				Vector2(side * 0.26 * rad, -0.24 * rad),
				Vector2(-side * 0.26 * rad, -0.24 * rad),
				Vector2(0.0, -0.24 * rad),
				Vector2(side * 0.22 * rad, 0.0),
			]
		"rectangular_hall":
			cands = [
				Vector2(-sw * 0.26, -sd * 0.14),
				Vector2(sw * 0.26, sd * 0.14),
				Vector2(-sw * 0.26, sd * 0.14),
				Vector2(sw * 0.26, -sd * 0.14),
				Vector2(-sw * 0.24, 0.0),
				Vector2(sw * 0.24, 0.0),
			]
		"l_shaped_building":
			cands = [
				Vector2(sw * 0.26, -sd * 0.25),
				Vector2(-sw * 0.30, sd * 0.08),
				Vector2(-sw * 0.26, -sd * 0.25),
				Vector2(-sw * 0.30, sd * 0.22),
				Vector2(sw * 0.16, -sd * 0.25),
				Vector2(-sw * 0.30, -sd * 0.10),
			]
		"circular_temple":
			var rad_t := minf(sw, sd) * 0.5
			for qa in [0.7854, 2.3562, -2.3562, -0.7854]:
				cands.append(Vector2(cos(qa) * 0.30 * rad_t, sin(qa) * 0.30 * rad_t))
			for qa2 in [0.7854, 2.3562, -2.3562, -0.7854]:
				cands.append(Vector2(cos(qa2) * 0.22 * rad_t, sin(qa2) * 0.22 * rad_t))
		_:
			# citadel_fortress: cover hall quadrants, side wings, transept, and nave
			cands = [
				Vector2(-sw * 0.22, -sd * 0.22),
				Vector2(sw * 0.22, -sd * 0.22),
				Vector2(-sw * 0.22, sd * 0.20),
				Vector2(sw * 0.22, sd * 0.20),
				Vector2(-sw * 0.32, 0.0),
				Vector2(sw * 0.32, 0.0),
				Vector2(-sw * 0.14, -sd * 0.24),
				Vector2(sw * 0.14, -sd * 0.24),
				Vector2(-sw * 0.14, sd * 0.22),
				Vector2(sw * 0.14, sd * 0.22),
			]

	# Also append dense InteriorTrigger sub-samples as guaranteed interior fallback
	if prefab_inst != null:
		var trig := prefab_inst.get_node_or_null("InteriorTrigger") as Area3D
		if trig != null:
			var sc := maxf(prefab_inst.scale.x, 0.01)
			for ch in trig.get_children():
				if ch is CollisionShape3D:
					var cs := ch as CollisionShape3D
					var cpos := cs.position * sc
					if cs.shape is BoxShape3D:
						var bs := (cs.shape as BoxShape3D).size * sc
						for fx in [-0.28, 0.28, 0.0]:
							for fz in [-0.28, 0.28, 0.0]:
								cands.append(Vector2(cpos.x + bs.x * fx, cpos.z + bs.z * fz))
					elif cs.shape is CylinderShape3D:
						var cr := (cs.shape as CylinderShape3D).radius * sc * 0.55
						for qa_f in [0.7854, 2.3562, -2.3562, -0.7854]:
							cands.append(Vector2(cpos.x + cos(qa_f) * cr, cpos.z + sin(qa_f) * cr))

	var out: Array[Vector2] = []
	var min_sq := min_spacing_m * min_spacing_m
	for pt in cands:
		if out.size() >= desired_count:
			break
		if prefab_inst != null and not _is_local_point_inside_prefab_interior(prefab_inst, pt, wall_clearance_m):
			continue
		var too_close := false
		for prev in out:
			if pt.distance_squared_to(prev) < min_sq:
				too_close = true
				break
		if not too_close:
			out.append(pt)

	if out.is_empty():
		out.append(Vector2(0.0, -minf(sd * 0.15, 2.0)))
	return out

func _is_local_point_inside_prefab_interior(inst: Node3D, b_local_pt: Vector2, wall_clearance_m: float) -> bool:
	var s := maxf(inst.scale.x, 0.01)
	var p_inst := Vector3(b_local_pt.x / s, 1.0, b_local_pt.y / s)
	var clr_u := wall_clearance_m / s

	var trig := inst.get_node_or_null("InteriorTrigger") as Area3D
	if trig != null:
		var inside_trig := false
		for ch in trig.get_children():
			if ch is CollisionShape3D:
				var cs := ch as CollisionShape3D
				var p_sh := cs.transform.affine_inverse() * p_inst
				if cs.shape is BoxShape3D:
					var h := (cs.shape as BoxShape3D).size * 0.5
					if absf(p_sh.x) <= h.x - clr_u and absf(p_sh.z) <= h.z - clr_u:
						inside_trig = true
						break
				elif cs.shape is CylinderShape3D:
					var r := (cs.shape as CylinderShape3D).radius
					if Vector2(p_sh.x, p_sh.z).length() <= r - clr_u:
						inside_trig = true
						break
		if not inside_trig:
			return false

	var hwalls := inst.get_node_or_null("HollowWallColliders")
	if hwalls != null:
		for ch in hwalls.get_children():
			if ch is CollisionShape3D:
				var cs := ch as CollisionShape3D
				var p_w := cs.transform.affine_inverse() * p_inst
				if cs.shape is BoxShape3D:
					var h := (cs.shape as BoxShape3D).size * 0.5
					if absf(p_w.x) < h.x + clr_u and absf(p_w.z) < h.z + clr_u:
						return false
				elif cs.shape is CylinderShape3D:
					var r := (cs.shape as CylinderShape3D).radius
					if Vector2(p_w.x, p_w.z).length() < r + clr_u:
						return false

	var door_pts: Array[Vector2] = []
	_collect_door_positions_relative(inst, Transform3D.IDENTITY, door_pts, true)
	var door_clr := 1.8 / s
	var p_2d := Vector2(p_inst.x, p_inst.z)
	for dp in door_pts:
		if p_2d.distance_to(dp) < door_clr:
			return false

	return true

func _collect_door_positions_relative(node: Node, parent_xf: Transform3D, out: Array[Vector2], is_root: bool = false) -> void:
	var xf := parent_xf
	if not is_root and node is Node3D:
		var lname := node.name.to_lower()
		if lname.begins_with("doorpivot") or lname.begins_with("gatepivot") or lname == "door_l" or lname == "door_r" or lname == "door_main":
			var p := parent_xf * (node as Node3D).position
			out.append(Vector2(p.x, p.z))
		xf = parent_xf * (node as Node3D).transform
	for ch in node.get_children():
		_collect_door_positions_relative(ch, xf, out, false)

func _extract_mesh_from_dropin(res_path: String) -> Mesh:
	if not ResourceLoader.exists(res_path):
		return null
	var loaded = ResourceLoader.load(res_path)
	if loaded is Mesh:
		return loaded as Mesh
	if loaded is PackedScene:
		var inst := (loaded as PackedScene).instantiate()
		if inst != null:
			var found := _find_first_mesh_in_tree(inst)
			inst.free()
			return found
	return null

func _find_first_mesh_in_tree(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for child in node.get_children():
		var m := _find_first_mesh_in_tree(child)
		if m != null:
			return m
	return null

func _get_wall_material(shape_category: String, region_id: int) -> StandardMaterial3D:
	var key := "%s_%d" % [shape_category, region_id]
	if _cached_wall_materials.has(key):
		return _cached_wall_materials[key]

	var mat := StandardMaterial3D.new()
	mat.roughness = 0.84
	mat.metallic = 0.04

	var base_col := Color(0.38, 0.34, 0.29)
	match shape_category:
		"circular_temple":
			base_col = Color(0.35, 0.29, 0.42)
		"citadel_fortress":
			base_col = Color(0.46, 0.40, 0.33)
		"round_hut_cluster":
			base_col = Color(0.44, 0.35, 0.26)
		"l_shaped_building":
			base_col = Color(0.40, 0.34, 0.28)
		"rectangular_hall":
			base_col = Color(0.42, 0.37, 0.31)
		_:
			base_col = Color(0.38, 0.34, 0.29)

	mat.albedo_color = base_col
	_cached_wall_materials[key] = mat
	return mat

func _get_roof_material(shape_category: String) -> StandardMaterial3D:
	if _cached_roof_materials.has(shape_category):
		return _cached_roof_materials[shape_category]

	var mat := StandardMaterial3D.new()
	mat.roughness = 0.72
	mat.metallic = 0.06
	match shape_category:
		"circular_temple":
			mat.albedo_color = Color(0.50, 0.38, 0.28)
		"citadel_fortress":
			mat.albedo_color = Color(0.56, 0.45, 0.32)
		"round_hut_cluster":
			mat.albedo_color = Color(0.52, 0.43, 0.31)
		_:
			mat.albedo_color = Color(0.48, 0.39, 0.29)

	_cached_roof_materials[shape_category] = mat
	return mat

func _load_json_dict(res_path: String) -> Dictionary:
	var raw := _read_text_safe(res_path)
	if raw.is_empty():
		return {}
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

func _load_colliders_array(res_path: String) -> Array:
	var raw := _read_text_safe(res_path)
	if raw.is_empty():
		return []
	var parsed = JSON.parse_string(raw)
	if parsed is Array:
		return parsed as Array
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("colliders") and d["colliders"] is Array:
			return d["colliders"]
		if d.has("obstacles") and d["obstacles"] is Array:
			return d["obstacles"]
		if d.has("boxes") and d["boxes"] is Array:
			return d["boxes"]
	return []

func _read_text_safe(res_path: String) -> String:
	if FileAccess.file_exists(res_path):
		return FileAccess.get_file_as_string(res_path)
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		return FileAccess.get_file_as_string(abs_path)
	return ""

func _load_image_safe(res_path: String) -> Image:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return img
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return (loaded as Texture2D).get_image()
	return null

func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _load_optional_texture(res_path: String) -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if not img.has_mipmaps():
				img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return null

func _sanitize_node_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	for ch in [".", ":", "@", "/", "\"", "%", " "]:
		cleaned = cleaned.replace(ch, "_")
	while cleaned.contains("__"):
		cleaned = cleaned.replace("__", "_")
	if cleaned.is_empty():
		return "Node"
	return cleaned
