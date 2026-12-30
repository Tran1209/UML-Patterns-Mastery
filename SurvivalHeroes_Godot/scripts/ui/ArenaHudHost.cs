using Godot;
using Godot3DArena.Gameplay.Hybrid;
using Godot3DArena.Services;
using SurvivalHeroes.Gameplay.World;

namespace Godot3DArena.UI;

/// <summary>
/// Cau noi giua scene trong tran (PlaytestMap720.tscn) voi HybridMatchDirector (Gameplay MOBA x BR that)
/// va bo In-Game HUD Survival Heroes (ArenaHud + Zero-Stop + SettingsOverlay [ESC] + [M] + [Tab] + [I]).
/// </summary>
public partial class ArenaHudHost : Node
{
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	[Export]
	public float WorldHalfExtent { get; set; } = 360f;

	private ArenaHud _hud;
	private SettingsOverlay _settingsOverlay;
	private HybridMatchDirector _director;
	private Map720RuntimeOptimizer _runtimeOptimizer;
	private Node _playtestController;
	private Node3D _trackedHero;
	private bool _isLeavingMatch;

	public override void _Ready()
	{
		_playtestController = GetParent();
		_trackedHero = ResolveTrackedHero();

		_hud = new ArenaHud { Name = "ArenaHud" };
		_hud.Initialize(_trackedHero, _playtestController, WorldHalfExtent);
		AddChild(_hud);

		_director = new HybridMatchDirector { Name = "HybridMatchDirector" };
		_playtestController?.CallDeferred(Node.MethodName.AddChild, _director);

		_runtimeOptimizer = new Map720RuntimeOptimizer { Name = "Map720RuntimeOptimizer" };
		AddChild(_runtimeOptimizer);

		_settingsOverlay = new SettingsOverlay
		{
			Name = "SettingsOverlay",
			ShowLeaveMatchButton = true
		};
		AddChild(_settingsOverlay);

		_hud.SettingsRequested += _settingsOverlay.Toggle;
		_hud.RestartRequested += RestartMatch;
		_hud.OverlayInputBlockingChanged += _ => SyncInputBlock();
		_settingsOverlay.LeaveMatchRequested += LeaveMatchToLobby;
		_settingsOverlay.VisibilityToggled += _ => SyncInputBlock();

		// PlaytestHero & Map720 co the hoan tat spawn sau child _Ready -> bind & khoi dong Gameplay 1 frame sau
		CallDeferred(nameof(RefreshHeroAndGameplayBinding));
	}

	private void RefreshHeroAndGameplayBinding()
	{
		Node3D hero = ResolveTrackedHero();
		if (hero != null && hero != _trackedHero)
		{
			_trackedHero = hero;
			_hud?.BindHero(_trackedHero);
		}
		if (_director != null && IsInstanceValid(_director))
		{
			_director.Initialize(_trackedHero, _playtestController, _hud.Telemetry, WorldHalfExtent);
			_hud.BindMatchDirector(_director);
		}

		ApplyIntelUhdMapOptimization();
	}

	private void ApplyIntelUhdMapOptimization()
	{
		if (_runtimeOptimizer == null || !IsInstanceValid(_runtimeOptimizer) || _playtestController == null) return;

		Node map720 = _playtestController.GetNodeOrNull("Map720");
		if (map720 != null)
		{
			// Mac dinh bat LowIntelUhd (Dark Avalon Chuan: Anh trang + bong dai + duoc cong + dat soi uot + co 3D); F8 doi Cao / Sieu Nhe
			_runtimeOptimizer.InitializeAndOptimize(map720, GraphicsQualityPreset.LowIntelUhd);
			SyncCameraToOptimizer();
			GD.Print($"[ArenaHudHost] Applied Map720RuntimeOptimizer ({_runtimeOptimizer.CurrentPreset}, CameraFar={_runtimeOptimizer.RecommendedCameraFar:F0}m) [F8 to cycle]");
		}
	}

	private void SyncCameraToOptimizer()
	{
		if (_runtimeOptimizer == null || _playtestController == null) return;
		Camera3D cam = _playtestController.GetNodeOrNull<Camera3D>("MobaPlaytestCamera");
		if (cam != null)
		{
			cam.Far = _runtimeOptimizer.RecommendedCameraFar;
		}
	}

	private void CycleGraphicsPreset()
	{
		if (_runtimeOptimizer == null || !IsInstanceValid(_runtimeOptimizer)) return;

		GraphicsQualityPreset next = _runtimeOptimizer.CurrentPreset switch
		{
			GraphicsQualityPreset.UltraLowPotato => GraphicsQualityPreset.LowIntelUhd,
			GraphicsQualityPreset.LowIntelUhd => GraphicsQualityPreset.High,
			_ => GraphicsQualityPreset.UltraLowPotato
		};

		_runtimeOptimizer.SetQualityPreset(next);
		SyncCameraToOptimizer();

		string label = next switch
		{
			GraphicsQualityPreset.UltraLowPotato => "Siêu Nhẹ (Máy Cùi — Tắt bóng động + BlobShadow + 3D 78%)",
			GraphicsQualityPreset.LowIntelUhd => "Dark Avalon Chuẩn (Ánh trăng + Đuốc cổng + Đất sỏi ướt + Cỏ 3D)",
			_ => "Dark Avalon Cao (Đầy đủ bóng xa + PBR chi tiết cao)"
		};
		GD.Print($"[ArenaHudHost] [F8] Graphics preset -> {label}");
		_hud?.Telemetry?.AddExternalLog("GRAPHICS", $"Đồ họa [F8]: {label}", Godot3DArena.Core.MatchLogCategory.System, "#FACC15", "⚙");
	}

	private Node3D ResolveTrackedHero()
	{
		if (_playtestController == null || !IsInstanceValid(_playtestController)) return null;

		Node3D byName = _playtestController.GetNodeOrNull<Node3D>("PlaytestHero");
		if (byName != null) return byName;

		Variant heroProp = _playtestController.Get("hero");
		if (heroProp.VariantType == Variant.Type.Object && heroProp.AsGodotObject() is Node3D heroNode)
			return heroNode;

		return null;
	}

	private void SyncInputBlock()
	{
		bool blocked = (_hud?.IsBlockingOverlayOpen ?? false) || (_settingsOverlay?.IsOpen ?? false);
		if (_playtestController != null && IsInstanceValid(_playtestController))
		{
			_playtestController.Set("hud_blocks_input", blocked);
		}
		if (_director != null && IsInstanceValid(_director))
		{
			_director.IsInputBlocked = blocked;
		}
	}

	public override void _Input(InputEvent @event)
	{
		if (@event is InputEventKey key && key.Pressed && !key.Echo)
		{
			if (key.Keycode == Key.F8 || key.PhysicalKeycode == Key.F8)
			{
				CycleGraphicsPreset();
				GetViewport().SetInputAsHandled();
				return;
			}
			if (key.Keycode == Key.Escape || key.PhysicalKeycode == Key.Escape)
			{
				if (_hud != null && _hud.TryCloseActiveOverlay())
				{
					GetViewport().SetInputAsHandled();
				}
				else
				{
					_settingsOverlay?.Toggle();
					GetViewport().SetInputAsHandled();
				}
			}
		}
	}

	private void RestartMatch()
	{
		if (_playtestController != null && IsInstanceValid(_playtestController) &&
			_playtestController.HasMethod("teleport_hero_to"))
		{
			_playtestController.Call("teleport_hero_to", new Vector2(4f, -65f));
		}
		_hud?.OnMatchRestarted();
		_director?.StartNewMatch();
	}

	private void LeaveMatchToLobby()
	{
		if (_isLeavingMatch) return;
		_isLeavingMatch = true;

		TaloService.Instance?.TrackEvent("match_abandoned");
		GD.Print($"[ArenaHudHost] Thoat tran -> {LobbyScenePath}");

		Error err = GetTree().ChangeSceneToFile(LobbyScenePath);
		if (err != Error.Ok)
		{
			_isLeavingMatch = false;
			GD.PushError($"[ArenaHudHost] Khong the quay ve Lobby: {err}");
		}
	}
}
