@tool
extends MeshInstance3D

## Tấm bản đồ nền tham khảo 720x720m:
## - Chỉ hiện khi bạn mở trực tiếp file Nguoi1 / Nguoi2 / Nguoi3 trong Godot Editor để canh đường & địa danh.
## - Tự động ẩn khi ghép vào Map720_TeamMaster.tscn hoặc khi bấm Chạy Game (F5/F6).

func _ready() -> void:
	if not Engine.is_editor_hint():
		visible = false
		queue_free()
		return
	_update_editor_visibility()

func _enter_tree() -> void:
	if Engine.is_editor_hint():
		call_deferred("_update_editor_visibility")

func _update_editor_visibility() -> void:
	if not is_inside_tree():
		return
	var p := get_parent()
	if p != null and p.get_parent() != null and p.get_parent().name == "Map720_TeamMaster":
		visible = false
	else:
		visible = true
