extends Node3D
class_name MonsterCampManager

const ZoneCatalogScript = preload("res://scripts/gameplay/Monsters/MonsterZoneCatalog.gd")
const MonsterEntityScript = preload("res://scripts/gameplay/Monsters/MonsterEntity3D.gd")

## Orchestrates all 6 Tiered Monster & Boss Farm Zones on the 720m Map Solmourne.
## Uses Jolt Physics at startup to guarantee every camp & boss spawns cleanly on open walkable ground,
## and drives projectiles, AoE burst VFX, floating 3D numbers, dropped health/gold orbs, and pack AI.

signal hero_damaged(amount: float, status: String, source_name: String, source_mob: Node3D)
signal monster_slain_reward(gold: int, exp: int, is_boss: bool, buff_id: String, buff_name: String, monster_name: String, monster_id: String)
signal announcement_requested(text: String)
signal orb_picked_up(heal_amount: float, bonus_gold: int)

var playtest_controller: Node = null
var all_monsters: Array = []
var all_bosses: Array = []
var zones_data: Array[Dictionary] = []

var _projectiles: Array[Dictionary] = []
var _aoe_bursts: Array[Dictionary] = []
var _slash_arcs: Array[Dictionary] = []
var _falling_meteors: Array[Dictionary] = []
var _arena_crystals: Array[Node3D] = []
var _floating_texts: Array[Dictionary] = []
var _dropped_orbs: Array[Dictionary] = []
var _camp_markers: Array[Dictionary] = []

var _hero_ref: Node3D = null
var _terrain_body: StaticBody3D = null
var _bush_clear_list: Array[Dictionary] = []
var npc_safe_positions: Array[Vector2] = []
var _region_mask_img: Image = null
const REGION_COLORS: Array[Color] = [
	Color(72.0 / 255.0, 110.0 / 255.0, 88.0 / 255.0),
	Color(64.0 / 255.0, 152.0 / 255.0, 168.0 / 255.0),
	Color(148.0 / 255.0, 138.0 / 255.0, 120.0 / 255.0),
	Color(138.0 / 255.0, 66.0 / 255.0, 74.0 / 255.0),
	Color(178.0 / 255.0, 134.0 / 255.0, 72.0 / 255.0),
	Color(96.0 / 255.0, 82.0 / 255.0, 128.0 / 255.0),
]


func initialize(controller: Node, hero_node: Node3D, map_root: Node3D) -> void:
	playtest_controller = controller
	_hero_ref = hero_node
	if map_root != null:
		_terrain_body = map_root.get_node_or_null("TerrainBase_KhongSua/Terrain720") as StaticBody3D
		if _terrain_body == null:
			_terrain_body = map_root.get_node_or_null("Terrain720") as StaticBody3D
	zones_data = ZoneCatalogScript.get_all_zones()
	call_deferred("_spawn_all_zones_deferred")


func _spawn_all_zones_deferred() -> void:
	# Wait 2 physics frames so Jolt static colliders are fully registered
	await get_tree().physics_frame
	await get_tree().physics_frame
	_bush_clear_list.clear()
	for bnode in get_tree().get_nodes_in_group("stealth_bush_zone"):
		if bnode is Node3D:
			var bn := bnode as Node3D
			var br: float = maxf(1.5, float(bn.get_meta("bush_radius", 2.2)))
			_bush_clear_list.append({"pos": Vector2(bn.global_position.x, bn.global_position.z), "r": br})
	var mask_tex: Texture2D = ResourceLoader.load("res://assets/maps/map720/region_mask.png") as Texture2D
	if mask_tex != null:
		_region_mask_img = mask_tex.get_image()
	npc_safe_positions.clear()
	for z in zones_data:
		if z.has("npc") and (z["npc"] as Dictionary).has("pos"):
			npc_safe_positions.append((z["npc"] as Dictionary)["pos"] as Vector2)
	_spawn_all_zones()


func _detect_region_at(wx: float, wz: float) -> int:
	if _region_mask_img == null:
		return -1
	var px: int = clampi(int(round(((wx + 360.0) / 720.0) * float(_region_mask_img.get_width() - 1))), 0, _region_mask_img.get_width() - 1)
	var py: int = clampi(int(round(((wz + 360.0) / 720.0) * float(_region_mask_img.get_height() - 1))), 0, _region_mask_img.get_height() - 1)
	var c: Color = _region_mask_img.get_pixel(px, py)
	var best_id: int = 0
	var best_d: float = 999.0
	for rid in range(REGION_COLORS.size()):
		var rc: Color = REGION_COLORS[rid]
		var d: float = (c.r - rc.r) * (c.r - rc.r) + (c.g - rc.g) * (c.g - rc.g) + (c.b - rc.b) * (c.b - rc.b)
		if d < best_d:
			best_d = d
			best_id = rid
	return best_id


func is_inside_npc_safe_zone(world_pos: Vector3, radius: float) -> bool:
	var p2 := Vector2(world_pos.x, world_pos.z)
	var r2: float = radius * radius
	for np in npc_safe_positions:
		if p2.distance_squared_to(np) <= r2:
			return true
	return false


func find_nearest_quest_target(from_pos: Vector3, target_monster_id: String) -> Node3D:
	var best: Node3D = null
	var best_d2: float = 1e14
	var fx: float = from_pos.x
	var fz: float = from_pos.z
	for m in all_monsters:
		if not is_instance_valid(m) or not m.is_alive():
			continue
		if str(m.monster_id) != target_monster_id:
			continue
		var dx: float = m.global_position.x - fx
		var dz: float = m.global_position.z - fz
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best = m
	return best


func _spawn_all_zones() -> void:
	var camp_counter: int = 1
	var placed_positions: Array[Vector2] = []
	for z in zones_data:
		var tier: int = int(z["tier"])
		var reg_id: int = int(z["region_id"])
		var theme_col: Color = z["theme_color"] as Color
		var mobs_cfg: Array = z["mobs"]
		var mob_by_id: Dictionary = {}
		for mc in mobs_cfg:
			var md: Dictionary = mc as Dictionary
			mob_by_id[str(md["id"])] = md

		var camps_list: Array = z.get("camps", [])
		for camp_entry in camps_list:
			var cd: Dictionary = camp_entry as Dictionary
			var anchor_xz: Vector2 = cd["anchor"] as Vector2
			var camp_center: Vector3 = _find_open_ground(anchor_xz.x, anchor_xz.y, 1.4, 28.0, reg_id, placed_positions, 0.0)
			_spawn_camp_props(camp_center, tier, theme_col)
			_camp_markers.append({
				"pos": Vector2(camp_center.x, camp_center.z),
				"color": theme_col,
				"is_boss": false,
				"tier": tier,
				"label": "B%d" % tier,
			})
			var cid: int = camp_counter
			camp_counter += 1
			var spawn_ids: Array = cd["spawns"]
			for s_idx in range(spawn_ids.size()):
				var sid: String = str(spawn_ids[s_idx])
				if not mob_by_id.has(sid):
					continue
				var mcfg: Dictionary = mob_by_id[sid]
				var ang: float = (float(s_idx) / maxf(1.0, float(spawn_ids.size()))) * TAU + 0.35
				var off_r: float = 3.8
				var raw_x: float = camp_center.x + cos(ang) * off_r
				var raw_z: float = camp_center.z + sin(ang) * off_r
				var mpos: Vector3 = _find_open_ground(raw_x, raw_z, 0.85, 18.0, reg_id, placed_positions, 1.65)
				placed_positions.append(Vector2(mpos.x, mpos.z))
				var mob = MonsterEntityScript.new()
				mob.setup(z, mcfg, mpos, false, cid, self)
				add_child(mob)
				all_monsters.append(mob)

		# Spawn the Region Boss at its landmark arena (prefer wide 3.2m clearance for Boss wings/auras)
		var boss_anchor: Vector2 = z["boss_anchor"] as Vector2
		var boss_pos: Vector3 = _find_open_ground(boss_anchor.x, boss_anchor.y, 3.2, 36.0, reg_id, placed_positions, 3.5)
		placed_positions.append(Vector2(boss_pos.x, boss_pos.z))
		_spawn_boss_arena_props(boss_pos, tier, theme_col)
		var boss_cfg: Dictionary = z["boss"]
		var boss = MonsterEntityScript.new()
		boss.setup(z, boss_cfg, boss_pos, true, camp_counter, self)
		camp_counter += 1
		add_child(boss)
		all_monsters.append(boss)
		all_bosses.append(boss)
		_camp_markers.append({
			"pos": Vector2(boss_pos.x, boss_pos.z),
			"color": Color(1.0, 0.22, 0.22),
			"is_boss": true,
			"tier": tier,
			"boss_ref": boss,
			"label": "BOSS %d" % tier,
		})

	print("[MonsterCampManager] Spawned %d farm monsters + %d region bosses across 6 tiered zones." % [
		all_monsters.size() - all_bosses.size(), all_bosses.size()
	])


func _find_open_ground(wx: float, wz: float, check_radius: float, max_search: float, expected_region: int = -1, existing_pts: Array[Vector2] = [], min_sep: float = 0.0) -> Vector3:
	var w3d := get_world_3d()
	if w3d == null:
		return Vector3(wx, 0.0, wz)
	var space := w3d.direct_space_state
	var sp := SphereShape3D.new()
	sp.radius = check_radius
	var min_sep2: float = min_sep * min_sep

	for ring_i in range(0, int(max_search / 1.8) + 1):
		var r: float = float(ring_i) * 1.8
		var steps: int = 1 if ring_i == 0 else 18
		for s in range(steps):
			var ang: float = (float(s) / float(steps)) * TAU
			var cx: float = clampf(wx + cos(ang) * r, -342.0, 342.0)
			var cz: float = clampf(wz + sin(ang) * r, -342.0, 342.0)

			# Strictly stay inside the matching region_mask biome & outside NPC Safe Outposts (>= 20m)
			if expected_region >= 0 and _region_mask_img != null:
				if _detect_region_at(cx, cz) != expected_region:
					continue
			var c_xz := Vector2(cx, cz)
			var near_npc: bool = false
			for np in npc_safe_positions:
				if c_xz.distance_squared_to(np) < 400.0: # 20.0m minimum sanctuary clearance
					near_npc = true
					break
			if near_npc:
				continue
			if min_sep > 0.01:
				var crowd: bool = false
				for ep in existing_pts:
					if c_xz.distance_squared_to(ep) < min_sep2:
						crowd = true
						break
				if crowd:
					continue

			# Find terrain surface Y
			var hy: float = 0.0
			var qr := PhysicsRayQueryParameters3D.create(Vector3(cx, 40.0, cz), Vector3(cx, -10.0, cz))
			qr.collide_with_areas = false
			qr.collide_with_bodies = true
			var hit := space.intersect_ray(qr)
			if hit.is_empty():
				continue
			var hit_col = hit["collider"]
			if _terrain_body != null and hit_col != _terrain_body:
				continue
			hy = (hit["position"] as Vector3).y
			if hy < -0.25 or hy > 0.65:
				continue

			# Check zero overlap with buildings, rocks, trees, barricades
			var qp := PhysicsShapeQueryParameters3D.new()
			qp.shape = sp
			qp.transform = Transform3D(Basis.IDENTITY, Vector3(cx, hy + check_radius + 0.25, cz))
			qp.collide_with_areas = false
			qp.collide_with_bodies = true
			var hits := space.intersect_shape(qp, 8)
			var blocked: bool = false
			for h in hits:
				var col = h["collider"]
				if col == _terrain_body or col == _hero_ref:
					continue
				if col is Node and (col as Node).is_in_group("farm_monster"):
					continue
				blocked = true
				break
			if not blocked:
				var in_bush: bool = false
				for b_entry in _bush_clear_list:
					var bp: Vector2 = b_entry["pos"] as Vector2
					var min_clear: float = float(b_entry["r"]) + check_radius + 0.55
					if c_xz.distance_squared_to(bp) < min_clear * min_clear:
						in_bush = true
						break
				if not in_bush:
					return Vector3(cx, hy, cz)
	return Vector3(wx, 0.0, wz)


# ==================== HERO ACCESSORS CALLED BY MONSTERS ====================
func get_hero_node() -> Node3D:
	return _hero_ref


func is_hero_stealthed() -> bool:
	if playtest_controller != null:
		return bool(playtest_controller.get("is_in_stealth_bush"))
	return false


func is_hero_alive() -> bool:
	if playtest_controller != null and playtest_controller.has_method("is_hero_alive"):
		return bool(playtest_controller.call("is_hero_alive"))
	return true


func damage_hero(amount: float, status: String, source_name: String, source_mob: Node3D = null) -> float:
	hero_damaged.emit(amount, status, source_name, source_mob)
	return amount


func notify_announcement(text: String) -> void:
	announcement_requested.emit(text)


# ==================== PACK COORDINATION ====================
func alert_pack(source: Node3D, radius: float) -> void:
	for m in all_monsters:
		if not is_instance_valid(m) or m == source or not m.is_alive():
			continue
		if m.camp_id == source.camp_id:
			m.alert_to_hero()
		else:
			var d: float = Vector2(m.global_position.x - source.global_position.x, m.global_position.z - source.global_position.z).length()
			if d <= radius:
				m.alert_to_hero()


func compute_pack_separation(self_mob: Node3D, min_dist: float) -> Vector3:
	var push := Vector3.ZERO
	var sx: float = self_mob.global_position.x
	var sz: float = self_mob.global_position.z
	var min_d2: float = min_dist * min_dist
	for m in all_monsters:
		if not is_instance_valid(m) or m == self_mob or not m.is_alive():
			continue
		var dx: float = sx - m.global_position.x
		var dz: float = sz - m.global_position.z
		var d2: float = dx * dx + dz * dz
		if d2 > 0.0001 and d2 < min_d2:
			var d: float = sqrt(d2)
			var w: float = (min_dist - d) / min_dist
			push.x += (dx / d) * w
			push.z += (dz / d) * w
		elif d2 <= 0.0001:
			push.x += 0.35
	return push


func heal_weakest_packmate(healer: Node3D, radius: float) -> void:
	var best: Node3D = null
	var lowest_ratio: float = 0.88
	for m in all_monsters:
		if not is_instance_valid(m) or not m.is_alive():
			continue
		var d: float = Vector2(m.global_position.x - healer.global_position.x, m.global_position.z - healer.global_position.z).length()
		if d <= radius:
			var ratio: float = m.current_hp / maxf(1.0, m.max_hp)
			if ratio < lowest_ratio:
				lowest_ratio = ratio
				best = m
	if best != null:
		best.call("heal_amount", best.max_hp * 0.14)
		spawn_aoe_burst(best.global_position + Vector3(0.0, 0.12, 0.0), 2.2, Color(0.20, 0.96, 0.72))


func on_monster_killed(monster: Node3D) -> void:
	monster_slain_reward.emit(
		monster.gold_reward,
		monster.exp_reward,
		monster.is_boss,
		monster.boss_buff_id,
		monster.boss_buff_name,
		monster.display_name,
		str(monster.monster_id)
	)
	spawn_floating_text(
		monster.global_position + Vector3(0.0, 2.6, 0.0),
		"+%d Vàng  +%d EXP" % [monster.gold_reward, monster.exp_reward],
		Color(1.0, 0.88, 0.25)
	)
	if monster.is_boss:
		announcement_requested.emit("🏆 ĐÃ HẠ %s! Nhận bùa: %s" % [monster.display_name, monster.boss_buff_name])
		_spawn_loot_orb(monster.global_position + Vector3(1.2, 0.65, 0.0), 180.0, 150, Color(1.0, 0.82, 0.20))
		_spawn_loot_orb(monster.global_position + Vector3(-1.2, 0.65, 0.0), 180.0, 150, Color(0.24, 1.0, 0.52))
	elif randf() <= 0.55:
		_spawn_loot_orb(monster.global_position + Vector3(0.0, 0.6, 0.0), 35.0 + float(monster.zone_tier) * 20.0, 0, Color(0.26, 0.98, 0.48))


# ==================== HERO COMBAT HOOKS ====================
func apply_hero_damage_in_radius(center: Vector3, radius: float, damage: float, crit_chance: float, debuff: String, burst_color: Color) -> int:
	spawn_aoe_burst(Vector3(center.x, 0.10, center.z), radius, burst_color)
	var hits: int = 0
	for m in all_monsters:
		if not is_instance_valid(m) or not m.is_alive():
			continue
		var d: float = Vector2(m.global_position.x - center.x, m.global_position.z - center.z).length()
		var hit_pad: float = 1.6 if m.is_boss else 0.75
		if d <= radius + hit_pad:
			var is_crit: bool = randf() < crit_chance
			var final_dmg: float = damage * (1.75 if is_crit else 1.0)
			var kb: Vector3 = Vector3(m.global_position.x - center.x, 0.0, m.global_position.z - center.z)
			m.take_damage(final_dmg, is_crit, kb)
			if debuff == "slow":
				m.apply_debuff("slow", 3.0)
			elif debuff == "burn":
				m.apply_debuff("burn", 3.5, damage * 0.22)
			hits += 1
	return hits


func spawn_skill_projectile(payload: Dictionary) -> void:
	var origin: Vector3 = payload.get("origin", Vector3.ZERO) as Vector3
	var dir: Vector3 = payload.get("dir", Vector3.FORWARD) as Vector3
	var speed: float = float(payload.get("speed", 24.0))
	var max_dist: float = float(payload.get("max_dist", 18.0))
	var color: Color = payload.get("color", Color.CYAN) as Color
	var exp_r: float = float(payload.get("explode_radius", 0.0))

	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36 if exp_r > 0.1 else 0.24
	sm.height = sm.radius * 2.0
	mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_position = origin
	_projectiles.append({
		"node": mesh,
		"from_hero": true,
		"use_combat_comp": true,
		"dir": Vector3(dir.x, 0.0, dir.z).normalized(),
		"speed": speed,
		"remaining": max_dist,
		"damage": float(payload.get("damage", 20.0)),
		"damage_type": int(payload.get("damage_type", 0)),
		"color": color,
		"explode_radius": exp_r,
		"debuff": "",
		"crit_chance": 0.10,
		"bonus_crit": float(payload.get("bonus_crit", 0.0)),
		"primary_fx": payload.get("primary_fx", null),
		"secondary_fx": payload.get("secondary_fx", null),
		"combat_comp": payload.get("combat_comp", null),
		"source_mob": null,
	})


func spawn_skill_meteor(payload: Dictionary, on_impact_cb: Callable = Callable()) -> void:
	var target_pt: Vector3 = payload.get("center", Vector3.ZERO) as Vector3
	var radius: float = float(payload.get("radius", 8.0))
	var start_pt := target_pt + Vector3(-5.5, 18.0, -4.5)
	var m_root := Node3D.new()
	add_child(m_root)
	m_root.global_position = start_pt

	var core_mat := _make_unshaded_mat(Color(1.0, 0.44, 0.14), 0.96, 4.2)
	var aura_mat := _make_unshaded_mat(payload.get("color", Color(0.96, 0.22, 0.78)) as Color, 0.60, 3.4)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.15; sm.height = 2.30
	core.mesh = sm; core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m_root.add_child(core)

	var reticle := MeshInstance3D.new()
	var rtm := TorusMesh.new(); rtm.inner_radius = maxf(0.5, radius - 0.18); rtm.outer_radius = radius
	reticle.mesh = rtm; reticle.material_override = aura_mat
	reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(reticle)
	reticle.global_position = Vector3(target_pt.x, 0.10, target_pt.z)

	_falling_meteors.append({
		"node": m_root,
		"reticle": reticle,
		"start": start_pt,
		"target": target_pt,
		"t": 0.0,
		"dur": 0.30,
		"radius": radius,
		"damage": float(payload.get("damage", 100.0)),
		"crit": float(payload.get("bonus_crit", 0.0)),
		"use_combat_comp": true,
		"damage_type": int(payload.get("damage_type", 1)),
		"color": payload.get("color", Color(0.98, 0.26, 0.78)) as Color,
		"primary_fx": payload.get("primary_fx", null),
		"secondary_fx": payload.get("secondary_fx", null),
		"combat_comp": payload.get("combat_comp", null),
		"cb": on_impact_cb,
	})


func _apply_combat_aoe(center: Vector3, radius: float, raw_dmg: float, dtype: int, bonus_crit: float, p_fx: Resource, s_fx: Resource, atk_comp: Node, col: Color) -> int:
	spawn_aoe_burst(Vector3(center.x, 0.10, center.z), radius, col)
	var hits: int = 0
	for m in all_monsters:
		if not is_instance_valid(m) or not m.is_alive():
			continue
		var d: float = Vector2(m.global_position.x - center.x, m.global_position.z - center.z).length()
		var hit_pad: float = 1.65 if m.is_boss else 0.80
		if d <= radius + hit_pad:
			var kb := Vector3(m.global_position.x - center.x, 0.0, m.global_position.z - center.z)
			var ec: Node = m.call("get_combat_component") if m.has_method("get_combat_component") else null
			if atk_comp != null and ec != null:
				atk_comp.call("deal_damage_to", ec, raw_dmg, dtype, true, bonus_crit, kb, p_fx, s_fx)
				if m.has_method("apply_knockback_impulse"):
					m.call("apply_knockback_impulse", kb.normalized() * 1.4)
			else:
				m.take_damage(raw_dmg, false, kb)
			hits += 1
	return hits


func spawn_hero_projectile(origin: Vector3, dir: Vector3, speed: float, max_dist: float, damage: float, color: Color, explode_radius: float = 0.0, debuff: String = "", crit_chance: float = 0.15) -> void:
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34 if explode_radius > 0.1 else 0.24
	sm.height = sm.radius * 2.0
	mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_position = origin
	_projectiles.append({
		"node": mesh,
		"from_hero": true,
		"dir": Vector3(dir.x, 0.0, dir.z).normalized(),
		"speed": speed,
		"remaining": max_dist,
		"damage": damage,
		"color": color,
		"explode_radius": explode_radius,
		"debuff": debuff,
		"crit_chance": crit_chance,
		"source_mob": null,
	})


func spawn_enemy_projectile(origin: Vector3, dir: Vector3, speed: float, max_dist: float, damage: float, color: Color, status: String, source_mob: Node3D) -> void:
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36 if (source_mob != null and source_mob.is_boss) else 0.25
	sm.height = sm.radius * 2.0
	mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_position = origin
	_projectiles.append({
		"node": mesh,
		"from_hero": false,
		"dir": Vector3(dir.x, 0.0, dir.z).normalized(),
		"speed": speed,
		"remaining": max_dist,
		"damage": damage,
		"color": color,
		"explode_radius": 0.0,
		"debuff": status,
		"crit_chance": 0.0,
		"source_mob": source_mob,
	})


# ==================== CAMP LANDMARKS & BOSS ARENA PROPS ====================
func _make_unshaded_mat(col: Color, alpha: float, em_e: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = em_e
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _set_prop_vis_range(mi: GeometryInstance3D) -> void:
	mi.visibility_range_end = 92.0
	mi.visibility_range_end_margin = 6.0


func _spawn_camp_props(center: Vector3, tier: int, theme_col: Color) -> void:
	var prop_root := Node3D.new()
	prop_root.name = "CampLandmark_T%d" % tier
	add_child(prop_root)
	prop_root.global_position = center

	# Subtle glowing camp territory ring on the ground
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.35
	tm.outer_radius = 4.50
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _make_unshaded_mat(theme_col, 0.30, 1.2)
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_prop_vis_range(ring)
	prop_root.add_child(ring)

	# Central biome brazier / war banner totem (visual landmark only, zero collision)
	var stone_m := StandardMaterial3D.new()
	stone_m.albedo_color = Color(0.24, 0.24, 0.27)
	stone_m.roughness = 0.80

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.34
	bm.bottom_radius = 0.52
	bm.height = 0.48
	bm.radial_segments = 8
	base.mesh = bm
	base.material_override = stone_m
	base.position = Vector3(0.0, 0.24, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_prop_vis_range(base)
	prop_root.add_child(base)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.055
	pm.bottom_radius = 0.075
	pm.height = 2.65
	pm.radial_segments = 8
	pole.mesh = pm
	pole.material_override = stone_m
	pole.position = Vector3(0.0, 1.48, 0.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_prop_vis_range(pole)
	prop_root.add_child(pole)

	var banner := MeshInstance3D.new()
	var bnm := BoxMesh.new()
	bnm.size = Vector3(0.85, 1.05, 0.06)
	banner.mesh = bnm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = theme_col.darkened(0.28)
	bmat.roughness = 0.82
	banner.material_override = bmat
	banner.position = Vector3(0.46, 2.08, 0.0)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_prop_vis_range(banner)
	prop_root.add_child(banner)

	var gem := MeshInstance3D.new()
	var gm := PrismMesh.new()
	gm.size = Vector3(0.28, 0.44, 0.28)
	gem.mesh = gm
	gem.material_override = _make_unshaded_mat(theme_col, 0.92, 2.8)
	gem.position = Vector3(0.0, 3.04, 0.0)
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_prop_vis_range(gem)
	prop_root.add_child(gem)
	_arena_crystals.append(gem)


func _spawn_boss_arena_props(center: Vector3, tier: int, theme_col: Color) -> void:
	var arena := Node3D.new()
	arena.name = "BossArena_T%d" % tier
	add_child(arena)
	arena.global_position = center

	# Outer & inner runic Boss Arena rings on the ground
	for r_pair in [[7.45, 7.68, 0.45, 1.8], [5.85, 5.95, 0.24, 1.2]]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(r_pair[0])
		tm.outer_radius = float(r_pair[1])
		tm.rings = 48
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = _make_unshaded_mat(theme_col, float(r_pair[2]), float(r_pair[3]))
		ring.position = Vector3(0.0, 0.07, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_prop_vis_range(ring)
		arena.add_child(ring)

	# 4 Ritual Obelisk Braziers framing the Boss Arena perimeter
	var obs_m := StandardMaterial3D.new()
	obs_m.albedo_color = Color(0.18, 0.18, 0.22)
	obs_m.roughness = 0.62
	obs_m.metallic = 0.28
	var cry_m := _make_unshaded_mat(theme_col, 0.94, 3.2)

	for k in range(4):
		var ang: float = (float(k) / 4.0) * TAU + PI * 0.25
		var px: float = cos(ang) * 7.95
		var pz: float = sin(ang) * 7.95

		var pillar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26
		cm.bottom_radius = 0.44
		cm.height = 2.45
		cm.radial_segments = 6
		pillar.mesh = cm
		pillar.material_override = obs_m
		pillar.position = Vector3(px, 1.22, pz)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_prop_vis_range(pillar)
		arena.add_child(pillar)

		var crystal := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.42, 0.72, 0.42)
		crystal.mesh = pm
		crystal.material_override = cry_m
		crystal.position = Vector3(px, 2.95, pz)
		crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_prop_vis_range(crystal)
		arena.add_child(crystal)
		_arena_crystals.append(crystal)


# ==================== VFX, ORBS & FLOATING TEXT ====================
func spawn_dash_afterimage(world_pos: Vector3, yaw: float) -> void:
	var ghost := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.34
	cm.height = 1.55
	ghost.mesh = cm
	var mat := _make_unshaded_mat(Color(0.22, 0.94, 1.0), 0.42, 2.6)
	ghost.material_override = mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	ghost.global_position = world_pos + Vector3(0.0, 0.85, 0.0)
	ghost.rotation = Vector3(deg_to_rad(18.0), yaw, 0.0)
	_aoe_bursts.append({"node": ghost, "mat": mat, "wmat": null, "life": 0.28, "max_life": 0.28})


func spawn_frost_nova_vfx(center: Vector3, radius: float) -> void:
	var fx := Node3D.new()
	add_child(fx)
	fx.global_position = Vector3(center.x, 0.08, center.z)
	var ice_mat := _make_unshaded_mat(Color(0.26, 0.90, 1.0), 0.82, 3.2)
	var spike_pm := PrismMesh.new()
	spike_pm.size = Vector3(0.46, 1.55, 0.46)
	for k in range(8):
		var a: float = (float(k) / 8.0) * TAU
		var sp := MeshInstance3D.new()
		sp.mesh = spike_pm
		sp.material_override = ice_mat
		sp.position = Vector3(cos(a) * radius * 0.72, 0.65, sin(a) * radius * 0.72)
		sp.rotation_degrees = Vector3(sin(a) * 24.0, rad_to_deg(-a), -cos(a) * 24.0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(sp)
	_aoe_bursts.append({"node": fx, "mat": ice_mat, "wmat": null, "life": 0.52, "max_life": 0.52})


func spawn_falling_meteor(target_pt: Vector3, radius: float, damage: float, crit_chance: float, on_impact_cb: Callable = Callable()) -> void:
	var start_pt := target_pt + Vector3(-5.5, 17.5, -4.5)
	var m_root := Node3D.new()
	add_child(m_root)
	m_root.global_position = start_pt

	var core_mat := _make_unshaded_mat(Color(1.0, 0.44, 0.14), 0.96, 4.0)
	var aura_mat := _make_unshaded_mat(Color(0.96, 0.22, 0.78), 0.58, 3.2)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.95; sm.height = 1.90
	core.mesh = sm; core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m_root.add_child(core)

	var tail := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.15; cm.bottom_radius = 1.15; cm.height = 4.2
	tail.mesh = cm; tail.material_override = aura_mat
	tail.position = Vector3(-0.75, 1.85, -0.60)
	tail.rotation_degrees = Vector3(18.0, 0.0, 22.0)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m_root.add_child(tail)

	var reticle := MeshInstance3D.new()
	var rtm := TorusMesh.new(); rtm.inner_radius = radius - 0.16; rtm.outer_radius = radius
	reticle.mesh = rtm; reticle.material_override = aura_mat
	reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(reticle)
	reticle.global_position = Vector3(target_pt.x, 0.10, target_pt.z)

	_falling_meteors.append({
		"node": m_root,
		"reticle": reticle,
		"start": start_pt,
		"target": target_pt,
		"t": 0.0,
		"dur": 0.28,
		"radius": radius,
		"damage": damage,
		"crit": crit_chance,
		"cb": on_impact_cb,
	})


func spawn_slash_arc(world_pos: Vector3, yaw: float, radius: float, color: Color) -> void:
	var arc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.72
	tm.outer_radius = radius
	tm.rings = 20
	tm.ring_segments = 6
	arc.mesh = tm
	var mat := _make_unshaded_mat(color, 0.78, 3.4)
	arc.material_override = mat
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arc)
	arc.global_position = world_pos
	arc.rotation = Vector3(deg_to_rad(18.0), yaw, deg_to_rad(14.0))
	arc.scale = Vector3(0.75, 0.28, 1.15)
	_slash_arcs.append({"node": arc, "mat": mat, "life": 0.24, "max_life": 0.24})


func spawn_aoe_burst(center: Vector3, radius: float, color: Color) -> void:
	var root_fx := Node3D.new()
	add_child(root_fx)
	root_fx.global_position = center

	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.08
	cm.radial_segments = 28
	disc.mesh = cm
	var mat := _make_unshaded_mat(color, 0.56, 2.8)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_fx.add_child(disc)

	# Expanding shockwave torus ring
	var wave := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.84
	tm.outer_radius = radius
	tm.rings = 32
	tm.ring_segments = 8
	wave.mesh = tm
	var wmat := _make_unshaded_mat(color.lightened(0.25), 0.88, 3.8)
	wave.material_override = wmat
	wave.position = Vector3(0.0, 0.16, 0.0)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_fx.add_child(wave)

	# Rising central impact pillar flash
	var spire := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = radius * 0.14
	sm.bottom_radius = radius * 0.34
	sm.height = minf(3.6, radius * 0.65)
	sm.radial_segments = 12
	spire.mesh = sm
	spire.material_override = wmat
	spire.position = Vector3(0.0, sm.height * 0.45, 0.0)
	spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_fx.add_child(spire)

	_aoe_bursts.append({"node": root_fx, "mat": mat, "wmat": wmat, "life": 0.48, "max_life": 0.48})


func spawn_floating_text(world_pos: Vector3, text: String, color: Color) -> void:
	if _floating_texts.size() > 36:
		var old: Dictionary = _floating_texts.pop_front()
		var old_n: Node = old["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()
	var lbl := Label3D.new()
	lbl.text = text
	lbl.modulate = color
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 30
	lbl.pixel_size = 0.011
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.04, 0.06, 0.95)
	add_child(lbl)
	lbl.global_position = world_pos + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	_floating_texts.append({"node": lbl, "life": 0.85, "max_life": 0.85})


func _spawn_loot_orb(world_pos: Vector3, heal_amt: float, gold_amt: int, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36 if gold_amt > 0 else 0.28
	sm.height = sm.radius * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = world_pos
	_dropped_orbs.append({"node": mi, "heal": heal_amt, "gold": gold_amt, "life": 25.0, "base_y": world_pos.y})


func get_active_boss() -> Node3D:
	if _hero_ref == null:
		return null
	var best: Node3D = null
	var best_d: float = 28.0
	for b in all_bosses:
		if not is_instance_valid(b) or not b.is_alive():
			continue
		var d: float = Vector2(b.global_position.x - _hero_ref.global_position.x, b.global_position.z - _hero_ref.global_position.z).length()
		var st: int = int(b.get("state"))
		if d < best_d or (st == 1 or st == 2):
			if d < 40.0:
				best_d = d
				best = b
	return best


func get_minimap_markers() -> Array[Dictionary]:
	return _camp_markers


func _physics_process(delta: float) -> void:
	# 1. Tick Projectiles (with Jolt wall obstacle block check)
	var w3d := get_world_3d()
	var space := w3d.direct_space_state if w3d != null else null
	var i: int = _projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = _projectiles[i]
		var node: MeshInstance3D = p["node"] as MeshInstance3D
		if not is_instance_valid(node):
			_projectiles.remove_at(i)
			i -= 1
			continue
		var prev_pos: Vector3 = node.global_position
		var step: float = float(p["speed"]) * delta
		var dir: Vector3 = p["dir"] as Vector3
		var next_pos: Vector3 = prev_pos + dir * step
		var hit_wall: bool = false
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var rh: Dictionary = space.intersect_ray(q)
			if not rh.is_empty():
				var col_obj = rh["collider"]
				if col_obj != _terrain_body and col_obj != _hero_ref:
					next_pos = rh["position"] as Vector3
					hit_wall = true
		node.global_position = next_pos
		p["remaining"] = float(p["remaining"]) - step
		var remove_me: bool = hit_wall or (float(p["remaining"]) <= 0.0)

		if bool(p["from_hero"]):
			var pos: Vector3 = node.global_position
			var hit_monster: bool = false
			for m in all_monsters:
				if not is_instance_valid(m) or not m.is_alive():
					continue
				var hit_r: float = 1.65 if m.is_boss else 0.95
				if Vector2(m.global_position.x - pos.x, m.global_position.z - pos.z).length() <= hit_r:
					hit_monster = true
					var exp_r: float = float(p["explode_radius"])
					if bool(p.get("use_combat_comp", false)):
						var atk_c: Node = p.get("combat_comp", null)
						var p_fx: Resource = p.get("primary_fx", null)
						var s_fx: Resource = p.get("secondary_fx", null)
						var dt: int = int(p.get("damage_type", 0))
						var bc: float = float(p.get("bonus_crit", 0.0))
						if exp_r > 0.1:
							_apply_combat_aoe(pos, exp_r, float(p["damage"]), dt, bc, p_fx, s_fx, atk_c, p["color"] as Color)
						else:
							var ec: Node = m.call("get_combat_component") if m.has_method("get_combat_component") else null
							if atk_c != null and ec != null:
								atk_c.call("deal_damage_to", ec, float(p["damage"]), dt, true, bc, dir, p_fx, s_fx)
							else:
								m.take_damage(float(p["damage"]), false, dir)
					elif exp_r > 0.1:
						apply_hero_damage_in_radius(pos, exp_r, float(p["damage"]), float(p["crit_chance"]), str(p["debuff"]), p["color"] as Color)
					else:
						var is_c: bool = randf() < float(p["crit_chance"])
						var dmg: float = float(p["damage"]) * (1.75 if is_c else 1.0)
						m.take_damage(dmg, is_c, dir)
						if str(p["debuff"]) == "burn":
							m.apply_debuff("burn", 3.0, float(p["damage"]) * 0.2)
					remove_me = true
					break
			# Guard `not hit_monster` prevents double AoE damage when hitting a monster & wall on the same frame!
			if remove_me and not hit_monster and float(p["explode_radius"]) > 0.1 and (hit_wall or float(p["remaining"]) <= 0.0):
				if bool(p.get("use_combat_comp", false)):
					_apply_combat_aoe(node.global_position, float(p["explode_radius"]), float(p["damage"]), int(p.get("damage_type", 0)), float(p.get("bonus_crit", 0.0)), p.get("primary_fx", null), p.get("secondary_fx", null), p.get("combat_comp", null), p["color"] as Color)
				else:
					apply_hero_damage_in_radius(node.global_position, float(p["explode_radius"]), float(p["damage"]), float(p["crit_chance"]), str(p["debuff"]), p["color"] as Color)
		else:
			if _hero_ref != null and is_hero_alive():
				var pos: Vector3 = node.global_position
				if Vector2(_hero_ref.global_position.x - pos.x, _hero_ref.global_position.z - pos.z).length() <= 1.05:
					var src = p["source_mob"]
					var sname: String = str(src.display_name) if (src != null and is_instance_valid(src)) else "Quái"
					var dealt: float = damage_hero(float(p["damage"]), str(p["debuff"]), sname, src as Node3D)
					if dealt > 0.0 and src != null and is_instance_valid(src) and float(src.lifesteal_ratio) > 0.0:
						src.call("heal_amount", dealt * float(src.lifesteal_ratio))
					remove_me = true

		if remove_me:
			node.queue_free()
			_projectiles.remove_at(i)
		i -= 1

	# 1b. Tick Falling 3D Meteors
	var m_idx: int = _falling_meteors.size() - 1
	while m_idx >= 0:
		var fm: Dictionary = _falling_meteors[m_idx]
		fm["t"] = float(fm["t"]) + delta
		var p_ratio: float = clampf(float(fm["t"]) / maxf(0.05, float(fm["dur"])), 0.0, 1.0)
		var mnode: Node3D = fm["node"] as Node3D
		var ret: Node3D = fm["reticle"] as Node3D
		if is_instance_valid(mnode):
			mnode.global_position = (fm["start"] as Vector3).lerp(fm["target"] as Vector3, p_ratio)
			mnode.rotation.y += delta * 9.0
		if p_ratio >= 1.0:
			var tpt: Vector3 = fm["target"] as Vector3
			var hits: int = 0
			if bool(fm.get("use_combat_comp", false)):
				hits = _apply_combat_aoe(tpt, float(fm["radius"]), float(fm["damage"]), int(fm.get("damage_type", 1)), float(fm["crit"]), fm.get("primary_fx", null), fm.get("secondary_fx", null), fm.get("combat_comp", null), fm.get("color", Color(0.98, 0.26, 0.78)) as Color)
			else:
				hits = apply_hero_damage_in_radius(tpt, float(fm["radius"]), float(fm["damage"]), float(fm["crit"]), "burn", Color(0.98, 0.26, 0.78))
			var cb: Callable = fm["cb"] as Callable
			if cb.is_valid():
				cb.call(hits)
			if is_instance_valid(mnode):
				mnode.queue_free()
			if is_instance_valid(ret):
				ret.queue_free()
			_falling_meteors.remove_at(m_idx)
		m_idx -= 1

	# 2. Tick AoE Bursts
	var b_idx: int = _aoe_bursts.size() - 1
	while b_idx >= 0:
		var ab: Dictionary = _aoe_bursts[b_idx]
		var n: Node3D = ab["node"] as Node3D
		var mat: StandardMaterial3D = ab["mat"] as StandardMaterial3D
		var wmat: StandardMaterial3D = ab.get("wmat", null) as StandardMaterial3D
		ab["life"] = float(ab["life"]) - delta
		var ratio: float = clampf(float(ab["life"]) / float(ab["max_life"]), 0.0, 1.0)
		if is_instance_valid(n) and is_instance_valid(mat):
			var sc: float = 1.0 + (1.0 - ratio) * 0.26
			n.scale = Vector3(sc, maxf(0.15, ratio * 1.15), sc)
			var c: Color = mat.albedo_color
			c.a = ratio * 0.52
			mat.albedo_color = c
			if wmat != null and is_instance_valid(wmat):
				var wc: Color = wmat.albedo_color
				wc.a = ratio * 0.85
				wmat.albedo_color = wc
		if float(ab["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_aoe_bursts.remove_at(b_idx)
		b_idx -= 1

	# 2b. Tick Weapon Slash Arcs
	var s_idx: int = _slash_arcs.size() - 1
	while s_idx >= 0:
		var sa: Dictionary = _slash_arcs[s_idx]
		var sn: MeshInstance3D = sa["node"] as MeshInstance3D
		var smat: StandardMaterial3D = sa["mat"] as StandardMaterial3D
		sa["life"] = float(sa["life"]) - delta
		var r: float = clampf(float(sa["life"]) / float(sa["max_life"]), 0.0, 1.0)
		if is_instance_valid(sn) and is_instance_valid(smat):
			var grow: float = 1.0 + (1.0 - r) * 0.45
			sn.scale = Vector3(0.85 * grow, 0.25, 1.15 * grow)
			sn.rotation.y += delta * 6.5
			var sc: Color = smat.albedo_color
			sc.a = r * 0.78
			smat.albedo_color = sc
		if float(sa["life"]) <= 0.0:
			if is_instance_valid(sn):
				sn.queue_free()
			_slash_arcs.remove_at(s_idx)
		s_idx -= 1

	# 2c. Gentle floating spin on nearby Camp & Boss Arena Crystals (< 75m from hero)
	var t_now: float = float(Time.get_ticks_msec()) * 0.0025
	var hx: float = _hero_ref.global_position.x if _hero_ref != null else 0.0
	var hz: float = _hero_ref.global_position.z if _hero_ref != null else 0.0
	for cr in _arena_crystals:
		if is_instance_valid(cr):
			var gp: Vector3 = cr.global_position
			var dx_c: float = gp.x - hx
			var dz_c: float = gp.z - hz
			if dx_c * dx_c + dz_c * dz_c <= 5625.0:
				cr.rotation.y = t_now * 0.9
				cr.position.y = (3.04 if cr.get_parent().name.begins_with("Camp") else 2.95) + sin(t_now * 1.4 + cr.position.x) * 0.14

	# 3. Tick Floating Texts
	var f_idx: int = _floating_texts.size() - 1
	while f_idx >= 0:
		var ft: Dictionary = _floating_texts[f_idx]
		var lbl: Label3D = ft["node"] as Label3D
		ft["life"] = float(ft["life"]) - delta
		if is_instance_valid(lbl):
			lbl.global_position.y += delta * 2.1
			var c: Color = lbl.modulate
			c.a = clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
			lbl.modulate = c
		if float(ft["life"]) <= 0.0:
			if is_instance_valid(lbl):
				lbl.queue_free()
			_floating_texts.remove_at(f_idx)
		f_idx -= 1

	# 4. Tick Dropped Orbs (auto-magnet & pickup within 2.5m)
	var o_idx: int = _dropped_orbs.size() - 1
	while o_idx >= 0:
		var orb: Dictionary = _dropped_orbs[o_idx]
		var onode: MeshInstance3D = orb["node"] as MeshInstance3D
		orb["life"] = float(orb["life"]) - delta
		var picked: bool = false
		if is_instance_valid(onode):
			onode.global_position.y = float(orb["base_y"]) + sin(Time.get_ticks_msec() * 0.006) * 0.15
			if _hero_ref != null and is_hero_alive():
				var d: float = Vector2(onode.global_position.x - _hero_ref.global_position.x, onode.global_position.z - _hero_ref.global_position.z).length()
				if d < 5.5:
					var pull := Vector3(_hero_ref.global_position.x - onode.global_position.x, 0.0, _hero_ref.global_position.z - onode.global_position.z).normalized()
					onode.global_position += pull * 12.0 * delta
				if d <= 1.8:
					orb_picked_up.emit(float(orb["heal"]), int(orb["gold"]))
					picked = true
		if picked or float(orb["life"]) <= 0.0:
			if is_instance_valid(onode):
				onode.queue_free()
			_dropped_orbs.remove_at(o_idx)
		o_idx -= 1
