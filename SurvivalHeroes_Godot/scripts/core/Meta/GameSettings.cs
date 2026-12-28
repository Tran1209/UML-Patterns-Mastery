using System;

namespace Godot3DArena.Core;

/// <summary>
/// Singleton + Observer Pattern: dong bo cai dat che do di chuyen giua HUD, SettingsOverlay va Player3D.
/// </summary>
public sealed class GameSettings
{
	public static GameSettings Instance { get; } = new();

	private MovementControlMode _movementMode = MovementControlMode.Keyboard;
	private MatchMode _selectedMatchMode = MatchMode.Solo;

	public event Action<MovementControlMode> MovementModeChanged;
	public event Action<MatchMode> MatchModeChanged;

	private GameSettings() { }

	public MovementControlMode MovementMode
	{
		get => _movementMode;
		set
		{
			if (_movementMode == value) return;
			_movementMode = value;
			MovementModeChanged?.Invoke(value);
		}
	}

	public MatchMode SelectedMatchMode
	{
		get => _selectedMatchMode;
		set
		{
			if (_selectedMatchMode == value) return;
			_selectedMatchMode = value;
			MatchModeChanged?.Invoke(value);
		}
	}
}
