using System;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Gameplay.Hybrid;

namespace Godot3DArena.UI;

/// <summary>
/// Main Fixed In-Game HUD (Survival Heroes style) doc lap voi combat cu:
/// - Top-Left: Perf + Ornate Minimap (Map 720) + 4 Squad Slots
/// - Top-Center: Trapezoid Match / Safe Zone Banner
/// - Top-Right: Mic/Ping, Speaker, [I] Match Stats, [Tab] Inventory, [M] Tactical Map, [ESC] Settings
/// - Bottom-Center: Sculpted Dragon-Wing Action Bar (HP/MP Orb, Hero Lv/Name, 6 Hotbar [1-6], Gold/ATK/EQ/EXP, S1-S3, DASH, ATK1, MOVE)
/// </summary>
public partial class ArenaHud : CanvasLayer
{
	private const string MinimapFramePath = "res://assets/ui/hud/minimap_frame.png";
	private const string SquadSlotPath = "res://assets/ui/hud/squad_slot_frame.png";
	private const string TopBannerPath = "res://assets/ui/hud/top_match_banner.png";
	private const string WasdTexPath = "res://assets/ui/hud/wasd_cluster.png";
	private const string BottomBarTexPath = "res://assets/ui/hud/bottom_action_bar.png";

	private const string IconMicPath = "res://assets/ui/hud/icon_hud_mic.png";
	private const string IconSpeakerPath = "res://assets/ui/hud/icon_hud_speaker.png";
	private const string IconStatsPath = "res://assets/ui/hud/icon_hud_stats.png";
	private const string IconStatsActivePath = "res://assets/ui/hud/icon_hud_stats_active.png";
	private const string IconBagPath = "res://assets/ui/hud/icon_hud_bag.png";
	private const string IconMapPath = "res://assets/ui/hud/icon_hud_map.png";
	private const string IconGearPath = "res://assets/ui/hud/icon_hud_gear.png";

	public event Action SettingsRequested;
	public event Action ReturnToLobbyRequested;
	public event Action<bool> OverlayInputBlockingChanged;

	public bool IsBlockingOverlayOpen =>
		(_tacticalMap?.Visible ?? false) || (_inventoryOverlay?.Visible ?? false);

	public bool IsMatchEndedState => !_telemetry.IsHeroAlive || _telemetry.IsMatchEnded;

	public MatchTelemetryState Telemetry => _telemetry;

	private Node3D _trackedHero;
	private Node _playtestController;
	private HybridMatchDirector _director;
	private readonly MatchTelemetryState _telemetry = new();

	// Top-Left: Perf + Ornate Minimap + 4 Squad Slots
	private Label _perfLabel;
	private ArenaMapView _minimapView;
	private Control _squadRoot;
	private readonly TextureRect[] _squadCards = new TextureRect[4];
	private readonly ProgressBar[] _squadHpBars = new ProgressBar[4];
	private readonly Label[] _squadNameBadges = new Label[4];

	// Top-Center: Trapezoid Match Banner
	private Label _bannerTier1Lbl;
	private Label _bannerTier2Lbl;

	// Top-Right: Utility Icons
	private Button _micBtn;
	private Button _speakerBtn;
	private Button _statsBtn;
	private bool _micOn = true;
	private bool _audioMuted;

	// Bottom-Center: Sculpted Dragon-Wing Action Bar
	private HpMpOrbView _hpMpOrb;
	private Label _heroLvLbl;
	private Label _heroNameLbl;
	private readonly Button[] _hotbarButtons = new Button[MatchTelemetryState.HotbarSlotCount];
	private readonly TextureRect[] _hotbarIcons = new TextureRect[MatchTelemetryState.HotbarSlotCount];
	private readonly Label[] _hotbarQtyLabels = new Label[MatchTelemetryState.HotbarSlotCount];
	private readonly Label[] _hotbarCdLabels = new Label[MatchTelemetryState.HotbarSlotCount];
	private Label _goldValLbl;
	private Label _atkValLbl;
	private Label _eqValLbl;
	private ProgressBar _expBar;
	private readonly Label[] _skillTitleLabels = new Label[3];
	private readonly Label[] _skillCdLabels = new Label[3];
	private Label _dashStatusLbl;

	// Toast + Game Over + 3 Overlays + Hybrid Zero-Stop Overlay
	private PanelContainer _toastPanel;
	private Label _toastLabel;
	private float _toastTimer;
	private PanelContainer _gameOverPanel;
	private Label _gameOverTitleLbl;
	private Label _gameOverSubLbl;
	private Label _gameOverRewardLbl;
	private Label _gameOverCountdownLbl;
	private const float PostMatchStaySeconds = 30f;
	private bool _postMatchActive;
	private float _postMatchCountdown;
	private bool _postMatchReturnSent;
	private bool? _lastEndVictoryStyle;

	private TacticalMapOverlay _tacticalMap;
	private MatchStatisticsOverlay _matchStats;
	private InGameInventoryOverlay _inventoryOverlay;
	private HybridZeroStopOverlay _zeroStopOverlay;
	private float _hudRefreshAccum = 1f;
	private readonly int[] _skillCdStateCache = { -1, -1, -1 };
	private int _dashCdStateCache = -1;
	private static readonly string[] SkillKeyNames = { "[Q]", "[E]", "[R]" };

	public void Initialize(Node3D trackedHero, Node playtestController = null, float worldHalfExtent = 360f)
	{
		_trackedHero = trackedHero;
		_playtestController = playtestController;
		_telemetry.Initialize(_trackedHero, worldHalfExtent);
		_telemetry.InventoryUpdated += RefreshHotbarUi;
		_minimapView?.Bind(_trackedHero, _telemetry);
		_tacticalMap?.Initialize(_trackedHero, _telemetry);
	}

	public void BindHero(Node3D trackedHero)
	{
		_trackedHero = trackedHero;
		_telemetry.BindHero(_trackedHero);
		_minimapView?.Bind(_trackedHero, _telemetry);
		_tacticalMap?.Initialize(_trackedHero, _telemetry);
	}

	public void BindMatchDirector(HybridMatchDirector director)
	{
		_director = director;
		if (_director == null) return;
		_director.ToastRequested += ShowToast;
		_telemetry.ConsumableActivated += _director.ApplyHotbarConsumableEffect;
		_zeroStopOverlay?.BindDirector(_director);
	}

	public override void _ExitTree()
	{
		_telemetry.InventoryUpdated -= RefreshHotbarUi;
		if (_director != null)
		{
			_director.ToastRequested -= ShowToast;
			_telemetry.ConsumableActivated -= _director.ApplyHotbarConsumableEffect;
		}
	}

	public override void _Ready()
	{
		Layer = 10;

		BuildTopLeftCluster();
		BuildTopCenterBanner();
		BuildTopRightUtilityBar();
		BuildBottomDragonActionBar();
		BuildOverlays();
		BuildToastBanner();
		BuildGameOverOverlay();

		RefreshHotbarUi();
	}

	public void OnMatchRestarted()
	{
		_telemetry.ResetMatch();
		CloseAllOverlays();
		RefreshHotbarUi();
		ShowToast("Trận đấu mới đã bắt đầu!");
	}

	public bool TryCloseActiveOverlay()
	{
		bool closed = false;
		if (_tacticalMap != null && _tacticalMap.Visible)
		{
			_tacticalMap.Visible = false;
			closed = true;
		}
		if (_inventoryOverlay != null && _inventoryOverlay.Visible)
		{
			_inventoryOverlay.Visible = false;
			closed = true;
		}
		if (!closed && _matchStats != null && _matchStats.Visible)
		{
			_matchStats.Visible = false;
			UpdateStatsButtonVisual();
			closed = true;
		}

		if (closed) NotifyBlockingState();
		return closed;
	}

	public void ToggleTacticalMap()
	{
		if (_tacticalMap == null) return;
		bool next = !_tacticalMap.Visible;
		if (next && _inventoryOverlay != null) _inventoryOverlay.Visible = false;
		_tacticalMap.Visible = next;
		if (next) _tacticalMap.RefreshLive();
		NotifyBlockingState();
	}

	public void ToggleInventory()
	{
		if (_inventoryOverlay == null) return;
		bool next = !_inventoryOverlay.Visible;
		if (next && _tacticalMap != null) _tacticalMap.Visible = false;
		_inventoryOverlay.Visible = next;
		if (next) _inventoryOverlay.RefreshAll();
		NotifyBlockingState();
	}

	public void ToggleMatchStats()
	{
		if (_matchStats == null) return;
		_matchStats.Visible = !_matchStats.Visible;
		UpdateStatsButtonVisual();
		if (_matchStats.Visible) _matchStats.RefreshLive();
	}

	public override void _Input(InputEvent @event)
	{
		if (@event is not InputEventKey key || !key.Pressed || key.Echo) return;
		if (GetViewport()?.GuiGetFocusOwner() is LineEdit or TextEdit) return;

		bool isM = key.Keycode == Key.M || key.PhysicalKeycode == Key.M;
		bool isTab = key.Keycode == Key.Tab || key.PhysicalKeycode == Key.Tab;
		bool isStats = key.Keycode is Key.X or Key.I || key.PhysicalKeycode is Key.X or Key.I;
		bool isF = key.Keycode == Key.F || key.PhysicalKeycode == Key.F;

		if (isM)
		{
			ToggleTacticalMap();
			GetViewport().SetInputAsHandled();
		}
		else if (isTab)
		{
			ToggleInventory();
			GetViewport().SetInputAsHandled();
		}
		else if (isStats)
		{
			ToggleMatchStats();
			GetViewport().SetInputAsHandled();
		}
		else if (isF && !IsBlockingOverlayOpen)
		{
			if (_telemetry.GroundLoot.Count > 0 && _telemetry.TryLootGroundItem(0, out string msg))
				ShowToast($"[F] {msg}");
			else
				ShowToast("Không có vật phẩm / rương nào gần đây để nhặt.");
			GetViewport().SetInputAsHandled();
		}
		else if (!IsBlockingOverlayOpen && !(_zeroStopOverlay?.IsBranchPopupOpen ?? false))
		{
			Key k = key.Keycode != Key.None ? key.Keycode : key.PhysicalKeycode;
			int hotIdx = k switch
			{
				Key.Key1 => 0,
				Key.Key2 => 1,
				Key.Key3 => 2,
				Key.Key4 => 3,
				Key.Key5 => 4,
				Key.Key6 => 5,
				_ => -1
			};
			if (hotIdx >= 0)
			{
				if (_telemetry.TryUseHotbarSlot(hotIdx, out string fb) && !string.IsNullOrEmpty(fb))
					ShowToast(fb);
				GetViewport().SetInputAsHandled();
			}
		}
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;
		_telemetry.Tick(dt);

		if (_toastTimer > 0f)
		{
			_toastTimer -= dt;
			if (_toastTimer <= 0f && _toastPanel != null) _toastPanel.Visible = false;
		}

		// Dem nguoc 30 giay sau khi het tran -> tu dong chuyen ve sanh
		bool showEndNow = IsMatchEndedState;
		if (showEndNow)
		{
			if (!_postMatchActive)
			{
				_postMatchActive = true;
				_postMatchCountdown = PostMatchStaySeconds;
				_postMatchReturnSent = false;
			}
			else if (!_postMatchReturnSent)
			{
				_postMatchCountdown = MathF.Max(0f, _postMatchCountdown - dt);
				if (_postMatchCountdown <= 0f)
				{
					_postMatchReturnSent = true;
					ReturnToLobbyRequested?.Invoke();
				}
			}
		}
		else if (_postMatchActive)
		{
			_postMatchActive = false;
			_postMatchCountdown = 0f;
			_postMatchReturnSent = false;
			_lastEndVictoryStyle = null;
		}

		// Cap nhat text & thanh HUD o tan suat 10Hz thay vi moi khung hinh de tiet kiem CPU
		_hudRefreshAccum += dt;
		if (_hudRefreshAccum < 0.10f)
			return;
		_hudRefreshAccum = 0f;

		int fps = (int)Engine.GetFramesPerSecond();
		_perfLabel.Text = $"24 ms  |  [{fps:000} FPS]";

		bool showSquadPanel = _telemetry.SquadMembers.Count > 1;
		if (_squadRoot != null && _squadRoot.Visible != showSquadPanel) _squadRoot.Visible = showSquadPanel;
		if (showSquadPanel)
		{
			for (int i = 0; i < 4; i++)
			{
				bool hasMember = i < _telemetry.SquadMembers.Count;
				if (_squadCards[i] != null && _squadCards[i].Visible != hasMember) _squadCards[i].Visible = hasMember;
				if (_squadHpBars[i] != null && _squadHpBars[i].Visible != hasMember) _squadHpBars[i].Visible = hasMember;
				if (_squadNameBadges[i] != null && _squadNameBadges[i].Visible != hasMember) _squadNameBadges[i].Visible = hasMember;
				if (!hasMember) continue;

				SquadMemberSnapshot m = _telemetry.SquadMembers[i];
				_squadHpBars[i].MaxValue = Math.Max(1, m.MaxHp);
				_squadHpBars[i].Value = m.CurrentHp;
				_squadNameBadges[i].Text = $"{m.Name} Lv.{m.Level}";
			}
		}

		_bannerTier1Lbl.Text = $"{(_telemetry.IsZoneShrinking ? "Zone shrinking" : "Safe area shrinks in")} [{_telemetry.FormatShrinkTime()}]     |     [{_telemetry.PlayersAlive:00}] Players Remaining";
		_bannerTier2Lbl.Text = $"Circle #{_telemetry.CurrentCircle}     |     Kills: [{_telemetry.PersonalKills}]";

		_hpMpOrb.SetValues(_telemetry.CurrentHp, _telemetry.MaxHp, _telemetry.CurrentMp, _telemetry.MaxMp, _telemetry.ShieldAmount);
		_heroLvLbl.Text = $"Lv.{_telemetry.HeroLevel}";
		_heroNameLbl.Text = _telemetry.SquadMembers.Count > 0 ? _telemetry.SquadMembers[0].Name : "Player";

		_goldValLbl.Text = $"{_telemetry.MatchGoldEarned:N0}";
		_atkValLbl.Text = $"{_telemetry.EffectiveAttackDamage}";
		_eqValLbl.Text = $"EQ {_telemetry.TotalDisplayedEquippedCount}/{_telemetry.TotalDisplayedGearSlots}";

		_expBar.MaxValue = Math.Max(1, _telemetry.NextLevelExp);
		_expBar.Value = _telemetry.CurrentExp;

		for (int i = 0; i < MatchTelemetryState.HotbarSlotCount; i++)
		{
			float cd = _telemetry.HotbarCooldowns[i];
			bool onCd = cd > 0.05f;
			if (_hotbarCdLabels[i].Visible != onCd) _hotbarCdLabels[i].Visible = onCd;
			if (onCd) _hotbarCdLabels[i].Text = $"{cd:F1}s";
		}

		for (int i = 0; i < 3; i++)
		{
			if (_skillTitleLabels[i].Text != SkillKeyNames[i])
				_skillTitleLabels[i].Text = SkillKeyNames[i];
			float scd = _telemetry.SkillCooldowns[i];
			int state = scd > 0.05f ? 1 : 0;
			if (state == 1)
			{
				_skillCdLabels[i].Text = $"{scd:F1}s";
				if (_skillCdStateCache[i] != 1)
				{
					_skillCdStateCache[i] = 1;
					_skillCdLabels[i].AddThemeColorOverride("font_color", new Color(1f, 0.62f, 0.30f));
				}
			}
			else if (_skillCdStateCache[i] != 0)
			{
				_skillCdStateCache[i] = 0;
				_skillCdLabels[i].Text = "Ready";
				_skillCdLabels[i].AddThemeColorOverride("font_color", new Color(0.46f, 0.94f, 0.62f));
			}
		}

		// Dong bo trang thai hoi chieu luot [Space] DASH tu Map720PlaytestController neu co
		if (_dashStatusLbl != null)
		{
			float dashCd = 0f;
			if (_playtestController != null && IsInstanceValid(_playtestController))
			{
				Variant cdVar = _playtestController.Get("dash_cd_timer");
				if (cdVar.VariantType == Variant.Type.Float || cdVar.VariantType == Variant.Type.Int)
				{
					dashCd = (float)cdVar.AsDouble();
				}
			}
			int dashState = dashCd > 0.05f ? 1 : 0;
			if (dashState == 1)
			{
				_dashStatusLbl.Text = $"{dashCd:F1}s";
				if (_dashCdStateCache != 1)
				{
					_dashCdStateCache = 1;
					_dashStatusLbl.AddThemeColorOverride("font_color", new Color(1f, 0.62f, 0.30f));
				}
			}
			else if (_dashCdStateCache != 0)
			{
				_dashCdStateCache = 0;
				_dashStatusLbl.Text = "DASH";
				_dashStatusLbl.AddThemeColorOverride("font_color", new Color(0.84f, 0.78f, 0.62f));
			}
		}

		if (_tacticalMap != null && _tacticalMap.Visible) _tacticalMap.RefreshLive();
		if (_matchStats != null && _matchStats.Visible) _matchStats.RefreshLive();
		if (_inventoryOverlay != null && _inventoryOverlay.Visible) _inventoryOverlay.RefreshLiveStats();

		bool showEnd = IsMatchEndedState;
		if (_gameOverPanel.Visible != showEnd) _gameOverPanel.Visible = showEnd;
		if (showEnd && _gameOverTitleLbl != null && _gameOverSubLbl != null)
		{
			if (_lastEndVictoryStyle != _telemetry.IsVictory)
			{
				_lastEndVictoryStyle = _telemetry.IsVictory;
				Color borderCol = _telemetry.IsVictory
					? new Color(0.98f, 0.80f, 0.24f)
					: new Color(0.92f, 0.28f, 0.25f);
				_gameOverPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
					new Color(0.08f, 0.09f, 0.13f, 0.92f), borderCol, 2, 12, 20, 14, shadowSize: 10));

				if (_telemetry.IsVictory)
				{
					_gameOverTitleLbl.Text = "🏆 CHIẾN THẮNG — TOP #1 SINH TỒN!";
					_gameOverTitleLbl.AddThemeColorOverride("font_color", new Color(1.0f, 0.86f, 0.28f));
				}
				else
				{
					_gameOverTitleLbl.Text = $"💀 BẠN ĐÃ TỬ TRẬN (HẠNG #{_telemetry.FinalRank})";
					_gameOverTitleLbl.AddThemeColorOverride("font_color", new Color(1f, 0.35f, 0.32f));
				}
			}

			_gameOverSubLbl.Text = $"Hạ gục: {_telemetry.PersonalKills}  |  Sát thương: {_telemetry.DamageDealt:N0}  |  Vàng trận: {_telemetry.MatchGoldEarned:N0}";
			if (_gameOverRewardLbl != null)
			{
				string lvBonus = _telemetry.RewardLevelsGained > 0
					? $"  •  🎉 LÊN CẤP Lv.{PlayerProfileState.Instance.Level}!"
					: string.Empty;
				_gameOverRewardLbl.Text =
					$"🎁 Phần thưởng về Sảnh: +{_telemetry.RewardGold:N0} Vàng  •  +{_telemetry.RewardTokens} Token  •  +{_telemetry.RewardExpPercent:F0}% EXP{lvBonus}";
			}
			if (_gameOverCountdownLbl != null)
			{
				int secLeft = Math.Max(0, (int)MathF.Ceiling(_postMatchCountdown));
				_gameOverCountdownLbl.Text = secLeft > 0
					? $"Tự động quay về sảnh sau {secLeft}s  •  Nhấn [ESC] để về sảnh ngay"
					: "Đang quay về sảnh...";
			}
		}
	}

	private void BuildTopLeftCluster()
	{
		var root = new Control { Name = "TopLeftCluster" };
		AddChild(root);
		root.OffsetLeft = 8f;
		root.OffsetTop = 4f;
		root.OffsetRight = 320f;
		root.OffsetBottom = 222f;

		_perfLabel = new Label { Text = "24 ms  |  [060 FPS]" };
		_perfLabel.AddThemeFontSizeOverride("font_size", 10);
		_perfLabel.AddThemeColorOverride("font_color", new Color(0.42f, 0.96f, 0.54f));
		_perfLabel.AddThemeColorOverride("font_outline_color", new Color(0f, 0f, 0f, 0.92f));
		_perfLabel.AddThemeConstantOverride("outline_size", 3);
		root.AddChild(_perfLabel);
		_perfLabel.OffsetLeft = 2f;
		_perfLabel.OffsetTop = 0f;
		_perfLabel.OffsetRight = 175f;
		_perfLabel.OffsetBottom = 16f;

		_minimapView = new ArenaMapView
		{
			Name = "MinimapCanvas",
			IsTacticalMode = false
		};
		_minimapView.Bind(_trackedHero, _telemetry);
		root.AddChild(_minimapView);
		_minimapView.OffsetLeft = 4f;
		_minimapView.OffsetTop = 21f;
		_minimapView.OffsetRight = 164f;
		_minimapView.OffsetBottom = 181f;

		var minimapFrame = new TextureRect
		{
			Name = "MinimapOrnateFrame",
			Texture = UiIconHelper.Load(MinimapFramePath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		root.AddChild(minimapFrame);
		minimapFrame.OffsetLeft = 0f;
		minimapFrame.OffsetTop = 17f;
		minimapFrame.OffsetRight = 168f;
		minimapFrame.OffsetBottom = 185f;

		var mapClickBtn = new Button { Flat = true, FocusMode = Control.FocusModeEnum.None, MouseDefaultCursorShape = Control.CursorShape.PointingHand };
		root.AddChild(mapClickBtn);
		mapClickBtn.OffsetLeft = 0f;
		mapClickBtn.OffsetTop = 17f;
		mapClickBtn.OffsetRight = 168f;
		mapClickBtn.OffsetBottom = 185f;
		mapClickBtn.Pressed += ToggleTacticalMap;

		var btnOpenMap = CreateKeyBadgeButton("M", "Map", 58f, 20f);
		btnOpenMap.Name = "MinimapOpenBtn";
		root.AddChild(btnOpenMap);
		btnOpenMap.OffsetLeft = 2f;
		btnOpenMap.OffsetTop = 189f;
		btnOpenMap.OffsetRight = 62f;
		btnOpenMap.OffsetBottom = 210f;
		btnOpenMap.Pressed += ToggleTacticalMap;

		var btnZoom = new Button
		{
			Text = "🔍",
			Flat = true,
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
		};
		btnZoom.AddThemeFontSizeOverride("font_size", 12);
		root.AddChild(btnZoom);
		btnZoom.OffsetLeft = 142f;
		btnZoom.OffsetTop = 187f;
		btnZoom.OffsetRight = 168f;
		btnZoom.OffsetBottom = 211f;
		btnZoom.Pressed += () => _minimapView.ZoomIn();

		_squadRoot = new Control { Name = "SquadPanel" };
		root.AddChild(_squadRoot);
		_squadRoot.OffsetLeft = 175f;
		_squadRoot.OffsetTop = 18f;
		_squadRoot.OffsetRight = 300f;
		_squadRoot.OffsetBottom = 188f;

		Texture2D squadCardTex = UiIconHelper.Load(SquadSlotPath);
		for (int i = 0; i < 4; i++)
		{
			float ry = i * 42f;
			var card = new TextureRect
			{
				Texture = squadCardTex,
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.Scale
			};
			_squadRoot.AddChild(card);
			card.OffsetLeft = 0f;
			card.OffsetTop = ry;
			card.OffsetRight = 56f;
			card.OffsetBottom = ry + 36f;
			_squadCards[i] = card;

			var hpBar = new ProgressBar
			{
				MinValue = 0,
				MaxValue = 120,
				Value = 120,
				ShowPercentage = false
			};
			hpBar.AddThemeStyleboxOverride("background", UiStyleFactory.CreateFlatBox(new Color(0.06f, 0.08f, 0.12f, 0.9f), Colors.Transparent, 0, 1));
			hpBar.AddThemeStyleboxOverride("fill", UiStyleFactory.CreateFlatBox(
				i == 0 ? new Color(0.28f, 0.88f, 0.48f) : new Color(0.32f, 0.72f, 0.96f), Colors.Transparent, 0, 1));
			_squadRoot.AddChild(hpBar);
			hpBar.OffsetLeft = 1f;
			hpBar.OffsetTop = ry + 31f;
			hpBar.OffsetRight = 55f;
			hpBar.OffsetBottom = ry + 36f;
			_squadHpBars[i] = hpBar;

			var nameLbl = new Label { Text = $"P{i + 1}" };
			nameLbl.AddThemeFontSizeOverride("font_size", 9);
			nameLbl.AddThemeColorOverride("font_color", i == 0 ? UiStyleFactory.GoldTextColor : new Color(0.90f, 0.94f, 1.0f));
			nameLbl.AddThemeColorOverride("font_outline_color", new Color(0f, 0f, 0f, 0.92f));
			nameLbl.AddThemeConstantOverride("outline_size", 3);
			_squadRoot.AddChild(nameLbl);
			nameLbl.OffsetLeft = 60f;
			nameLbl.OffsetTop = ry + 8f;
			nameLbl.OffsetRight = 132f;
			nameLbl.OffsetBottom = ry + 26f;
			_squadNameBadges[i] = nameLbl;
		}
	}

	private void BuildTopCenterBanner()
	{
		var banner = new TextureRect
		{
			Name = "MatchStatusBanner",
			Texture = UiIconHelper.Load(TopBannerPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		AddChild(banner);
		banner.AnchorLeft = 0.5f;
		banner.AnchorRight = 0.5f;
		banner.OffsetLeft = -186f;
		banner.OffsetRight = 186f;
		banner.OffsetTop = 0f;
		banner.OffsetBottom = 52f;

		_bannerTier1Lbl = new Label
		{
			Text = "Safe area shrinks in [01:30]     |     [48] Players Remaining",
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center
		};
		_bannerTier1Lbl.AddThemeFontSizeOverride("font_size", 11);
		_bannerTier1Lbl.AddThemeColorOverride("font_color", new Color(0.90f, 0.93f, 0.98f));
		banner.AddChild(_bannerTier1Lbl);
		_bannerTier1Lbl.OffsetLeft = 40f;
		_bannerTier1Lbl.OffsetTop = 3f;
		_bannerTier1Lbl.OffsetRight = 358f;
		_bannerTier1Lbl.OffsetBottom = 27f;

		_bannerTier2Lbl = new Label
		{
			Text = "Circle #1     |     Kills: [0]",
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center
		};
		_bannerTier2Lbl.AddThemeFontSizeOverride("font_size", 10);
		_bannerTier2Lbl.AddThemeColorOverride("font_color", new Color(0.84f, 0.88f, 0.95f));
		banner.AddChild(_bannerTier2Lbl);
		_bannerTier2Lbl.OffsetLeft = 92f;
		_bannerTier2Lbl.OffsetTop = 30f;
		_bannerTier2Lbl.OffsetRight = 280f;
		_bannerTier2Lbl.OffsetBottom = 50f;
	}

	private void BuildTopRightUtilityBar()
	{
		var bar = new HBoxContainer
		{
			Name = "TopRightUtilityBar",
			Alignment = BoxContainer.AlignmentMode.End
		};
		bar.AddThemeConstantOverride("separation", 6);
		AddChild(bar);
		bar.AnchorLeft = 1f;
		bar.AnchorRight = 1f;
		bar.OffsetLeft = -270f;
		bar.OffsetRight = -10f;
		bar.OffsetTop = 4f;
		bar.OffsetBottom = 56f;

		_micBtn = AddTopRightIconColumn(bar, "BtnHudPing", IconMicPath, "Ping", () =>
		{
			Vector3 pos = _trackedHero != null && IsInstanceValid(_trackedHero) ? _trackedHero.GlobalPosition : Vector3.Zero;
			_telemetry.PlaceMapPing(pos);
			ShowToast($"Đã gửi Ping chiến thuật ({pos.X:F0}, {pos.Z:F0})");
		}, captionClickAlso: true, onIconClick: () =>
		{
			_micOn = !_micOn;
			_micBtn.Modulate = _micOn ? Colors.White : new Color(0.55f, 0.55f, 0.55f);
			ShowToast(_micOn ? "Voice Mic: Bật" : "Voice Mic: Tắt");
		});

		_speakerBtn = AddTopRightIconColumn(bar, "BtnHudAudio", IconSpeakerPath, "", () =>
		{
			_audioMuted = !_audioMuted;
			AudioServer.SetBusMute(0, _audioMuted);
			_speakerBtn.Modulate = _audioMuted ? new Color(0.55f, 0.55f, 0.55f) : Colors.White;
			ShowToast(_audioMuted ? "Âm thanh: Đã tắt" : "Âm thanh: Đã bật");
		});

		_statsBtn = AddTopRightIconColumn(bar, "BtnHudStats", IconStatsPath, "I", ToggleMatchStats);
		AddTopRightIconColumn(bar, "BtnHudInventory", IconBagPath, "Tab", ToggleInventory);
		AddTopRightIconColumn(bar, "BtnHudMap", IconMapPath, "M", ToggleTacticalMap);
		AddTopRightIconColumn(bar, "BtnHudSettings", IconGearPath, "ESC", () => SettingsRequested?.Invoke());
	}

	private void BuildBottomDragonActionBar()
	{
		const float barW = 792f;
		const float barH = 88f;
		const float s = barW / 922f;

		var wrapper = new Control { Name = "BottomActionBar" };
		AddChild(wrapper);
		wrapper.AnchorLeft = 0.5f;
		wrapper.AnchorRight = 0.5f;
		wrapper.AnchorTop = 1f;
		wrapper.AnchorBottom = 1f;
		wrapper.OffsetLeft = -(barW * 0.5f);
		wrapper.OffsetRight = barW * 0.5f;
		wrapper.OffsetTop = -barH;
		wrapper.OffsetBottom = 0f;

		var wasdTex = new TextureRect
		{
			Name = "WasdKeycaps",
			Texture = UiIconHelper.Load(WasdTexPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		wrapper.AddChild(wasdTex);
		wasdTex.OffsetLeft = -52f;
		wasdTex.OffsetTop = 36f;
		wasdTex.OffsetRight = 6f;
		wasdTex.OffsetBottom = 84f;

		_hpMpOrb = new HpMpOrbView
		{
			Name = "HpMpOrb",
			TooltipText = "Máu (Đỏ) | Năng lượng (Xanh)"
		};
		wrapper.AddChild(_hpMpOrb);
		_hpMpOrb.OffsetLeft = 52f;
		_hpMpOrb.OffsetTop = 14f;
		_hpMpOrb.OffsetRight = 118f;
		_hpMpOrb.OffsetBottom = 80f;

		var barFrameTex = new TextureRect
		{
			Name = "BottomDragonFrameTex",
			Texture = UiIconHelper.Load(BottomBarTexPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		wrapper.AddChild(barFrameTex);
		barFrameTex.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);

		var heroIcon = new TextureRect
		{
			Texture = UiIconHelper.Load("res://assets/ui/icons/ui/menu_heroes.png"),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		wrapper.AddChild(heroIcon);
		heroIcon.OffsetLeft = 145f;
		heroIcon.OffsetTop = 18f;
		heroIcon.OffsetRight = 178f;
		heroIcon.OffsetBottom = 50f;

		_heroLvLbl = new Label { Text = "Lv.1", HorizontalAlignment = HorizontalAlignment.Center };
		_heroLvLbl.AddThemeFontSizeOverride("font_size", 9);
		_heroLvLbl.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		wrapper.AddChild(_heroLvLbl);
		_heroLvLbl.OffsetLeft = 138f;
		_heroLvLbl.OffsetTop = 51f;
		_heroLvLbl.OffsetRight = 185f;
		_heroLvLbl.OffsetBottom = 65f;

		_heroNameLbl = new Label { Text = "Player", HorizontalAlignment = HorizontalAlignment.Center, ClipText = true };
		_heroNameLbl.AddThemeFontSizeOverride("font_size", 9);
		_heroNameLbl.AddThemeColorOverride("font_color", new Color(0.88f, 0.91f, 0.96f));
		wrapper.AddChild(_heroNameLbl);
		_heroNameLbl.OffsetLeft = 133f;
		_heroNameLbl.OffsetTop = 70f;
		_heroNameLbl.OffsetRight = 189f;
		_heroNameLbl.OffsetBottom = 84f;

		int[] itemStartsNative = { 243, 288, 333, 378, 423, 467 };
		for (int i = 0; i < MatchTelemetryState.HotbarSlotCount; i++)
		{
			int slotIdx = i;
			float sx = itemStartsNative[i] * s;
			float sy = 26f * s;
			float sw = 38f * s;
			float sh = 35f * s;

			var btn = new Button
			{
				Name = $"HotbarSlot_{i}",
				Flat = true,
				FocusMode = Control.FocusModeEnum.None,
				MouseDefaultCursorShape = Control.CursorShape.PointingHand
			};
			btn.Pressed += () =>
			{
				if (_telemetry.TryUseHotbarSlot(slotIdx, out string msg) || !string.IsNullOrEmpty(msg))
					ShowToast(msg);
			};
			wrapper.AddChild(btn);
			btn.OffsetLeft = sx;
			btn.OffsetTop = sy;
			btn.OffsetRight = sx + sw;
			btn.OffsetBottom = sy + sh;
			_hotbarButtons[i] = btn;

			var ic = new TextureRect
			{
				ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
				StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered,
				MouseFilter = Control.MouseFilterEnum.Ignore
			};
			btn.AddChild(ic);
			ic.OffsetLeft = 3f;
			ic.OffsetTop = 2f;
			ic.OffsetRight = sw - 3f;
			ic.OffsetBottom = sh - 2f;
			_hotbarIcons[i] = ic;

			var qty = new Label { HorizontalAlignment = HorizontalAlignment.Right, MouseFilter = Control.MouseFilterEnum.Ignore };
			qty.AddThemeFontSizeOverride("font_size", 8);
			qty.AddThemeColorOverride("font_color", Colors.White);
			btn.AddChild(qty);
			qty.OffsetLeft = 4f;
			qty.OffsetTop = sh - 13f;
			qty.OffsetRight = sw - 2f;
			qty.OffsetBottom = sh;
			_hotbarQtyLabels[i] = qty;

			var cd = new Label
			{
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center,
				Visible = false,
				MouseFilter = Control.MouseFilterEnum.Ignore
			};
			cd.AddThemeFontSizeOverride("font_size", 9);
			cd.AddThemeColorOverride("font_color", new Color(1f, 0.85f, 0.32f));
			btn.AddChild(cd);
			cd.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
			_hotbarCdLabels[i] = cd;
		}

		_goldValLbl = new Label { Text = "350", VerticalAlignment = VerticalAlignment.Center };
		_goldValLbl.AddThemeFontSizeOverride("font_size", 10);
		_goldValLbl.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		wrapper.AddChild(_goldValLbl);
		_goldValLbl.OffsetLeft = 266f * s;
		_goldValLbl.OffsetTop = 79f * s;
		_goldValLbl.OffsetRight = 320f * s;
		_goldValLbl.OffsetBottom = 98f * s;

		_atkValLbl = new Label { Text = "25", VerticalAlignment = VerticalAlignment.Center };
		_atkValLbl.AddThemeFontSizeOverride("font_size", 10);
		_atkValLbl.AddThemeColorOverride("font_color", new Color(0.96f, 0.84f, 0.72f));
		wrapper.AddChild(_atkValLbl);
		_atkValLbl.OffsetLeft = 350f * s;
		_atkValLbl.OffsetTop = 79f * s;
		_atkValLbl.OffsetRight = 398f * s;
		_atkValLbl.OffsetBottom = 98f * s;

		_eqValLbl = new Label { Text = "EQ 0/8", VerticalAlignment = VerticalAlignment.Center };
		_eqValLbl.AddThemeFontSizeOverride("font_size", 9);
		_eqValLbl.AddThemeColorOverride("font_color", new Color(0.68f, 0.78f, 0.92f));
		wrapper.AddChild(_eqValLbl);
		_eqValLbl.OffsetLeft = 404f * s;
		_eqValLbl.OffsetTop = 79f * s;
		_eqValLbl.OffsetRight = 468f * s;
		_eqValLbl.OffsetBottom = 98f * s;

		var expTag = new Label { Text = "Exp", VerticalAlignment = VerticalAlignment.Center };
		expTag.AddThemeFontSizeOverride("font_size", 9);
		expTag.AddThemeColorOverride("font_color", new Color(0.75f, 0.80f, 0.88f));
		wrapper.AddChild(expTag);
		expTag.OffsetLeft = 468f * s;
		expTag.OffsetTop = 79f * s;
		expTag.OffsetRight = 494f * s;
		expTag.OffsetBottom = 98f * s;

		_expBar = new ProgressBar { MinValue = 0, MaxValue = 120, Value = 30, ShowPercentage = false };
		_expBar.AddThemeStyleboxOverride("background", UiStyleFactory.CreateFlatBox(new Color(0.06f, 0.08f, 0.12f, 0.85f), new Color(0.28f, 0.32f, 0.40f, 0.7f), 1, 2));
		_expBar.AddThemeStyleboxOverride("fill", UiStyleFactory.CreateFlatBox(new Color(0.85f, 0.68f, 0.26f, 0.95f), Colors.Transparent, 0, 2));
		wrapper.AddChild(_expBar);
		_expBar.OffsetLeft = 496f * s;
		_expBar.OffsetTop = 85f * s;
		_expBar.OffsetRight = 858f * s;
		_expBar.OffsetBottom = 93f * s;

		int[] skillStartsNative = { 525, 577, 628 };
		string[] skillNames = { "S1", "S2", "S3" };
		Color[] skillTints = { new(0.45f, 0.88f, 1f), new(1f, 0.68f, 0.35f), new(0.84f, 0.56f, 1f) };

		for (int i = 0; i < 3; i++)
		{
			float kx = skillStartsNative[i] * s;
			float ky = 26f * s;
			float kw = 44f * s;
			float kh = 35f * s;

			var box = new Control { Name = $"SkillCard_{i + 1}", MouseFilter = Control.MouseFilterEnum.Ignore };
			wrapper.AddChild(box);
			box.OffsetLeft = kx;
			box.OffsetTop = ky;
			box.OffsetRight = kx + kw;
			box.OffsetBottom = ky + kh;

			_skillTitleLabels[i] = new Label
			{
				Text = skillNames[i],
				HorizontalAlignment = HorizontalAlignment.Center
			};
			_skillTitleLabels[i].AddThemeFontSizeOverride("font_size", 9);
			_skillTitleLabels[i].AddThemeColorOverride("font_color", skillTints[i]);
			box.AddChild(_skillTitleLabels[i]);
			_skillTitleLabels[i].OffsetLeft = 0f;
			_skillTitleLabels[i].OffsetTop = 2f;
			_skillTitleLabels[i].OffsetRight = kw;
			_skillTitleLabels[i].OffsetBottom = 15f;

			_skillCdLabels[i] = new Label
			{
				Text = "Ready",
				HorizontalAlignment = HorizontalAlignment.Center
			};
			_skillCdLabels[i].AddThemeFontSizeOverride("font_size", 8);
			box.AddChild(_skillCdLabels[i]);
			_skillCdLabels[i].OffsetLeft = 0f;
			_skillCdLabels[i].OffsetTop = 15f;
			_skillCdLabels[i].OffsetRight = kw;
			_skillCdLabels[i].OffsetBottom = kh;
		}

		_dashStatusLbl = AddOverlaySlotCaption(wrapper, 679f * s, 28f * s, 44f * s, 32f * s, "DASH", new Color(0.84f, 0.78f, 0.62f));
		AddOverlaySlotCaption(wrapper, 738f * s, 26f * s, 52f * s, 34f * s, "ATK 1", new Color(0.92f, 0.86f, 0.72f));
		AddOverlaySlotCaption(wrapper, 810f * s, 26f * s, 52f * s, 34f * s, "MOVE", new Color(0.76f, 0.86f, 0.96f));
	}

	private void BuildToastBanner()
	{
		_toastPanel = new PanelContainer
		{
			Name = "HudToastPanel",
			Visible = false,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_toastPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateToastStyle());
		AddChild(_toastPanel);
		_toastPanel.AnchorLeft = 0.5f;
		_toastPanel.AnchorRight = 0.5f;
		_toastPanel.AnchorTop = 1f;
		_toastPanel.AnchorBottom = 1f;
		_toastPanel.OffsetLeft = -210f;
		_toastPanel.OffsetRight = 210f;
		_toastPanel.OffsetTop = -126f;
		_toastPanel.OffsetBottom = -94f;

		_toastLabel = new Label
		{
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_toastLabel.AddThemeFontSizeOverride("font_size", 12);
		_toastLabel.AddThemeColorOverride("font_color", UiStyleFactory.ToastTextColor);
		_toastPanel.AddChild(_toastLabel);
	}

	private void BuildGameOverOverlay()
	{
		_gameOverPanel = new PanelContainer
		{
			Name = "GameOverPanel",
			Visible = false,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_gameOverPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
			new Color(0.08f, 0.09f, 0.13f, 0.92f), new Color(0.98f, 0.80f, 0.24f), 2, 12, 20, 14, shadowSize: 10));
		AddChild(_gameOverPanel);
		_gameOverPanel.AnchorLeft = 0.5f;
		_gameOverPanel.AnchorRight = 0.5f;
		_gameOverPanel.AnchorTop = 0.13f;
		_gameOverPanel.AnchorBottom = 0.13f;
		_gameOverPanel.OffsetLeft = -295f;
		_gameOverPanel.OffsetRight = 295f;
		_gameOverPanel.OffsetTop = 0f;
		_gameOverPanel.OffsetBottom = 142f;

		var box = new VBoxContainer
		{
			Alignment = BoxContainer.AlignmentMode.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		box.AddThemeConstantOverride("separation", 6);
		_gameOverTitleLbl = new Label
		{
			Text = "🏆 CHIẾN THẮNG — TOP #1 SINH TỒN!",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_gameOverTitleLbl.AddThemeFontSizeOverride("font_size", 22);
		_gameOverTitleLbl.AddThemeColorOverride("font_color", new Color(1.0f, 0.86f, 0.28f));
		box.AddChild(_gameOverTitleLbl);

		_gameOverSubLbl = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_gameOverSubLbl.AddThemeFontSizeOverride("font_size", 13);
		_gameOverSubLbl.AddThemeColorOverride("font_color", new Color(0.88f, 0.92f, 0.98f));
		box.AddChild(_gameOverSubLbl);

		_gameOverRewardLbl = new Label
		{
			Text = "",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_gameOverRewardLbl.AddThemeFontSizeOverride("font_size", 13);
		_gameOverRewardLbl.AddThemeColorOverride("font_color", new Color(1.0f, 0.88f, 0.42f));
		box.AddChild(_gameOverRewardLbl);

		_gameOverCountdownLbl = new Label
		{
			Text = "Tự động quay về sảnh sau 30s  •  Nhấn [ESC] để về sảnh ngay",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		_gameOverCountdownLbl.AddThemeFontSizeOverride("font_size", 13);
		_gameOverCountdownLbl.AddThemeColorOverride("font_color", new Color(0.55f, 0.94f, 0.68f));
		box.AddChild(_gameOverCountdownLbl);

		_gameOverPanel.AddChild(box);
	}

	private void BuildOverlays()
	{
		_zeroStopOverlay = new HybridZeroStopOverlay();
		AddChild(_zeroStopOverlay);
		if (_director != null) _zeroStopOverlay.BindDirector(_director);

		_matchStats = new MatchStatisticsOverlay();
		_matchStats.Initialize(_telemetry);
		_matchStats.CloseRequested += () =>
		{
			_matchStats.Visible = false;
			UpdateStatsButtonVisual();
		};
		AddChild(_matchStats);

		_inventoryOverlay = new InGameInventoryOverlay();
		_inventoryOverlay.Initialize(_telemetry);
		_inventoryOverlay.CloseRequested += () =>
		{
			_inventoryOverlay.Visible = false;
			NotifyBlockingState();
		};
		_inventoryOverlay.StatusToastRequested += ShowToast;
		AddChild(_inventoryOverlay);

		_tacticalMap = new TacticalMapOverlay();
		_tacticalMap.Initialize(_trackedHero, _telemetry);
		_tacticalMap.CloseRequested += () =>
		{
			_tacticalMap.Visible = false;
			NotifyBlockingState();
		};
		AddChild(_tacticalMap);
	}

	private void RefreshHotbarUi()
	{
		if (!IsInstanceValid(this)) return;

		for (int i = 0; i < MatchTelemetryState.HotbarSlotCount; i++)
		{
			Button btn = _hotbarButtons[i];
			if (btn == null) continue;

			MatchItemStack stack = _telemetry.HotbarSlots[i];
			if (stack != null && stack.Quantity > 0)
			{
				_hotbarIcons[i].Texture = UiIconHelper.Load(stack.IconPath);
				_hotbarIcons[i].Visible = true;
				_hotbarQtyLabels[i].Text = $"x{stack.Quantity}";
				btn.TooltipText = $"{stack.Name} (x{stack.Quantity})\n{stack.Description}";
			}
			else
			{
				_hotbarIcons[i].Texture = null;
				_hotbarIcons[i].Visible = false;
				_hotbarQtyLabels[i].Text = string.Empty;
				btn.TooltipText = $"Ô vật phẩm [{i + 1}] (Mở Túi [Tab] và nhấn phím {i + 1} để gắn)";
			}
		}
	}

	private void UpdateStatsButtonVisual()
	{
		if (_statsBtn == null) return;
		bool open = _matchStats != null && _matchStats.Visible;
		_statsBtn.Icon = UiIconHelper.Load(open ? IconStatsActivePath : IconStatsPath);
	}

	public void ShowToast(string message)
	{
		if (_toastPanel == null || _toastLabel == null || string.IsNullOrWhiteSpace(message)) return;
		_toastLabel.Text = message;
		_toastPanel.Visible = true;
		_toastTimer = 2.4f;
	}

	private void CloseAllOverlays()
	{
		if (_tacticalMap != null) _tacticalMap.Visible = false;
		if (_inventoryOverlay != null) _inventoryOverlay.Visible = false;
		if (_matchStats != null) _matchStats.Visible = false;
		UpdateStatsButtonVisual();
		NotifyBlockingState();
	}

	private void NotifyBlockingState()
	{
		OverlayInputBlockingChanged?.Invoke(IsBlockingOverlayOpen);
	}

	private static Button AddTopRightIconColumn(
		HBoxContainer parent,
		string btnName,
		string iconPath,
		string keyCaption,
		Action onClick,
		bool captionClickAlso = false,
		Action onIconClick = null)
	{
		var col = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Begin };
		col.AddThemeConstantOverride("separation", 2);
		parent.AddChild(col);

		var iconBtn = new Button
		{
			Name = captionClickAlso ? btnName + "_Icon" : btnName,
			Icon = UiIconHelper.Load(iconPath),
			CustomMinimumSize = new Vector2(32f, 30f),
			FocusMode = Control.FocusModeEnum.None,
			IconAlignment = HorizontalAlignment.Center,
			VerticalIconAlignment = VerticalAlignment.Center,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
		};
		iconBtn.AddThemeConstantOverride("icon_max_width", 24);
		iconBtn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.07f, 0.09f, 0.14f, 0.82f), new Color(0.28f, 0.34f, 0.44f, 0.7f), 1, 5));
		iconBtn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.15f, 0.20f, 0.30f, 0.95f), UiStyleFactory.GoldTextColor, 1, 5));
		iconBtn.Pressed += onIconClick ?? onClick;
		col.AddChild(iconBtn);

		if (!string.IsNullOrEmpty(keyCaption))
		{
			var capBtn = new Button
			{
				Name = captionClickAlso ? btnName : btnName + "_Key",
				Text = keyCaption,
				CustomMinimumSize = new Vector2(28f, 16f),
				FocusMode = Control.FocusModeEnum.None,
				MouseDefaultCursorShape = Control.CursorShape.PointingHand
			};
			capBtn.AddThemeFontSizeOverride("font_size", 9);
			capBtn.AddThemeColorOverride("font_color", keyCaption == "Ping" ? new Color(0.45f, 0.92f, 0.56f) : new Color(0.84f, 0.87f, 0.94f));
			capBtn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.09f, 0.11f, 0.16f, 0.9f), new Color(0.32f, 0.37f, 0.48f, 0.8f), 1, 3, 3, 1));
			capBtn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.18f, 0.22f, 0.32f, 0.98f), UiStyleFactory.GoldTextColor, 1, 3, 3, 1));
			capBtn.Pressed += onClick;
			col.AddChild(capBtn);
		}

		return iconBtn;
	}

	private static Button CreateKeyBadgeButton(string keyCap, string labelText, float w, float h)
	{
		var btn = new Button
		{
			Text = $"[{keyCap}] {labelText}",
			CustomMinimumSize = new Vector2(w, h),
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
		};
		btn.AddThemeFontSizeOverride("font_size", 10);
		btn.AddThemeColorOverride("font_color", new Color(0.86f, 0.89f, 0.95f));
		btn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.09f, 0.11f, 0.16f, 0.92f), new Color(0.36f, 0.40f, 0.50f, 0.85f), 1, 3, 4, 1));
		btn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.16f, 0.20f, 0.28f, 0.98f), UiStyleFactory.GoldTextColor, 1, 3, 4, 1));
		return btn;
	}

	private static Label AddOverlaySlotCaption(Control parent, float x, float y, float w, float h, string text, Color col)
	{
		var l = new Label
		{
			Text = text,
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center,
			MouseFilter = Control.MouseFilterEnum.Ignore
		};
		l.AddThemeFontSizeOverride("font_size", 8);
		l.AddThemeColorOverride("font_color", col);
		parent.AddChild(l);
		l.OffsetLeft = x;
		l.OffsetTop = y;
		l.OffsetRight = x + w;
		l.OffsetBottom = y + h;
		return l;
	}
}
