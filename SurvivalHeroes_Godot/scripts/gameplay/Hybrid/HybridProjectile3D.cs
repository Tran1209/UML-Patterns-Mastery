using System;
using System.Collections.Generic;
using Godot;

namespace Godot3DArena.Gameplay.Hybrid;

/// <summary>
/// Dan bay & Vong ky nang AoE 3D toi uu (chi dung Unshaded Material, khong cast shadow/OmniLight).
/// Kiem tra va cham truc tiep voi danh sach IHybridCombatTarget cua HybridMatchDirector (khong phu thuoc Physics Layer cu).
/// </summary>
public partial class HybridProjectile3D : Node3D
{
	private Func<IReadOnlyList<IHybridCombatTarget>> _targetsProvider;
	private Func<IReadOnlyList<HybridDestructibleProp>> _propsProvider;
	private Func<ulong, HybridDestructibleProp> _propByColliderLookup;
	private IHybridCombatTarget _attacker;
	private int _attackerTeam = -1;
	private Vector3 _velocity = Vector3.Zero;
	private float _maxLifetime = 1.2f;
	private float _damage = 50f;
	private bool _isMagic;
	private bool _isPiercing;
	private bool _isAoePulse;
	private float _aoeRadius = 3.2f;
	private float _aoeDelay;
	private float _pctPen;
	private bool _applyAntiHeal;
	private float _slowPct;
	private bool _isSkillHit;
	private bool _firedFromBush;
	private float _hitRadius = 0.85f;
	private bool _firstBoltStep = true;

	private float _age;
	private bool _aoeTriggered;
	private readonly HashSet<int> _hitIds = new();
	private MeshInstance3D _meshInst;
	private StandardMaterial3D _meshMat;

	public void SetupBolt(
		Func<IReadOnlyList<IHybridCombatTarget>> targetsProvider,
		IHybridCombatTarget attacker,
		int teamId,
		Vector3 dir,
		float speed,
		float rangeDist,
		float dmg,
		bool isMagic,
		Color color,
		bool piercing = false,
		float pctPen = 0f,
		bool applyAntiHeal = false,
		float slowPct = 0f,
		bool isSkillHit = false,
		Func<IReadOnlyList<HybridDestructibleProp>> propsProvider = null,
		Func<ulong, HybridDestructibleProp> propByColliderLookup = null)
	{
		_targetsProvider = targetsProvider;
		_propsProvider = propsProvider;
		_propByColliderLookup = propByColliderLookup;
		_attacker = attacker;
		_attackerTeam = teamId;
		Vector3 flat = new Vector3(dir.X, 0f, dir.Z).Normalized();
		if (flat.LengthSquared() < 0.001f) flat = Vector3.Forward;
		_velocity = flat * speed;
		_maxLifetime = Mathf.Clamp(rangeDist / Mathf.Max(1f, speed), 0.14f, 2.6f);
		_damage = dmg;
		_isMagic = isMagic;
		_isPiercing = piercing;
		_isAoePulse = false;
		_pctPen = pctPen;
		_applyAntiHeal = applyAntiHeal;
		_slowPct = slowPct;
		_isSkillHit = isSkillHit;
		_firedFromBush = attacker != null && (attacker.IsInBush || attacker.HasActiveStealth);
		_hitRadius = piercing ? 1.05f : 0.85f;
		_firstBoltStep = true;
		BuildBoltMesh(color, piercing);
	}

	public void SetupAoe(
		Func<IReadOnlyList<IHybridCombatTarget>> targetsProvider,
		IHybridCombatTarget attacker,
		int teamId,
		float radius,
		float delay,
		float dmg,
		bool isMagic,
		Color color,
		float slowPct = 0f,
		float pctPen = 0f,
		bool applyAntiHeal = false,
		bool isSkillHit = true,
		Func<IReadOnlyList<HybridDestructibleProp>> propsProvider = null)
	{
		_targetsProvider = targetsProvider;
		_propsProvider = propsProvider;
		_attacker = attacker;
		_attackerTeam = teamId;
		_aoeRadius = radius;
		_aoeDelay = delay;
		_maxLifetime = delay + 0.36f;
		_damage = dmg;
		_isMagic = isMagic;
		_isAoePulse = true;
		_slowPct = slowPct;
		_pctPen = pctPen;
		_applyAntiHeal = applyAntiHeal;
		_isSkillHit = isSkillHit;
		_firedFromBush = attacker != null && (attacker.IsInBush || attacker.HasActiveStealth);
		BuildAoeMesh(radius, color);
	}

	public override void _PhysicsProcess(double delta)
	{
		float dt = (float)delta;
		_age += dt;

		if (_isAoePulse)
		{
			if (!_aoeTriggered && _age >= _aoeDelay)
			{
				_aoeTriggered = true;
				TriggerAoeDamage();
			}
			if (_meshInst != null && IsInstanceValid(_meshInst))
			{
				float t = Mathf.Clamp(_age / Mathf.Max(0.01f, _maxLifetime), 0f, 1f);
				float s = Mathf.Lerp(0.35f, 1.0f, Mathf.Clamp(_age / Mathf.Max(0.05f, _aoeDelay + 0.05f), 0f, 1f));
				_meshInst.Scale = new Vector3(s, 1f, s);
				if (_meshMat != null)
				{
					Color c = _meshMat.AlbedoColor;
					c.A = Mathf.Lerp(0.55f, 0f, t);
					_meshMat.AlbedoColor = c;
				}
			}
		}
		else
		{
			Vector3 prevPos = GlobalPosition;
			Vector3 nextPos = prevPos + _velocity * dt;

			// Trong khung dau tien, kiem tra luon tu vi tri nguoi ban de khong bi lot khi dung sat ruong/thung
			Vector3 segStart = prevPos;
			if (_firstBoltStep && _attacker != null && _attacker.IsAlive)
			{
				Vector3 ap = _attacker.WorldPosition;
				segStart = new Vector3(ap.X, prevPos.Y, ap.Z);
			}
			_firstBoltStep = false;

			// 1. Kiem tra trung tuong/quai va prop pha huy theo doan thang segStart -> nextPos
			if (CheckBoltTargetHits(segStart, nextPos))
				return;

			// 2. Kiem tra tuong chan dan (StaticBody3D tren Map720); neu la prop pha huy thi danh trung prop do
			if (CheckWallOrPropCollision(segStart, nextPos))
				return;

			GlobalPosition = nextPos;
		}

		if (_age >= _maxLifetime)
			QueueFree();
	}

	private bool CheckWallOrPropCollision(Vector3 fromPos, Vector3 toPos)
	{
		World3D w3d = GetWorld3D();
		if (w3d == null) return false;
		var q = PhysicsRayQueryParameters3D.Create(fromPos, toPos);
		q.CollideWithAreas = false;
		q.CollideWithBodies = true;
		q.HitFromInside = true;
		Godot.Collections.Dictionary hit = w3d.DirectSpaceState.IntersectRay(q);
		if (hit.Count == 0) return false;

		if (hit.TryGetValue("collider", out Variant colVar) && colVar.AsGodotObject() is StaticBody3D body)
		{
			HybridDestructibleProp prop = _propByColliderLookup?.Invoke(body.GetInstanceId());
			if (prop != null && prop.IsAlive)
			{
				if (!_hitIds.Contains(prop.FighterId))
				{
					_hitIds.Add(prop.FighterId);
					IHybridCombatTarget validAttacker = _attacker != null && _attacker.IsAlive ? _attacker : null;
					prop.ReceiveDamage(_damage, _isMagic, validAttacker, _pctPen, _applyAntiHeal, _slowPct, _isSkillHit);
				}
				if (!_isPiercing)
				{
					QueueFree();
					return true;
				}
				return false;
			}
			QueueFree();
			return true;
		}
		return false;
	}

	private bool CheckBoltTargetHits(Vector3 segStart, Vector3 segEnd)
	{
		IHybridCombatTarget validAttacker = _attacker != null && _attacker.IsAlive ? _attacker : null;
		Vector2 aXz = new(segStart.X, segStart.Z);
		Vector2 bXz = new(segEnd.X, segEnd.Z);

		if (_targetsProvider != null)
		{
			IReadOnlyList<IHybridCombatTarget> targets = _targetsProvider();
			for (int i = 0; i < targets.Count; i++)
			{
				IHybridCombatTarget t = targets[i];
				if (t == null || !t.IsAlive || t == _attacker) continue;
				if (_attackerTeam != -1 && t.TeamId == _attackerTeam) continue;
				if (_hitIds.Contains(t.FighterId)) continue;

				Vector3 tp = t.WorldPosition;
				float dist = SegmentDistanceToPoint(aXz, bXz, new Vector2(tp.X, tp.Z));
				if (dist <= _hitRadius)
				{
					_hitIds.Add(t.FighterId);
					t.ReceiveDamage(_damage, _isMagic, validAttacker, _pctPen, _applyAntiHeal, _slowPct, _isSkillHit, _firedFromBush);
					if (!_isPiercing)
					{
						QueueFree();
						return true;
					}
				}
			}
		}

		if (_propsProvider != null)
		{
			IReadOnlyList<HybridDestructibleProp> props = _propsProvider();
			for (int i = 0; i < props.Count; i++)
			{
				HybridDestructibleProp p = props[i];
				if (p == null || !p.IsAlive) continue;
				if (_hitIds.Contains(p.FighterId)) continue;

				Vector3 pp = p.WorldPosition;
				float r = MathF.Max(_hitRadius, p.HitRadius);
				if (SegmentDistanceToPoint(aXz, bXz, new Vector2(pp.X, pp.Z)) <= r)
				{
					_hitIds.Add(p.FighterId);
					p.ReceiveDamage(_damage, _isMagic, validAttacker, _pctPen, _applyAntiHeal, _slowPct, _isSkillHit);
					if (!_isPiercing)
					{
						QueueFree();
						return true;
					}
				}
			}
		}

		return false;
	}

	private void TriggerAoeDamage()
	{
		IHybridCombatTarget validAttacker = _attacker != null && _attacker.IsAlive ? _attacker : null;
		Vector2 pXz = new(GlobalPosition.X, GlobalPosition.Z);

		if (_targetsProvider != null)
		{
			IReadOnlyList<IHybridCombatTarget> targets = _targetsProvider();
			for (int i = 0; i < targets.Count; i++)
			{
				IHybridCombatTarget t = targets[i];
				if (t == null || !t.IsAlive || t == _attacker) continue;
				if (_attackerTeam != -1 && t.TeamId == _attackerTeam) continue;

				Vector3 tp = t.WorldPosition;
				if (pXz.DistanceTo(new Vector2(tp.X, tp.Z)) <= _aoeRadius)
				{
					t.ReceiveDamage(_damage, _isMagic, validAttacker, _pctPen, _applyAntiHeal, _slowPct, _isSkillHit, _firedFromBush);
				}
			}
		}

		if (_propsProvider != null)
		{
			IReadOnlyList<HybridDestructibleProp> props = _propsProvider();
			for (int i = 0; i < props.Count; i++)
			{
				HybridDestructibleProp p = props[i];
				if (p == null || !p.IsAlive) continue;

				Vector3 pp = p.WorldPosition;
				if (pXz.DistanceTo(new Vector2(pp.X, pp.Z)) <= _aoeRadius + p.HitRadius * 0.45f)
				{
					p.ReceiveDamage(_damage, _isMagic, validAttacker, _pctPen, _applyAntiHeal, _slowPct, _isSkillHit);
				}
			}
		}
	}

	private static float SegmentDistanceToPoint(Vector2 a, Vector2 b, Vector2 p)
	{
		Vector2 ab = b - a;
		float lenSq = ab.LengthSquared();
		if (lenSq < 0.00001f) return a.DistanceTo(p);
		float t = Mathf.Clamp((p - a).Dot(ab) / lenSq, 0f, 1f);
		return (a + ab * t).DistanceTo(p);
	}

	private void BuildBoltMesh(Color color, bool big)
	{
		_meshInst = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		var sph = new SphereMesh { Radius = big ? 0.34f : 0.22f, Height = (big ? 0.34f : 0.22f) * 2f };
		_meshInst.Mesh = sph;
		_meshMat = new StandardMaterial3D
		{
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			AlbedoColor = color
		};
		_meshInst.MaterialOverride = _meshMat;
		AddChild(_meshInst);
	}

	private void BuildAoeMesh(float radius, Color color)
	{
		_meshInst = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		var cyl = new CylinderMesh { TopRadius = radius, BottomRadius = radius, Height = 0.14f, RadialSegments = 28 };
		_meshInst.Mesh = cyl;
		_meshMat = new StandardMaterial3D
		{
			Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BlendMode = BaseMaterial3D.BlendModeEnum.Add,
			AlbedoColor = new Color(color.R, color.G, color.B, 0.45f)
		};
		_meshInst.MaterialOverride = _meshMat;
		_meshInst.Position = new Vector3(0f, 0.12f, 0f);
		AddChild(_meshInst);
	}
}
