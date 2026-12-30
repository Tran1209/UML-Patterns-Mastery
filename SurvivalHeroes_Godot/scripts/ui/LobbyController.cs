using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Controller dieu phoi man hinh Sanh chinh (res://scenes/ui/Lobby.tscn).
/// Ap dung OOP/SOLID:
/// - Ke thua BaseUiScreenController (Toast, SettingsOverlay, Tween nut bam, chuyen scene).
/// - Composition voi CurrencyTopBarBinder (thanh tien te + Hop Thu + Cai Dat).
/// - Open/Closed: dang ky scene/panel tinh nang qua RegisterFeatureScene / RegisterFeaturePanel.
/// </summary>
public partial class LobbyController : BaseUiScreenController
{
	[ExportCategory("Scene Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string ArenaScenePath { get; set; } = "res://scenes/playtest/PlaytestMap720.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string HeroSelectScenePath { get; set; } = "res://scenes/ui/HeroSelect.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string AetherCircuitScenePath { get; set; } = "res://scenes/ui/AetherCircuit.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string ShopMarketScenePath { get; set; } = "res://scenes/ui/ShopMarket.tscn";

	[Export(PropertyHint.File, "*.tscn")]
	public string InventoryScenePath { get; set; } = "res://scenes/ui/Inventory.tscn";

	[ExportCategory("Lobby Tweens")]
	[Export(PropertyHint.Range, "1.0,1.15,0.01")]
	public float MenuHoverScale { get; set; } = 1.03f;

	[Export(PropertyHint.Range, "1.0,1.15,0.01")]
	public float StartHoverScale { get; set; } = 1.04f;

	private Button _btnStart;
	private Button _btnSolo;
	private Button _btnDuo;
	private Button _btnSquad;
	private VBoxContainer _leftMenuVBox;
	private Label _levelLabel;
	private Label _playerNameLabel;
	private ProgressBar _expBar;
	private Label _chatLineLabel;

	private readonly Dictionary<MatchMode, Button> _modeButtons = new();
	private readonly Dictionary<string, Control> _featurePanels = new(StringComparer.OrdinalIgnoreCase);
	private readonly Dictionary<string, string> _featureScenePaths = new(StringComparer.OrdinalIgnoreCase);

	private MatchMode _selectedMode = MatchMode.Solo;
	private Control _activeFeaturePanel;
	private MatchmakingOverlay _matchmakingOverlay;

	private StyleBoxFlat _modeActiveStyle;
	private StyleBoxFlat _modeInactiveStyle;
	private StyleBoxFlat _modeHoverStyle;

	private static readonly Color ModeActiveFontColor = new(0.0862745f, 0.129412f, 0.231373f, 1f);
	private static readonly Color ModeInactiveFontColor = new(0.921569f, 0.941176f, 0.968627f, 1f);
	private static readonly Color ModeHoverFontColor = new(0.992157f, 0.901961f, 0.541176f, 1f);

	private static readonly Dictionary<string, string> LeftMenuDisplayNames = new(StringComparer.OrdinalIgnoreCase)
	{
		["BtnHeroes"] = "Nhân Vật",
		["BtnAether"] = "Mạch Aether",
		["BtnShop"] = "Cửa Hàng",
		["BtnMarket"] = "Chợ Đấu Giá",
		["BtnInventory"] = "Túi Đồ",
		["BtnQuests"] = "Nhiệm Vụ",
		["BtnEvents"] = "Sự Kiện",
		["BtnParty"] = "Tổ Đội (+)"
	};

	public override void _Ready()
	{
		ResolveNodes();
		BuildModeStyles();
		BuildToastNotification("LobbyToastBanner", halfWidth: 230f, topOffset: 82f);
		InitializeSettingsOverlay(showLogoutButton: true);
		InitializeCurrencyTopBar(onMailPressed: () => OpenFeaturePanel("Hộp Thư"), onSettingsPressed: ToggleSettingsOverlay);

		BindModeSelection();
		BindActionButton(_btnStart, OnStartMatchPressed, StartHoverScale);
		InitializeMatchmakingOverlay();
		RegisterDefaultFeatureScenes();
		BindLeftMenuButtons();

		SelectMatchMode(GameSettings.Instance.SelectedMatchMode, showFeedback: false);

		PlayerProfileState.Instance.ProfileChanged += RefreshProfileUi;
		RefreshProfileUi();
		InitializeTaloIdentityAsync();

		CallDeferred(nameof(RefreshAllButtonPivots));
	}

	protected override void OnScreenExit()
	{
		PlayerProfileState.Instance.ProfileChanged -= RefreshProfileUi;
		if (_matchmakingOverlay != null)
		{
			_matchmakingOverlay.QueueCancelled -= OnMatchmakingCancelled;
			_matchmakingOverlay.MatchAccepted -= OnMatchmakingAccepted;
		}
	}

	private void ResolveNodes()
	{
		_btnStart = GetNodeOrNull<Button>("BottomRightPlayVBox/BtnStart");

		const string modeRowPath = "BottomRightPlayVBox/ModeCard/ModeVBox/ModeButtonsRow";
		_btnSolo = GetNodeOrNull<Button>($"{modeRowPath}/BtnSolo");
		_btnDuo = GetNodeOrNull<Button>($"{modeRowPath}/BtnDuo");
		_btnSquad = GetNodeOrNull<Button>($"{modeRowPath}/BtnSquad");

		_leftMenuVBox = GetNodeOrNull<VBoxContainer>("LeftMenuVBox");
		_levelLabel = GetNodeOrNull<Label>("TopLeftProfile/ProfileRow/AvatarBadge/LevelLabel");
		_playerNameLabel = GetNodeOrNull<Label>("TopLeftProfile/ProfileRow/InfoColumn/PlayerNameLabel");
		_expBar = GetNodeOrNull<ProgressBar>("TopLeftProfile/ProfileRow/InfoColumn/ExpBar");
		_chatLineLabel = GetNodeOrNull<Label>("BottomLeftChat/ChatVBox/ChatLineLabel");
	}

	private void BuildModeStyles()
	{
		_modeActiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.898039f, 0.635294f, 0.196078f, 0.98f),
			new Color(1.0f, 0.92549f, 0.619608f, 1f),
			2, 6, marginH: 8, marginV: 4,
			shadowSize: 4, shadowColor: new Color(0.956863f, 0.682353f, 0.219608f, 0.35f), shadowOffset: Vector2.Zero);

		_modeInactiveStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.117647f, 0.172549f, 0.298039f, 0.9f),
			new Color(0.423529f, 0.501961f, 0.643137f, 0.7f),
			1, 6, marginH: 8, marginV: 4);

		_modeHoverStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.168627f, 0.243137f, 0.415686f, 0.96f),
			new Color(0.85098f, 0.654902f, 0.290196f, 1f),
			1, 6, marginH: 8, marginV: 4);
	}

	private void BindModeSelection()
	{
		RegisterModeButton(MatchMode.Solo, _btnSolo);
		RegisterModeButton(MatchMode.Duo, _btnDuo);
		RegisterModeButton(MatchMode.Squad, _btnSquad);
	}

	private void RegisterModeButton(MatchMode mode, Button button)
	{
		if (button == null) return;
		_modeButtons[mode] = button;
		BindActionButton(button, () => SelectMatchMode(mode, showFeedback: true), MenuHoverScale);
	}

	public void SelectMatchMode(MatchMode mode, bool showFeedback = true)
	{
		_selectedMode = mode;
		GameSettings.Instance.SelectedMatchMode = mode;

		foreach (KeyValuePair<MatchMode, Button> pair in _modeButtons)
		{
			ApplyModeButtonVisual(pair.Value, pair.Key == mode);
		}

		if (showFeedback)
		{
			string message = $"Đã chọn chế độ: Đấu Trường Cổ — {mode.GetDisplayName()}";
			GD.Print($"[Lobby] {message}");
			ShowToast(message);
		}
	}

	private void ApplyModeButtonVisual(Button button, bool isSelected)
	{
		if (button == null) return;

		button.AddThemeStyleboxOverride("normal", isSelected ? _modeActiveStyle : _modeInactiveStyle);
		button.AddThemeStyleboxOverride("hover", isSelected ? _modeActiveStyle : _modeHoverStyle);
		button.AddThemeStyleboxOverride("pressed", _modeActiveStyle);
		button.AddThemeColorOverride("font_color", isSelected ? ModeActiveFontColor : ModeInactiveFontColor);
		button.AddThemeColorOverride("font_hover_color", isSelected ? ModeActiveFontColor : ModeHoverFontColor);
		button.AddThemeColorOverride("font_pressed_color", ModeActiveFontColor);
	}

	private void InitializeMatchmakingOverlay()
	{
		_matchmakingOverlay = new MatchmakingOverlay();
		_matchmakingOverlay.QueueCancelled += OnMatchmakingCancelled;
		_matchmakingOverlay.MatchAccepted += OnMatchmakingAccepted;
		AddChild(_matchmakingOverlay);
	}

	private void OnStartMatchPressed()
	{
		if (_matchmakingOverlay == null)
		{
			LaunchMatchThroughLoadingScreen();
			return;
		}

		if (_matchmakingOverlay.CurrentState == MatchmakingOverlay.QueueState.Searching)
		{
			_matchmakingOverlay.CancelQueue(emitEvent: true);
			return;
		}

		if (_matchmakingOverlay.IsActive) return;

		GameSettings.Instance.SelectedMatchMode = _selectedMode;
		SetModeSelectionLocked(true);
		if (_btnStart != null) _btnStart.Text = "HỦY TÌM TRẬN";

		UpdateChatPreview($"[Ghép Trận] Đang tìm trận Đấu Trường Cổ ({_selectedMode.GetDisplayName()})...");
		_matchmakingOverlay.StartQueue(_selectedMode.GetDisplayName());
	}

	private void OnMatchmakingCancelled()
	{
		SetModeSelectionLocked(false);
		if (_btnStart != null) _btnStart.Text = "BẮT ĐẦU";
		ShowToast("Đã hủy ghép trận.");
		UpdateChatPreview("[Ghép Trận] Đã hủy tìm trận.");
	}

	private void OnMatchmakingAccepted()
	{
		LaunchMatchThroughLoadingScreen();
	}

	private void LaunchMatchThroughLoadingScreen()
	{
		GameSettings.Instance.SelectedMatchMode = _selectedMode;
		TaloService.Instance?.TrackEvent("match_started", new Dictionary<string, string>
		{
			["mode"] = _selectedMode.ToString()
		});

		HeroClassDefinition hero = HeroSelectState.Instance.CurrentHero;
		string heroName = hero != null ? hero.VietnameseName : "Pháp Sư";
		string playerName = PlayerProfileState.Instance.DisplayName;

		SceneLoadingRequest.PrepareMatch(
			targetScenePath: ArenaScenePath,
			modeDisplayName: _selectedMode.GetDisplayName(),
			heroDisplayName: heroName,
			playerDisplayName: playerName,
			mapTitle: "TÀN TÍCH AVALON • 720M",
			totalWarriors: 12,
			returnScenePath: "res://scenes/ui/Lobby.tscn");

		GD.Print($"[Lobby] Ghep tran thanh cong ({_selectedMode.GetDisplayName()}) -> LoadingScreen -> {ArenaScenePath}");
		NavigateToScene(SceneLoadingRequest.LoadingScenePath, "màn hình tải bản đồ", _btnStart);
	}

	private void SetModeSelectionLocked(bool locked)
	{
		foreach (Button modeBtn in _modeButtons.Values)
		{
			if (modeBtn != null) modeBtn.Disabled = locked;
		}
	}

	private void BindLeftMenuButtons()
	{
		if (_leftMenuVBox == null) return;

		foreach (Node child in _leftMenuVBox.GetChildren())
		{
			if (child is not Button menuButton) continue;

			string nodeName = menuButton.Name.ToString();
			string displayName = LeftMenuDisplayNames.TryGetValue(nodeName, out string mapped) ? mapped : menuButton.Text;

			BindActionButton(menuButton, () => OpenFeaturePanel(displayName), MenuHoverScale);
		}
	}

	private void RegisterDefaultFeatureScenes()
	{
		RegisterFeatureScene("Nhân Vật", HeroSelectScenePath);
		RegisterFeatureScene("Mạch Aether", AetherCircuitScenePath);
		RegisterFeatureScene("Cửa Hàng", ShopMarketScenePath);
		RegisterFeatureScene("Chợ Đấu Giá", ShopMarketScenePath);
		RegisterFeatureScene("Túi Đồ", InventoryScenePath);
	}

	public void RegisterFeatureScene(string featureName, string scenePath)
	{
		if (string.IsNullOrWhiteSpace(featureName) || string.IsNullOrWhiteSpace(scenePath)) return;
		_featureScenePaths[featureName] = scenePath;
	}

	public void RegisterFeaturePanel(string featureName, Control panel)
	{
		if (string.IsNullOrWhiteSpace(featureName) || panel == null) return;
		_featurePanels[featureName] = panel;
		panel.Visible = false;
	}

	public void OpenFeaturePanel(string featureName)
	{
		GD.Print($"[Lobby] Mo tinh nang: {featureName}");

		if (_featurePanels.TryGetValue(featureName, out Control targetPanel) && IsInstanceValid(targetPanel))
		{
			if (_activeFeaturePanel != null && IsInstanceValid(_activeFeaturePanel) && _activeFeaturePanel != targetPanel)
			{
				_activeFeaturePanel.Visible = false;
			}

			bool nextVisible = !targetPanel.Visible;
			targetPanel.Visible = nextVisible;
			_activeFeaturePanel = nextVisible ? targetPanel : null;
			return;
		}

		if (_featureScenePaths.TryGetValue(featureName, out string scenePath) && ResourceLoader.Exists(scenePath))
		{
			NavigateToScene(scenePath, featureName);
			return;
		}

		ShowToast($"[{featureName}] Giao diện đang được tích hợp...");
		UpdateChatPreview($"[Hệ thống] Đã chọn mục {featureName}.");
	}

	private async void InitializeTaloIdentityAsync()
	{
		if (TaloService.Instance == null) return;

		bool synced = await TaloService.Instance.IdentifyPlayerAsync(PlayerProfileState.Instance.Identifier);
		if (IsInstanceValid(this) && synced)
		{
			ShowToast($"Talo Online — Xin chào {PlayerProfileState.Instance.DisplayName}!");
		}
	}

	private void RefreshProfileUi()
	{
		if (!IsInstanceValid(this)) return;

		PlayerProfileState profile = PlayerProfileState.Instance;
		if (_levelLabel != null) _levelLabel.Text = profile.Level.ToString();
		if (_playerNameLabel != null) _playerNameLabel.Text = profile.DisplayName;
		if (_expBar != null) _expBar.Value = profile.ExpPercent;
	}

	public void UpdateChatPreview(string message)
	{
		if (_chatLineLabel == null || string.IsNullOrWhiteSpace(message)) return;
		_chatLineLabel.Text = message;
	}

	private void RefreshAllButtonPivots()
	{
		CenterButtonPivot(_btnStart);
		CenterTopBarButtonPivots();
		foreach (Button modeBtn in _modeButtons.Values) CenterButtonPivot(modeBtn);

		if (_leftMenuVBox == null) return;
		foreach (Node child in _leftMenuVBox.GetChildren())
		{
			if (child is Button menuBtn) CenterButtonPivot(menuBtn);
		}
	}
}
