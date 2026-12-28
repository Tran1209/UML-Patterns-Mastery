extends Node

signal login_completed(success: bool, error_code: int, message: String, verification_required: bool)
signal register_completed(success: bool, error_code: int, message: String)
signal forgot_password_completed(success: bool, error_code: int, message: String)
signal logout_completed()


func login_async(identifier: String, password: String) -> void:
	var res: PlayerAuthAPI.PlayerAuthLoginResult = await Talo.player_auth.login(identifier, password)
	if res == null:
		login_completed.emit(false, 0, "Không nhận được phản hồi từ Talo.", false)
		return
	var code: int = res.error.code if res.error != null else -1
	var msg: String = res.error.message if res.error != null else ""
	login_completed.emit(res.success, code, msg, res.verification_required)


func register_async(identifier: String, password: String, email: String = "") -> void:
	var res: PlayerAuthAPI.PlayerAuthResult = await Talo.player_auth.register(identifier, password, email, false)
	if res == null:
		register_completed.emit(false, 0, "Không nhận được phản hồi từ Talo.")
		return
	var code: int = res.error.code if res.error != null else -1
	var msg: String = res.error.message if res.error != null else ""
	register_completed.emit(res.success, code, msg)


func forgot_password_async(email: String) -> void:
	var res: PlayerAuthAPI.PlayerAuthResult = await Talo.player_auth.forgot_password(email)
	if res == null:
		forgot_password_completed.emit(false, 0, "Không nhận được phản hồi từ Talo.")
		return
	var code: int = res.error.code if res.error != null else -1
	var msg: String = res.error.message if res.error != null else ""
	forgot_password_completed.emit(res.success, code, msg)


func logout_async() -> void:
	if Talo.has_identity():
		await Talo.player_auth.logout()
		Talo.players.clear_identity()
	else:
		Talo.player_auth.session_manager.clear_session()
	logout_completed.emit()
