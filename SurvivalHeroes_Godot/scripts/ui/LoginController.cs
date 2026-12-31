using System;
using Godot;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Dang nhap & Dang ky (res://scenes/ui/Login.tscn).
/// Ke thua BaseUiScreenController de dung chung Toast, SettingsOverlay va Tween nut bam.
/// </summary>
public partial class LoginController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	private const string LoginPrefsPath = "user://login_prefs.cfg";

	private Button _btnSettings;
	private Label _subtitleLabel;
	private PanelContainer _usernameField;
	private LineEdit _usernameInput;
	private PanelContainer _passwordField;
	private LineEdit _passwordInput;
	private Button _btnTogglePassword;
	private PanelContainer _confirmPasswordField;
	private LineEdit _confirmPasswordInput;
	private PanelContainer _emailField;
	private LineEdit _emailInput;
	private HBoxContainer _optionsRow;
	private CheckBox _rememberCheck;
	private Button _btnForgotPassword;
	private Label _statusLabel;
	private Button _btnSubmit;
	private Label _switchPromptLabel;
	private Button _btnSwitchMode;
	private Button _btnFacebook;
	private Button _btnGoogle;
	private Button _btnApple;
	private Button _btnQuickPlayMap;
	private Button _btnTerms;

	private StyleBoxFlat _inputNormalStyle;
	private StyleBoxFlat _inputFocusedStyle;
	private bool _isRegisterMode;
	private bool _isBusy;

	private static readonly Color ErrorTextColor = new(0.988235f, 0.505882f, 0.505882f, 1f);
	private static readonly Color SuccessTextColor = new(0.52549f, 0.937255f, 0.67451f, 1f);
	private static readonly Color InfoTextColor = new(0.992157f, 0.901961f, 0.541176f, 1f);

	public override void _Ready()
	{
		ResolveNodes();
		BuildInputStyles();
		BuildQuickPlayButton();
		BuildToastNotification("LoginToastBanner", halfWidth: 240f, topOffset: 24f);
		InitializeSettingsOverlay(showLogoutButton: false);

		BindInputs();
		BindButtons();
		LoadSavedPreferences();
		ApplyAuthModeUi(isRegister: false);

		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	private void ResolveNodes()
	{
		_btnSettings = GetNodeOrNull<Button>("SettingsButton");

		const string cardRoot = "CenterWrapper/CenterVBox/LoginCard/CardVBox";
		_subtitleLabel = GetNodeOrNull<Label>($"{cardRoot}/SubtitleLabel");
		_usernameField = GetNodeOrNull<PanelContainer>($"{cardRoot}/UsernameField");
		_usernameInput = GetNodeOrNull<LineEdit>($"{cardRoot}/UsernameField/Row/UsernameInput");
		_passwordField = GetNodeOrNull<PanelContainer>($"{cardRoot}/PasswordField");
		_passwordInput = GetNodeOrNull<LineEdit>($"{cardRoot}/PasswordField/Row/PasswordInput");
		_btnTogglePassword = GetNodeOrNull<Button>($"{cardRoot}/PasswordField/Row/BtnTogglePassword");
		_confirmPasswordField = GetNodeOrNull<PanelContainer>($"{cardRoot}/ConfirmPasswordField");
		_confirmPasswordInput = GetNodeOrNull<LineEdit>($"{cardRoot}/ConfirmPasswordField/Row/ConfirmPasswordInput");
		_emailField = GetNodeOrNull<PanelContainer>($"{cardRoot}/EmailField");
		_emailInput = GetNodeOrNull<LineEdit>($"{cardRoot}/EmailField/Row/EmailInput");
		_optionsRow = GetNodeOrNull<HBoxContainer>($"{cardRoot}/OptionsRow");
		_rememberCheck = GetNodeOrNull<CheckBox>($"{cardRoot}/OptionsRow/RememberCheck");
		_btnForgotPassword = GetNodeOrNull<Button>($"{cardRoot}/OptionsRow/BtnForgotPassword");
		_statusLabel = GetNodeOrNull<Label>($"{cardRoot}/StatusLabel");
		_btnSubmit = GetNodeOrNull<Button>($"{cardRoot}/BtnSubmit");
		_switchPromptLabel = GetNodeOrNull<Label>($"{cardRoot}/SwitchModeRow/SwitchPromptLabel");
		_btnSwitchMode = GetNodeOrNull<Button>($"{cardRoot}/SwitchModeRow/BtnSwitchMode");

		const string socialRoot = "CenterWrapper/CenterVBox/SocialRow";
		_btnFacebook = GetNodeOrNull<Button>($"{socialRoot}/BtnFacebook");
		_btnGoogle = GetNodeOrNull<Button>($"{socialRoot}/BtnGoogle");
		_btnApple = GetNodeOrNull<Button>($"{socialRoot}/BtnApple");
		_btnTerms = GetNodeOrNull<Button>("BtnTerms");
	}

	private void BuildInputStyles()
	{
		_inputNormalStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.0627451f, 0.101961f, 0.184314f, 0.96f),
			new Color(0.278431f, 0.352941f, 0.494118f, 0.9f),
			2, 10, marginH: 12, marginV: 6);

		_inputFocusedStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.0823529f, 0.133333f, 0.243137f, 0.98f),
			new Color(0.952941f, 0.788235f, 0.411765f, 1f),
			2, 10, marginH: 12, marginV: 6,
			shadowSize: 4, shadowColor: new Color(0.85098f, 0.654902f, 0.290196f, 0.28f), shadowOffset: Vector2.Zero);
	}

	private void BindInputs()
	{
		BindFieldFocus(_usernameInput, _usernameField);
		BindFieldFocus(_passwordInput, _passwordField);
		BindFieldFocus(_confirmPasswordInput, _confirmPasswordField);
		BindFieldFocus(_emailInput, _emailField);

		if (_usernameInput != null) _usernameInput.TextSubmitted += _ => _passwordInput?.GrabFocus();
		if (_passwordInput != null)
		{
			_passwordInput.TextSubmitted += _ =>
			{
				if (_isRegisterMode) _confirmPasswordInput?.GrabFocus();
				else OnSubmitPressed();
			};
		}
		if (_confirmPasswordInput != null) _confirmPasswordInput.TextSubmitted += _ => OnSubmitPressed();
		if (_emailInput != null) _emailInput.TextSubmitted += _ => OnSubmitPressed();
	}

	private void BindFieldFocus(LineEdit input, PanelContainer wrapper)
	{
		if (input == null || wrapper == null) return;
		input.FocusEntered += () => wrapper.AddThemeStyleboxOverride("panel", _inputFocusedStyle);
		input.FocusExited += () => wrapper.AddThemeStyleboxOverride("panel", _inputNormalStyle);
	}

	private void BindButtons()
	{
		BindActionButton(_btnSettings, ToggleSettingsOverlay, 1.06f);
		BindActionButton(_btnSubmit, OnSubmitPressed, ButtonHoverScale);
		BindActionButton(_btnFacebook, () => OnSocialLoginPressed("Facebook"), 1.08f);
		BindActionButton(_btnGoogle, () => OnSocialLoginPressed("Google"), 1.08f);
		BindActionButton(_btnApple, () => OnSocialLoginPressed("Apple"), 1.08f);
		BindActionButton(_btnQuickPlayMap, OnQuickPlayMapPressed, 1.04f);

		BindFlatTextButton(_btnTogglePassword, TogglePasswordVisibility);
		BindFlatTextButton(_btnSwitchMode, () => ApplyAuthModeUi(!_isRegisterMode));
		BindFlatTextButton(_btnForgotPassword, OnForgotPasswordPressed);
		BindFlatTextButton(_btnTerms, () => ShowToast("Ruins of Avalon — Điều khoản & Chính sách bảo mật v1.0.4"));

		if (_rememberCheck != null)
		{
			_rememberCheck.FocusMode = FocusModeEnum.None;
			_rememberCheck.MouseDefaultCursorShape = CursorShape.PointingHand;
		}
	}

	private void BuildQuickPlayButton()
	{
		VBoxContainer centerVBox = GetNodeOrNull<VBoxContainer>("CenterWrapper/CenterVBox");
		if (centerVBox == null) return;

		_btnQuickPlayMap = new Button
		{
			Name = "BtnQuickPlayMap720",
			Text = "VÀO THẲNG MAP 720 (CHƠI NGAY)",
			CustomMinimumSize = new Vector2(300f, 44f),
			SizeFlagsHorizontal = SizeFlags.ShrinkCenter,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};

		var normal = UiStyleFactory.CreateFlatBox(
			new Color(0.08f, 0.16f, 0.24f, 0.94f),
			new Color(0.32f, 0.85f, 0.95f, 0.92f),
			2, 10, marginH: 18, marginV: 8,
			shadowSize: 6, shadowColor: new Color(0.18f, 0.72f, 0.88f, 0.25f), shadowOffset: Vector2.Zero);
		var hover = UiStyleFactory.CreateFlatBox(
			new Color(0.11f, 0.24f, 0.34f, 0.98f),
			new Color(0.55f, 0.94f, 1.0f, 1.0f),
			2, 10, marginH: 18, marginV: 8,
			shadowSize: 8, shadowColor: new Color(0.25f, 0.84f, 1.0f, 0.40f), shadowOffset: Vector2.Zero);
		var pressed = UiStyleFactory.CreateFlatBox(
			new Color(0.06f, 0.13f, 0.20f, 0.98f),
			new Color(0.26f, 0.75f, 0.88f, 0.95f),
			2, 10, marginH: 18, marginV: 8);

		_btnQuickPlayMap.AddThemeStyleboxOverride("normal", normal);
		_btnQuickPlayMap.AddThemeStyleboxOverride("hover", hover);
		_btnQuickPlayMap.AddThemeStyleboxOverride("pressed", pressed);
		_btnQuickPlayMap.AddThemeColorOverride("font_color", new Color(0.76f, 0.96f, 1.0f, 1f));
		_btnQuickPlayMap.AddThemeColorOverride("font_hover_color", Colors.White);
		_btnQuickPlayMap.AddThemeFontSizeOverride("font_size", 14);

		centerVBox.AddChild(_btnQuickPlayMap);
	}

	private void OnQuickPlayMapPressed()
	{
		if (_isBusy) return;
		_isBusy = true;
		SetStatus("Đang mở thẳng chiến trường Dark Avalon 720m...", InfoTextColor);
		GetTree().ChangeSceneToFile("res://scenes/playtest/PlaytestMap720.tscn");
	}

	private static void BindFlatTextButton(Button btn, Action handler)
	{
		if (btn == null) return;
		btn.FocusMode = FocusModeEnum.None;
		btn.MouseDefaultCursorShape = CursorShape.PointingHand;
		btn.Pressed += handler;
	}

	private void TogglePasswordVisibility()
	{
		if (_passwordInput == null) return;

		bool nextSecret = !_passwordInput.Secret;
		_passwordInput.Secret = nextSecret;
		if (_confirmPasswordInput != null) _confirmPasswordInput.Secret = nextSecret;
		if (_btnTogglePassword != null) _btnTogglePassword.Text = nextSecret ? "HIỆN" : "ẨN";
	}

	private void ApplyAuthModeUi(bool isRegister)
	{
		_isRegisterMode = isRegister;
		ClearStatus();

		if (_subtitleLabel != null) _subtitleLabel.Text = isRegister ? "ĐĂNG KÝ TÀI KHOẢN MỚI" : "ĐĂNG NHẬP TÀI KHOẢN";
		if (_confirmPasswordField != null) _confirmPasswordField.Visible = isRegister;
		if (_emailField != null) _emailField.Visible = isRegister;
		if (_optionsRow != null) _optionsRow.Visible = !isRegister;
		if (_btnSubmit != null) _btnSubmit.Text = isRegister ? "ĐĂNG KÝ" : "ĐĂNG NHẬP";
		if (_switchPromptLabel != null) _switchPromptLabel.Text = isRegister ? "Đã có tài khoản?" : "Chưa có tài khoản?";
		if (_btnSwitchMode != null) _btnSwitchMode.Text = isRegister ? "Đăng nhập ngay" : "Đăng ký ngay";

		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	private async void OnSubmitPressed()
	{
		if (_isBusy) return;

		string username = (_usernameInput?.Text ?? string.Empty).Trim();
		string password = _passwordInput?.Text ?? string.Empty;

		if (string.IsNullOrWhiteSpace(username))
		{
			SetStatus("Vui lòng nhập tên đăng nhập hoặc Email.", ErrorTextColor);
			_usernameInput?.GrabFocus();
			return;
		}

		if (string.IsNullOrWhiteSpace(password))
		{
			SetStatus("Vui lòng nhập mật khẩu.", ErrorTextColor);
			_passwordInput?.GrabFocus();
			return;
		}

		if (_isRegisterMode)
		{
			string confirmPassword = _confirmPasswordInput?.Text ?? string.Empty;
			if (password.Length < 6)
			{
				SetStatus("Mật khẩu đăng ký cần tối thiểu 6 ký tự.", ErrorTextColor);
				_passwordInput?.GrabFocus();
				return;
			}

			if (!string.Equals(password, confirmPassword, StringComparison.Ordinal))
			{
				SetStatus("Mật khẩu nhập lại không khớp.", ErrorTextColor);
				_confirmPasswordInput?.GrabFocus();
				return;
			}
		}

		SetBusy(true, _isRegisterMode ? "Đang tạo tài khoản..." : "Đang xác thực với Talo...");

		AuthActionResult result = TaloService.Instance != null
			? (_isRegisterMode
				? await TaloService.Instance.RegisterAsync(username, password, _emailInput?.Text ?? string.Empty)
				: await TaloService.Instance.LoginAsync(username, password))
			: new AuthActionResult(true, $"Đăng nhập cục bộ thành công ({username}).");

		if (!IsInstanceValid(this)) return;

		if (!result.Success)
		{
			SetBusy(false);
			SetStatus(result.Message, ErrorTextColor);
			ShowToast(result.Message);
			return;
		}

		SavePreferences(username);
		SetStatus(result.Message, SuccessTextColor);
		ShowToast(result.Message);
		GD.Print($"[Login] Xac thuc thanh cong ({username}) -> {LobbyScenePath}");

		if (!NavigateToScene(LobbyScenePath, "scene sảnh chính"))
		{
			SetBusy(false);
		}
	}

	private async void OnForgotPasswordPressed()
	{
		if (_isBusy) return;

		string candidateEmail = (_usernameInput?.Text ?? string.Empty).Trim();
		if (TaloService.Instance == null)
		{
			ShowToast("Quên mật khẩu cần bật TaloService.");
			return;
		}

		SetBusy(true, "Đang gửi yêu cầu khôi phục mật khẩu...");
		AuthActionResult result = await TaloService.Instance.RequestPasswordResetAsync(candidateEmail);
		if (!IsInstanceValid(this)) return;

		SetBusy(false);
		SetStatus(result.Message, result.Success ? SuccessTextColor : InfoTextColor);
		ShowToast(result.Message);
	}

	private void OnSocialLoginPressed(string providerName)
	{
		GD.Print($"[Login] Dang nhap mang xa hoi: {providerName}");
		ShowToast($"Đăng nhập bằng {providerName} sẽ mở ở bản Mobile / Web.");
	}

	private void SetBusy(bool busy, string statusMessage = "")
	{
		_isBusy = busy;
		if (_btnSubmit != null) _btnSubmit.Disabled = busy;
		if (_btnSwitchMode != null) _btnSwitchMode.Disabled = busy;
		if (_btnForgotPassword != null) _btnForgotPassword.Disabled = busy;

		if (!string.IsNullOrWhiteSpace(statusMessage))
		{
			SetStatus(statusMessage, InfoTextColor);
		}
	}

	private void SetStatus(string text, Color color)
	{
		if (_statusLabel == null) return;
		_statusLabel.Text = text;
		_statusLabel.AddThemeColorOverride("font_color", color);
		_statusLabel.Visible = !string.IsNullOrWhiteSpace(text);
	}

	private void ClearStatus()
	{
		if (_statusLabel == null) return;
		_statusLabel.Text = string.Empty;
		_statusLabel.Visible = false;
	}

	private void LoadSavedPreferences()
	{
		var cfg = new ConfigFile();
		if (cfg.Load(LoginPrefsPath) != Error.Ok) return;

		bool remember = cfg.GetValue("login", "remember", true).AsBool();
		string savedUsername = cfg.GetValue("login", "username", string.Empty).AsString();

		if (_rememberCheck != null) _rememberCheck.ButtonPressed = remember;
		if (remember && _usernameInput != null && !string.IsNullOrWhiteSpace(savedUsername))
		{
			_usernameInput.Text = savedUsername;
		}
	}

	private void SavePreferences(string username)
	{
		bool remember = _rememberCheck == null || _rememberCheck.ButtonPressed;
		var cfg = new ConfigFile();
		cfg.SetValue("login", "remember", remember);
		cfg.SetValue("login", "username", remember ? username : string.Empty);
		cfg.Save(LoginPrefsPath);
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnSettings);
		CenterButtonPivot(_btnSubmit);
		CenterButtonPivot(_btnFacebook);
		CenterButtonPivot(_btnGoogle);
		CenterButtonPivot(_btnApple);
	}
}
