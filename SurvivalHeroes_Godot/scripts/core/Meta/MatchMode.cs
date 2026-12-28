namespace Godot3DArena.Core;

/// <summary>
/// Cac che do dau cua game (Chon tu man hinh Lobby va truyen sang MainArena).
/// </summary>
public enum MatchMode
{
	Solo,
	Duo,
	Squad
}

public static class MatchModeExtensions
{
	public static string GetDisplayName(this MatchMode mode) => mode switch
	{
		MatchMode.Solo => "ĐƠN",
		MatchMode.Duo => "ĐÔI",
		MatchMode.Squad => "TỔ ĐỘI",
		_ => "ĐƠN"
	};

	public static int GetTeamSize(this MatchMode mode) => mode switch
	{
		MatchMode.Solo => 1,
		MatchMode.Duo => 2,
		MatchMode.Squad => 4,
		_ => 1
	};
}
