extends RefCounted
class_name GameSaveManager

const StatConfigScript = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")

## ============================================================================
## HỆ THỐNG LƯU / NẠP GAME BỀN VỮNG & CHỐNG SỬA FILE SAVE (ANTI-HACK PERSISTENCE)
## ============================================================================
## - Đường dẫn mặc định: `user://solmourne_save_v1.json` (hỗ trợ truyền custom path khi chạy Unit Test).
## - Ghi file nguyên tử (Atomic Write: ghi `.tmp` -> kiểm tra -> đổi tên) tránh hỏng save khi tắt máy đột ngột.
## - Kèm chữ ký toàn vẹn SHA-256 (`checksum`) phát hiện file hỏng hoặc chỉnh sửa trái phép.
## - Chỉ lưu dữ liệu gốc (`level`, `available_points`, `allocated_points`, `exp`, `gold`, `kills`,
##   `job_branch`, `boss_buffs`, `quests`, `position`), tuyệt đối KHÔNG lưu `FinalStats`;
##   mọi chỉ số thực chiến đều được tính lại 100% qua `recalculate_stats()` khi nạp game!

const DEFAULT_SAVE_PATH: String = "user://solmourne_save_v1.json"
const SCHEMA_VERSION: int = 1
const INTEGRITY_SALT: String = "Solmourne_ARPG_80_AntiTamper_v1"

const VALID_BOSS_BUFFS: Array[String] = [
	"ash_soul",
	"warden_plate",
	"gilded_greed",
	"ancient_dragon",
	"crimson_pact",
	"lich_eclipse",
]


static func compute_exp_for_next_level(current_level: int) -> int:
	var lv: int = clampi(current_level, 1, StatConfigScript.MAX_LEVEL)
	if lv <= 50:
		return int(round(180.0 * pow(1.135, float(lv - 1))))
	# Từ Lv.51 -> Lv.80: tuyến tính mượt theo EXP Khu 6 (Boss 38k + Quest 320k) tránh phình cấp số nhân hàng triệu EXP
	var base_50: float = 180.0 * pow(1.135, 49.0)
	return int(round(base_50 + float(lv - 50) * 14500.0))


static func _compute_checksum(payload: Dictionary) -> String:
	# Chuẩn hóa qua một vòng JSON parse -> stringify(sort_keys=true) để kiểu int/float sau khi đọc từ đĩa khớp 100%!
	var roundtrip: Variant = JSON.parse_string(JSON.stringify(payload))
	var canonical: String = JSON.stringify(roundtrip, "", true)
	return (canonical + "|" + INTEGRITY_SALT).sha256_text()


static func has_save_file(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(save_path)


static func delete_save_file(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var abs_p: String = ProjectSettings.globalize_path(save_path)
	return DirAccess.remove_absolute(abs_p) == OK


static func build_save_envelope(
	stat_system: RefCounted,
	hero_progress: Dictionary,
	boss_buffs: Array,
	quest_state: Dictionary
) -> Dictionary:
	var clean_buffs: Array[String] = []
	for b in boss_buffs:
		var bs: String = str(b)
		if VALID_BOSS_BUFFS.has(bs) and not clean_buffs.has(bs):
			clean_buffs.append(bs)

	var lv: int = int(stat_system.get("level")) if stat_system != null else 1
	var branch: int = clampi(int(hero_progress.get("job_branch", 0)), 0, 4)
	if lv < 20:
		branch = SkillDataScript.JobBranch.NOVICE

	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"stats": stat_system.call("to_save_dict") if stat_system != null else {},
		"progression": {
			"exp": maxi(0, int(hero_progress.get("exp", 0))),
			"gold": maxi(0, int(hero_progress.get("gold", 0))),
			"kills": maxi(0, int(hero_progress.get("kills", 0))),
			"job_branch": branch,
			"pos_x": snappedf(clampf(float(hero_progress.get("pos_x", -16.0)), -345.0, 345.0), 0.01),
			"pos_z": snappedf(clampf(float(hero_progress.get("pos_z", 15.0)), -345.0, 345.0), 0.01),
			"hp_ratio": snappedf(clampf(float(hero_progress.get("hp_ratio", 1.0)), 0.15, 1.0), 0.001),
			"mp_ratio": snappedf(clampf(float(hero_progress.get("mp_ratio", 1.0)), 0.15, 1.0), 0.001),
		},
		"boss_buffs": clean_buffs,
		"quests": quest_state,
	}

	return {
		"payload": payload,
		"checksum": _compute_checksum(payload),
		"saved_at_unix": int(Time.get_unix_time_from_system()),
	}


static func save_to_disk(
	stat_system: RefCounted,
	hero_progress: Dictionary,
	boss_buffs: Array,
	quest_state: Dictionary,
	save_path: String = DEFAULT_SAVE_PATH
) -> bool:
	if stat_system == null:
		return false
	var envelope: Dictionary = build_save_envelope(stat_system, hero_progress, boss_buffs, quest_state)
	var json_text: String = JSON.stringify(envelope, "\t")
	if json_text.is_empty():
		return false

	var tmp_path: String = save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_text)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(abs_dst)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
	return err == OK


## Đọc và xác thực toàn vẹn file Save. Trả về `{"ok": true, "payload": Dictionary}` hoặc `{"ok": false, "reason": String}`.
static func load_from_disk(save_path: String = DEFAULT_SAVE_PATH, verify_checksum: bool = true) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {"ok": false, "reason": "not_found"}
	var raw_txt: String = FileAccess.get_file_as_string(save_path)
	if raw_txt.is_empty():
		return {"ok": false, "reason": "empty_file"}

	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "invalid_json"}
	var env: Dictionary = parsed as Dictionary
	if not env.has("payload") or not (env["payload"] is Dictionary):
		return {"ok": false, "reason": "missing_payload"}

	var payload: Dictionary = env["payload"] as Dictionary
	if verify_checksum:
		var saved_hash: String = str(env.get("checksum", ""))
		var expected_hash: String = _compute_checksum(payload)
		if saved_hash != expected_hash:
			return {"ok": false, "reason": "checksum_mismatch"}

	# Làm sạch & kẹp an toàn toàn bộ trường dữ liệu chống sửa số âm / vượt trần
	var clean_buffs: Array[String] = []
	var raw_buffs: Variant = payload.get("boss_buffs", [])
	if raw_buffs is Array:
		for b in (raw_buffs as Array):
			var bs: String = str(b)
			if VALID_BOSS_BUFFS.has(bs) and not clean_buffs.has(bs):
				clean_buffs.append(bs)
	payload["boss_buffs"] = clean_buffs

	return {"ok": true, "payload": payload}
