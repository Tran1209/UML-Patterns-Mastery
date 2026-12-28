using System.Collections.Generic;
using Godot;

namespace Godot3DArena.UI;

/// <summary>
/// Helper tap trung tai va cache Texture2D cho cac o du lieu dong (Ngoc Aether, Loi, Vat pham, Dai Tiep Te, HUD).
/// </summary>
public static class UiIconHelper
{
	private static readonly Dictionary<string, Texture2D> Cache = new();

	public static Texture2D Load(string resourcePath)
	{
		if (string.IsNullOrWhiteSpace(resourcePath)) return null;
		if (Cache.TryGetValue(resourcePath, out Texture2D cached)) return cached;

		Texture2D tex = ResourceLoader.Exists(resourcePath)
			? ResourceLoader.Load<Texture2D>(resourcePath)
			: null;
		Cache[resourcePath] = tex;
		return tex;
	}

	/// <summary>
	/// Gan icon PNG dong ben trai chu (dung cho cac o Dai Tiep Te thay doi theo vat pham nguoi choi gan).
	/// </summary>
	public static void ApplyLeadingIcon(Button button, string iconPath, int maxIconWidth = 26, int separation = 10)
	{
		if (button == null) return;
		Texture2D tex = Load(iconPath);
		if (tex == null)
		{
			button.Icon = null;
			return;
		}

		button.Icon = tex;
		button.IconAlignment = HorizontalAlignment.Left;
		button.VerticalIconAlignment = VerticalAlignment.Center;
		button.ExpandIcon = false;
		button.AddThemeConstantOverride("icon_max_width", maxIconWidth);
		button.AddThemeConstantOverride("h_separation", separation);
	}
}
