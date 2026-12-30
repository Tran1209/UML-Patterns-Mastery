using Godot;

namespace Godot3DArena.UI;

/// <summary>
/// Ve muc chat long HP (do ben trai) va MP (xanh lam ben phai) nam ngay phia sau
/// lo khoet tron cua khung rong bottom_action_bar.png.
/// </summary>
public partial class HpMpOrbView : Control
{
	private float _hpRatio = 1f;
	private float _mpRatio = 1f;
	private float _shieldRatio;
	private int _shieldAmt;
	private string _text = "120 | 100";
	private int _lastHp = -1;
	private int _lastMaxHp = -1;
	private int _lastMpInt = -1;
	private int _lastMaxMpInt = -1;
	private int _lastShield = -1;

	public void SetValues(int hp, int maxHp, float mp, float maxMp, int shield = 0)
	{
		int mpInt = (int)mp;
		int maxMpInt = (int)maxMp;
		int clampedShield = shield > 0 ? shield : 0;
		if (hp == _lastHp && maxHp == _lastMaxHp && mpInt == _lastMpInt && maxMpInt == _lastMaxMpInt && clampedShield == _lastShield)
			return;

		_lastHp = hp;
		_lastMaxHp = maxHp;
		_lastMpInt = mpInt;
		_lastMaxMpInt = maxMpInt;
		_lastShield = clampedShield;

		_hpRatio = maxHp > 0 ? Mathf.Clamp((float)hp / maxHp, 0f, 1f) : 0f;
		_mpRatio = maxMp > 0 ? Mathf.Clamp(mp / maxMp, 0f, 1f) : 0f;
		_shieldAmt = clampedShield;
		_shieldRatio = maxHp > 0 && clampedShield > 0 ? Mathf.Clamp((float)clampedShield / maxHp, 0f, 1f) : 0f;
		_text = $"{hp} | {mpInt}";
		QueueRedraw();
	}

	public override void _Draw()
	{
		Vector2 center = Size * 0.5f;
		float radius = Mathf.Min(Size.X, Size.Y) * 0.48f;
		if (radius <= 5f) return;

		DrawCircle(center, radius, new Color(0.06f, 0.08f, 0.12f, 0.96f));

		int steps = 28;
		float stepH = (radius * 2f) / steps;
		for (int i = 0; i < steps; i++)
		{
			float fracFromBottom = (i + 0.5f) / steps;
			float y = (center.Y + radius) - (fracFromBottom * radius * 2f);
			float dy = y - center.Y;
			float dxSq = (radius * radius) - (dy * dy);
			if (dxSq <= 0f) continue;
			float halfW = Mathf.Sqrt(dxSq) - 1f;
			if (halfW <= 1f) continue;

			if (fracFromBottom <= _hpRatio)
			{
				Color hpCol = new Color(0.72f, 0.11f, 0.14f, 0.95f).Lightened(fracFromBottom * 0.16f);
				DrawRect(new Rect2(center.X - halfW, y - stepH * 0.54f, halfW - 0.7f, stepH + 0.8f), hpCol, true);
			}
			if (fracFromBottom <= _mpRatio)
			{
				Color mpCol = new Color(0.10f, 0.34f, 0.78f, 0.95f).Lightened(fracFromBottom * 0.18f);
				DrawRect(new Rect2(center.X + 0.7f, y - stepH * 0.54f, halfW - 0.7f, stepH + 0.8f), mpCol, true);
			}
		}

		DrawLine(new Vector2(center.X, center.Y - radius + 2f), new Vector2(center.X, center.Y + radius - 2f), new Color(0.86f, 0.74f, 0.45f, 0.65f), 1.5f);
		if (_shieldAmt > 0)
		{
			float sweep = Mathf.Tau * Mathf.Clamp(_shieldRatio, 0.12f, 1f);
			DrawArc(center, radius - 1.5f, -Mathf.Pi * 0.5f, -Mathf.Pi * 0.5f + sweep, 32, new Color(0.62f, 0.92f, 1.0f, 0.95f), 3.0f, true);
		}
		DrawCircle(center + new Vector2(-radius * 0.32f, -radius * 0.32f), radius * 0.16f, new Color(1f, 1f, 1f, 0.11f));

		Font font = ThemeDB.FallbackFont;
		if (font != null)
		{
			Vector2 ts = font.GetStringSize(_text, HorizontalAlignment.Center, -1, 10);
			DrawStringOutline(font, new Vector2(center.X - ts.X * 0.5f, center.Y + ts.Y * 0.3f), _text, HorizontalAlignment.Left, -1, 10, 3, new Color(0f, 0f, 0f, 0.85f));
			DrawString(font, new Vector2(center.X - ts.X * 0.5f, center.Y + ts.Y * 0.3f), _text, HorizontalAlignment.Left, -1, 10, Colors.White);

			if (_shieldAmt > 0)
			{
				string stxt = $"+{_shieldAmt}";
				Vector2 ss = font.GetStringSize(stxt, HorizontalAlignment.Center, -1, 9);
				DrawStringOutline(font, new Vector2(center.X - ss.X * 0.5f, center.Y - radius * 0.36f), stxt, HorizontalAlignment.Left, -1, 9, 3, new Color(0f, 0f, 0f, 0.9f));
				DrawString(font, new Vector2(center.X - ss.X * 0.5f, center.Y - radius * 0.36f), stxt, HorizontalAlignment.Left, -1, 9, new Color(0.68f, 0.95f, 1.0f));
			}
		}
	}
}
