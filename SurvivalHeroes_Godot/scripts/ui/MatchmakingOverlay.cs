using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Overlay ghep tran 2 pha ngay tai Sanh chinh (Lobby.tscn):
/// - Pha 1 (Searching): Thanh trang thai noi o mep tren man hinh, khong chan thao tac Sanh, dem thoi gian & so chien binh (X / 12) + nut HUY.
/// - Pha 2 (MatchFound): Popup khung 9-slice vang co o giua man hinh voi 12 o san sang, dem nguoc 10s, nut SAN SANG / TU CHOI.
/// </summary>
public partial class MatchmakingOverlay : Control
{
	public enum QueueState
	{
		Idle,
		Searching,
		MatchFound,
		AcceptedLaunching
	}

	public event Action QueueCancelled;
	public event Action MatchAccepted;

	public QueueState CurrentState { get; private set; } = QueueState.Idle;
	public bool IsActive => CurrentState != QueueState.Idle;

	private const int TotalWarriors = 12;
	private const float MatchFoundTimeoutSeconds = 10.0f;

	private CenterContainer _queueTopContainer;
	private PanelContainer _queueBarPanel;
	private Label _queueTitleLabel;
	private Label _queueStatusLabel;
	private Label _queueSpinnerLabel;
	private Button _btnCancelQueue;

	private ColorRect _modalBackdrop;
	private PanelContainer _matchFoundCard;
	private Label _matchFoundSubtitleLabel;
	private Label _matchFoundReadyCountLabel;
	private Label _matchFoundCountdownLabel;
	private ProgressBar _countdownBar;
	private Button _btnDecline;
	private Button _btnAccept;
	private readonly List<Panel> _warriorSlots = new();

	private StyleBoxFlat _slotPendingStyle;
	private StyleBoxFlat _slotReadyStyle;
	private StyleBoxFlat _slotPlayerReadyStyle;

	private string _modeName = "Đơn";
	private float _searchElapsed;
	private float _targetSearchDuration = 3.4f;
	private int _foundWarriors = 1;
	private float _matchFoundRemaining;
	private bool _localPlayerAccepted;
	private int _acceptedCount;
	private float _botAcceptAccumulator;
	private float _launchDelayTimer;
	private float _pulseTime;
	private readonly RandomNumberGenerator _rng = new();

	public override void _Ready()
	{
		Name = "MatchmakingOverlay";
		SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
		MouseFilter = MouseFilterEnum.Ignore;
		ZIndex = 60;
		_rng.Randomize();

		BuildStyles();
		BuildQueueTopBar();
		BuildMatchFoundModal();
		HideAll();
	}

	public override void _Process(double delta)
	{
		if (CurrentState == QueueState.Idle) return;

		float dt = (float)delta;
		_pulseTime += dt;

		if (CurrentState == QueueState.Searching)
		{
			UpdateSearching(dt);
		}
		else if (CurrentState == QueueState.MatchFound)
		{
			UpdateMatchFound(dt);
		}
		else if (CurrentState == QueueState.AcceptedLaunching)
		{
			_launchDelayTimer -= dt;
			if (_launchDelayTimer <= 0f)
			{
				CurrentState = QueueState.Idle;
				MatchAccepted?.Invoke();
			}
		}
	}

	public void StartQueue(string modeDisplayName)
	{
		_modeName = string.IsNullOrWhiteSpace(modeDisplayName) ? "Đơn" : modeDisplayName;
		CurrentState = QueueState.Searching;
		_searchElapsed = 0f;
		_targetSearchDuration = _rng.RandfRange(2.8f, 4.2f);
		_foundWarriors = 1;
		_localPlayerAccepted = false;
		_acceptedCount = 0;

		if (_queueTitleLabel != null)
		{
			_queueTitleLabel.Text = $"ĐANG TÌM TRẬN • ĐẤU TRƯỜNG CỔ ({_modeName.ToUpperInvariant()})";
		}

		UpdateQueueLabels();

		if (_modalBackdrop != null) _modalBackdrop.Visible = false;
		if (_queueTopContainer != null)
		{
			_queueTopContainer.Visible = true;
			_queueTopContainer.Modulate = new Color(1f, 1f, 1f, 0f);
			_queueTopContainer.OffsetTop = 52f;
			_queueTopContainer.OffsetBottom = 128f;
			Tween tw = CreateTween().SetParallel(true);
			tw.SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
			tw.TweenProperty(_queueTopContainer, "modulate:a", 1f, 0.22f);
			tw.TweenProperty(_queueTopContainer, "offset_top", 74f, 0.22f);
			tw.TweenProperty(_queueTopContainer, "offset_bottom", 150f, 0.22f);
		}
	}

	public void CancelQueue(bool emitEvent = true)
	{
		if (CurrentState == QueueState.Idle || CurrentState == QueueState.AcceptedLaunching) return;

		CurrentState = QueueState.Idle;
		HideAll();
		if (emitEvent) QueueCancelled?.Invoke();
	}

	private void UpdateSearching(float dt)
	{
		_searchElapsed += dt;

		float progress = Mathf.Clamp(_searchElapsed / Math.Max(0.5f, _targetSearchDuration), 0f, 1f);
		// Eased ramp of players joining the match (1 -> 12)
		int simulatedCount = 1 + Mathf.FloorToInt(Mathf.Ease(progress, 0.72f) * (TotalWarriors - 1));
		_foundWarriors = Math.Clamp(simulatedCount, 1, TotalWarriors);

		// Check real Photon room player count if already connected in a room
		var photon = Photon.Pun.GodotBridge.GodotPhotonService.Instance;
		if (photon != null && photon.InRoom && photon.CurrentRoom != null)
		{
			_foundWarriors = Math.Max(_foundWarriors, Math.Clamp((int)photon.CurrentRoom.PlayerCount, 1, TotalWarriors));
		}

		UpdateQueueLabels();

		if (_queueSpinnerLabel != null)
		{
			float glow = 0.65f + 0.35f * Mathf.Sin(_pulseTime * 5.2f);
			_queueSpinnerLabel.Modulate = new Color(1f, 0.88f, 0.45f, glow);
		}

		if (_searchElapsed >= _targetSearchDuration)
		{
			EnterMatchFoundPhase();
		}
	}

	private void UpdateQueueLabels()
	{
		if (_queueStatusLabel == null) return;
		int totalSec = Mathf.FloorToInt(_searchElapsed);
		int mins = totalSec / 60;
		int secs = totalSec % 60;
		_queueStatusLabel.Text = $"Thời gian chờ: {mins:00}:{secs:00}   •   Đã ghép: {_foundWarriors} / {TotalWarriors} chiến binh";
	}

	private void EnterMatchFoundPhase()
	{
		CurrentState = QueueState.MatchFound;
		_matchFoundRemaining = MatchFoundTimeoutSeconds;
		_localPlayerAccepted = false;
		_acceptedCount = 2; // 2 bots already quick-accepted
		_botAcceptAccumulator = 0f;

		if (_queueTopContainer != null) _queueTopContainer.Visible = false;
		if (_matchFoundSubtitleLabel != null)
		{
			_matchFoundSubtitleLabel.Text = $"TÀN TÍCH AVALON (720M)  •  CHẾ ĐỘ {_modeName.ToUpperInvariant()}  •  {TotalWarriors} CHIẾN BINH";
		}

		if (_btnAccept != null)
		{
			_btnAccept.Disabled = false;
			_btnAccept.Text = "SẴN SÀNG";
		}
		if (_btnDecline != null) _btnDecline.Disabled = false;

		RefreshWarriorSlots();
		UpdateCountdownVisual();

		if (_modalBackdrop != null)
		{
			_modalBackdrop.Visible = true;
			_modalBackdrop.Modulate = new Color(1f, 1f, 1f, 0f);
			if (_matchFoundCard != null)
			{
				_matchFoundCard.Scale = new Vector2(0.92f, 0.92f);
				_matchFoundCard.PivotOffset = _matchFoundCard.CustomMinimumSize * 0.5f;
			}

			Tween tw = CreateTween().SetParallel(true);
			tw.SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
			tw.TweenProperty(_modalBackdrop, "modulate:a", 1f, 0.24f);
			if (_matchFoundCard != null)
			{
				tw.TweenProperty(_matchFoundCard, "scale", Vector2.One, 0.26f);
			}
		}
	}

	private void UpdateMatchFound(float dt)
	{
		_matchFoundRemaining = Math.Max(0f, _matchFoundRemaining - dt);
		UpdateCountdownVisual();

		// Other warriors gradually press Ready
		int maxBotsReady = _localPlayerAccepted ? TotalWarriors : TotalWarriors - 1;
		if (_acceptedCount < maxBotsReady)
		{
			float acceptInterval = _localPlayerAccepted ? 0.08f : 0.48f;
			_botAcceptAccumulator += dt;
			if (_botAcceptAccumulator >= acceptInterval)
			{
				_botAcceptAccumulator = 0f;
				_acceptedCount = Math.Min(maxBotsReady, _acceptedCount + 1);
				RefreshWarriorSlots();
			}
		}

		if (_localPlayerAccepted && _acceptedCount >= TotalWarriors)
		{
			CurrentState = QueueState.AcceptedLaunching;
			_launchDelayTimer = 0.35f;
			if (_matchFoundCountdownLabel != null)
			{
				_matchFoundCountdownLabel.Text = "ĐỦ 12/12 CHIẾN BINH — ĐANG VÀO CHIẾN TRƯỜNG...";
			}
			return;
		}

		if (!_localPlayerAccepted && _matchFoundRemaining <= 0f)
		{
			CancelQueue(emitEvent: true);
		}
	}

	private void OnAcceptPressed()
	{
		if (CurrentState != QueueState.MatchFound || _localPlayerAccepted) return;

		_localPlayerAccepted = true;
		_acceptedCount = Math.Min(TotalWarriors, Math.Max(_acceptedCount + 1, 9));
		if (_btnAccept != null)
		{
			_btnAccept.Disabled = true;
			_btnAccept.Text = "ĐÃ SẴN SÀNG ✓";
		}
		if (_btnDecline != null) _btnDecline.Disabled = true;

		RefreshWarriorSlots();
	}

	private void OnDeclinePressed()
	{
		CancelQueue(emitEvent: true);
	}

	private void RefreshWarriorSlots()
	{
		int botsReady = _localPlayerAccepted ? Math.Max(0, _acceptedCount - 1) : _acceptedCount;

		for (int i = 0; i < _warriorSlots.Count; i++)
		{
			StyleBoxFlat style;
			if (i == 0)
			{
				style = _localPlayerAccepted ? _slotPlayerReadyStyle : _slotPendingStyle;
			}
			else
			{
				style = i <= botsReady ? _slotReadyStyle : _slotPendingStyle;
			}
			_warriorSlots[i].AddThemeStyleboxOverride("panel", style);
		}

		if (_matchFoundReadyCountLabel != null)
		{
			_matchFoundReadyCountLabel.Text = $"Sẵn sàng: {_acceptedCount} / {TotalWarriors}";
		}
	}

	private void UpdateCountdownVisual()
	{
		if (_countdownBar != null)
		{
			_countdownBar.Value = (_matchFoundRemaining / MatchFoundTimeoutSeconds) * 100.0;
		}

		if (_matchFoundCountdownLabel != null && !_localPlayerAccepted)
		{
			_matchFoundCountdownLabel.Text = $"Xác nhận trong {Mathf.CeilToInt(_matchFoundRemaining)} giây";
		}
		else if (_matchFoundCountdownLabel != null && _localPlayerAccepted)
		{
			_matchFoundCountdownLabel.Text = "Đang chờ các chiến binh còn lại xác nhận...";
		}
	}

	private void HideAll()
	{
		if (_queueTopContainer != null) _queueTopContainer.Visible = false;
		if (_modalBackdrop != null) _modalBackdrop.Visible = false;
	}

	private void BuildStyles()
	{
		_slotPendingStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.08f, 0.12f, 0.22f, 0.92f),
			new Color(0.42f, 0.49f, 0.64f, 0.75f),
			2, 6);

		_slotReadyStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.14f, 0.52f, 0.36f, 0.96f),
			new Color(0.55f, 0.96f, 0.72f, 1f),
			2, 6, shadowSize: 4, shadowColor: new Color(0.28f, 0.88f, 0.56f, 0.35f), shadowOffset: Vector2.Zero);

		_slotPlayerReadyStyle = UiStyleFactory.CreateFlatBox(
			new Color(0.86f, 0.61f, 0.18f, 1f),
			new Color(1f, 0.93f, 0.62f, 1f),
			2, 6, shadowSize: 6, shadowColor: new Color(0.98f, 0.82f, 0.36f, 0.45f), shadowOffset: Vector2.Zero);
	}

	private void BuildQueueTopBar()
	{
		_queueTopContainer = new CenterContainer
		{
			Name = "QueueTopContainer",
			MouseFilter = MouseFilterEnum.Ignore
		};
		AddChild(_queueTopContainer);
		_queueTopContainer.SetAnchorsAndOffsetsPreset(LayoutPreset.TopWide);
		_queueTopContainer.OffsetTop = 74f;
		_queueTopContainer.OffsetBottom = 150f;

		_queueBarPanel = new PanelContainer
		{
			Name = "QueueStatusBar",
			CustomMinimumSize = new Vector2(450f, 68f),
			MouseFilter = MouseFilterEnum.Stop
		};

		StyleBox panelStyle = LoadOrnateFrame("res://assets/ui/frames/frame_card_gold.png", 36f, 24f, 18f, 10f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(
				new Color(0.05f, 0.08f, 0.16f, 0.94f),
				new Color(0.89f, 0.71f, 0.34f, 0.95f),
				2, 12, marginH: 18, marginV: 10, shadowSize: 12);
		_queueBarPanel.AddThemeStyleboxOverride("panel", panelStyle);

		var row = new HBoxContainer();
		row.AddThemeConstantOverride("separation", 14);
		_queueBarPanel.AddChild(row);

		_queueSpinnerLabel = new Label
		{
			Text = "◆",
			VerticalAlignment = VerticalAlignment.Center,
			HorizontalAlignment = HorizontalAlignment.Center,
			CustomMinimumSize = new Vector2(24f, 0f)
		};
		_queueSpinnerLabel.AddThemeFontSizeOverride("font_size", 22);
		_queueSpinnerLabel.AddThemeColorOverride("font_color", new Color(0.99f, 0.85f, 0.42f, 1f));
		row.AddChild(_queueSpinnerLabel);

		var textCol = new VBoxContainer { SizeFlagsHorizontal = SizeFlags.ExpandFill, SizeFlagsVertical = SizeFlags.ShrinkCenter };
		textCol.AddThemeConstantOverride("separation", 2);
		row.AddChild(textCol);

		_queueTitleLabel = new Label { Text = "ĐANG TÌM TRẬN • ĐẤU TRƯỜNG CỔ" };
		_queueTitleLabel.AddThemeFontSizeOverride("font_size", 14);
		_queueTitleLabel.AddThemeColorOverride("font_color", new Color(0.99f, 0.87f, 0.49f, 1f));
		textCol.AddChild(_queueTitleLabel);

		_queueStatusLabel = new Label { Text = "Thời gian chờ: 00:00   •   Đã ghép: 1 / 12 chiến binh" };
		_queueStatusLabel.AddThemeFontSizeOverride("font_size", 12);
		_queueStatusLabel.AddThemeColorOverride("font_color", new Color(0.86f, 0.91f, 0.98f, 0.95f));
		textCol.AddChild(_queueStatusLabel);

		_btnCancelQueue = new Button
		{
			Text = "HỦY",
			CustomMinimumSize = new Vector2(72f, 34f),
			SizeFlagsVertical = SizeFlags.ShrinkCenter,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		_btnCancelQueue.AddThemeFontSizeOverride("font_size", 13);
		_btnCancelQueue.AddThemeColorOverride("font_color", new Color(1f, 0.88f, 0.88f, 1f));
		_btnCancelQueue.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(
			new Color(0.45f, 0.12f, 0.14f, 0.92f), new Color(0.92f, 0.42f, 0.42f, 0.92f), 1, 8, marginH: 10, marginV: 4));
		_btnCancelQueue.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(
			new Color(0.62f, 0.16f, 0.18f, 0.98f), new Color(1f, 0.65f, 0.65f, 1f), 2, 8, marginH: 10, marginV: 4));
		_btnCancelQueue.AddThemeStyleboxOverride("pressed", UiStyleFactory.CreateFlatBox(
			new Color(0.36f, 0.09f, 0.11f, 1f), new Color(0.88f, 0.36f, 0.36f, 1f), 1, 8, marginH: 10, marginV: 4));
		_btnCancelQueue.Pressed += () => CancelQueue(emitEvent: true);
		row.AddChild(_btnCancelQueue);

		_queueTopContainer.AddChild(_queueBarPanel);
	}

	private void BuildMatchFoundModal()
	{
		_modalBackdrop = new ColorRect
		{
			Name = "MatchFoundBackdrop",
			Color = new Color(0.02f, 0.04f, 0.09f, 0.72f),
			MouseFilter = MouseFilterEnum.Stop
		};
		AddChild(_modalBackdrop);
		_modalBackdrop.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var center = new CenterContainer();
		_modalBackdrop.AddChild(center);
		center.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		_matchFoundCard = new PanelContainer
		{
			Name = "MatchFoundCard",
			CustomMinimumSize = new Vector2(560f, 355f)
		};
		StyleBox cardStyle = LoadOrnateFrame("res://assets/ui/frames/frame_card_gold.png", 44f, 44f, 34f, 28f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(
				new Color(0.05f, 0.08f, 0.16f, 0.96f),
				new Color(0.89f, 0.71f, 0.34f, 1f),
				3, 14, marginH: 32, marginV: 26, shadowSize: 22);
		_matchFoundCard.AddThemeStyleboxOverride("panel", cardStyle);
		center.AddChild(_matchFoundCard);

		var vbox = new VBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		vbox.AddThemeConstantOverride("separation", 14);
		_matchFoundCard.AddChild(vbox);

		var title = new Label
		{
			Text = "ĐÃ TÌM THẤY TRẬN ĐẤU!",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		title.AddThemeFontSizeOverride("font_size", 28);
		title.AddThemeColorOverride("font_color", new Color(0.99f, 0.87f, 0.48f, 1f));
		title.AddThemeColorOverride("font_outline_color", new Color(0.14f, 0.08f, 0.02f, 1f));
		title.AddThemeConstantOverride("outline_size", 4);
		vbox.AddChild(title);

		_matchFoundSubtitleLabel = new Label
		{
			Text = "TÀN TÍCH AVALON (720M)  •  CHẾ ĐỘ ĐƠN  •  12 CHIẾN BINH",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_matchFoundSubtitleLabel.AddThemeFontSizeOverride("font_size", 13);
		_matchFoundSubtitleLabel.AddThemeColorOverride("font_color", new Color(0.84f, 0.9f, 0.98f, 0.94f));
		vbox.AddChild(_matchFoundSubtitleLabel);

		// 12 Warrior Ready Badges (2 rows x 6)
		var slotCenter = new CenterContainer();
		vbox.AddChild(slotCenter);

		var grid = new GridContainer { Columns = 6 };
		grid.AddThemeConstantOverride("h_separation", 10);
		grid.AddThemeConstantOverride("v_separation", 10);
		slotCenter.AddChild(grid);

		_warriorSlots.Clear();
		for (int i = 0; i < TotalWarriors; i++)
		{
			var slot = new Panel { CustomMinimumSize = new Vector2(56f, 26f) };
			slot.AddThemeStyleboxOverride("panel", _slotPendingStyle);
			var lbl = new Label
			{
				Text = i == 0 ? "BẠN" : $"#{i + 1}",
				HorizontalAlignment = HorizontalAlignment.Center,
				VerticalAlignment = VerticalAlignment.Center
			};
			lbl.SetAnchorsPreset(LayoutPreset.FullRect);
			lbl.AddThemeFontSizeOverride("font_size", 11);
			lbl.AddThemeColorOverride("font_color", new Color(0.97f, 0.98f, 1f, 0.96f));
			slot.AddChild(lbl);
			grid.AddChild(slot);
			_warriorSlots.Add(slot);
		}

		_matchFoundReadyCountLabel = new Label
		{
			Text = "Sẵn sàng: 2 / 12",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_matchFoundReadyCountLabel.AddThemeFontSizeOverride("font_size", 14);
		_matchFoundReadyCountLabel.AddThemeColorOverride("font_color", new Color(0.55f, 0.96f, 0.72f, 1f));
		vbox.AddChild(_matchFoundReadyCountLabel);

		// Countdown progress bar
		_countdownBar = new ProgressBar
		{
			MinValue = 0,
			MaxValue = 100,
			Value = 100,
			ShowPercentage = false,
			CustomMinimumSize = new Vector2(0f, 10f)
		};
		_countdownBar.AddThemeStyleboxOverride("background", UiStyleFactory.CreateFlatBox(
			new Color(0.03f, 0.05f, 0.11f, 0.95f), new Color(0.45f, 0.36f, 0.18f, 0.7f), 1, 5));
		_countdownBar.AddThemeStyleboxOverride("fill", UiStyleFactory.CreateFlatBox(
			new Color(0.95f, 0.73f, 0.24f, 1f), Colors.Transparent, 0, 5));
		vbox.AddChild(_countdownBar);

		_matchFoundCountdownLabel = new Label
		{
			Text = "Xác nhận trong 10 giây",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		_matchFoundCountdownLabel.AddThemeFontSizeOverride("font_size", 13);
		_matchFoundCountdownLabel.AddThemeColorOverride("font_color", new Color(0.96f, 0.87f, 0.62f, 0.95f));
		vbox.AddChild(_matchFoundCountdownLabel);

		// Buttons Row
		var btnRow = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.Center };
		btnRow.AddThemeConstantOverride("separation", 18);
		vbox.AddChild(btnRow);

		_btnDecline = new Button
		{
			Text = "TỪ CHỐI",
			CustomMinimumSize = new Vector2(150f, 48f),
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		_btnDecline.AddThemeFontSizeOverride("font_size", 16);
		_btnDecline.AddThemeColorOverride("font_color", new Color(0.94f, 0.96f, 0.99f, 1f));
		StyleBox declineNormal = LoadOrnateFrame("res://assets/ui/frames/frame_menu_btn_normal.png", 26f, 20f, 14f, 8f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(new Color(0.11f, 0.16f, 0.28f, 0.95f), new Color(0.6f, 0.68f, 0.82f, 0.85f), 2, 10);
		StyleBox declineHover = LoadOrnateFrame("res://assets/ui/frames/frame_menu_btn_hover.png", 26f, 20f, 14f, 8f)
			?? declineNormal;
		_btnDecline.AddThemeStyleboxOverride("normal", declineNormal);
		_btnDecline.AddThemeStyleboxOverride("hover", declineHover);
		_btnDecline.AddThemeStyleboxOverride("pressed", declineNormal);
		_btnDecline.Pressed += OnDeclinePressed;
		btnRow.AddChild(_btnDecline);

		_btnAccept = new Button
		{
			Text = "SẴN SÀNG",
			CustomMinimumSize = new Vector2(210f, 52f),
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		_btnAccept.AddThemeFontSizeOverride("font_size", 20);
		_btnAccept.AddThemeColorOverride("font_color", Colors.White);
		_btnAccept.AddThemeColorOverride("font_outline_color", new Color(0.36f, 0.19f, 0.02f, 1f));
		_btnAccept.AddThemeConstantOverride("outline_size", 4);
		StyleBox acceptNormal = LoadOrnateFrame("res://assets/ui/frames/frame_cta_gold_normal.png", 28f, 22f, 16f, 8f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(new Color(0.9f, 0.6f, 0.16f, 1f), new Color(1f, 0.9f, 0.56f, 1f), 2, 10);
		StyleBox acceptHover = LoadOrnateFrame("res://assets/ui/frames/frame_cta_gold_hover.png", 28f, 22f, 16f, 8f)
			?? acceptNormal;
		_btnAccept.AddThemeStyleboxOverride("normal", acceptNormal);
		_btnAccept.AddThemeStyleboxOverride("hover", acceptHover);
		_btnAccept.AddThemeStyleboxOverride("pressed", acceptNormal);
		_btnAccept.AddThemeStyleboxOverride("disabled", acceptNormal);
		_btnAccept.Pressed += OnAcceptPressed;
		btnRow.AddChild(_btnAccept);
	}

	private static StyleBoxTexture LoadOrnateFrame(string path, float texH, float texV, float marginH, float marginV)
	{
		Texture2D tex = null;
		if (ResourceLoader.Exists(path))
		{
			tex = GD.Load<Texture2D>(path);
		}
		if (tex == null)
		{
			string absPath = ProjectSettings.GlobalizePath(path);
			if (System.IO.File.Exists(absPath))
			{
				var img = new Image();
				if (img.Load(absPath) == Error.Ok && !img.IsEmpty())
				{
					tex = ImageTexture.CreateFromImage(img);
				}
			}
		}
		if (tex == null) return null;

		return new StyleBoxTexture
		{
			Texture = tex,
			TextureMarginLeft = texH,
			TextureMarginRight = texH,
			TextureMarginTop = texV,
			TextureMarginBottom = texV,
			ContentMarginLeft = marginH,
			ContentMarginRight = marginH,
			ContentMarginTop = marginV,
			ContentMarginBottom = marginV
		};
	}
}
