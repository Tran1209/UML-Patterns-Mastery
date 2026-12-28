using Godot;

namespace Godot3DArena.Core;

/// <summary>
/// Single Responsibility helper cho doc/ghi du lieu JSON cuc bo trong user://
/// (tranh lap lai FileAccess boilerplate o cac UI Controller).
/// </summary>
public static class LocalJsonStorage
{
	public static void SaveText(string userPath, string content)
	{
		if (string.IsNullOrWhiteSpace(userPath)) return;
		using FileAccess file = FileAccess.Open(userPath, FileAccess.ModeFlags.Write);
		file?.StoreString(content ?? string.Empty);
	}

	public static bool TryReadText(string userPath, out string content)
	{
		content = null;
		if (string.IsNullOrWhiteSpace(userPath) || !FileAccess.FileExists(userPath))
		{
			return false;
		}

		using FileAccess file = FileAccess.Open(userPath, FileAccess.ModeFlags.Read);
		content = file?.GetAsText();
		return !string.IsNullOrWhiteSpace(content);
	}
}
