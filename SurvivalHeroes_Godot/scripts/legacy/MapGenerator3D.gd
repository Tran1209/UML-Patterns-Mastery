@tool
extends Node3D
class_name MapGenerator3D

## Script @tool chạy trực tiếp trong Godot 4.7 Editor và lúc Runtime:
## Đọc trực tiếp dữ liệu bóc tách từ ảnh 2D (buildings.json, map_albedo.png, road_mask.png,
## water_mask.png, heightmap_black.png) để dựng bản đồ 3D bằng MultiMeshInstance3D (2 Draw Calls cho 87 tòa nhà!).

@export_file("*.json") var buildings_json_path: String = "res://assets/maps/legacy_180/buildings.json"
@export var auto_build_on_ready: bool = true

@export var rebuild_map_in_editor: bool = false:
	set(value):
		if value:
			rebuild_map()
		rebuild_map_in_editor = false

var world_size_meters: float = 180.0
var parsed_buildings: Array = []
var parsed_pois: Array = []

func _ready() -> void:
	if auto_build_on_ready and get_child_count() == 0:
		rebuild_map()

func rebuild_map() -> void:
	# 1. Xóa các node cũ đã sinh trước đó để dựng lại sạch sẽ
	for child in get_children():
		child.free()

	# 2. Đọc file buildings.json do script Python bóc tách từ ảnh 2D
	if not FileAccess.file_exists(buildings_json_path):
		push_error("[MapGenerator3D] Không tìm thấy file JSON: " + buildings_json_path)
		return

	var raw_text: String = FileAccess.get_file_as_string(buildings_json_path)
	var data = JSON.parse_string(raw_text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("[MapGenerator3D] Lỗi cú pháp JSON tại: " + buildings_json_path)
		return

	world_size_meters = float(data.get("world_size_meters", 180.0))
	parsed_buildings = data.get("buildings", [])
	parsed_pois = data.get("pois", [])

	_build_ground_terrain()
	_build_buildings_multimesh_and_colliders()
	_build_poi_markers()

	print("[MapGenerator3D] Đã dựng xong Map 3D từ ảnh 2D: ", parsed_buildings.size(), " tòa nhà + ", parsed_pois.size(), " địa danh!")

func _build_ground_terrain() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "ArenaGround"
	add_child(ground_body)
	if Engine.is_editor_hint() and owner:
		ground_body.owner = owner

	var col_shape := CollisionShape3D.new()
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(world_size_meters, 1.0, world_size_meters)
	col_shape.shape = box_col
	col_shape.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(col_shape)
	if Engine.is_editor_hint() and owner:
		col_shape.owner = owner

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(world_size_meters, world_size_meters)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	mesh_inst.mesh = plane

	# Gắn Shader địa hình dùng trực tiếp 4 ảnh bóc tách (map_albedo, road_mask, water_mask, heightmap)
	var shader := load("res://shaders/terrain/terrain_map.gdshader") as Shader
	if shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = shader
		var tex_albedo = _load_texture_safe("res://assets/maps/legacy_180/map_albedo.png")
		var tex_road = _load_texture_safe("res://assets/maps/legacy_180/road_mask.png")
		var tex_water = _load_texture_safe("res://assets/maps/legacy_180/water_mask.png")
		var tex_height = _load_texture_safe("res://assets/maps/legacy_180/heightmap_black.png")
		if tex_albedo: smat.set_shader_parameter("map_albedo", tex_albedo)
		if tex_road: smat.set_shader_parameter("road_mask", tex_road)
		if tex_water: smat.set_shader_parameter("water_mask", tex_water)
		if tex_height: smat.set_shader_parameter("heightmap", tex_height)
		mesh_inst.material_override = smat
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.14, 0.18, 0.25)
		mesh_inst.material_override = fallback

	ground_body.add_child(mesh_inst)
	if Engine.is_editor_hint() and owner:
		mesh_inst.owner = owner

func _build_buildings_multimesh_and_colliders() -> void:
	var count: int = parsed_buildings.size()
	if count == 0:
		return

	# 1. MultiMesh cho Thân Tường (Chỉ tốn 1 Draw Call cho toàn bộ 87 tòa nhà!)
	var wall_mm := MultiMesh.new()
	wall_mm.transform_format = MultiMesh.TRANSFORM_3D
	wall_mm.use_colors = true
	wall_mm.instance_count = count
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(1.0, 1.0, 1.0)
	wall_mm.mesh = wall_box

	var wall_mat := StandardMaterial3D.new()
	wall_mat.vertex_color_use_as_albedo = true
	wall_mat.roughness = 0.82

	var wall_mmi := MultiMeshInstance3D.new()
	wall_mmi.name = "BuildingsWalls_MultiMesh"
	wall_mmi.multimesh = wall_mm
	wall_mmi.material_override = wall_mat
	add_child(wall_mmi)
	if Engine.is_editor_hint() and owner:
		wall_mmi.owner = owner

	# 2. MultiMesh cho Mái Nhà Vàng Nâu (Chỉ tốn thêm 1 Draw Call!)
	var roof_mm := MultiMesh.new()
	roof_mm.transform_format = MultiMesh.TRANSFORM_3D
	roof_mm.use_colors = true
	roof_mm.instance_count = count
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(1.12, 1.0, 1.12)
	roof_mm.mesh = roof_box

	var roof_mat := StandardMaterial3D.new()
	roof_mat.vertex_color_use_as_albedo = true
	roof_mat.roughness = 0.55

	var roof_mmi := MultiMeshInstance3D.new()
	roof_mmi.name = "BuildingsRoofs_MultiMesh"
	roof_mmi.multimesh = roof_mm
	roof_mmi.material_override = roof_mat
	add_child(roof_mmi)
	if Engine.is_editor_hint() and owner:
		roof_mmi.owner = owner

	# 3. Một StaticBody3D gom toàn bộ CollisionShape3D của các tòa nhà (Siêu nhẹ cho Jolt Physics!)
	var walls_body := StaticBody3D.new()
	walls_body.name = "BuildingsColliders"
	add_child(walls_body)
	if Engine.is_editor_hint() and owner:
		walls_body.owner = owner

	for i in range(count):
		var b: Dictionary = parsed_buildings[i]
		var bx: float = float(b.get("x", 0.0))
		var bz: float = float(b.get("z", 0.0))
		var bw: float = float(b.get("w", 3.2))
		var bd: float = float(b.get("d", 3.2))
		var bh: float = float(b.get("h", 3.0))
		var rot_y: float = float(b.get("rot_y", 0.0))
		var kind: String = str(b.get("kind", "house"))

		var rot_basis := Basis(Vector3.UP, rot_y)

		# Transform thân tường
		var wall_basis := rot_basis.scaled(Vector3(bw, bh, bd))
		var wall_tf := Transform3D(wall_basis, Vector3(bx, bh * 0.5, bz))
		wall_mm.set_instance_transform(i, wall_tf)

		var wall_col := Color(0.36, 0.34, 0.32)
		if kind == "landmark":
			wall_col = Color(0.44, 0.39, 0.33)
		wall_mm.set_instance_color(i, wall_col)

		# Transform mái vàng nâu
		var roof_h: float = 0.55 if kind != "landmark" else 0.9
		var roof_basis := rot_basis.scaled(Vector3(bw, roof_h, bd))
		var roof_tf := Transform3D(roof_basis, Vector3(bx, bh + roof_h * 0.45, bz))
		roof_mm.set_instance_transform(i, roof_tf)

		var roof_col := Color(0.74, 0.62, 0.38)
		if kind == "landmark":
			roof_col = Color(0.84, 0.68, 0.34)
		elif kind == "hall":
			roof_col = Color(0.70, 0.56, 0.34)
		roof_mm.set_instance_color(i, roof_col)

		# Collider vật lý cho từng tòa nhà
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(bw, bh, bd)
		col.shape = shape
		col.transform = Transform3D(rot_basis, Vector3(bx, bh * 0.5, bz))
		walls_body.add_child(col)
		if Engine.is_editor_hint() and owner:
			col.owner = owner

func _build_poi_markers() -> void:
	var markers_root := Node3D.new()
	markers_root.name = "PoiLabels"
	add_child(markers_root)
	if Engine.is_editor_hint() and owner:
		markers_root.owner = owner

	for p in parsed_pois:
		var lbl := Label3D.new()
		var poi_name: String = str(p.get("name", ""))
		var shop_idx: int = int(p.get("mystery_shop", 0))
		var has_chest: bool = bool(p.get("golden_chest", false))
		var tag := ""
		if shop_idx > 0:
			tag = "\n[LỀU THẦN BÍ #" + str(shop_idx) + "]"
		elif has_chest:
			tag = "\n[HÒM HOÀNG KIM]"

		lbl.text = poi_name + tag
		lbl.pixel_size = 0.014
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.outline_size = 0
		lbl.modulate = Color(0.45, 0.95, 1.0) if shop_idx > 0 else (Color(1.0, 0.88, 0.35) if has_chest else Color(0.95, 0.92, 0.82))
		lbl.position = Vector3(float(p.get("x", 0.0)), 5.8, float(p.get("z", 0.0)))
		markers_root.add_child(lbl)
		if Engine.is_editor_hint() and owner:
			lbl.owner = owner

func _load_texture_safe(res_path: String) -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded
	return null
