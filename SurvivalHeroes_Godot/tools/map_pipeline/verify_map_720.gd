extends SceneTree

const MAP_BUILDER_SCRIPT_PATH := "res://scripts/map_builder/MapBuilder720.gd"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const COLLIDERS_PATH := "res://assets/maps/map720/obstacle_colliders.json"
const SCATTER_PATH := "res://assets/maps/map720/scatter_zones.json"
const OUTPUT_SCENE_PATH := "res://scenes/world/Map720.tscn"

const R3_HEIGHTS := {
	"square_building": [3.8, 2.2],
	"round_hut_cluster": [3.8, 2.2],
	"rectangular_hall": [4.0, 2.5],
	"l_shaped_building": [4.0, 2.5],
	"citadel_fortress": [6.0, 4.5],
	"circular_temple": [6.0, 4.5],
}

func _initialize() -> void:
	_run_async()

func _run_async() -> void:
	var ok := await _run_verification()
	quit(0 if ok else 1)

func _fail(msg: String) -> bool:
	push_error("[verify_map_720] FAIL: " + msg)
	printerr("[verify_map_720] FAIL: " + msg)
	return false

func _read_json(res_path: String):
	var path := res_path
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _get_mesh_height(mesh: Mesh) -> float:
	if mesh is BoxMesh:
		return (mesh as BoxMesh).size.y
	if mesh is CylinderMesh:
		return (mesh as CylinderMesh).height
	return -1.0

func _get_shape_height(shape: Shape3D) -> float:
	if shape is BoxShape3D:
		return (shape as BoxShape3D).size.y
	if shape is CylinderShape3D:
		return (shape as CylinderShape3D).height
	return -1.0

func _verify_multimesh_persistence_flex(label: String, mm_inst: MultiMeshInstance3D, min_expected: int, exact_match: bool = true) -> bool:
	if mm_inst == null or mm_inst.multimesh == null:
		return _fail("%s missing MultiMeshInstance3D or MultiMesh" % label)
	var mm := mm_inst.multimesh
	if mm.transform_format != MultiMesh.TRANSFORM_3D:
		return _fail("%s transform_format != TRANSFORM_3D" % label)
	if exact_match:
		if mm.instance_count <= 0 or mm.instance_count != min_expected:
			return _fail("%s instance_count %d != expected %d" % [label, mm.instance_count, min_expected])
	else:
		if mm.instance_count <= 0 or mm.instance_count < min_expected:
			return _fail("%s instance_count %d < expected %d" % [label, mm.instance_count, min_expected])
	var stride := 16 if mm.use_colors else 12
	var buf: PackedFloat32Array = mm.buffer
	var expected_buf := mm.instance_count * stride
	if buf.size() != expected_buf:
		return _fail("%s buffer.size() %d != %d (instance_count * %d)" % [label, buf.size(), expected_buf, stride])
	var non_zero_origins := 0
	var bad_colors := 0
	for i in range(mm.instance_count):
		var base := i * stride
		var origin := Vector3(buf[base + 3], buf[base + 7], buf[base + 11])
		if origin.length() > 0.01:
			non_zero_origins += 1
		if mm.use_colors:
			var col := Color(buf[base + 12], buf[base + 13], buf[base + 14], buf[base + 15])
			if absf(col.a - 1.0) > 0.02 or (col.r <= 0.001 and col.g <= 0.001 and col.b <= 0.001):
				bad_colors += 1
	if non_zero_origins < maxi(1, mm.instance_count - 1):
		return _fail("%s buffer origins collapsed to zero (non_zero=%d/%d)" % [label, non_zero_origins, mm.instance_count])
	if bad_colors > 0:
		return _fail("%s buffer has %d black/non-opaque instance colors" % [label, bad_colors])
	return true

func _scan_forbidden_props_tree(node: Node) -> String:
	var tokens := ["sample.glb"]
	var n_lower := node.name.to_lower()
	var f_lower := node.scene_file_path.to_lower()
	for tok in tokens:
		if n_lower.contains(tok) or f_lower.contains(tok):
			return "%s (%s)" % [node.name, node.scene_file_path]
	for child in node.get_children():
		var hit := _scan_forbidden_props_tree(child)
		if hit != "":
			return hit
	return ""

func _nearest_poi_area_style(wx: float, wz: float, pois_22: Array) -> String:
	var best_d2 := 1e18
	var best_style := ""
	for p in pois_22:
		if p is Dictionary:
			var dx := wx - float(p.get("x", 0.0))
			var dz := wz - float(p.get("z", 0.0))
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_style = str(p.get("area_style", ""))
	return best_style

func _has_physics_descendant(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if _has_physics_descendant(child):
			return true
	return false

func _verify_multimesh_persistence(label: String, mm_inst: MultiMeshInstance3D, expected_count: int) -> bool:
	if mm_inst == null or mm_inst.multimesh == null:
		return _fail("%s missing MultiMeshInstance3D or MultiMesh" % label)
	var mm := mm_inst.multimesh
	if mm.transform_format != MultiMesh.TRANSFORM_3D:
		return _fail("%s transform_format != TRANSFORM_3D" % label)
	if not mm.use_colors:
		return _fail("%s use_colors != true" % label)
	if mm.instance_count <= 0 or mm.instance_count != expected_count:
		return _fail("%s instance_count %d != expected %d" % [label, mm.instance_count, expected_count])
	var buf: PackedFloat32Array = mm.buffer
	var expected_buf := mm.instance_count * 16
	if buf.size() != expected_buf:
		return _fail("%s buffer.size() %d != %d (instance_count * 16)" % [label, buf.size(), expected_buf])
	var non_zero_origins := 0
	var bad_colors := 0
	for i in range(mm.instance_count):
		var base := i * 16
		var origin := Vector3(buf[base + 3], buf[base + 7], buf[base + 11])
		if origin.length() > 0.01:
			non_zero_origins += 1
		var col := Color(buf[base + 12], buf[base + 13], buf[base + 14], buf[base + 15])
		if absf(col.a - 1.0) > 0.02 or (col.r <= 0.001 and col.g <= 0.001 and col.b <= 0.001):
			bad_colors += 1
	if non_zero_origins < maxi(1, mm.instance_count - 1):
		return _fail("%s buffer origins collapsed to zero (non_zero=%d/%d)" % [label, non_zero_origins, mm.instance_count])
	if bad_colors > 0:
		return _fail("%s buffer has %d black/non-opaque instance colors" % [label, bad_colors])
	return true

func _run_verification() -> bool:
	var manifest = _read_json(MANIFEST_PATH)
	if not (manifest is Dictionary):
		return _fail("Cannot parse poi_manifest.json at " + MANIFEST_PATH)

	var colliders_raw = _read_json(COLLIDERS_PATH)
	var expected_colliders: Array = []
	if colliders_raw is Array:
		expected_colliders = colliders_raw
	elif colliders_raw is Dictionary:
		expected_colliders = colliders_raw.get("colliders", colliders_raw.get("obstacles", colliders_raw.get("boxes", [])))
	else:
		return _fail("Cannot parse obstacle_colliders.json at " + COLLIDERS_PATH)

	var scatter_raw = _read_json(SCATTER_PATH)
	if not (scatter_raw is Dictionary):
		return _fail("Cannot parse scatter_zones.json at " + SCATTER_PATH)

	var expected_divider_count := 0
	var expected_courtyard_count := 0
	var expected_neg_z_tight := 0
	for c in expected_colliders:
		if c is Dictionary:
			var ck := str(c.get("kind", ""))
			if ck == "divider_wall":
				expected_divider_count += 1
			elif ck == "courtyard_wall":
				expected_courtyard_count += 1
			elif ck == "neg_z_occluder" and str(c.get("style", "")) == "tight_barrier":
				expected_neg_z_tight += 1

	var large_clusters: Array = scatter_raw.get("large_clusters", [])
	var isolated_dots: Array = scatter_raw.get("isolated_dots", [])
	var neg_z_clusters: Array = scatter_raw.get("neg_z_clusters", [])
	var stealth_bushes: Array = scatter_raw.get("stealth_bushes", [])
	var expected_large_cluster_cols := 0
	var expected_rock_count := 0
	var expected_tree_count := 0
	for cl in large_clusters:
		if cl is Dictionary:
			expected_large_cluster_cols += (cl.get("perimeter_colliders", []) as Array).size()
			expected_rock_count += (cl.get("rocks", []) as Array).size()
			expected_tree_count += (cl.get("trees", []) as Array).size()
	for ncl in neg_z_clusters:
		if ncl is Dictionary:
			expected_rock_count += (ncl.get("rocks", []) as Array).size()
			expected_tree_count += (ncl.get("trees", []) as Array).size()
	for dot in isolated_dots:
		if dot is Dictionary:
			var dk := str(dot.get("kind", ""))
			if dk == "rock":
				expected_rock_count += 1
			elif dk == "tree":
				expected_tree_count += 1

	var expected_building_count: int = int(manifest.get("building_count", (manifest.get("buildings", []) as Array).size()))
	var expected_poi_count: int = (manifest.get("pois_22", []) as Array).size()
	if expected_building_count <= 0:
		return _fail("poi_manifest.json has 0 buildings")
	if expected_colliders.size() <= 0:
		return _fail("obstacle_colliders.json has 0 colliders")
	if expected_divider_count < 25 or expected_divider_count > 48:
		return _fail("obstacle_colliders.json divider_wall count %d outside [25, 48]" % expected_divider_count)
	if expected_courtyard_count <= 0:
		return _fail("obstacle_colliders.json has 0 courtyard_wall entries")
	if expected_large_cluster_cols <= 0 or isolated_dots.size() < 20 or stealth_bushes.is_empty():
		return _fail("scatter_zones.json missing large_cluster colliders, >=20 isolated_dots, or stealth_bushes")
	if expected_poi_count != 22:
		return _fail("Expected 22 pois_22 entries, got %d" % expected_poi_count)

	var builder_script := load(MAP_BUILDER_SCRIPT_PATH) as GDScript
	if builder_script == null:
		return _fail("Cannot load MapBuilder720.gd")

	var builder: Node3D = builder_script.new()
	if builder == null:
		return _fail("Failed to instantiate MapBuilder720")
	builder.name = "Map720"
	builder.rebuild_map()

	var counts := {
		"colliders": expected_colliders.size(),
		"dividers": expected_divider_count,
		"courtyard_walls": expected_courtyard_count,
		"neg_z_tight": expected_neg_z_tight,
		"large_cluster_cols": expected_large_cluster_cols,
		"isolated_dots": isolated_dots.size(),
		"rocks": expected_rock_count,
		"trees": expected_tree_count,
		"stealth_bushes": stealth_bushes.size(),
		"buildings": expected_building_count,
		"pois": expected_poi_count,
		"pois_22": manifest.get("pois_22", []),
	}

	if not _verify_hierarchy(builder, counts, true):
		builder.free()
		return false

	# Ensure no multi-MB ImageTexture pixel blobs are embedded into Map720.tscn
	builder.prepare_for_scene_save()

	var packed := PackedScene.new()
	var pack_err := packed.pack(builder)
	if pack_err != OK:
		builder.free()
		return _fail("PackedScene.pack() failed with error %d" % pack_err)

	var save_err := ResourceSaver.save(packed, OUTPUT_SCENE_PATH)
	if save_err != OK:
		builder.free()
		return _fail("ResourceSaver.save() failed with error %d" % save_err)

	builder.free()

	# Verify saved .tscn does not contain embedded ImageTexture blobs or forbidden props
	var tscn_text := FileAccess.get_file_as_string(OUTPUT_SCENE_PATH)
	if tscn_text.is_empty():
		return _fail("Saved Map720.tscn is empty or unreadable")
	if tscn_text.contains("type=\"ImageTexture\"") or tscn_text.contains("type=\"Image\""):
		return _fail("Map720.tscn must NOT embed ImageTexture/Image blobs")
	var tscn_lower := tscn_text.to_lower()
	for tok in ["sample.glb"]:
		if tscn_lower.contains(tok):
			return _fail("Map720.tscn contains forbidden prop reference '%s'" % tok)

	# Reload saved scene cleanly and verify _ready() binds shader textures dynamically
	var reloaded := ResourceLoader.load(OUTPUT_SCENE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if reloaded == null:
		return _fail("Failed to reload " + OUTPUT_SCENE_PATH)

	var instance := reloaded.instantiate()
	if instance == null:
		return _fail("Failed to instantiate reloaded Map720.tscn")

	root.add_child(instance)
	await process_frame
	var verified_reload := _verify_hierarchy(instance, counts, true)
	root.remove_child(instance)
	instance.free()

	if not verified_reload:
		return false

	print("[verify_map_720] PASS: Map720.tscn verified (720x720m terrain, %d colliders, %d divider walls, %d rocks, %d trees, %d buildings, %d POIs)." % [
		expected_colliders.size(),
		expected_divider_count,
		expected_rock_count,
		expected_tree_count,
		expected_building_count,
		expected_poi_count
	])
	return true

func _verify_hierarchy(map_root: Node, counts: Dictionary, require_shader_textures: bool) -> bool:
	# 1. Environment
	var env_node := map_root.get_node_or_null("Environment")
	if env_node == null:
		return _fail("Missing Environment node")
	if env_node.get_node_or_null("DirectionalLight3D") == null:
		return _fail("Missing Environment/DirectionalLight3D")
	var sun_light := env_node.get_node("DirectionalLight3D") as DirectionalLight3D
	if sun_light == null or sun_light.directional_shadow_max_distance > 200.0:
		return _fail("DirectionalLight3D shadow distance %.1f > 200.0m budget" % (sun_light.directional_shadow_max_distance if sun_light else -1.0))
	if env_node.get_node_or_null("WorldEnvironment") == null:
		return _fail("Missing Environment/WorldEnvironment")
	if env_node.get_node_or_null("Camera3D") == null:
		return _fail("Missing Environment/Camera3D")

	# 2. Terrain720 + TerrainChunks + TerrainCollider
	var terrain := map_root.get_node_or_null("Terrain720") as StaticBody3D
	if terrain == null:
		return _fail("Missing Terrain720 StaticBody3D")

	var chunks_root := terrain.get_node_or_null("TerrainChunks")
	if chunks_root == null or chunks_root.get_child_count() != 9:
		return _fail("TerrainChunks must have exactly 9 chunk MeshInstance3D nodes")

	var combined_aabb := AABB()
	var first_aabb := true
	for chunk in chunks_root.get_children():
		if not (chunk is MeshInstance3D):
			return _fail("Non-MeshInstance3D inside TerrainChunks: " + chunk.name)
		var mi := chunk as MeshInstance3D
		if mi.mesh == null:
			return _fail("Chunk mesh is null: " + mi.name)
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.size() != 14641 or verts.size() >= 65535:
			return _fail("Chunk %s vertex count %d invalid (expected 14641 < 65535)" % [mi.name, verts.size()])

		if require_shader_textures:
			var smat := mi.material_override as ShaderMaterial
			if smat == null:
				return _fail("Chunk %s missing ShaderMaterial" % mi.name)
			for p in ["heightmap", "road_mask", "region_mask"]:
				if not (smat.get_shader_parameter(p) is Texture2D):
					return _fail("Chunk %s ShaderMaterial missing runtime texture param '%s'" % [mi.name, p])

		var chunk_aabb := mi.mesh.get_aabb()
		chunk_aabb.position += mi.position
		if first_aabb:
			combined_aabb = chunk_aabb
			first_aabb = false
		else:
			combined_aabb = combined_aabb.merge(chunk_aabb)

	if absf(combined_aabb.position.x - (-360.0)) > 0.05 or absf(combined_aabb.end.x - 360.0) > 0.05:
		return _fail("Terrain X bounds invalid: [%.3f, %.3f]" % [combined_aabb.position.x, combined_aabb.end.x])
	if absf(combined_aabb.position.z - (-360.0)) > 0.05 or absf(combined_aabb.end.z - 360.0) > 0.05:
		return _fail("Terrain Z bounds invalid: [%.3f, %.3f]" % [combined_aabb.position.z, combined_aabb.end.z])

	var terrain_col := terrain.get_node_or_null("TerrainCollider") as CollisionShape3D
	if terrain_col == null or not (terrain_col.shape is HeightMapShape3D):
		return _fail("TerrainCollider missing HeightMapShape3D")
	var hm := terrain_col.shape as HeightMapShape3D
	if hm.map_width != 361 or hm.map_depth != 361:
		return _fail("HeightMapShape3D dimensions %dx%d != 361x361" % [hm.map_width, hm.map_depth])
	if not terrain_col.scale.is_equal_approx(Vector3(2.0, 1.0, 2.0)):
		return _fail("TerrainCollider scale %s != Vector3(2, 1, 2)" % str(terrain_col.scale))

	# 3. ObstacleColliders
	var obs_body := map_root.get_node_or_null("ObstacleColliders") as StaticBody3D
	if obs_body == null:
		return _fail("Missing ObstacleColliders StaticBody3D")
	if obs_body.get_child_count() != int(counts["colliders"]):
		return _fail("ObstacleColliders count %d != expected %d" % [obs_body.get_child_count(), int(counts["colliders"])])
	for col_child in obs_body.get_children():
		if not (col_child is CollisionShape3D) or not ((col_child as CollisionShape3D).shape is BoxShape3D):
			return _fail("ObstacleColliders child %s must be CollisionShape3D(BoxShape3D)" % col_child.name)

	# 4. DividerWalls (R2 / AC-4)
	var divider_root := map_root.get_node_or_null("DividerWalls") as Node3D
	if divider_root == null:
		return _fail("Missing DividerWalls Node3D")
	if divider_root.get_child_count() != int(counts["dividers"]):
		return _fail("DividerWalls count %d != expected %d" % [divider_root.get_child_count(), int(counts["dividers"])])
	for dw in divider_root.get_children():
		if not (dw is MeshInstance3D):
			return _fail("DividerWalls child %s is not MeshInstance3D" % dw.name)
		var dw_mi := dw as MeshInstance3D
		if not (dw_mi.mesh is BoxMesh):
			return _fail("DividerWalls child %s mesh is not BoxMesh" % dw.name)
		var bsize := (dw_mi.mesh as BoxMesh).size
		if bsize.y < 2.5 - 0.001 or bsize.y > 3.5 + 0.001:
			return _fail("DividerWalls child %s height %.3f outside [2.5, 3.5]m" % [dw.name, bsize.y])

	# 5. StaticScatter (R2 / AC-5)
	var scatter_root := map_root.get_node_or_null("StaticScatter") as Node3D
	if scatter_root == null:
		return _fail("Missing StaticScatter Node3D")

	var rocks_mm := scatter_root.get_node_or_null("RocksMultiMesh") as MultiMeshInstance3D
	var trunks_mm := scatter_root.get_node_or_null("TreeTrunksMultiMesh") as MultiMeshInstance3D
	var canopies_mm := scatter_root.get_node_or_null("TreeCanopiesMultiMesh") as MultiMeshInstance3D
	var large_cols := scatter_root.get_node_or_null("LargeClusterColliders") as StaticBody3D
	var dot_cols := scatter_root.get_node_or_null("IsolatedDotColliders") as StaticBody3D

	if not _verify_multimesh_persistence("StaticScatter/RocksMultiMesh", rocks_mm, int(counts["rocks"])):
		return false
	if not _verify_multimesh_persistence("StaticScatter/TreeTrunksMultiMesh", trunks_mm, int(counts["trees"])):
		return false
	if not _verify_multimesh_persistence("StaticScatter/TreeCanopiesMultiMesh", canopies_mm, int(counts["trees"])):
		return false

	var bush_mm := scatter_root.get_node_or_null("StealthBushesMultiMesh") as MultiMeshInstance3D
	if not _verify_multimesh_persistence_flex("StaticScatter/StealthBushesMultiMesh", bush_mm, int(counts["stealth_bushes"]), true):
		return false

	if int(counts["neg_z_tight"]) > 0:
		var nzb_mm := scatter_root.get_node_or_null("NegZBarriersMultiMesh") as MultiMeshInstance3D
		if not _verify_multimesh_persistence_flex("StaticScatter/NegZBarriersMultiMesh", nzb_mm, int(counts["neg_z_tight"]), false):
			return false

	var bushes_root := map_root.get_node_or_null("StealthBushes")
	if bushes_root == null or bushes_root.get_child_count() != int(counts["stealth_bushes"]):
		return _fail("StealthBushes missing or count mismatch (got %d, expected %d)" % [
			bushes_root.get_child_count() if bushes_root else -1,
			int(counts["stealth_bushes"])
		])
	if _has_physics_descendant(bushes_root):
		return _fail("StealthBushes must have 0 physics colliders")
	for sb_node in bushes_root.get_children():
		if not sb_node.is_in_group("stealth_bush_zone") or float(sb_node.get_meta("bush_radius", 0.0)) <= 0.0:
			return _fail("StealthBush child %s missing stealth_bush_zone group or bush_radius meta" % sb_node.name)

	var forbidden_hit := _scan_forbidden_props_tree(map_root)
	if forbidden_hit != "":
		return _fail("Forbidden prop found in scene tree: " + forbidden_hit)

	if large_cols == null or large_cols.get_child_count() != int(counts["large_cluster_cols"]):
		return _fail("StaticScatter/LargeClusterColliders missing or count mismatch (got %d, expected %d)" % [
			large_cols.get_child_count() if large_cols else -1,
			int(counts["large_cluster_cols"])
		])
	for lc in large_cols.get_children():
		if not (lc is CollisionShape3D) or not ((lc as CollisionShape3D).shape is BoxShape3D):
			return _fail("LargeClusterColliders child %s must be CollisionShape3D(BoxShape3D)" % lc.name)

	if dot_cols == null or dot_cols.get_child_count() != int(counts["isolated_dots"]):
		return _fail("StaticScatter/IsolatedDotColliders missing or count mismatch (got %d, expected %d)" % [
			dot_cols.get_child_count() if dot_cols else -1,
			int(counts["isolated_dots"])
		])
	for dc in dot_cols.get_children():
		if not (dc is CollisionShape3D):
			return _fail("IsolatedDotColliders child %s is not CollisionShape3D" % dc.name)
		var sh := (dc as CollisionShape3D).shape
		if not (sh is CylinderShape3D or sh is BoxShape3D):
			return _fail("IsolatedDotColliders child %s shape must be CylinderShape3D or BoxShape3D" % dc.name)

	# 6. POIs + R3 standardized dimensions
	var pois_root := map_root.get_node_or_null("POIs")
	if pois_root == null:
		return _fail("Missing POIs node")
	var building_count := 0
	for region_node in pois_root.get_children():
		for b_node in region_node.get_children():
			building_count += 1
			for meta_key in ["poi_id", "shape_category", "prefab_slot", "region_id", "nearest_poi"]:
				if not b_node.has_meta(meta_key):
					return _fail("Building %s missing metadata '%s'" % [b_node.name, meta_key])
			var cat := str(b_node.get_meta("shape_category"))
			if not R3_HEIGHTS.has(cat):
				return _fail("Building %s invalid shape_category '%s'" % [b_node.name, cat])
			var exp_wh: float = float(R3_HEIGHTS[cat][0])
			var exp_rh: float = float(R3_HEIGHTS[cat][1])

			var walls := b_node.get_node_or_null("Walls") as MeshInstance3D
			if walls == null or walls.mesh == null:
				return _fail("Building %s missing Walls MeshInstance3D or mesh" % b_node.name)
			var w_mesh_h := _get_mesh_height(walls.mesh)
			if absf(w_mesh_h - exp_wh) > 0.01:
				return _fail("R3 Building %s (%s) Walls.mesh height %.3f != %.2f" % [b_node.name, cat, w_mesh_h, exp_wh])

			var wall_col := walls.get_node_or_null("WallCollider") as StaticBody3D
			if wall_col == null or wall_col.get_child_count() == 0:
				return _fail("Building %s missing Walls/WallCollider/CollisionShape3D" % b_node.name)
			var wc_shape := wall_col.get_child(0) as CollisionShape3D
			if wc_shape == null or wc_shape.shape == null:
				return _fail("Building %s WallCollider missing CollisionShape3D.shape" % b_node.name)
			var w_col_h := _get_shape_height(wc_shape.shape)
			if absf(w_col_h - exp_wh) > 0.01:
				return _fail("R3 Building %s (%s) WallCollider height %.3f != %.2f" % [b_node.name, cat, w_col_h, exp_wh])

			var roof := b_node.get_node_or_null("Roof") as MeshInstance3D
			if roof == null or roof.mesh == null:
				return _fail("Building %s missing separated Roof MeshInstance3D" % b_node.name)
			var r_mesh_h := _get_mesh_height(roof.mesh)
			if absf(r_mesh_h - exp_rh) > 0.01:
				return _fail("R3 Building %s (%s) Roof.mesh height %.3f != %.2f" % [b_node.name, cat, r_mesh_h, exp_rh])
			var exp_roof_y := exp_wh + exp_rh * 0.5
			if absf(roof.position.y - exp_roof_y) > 0.01:
				return _fail("R3 Building %s (%s) Roof.position.y %.3f != %.2f" % [b_node.name, cat, roof.position.y, exp_roof_y])

			if b_node.get_node_or_null("PrefabSlot") == null:
				return _fail("Building %s missing PrefabSlot Node3D" % b_node.name)
			var fnd := b_node.get_node_or_null("Foundation") as MeshInstance3D
			if fnd == null or fnd.mesh == null:
				return _fail("Building %s missing Foundation MeshInstance3D" % b_node.name)
			var flr := b_node.get_node_or_null("Floor") as MeshInstance3D
			if flr == null or flr.mesh == null or not (flr.material_override is ShaderMaterial):
				return _fail("Building %s missing Floor MeshInstance3D with ShaderMaterial" % b_node.name)
			var lmarkers := b_node.get_node_or_null("LootMarkers")
			if lmarkers == null or lmarkers.get_child_count() == 0:
				return _fail("Building %s missing interior LootMarkers" % b_node.name)

	if building_count != int(counts["buildings"]):
		return _fail("POIs building count %d != expected %d" % [building_count, int(counts["buildings"])])

	# 6B. MapProps720 MultiMesh persistence check (14 batches) + DividerWallsVisuals + Interactables720
	var props_root := map_root.get_node_or_null("MapProps720")
	if props_root == null:
		return _fail("Missing MapProps720 node")
	var expected_prop_batches := [
		"ParkBenchesMultiMesh", "RocksAndPillarsMultiMesh", "MagmaRocksMultiMesh",
		"MineCartsMultiMesh", "HangingCagesMultiMesh", "TombstonesMultiMesh",
		"BeastSkeletonsMultiMesh", "RunicAltarsMultiMesh", "KnightStatuesMultiMesh",
		"MarketCountersMultiMesh", "StonePlanterBedsMultiMesh", "CliffSpiresMultiMesh",
		"StreetLampsMultiMesh", "PottedPlantsMultiMesh",
	]
	var total_prop_instances := 0
	var prop_mm_count := 0
	var seen_prop_batches: Array[String] = []
	for child in props_root.get_children():
		if child is MultiMeshInstance3D:
			prop_mm_count += 1
			seen_prop_batches.append(child.name)
			var mmi := child as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null or mm.instance_count <= 0:
				return _fail("Prop MultiMesh %s empty or null" % mmi.name)
			var buf := mm.buffer
			if buf.size() != mm.instance_count * 12:
				return _fail("Prop MultiMesh %s buffer.size() %d != %d" % [mmi.name, buf.size(), mm.instance_count * 12])
			total_prop_instances += mm.instance_count
	var missing_prop_batches: Array[String] = []
	for exp_b in expected_prop_batches:
		if not seen_prop_batches.has(exp_b):
			missing_prop_batches.append(exp_b)
	if prop_mm_count != 14 or not missing_prop_batches.is_empty() or total_prop_instances <= 130:
		return _fail("Expected 14 prop MultiMesh batches (>130 instances) in MapProps720, got %d batches / %d instances (missing=%s)" % [prop_mm_count, total_prop_instances, str(missing_prop_batches)])
	var pois_22: Array = counts.get("pois_22", [])
	for urban_prop_name in ["StreetLampsMultiMesh", "PottedPlantsMultiMesh"]:
		var up_mmi := props_root.get_node_or_null(urban_prop_name) as MultiMeshInstance3D
		if up_mmi == null or up_mmi.multimesh == null or up_mmi.multimesh.instance_count <= 0:
			return _fail("Missing or empty %s in MapProps720" % urban_prop_name)
		var up_buf := up_mmi.multimesh.buffer
		for ui in range(up_mmi.multimesh.instance_count):
			var ubase := ui * 12
			var ux := up_buf[ubase + 3]
			var uz := up_buf[ubase + 11]
			var ustyle := _nearest_poi_area_style(ux, uz, pois_22)
			if ustyle != "urban_compound":
				return _fail("AC-15: %s instance %d at (%.1f, %.1f) placed in non-urban style '%s'" % [urban_prop_name, ui, ux, uz, ustyle])
	var pcols := props_root.get_node_or_null("PropColliders") as StaticBody3D
	if pcols == null or pcols.get_child_count() != total_prop_instances:
		return _fail("MapProps720/PropColliders count mismatch (cols=%d, instances=%d)" % [
			pcols.get_child_count() if pcols else -1, total_prop_instances
		])
	var wvis := map_root.get_node_or_null("DividerWallsVisuals")
	var wall_mm_count := 0
	var wall_segs_total := 0
	var modular_wall_names := ["WallDividerAMultiMesh", "WallDividerBMultiMesh", "WallGateClosedMultiMesh", "WallGateOpenMultiMesh"]
	if wvis != null:
		for child in wvis.get_children():
			if child is MultiMeshInstance3D and modular_wall_names.has(child.name):
				wall_mm_count += 1
				var wmm := (child as MultiMeshInstance3D).multimesh
				if wmm == null or wmm.instance_count <= 0 or wmm.buffer.size() != wmm.instance_count * 12:
					return _fail("Wall MultiMesh %s invalid buffer" % child.name)
				wall_segs_total += wmm.instance_count
	if wvis == null or wall_mm_count != 4 or wall_segs_total < 110:
		return _fail("DividerWallsVisuals expected 4 modular wall MultiMesh batches (>=110 segs), got %d batches / %d segs" % [wall_mm_count, wall_segs_total])
	var cw_mm := wvis.get_node_or_null("CourtyardWallsMultiMesh") as MultiMeshInstance3D
	if not _verify_multimesh_persistence_flex("DividerWallsVisuals/CourtyardWallsMultiMesh", cw_mm, int(counts["courtyard_walls"]), false):
		return false
	var inter_chests := map_root.get_node_or_null("Interactables720/NormalChests")
	var inter_gold := map_root.get_node_or_null("Interactables720/GoldenChests")
	var inter_clusters := map_root.get_node_or_null("Interactables720/SupplyClusters")
	var inter_bars := map_root.get_node_or_null("Interactables720/Barricades")
	if inter_chests == null or inter_chests.get_child_count() < 100 or inter_gold == null or inter_gold.get_child_count() != 4 or inter_clusters == null or inter_clusters.get_child_count() < 25 or inter_bars == null or inter_bars.get_child_count() < 10:
		return _fail("Interactables720 missing NormalChests (%d), GoldenChests (%d), SupplyClusters (%d), or Barricades (%d)" % [
			inter_chests.get_child_count() if inter_chests else -1,
			inter_gold.get_child_count() if inter_gold else -1,
			inter_clusters.get_child_count() if inter_clusters else -1,
			inter_bars.get_child_count() if inter_bars else -1
		])

	# 7. POILabels at Y >= 12.0
	var labels_root := map_root.get_node_or_null("POILabels")
	if labels_root == null or labels_root.get_child_count() != int(counts["pois"]):
		return _fail("POILabels count invalid (expected %d)" % int(counts["pois"]))
	for lbl in labels_root.get_children():
		if not (lbl is Label3D):
			return _fail("POILabels child %s is not Label3D" % lbl.name)
		if (lbl as Label3D).position.y < 12.0:
			return _fail("POILabel %s Y=%.2f < 12.0m clearance" % [lbl.name, (lbl as Label3D).position.y])

	return true
