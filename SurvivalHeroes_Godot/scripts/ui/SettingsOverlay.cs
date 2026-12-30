using System;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Bang Cai dat dung chung giua Login, Lobby, Mach Aether va MainArena:
/// - Chuyen doi che do di chuyen giua Chuot (MOBA) va Ban phim (WASD).
/// - Ho tro hien nut "Dang xuat" (ve Login) va nut "Thoat tran" (ve Lobby) theo ngu canh tung scene.
/// </summary>
public partial class SettingsOverlay : CanvasLayer
{
	public event Action<bool> VisibilityToggled;
	public event Action LogoutRequested;
	public event Action LeaveMatchRequested;

	public bool IsOpen => _backdrop != null && _backdrop.Visible;

	private bool _showLogoutButton;
	private bool _showLeaveMatchButton;

	public bool ShowLogoutButton
	{
		get => _showLogoutButton;
		set
		{
			_showLogoutButton = value;
			RefreshContextActions();
		}
	}

	public bool ShowLeaveMatchButton
	{
		get => _showLeaveMatchButton;
		set
		{
			_showLeaveMatchButton = value;
			RefreshContextActions();
		}
	}

	private ColorRect _backdrop;
	private CheckBox _mouseCheck;
	private CheckBox _keyboardCheck;
	private readonly Button[] _graphicsButtons = new Button[3];
	private Label _graphicsDescLabel;
	private GraphicsQualityPreset _pendingGraphics = GraphicsQualityPreset.Medium;
	private HSeparator _actionsSeparator;
	private HBoxContainer _contextActionsRow;
	private Button _btnLeaveMatch;
	private Button _btnLogout;

	public override void _Ready()
	{
		Layer = 20;

		_backdrop = new ColorRect
		{
			Name = "SettingsBackdrop",
			Color = new Color(0f, 0f, 0f, 0.65f),
			AnchorRight = 1f,
			AnchorBottom = 1f,
			Visible = false
		};
		AddChild(_backdrop);

		var center = new CenterContainer
		{
			AnchorRight = 1f,
			AnchorBottom = 1f
		};
		_backdrop.AddChild(center);

		var panel = new PanelContainer
		{
			CustomMinimumSize = new Vector2(540f, 0f)
		};
		var style = new StyleBoxFlat
		{
			BgColor = new Color(0.0862745f, 0.129412f, 0.231373f, 0.98f),
			BorderColor = new Color(0.85098f, 0.654902f, 0.290196f, 1f),
			BorderWidthLeft = 2,
			BorderWidthRight = 2,
			BorderWidthTop = 2,
			BorderWidthBottom = 2,
			CornerRadiusTopLeft = 14,
			CornerRadiusTopRight = 14,
			CornerRadiusBottomLeft = 14,
			CornerRadiusBottomRight = 14,
			ContentMarginLeft = 24,
			ContentMarginRight = 24,
			ContentMarginTop = 20,
			ContentMarginBottom = 20,
			ShadowColor = new Color(0f, 0f, 0f, 0.5f),
			ShadowSize = 12
		};
		panel.AddThemeStyleboxOverride("panel", style);
		center.AddChild(panel);

		var root = new VBoxContainer();
		root.AddThemeConstantOverride("separation", 12);
		panel.AddChild(root);

		var title = new Label
		{
			Text = "CÀI ĐẶT HỆ THỐNG",
			HorizontalAlignment = HorizontalAlignment.Center
		};
		title.AddThemeFontSizeOverride("font_size", 20);
		title.AddThemeColorOverride("font_color", new Color(0.992157f, 0.878431f, 0.478431f, 1f));
		root.AddChild(title);

		var sectionLabel = new Label
		{
			Text = "Chế độ di chuyển nhân vật:"
		};
		sectionLabel.AddThemeFontSizeOverride("font_size", 13);
		sectionLabel.AddThemeColorOverride("font_color", new Color(0.78f, 0.84f, 0.94f, 1f));
		root.AddChild(sectionLabel);

		var group = new ButtonGroup();
		_keyboardCheck = CreateModeOption(group, "Bàn phím (WASD / Mũi tên)", MovementControlMode.Keyboard.GetSummary(), root);
		_mouseCheck = CreateModeOption(group, "Chuột (MOBA / LOL)", MovementControlMode.Mouse.GetSummary(), root);

		var gfxSectionLabel = new Label
		{
			Text = "Chất lượng đồ họa (Tối ưu FPS):"
		};
		gfxSectionLabel.AddThemeFontSizeOverride("font_size", 13);
		gfxSectionLabel.AddThemeColorOverride("font_color", new Color(0.78f, 0.84f, 0.94f, 1f));
		root.AddChild(gfxSectionLabel);

		var gfxCard = new PanelContainer();
		gfxCard.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = new Color(0.117647f, 0.172549f, 0.298039f, 0.95f),
			BorderColor = new Color(0.32f, 0.42f, 0.58f, 0.85f),
			BorderWidthLeft = 1,
			BorderWidthRight = 1,
			BorderWidthTop = 1,
			BorderWidthBottom = 1,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 8,
			CornerRadiusBottomRight = 8,
			ContentMarginLeft = 12,
			ContentMarginRight = 12,
			ContentMarginTop = 10,
			ContentMarginBottom = 10
		});
		var gfxBox = new VBoxContainer();
		gfxBox.AddThemeConstantOverride("separation", 8);
		gfxCard.AddChild(gfxBox);

		var gfxRow = new HBoxContainer();
		gfxRow.AddThemeConstantOverride("separation", 8);
		gfxBox.AddChild(gfxRow);

		GraphicsQualityPreset[] presets =
		{
			GraphicsQualityPreset.Low,
			GraphicsQualityPreset.Medium,
			GraphicsQualityPreset.High
		};
		for (int i = 0; i < presets.Length; i++)
		{
			GraphicsQualityPreset preset = presets[i];
			var btn = new Button
			{
				Name = $"BtnGfx_{preset}",
				Text = preset.GetDisplayName(),
				CustomMinimumSize = new Vector2(0f, 34f),
				SizeFlagsHorizontal = Control.SizeFlags.ExpandFill,
				FocusMode = Control.FocusModeEnum.None,
				MouseDefaultCursorShape = Control.CursorShape.PointingHand
			};
			btn.AddThemeFontSizeOverride("font_size", 13);
			btn.Pressed += () => SelectPendingGraphics(preset);
			gfxRow.AddChild(btn);
			_graphicsButtons[i] = btn;
		}

		_graphicsDescLabel = new Label
		{
			Text = GameSettings.Instance.GraphicsQuality.GetSummary(),
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		_graphicsDescLabel.AddThemeFontSizeOverride("font_size", 12);
		_graphicsDescLabel.AddThemeColorOverride("font_color", new Color(0.75f, 0.84f, 0.94f));
		gfxBox.AddChild(_graphicsDescLabel);

		root.AddChild(gfxCard);

		var buttons = new HBoxContainer { Alignment = BoxContainer.AlignmentMode.End };
		buttons.AddThemeConstantOverride("separation", 10);

		var closeBtn = CreateStyledButton("BtnClose", "Đóng", new Color(0.14f, 0.2f, 0.34f), new Color(0.55f, 0.65f, 0.82f), 96f, 36f);
		closeBtn.Pressed += Close;

		var applyBtn = CreateStyledButton("BtnApply", "Áp dụng", new Color(0.898039f, 0.603922f, 0.156863f), new Color(0.976471f, 0.87451f, 0.545098f), 116f, 36f);
		applyBtn.Pressed += ApplyAndClose;

		buttons.AddChild(closeBtn);
		buttons.AddChild(applyBtn);
		root.AddChild(buttons);

		_actionsSeparator = new HSeparator();
		root.AddChild(_actionsSeparator);

		_contextActionsRow = new HBoxContainer
		{
			Name = "ContextActionsRow",
			Alignment = BoxContainer.AlignmentMode.Center
		};
		_contextActionsRow.AddThemeConstantOverride("separation", 12);
		root.AddChild(_contextActionsRow);

		_btnLeaveMatch = CreateStyledButton(
			"BtnLeaveMatch",
			"Thoát trận (Về sảnh)",
			new Color(0.58f, 0.22f, 0.14f, 1f),
			new Color(0.952941f, 0.788235f, 0.411765f, 1f),
			190f,
			40f);
		_btnLeaveMatch.SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
		_btnLeaveMatch.Pressed += OnLeaveMatchPressed;
		_contextActionsRow.AddChild(_btnLeaveMatch);

		_btnLogout = CreateStyledButton(
			"BtnLogout",
			"Đăng xuất",
			new Color(0.47f, 0.12f, 0.17f, 1f),
			new Color(0.94f, 0.48f, 0.48f, 1f),
			160f,
			40f);
		_btnLogout.SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
		_btnLogout.Pressed += OnLogoutPressed;
		_contextActionsRow.AddChild(_btnLogout);

		RefreshContextActions();
	}

	private static Button CreateStyledButton(string name, string text, Color bg, Color border, float minWidth, float minHeight)
	{
		var btn = new Button
		{
			Name = name,
			Text = text,
			CustomMinimumSize = new Vector2(minWidth, minHeight),
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
		};
		btn.AddThemeFontSizeOverride("font_size", 14);
		btn.AddThemeColorOverride("font_color", Colors.White);

		StyleBoxFlat normal = BuildFlatStyle(bg, border);
		StyleBoxFlat hover = BuildFlatStyle(bg.Lightened(0.14f), border.Lightened(0.15f));
		StyleBoxFlat pressed = BuildFlatStyle(bg.Darkened(0.15f), border);

		btn.AddThemeStyleboxOverride("normal", normal);
		btn.AddThemeStyleboxOverride("hover", hover);
		btn.AddThemeStyleboxOverride("pressed", pressed);
		return btn;
	}

	private static StyleBoxFlat BuildFlatStyle(Color bg, Color border)
	{
		return new StyleBoxFlat
		{
			BgColor = bg,
			BorderColor = border,
			BorderWidthLeft = 2,
			BorderWidthRight = 2,
			BorderWidthTop = 2,
			BorderWidthBottom = 2,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 8,
			CornerRadiusBottomRight = 8,
			ContentMarginLeft = 14,
			ContentMarginRight = 14,
			ContentMarginTop = 6,
			ContentMarginBottom = 6
		};
	}

	private static CheckBox CreateModeOption(ButtonGroup group, string heading, string summary, VBoxContainer parent)
	{
		var card = new PanelContainer();
		card.AddThemeStyleboxOverride("panel", new StyleBoxFlat
		{
			BgColor = new Color(0.117647f, 0.172549f, 0.298039f, 0.95f),
			BorderColor = new Color(0.32f, 0.42f, 0.58f, 0.85f),
			BorderWidthLeft = 1,
			BorderWidthRight = 1,
			BorderWidthTop = 1,
			BorderWidthBottom = 1,
			CornerRadiusTopLeft = 8,
			CornerRadiusTopRight = 8,
			CornerRadiusBottomLeft = 8,
			CornerRadiusBottomRight = 8,
			ContentMarginLeft = 12,
			ContentMarginRight = 12,
			ContentMarginTop = 8,
			ContentMarginBottom = 8
		});

		var box = new VBoxContainer();
		var cb = new CheckBox
		{
			Text = heading,
			ButtonGroup = group,
			FocusMode = Control.FocusModeEnum.None,
			MouseDefaultCursorShape = Control.CursorShape.PointingHand
		};
		cb.AddThemeFontSizeOverride("font_size", 15);
		box.AddChild(cb);

		var desc = new Label
		{
			Text = summary,
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		desc.AddThemeFontSizeOverride("font_size", 12);
		desc.AddThemeColorOverride("font_color", new Color(0.75f, 0.8f, 0.9f));
		box.AddChild(desc);

		card.AddChild(box);
		parent.AddChild(card);
		return cb;
	}

	private void RefreshContextActions()
	{
		if (_btnLeaveMatch != null) _btnLeaveMatch.Visible = _showLeaveMatchButton;
		if (_btnLogout != null) _btnLogout.Visible = _showLogoutButton;

		bool hasAny = _showLeaveMatchButton || _showLogoutButton;
		if (_actionsSeparator != null) _actionsSeparator.Visible = hasAny;
		if (_contextActionsRow != null) _contextActionsRow.Visible = hasAny;
	}

	public void Open()
	{
		MovementControlMode current = GameSettings.Instance.MovementMode;
		_keyboardCheck.ButtonPressed = current == MovementControlMode.Keyboard;
		_mouseCheck.ButtonPressed = current == MovementControlMode.Mouse;
		SelectPendingGraphics(GameSettings.Instance.GraphicsQuality);
		RefreshContextActions();
		_backdrop.Visible = true;
		VisibilityToggled?.Invoke(true);
	}

	private void SelectPendingGraphics(GraphicsQualityPreset preset)
	{
		_pendingGraphics = preset;
		for (int i = 0; i < _graphicsButtons.Length; i++)
		{
			Button btn = _graphicsButtons[i];
			if (btn == null) continue;
			bool active = i == (int)preset;
			Color bg = active
				? new Color(0.84f, 0.56f, 0.14f, 1f)
				: new Color(0.14f, 0.20f, 0.34f, 1f);
			Color border = active
				? new Color(1.0f, 0.89f, 0.54f, 1f)
				: new Color(0.38f, 0.48f, 0.66f, 0.9f);
			btn.AddThemeStyleboxOverride("normal", BuildFlatStyle(bg, border));
			btn.AddThemeStyleboxOverride("hover", BuildFlatStyle(bg.Lightened(0.12f), border));
			btn.AddThemeStyleboxOverride("pressed", BuildFlatStyle(bg.Darkened(0.12f), border));
			btn.AddThemeColorOverride("font_color", active ? new Color(0.08f, 0.06f, 0.02f) : Colors.White);
		}
		if (_graphicsDescLabel != null)
		{
			_graphicsDescLabel.Text = preset.GetSummary();
		}
	}

	public void Close()
	{
		_backdrop.Visible = false;
		VisibilityToggled?.Invoke(false);
	}

	public void Toggle()
	{
		if (IsOpen) Close();
		else Open();
	}

	private void ApplyAndClose()
	{
		GameSettings.Instance.MovementMode = _keyboardCheck.ButtonPressed
			? MovementControlMode.Keyboard
			: MovementControlMode.Mouse;
		GameSettings.Instance.GraphicsQuality = _pendingGraphics;
		GameSettings.Instance.ApplyGraphicsToTree(GetTree());
		Close();
	}

	private void OnLeaveMatchPressed()
	{
		Close();
		LeaveMatchRequested?.Invoke();
	}

	private void OnLogoutPressed()
	{
		Close();
		LogoutRequested?.Invoke();
	}
}
