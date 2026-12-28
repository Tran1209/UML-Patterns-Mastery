using System;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Giao dien [M] TACTICAL MAP toan man hinh su dung bo khung gothic + ban do Map 720 truc tiep.
/// </summary>
public partial class TacticalMapOverlay : Control
{
	private const string TopBarTexPath = "res://assets/ui/hud/tactical_topbar.png";
	private const string LeftPanelTexPath = "res://assets/ui/hud/tactical_left_panel.png";
	private const string RightPanelTexPath = "res://assets/ui/hud/tactical_right_panel.png";

	public event Action CloseRequested;

	private Node3D _trackedHero;
	private MatchTelemetryState _telemetry;

	private ArenaMapView _mapView;
	private Control _worldMapLayer;
	private PanelContainer _questsLayer;

	private Label _topCircleLbl;
	private Label _topAliveLbl;
	private Label _topShrinkLbl;
	private Label _topKillsLbl;
	private Label _topPerfLbl;

	private readonly Label[] _squadLabels = new Label[4];
	private Label _infoCircleLbl;
	private Label _infoShrinkLbl;
	private Label _infoAliveLbl;
	private Label _obj1Lbl;
	private Label _obj2Lbl;

	private ColorRect _worldTabUnderline;
	private ColorRect _questsTabUnderline;

	public void Initialize(Node3D trackedHero, MatchTelemetryState telemetry)
	{
		_trackedHero = trackedHero;
		_telemetry = telemetry;
		_mapView?.Bind(_trackedHero, _telemetry);
	}

	public override void _Ready()
	{
		Name = "TacticalMapOverlay";
		Visible = false;
		MouseFilter = MouseFilterEnum.Stop;
		SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		BuildLayout();
		if (_telemetry != null) _mapView?.Bind(_trackedHero, _telemetry);
		SelectTab(showQuests: false);
	}

	public void RefreshLive()
	{
		if (!Visible || _telemetry == null) return;

		int kills = _telemetry.PersonalKills;
		int fps = (int)Engine.GetFramesPerSecond();

		if (_topCircleLbl != null) _topCircleLbl.Text = $"MATCH: CIRCLE #{_telemetry.CurrentCircle}";
		if (_topAliveLbl != null) _topAliveLbl.Text = $"{_telemetry.PlayersAlive:00} / {_telemetry.TotalPlayers} Alive";
		if (_topShrinkLbl != null) _topShrinkLbl.Text = $"Safe area shrinks in {_telemetry.FormatShrinkTime()}";
		if (_topKillsLbl != null) _topKillsLbl.Text = $"{kills}";
		if (_topPerfLbl != null) _topPerfLbl.Text = $"24 ms | {fps:000} FPS";

		for (int i = 0; i < 4; i++)
		{
			if (_squadLabels[i] == null) continue;
			bool hasMember = i < _telemetry.SquadMembers.Count;
			_squadLabels[i].Visible = hasMember;
			if (hasMember)
			{
				SquadMemberSnapshot m = _telemetry.SquadMembers[i];
				_squadLabels[i].Text = $"{m.Name} (Lv.{m.Level})";
				_squadLabels[i].AddThemeColorOverride("font_color", m.IsLocalPlayer ? UiStyleFactory.GoldTextColor : new Color(0.86f, 0.89f, 0.94f));
			}
		}

		if (_infoCircleLbl != null) _infoCircleLbl.Text = $"Circle #{_telemetry.CurrentCircle}";
		if (_infoShrinkLbl != null) _infoShrinkLbl.Text = $"Shrinking in {_telemetry.FormatShrinkTime()}";
		if (_infoAliveLbl != null) _infoAliveLbl.Text = $"Players Remaining: {_telemetry.PlayersAlive}";

		if (_obj1Lbl != null)
			_obj1Lbl.Text = kills >= 3 ? "✓ Hạ gục 3 mục tiêu (Completed)" : $"◇ Hạ gục 3 mục tiêu ({kills}/3)";
		if (_obj2Lbl != null)
			_obj2Lbl.Text = _telemetry.ItemsLooted >= 1 ? $"✓ Nhặt trang bị ({_telemetry.ItemsLooted})" : "◇ Nhặt vật phẩm quanh sân [F]";
	}

	public override void _Input(InputEvent @event)
	{
		if (!Visible || @event is not InputEventKey key || !key.Pressed || key.Echo) return;

		Key k = key.Keycode != Key.None ? key.Keycode : key.PhysicalKeycode;
		if (k is Key.Plus or Key.Equal or Key.KpAdd)
		{
			_mapView?.ZoomIn();
			GetViewport().SetInputAsHandled();
		}
		else if (k is Key.Minus or Key.KpSubtract)
		{
			_mapView?.ZoomOut();
			GetViewport().SetInputAsHandled();
		}
		else if (k == Key.F || key.PhysicalKeycode == Key.F)
		{
			_mapView?.PingAtPlayer();
			GetViewport().SetInputAsHandled();
		}
		else if (k == Key.R || key.PhysicalKeycode == Key.R)
		{
			_mapView?.ResetFullMap();
			GetViewport().SetInputAsHandled();
		}
	}

	private void BuildLayout()
	{
		var bg = new ColorRect { Color = new Color(0.05f, 0.07f, 0.11f, 0.98f) };
		AddChild(bg);
		bg.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var topTex = new TextureRect
		{
			Name = "TopBarTexture",
			Texture = UiIconHelper.Load(TopBarTexPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale
		};
		AddChild(topTex);
		topTex.AnchorLeft = 0f;
		topTex.AnchorTop = 0f;
		topTex.AnchorRight = 1f;
		topTex.AnchorBottom = 0f;
		topTex.OffsetLeft = 0f;
		topTex.OffsetTop = 0f;
		topTex.OffsetRight = 0f;
		topTex.OffsetBottom = 82f;

		_topCircleLbl = AddProportionalLabel(topTex, 268f / 1344f, 0.18f, 450f / 1344f, 0.50f, "MATCH: CIRCLE #1", new Color(0.84f, 0.75f, 0.52f), 13);
		_topAliveLbl = AddProportionalLabel(topTex, 906f / 1344f, 0.18f, 1032f / 1344f, 0.50f, "48 / 100 Alive", Colors.White, 13);
		_topShrinkLbl = AddProportionalLabel(topTex, 1068f / 1344f, 0.18f, 1270f / 1344f, 0.50f, "Safe area shrinks in 01:30", new Color(0.92f, 0.86f, 0.68f), 12);
		_topKillsLbl = AddProportionalLabel(topTex, 1300f / 1344f, 0.18f, 1340f / 1344f, 0.50f, "0", Colors.White, 13);
		_topPerfLbl = AddProportionalLabel(topTex, 1210f / 1344f, 0.01f, 1338f / 1344f, 0.18f, "24 ms | 060 FPS", new Color(0.46f, 0.94f, 0.58f), 9);
		_topPerfLbl.HorizontalAlignment = HorizontalAlignment.Right;

		Button btnWorld = AddHotspotButton(topTex, "WORLD MAP", 18f / 1344f, 0.58f, 140f / 1344f, 0.98f, () => SelectTab(false));
		btnWorld.Modulate = new Color(1, 1, 1, 0.01f);
		_worldTabUnderline = new ColorRect { Color = new Color(0.95f, 0.76f, 0.34f, 0.95f), MouseFilter = MouseFilterEnum.Ignore };
		topTex.AddChild(_worldTabUnderline);
		_worldTabUnderline.AnchorLeft = 22f / 1344f;
		_worldTabUnderline.AnchorRight = 136f / 1344f;
		_worldTabUnderline.AnchorTop = 0.94f;
		_worldTabUnderline.AnchorBottom = 0.99f;

		Button btnQuests = AddHotspotButton(topTex, "QUESTS", 144f / 1344f, 0.58f, 246f / 1344f, 0.98f, () => SelectTab(true));
		btnQuests.Modulate = new Color(1, 1, 1, 0.01f);
		_questsTabUnderline = new ColorRect { Color = new Color(0.95f, 0.76f, 0.34f, 0.95f), Visible = false, MouseFilter = MouseFilterEnum.Ignore };
		topTex.AddChild(_questsTabUnderline);
		_questsTabUnderline.AnchorLeft = 148f / 1344f;
		_questsTabUnderline.AnchorRight = 236f / 1344f;
		_questsTabUnderline.AnchorTop = 0.94f;
		_questsTabUnderline.AnchorBottom = 0.99f;

		Button btnCloseTop = AddHotspotButton(topTex, "[M] CLOSE / ESC", 1195f / 1344f, 0.58f, 1336f / 1344f, 0.98f, () => CloseRequested?.Invoke());
		btnCloseTop.Modulate = new Color(1, 1, 1, 0.01f);

		_worldMapLayer = new Control { Name = "WorldMapLayer" };
		AddChild(_worldMapLayer);
		_worldMapLayer.AnchorLeft = 0f;
		_worldMapLayer.AnchorTop = 0f;
		_worldMapLayer.AnchorRight = 1f;
		_worldMapLayer.AnchorBottom = 1f;
		_worldMapLayer.OffsetLeft = 0f;
		_worldMapLayer.OffsetTop = 82f;
		_worldMapLayer.OffsetRight = 0f;
		_worldMapLayer.OffsetBottom = 0f;

		_mapView = new ArenaMapView
		{
			Name = "TacticalMapCanvas",
			IsTacticalMode = true
		};
		_worldMapLayer.AddChild(_mapView);
		_mapView.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);

		var leftTex = new TextureRect
		{
			Name = "LeftSquadLegendFrame",
			Texture = UiIconHelper.Load(LeftPanelTexPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = MouseFilterEnum.Stop
		};
		_worldMapLayer.AddChild(leftTex);
		leftTex.OffsetLeft = 18f;
		leftTex.OffsetTop = 18f;
		leftTex.OffsetRight = 212f;
		leftTex.OffsetBottom = 406f;

		float scaleY = 388f / 444f;
		float[] squadY = { 50f, 86f, 122f, 158f };
		for (int i = 0; i < 4; i++)
		{
			var lbl = new Label
			{
				Text = $"Player {i + 1} (Lv.1)",
				VerticalAlignment = VerticalAlignment.Center
			};
			lbl.AddThemeFontSizeOverride("font_size", 11);
			leftTex.AddChild(lbl);
			lbl.OffsetLeft = 45f;
			lbl.OffsetTop = squadY[i] * scaleY;
			lbl.OffsetRight = 184f;
			lbl.OffsetBottom = (squadY[i] + 24f) * scaleY;
			_squadLabels[i] = lbl;
		}

		string[] legendNames =
		{
			"Vị trí của bạn",
			"Đồng đội (Squad)",
			"Vòng bo hiện tại",
			"Vòng bo kế tiếp",
			"Hòm tiếp tế (Air Drop)",
			"Quảng Trường (Trung tâm)",
			"Khu Chợ (Thương nhân)",
			"Nhà Giam (Khu vực Boss)"
		};
		for (int i = 0; i < legendNames.Length; i++)
		{
			float ly = (232f + i * 24.4f) * scaleY;
			var lb = new Label
			{
				Text = legendNames[i],
				VerticalAlignment = VerticalAlignment.Center
			};
			lb.AddThemeFontSizeOverride("font_size", 10);
			lb.AddThemeColorOverride("font_color", new Color(0.85f, 0.88f, 0.93f));
			leftTex.AddChild(lb);
			lb.OffsetLeft = 38f;
			lb.OffsetTop = ly;
			lb.OffsetRight = 186f;
			lb.OffsetBottom = ly + 20f;
		}

		var rightTex = new TextureRect
		{
			Name = "RightMatchInfoFrame",
			Texture = UiIconHelper.Load(RightPanelTexPath),
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.Scale,
			MouseFilter = MouseFilterEnum.Stop
		};
		_worldMapLayer.AddChild(rightTex);
		rightTex.AnchorLeft = 1f;
		rightTex.AnchorRight = 1f;
		rightTex.OffsetLeft = -216f;
		rightTex.OffsetTop = 18f;
		rightTex.OffsetRight = -18f;
		rightTex.OffsetBottom = 202f;

		float rScaleY = 184f / 208f;
		_infoCircleLbl = AddFixedLabel(rightTex, 34f, 41f * rScaleY, 188f, 60f * rScaleY, "Circle #1", new Color(0.86f, 0.89f, 0.95f), 11);
		_infoShrinkLbl = AddFixedLabel(rightTex, 34f, 63f * rScaleY, 188f, 82f * rScaleY, "Shrinking in 01:30", new Color(0.95f, 0.86f, 0.58f), 11);
		_infoAliveLbl = AddFixedLabel(rightTex, 34f, 85f * rScaleY, 188f, 104f * rScaleY, "Players Remaining: 48", new Color(0.86f, 0.89f, 0.95f), 11);

		_obj1Lbl = AddFixedLabel(rightTex, 14f, 148f * rScaleY, 188f, 168f * rScaleY, "◇ Hạ gục 3 mục tiêu (0/3)", new Color(0.75f, 0.92f, 0.78f), 10);
		_obj2Lbl = AddFixedLabel(rightTex, 14f, 170f * rScaleY, 188f, 190f * rScaleY, "◇ Nhặt vật phẩm [F]", new Color(0.82f, 0.86f, 0.94f), 10);

		var ctrlCol = new VBoxContainer();
		ctrlCol.AddThemeConstantOverride("separation", 6);
		_worldMapLayer.AddChild(ctrlCol);
		ctrlCol.AnchorLeft = 1f;
		ctrlCol.AnchorRight = 1f;
		ctrlCol.OffsetLeft = -164f;
		ctrlCol.OffsetTop = 216f;
		ctrlCol.OffsetRight = -18f;
		ctrlCol.OffsetBottom = 352f;

		AddMapControlRow(ctrlCol, "Zoom In", "+", () => _mapView?.ZoomIn());
		AddMapControlRow(ctrlCol, "Zoom Out", "−", () => _mapView?.ZoomOut());
		AddMapControlRow(ctrlCol, "Set Ping", "F", () => _mapView?.PingAtPlayer());
		AddMapControlRow(ctrlCol, "Center Map", "R", () => _mapView?.ResetFullMap());

		var exitBar = new PanelContainer();
		exitBar.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.08f, 0.09f, 0.12f, 0.92f), new Color(0.42f, 0.36f, 0.24f, 0.8f), 1, 0, 14, 3));
		_worldMapLayer.AddChild(exitBar);
		exitBar.AnchorLeft = 0f;
		exitBar.AnchorRight = 1f;
		exitBar.AnchorTop = 1f;
		exitBar.AnchorBottom = 1f;
		exitBar.OffsetLeft = 0f;
		exitBar.OffsetTop = -24f;
		exitBar.OffsetRight = 0f;
		exitBar.OffsetBottom = 0f;

		var exitLbl = new Label
		{
			Text = "[Chuột phải / F] Đặt Ping   |   [Kéo chuột trái] Di chuyển bản đồ   |   [M / ESC] Exit Map",
			HorizontalAlignment = HorizontalAlignment.Right
		};
		exitLbl.AddThemeFontSizeOverride("font_size", 11);
		exitLbl.AddThemeColorOverride("font_color", new Color(0.84f, 0.78f, 0.58f));
		exitBar.AddChild(exitLbl);

		BuildQuestsLayer();
	}

	private void BuildQuestsLayer()
	{
		_questsLayer = new PanelContainer { Name = "QuestsLayer", Visible = false };
		_questsLayer.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(
			new Color(0.07f, 0.09f, 0.14f, 0.96f), new Color(0.68f, 0.55f, 0.28f, 0.9f), 2, 10, 24, 20));
		AddChild(_questsLayer);
		_questsLayer.AnchorLeft = 0.5f;
		_questsLayer.AnchorRight = 0.5f;
		_questsLayer.AnchorTop = 0.5f;
		_questsLayer.AnchorBottom = 0.5f;
		_questsLayer.OffsetLeft = -360f;
		_questsLayer.OffsetRight = 360f;
		_questsLayer.OffsetTop = -170f;
		_questsLayer.OffsetBottom = 190f;

		var vbox = new VBoxContainer();
		vbox.AddThemeConstantOverride("separation", 12);
		_questsLayer.AddChild(vbox);

		var hdr = new Label { Text = "NHIỆM VỤ CHIẾN TRƯỜNG (IN-MATCH QUESTS)" };
		hdr.AddThemeFontSizeOverride("font_size", 17);
		hdr.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		vbox.AddChild(hdr);
		vbox.AddChild(new HSeparator());

		string[] quests =
		{
			"1. Trinh Sát Map 720 — Khám phá Quảng Trường, Khu Chợ và Nhà Giam (+120 Gold, +60 EXP)",
			"2. Sinh Tồn Vòng Bo — Trụ vững qua đợt thu hẹp Vòng Bo 1 (+150 Gold, +4 Tinh Thạch)",
			"3. Thợ Săn Chiến Lợi Phẩm — Thu nhặt trang bị / thuốc hồi phục bằng phím [F] (+80 EXP)"
		};
		foreach (string q in quests)
		{
			var card = new PanelContainer();
			card.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateFlatBox(new Color(0.10f, 0.13f, 0.20f, 0.94f), new Color(0.45f, 0.39f, 0.24f, 0.8f), 1, 6, 14, 10));
			var lb = new Label { Text = q, AutowrapMode = TextServer.AutowrapMode.WordSmart };
			lb.AddThemeFontSizeOverride("font_size", 13);
			card.AddChild(lb);
			vbox.AddChild(card);
		}
	}

	private void SelectTab(bool showQuests)
	{
		if (_worldMapLayer != null) _worldMapLayer.Visible = !showQuests;
		if (_questsLayer != null) _questsLayer.Visible = showQuests;
		if (_worldTabUnderline != null) _worldTabUnderline.Visible = !showQuests;
		if (_questsTabUnderline != null) _questsTabUnderline.Visible = showQuests;
	}

	private static void AddMapControlRow(VBoxContainer parent, string labelText, string keyText, Action onClick)
	{
		var row = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.End };
		row.AddThemeConstantOverride("separation", 8);
		parent.AddChild(row);

		var lbl = new Label { Text = labelText };
		lbl.AddThemeFontSizeOverride("font_size", 11);
		lbl.AddThemeColorOverride("font_color", new Color(0.86f, 0.84f, 0.78f));
		row.AddChild(lbl);

		var btn = new Button
		{
			Text = keyText,
			CustomMinimumSize = new Vector2(26f, 24f),
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		btn.AddThemeFontSizeOverride("font_size", 11);
		btn.AddThemeColorOverride("font_color", UiStyleFactory.GoldTextColor);
		btn.AddThemeStyleboxOverride("normal", UiStyleFactory.CreateFlatBox(new Color(0.11f, 0.12f, 0.15f, 0.94f), new Color(0.52f, 0.46f, 0.34f, 0.9f), 1, 3));
		btn.AddThemeStyleboxOverride("hover", UiStyleFactory.CreateFlatBox(new Color(0.22f, 0.20f, 0.14f, 0.98f), UiStyleFactory.GoldTextColor, 1, 3));
		btn.Pressed += onClick;
		row.AddChild(btn);
	}

	private static Label AddProportionalLabel(Control parent, float aL, float aT, float aR, float aB, string text, Color col, int fontSize)
	{
		var lbl = new Label
		{
			Text = text,
			VerticalAlignment = VerticalAlignment.Center,
			ClipText = true
		};
		lbl.AddThemeFontSizeOverride("font_size", fontSize);
		lbl.AddThemeColorOverride("font_color", col);
		parent.AddChild(lbl);
		lbl.AnchorLeft = aL;
		lbl.AnchorTop = aT;
		lbl.AnchorRight = aR;
		lbl.AnchorBottom = aB;
		lbl.OffsetLeft = 0f;
		lbl.OffsetTop = 0f;
		lbl.OffsetRight = 0f;
		lbl.OffsetBottom = 0f;
		return lbl;
	}

	private static Label AddFixedLabel(Control parent, float x0, float y0, float x1, float y1, string text, Color col, int fontSize)
	{
		var lbl = new Label
		{
			Text = text,
			VerticalAlignment = VerticalAlignment.Center,
			ClipText = true
		};
		lbl.AddThemeFontSizeOverride("font_size", fontSize);
		lbl.AddThemeColorOverride("font_color", col);
		parent.AddChild(lbl);
		lbl.OffsetLeft = x0;
		lbl.OffsetTop = y0;
		lbl.OffsetRight = x1;
		lbl.OffsetBottom = y1;
		return lbl;
	}

	private static Button AddHotspotButton(Control parent, string nameText, float aL, float aT, float aR, float aB, Action onClick)
	{
		var btn = new Button
		{
			Text = nameText,
			Flat = true,
			FocusMode = FocusModeEnum.None,
			MouseDefaultCursorShape = CursorShape.PointingHand
		};
		parent.AddChild(btn);
		btn.AnchorLeft = aL;
		btn.AnchorTop = aT;
		btn.AnchorRight = aR;
		btn.AnchorBottom = aB;
		btn.OffsetLeft = 0f;
		btn.OffsetTop = 0f;
		btn.OffsetRight = 0f;
		btn.OffsetBottom = 0f;
		btn.Pressed += onClick;
		return btn;
	}
}
