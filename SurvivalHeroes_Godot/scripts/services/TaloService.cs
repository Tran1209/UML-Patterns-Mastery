using System;
using System.Collections.Generic;
using System.Globalization;
using System.Threading.Tasks;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.Services;

/// <summary>
/// Autoload Singleton C# boc quanh plugin Talo chinh chu (addons/talo/talo_manager.gd).
/// Tu dong dong bo dinh danh nguoi choi va thuoc tinh ho so (ten, cap, EXP, Vang, Kim cuong, Huy hieu)
/// vao <see cref="PlayerProfileState.Instance"/>, co fallback offline an toan khi chua dien access_key.
/// </summary>
public partial class TaloService : Node, ITaloBackendService
{
	public static TaloService Instance { get; private set; }

	public bool IsPluginReady => _taloRoot != null && IsInstanceValid(_taloRoot);
	public bool HasAccessKey { get; private set; }
	public bool IsIdentified { get; private set; }

	public event Action<bool, string> IdentificationCompleted;

	// Prop keys luu tren Talo Player Props
	private const string PropDisplayName = "display_name";
	private const string PropLevel = "level";
	private const string PropExp = "exp";
	private const string PropLevelSchema = "level_v2";
	private const string PropGold = "gold";
	private const string PropDiamonds = "diamonds";
	private const string PropTokens = "tokens";

	private Node _taloRoot;
	private GodotObject _playersApi;
	private GodotObject _eventsApi;
	private Node _authBridge;
	private Node _savesBridge;
	private TaskCompletionSource<bool> _pendingIdentifyTcs;
	private TaskCompletionSource<AuthActionResult> _pendingLoginTcs;
	private TaskCompletionSource<AuthActionResult> _pendingRegisterTcs;
	private TaskCompletionSource<AuthActionResult> _pendingForgotTcs;
	private TaskCompletionSource<bool> _pendingLogoutTcs;
	private readonly Dictionary<string, TaskCompletionSource<string>> _pendingSaveLoads = new(StringComparer.OrdinalIgnoreCase);
	private readonly Dictionary<string, TaskCompletionSource<AuthActionResult>> _pendingSaveWrites = new(StringComparer.OrdinalIgnoreCase);
	private bool _signalsConnected;

	public override void _EnterTree()
	{
		Instance = this;
	}

	public override void _Ready()
	{
		InitializeAuthBridge();
		InitializeSavesBridge();
		TryBindTaloPlugin();
	}

	public override void _ExitTree()
	{
		if (Instance == this)
		{
			Instance = null;
		}
	}

	private bool TryBindTaloPlugin()
	{
		if (IsPluginReady) return true;

		_taloRoot = GetNodeOrNull<Node>("/root/Talo");
		if (_taloRoot == null)
		{
			GD.PushWarning("[TaloService] Chua tim thay Autoload /root/Talo. Hay bat plugin 'Talo Game Services'.");
			PlayerProfileState.Instance.SetSyncStatus(false, "Offline (Chưa bật plugin Talo)");
			return false;
		}

		Variant settingsVar = _taloRoot.Get("settings");
		if (settingsVar.VariantType == Variant.Type.Object)
		{
			GodotObject settingsObj = settingsVar.AsGodotObject();
			string key = settingsObj?.Get("access_key").AsString() ?? string.Empty;
			HasAccessKey = !string.IsNullOrWhiteSpace(key) && !key.Contains("PASTE_YOUR_TALO_ACCESS_KEY", StringComparison.OrdinalIgnoreCase);
		}

		Variant playersVar = _taloRoot.Get("players");
		if (playersVar.VariantType == Variant.Type.Object)
		{
			_playersApi = playersVar.AsGodotObject();
		}

		Variant eventsVar = _taloRoot.Get("events");
		if (eventsVar.VariantType == Variant.Type.Object)
		{
			_eventsApi = eventsVar.AsGodotObject();
		}

		ConnectPlayerSignals();

		if (!HasAccessKey)
		{
			PlayerProfileState.Instance.SetSyncStatus(false, "Offline (Điền access_key trong addons/talo/settings.cfg)");
		}

		return _playersApi != null;
	}

	private void InitializeAuthBridge()
	{
		if (_authBridge != null && IsInstanceValid(_authBridge)) return;

		Script bridgeScript = ResourceLoader.Load<Script>("res://scripts/services/talo_auth_bridge.gd");
		if (bridgeScript == null)
		{
			GD.PushWarning("[TaloService] Khong tai duoc talo_auth_bridge.gd.");
			return;
		}

		_authBridge = new Node { Name = "TaloAuthBridge" };
		_authBridge.SetScript(bridgeScript);
		AddChild(_authBridge);

		_authBridge.Connect("login_completed", Callable.From<bool, int, string, bool>(OnAuthLoginCompleted));
		_authBridge.Connect("register_completed", Callable.From<bool, int, string>(OnAuthRegisterCompleted));
		_authBridge.Connect("forgot_password_completed", Callable.From<bool, int, string>(OnAuthForgotCompleted));
		_authBridge.Connect("logout_completed", Callable.From(OnAuthLogoutCompleted));
	}

	private void InitializeSavesBridge()
	{
		if (_savesBridge != null && IsInstanceValid(_savesBridge)) return;

		Script bridgeScript = ResourceLoader.Load<Script>("res://scripts/services/talo_saves_bridge.gd");
		if (bridgeScript == null)
		{
			GD.PushWarning("[TaloService] Khong tai duoc talo_saves_bridge.gd.");
			return;
		}

		_savesBridge = new Node { Name = "TaloSavesBridge" };
		_savesBridge.SetScript(bridgeScript);
		AddChild(_savesBridge);

		_savesBridge.Connect("named_save_loaded", Callable.From<string, bool, string>(OnNamedSaveLoaded));
		_savesBridge.Connect("named_save_completed", Callable.From<string, bool, string>(OnNamedSaveCompleted));
	}

	private void ConnectPlayerSignals()
	{
		if (_signalsConnected || _playersApi == null) return;

		_playersApi.Connect("identified", Callable.From<GodotObject>(OnTaloPlayerIdentified));
		_playersApi.Connect("identification_failed", Callable.From<GodotObject>(OnTaloIdentificationFailed));
		_playersApi.Connect("player_updated", Callable.From<bool>(OnTaloPlayerUpdated));
		_signalsConnected = true;
	}

	/// <summary>
	/// Dinh danh nguoi choi voi Talo (vi du: service = "username", identifier = "trung_kien_01").
	/// Neu chua dien access_key thi chuyen em ai sang che do local/offline ma khong bao loi.
	/// </summary>
	public async Task<bool> IdentifyPlayerAsync(string identifier, string service = "username")
	{
		if (string.IsNullOrWhiteSpace(identifier))
		{
			identifier = PlayerProfileState.Instance.Identifier;
		}

		if (!TryBindTaloPlugin())
		{
			IdentificationCompleted?.Invoke(false, "Plugin Talo chưa sẵn sàng (chạy chế độ Offline).");
			return false;
		}

		if (!HasAccessKey)
		{
			string msg = "Chế độ Offline: hãy điền access_key vào addons/talo/settings.cfg để bật đồng bộ Talo.";
			GD.Print($"[TaloService] {msg}");
			PlayerProfileState.Instance.SetSyncStatus(false, "Offline (Chưa cấu hình Talo Key)");
			IdentificationCompleted?.Invoke(false, msg);
			return false;
		}

		// Neu da dinh danh dung nguoi choi nay truoc do -> dong bo lai tu current_player
		if (IsIdentified && _taloRoot.Call("has_identity").AsBool())
		{
			PullOrSeedProfileFromCurrentPlayer(identifier);
			IdentificationCompleted?.Invoke(true, $"Đã đồng bộ Talo ({PlayerProfileState.Instance.DisplayName})");
			return true;
		}

		var identifyTcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingIdentifyTcs = identifyTcs;
		GD.Print($"[TaloService] Dang dinh danh nguoi choi Talo: {service}:{identifier}...");
		_playersApi.Call("identify", service, identifier);

		Task completed = await Task.WhenAny(identifyTcs.Task, Task.Delay(8000));
		if (completed != identifyTcs.Task)
		{
			if (_pendingIdentifyTcs == identifyTcs) _pendingIdentifyTcs = null;
			string timeoutMsg = "Talo quá thời gian phản hồi — tạm dùng hồ sơ Offline.";
			GD.PushWarning($"[TaloService] {timeoutMsg}");
			PlayerProfileState.Instance.SetSyncStatus(false, "Offline (Timeout kết nối Talo)");
			IdentificationCompleted?.Invoke(false, timeoutMsg);
			return false;
		}

		return await identifyTcs.Task;
	}

	/// <summary>
	/// Dang nhap bang Talo Player Auth (identifier + password).
	/// Neu Talo chua cau hinh key/offline thi fallback dinh danh cuc bo de nguoi choi van vao sanh test duoc.
	/// </summary>
	public async Task<AuthActionResult> LoginAsync(string identifier, string password)
	{
		string cleanId = (identifier ?? string.Empty).Trim();
		if (string.IsNullOrWhiteSpace(cleanId) || string.IsNullOrWhiteSpace(password))
		{
			return new AuthActionResult(false, "Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu.");
		}

		if (!TryBindTaloPlugin() || !HasAccessKey)
		{
			bool isDifferentUser = !string.Equals(PlayerProfileState.Instance.Identifier, cleanId, StringComparison.OrdinalIgnoreCase);
			ApplyLocalOfflineLogin(cleanId, resetLevel: isDifferentUser);
			return new AuthActionResult(true, $"Đăng nhập Offline thành công ({cleanId}).");
		}

		InitializeAuthBridge();
		if (_authBridge == null)
		{
			return new AuthActionResult(false, "Không khởi tạo được cầu nối xác thực Talo.");
		}

		var loginTcs = new TaskCompletionSource<AuthActionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingLoginTcs = loginTcs;
		GD.Print($"[TaloService] Dang nhap Talo Player Auth: {cleanId}...");
		_authBridge.Call("login_async", cleanId, password);

		Task finished = await Task.WhenAny(loginTcs.Task, Task.Delay(10000));
		if (finished != loginTcs.Task)
		{
			if (_pendingLoginTcs == loginTcs) _pendingLoginTcs = null;
			return new AuthActionResult(false, "Talo quá thời gian phản hồi. Vui lòng thử lại.");
		}

		return await loginTcs.Task;
	}

	/// <summary>
	/// Dang ky tai khoan moi qua Talo Player Auth.
	/// </summary>
	public async Task<AuthActionResult> RegisterAsync(string identifier, string password, string email = "")
	{
		string cleanId = (identifier ?? string.Empty).Trim();
		string cleanEmail = (email ?? string.Empty).Trim();
		if (string.IsNullOrWhiteSpace(cleanId) || string.IsNullOrWhiteSpace(password))
		{
			return new AuthActionResult(false, "Vui lòng nhập tên đăng nhập và mật khẩu.");
		}

		if (password.Length < 6)
		{
			return new AuthActionResult(false, "Mật khẩu cần ít nhất 6 ký tự.");
		}

		PlayerProfileState.Instance.ResetLevelProgress();

		if (!TryBindTaloPlugin() || !HasAccessKey)
		{
			ApplyLocalOfflineLogin(cleanId, resetLevel: true);
			return new AuthActionResult(true, $"Đăng ký Offline thành công ({cleanId}).");
		}

		InitializeAuthBridge();
		if (_authBridge == null)
		{
			return new AuthActionResult(false, "Không khởi tạo được cầu nối xác thực Talo.");
		}

		var regTcs = new TaskCompletionSource<AuthActionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingRegisterTcs = regTcs;
		GD.Print($"[TaloService] Dang ky tai khoan Talo: {cleanId}...");
		_authBridge.Call("register_async", cleanId, password, cleanEmail);

		Task finished = await Task.WhenAny(regTcs.Task, Task.Delay(10000));
		if (finished != regTcs.Task)
		{
			if (_pendingRegisterTcs == regTcs) _pendingRegisterTcs = null;
			return new AuthActionResult(false, "Talo quá thời gian phản hồi khi đăng ký.");
		}

		return await regTcs.Task;
	}

	/// <summary>
	/// Gui yeu cau quen mat khau qua Talo Player Auth.
	/// </summary>
	public async Task<AuthActionResult> RequestPasswordResetAsync(string email)
	{
		string cleanEmail = (email ?? string.Empty).Trim();
		if (string.IsNullOrWhiteSpace(cleanEmail) || !cleanEmail.Contains('@'))
		{
			return new AuthActionResult(false, "Vui lòng nhập địa chỉ Email hợp lệ vào ô tài khoản để khôi phục.");
		}

		if (!TryBindTaloPlugin() || !HasAccessKey)
		{
			return new AuthActionResult(false, "Tính năng Quên mật khẩu cần kết nối Talo Online.");
		}

		InitializeAuthBridge();
		if (_authBridge == null)
		{
			return new AuthActionResult(false, "Không khởi tạo được cầu nối xác thực Talo.");
		}

		var forgotTcs = new TaskCompletionSource<AuthActionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingForgotTcs = forgotTcs;
		_authBridge.Call("forgot_password_async", cleanEmail);

		Task finished = await Task.WhenAny(forgotTcs.Task, Task.Delay(10000));
		if (finished != forgotTcs.Task)
		{
			if (_pendingForgotTcs == forgotTcs) _pendingForgotTcs = null;
			return new AuthActionResult(false, "Quá thời gian gửi yêu cầu khôi phục mật khẩu.");
		}

		return await forgotTcs.Task;
	}

	/// <summary>
	/// Dang xuat khoi phien Talo hien tai va xoa dinh danh de quay ve man hinh Dang nhap.
	/// </summary>
	public async Task LogoutAsync()
	{
		GD.Print("[TaloService] Dang xuat tai khoan...");

		if (TryBindTaloPlugin() && HasAccessKey)
		{
			InitializeAuthBridge();
			if (_authBridge != null)
			{
				var logoutTcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
				_pendingLogoutTcs = logoutTcs;
				_authBridge.Call("logout_async");

				await Task.WhenAny(logoutTcs.Task, Task.Delay(3500));
				if (_pendingLogoutTcs == logoutTcs) _pendingLogoutTcs = null;
			}
		}

		IsIdentified = false;
		PlayerProfileState.Instance.ResetLevelProgress();
		PlayerProfileState.Instance.SetSyncStatus(false, "Đã đăng xuất");
	}

	private void OnAuthLogoutCompleted()
	{
		_pendingLogoutTcs?.TrySetResult(true);
		_pendingLogoutTcs = null;
	}

	public Task<string> LoadAetherSaveJsonAsync() => LoadNamedSaveJsonAsync("aether_circuit");

	public Task<AuthActionResult> SaveAetherSaveJsonAsync(string contentJson) => SaveNamedSaveJsonAsync("aether_circuit", contentJson);

	public Task<string> LoadInventorySaveJsonAsync() => LoadNamedSaveJsonAsync("inventory_data");

	public Task<AuthActionResult> SaveInventorySaveJsonAsync(string contentJson) => SaveNamedSaveJsonAsync("inventory_data", contentJson);

	private async Task<string> LoadNamedSaveJsonAsync(string saveName)
	{
		if (!TryBindTaloPlugin() || !HasAccessKey || !IsIdentified)
		{
			return null;
		}

		InitializeSavesBridge();
		if (_savesBridge == null) return null;

		var loadTcs = new TaskCompletionSource<string>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingSaveLoads[saveName] = loadTcs;
		_savesBridge.Call("load_named_save_async", saveName);

		Task finished = await Task.WhenAny(loadTcs.Task, Task.Delay(8000));
		if (finished != loadTcs.Task)
		{
			_pendingSaveLoads.Remove(saveName);
			return null;
		}

		return await loadTcs.Task;
	}

	private async Task<AuthActionResult> SaveNamedSaveJsonAsync(string saveName, string contentJson)
	{
		if (string.IsNullOrWhiteSpace(contentJson))
		{
			return new AuthActionResult(false, "Dữ liệu lưu trống.");
		}

		if (!TryBindTaloPlugin() || !HasAccessKey || !IsIdentified)
		{
			return new AuthActionResult(false, "Chế độ Offline — đã lưu cục bộ trên máy.");
		}

		InitializeSavesBridge();
		if (_savesBridge == null)
		{
			return new AuthActionResult(false, "Chưa khởi tạo cầu nối Talo Saves.");
		}

		var saveTcs = new TaskCompletionSource<AuthActionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
		_pendingSaveWrites[saveName] = saveTcs;
		_savesBridge.Call("save_named_save_async", saveName, contentJson);

		Task finished = await Task.WhenAny(saveTcs.Task, Task.Delay(8000));
		if (finished != saveTcs.Task)
		{
			_pendingSaveWrites.Remove(saveName);
			return new AuthActionResult(false, "Talo Cloud Saves quá thời gian phản hồi.");
		}

		return await saveTcs.Task;
	}

	private void OnNamedSaveLoaded(string saveName, bool found, string contentJson)
	{
		if (_pendingSaveLoads.TryGetValue(saveName, out TaskCompletionSource<string> tcs))
		{
			_pendingSaveLoads.Remove(saveName);
			tcs.TrySetResult(found ? contentJson : null);
		}
	}

	private void OnNamedSaveCompleted(string saveName, bool success, string message)
	{
		if (_pendingSaveWrites.TryGetValue(saveName, out TaskCompletionSource<AuthActionResult> tcs))
		{
			_pendingSaveWrites.Remove(saveName);
			tcs.TrySetResult(new AuthActionResult(success, message));
		}
	}

	private void OnAuthLoginCompleted(bool success, int errorCode, string message, bool verificationRequired)
	{
		AuthActionResult result = success
			? new AuthActionResult(true, verificationRequired ? "Tài khoản yêu cầu mã xác minh email." : "Đăng nhập thành công!", verificationRequired)
			: new AuthActionResult(false, LocalizeAuthError(errorCode, message));

		_pendingLoginTcs?.TrySetResult(result);
		_pendingLoginTcs = null;
	}

	private void OnAuthRegisterCompleted(bool success, int errorCode, string message)
	{
		AuthActionResult result = success
			? new AuthActionResult(true, "Đăng ký tài khoản thành công!")
			: new AuthActionResult(false, LocalizeAuthError(errorCode, message));

		_pendingRegisterTcs?.TrySetResult(result);
		_pendingRegisterTcs = null;
	}

	private void OnAuthForgotCompleted(bool success, int errorCode, string message)
	{
		AuthActionResult result = success
			? new AuthActionResult(true, "Đã gửi mã khôi phục mật khẩu tới email của bạn.")
			: new AuthActionResult(false, LocalizeAuthError(errorCode, message));

		_pendingForgotTcs?.TrySetResult(result);
		_pendingForgotTcs = null;
	}

	private static void ApplyLocalOfflineLogin(string identifier, bool resetLevel = false)
	{
		PlayerProfileState profile = PlayerProfileState.Instance;
		string displayName = string.Equals(identifier, "trung_kien_01", StringComparison.OrdinalIgnoreCase)
			? "Trung Kiên"
			: identifier;
		int level = resetLevel ? PlayerProfileState.DefaultStartingLevel : profile.Level;
		float exp = resetLevel ? PlayerProfileState.DefaultStartingExpPercent : profile.ExpPercent;
		profile.ApplyProfile(identifier, displayName, level, exp, profile.Gold, profile.Diamonds, profile.Tokens, false, "Offline");
	}

	private static string LocalizeAuthError(int errorCode, string rawMessage)
	{
		return errorCode switch
		{
			1 => "Sai tên đăng nhập hoặc mật khẩu.",
			4 => "Tên đăng nhập đã tồn tại. Hãy chọn tên khác.",
			11 => "Địa chỉ Email không hợp lệ.",
			14 => "Email này đã được sử dụng cho tài khoản khác.",
			15 => "Tên đăng nhập chứa từ ngữ không hợp lệ.",
			_ => string.IsNullOrWhiteSpace(rawMessage)
				? "Không thể xác thực (kiểm tra quyền read/write:playerAuth của Talo API key)."
				: rawMessage
		};
	}

	private void OnTaloPlayerIdentified(GodotObject playerAlias)
	{
		IsIdentified = true;
		string identifier = playerAlias?.Get("identifier").AsString() ?? PlayerProfileState.Instance.Identifier;
		PullOrSeedProfileFromCurrentPlayer(identifier);
		SyncAetherSaveOnIdentifyAsync();

		string msg = $"Đã kết nối Talo: {PlayerProfileState.Instance.DisplayName}";
		GD.Print($"[TaloService] {msg}");
		_pendingIdentifyTcs?.TrySetResult(true);
		_pendingIdentifyTcs = null;
		IdentificationCompleted?.Invoke(true, msg);
	}

	private async void SyncAetherSaveOnIdentifyAsync()
	{
		string aetherJson = await LoadAetherSaveJsonAsync();
		if (!string.IsNullOrWhiteSpace(aetherJson) && AetherCircuitState.Instance.TryLoadFromJson(aetherJson))
		{
			GD.Print("[TaloService] Da tai du lieu Mach Aether tu Talo Cloud Saves.");
		}

		string invJson = await LoadInventorySaveJsonAsync();
		if (!string.IsNullOrWhiteSpace(invJson) && InventoryState.Instance.TryLoadFromJson(invJson))
		{
			GD.Print("[TaloService] Da tai du lieu Tui Do tu Talo Cloud Saves.");
		}
	}

	private void OnTaloIdentificationFailed(GodotObject errorObj)
	{
		IsIdentified = false;
		string detail = "Không thể kết nối Talo";
		if (errorObj != null && errorObj.HasMethod("get_string"))
		{
			string s = errorObj.Call("get_string").AsString();
			if (!string.IsNullOrWhiteSpace(s)) detail = s;
		}
		else if (errorObj != null)
		{
			detail = errorObj.ToString();
		}
		string msg = $"Talo Offline ({detail}) — dùng dữ liệu cục bộ.";
		GD.PushWarning($"[TaloService] {msg}");
		PlayerProfileState.Instance.SetSyncStatus(false, "Offline (Lỗi xác thực Talo)");
		_pendingIdentifyTcs?.TrySetResult(false);
		_pendingIdentifyTcs = null;
		IdentificationCompleted?.Invoke(false, msg);
	}

	private void OnTaloPlayerUpdated(bool success)
	{
		if (success)
		{
			GD.Print("[TaloService] Dong bo ho so nguoi choi len Talo thanh cong.");
			PlayerProfileState.Instance.SetSyncStatus(true, "Talo Online");
		}
		else
		{
			GD.PushWarning("[TaloService] Dong bo ho so len Talo chua thanh cong (se thu lai khi co mang).");
		}
	}

	private void PullOrSeedProfileFromCurrentPlayer(string identifier)
	{
		GodotObject player = GetCurrentTaloPlayer();
		if (player == null) return;

		PlayerProfileState profile = PlayerProfileState.Instance;

		string rawName = GetPlayerProp(player, PropDisplayName);
		string rawLevel = GetPlayerProp(player, PropLevel);
		string rawExp = GetPlayerProp(player, PropExp);
		string rawLevelSchema = GetPlayerProp(player, PropLevelSchema);
		string rawGold = GetPlayerProp(player, PropGold);
		string rawDiamonds = GetPlayerProp(player, PropDiamonds);
		string rawTokens = GetPlayerProp(player, PropTokens);

		bool isNewPlayerProfile = string.IsNullOrWhiteSpace(rawGold) && string.IsNullOrWhiteSpace(rawLevel);

		if (isNewPlayerProfile)
		{
			// Nguoi choi moi tren Talo: bat dau tu Level 1 (0% EXP), giu ten hien thi theo identifier (tru tai khoan mac dinh trung_kien_01)
			string defaultDisplayName = string.Equals(identifier, "trung_kien_01", StringComparison.OrdinalIgnoreCase)
				? "Trung Kiên"
				: identifier;
			profile.ApplyProfile(
				identifier,
				defaultDisplayName,
				PlayerProfileState.DefaultStartingLevel,
				PlayerProfileState.DefaultStartingExpPercent,
				profile.Gold,
				profile.Diamonds,
				profile.Tokens,
				true,
				"Talo Online (Khởi tạo hồ sơ)");
			PushProfilePropsToCloud();
			return;
		}

		string displayName = string.IsNullOrWhiteSpace(rawName) ? profile.DisplayName : rawName;
		int level = TryParseInt(rawLevel, PlayerProfileState.DefaultStartingLevel);
		float exp = TryParseFloat(rawExp, PlayerProfileState.DefaultStartingExpPercent);
		int gold = TryParseInt(rawGold, profile.Gold);
		int diamonds = TryParseInt(rawDiamonds, profile.Diamonds);
		int tokens = TryParseInt(rawTokens, profile.Tokens);

		// Chuyen cac tai khoan cu tung bi gan cung du lieu mau Lv.30 (68% EXP) ve Lv.1 (0% EXP)
		bool isLegacyMockLevel = string.IsNullOrWhiteSpace(rawLevelSchema)
			&& level == 30
			&& MathF.Abs(exp - 68f) < 0.05f;
		if (isLegacyMockLevel)
		{
			level = PlayerProfileState.DefaultStartingLevel;
			exp = PlayerProfileState.DefaultStartingExpPercent;
		}

		profile.ApplyProfile(identifier, displayName, level, exp, gold, diamonds, tokens, true, "Talo Online");

		if (isLegacyMockLevel || string.IsNullOrWhiteSpace(rawLevelSchema))
		{
			PushProfilePropsToCloud();
		}
	}

	/// <summary>
	/// Day toan bo ho so hien tai (ten, cap, EXP, Vang, Kim cuong, Huy hieu) len Talo trong 1 request gop.
	/// </summary>
	public void PushProfilePropsToCloud()
	{
		GodotObject player = GetCurrentTaloPlayer();
		if (player == null || _playersApi == null || !HasAccessKey) return;

		PlayerProfileState profile = PlayerProfileState.Instance;
		player.Call("set_prop", PropDisplayName, profile.DisplayName, false);
		player.Call("set_prop", PropLevel, profile.Level.ToString(CultureInfo.InvariantCulture), false);
		player.Call("set_prop", PropExp, profile.ExpPercent.ToString("0.##", CultureInfo.InvariantCulture), false);
		player.Call("set_prop", PropLevelSchema, "1", false);
		player.Call("set_prop", PropGold, profile.Gold.ToString(CultureInfo.InvariantCulture), false);
		player.Call("set_prop", PropDiamonds, profile.Diamonds.ToString(CultureInfo.InvariantCulture), false);
		player.Call("set_prop", PropTokens, profile.Tokens.ToString(CultureInfo.InvariantCulture), false);

		_playersApi.Call("debounce_update");
	}

	/// <summary>
	/// Cap nhat tien te trong <see cref="PlayerProfileState"/> va tu dong dong bo len Talo neu dang Online.
	/// </summary>
	public bool TryAdjustCurrencyAndSync(CurrencyType type, int delta)
	{
		if (!PlayerProfileState.Instance.AddCurrency(type, delta))
		{
			return false;
		}

		PushProfilePropsToCloud();
		return true;
	}

	/// <summary>
	/// Ghi nhan su kien game len Talo Events API (an toan khi offline/chua dinh danh).
	/// </summary>
	public void TrackEvent(string eventName, IDictionary<string, string> props = null)
	{
		if (string.IsNullOrWhiteSpace(eventName) || !IsIdentified || _eventsApi == null || !HasAccessKey)
		{
			return;
		}

		var gdProps = new Godot.Collections.Dictionary<string, string>();
		if (props != null)
		{
			foreach (KeyValuePair<string, string> kv in props)
			{
				gdProps[kv.Key] = kv.Value ?? string.Empty;
			}
		}

		_eventsApi.Call("track", eventName, gdProps);
	}

	private GodotObject GetCurrentTaloPlayer()
	{
		if (!IsPluginReady) return null;
		Variant playerVar = _taloRoot.Get("current_player");
		return playerVar.VariantType == Variant.Type.Object ? playerVar.AsGodotObject() : null;
	}

	private static string GetPlayerProp(GodotObject player, string key)
	{
		return player.Call("get_prop", key, string.Empty).AsString();
	}

	private static int TryParseInt(string raw, int fallback)
	{
		return int.TryParse(raw, NumberStyles.Integer, CultureInfo.InvariantCulture, out int parsed)
			? parsed
			: fallback;
	}

	private static float TryParseFloat(string raw, float fallback)
	{
		return float.TryParse(raw, NumberStyles.Float, CultureInfo.InvariantCulture, out float parsed)
			? parsed
			: fallback;
	}
}
