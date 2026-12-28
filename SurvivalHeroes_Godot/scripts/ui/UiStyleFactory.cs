using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Factory tap trung bang mau Navy + Gold va tao StyleBoxFlat dung chung cho toan bo UI 2D.
/// </summary>
public static class UiStyleFactory
{
	public static readonly Color HoverTintColor = new(1.07f, 1.07f, 1.07f, 1f);
	public static readonly Color PressTintColor = new(0.92f, 0.92f, 0.92f, 1f);
	public static readonly Color GoldTextColor = new(0.992157f, 0.901961f, 0.541176f, 1f);
	public static readonly Color ToastTextColor = new(0.992157f, 0.941176f, 0.784314f, 1f);

	public static StyleBoxFlat CreateFlatBox(
		Color bg,
		Color border,
		int borderWidth = 2,
		int radius = 10,
		int marginH = 0,
		int marginV = 0,
		int shadowSize = 0,
		Color? shadowColor = null,
		Vector2? shadowOffset = null)
	{
		var box = new StyleBoxFlat
		{
			BgColor = bg,
			BorderColor = border,
			BorderWidthLeft = borderWidth,
			BorderWidthTop = borderWidth,
			BorderWidthRight = borderWidth,
			BorderWidthBottom = borderWidth,
			CornerRadiusTopLeft = radius,
			CornerRadiusTopRight = radius,
			CornerRadiusBottomRight = radius,
			CornerRadiusBottomLeft = radius
		};

		if (marginH > 0)
		{
			box.ContentMarginLeft = marginH;
			box.ContentMarginRight = marginH;
		}

		if (marginV > 0)
		{
			box.ContentMarginTop = marginV;
			box.ContentMarginBottom = marginV;
		}

		if (shadowSize > 0)
		{
			box.ShadowSize = shadowSize;
			box.ShadowColor = shadowColor ?? new Color(0f, 0f, 0f, 0.38f);
			box.ShadowOffset = shadowOffset ?? new Vector2(0f, 2f);
		}

		return box;
	}

	public static StyleBoxFlat CreateToastStyle()
	{
		return CreateFlatBox(
			bg: new Color(0.0862745f, 0.129412f, 0.231373f, 0.96f),
			border: new Color(0.952941f, 0.788235f, 0.411765f, 1f),
			borderWidth: 2,
			radius: 10,
			marginH: 16,
			marginV: 6,
			shadowSize: 6,
			shadowColor: new Color(0f, 0f, 0f, 0.45f),
			shadowOffset: new Vector2(0f, 3f));
	}

	public static Color GetRarityColor(ItemRarity rarity) => rarity switch
	{
		ItemRarity.Uncommon => new Color(0.290196f, 0.870588f, 0.501961f, 0.96f),
		ItemRarity.Rare => new Color(0.219608f, 0.741176f, 0.972549f, 0.96f),
		ItemRarity.Epic => new Color(0.752941f, 0.517647f, 0.988235f, 0.96f),
		ItemRarity.Legendary => new Color(0.984314f, 0.74902f, 0.141176f, 0.98f),
		_ => new Color(0.65f, 0.72f, 0.84f, 0.9f)
	};
}
