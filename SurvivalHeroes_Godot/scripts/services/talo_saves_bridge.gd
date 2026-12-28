extends Node

signal named_save_loaded(save_name: String, found: bool, content_json: String)
signal named_save_completed(save_name: String, success: bool, message: String)


func load_named_save_async(save_name: String) -> void:
	var saves: Array[TaloGameSave] = await Talo.saves.get_saves()
	var match_save := _find_save_by_name(saves, save_name)
	if match_save == null or not (match_save.content is Dictionary) or match_save.content.is_empty():
		named_save_loaded.emit(save_name, false, "")
		return

	named_save_loaded.emit(save_name, true, JSON.stringify(match_save.content))


func save_named_save_async(save_name: String, content_json: String) -> void:
	var parsed: Variant = JSON.parse_string(content_json)
	if not (parsed is Dictionary):
		named_save_completed.emit(save_name, false, "Dữ liệu JSON không hợp lệ.")
		return

	var content_dict: Dictionary = parsed

	if Talo.saves.all.is_empty():
		await Talo.saves.get_saves()

	var existing := _find_save_by_name(Talo.saves.all, save_name)
	if existing == null:
		var created: TaloGameSave = await Talo.saves.create_save(save_name, content_dict)
		if created == null:
			named_save_completed.emit(save_name, false, "Talo từ chối tạo Save (kiểm tra quyền read/write:gameSaves).")
			return
		named_save_completed.emit(save_name, true, "Đã tạo & đồng bộ lên Talo Cloud!")
		return

	existing.content = content_dict
	existing.updated_at = TaloTimeUtils.get_current_datetime_string()

	if await Talo.is_offline() or existing.id <= 0:
		_sync_local_save_cache(existing)
		named_save_completed.emit(save_name, true, "Đã lưu cục bộ (Talo sẽ tự đồng bộ khi có mạng).")
		return

	var updated: TaloGameSave = await Talo.saves.replace_save_with_offline_save(existing)
	if updated == null:
		named_save_completed.emit(save_name, false, "Không cập nhật được Talo Save (kiểm tra quyền write:gameSaves).")
		return

	_sync_local_save_cache(updated)
	named_save_completed.emit(save_name, true, "Đã đồng bộ lên Talo Cloud!")


func _sync_local_save_cache(saved: TaloGameSave) -> void:
	# Cap nhat truc tiep all_saves va offline cache ma khong phu thuoc current_save (tranh loi Nil.id trong Talo 1.3.0)
	var all_saves: Array[TaloGameSave] = Talo.saves.all
	var replaced := false
	for i in range(all_saves.size()):
		if all_saves[i] != null and (all_saves[i].id == saved.id or all_saves[i].name == saved.name):
			all_saves[i] = saved
			replaced = true
			break
	if not replaced:
		all_saves.push_back(saved)

	if Talo.saves.current != null and Talo.saves.current.id == saved.id:
		Talo.saves.choose_save(saved, false)

	Talo.saves._saves_manager.update_offline_saves(saved)


func _find_save_by_name(saves: Array[TaloGameSave], target_name: String) -> TaloGameSave:
	for save in saves:
		if save != null and save.name == target_name:
			return save
	return null
