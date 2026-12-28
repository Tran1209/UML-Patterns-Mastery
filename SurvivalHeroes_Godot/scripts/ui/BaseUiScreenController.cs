using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Lop cha truu tuong (Inheritance + Template Method Pattern) cho tat ca man hinh UI 2D:
/// - Quan ly vong doi Tween phan hoi nut bam (hover / press / release).
/// - Quan ly Toast thong bao dong bo Navy + Gold.
/// - Quan ly SettingsOverlay va luong Dang xuat Talo -> Login.tscn.
/// - Cung cap dieu huong scene an toan (chong bam dup) va thanh tien te TopRightBar.
/// </summary>
public abstract partial class BaseUiScreenController : Control
{
	[ExportCategory("Common Navigation")]
	[Export(PropertyHint.File, "*.tscn")]
	public string LoginScenePath { get; set; } = "res://scenes/ui/Login.tscn";

	[ExportCategory("UI Feedback (Tween)")]
	[Export(PropertyHint.Range, "1.0,1.15,0.01")]
	public float ButtonHoverScale { get; set; } = 1.04f;

	[Export(PropertyHint.Range, "0.85,1.0,0.01")]
	public float ButtonPressScale { get; set; } = 0.95f;

	[Export(PropertyHint.Range, "0.04,0.3,0.01")]
	public float TweenDuration { get; set; } = 0.11f;

	protected bool IsTransitioning { get; set; }
	protected SettingsOverlay SettingsOverlay { get; private set; }
	protected CurrencyTopBarBinder CurrencyTopBar { get; private set; }

	private readonly Dictionary<Button, Tween> _buttonTweens = new();
	private readonly HashSet<Button> _hoveredButtons = new();
	private PanelContainer _toastPanel;
	private Label _toastLabel;
	private Tween _toastTween;

	public override void _ExitTree()
	{
		OnScreenExit();
		CurrencyTopBar?.Dispose();
		CurrencyTopBar = null;

		foreach (Tween tween in _buttonTweens.Values)
		{
			if (IsInstanceValid(tween)) tween.Kill();
		}

		_buttonTweens.Clear();
		_hoveredButtons.Clear();

		if (IsInstanceValid(_toastTween)) _toastTween.Kill();
	}

	/// <summary>
	/// Hook de lop con huy dang ky su kien rieng khi roi khoi SceneTree.
	/// </summary>
	protected virtual void OnScreenExit() { }

	protected void InitializeCurrencyTopBar(Action onMailPressed = null, Action onSettingsPressed = null)
	{
		CurrencyTopBar?.Dispose();
		CurrencyTopBar = new CurrencyTopBarBinder(this, onMailPressed, onSettingsPressed, msg => ShowToast(msg));
	}

	protected void InitializeSettingsOverlay(bool showLogoutButton)
	{
		SettingsOverlay = new SettingsOverlay
		{
			Name = "SettingsOverlay",
			ShowLogoutButton = showLogoutButton
		};

		if (showLogoutButton)
		{
			SettingsOverlay.LogoutRequested += OnLogoutRequested;
		}

		AddChild(SettingsOverlay);
	}

	public void ToggleSettingsOverlay()
	{
		SettingsOverlay?.Toggle();
	}

	protected virtual async void OnLogoutRequested()
	{
		if (IsTransitioning) return;
		IsTransitioning = true;

		if (TaloService.Instance != null)
		{
			await TaloService.Instance.LogoutAsync();
		}

		if (!IsInstanceValid(this)) return;

		GD.Print($"[{GetType().Name}] Dang xuat -> {LoginScenePath}");
		Error err = GetTree().ChangeSceneToFile(LoginScenePath);
		if (err != Error.Ok)
		{
			IsTransitioning = false;
			GD.PushError($"[{GetType().Name}] Chuyen ve Login that bai: {err}");
		}
	}

	protected bool NavigateToScene(string scenePath, string missingLabel = null, Button lockButton = null)
	{
		if (IsTransitioning) return false;

		if (string.IsNullOrWhiteSpace(scenePath) || !ResourceLoader.Exists(scenePath))
		{
			string msg = string.IsNullOrWhiteSpace(missingLabel)
				? $"Không tìm thấy scene: {scenePath}"
				: $"Không tìm thấy {missingLabel}: {scenePath}";
			GD.PushError($"[{GetType().Name}] {msg}");
			ShowToast(msg);
			return false;
		}

		IsTransitioning = true;
		if (lockButton != null) lockButton.Disabled = true;

		Error err = GetTree().ChangeSceneToFile(scenePath);
		if (err != Error.Ok)
		{
			IsTransitioning = false;
			if (lockButton != null) lockButton.Disabled = false;
			GD.PushError($"[{GetType().Name}] Chuyen scene {scenePath} that bai: {err}");
			ShowToast($"Lỗi chuyển scene ({err})");
			return false;
		}

		return true;
	}

	// =========================================================================
	// BUTTON FEEDBACK (TWEEN SCALE + TINT)
	// =========================================================================

	public void BindActionButton(Button button, Action handler, float hoverScale = -1f)
	{
		if (button == null) return;

		button.FocusMode = FocusModeEnum.None;
		button.MouseDefaultCursorShape = CursorShape.PointingHand;
		if (handler != null) button.Pressed += handler;
		AttachButtonFeedback(button, hoverScale > 0f ? hoverScale : ButtonHoverScale);
	}

	public void AttachButtonFeedback(Button button, float hoverScale)
	{
		if (button == null) return;

		button.Resized += () => CenterButtonPivot(button);

		button.MouseEntered += () =>
		{
			_hoveredButtons.Add(button);
			CenterButtonPivot(button);
			AnimateButton(button, Vector2.One * hoverScale, UiStyleFactory.HoverTintColor, TweenDuration, Tween.TransitionType.Quad);
		};

		button.MouseExited += () =>
		{
			_hoveredButtons.Remove(button);
			AnimateButton(button, Vector2.One, Colors.White, TweenDuration, Tween.TransitionType.Quad);
		};

		button.ButtonDown += () =>
		{
			CenterButtonPivot(button);
			AnimateButton(button, Vector2.One * ButtonPressScale, UiStyleFactory.PressTintColor, 0.06f, Tween.TransitionType.Quad);
		};

		button.ButtonUp += () =>
		{
			bool isHovered = _hoveredButtons.Contains(button);
			Vector2 targetScale = isHovered ? Vector2.One * hoverScale : Vector2.One;
			Color targetColor = isHovered ? UiStyleFactory.HoverTintColor : Colors.White;
			AnimateButton(button, targetScale, targetColor, TweenDuration, Tween.TransitionType.Back);
		};
	}

	protected void CenterTopBarButtonPivots()
	{
		if (CurrencyTopBar == null) return;
		foreach (Button btn in CurrencyTopBar.GetManagedButtons())
		{
			CenterButtonPivot(btn);
		}
	}

	protected static void CenterButtonPivot(Button button)
	{
		if (button != null && button.Size != Vector2.Zero)
		{
			button.PivotOffset = button.Size * 0.5f;
		}
	}

	private void AnimateButton(
		Button button,
		Vector2 targetScale,
		Color targetModulate,
		float duration,
		Tween.TransitionType transition)
	{
		if (button == null || !IsInstanceValid(button)) return;

		if (_buttonTweens.TryGetValue(button, out Tween activeTween) && IsInstanceValid(activeTween))
		{
			activeTween.Kill();
		}

		Tween tween = CreateTween().SetParallel(true);
		tween.SetTrans(transition).SetEase(Tween.EaseType.Out);
		tween.TweenProperty(button, "scale", targetScale, duration);
		tween.TweenProperty(button, "self_modulate", targetModulate, duration);
		_buttonTweens[button] = tween;
	}

	// =========================================================================
	// TOAST NOTIFICATION BANNER
	// =========================================================================

	protected void BuildToastNotification(string bannerName = "ScreenToastBanner", float halfWidth = 260f, float topOffset = 74f)
	{
		_toastPanel = new PanelContainer
		{
			Name = bannerName,
			MouseFilter = MouseFilterEnum.Ignore,
			Visible = false,
			Modulate = new Color(1f, 1f, 1f, 0f),
			AnchorLeft = 0.5f,
			AnchorRight = 0.5f,
			AnchorTop = 0f,
			AnchorBottom = 0f,
			OffsetLeft = -halfWidth,
			OffsetRight = halfWidth,
			OffsetTop = topOffset,
			OffsetBottom = topOffset + 42f
		};
		_toastPanel.AddThemeStyleboxOverride("panel", UiStyleFactory.CreateToastStyle());

		_toastLabel = new Label
		{
			HorizontalAlignment = HorizontalAlignment.Center,
			VerticalAlignment = VerticalAlignment.Center,
			AutowrapMode = TextServer.AutowrapMode.WordSmart
		};
		_toastLabel.AddThemeFontSizeOverride("font_size", 13);
		_toastLabel.AddThemeColorOverride("font_color", UiStyleFactory.ToastTextColor);

		_toastPanel.AddChild(_toastLabel);
		AddChild(_toastPanel);
	}

	protected void ShowToast(string message, float holdSeconds = 2.2f)
	{
		if (_toastPanel == null || _toastLabel == null) return;

		_toastLabel.Text = message;
		_toastPanel.Visible = true;
		_toastPanel.Modulate = new Color(1f, 1f, 1f, 0f);

		if (IsInstanceValid(_toastTween)) _toastTween.Kill();

		_toastTween = CreateTween();
		_toastTween.TweenProperty(_toastPanel, "modulate:a", 1.0f, 0.14f);
		_toastTween.TweenInterval(holdSeconds);
		_toastTween.TweenProperty(_toastPanel, "modulate:a", 0.0f, 0.25f);
		_toastTween.TweenCallback(Callable.From(() => _toastPanel.Visible = false));
	}
}
