using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Core.Hybrid;

namespace Godot3DArena.UI;

/// <summary>
/// Man hinh Loading vao tran (res://scenes/ui/LoadingScreen.tscn):
/// Hien thi nen nghe thuat ket hop ban do Map 720 (loading_map720_bg.png),
/// thong tin che do & tuong da chon, meo choi va thanh tien trinh tai theo % an toan voi OpenGL Compatibility.
/// </summary>
public partial class LoadingScreenController : Control
{
	public const string LoadingScenePath = "res://scenes/ui/LoadingScreen.tscn";
	public const string DefaultArenaScenePath = "res://scenes/playtest/PlaytestMap720.tscn";
	private const string LoadingBgPath = "res://assets/ui/backgrounds/loading_map720_bg.png";
	private const string FallbackMapBgPath = "res://assets/maps/map720/debug_preview.png";

	public static string PendingTargetScenePath { get; set; } = DefaultArenaScenePath;

	private static readonly string[] LoadingTips =
	{
		"💡 Mẹo: Đứng trong vùng cỏ xanh đậm để ẩn thân (Stealth) — bạn chỉ bị lộ khi có địch cùng bụi (≤24m) hoặc tấn công từ trong bụi.",
		"💡 Mẹo: Nhấn nhanh [F1–F4] để mua & nâng cấp trang bị Zero-Stop ngay khi đang di chuyển mà không cần mở cửa hàng.",
		"💡 Mẹo: Nhấn [Space] để lướt (Dash) né kỹ năng hoặc áp sát mục tiêu; giữ [Shift] để chạy nước rút 15 m/s.",
		"💡 Mẹo: Phá rương vàng, rương sắt và thùng gỗ dọc đường để thu thập vàng, trang bị bậc cao và vật phẩm hồi phục.",
		"💡 Mẹo: Nhấn [M] mở bản đồ chiến thuật 720×720m để theo dõi vòng bo kế tiếp, Hòm Thính Đỏ và đặt Ping.",
		"💡 Mẹo: Nhấn [Tab] mở túi đồ, [I] xem bảng thống kê trận đấu và [1–6] dùng nhanh vật phẩm trên thanh phím tắt."
	};

	private readonly struct LoadStep
	{
		public readonly string StatusText;
		public readonly float TargetPercent;
		public readonly Action Work;

		public LoadStep(string statusText, float targetPercent, Action work)
		{
			StatusText = statusText;
			TargetPercent = targetPercent;
			Work = work;
		}
	}

	private const string FrameCardGoldPath = "res://assets/ui/frames/frame_card_gold.png";

	private TextureRect _bgRect;
	private ProgressBar _progressBar;
	private Label _percentLabel;
	private Label _statusLabel;
	private Label _tipLabel;
	private Label _spinnerLabel;

	private readonly List<LoadStep> _steps = new();
	private readonly List<Resource> _preloadedRefs = new();
	private string _targetPath = DefaultArenaScenePath;
	private PackedScene _loadedPackedScene;

	private int _currentStepIndex;
	private bool _stepWorkExecuted;
	private bool _allStepsDone;
	private bool _transitionTriggered;
	private float _displayedPercent;
	private float _elapsed;
	private float _stepDelayTimer;
	private float _readyHoldTimer;
	private float _tipTimer;
	private int _tipIndex;

	public static Error TransitionToScene(SceneTree tree, string targetScenePath)
	{
		PendingTargetScenePath = string.IsNullOrWhiteSpace(targetScenePath)
			? DefaultArenaScenePath
			: targetScenePath;

		if (tree == null) return Error.Failed;
		if (ResourceLoader.Exists(LoadingScenePath))
		{
			return tree.ChangeSceneToFile(LoadingScenePath);
		}
		return tree.ChangeSceneToFile(PendingTargetScenePath);
	}

	public override void _Ready()
	{
		SetAnchorsPreset(LayoutPreset.FullRect);
		_targetPath = string.IsNullOrWhiteSpace(PendingTargetScenePath)
			? DefaultArenaScenePath
			: PendingTargetScenePath;

		_tipIndex = (int)(Time.GetTicksMsec() % (ulong)LoadingTips.Length);

		BuildUi();
		BuildLoadPipeline();
	}

	private void BuildUi()
	{
		var darkBase = new ColorRect
		{
			Color = new Color(0.04f, 0.05f, 0.08f, 1f),
			MouseFilter = MouseFilterEnum.Ignore
		};
		darkBase.SetAnchorsPreset(LayoutPreset.FullRect);
		AddChild(darkBase);

		Texture2D bgTex = LoadTextureSafe(LoadingBgPath) ?? LoadTextureSafe(FallbackMapBgPath);
		_bgRect = new TextureRect
		{
			Name = "LoadingBackground",
			Texture = bgTex,
			ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
			StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_bgRect.SetAnchorsPreset(LayoutPreset.FullRect);
		AddChild(_bgRect);

		var darkVignette = new ColorRect
		{
			Color = new Color(0.024f, 0.039f, 0.090f, 0.42f),
			MouseFilter = MouseFilterEnum.Ignore
		};
		darkVignette.SetAnchorsPreset(LayoutPreset.FullRect);
		AddChild(darkVignette);

		// Top-Center: Khung 9-slice vang co chua ten ban do & thong tin tran dau (giu nguyen anh nen cu loading_map720_bg.png)
		MatchMode mode = GameSettings.Instance.SelectedMatchMode;
		HeroClassDefinition hero = HeroSelectState.Instance.CurrentHero;
		string playerName = PlayerProfileState.Instance.DisplayName;
		string heroDisplay = hero != null ? hero.VietnameseName.ToUpperInvariant() : "PHÁP SƯ";

		StyleBox headerCardStyle = LoadOrnateFrame(FrameCardGoldPath, 40f, 40f, 34f, 18f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(
				new Color(0.05f, 0.08f, 0.16f, 0.94f),
				new Color(0.95f, 0.78f, 0.34f, 0.95f),
				2, 12, 34, 18, shadowSize: 12);

		var topHeaderPanel = new PanelContainer
		{
			Name = "TopHeaderPanel",
			MouseFilter = MouseFilterEnum.Ignore,
			AnchorLeft = 0.5f,
			AnchorRight = 0.5f,
			AnchorTop = 0f,
			AnchorBottom = 0f,
			OffsetLeft = -310f,
			OffsetTop = 34f,
			OffsetRight = 310f,
			OffsetBottom = 128f
		};
		topHeaderPanel.AddThemeStyleboxOverride("panel", headerCardStyle);
		AddChild(topHeaderPanel);

		var headerVBox = new VBoxContainer
		{
			Alignment = BoxContainer.AlignmentMode.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		headerVBox.AddThemeConstantOverride("separation", 4);
		topHeaderPanel.AddChild(headerVBox);

		var mainTitle = new Label
		{
			Text = "TÀN TÍCH AVALON • 720M",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		mainTitle.AddThemeFontSizeOverride("font_size", 28);
		mainTitle.AddThemeColorOverride("font_color", new Color(0.992f, 0.878f, 0.486f, 1f));
		mainTitle.AddThemeColorOverride("font_outline_color", new Color(0.141f, 0.082f, 0.024f, 1f));
		mainTitle.AddThemeConstantOverride("outline_size", 5);
		headerVBox.AddChild(mainTitle);

		var matchMeta = new Label
		{
			Text = $"CHẾ ĐỘ {mode.GetDisplayName().ToUpperInvariant()}  •  12 CHIẾN BINH  •  {heroDisplay} ({playerName})",
			HorizontalAlignment = HorizontalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		matchMeta.AddThemeFontSizeOverride("font_size", 13);
		matchMeta.AddThemeColorOverride("font_color", new Color(0.867f, 0.918f, 0.984f, 0.95f));
		headerVBox.AddChild(matchMeta);

		// Bottom Dock: Khung 9-slice vang co (trang thai + % + thanh tien trinh + meo)
		StyleBox bottomTrayStyle = LoadOrnateFrame(FrameCardGoldPath, 40f, 40f, 34f, 22f)
			?? (StyleBox)UiStyleFactory.CreateFlatBox(
				new Color(0.05f, 0.08f, 0.16f, 0.95f),
				new Color(0.95f, 0.78f, 0.34f, 0.95f),
				2, 12, 34, 22, shadowSize: 16);

		var bottomTray = new PanelContainer
		{
			Name = "BottomTray",
			MouseFilter = MouseFilterEnum.Ignore,
			AnchorLeft = 0f,
			AnchorRight = 1f,
			AnchorTop = 1f,
			AnchorBottom = 1f,
			OffsetLeft = 110f,
			OffsetTop = -196f,
			OffsetRight = -110f,
			OffsetBottom = -30f
		};
		bottomTray.AddThemeStyleboxOverride("panel", bottomTrayStyle);
		AddChild(bottomTray);

		var dock = new VBoxContainer
		{
			Alignment = BoxContainer.AlignmentMode.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		dock.AddThemeConstantOverride("separation", 12);
		bottomTray.AddChild(dock);

		var row = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
		row.AddThemeConstantOverride("separation", 10);
		dock.AddChild(row);

		_spinnerLabel = new Label
		{
			Text = "◆",
			VerticalAlignment = VerticalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_spinnerLabel.AddThemeFontSizeOverride("font_size", 18);
		_spinnerLabel.AddThemeColorOverride("font_color", new Color(0.992f, 0.878f, 0.486f, 1f));
		row.AddChild(_spinnerLabel);

		_statusLabel = new Label
		{
			Text = "Đang khởi tạo dữ liệu trận đấu...",
			SizeFlagsHorizontal = SizeFlags.ExpandFill,
			VerticalAlignment = VerticalAlignment.Center,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_statusLabel.AddThemeFontSizeOverride("font_size", 15);
		_statusLabel.AddThemeColorOverride("font_color", new Color(0.961f, 0.976f, 1f, 0.96f));
		row.AddChild(_statusLabel);

		_percentLabel = new Label
		{
			Text = "0%",
			HorizontalAlignment = HorizontalAlignment.Right,
			VerticalAlignment = VerticalAlignment.Center,
			CustomMinimumSize = new Vector2(72f, 0f),
			MouseFilter = MouseFilterEnum.Ignore
		};
		_percentLabel.AddThemeFontSizeOverride("font_size", 18);
		_percentLabel.AddThemeColorOverride("font_color", new Color(0.992f, 0.878f, 0.486f, 1f));
		row.AddChild(_percentLabel);

		_progressBar = new ProgressBar
		{
			MinValue = 0,
			MaxValue = 100,
			Value = 0,
			ShowPercentage = false,
			CustomMinimumSize = new Vector2(0f, 18f),
			MouseFilter = MouseFilterEnum.Ignore
		};
		_progressBar.AddThemeStyleboxOverride("background", UiStyleFactory.CreateFlatBox(
			new Color(0.031f, 0.051f, 0.106f, 0.96f),
			new Color(0.678f, 0.525f, 0.243f, 0.88f),
			2, 8, 0, 0));
		_progressBar.AddThemeStyleboxOverride("fill", UiStyleFactory.CreateFlatBox(
			new Color(0.949f, 0.702f, 0.220f, 1f),
			new Color(1.0f, 0.925f, 0.651f, 0.92f),
			1, 6, 0, 0, shadowSize: 6, shadowColor: new Color(0.96f, 0.74f, 0.26f, 0.42f), shadowOffset: Vector2.Zero));
		dock.AddChild(_progressBar);

		_tipLabel = new Label
		{
			Text = LoadingTips[_tipIndex],
			HorizontalAlignment = HorizontalAlignment.Center,
			AutowrapMode = TextServer.AutowrapMode.WordSmart,
			MouseFilter = MouseFilterEnum.Ignore
		};
		_tipLabel.AddThemeFontSizeOverride("font_size", 14);
		_tipLabel.AddThemeColorOverride("font_color", new Color(0.894f, 0.835f, 0.675f, 0.95f));
		dock.AddChild(_tipLabel);
	}

	private static StyleBoxTexture LoadOrnateFrame(string path, float texH, float texV, float marginH, float marginV)
	{
		Texture2D tex = LoadTextureSafe(path);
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

	private void BuildLoadPipeline()
	{
		_steps.Clear();
		_preloadedRefs.Clear();

		_steps.Add(new LoadStep(
			"Đang nạp dữ liệu trang bị Hybrid & mặt nạ bản đồ Solmourne...",
			18f,
			() =>
			{
				HybridItemDatabase.Instance.EnsureLoaded();
				PreloadIfExists("res://assets/maps/map720/ground_layout_mask.png");
				PreloadIfExists("res://assets/maps/map720/road_mask.png");
				PreloadIfExists("res://assets/maps/map720/heightmap.png");
				PreloadIfExists("res://assets/maps/map720/region_mask.png");
			}));

		_steps.Add(new LoadStep(
			"Đang biên dịch shader địa hình, sàn nhà & mô hình tướng 3D...",
			40f,
			() =>
			{
				PreloadIfExists("res://shaders/terrain/terrain_720.gdshader");
				PreloadIfExists("res://shaders/buildings/building_floor_720.gdshader");
				PreloadIfExists("res://assets/models/characters/MaleRoverMage.tscn");
			}));

		_steps.Add(new LoadStep(
			"Đang tải bản đồ 3D Solmourne 720×720m & 106 công trình...",
			78f,
			() =>
			{
				PreloadIfExists("res://scenes/world/Map720.tscn");
			}));

		_steps.Add(new LoadStep(
			"Đang khởi tạo chiến trường, vòng bo & giao diện HUD...",
			100f,
			() =>
			{
				if (ResourceLoader.Exists(_targetPath))
				{
					_loadedPackedScene = ResourceLoader.Load<PackedScene>(_targetPath);
				}
			}));
	}

	private void PreloadIfExists(string resPath)
	{
		if (!ResourceLoader.Exists(resPath)) return;
		Resource res = ResourceLoader.Load(resPath);
		if (res != null) _preloadedRefs.Add(res);
	}

	private static Texture2D LoadTextureSafe(string resPath)
	{
		Texture2D tex = UiIconHelper.Load(resPath);
		if (tex != null) return tex;

		string absPath = ProjectSettings.GlobalizePath(resPath);
		if (System.IO.File.Exists(absPath))
		{
			var img = new Image();
			if (img.Load(absPath) == Error.Ok && !img.IsEmpty())
			{
				return ImageTexture.CreateFromImage(img);
			}
		}
		return null;
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;
		_elapsed += dt;

		// Hieu ung zoom mem cho anh nen
		if (_bgRect != null && _bgRect.Size != Vector2.Zero)
		{
			_bgRect.PivotOffset = _bgRect.Size * 0.5f;
			float zoom = 1.0f + MathF.Min(0.045f, _elapsed * 0.008f);
			_bgRect.Scale = new Vector2(zoom, zoom);
		}

		if (_spinnerLabel != null)
		{
			float pulse = 0.55f + 0.45f * Mathf.Sin(_elapsed * 5.0f);
			_spinnerLabel.Modulate = new Color(1f, 0.88f, 0.45f, pulse);
		}

		// Doi meo choi moi 3.5 giay
		_tipTimer += dt;
		if (_tipTimer >= 3.5f && _tipLabel != null)
		{
			_tipTimer = 0f;
			_tipIndex = (_tipIndex + 1) % LoadingTips.Length;
			_tipLabel.Text = LoadingTips[_tipIndex];
		}

		if (_transitionTriggered) return;

		if (!_allStepsDone && _currentStepIndex < _steps.Count)
		{
			LoadStep step = _steps[_currentStepIndex];
			if (_statusLabel != null) _statusLabel.Text = step.StatusText;

			if (!_stepWorkExecuted)
			{
				// Cho ve it nhat 2 frame de nguoi choi thay cap nhat thanh % truoc khi thuc thi buoc tai nang
				_stepDelayTimer += dt;
				float previewTarget = MathF.Max(_displayedPercent, step.TargetPercent - 12f);
				_displayedPercent = Mathf.MoveToward(_displayedPercent, previewTarget, dt * 65f);
				UpdateProgressUi();

				if (_stepDelayTimer >= 0.08f)
				{
					_stepWorkExecuted = true;
					_stepDelayTimer = 0f;
					step.Work?.Invoke();
				}
			}
			else
			{
				_displayedPercent = Mathf.MoveToward(_displayedPercent, step.TargetPercent, dt * 115f);
				UpdateProgressUi();

				if (_displayedPercent >= step.TargetPercent - 0.5f)
				{
					_displayedPercent = step.TargetPercent;
					UpdateProgressUi();
					_currentStepIndex++;
					_stepWorkExecuted = false;
					if (_currentStepIndex >= _steps.Count)
					{
						_allStepsDone = true;
						if (_statusLabel != null) _statusLabel.Text = "Hoàn tất! Đang tiến vào chiến trường...";
					}
				}
			}
		}
		else if (_allStepsDone)
		{
			_displayedPercent = 100f;
			UpdateProgressUi();
			_readyHoldTimer += dt;
			if (_readyHoldTimer >= 0.16f)
			{
				_transitionTriggered = true;
				Error err = _loadedPackedScene != null
					? GetTree().ChangeSceneToPacked(_loadedPackedScene)
					: GetTree().ChangeSceneToFile(_targetPath);
				if (err != Error.Ok)
				{
					GD.PushError($"[LoadingScreen] Chuyen scene loi ({err}) -> fallback ChangeSceneToFile.");
					GetTree().ChangeSceneToFile(_targetPath);
				}
			}
		}
	}

	private void UpdateProgressUi()
	{
		int pct = Mathf.Clamp((int)MathF.Round(_displayedPercent), 0, 100);
		if (_progressBar != null) _progressBar.Value = pct;
		if (_percentLabel != null) _percentLabel.Text = $"{pct}%";
	}
}
