using Godot;
using Godot3DArena.Core;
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
	private DarkAvalonAtmosphere _darkAvalonAtmosphere;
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

		_settingsOverlay = new SettingsOverlay
		{
			Name = "SettingsOverlay",
			ShowLeaveMatchButton = true
		};
		AddChild(_settingsOverlay);

		_hud.SettingsRequested += _settingsOverlay.Toggle;
		_hud.ReturnToLobbyRequested += () => LeaveMatchToLobby(isCompletedMatch: true);
		_hud.OverlayInputBlockingChanged += _ => SyncInputBlock();
		_settingsOverlay.LeaveMatchRequested += () => LeaveMatchToLobby(isCompletedMatch: false);
		_settingsOverlay.VisibilityToggled += _ => SyncInputBlock();

		// PlaytestHero & Map720 co the hoan tat spawn sau child _Ready -> bind & khoi dong Gameplay 1 frame sau
		GameSettings.Instance.GraphicsQualityChanged += OnGraphicsQualityChanged;
		CallDeferred(nameof(RefreshHeroAndGameplayBinding));
	}

	public override void _ExitTree()
	{
		GameSettings.Instance.GraphicsQualityChanged -= OnGraphicsQualityChanged;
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
		InitializeDarkAvalonAtmosphere();
		ApplyGraphicsAndAtmosphere();
	}

	private void InitializeDarkAvalonAtmosphere()
	{
		Node map720 = _playtestController?.GetNodeOrNull("Map720");
		if (map720 == null || !IsInstanceValid(map720)) return;

		if (_darkAvalonAtmosphere == null || !IsInstanceValid(_darkAvalonAtmosphere))
		{
			_darkAvalonAtmosphere = new DarkAvalonAtmosphere { Name = "DarkAvalonAtmosphere" };
			AddChild(_darkAvalonAtmosphere);
		}
		_darkAvalonAtmosphere.Initialize(map720);
	}

	private void OnGraphicsQualityChanged(GraphicsQualityPreset _)
	{
		if (!IsInsideTree()) return;
		ApplyGraphicsAndAtmosphere();
	}

	private void ApplyGraphicsAndAtmosphere()
	{
		GameSettings.Instance.ApplyGraphicsToTree(GetTree());

		Node map720 = _playtestController?.GetNodeOrNull("Map720");
		if (_darkAvalonAtmosphere == null || !IsInstanceValid(_darkAvalonAtmosphere) || map720 == null) return;

		DirectionalLight3D dirLight = FindFirstNodeOfType<DirectionalLight3D>(map720);
		WorldEnvironment worldEnv = FindFirstNodeOfType<WorldEnvironment>(map720);
		_darkAvalonAtmosphere.ApplyQuality(GameSettings.Instance.GraphicsQuality, dirLight, worldEnv);
	}

	private static T FindFirstNodeOfType<T>(Node root) where T : Node
	{
		if (root == null) return null;
		if (root is T match) return match;
		int count = root.GetChildCount();
		for (int i = 0; i < count; i++)
		{
			T found = FindFirstNodeOfType<T>(root.GetChild(i));
			if (found != null) return found;
		}
		return null;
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
		if (@event is InputEventKey key && key.Pressed && !key.Echo &&
			(key.Keycode == Key.Escape || key.PhysicalKeycode == Key.Escape))
		{
			if (_hud != null && _hud.IsMatchEndedState)
			{
				GetViewport().SetInputAsHandled();
				LeaveMatchToLobby(isCompletedMatch: true);
				return;
			}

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

	private void LeaveMatchToLobby(bool isCompletedMatch = false)
	{
		if (_isLeavingMatch) return;
		_isLeavingMatch = true;

		TaloService.Instance?.TrackEvent(isCompletedMatch ? "match_completed" : "match_abandoned");
		GD.Print($"[ArenaHudHost] Thoat tran -> {LobbyScenePath}");

		Error err = GetTree().ChangeSceneToFile(LobbyScenePath);
		if (err != Error.Ok)
		{
			_isLeavingMatch = false;
			GD.PushError($"[ArenaHudHost] Khong the quay ve Lobby: {err}");
		}
	}
}
