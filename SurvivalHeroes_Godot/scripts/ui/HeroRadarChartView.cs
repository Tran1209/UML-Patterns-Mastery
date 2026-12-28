using Godot;

namespace Godot3DArena.UI;

/// <summary>
/// Custom Control ve bieu do Radar 5 dinh (ATK / DEF / SPD / DIF / MAG) bang _Draw()
/// dong bo phong cach Navy + Gold cua man hinh Chon Nhan Vat.
/// </summary>
public partial class HeroRadarChartView : Control
{
	private float[] _values = { 0.8f, 0.5f, 0.6f, 0.6f, 1.0f };
	private Color _fillColor = new(0.85098f, 0.654902f, 0.290196f, 0.36f);
	private Color _strokeColor = new(0.988235f, 0.847059f, 0.431373f, 0.96f);

	private static readonly string[] AxisLabels = { "ATK", "DEF", "DIF", "SPD", "MAG" };
	private static readonly Color GridLineColor = new(0.392157f, 0.490196f, 0.678431f, 0.48f);
	private static readonly Color GridSpokeColor = new(0.392157f, 0.490196f, 0.678431f, 0.38f);
	private static readonly Color LabelColor = new(0.819608f, 0.866667f, 0.94902f, 0.92f);

	public void SetStats(int attack, int defense, int difficulty, int speed, int magic, Color accentColor)
	{
		_values = new[]
		{
			Mathf.Clamp(attack / 5f, 0.12f, 1f),
			Mathf.Clamp(defense / 5f, 0.12f, 1f),
			Mathf.Clamp(difficulty / 5f, 0.12f, 1f),
			Mathf.Clamp(speed / 5f, 0.12f, 1f),
			Mathf.Clamp(magic / 5f, 0.12f, 1f)
		};

		_strokeColor = accentColor.Lightened(0.18f);
		_fillColor = new Color(accentColor.R, accentColor.G, accentColor.B, 0.34f);
		QueueRedraw();
	}

	public override void _Draw()
	{
		Vector2 center = Size * 0.5f;
		float radius = Mathf.Min(Size.X, Size.Y) * 0.34f;
		if (radius <= 8f) return;

		const int sides = 5;
		float startAngle = -Mathf.Pi * 0.5f;

		// 3 lop luoi ngu giac dong tam
		for (int ring = 1; ring <= 3; ring++)
		{
			float r = radius * (ring / 3f);
			Vector2[] ringPts = new Vector2[sides + 1];
			for (int i = 0; i < sides; i++)
			{
				float a = startAngle + (Mathf.Tau * i / sides);
				ringPts[i] = center + new Vector2(Mathf.Cos(a), Mathf.Sin(a)) * r;
			}
			ringPts[sides] = ringPts[0];
			DrawPolyline(ringPts, GridLineColor, ring == 3 ? 1.5f : 1.0f, true);
		}

		// 5 nan noi tam -> dinh + nhan truc
		Font font = ThemeDB.FallbackFont;
		for (int i = 0; i < sides; i++)
		{
			float a = startAngle + (Mathf.Tau * i / sides);
			Vector2 dir = new(Mathf.Cos(a), Mathf.Sin(a));
			DrawLine(center, center + dir * radius, GridSpokeColor, 1.0f, true);

			if (font != null)
			{
				string text = AxisLabels[i];
				Vector2 textSize = font.GetStringSize(text, HorizontalAlignment.Left, -1, 10);
				Vector2 labelPos = center + dir * (radius + 14f) - new Vector2(textSize.X * 0.5f, -textSize.Y * 0.32f);
				DrawString(font, labelPos, text, HorizontalAlignment.Left, -1, 10, LabelColor);
			}
		}

		// Da giac chi so
		Vector2[] statPts = new Vector2[sides];
		Vector2[] statOutline = new Vector2[sides + 1];
		for (int i = 0; i < sides; i++)
		{
			float a = startAngle + (Mathf.Tau * i / sides);
			statPts[i] = center + new Vector2(Mathf.Cos(a), Mathf.Sin(a)) * (radius * _values[i]);
			statOutline[i] = statPts[i];
		}
		statOutline[sides] = statPts[0];

		DrawColoredPolygon(statPts, _fillColor);
		DrawPolyline(statOutline, _strokeColor, 2.0f, true);

		for (int i = 0; i < sides; i++)
		{
			DrawCircle(statPts[i], 3.0f, _strokeColor);
		}
	}
}
