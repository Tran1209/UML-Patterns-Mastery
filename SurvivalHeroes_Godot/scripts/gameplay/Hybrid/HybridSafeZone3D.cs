using System;
using System.Collections.Generic;
using Godot;

namespace Godot3DArena.Gameplay.Hybrid;

/// <summary>
/// Vong bo sinh ton 3D tren Map720 (720x720m):
/// 5 pha thu hep, chon tam vong bo ke tiep ngau nhien va dot sat thuong chuan ngoai vung an toan.
/// </summary>
public partial class HybridSafeZone3D : Node3D
{
	private readonly record struct PhaseCfg(float Ratio, float MinRadius, float Dps, float WaitSec, float ShrinkSec);

	private static readonly PhaseCfg[] Phases =
	{
		new(0.68f, 28f, 16f, 34f, 32f),
		new(0.42f, 18f, 28f, 32f, 28f),
		new(0.22f, 12f, 48f, 28f, 24f),
		new(0.10f,  8f, 76f, 24f, 22f),
		new(0.03f,  5f, 120f, 20f, 20f)
	};

	public event Action<int, bool> PhaseChanged;

	public float MapHalfExtent { get; private set; } = 360f;
	public float InitialRadius { get; private set; } = 345f;

	public Vector2 CenterXz { get; private set; } = Vector2.Zero;
	public float CurrentRadius { get; private set; } = 345f;

	public Vector2 NextCenterXz { get; private set; } = Vector2.Zero;
	public float NextRadius { get; private set; } = 235f;
	public bool HasNextZone { get; private set; }
	public bool IsShrinking { get; private set; }

	public int CurrentCircle { get; private set; } = 1;
	public float DamagePerSecond { get; private set; } = 16f;

	private int _phaseIndex;
	private float _phaseTimer = 30f;
	private float _shrinkElapsed;
	private float _shrinkDuration = 30f;
	private float _shrinkStartRadius = 345f;
	private Vector2 _shrinkStartCenter = Vector2.Zero;
	private float _damageTickTimer;
	private MeshInstance3D _ringMesh;
	private readonly Random _rng = new();
	private Func<IReadOnlyList<IHybridCombatTarget>> _targetsProvider;

	public override void _Ready()
	{
		BuildRingVisual();
	}

	public void Configure(float worldHalfExtent, Func<IReadOnlyList<IHybridCombatTarget>> targetsProvider)
	{
		MapHalfExtent = MathF.Max(40f, worldHalfExtent);
		_targetsProvider = targetsProvider;
		ResetZone();
	}

	public void ResetZone()
	{
		InitialRadius = MapHalfExtent * 0.96f;
		CenterXz = Vector2.Zero;
		CurrentRadius = InitialRadius;
		CurrentCircle = 1;
		_phaseIndex = 0;
		DamagePerSecond = Phases[0].Dps;
		IsShrinking = false;
		_phaseTimer = 26f;
		_shrinkElapsed = 0f;
		_damageTickTimer = 0f;
		PrepareNextZone(0);
		UpdateRingTransform();
	}

	public override void _Process(double delta)
	{
		float dt = (float)delta;

		if (IsShrinking)
		{
			_shrinkElapsed += dt;
			float t = Mathf.Clamp(_shrinkElapsed / MathF.Max(0.1f, _shrinkDuration), 0f, 1f);
			CurrentRadius = Mathf.Lerp(_shrinkStartRadius, NextRadius, t);
			CenterXz = _shrinkStartCenter.Lerp(NextCenterXz, t);
			UpdateRingTransform();

			if (t >= 1f)
			{
				IsShrinking = false;
				CurrentRadius = NextRadius;
				CenterXz = NextCenterXz;
				UpdateRingTransform();
				if (_phaseIndex < Phases.Length)
					PrepareNextZone(_phaseIndex);
				else
					HasNextZone = false;
				PhaseChanged?.Invoke(CurrentCircle, false);
			}
		}
		else if (_phaseIndex < Phases.Length)
		{
			_phaseTimer -= dt;
			if (_phaseTimer <= 0f)
			{
				PhaseCfg cfg = Phases[_phaseIndex];
				if (!HasNextZone) PrepareNextZone(_phaseIndex);
				_shrinkStartRadius = CurrentRadius;
				_shrinkStartCenter = CenterXz;
				_shrinkDuration = cfg.ShrinkSec;
				_shrinkElapsed = 0f;
				DamagePerSecond = cfg.Dps;
				_phaseTimer = cfg.WaitSec;
				IsShrinking = true;
				_phaseIndex++;
				CurrentCircle = _phaseIndex;
				PhaseChanged?.Invoke(CurrentCircle, true);
			}
		}

		_damageTickTimer += dt;
		if (_damageTickTimer >= 1.0f)
		{
			_damageTickTimer -= 1.0f;
			ApplyZoneDamage();
		}
	}

	public bool IsOutside(Vector3 pos)
	{
		return new Vector2(pos.X - CenterXz.X, pos.Z - CenterXz.Y).Length() > CurrentRadius;
	}

	public float GetTimeRemaining()
	{
		return IsShrinking
			? MathF.Max(0f, _shrinkDuration - _shrinkElapsed)
			: MathF.Max(0f, _phaseTimer);
	}

	private void PrepareNextZone(int idx)
	{
		if (idx < 0 || idx >= Phases.Length)
		{
			HasNextZone = false;
			return;
		}
		PhaseCfg cfg = Phases[idx];
		NextRadius = MathF.Max(cfg.MinRadius, InitialRadius * cfg.Ratio);
		NextRadius = MathF.Min(NextRadius, CurrentRadius * 0.92f);

		float maxShift = MathF.Max(0f, CurrentRadius - NextRadius) * 0.82f;
		float ang = (float)(_rng.NextDouble() * Math.PI * 2.0);
		float dist = MathF.Sqrt((float)_rng.NextDouble()) * maxShift;
		Vector2 cand = CenterXz + new Vector2(MathF.Cos(ang), MathF.Sin(ang)) * dist;

		float limit = MathF.Max(10f, MapHalfExtent - MathF.Min(NextRadius * 0.35f, MapHalfExtent * 0.45f));
		cand.X = Mathf.Clamp(cand.X, -limit, limit);
		cand.Y = Mathf.Clamp(cand.Y, -limit, limit);

		NextCenterXz = cand;
		HasNextZone = true;
	}

	private void ApplyZoneDamage()
	{
		if (_targetsProvider == null) return;
		IReadOnlyList<IHybridCombatTarget> targets = _targetsProvider();
		for (int i = 0; i < targets.Count; i++)
		{
			IHybridCombatTarget t = targets[i];
			if (t == null || !t.IsAlive || t.IsMonster) continue;
			if (IsOutside(t.WorldPosition))
				t.ReceiveTrueDamage(DamagePerSecond, "Vòng Bo");
		}
	}

	private void BuildRingVisual()
	{
		_ringMesh = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		_ringMesh.Mesh = new CylinderMesh
		{
			TopRadius = 1f,
			BottomRadius = 1f,
			Height = 22f,
			RadialSegments = 64,
			CapTop = false,
			CapBottom = false
		};
		_ringMesh.MaterialOverride = new StandardMaterial3D
		{
			Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			CullMode = BaseMaterial3D.CullModeEnum.Disabled,
			BlendMode = BaseMaterial3D.BlendModeEnum.Add,
			AlbedoColor = new Color(0.55f, 0.32f, 0.98f, 0.22f)
		};
		AddChild(_ringMesh);
		UpdateRingTransform();
	}

	private void UpdateRingTransform()
	{
		if (_ringMesh == null || !IsInstanceValid(_ringMesh)) return;
		_ringMesh.Position = new Vector3(CenterXz.X, 11f, CenterXz.Y);
		_ringMesh.Scale = new Vector3(CurrentRadius, 1f, CurrentRadius);
	}
}
