extends Label3D
class_name FloatingDamage3D

## ============================================================================
## SỐ SÁT THƯƠNG / HỒI MÁU 3D BAY LÊN & MỜ DẦN (FLOATING DAMAGE 3D)
## ============================================================================
## Phân màu rõ ràng theo loại phản hồi:
##   - PHYSICAL      : Trắng (Vật lý)
##   - MAGIC         : Xanh dương (Phép)
##   - CRIT          : Vàng lớn + dấu "!" (Chí mạng, hiệu ứng nảy scale mạnh)
##   - HEAL          : Xanh lá (Hồi máu)
##   - DOT_CURSE     : Tím (Sát thương theo giây / Nguyền rủa)
##   - SHIELD_ABSORB : Xanh ngọc (Khiên hấp thụ)
##   - EVADE         : Xanh băng sáng (Né đòn / I-Frame)

enum PopupKind {
	PHYSICAL = 0,
	MAGIC = 1,
	CRIT = 2,
	HEAL = 3,
	DOT_CURSE = 4,
	SHIELD_ABSORB = 5,
	EVADE = 6,
}

var _life: float = 0.92
var _max_life: float = 0.92
var _rise_speed: float = 2.15
var _drift_vel: Vector3 = Vector3.ZERO
var _base_scale: float = 1.0
var _is_crit_pop: bool = false


func configure(display_text: String, kind: int) -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 24
	outline_size = 9
	outline_modulate = Color(0.03, 0.03, 0.06, 0.96)
	pixel_size = 0.0115
	text = display_text

	match kind:
		PopupKind.PHYSICAL:
			modulate = Color(0.98, 0.98, 1.0, 1.0)
			font_size = 30
			_base_scale = 1.0
			_max_life = 0.85
		PopupKind.MAGIC:
			modulate = Color(0.32, 0.72, 1.0, 1.0)
			font_size = 31
			_base_scale = 1.04
			_max_life = 0.88
		PopupKind.CRIT:
			modulate = Color(1.0, 0.88, 0.16, 1.0)
			font_size = 42
			_base_scale = 1.32
			_is_crit_pop = true
			_max_life = 1.08
			_rise_speed = 2.55
		PopupKind.HEAL:
			modulate = Color(0.26, 1.0, 0.48, 1.0)
			font_size = 31
			_base_scale = 1.05
			_max_life = 0.92
		PopupKind.DOT_CURSE:
			modulate = Color(0.80, 0.36, 1.0, 1.0)
			font_size = 28
			_base_scale = 0.98
			_max_life = 0.86
		PopupKind.SHIELD_ABSORB:
			modulate = Color(0.38, 0.94, 1.0, 1.0)
			font_size = 28
			_base_scale = 0.98
			_max_life = 0.82
		PopupKind.EVADE:
			modulate = Color(0.55, 0.98, 1.0, 1.0)
			font_size = 32
			_base_scale = 1.12
			_max_life = 0.88

	_life = _max_life
	_drift_vel = Vector3(randf_range(-0.65, 0.65), 0.0, randf_range(-0.45, 0.45))
	scale = Vector3.ONE * (_base_scale * (1.42 if _is_crit_pop else 1.15))


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var ratio: float = clampf(_life / _max_life, 0.0, 1.0)
	var elapsed: float = _max_life - _life
	global_position += Vector3(_drift_vel.x, _rise_speed * (0.45 + 0.55 * ratio), _drift_vel.z) * delta

	# Pop-in scale punch trong 0.14s đầu cho cảm giác đòn đánh rõ lực
	if elapsed < 0.14:
		var t: float = elapsed / 0.14
		var punch: float = lerpf(1.48 if _is_crit_pop else 1.18, 1.0, t)
		scale = Vector3.ONE * (_base_scale * punch)
	else:
		scale = Vector3.ONE * _base_scale

	# Mờ dần mượt mà trong 40% thời gian cuối
	var alpha: float = clampf(ratio / 0.42, 0.0, 1.0)
	var c: Color = modulate
	c.a = alpha
	modulate = c
	var oc: Color = outline_modulate
	oc.a = alpha * 0.95
	outline_modulate = oc


static func spawn_at(parent_node: Node, world_pos: Vector3, display_text: String, kind: int) -> Label3D:
	if parent_node == null or not is_instance_valid(parent_node):
		return null
	var popup: Label3D = new()
	popup.configure(display_text, kind)
	parent_node.add_child(popup)
	popup.global_position = world_pos + Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
	return popup
