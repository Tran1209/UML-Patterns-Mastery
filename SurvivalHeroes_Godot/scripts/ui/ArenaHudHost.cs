using Godot;
using Godot3DArena.Services;

namespace Godot3DArena.UI;

/// <summary>
/// Cau noi nhe giua scene trong tran (vi du PlaytestMap720.tscn) voi bo In-Game HUD Survival Heroes
/// (ArenaHud + SettingsOverlay [ESC] + [M] Tactical Map + [Tab] Inventory + [I] Match Stats).
/// </summary>
public partial class ArenaHudHost : Node
{
	[Export(PropertyHint.File, "*.tscn")]
	public string LobbyScenePath { get; set; } = "res://scenes/ui/Lobby.tscn";

	[Export]
	public float WorldHalfExtent { get; set; } = 360f;

	private ArenaHud _hud;
	private SettingsOverlay _settingsOverlay;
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

		// PlaytestHero co the duoc spawn trong _ready() cua parent sau khi child _Ready() chay -> bind lai 1 frame sau
		CallDeferred(nameof(RefreshHeroBinding));
	}

	private void RefreshHeroBinding()
	{
		Node3D hero = ResolveTrackedHero();
		if (hero != null && hero != _trackedHero)
		{
			_trackedHero = hero;
			_hud?.BindHero(_trackedHero);
		}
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
	}

	public override void _Input(InputEvent @event)
	{
		if (@event is InputEventKey key && key.Pressed && !key.Echo &&
			(key.Keycode == Key.Escape || key.PhysicalKeycode == Key.Escape))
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

	private void RestartMatch()
	{
		if (_playtestController != null && IsInstanceValid(_playtestController) &&
			_playtestController.HasMethod("teleport_hero_to"))
		{
			_playtestController.Call("teleport_hero_to", new Vector2(4f, -65f));
		}
		_hud?.OnMatchRestarted();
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
