using System;
using Godot;
using Godot3DArena.Core;

namespace Godot3DArena.UI;

/// <summary>
/// Ban do truc tiep cho Minimap goc trai-tren va [M] TACTICAL MAP toan man hinh:
/// Hien thi anh dia hinh Map 720 that (debug_preview.png) + lop Tactical Vector 2D
/// (luoi A-H / 1-8, Vong bo, Landmarks Map 720, Dong doi, Vi tri/Huong cua PlaytestHero va Ping).
/// Ho tro Zoom, keo tha pan, Chuot phai dat Ping va Click dich chuyen (khi o che do Playtest).
/// </summary>
public partial class ArenaMapView : Control
{
	private const string Map720TexturePath = "res://assets/maps/map720/debug_preview.png";
	private const float MapWorldSize = 720f;
	private const float MapHalfExtent = 360f;

	public bool IsTacticalMode { get; set; }
	public event Action<Vector3> PingPlaced;

	private Node3D _trackedHero;
	private MatchTelemetryState _telemetry;
	private Texture2D _mapTexture;

	private float _zoom = 1.0f;
	private Vector2 _panWorldOffset = Vector2.Zero;
	private bool _isDragging;
	private float _redrawAccum;

	public void Bind(Node3D trackedHero, MatchTelemetryState telemetry)
	{
		_trackedHero = trackedHero;
		_telemetry = telemetry;
		QueueRedraw();
	}

	public override void _Ready()
	{
		ClipContents = true;
		_mapTexture = UiIconHelper.Load(Map720TexturePath);
	}

	public override void _Process(double delta)
	{
		if (!IsVisibleInTree()) return;
		_redrawAccum += (float)delta;
		if (_redrawAccum >= 0.10f)
		{
			_redrawAccum = 0f;
			QueueRedraw();
		}
	}

	public void ZoomIn()
	{
		_zoom = Mathf.Clamp(_zoom + 0.35f, 1.0f, 3.5f);
		ClampPan();
		QueueRedraw();
	}

	public void ZoomOut()
	{
		_zoom = Mathf.Clamp(_zoom - 0.35f, 1.0f, 3.5f);
		if (_zoom <= 1.01f) _panWorldOffset = Vector2.Zero;
		ClampPan();
		QueueRedraw();
	}

	public void CenterOnPlayer()
	{
		if (_trackedHero != null && IsInstanceValid(_trackedHero))
		{
			_panWorldOffset = new Vector2(_trackedHero.GlobalPosition.X, _trackedHero.GlobalPosition.Z);
			ClampPan();
		}
		else
		{
			_panWorldOffset = Vector2.Zero;
		}
		QueueRedraw();
	}

	public void ResetFullMap()
	{
		_zoom = 1.0f;
		_panWorldOffset = Vector2.Zero;
		QueueRedraw();
	}

	public void PingAtPlayer()
	{
		Vector3 pos = _trackedHero != null && IsInstanceValid(_trackedHero) ? _trackedHero.GlobalPosition : Vector3.Zero;
		_telemetry?.PlaceMapPing(pos);
		PingPlaced?.Invoke(pos);
		QueueRedraw();
	}

	public override void _GuiInput(InputEvent @event)
	{
		if (!IsTacticalMode) return;

		if (@event is InputEventMouseButton mb)
		{
			if (mb.ButtonIndex == MouseButton.WheelUp && mb.Pressed)
			{
				ZoomIn();
				AcceptEvent();
			}
			else if (mb.ButtonIndex == MouseButton.WheelDown && mb.Pressed)
			{
				ZoomOut();
				AcceptEvent();
			}
			else if (mb.ButtonIndex == MouseButton.Right && mb.Pressed)
			{
				Vector3 worldPos = LocalToWorld(mb.Position);
				_telemetry?.PlaceMapPing(worldPos);
				PingPlaced?.Invoke(worldPos);
				QueueRedraw();
				AcceptEvent();
			}
			else if (mb.ButtonIndex == MouseButton.Left)
			{
				_isDragging = mb.Pressed;
				AcceptEvent();
			}
		}
		else if (@event is InputEventMouseMotion mm && _isDragging)
		{
			float worldPerPx = GetVisibleWorldHeight() / Mathf.Max(1f, Size.Y);
			_panWorldOffset -= mm.Relative * worldPerPx;
			ClampPan();
			QueueRedraw();
			AcceptEvent();
		}
	}

	private float GetVisibleWorldHeight() => MapWorldSize / Mathf.Max(0.75f, _zoom);

	private void ClampPan()
	{
		float maxPan = MapHalfExtent * (1f - 1f / Mathf.Max(1f, _zoom));
		_panWorldOffset = new Vector2(
			Mathf.Clamp(_panWorldOffset.X, -maxPan, maxPan),
			Mathf.Clamp(_panWorldOffset.Y, -maxPan, maxPan));
	}

	private Vector2 WorldToLocal2D(Vector3 worldPos, Vector2 canvasSize)
	{
		float visH = GetVisibleWorldHeight();
		float aspect = canvasSize.Y > 1f ? canvasSize.X / canvasSize.Y : 1f;
		float visW = visH * aspect;

		float nx = ((worldPos.X - _panWorldOffset.X) / visW) + 0.5f;
		float ny = ((worldPos.Z - _panWorldOffset.Y) / visH) + 0.5f;
		return new Vector2(nx * canvasSize.X, ny * canvasSize.Y);
	}

	private float WorldRadiusToPixels(float worldRadius, Vector2 canvasSize)
	{
		return (worldRadius / GetVisibleWorldHeight()) * canvasSize.Y;
	}

	private Vector3 LocalToWorld(Vector2 localPos)
	{
		Vector2 sz = Size;
		if (sz.Y <= 1f) return Vector3.Zero;
		float visH = GetVisibleWorldHeight();
		float visW = visH * (sz.X / sz.Y);
		float wx = ((localPos.X / sz.X) - 0.5f) * visW + _panWorldOffset.X;
		float wz = ((localPos.Y / sz.Y) - 0.5f) * visH + _panWorldOffset.Y;
		return new Vector3(Mathf.Clamp(wx, -MapHalfExtent, MapHalfExtent), 0f, Mathf.Clamp(wz, -MapHalfExtent, MapHalfExtent));
	}

	public override void _Draw()
	{
		Vector2 sz = Size;
		if (sz.X <= 12f || sz.Y <= 12f) return;

		DrawRect(new Rect2(Vector2.Zero, sz), new Color(0.05f, 0.08f, 0.11f, 1f), true);

		Vector2 nw = WorldToLocal2D(new Vector3(-MapHalfExtent, 0f, -MapHalfExtent), sz);
		Vector2 se = WorldToLocal2D(new Vector3(MapHalfExtent, 0f, MapHalfExtent), sz);
		Rect2 mapRect = new(nw, se - nw);

		if (_mapTexture != null)
		{
			DrawTextureRect(_mapTexture, mapRect, false);
		}
		else
		{
			DrawRect(mapRect, new Color(0.11f, 0.17f, 0.14f, 0.96f), true);
		}

		// Ranh gioi Map 720
		DrawRect(mapRect, new Color(0.72f, 0.62f, 0.38f, 0.80f), false, 2.0f);

		// Luoi toa do chien thuat 8x8
		int gridDivs = 8;
		Color gridCol = new(0.85f, 0.92f, 1.0f, IsTacticalMode ? 0.16f : 0.09f);
		Font font = ThemeDB.FallbackFont;
		string[] cols = { "A", "B", "C", "D", "E", "F", "G", "H" };
		for (int i = 1; i < gridDivs; i++)
		{
			float gx = Mathf.Lerp(mapRect.Position.X, mapRect.End.X, (float)i / gridDivs);
			float gy = Mathf.Lerp(mapRect.Position.Y, mapRect.End.Y, (float)i / gridDivs);
			DrawLine(new Vector2(gx, mapRect.Position.Y), new Vector2(gx, mapRect.End.Y), gridCol, 1f);
			DrawLine(new Vector2(mapRect.Position.X, gy), new Vector2(mapRect.End.X, gy), gridCol, 1f);
		}
		if (IsTacticalMode && font != null)
		{
			for (int i = 0; i < gridDivs; i++)
			{
				float cx = Mathf.Lerp(mapRect.Position.X, mapRect.End.X, (i + 0.5f) / gridDivs);
				float cy = Mathf.Lerp(mapRect.Position.Y, mapRect.End.Y, (i + 0.5f) / gridDivs);
				DrawString(font, new Vector2(cx - 4f, Mathf.Max(14f, mapRect.Position.Y + 14f)), cols[i], HorizontalAlignment.Left, -1, 11, new Color(0.95f, 0.88f, 0.66f, 0.85f));
				DrawString(font, new Vector2(Mathf.Max(6f, mapRect.Position.X + 6f), cy + 4f), $"{i + 1}", HorizontalAlignment.Left, -1, 11, new Color(0.95f, 0.88f, 0.66f, 0.85f));
			}
		}

		// Safe Zone Circle & Randomized Next Circle
		if (_telemetry != null)
		{
			Vector2 cPos = WorldToLocal2D(new Vector3(_telemetry.SafeZoneCenter.X, 0f, _telemetry.SafeZoneCenter.Y), sz);
			Vector2 nxtPos = WorldToLocal2D(new Vector3(_telemetry.NextSafeZoneCenter.X, 0f, _telemetry.NextSafeZoneCenter.Y), sz);
			float curR = WorldRadiusToPixels(_telemetry.SafeZoneRadius, sz);
			float nxtR = WorldRadiusToPixels(_telemetry.NextSafeZoneRadius, sz);

			DrawArc(cPos, curR, 0f, Mathf.Tau, 64, new Color(0.76f, 0.45f, 0.98f, 0.92f), IsTacticalMode ? 2.4f : 1.6f, true);
			DrawDashedCircle(nxtPos, nxtR, new Color(0.95f, 0.96f, 1.0f, 0.78f), IsTacticalMode ? 1.8f : 1.2f);

			// Cham truc tiep: Ruong, Hom Xac, Hom Thinh Do, Quai Rung, Ke Dich
			for (int i = 0; i < _telemetry.RadarBlips.Count; i++)
			{
				RadarBlipSnapshot blip = _telemetry.RadarBlips[i];
				Vector2 bp = WorldToLocal2D(blip.WorldPos, sz);
				switch (blip.Kind)
				{
					case RadarBlipKind.Airdrop:
						DrawCircle(bp, IsTacticalMode ? 6.2f : 4.2f, new Color(1.0f, 0.22f, 0.28f, 0.96f));
						DrawArc(bp, IsTacticalMode ? 9.0f : 6.0f, 0f, Mathf.Tau, 18, new Color(1.0f, 0.65f, 0.30f, 0.85f), 1.4f, true);
						break;
					case RadarBlipKind.DeathBox:
						float dsz = IsTacticalMode ? 7f : 5f;
						DrawRect(new Rect2(bp - new Vector2(dsz * 0.5f, dsz * 0.5f), new Vector2(dsz, dsz)), new Color(0.84f, 0.42f, 1.0f, 0.96f), true);
						break;
					case RadarBlipKind.Chest:
						DrawCircle(bp, IsTacticalMode ? 3.0f : 1.9f, new Color(0.96f, 0.80f, 0.24f, 0.78f));
						break;
					case RadarBlipKind.Monster:
						DrawCircle(bp, IsTacticalMode ? 4.2f : 2.6f, new Color(0.98f, 0.56f, 0.16f, 0.92f));
						break;
					case RadarBlipKind.Enemy:
						DrawCircle(bp, IsTacticalMode ? 5.2f : 3.4f, new Color(0.98f, 0.26f, 0.30f, 0.96f));
						break;
				}
			}
		}

		// Landmarks khop cac POI chinh cua Map 720
		DrawLandmark(sz, new Vector3(4f, 0f, -65f), new Color(0.28f, 0.88f, 0.98f), "❖", IsTacticalMode ? "Quảng Trường" : null, font);
		DrawLandmark(sz, new Vector3(-50f, 0f, 35f), new Color(0.98f, 0.80f, 0.28f), "◈", IsTacticalMode ? "Khu Chợ" : null, font);
		DrawLandmark(sz, new Vector3(-96f, 0f, -200f), new Color(0.96f, 0.28f, 0.28f), "☠", IsTacticalMode ? "Nhà Giam" : null, font);
		DrawLandmark(sz, new Vector3(-205f, 0f, 118f), new Color(0.36f, 0.72f, 1.0f), "▼", IsTacticalMode ? "Tàng Kim Trấn" : null, font);

		// Dong doi (cham xanh lam)
		if (_telemetry != null)
		{
			for (int i = 1; i < _telemetry.SquadMembers.Count; i++)
			{
				SquadMemberSnapshot ally = _telemetry.SquadMembers[i];
				Vector2 ap = WorldToLocal2D(ally.WorldPos, sz);
				float ar = IsTacticalMode ? 5.6f : 3.4f;
				DrawCircle(ap, ar + 1.5f, new Color(0.04f, 0.08f, 0.14f, 0.9f));
				DrawCircle(ap, ar, new Color(0.24f, 0.68f, 1.0f, 0.98f));
				if (IsTacticalMode && font != null)
				{
					DrawStringOutline(font, ap + new Vector2(8f, 4f), ally.Name, HorizontalAlignment.Left, -1, 11, 3, Colors.Black);
					DrawString(font, ap + new Vector2(8f, 4f), ally.Name, HorizontalAlignment.Left, -1, 11, new Color(0.68f, 0.88f, 1f));
				}
			}
		}

		// Mui ten vang chi vi tri & huong nhin cua PlaytestHero
		if (_trackedHero != null && IsInstanceValid(_trackedHero))
		{
			Vector2 pp = WorldToLocal2D(_trackedHero.GlobalPosition, sz);
			Node3D visual = _trackedHero.GetNodeOrNull<Node3D>("HeroVisuals");
			float yaw = visual != null ? visual.Rotation.Y : _trackedHero.Rotation.Y;
			Vector2 dir = new Vector2(Mathf.Sin(yaw), Mathf.Cos(yaw)).Normalized();
			if (dir.LengthSquared() < 0.01f) dir = Vector2.Up;
			Vector2 perp = new(-dir.Y, dir.X);
			float s = IsTacticalMode ? 9.5f : 6.2f;

			Vector2[] tri =
			{
				pp + dir * (s * 1.35f),
				pp - dir * (s * 0.85f) + perp * (s * 0.85f),
				pp - dir * (s * 0.45f),
				pp - dir * (s * 0.85f) - perp * (s * 0.85f)
			};
			DrawColoredPolygon(tri, new Color(1.0f, 0.86f, 0.28f, 1f));
			DrawPolyline(new[] { tri[0], tri[1], tri[2], tri[3], tri[0] }, new Color(0.12f, 0.09f, 0.03f, 0.95f), 1.5f, true);
		}

		// Hieu ung Ping nhap nhay
		if (_telemetry?.ActivePingWorldPos != null)
		{
			Vector2 pingP = WorldToLocal2D(_telemetry.ActivePingWorldPos.Value, sz);
			float pulse = 1f - ((_telemetry.ActivePingTimer * 1.8f) % 1f);
			float ringR = (IsTacticalMode ? 24f : 14f) * (0.35f + pulse);
			DrawArc(pingP, ringR, 0f, Mathf.Tau, 32, new Color(0.25f, 0.98f, 0.62f, 1f - pulse * 0.8f), 2.2f, true);
			DrawCircle(pingP, IsTacticalMode ? 5f : 3.5f, new Color(0.30f, 1f, 0.66f, 1f));
		}
	}

	private void DrawLandmark(Vector2 sz, Vector3 worldPos, Color col, string glyph, string label, Font font)
	{
		Vector2 p = WorldToLocal2D(worldPos, sz);
		if (font == null) return;
		int fSize = IsTacticalMode ? 14 : 10;
		DrawStringOutline(font, p + new Vector2(-5f, 5f), glyph, HorizontalAlignment.Left, -1, fSize, 3, Colors.Black);
		DrawString(font, p + new Vector2(-5f, 5f), glyph, HorizontalAlignment.Left, -1, fSize, col);
		if (!string.IsNullOrEmpty(label))
		{
			DrawStringOutline(font, p + new Vector2(10f, 4f), label, HorizontalAlignment.Left, -1, 10, 3, Colors.Black);
			DrawString(font, p + new Vector2(10f, 4f), label, HorizontalAlignment.Left, -1, 10, col.Lightened(0.2f));
		}
	}

	private void DrawDashedCircle(Vector2 center, float radius, Color col, float width)
	{
		int segs = 24;
		float step = Mathf.Tau / segs;
		for (int i = 0; i < segs; i += 2)
		{
			DrawArc(center, radius, i * step, (i + 1) * step, 6, col, width, true);
		}
	}
}
