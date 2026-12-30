using System;
using System.Collections.Generic;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Core.Hybrid;

namespace Godot3DArena.Gameplay.Hybrid;

/// <summary>
/// Nhan vat 3D dung cho AI Hero Bot (dich + dong doi Duo/Squad) va Quai Rung tren Map 720.
/// Tu dong di chuyen, chay bo 15 m/s, nhat ruong/thinh/hom xac, nang cap trang bi va tung 3 ky nang Class.
/// </summary>
public partial class HybridCombatant3D : CharacterBody3D, IHybridCombatTarget
{
	public const float BaseWalkSpeedMps = 7.6f;
	public const float BaseSprintSpeedMps = 15.0f;
	public const float BaseMoveStat = 330f;
	public const float MoveSpeedTo3D = BaseWalkSpeedMps / BaseMoveStat;
	public const float SprintMultiplier = BaseSprintSpeedMps / BaseWalkSpeedMps;

	public event Action<HybridCombatant3D, IHybridCombatTarget, string> Died;

	public int FighterId { get; set; }
	public int TeamId { get; set; }
	public string DisplayName { get; set; } = "Chiến Binh";
	public bool IsMonster { get; set; }
	public bool IsBoss { get; private set; }
	public MonsterSpawnDefinition MonsterDef { get; private set; }
	public bool HasCustom3DModel { get; private set; }
	public HeroClassType HeroClass { get; set; } = HeroClassType.Warrior;
	public bool IsAlive => !IsDead;
	public bool IsDead { get; private set; }
	public bool IsStealthed => _stealthTimer > 0f || _inBush;
	public bool IsInBush => _inBush;
	public int BushPatchId => _bushPatchId;
	public bool HasActiveStealth => _stealthTimer > 0f;
	public float CurrentHp { get; private set; } = 600f;
	public float MaxHp { get; private set; } = 600f;
	public float Shield { get; private set; }
	public Vector3 WorldPosition => GlobalPosition;
	public HybridInventory Inventory { get; private set; }

	public int Kills { get; set; }
	public int KillStreak { get; set; }
	public int DamageDealt { get; set; }
	public int HealingDone { get; set; }
	public Vector3 HomePosition { get; set; }

	private HybridMatchDirector _director;
	private float _attackCdLeft;
	private readonly float[] _skillCds = new float[3];
	private float _antiHealTimer;
	private float _slowTimer;
	private float _slowFactor;
	private float _stealthTimer;
	private bool _inBush;
	private int _bushPatchId;
	private bool _visibleToLocalPlayer = true;
	private float _stasisCd;
	private float _reviveCd;
	private float _magicBarrierCd;
	private float _sunfireTick;
	private float _sprintBonusTimer;
	private float _aiThinkTimer;
	private Vector3 _aiWanderTarget;
	private Vector3 _facingDir = Vector3.Forward;
	private int _healCharges = 2;

	private Node3D _visualPivot;
	private Node3D _monsterModelHolder;
	private float _monsterBaseY;
	private float _monsterAnimPhase;
	private float _monsterAttackLunge;
	private bool _monsterIsFloating;
	private StandardMaterial3D _bodyMat;
	private StandardMaterial3D _visorMat;
	private StandardMaterial3D _weaponMat;
	private MeshInstance3D _auraRing;
	private Label3D _overheadLabel;
	private MeshInstance3D _hpBar3d;
	private MeshInstance3D _shieldBar3d;
	private readonly Random _rng = new();
	private string _lastOverheadText;
	private float _lastHpScale = -1f;
	private float _lastShieldScale = -1f;
	private int _lastStealthAlphaState = -1;
	private int _distantPhysicsSkip;

	public void Initialize(HybridMatchDirector director, int fighterId, int teamId, string name, HeroClassType heroClass, bool isMonster, Vector3 spawnPos)
	{
		_director = director;
		FighterId = fighterId;
		TeamId = teamId;
		DisplayName = name;
		HeroClass = heroClass;
		IsMonster = isMonster;
		IsBoss = false;
		MonsterDef = null;
		HomePosition = spawnPos;
		_aiWanderTarget = spawnPos;
		Position = spawnPos;

		Inventory = new HybridInventory(fighterId, teamId, heroClass, false);
		Inventory.StatsRecalculated += OnStatsRecalculated;
		Inventory.EquipmentChanged += OnEquipmentChanged;
		if (!isMonster)
			Inventory.AddGold(500);
	}

	public void InitializeMonster(HybridMatchDirector director, int fighterId, MonsterSpawnDefinition def, Vector3 spawnPos)
	{
		Initialize(director, fighterId, 99, def?.DisplayName ?? "Quái Rừng", HeroClassType.Warrior, true, spawnPos);
		MonsterDef = def;
		IsBoss = def?.IsBoss ?? false;
		_monsterAnimPhase = (float)(_rng.NextDouble() * Math.PI * 2.0);
	}

	public override void _Ready()
	{
		FloorMaxAngle = Mathf.DegToRad(50f);
		FloorSnapLength = 0.4f;
		CollisionLayer = 0;
		CollisionMask = 1; // Chi va cham mat dat & tuong Map720 (Layer 1)

		var col = new CollisionShape3D();
		float colRadius = IsMonster ? (MonsterDef?.ColliderRadius ?? 0.68f) : 0.48f;
		float colHeight = IsMonster ? MathF.Max(1.65f, MathF.Min(3.4f, MonsterDef?.TargetHeight ?? 2.0f)) : 1.75f;
		var cap = new CapsuleShape3D
		{
			Radius = colRadius,
			Height = colHeight
		};
		col.Shape = cap;
		col.Position = new Vector3(0f, cap.Height * 0.5f, 0f);
		AddChild(col);

		Build3DVisuals();

		if (IsMonster)
		{
			MaxHp = MonsterDef?.MaxHp ?? 820f;
			CurrentHp = MaxHp;
		}
		else
		{
			MaxHp = Inventory.GetStat("MAX_HP", 600f);
			CurrentHp = MaxHp;
		}
		_bushPatchId = IsMonster || _director == null ? 0 : _director.GetBushPatchId(GlobalPosition);
		_inBush = _bushPatchId > 0;
		UpdateVisibilityForLocalPlayer(0f);
		UpdateOverheadUi();
	}

	public override void _PhysicsProcess(double delta)
	{
		if (IsDead || _director == null) return;
		float dt = (float)delta;

		// Giam tan suat physics/AI cho bot & quai o rat xa (>75m ngoai man hinh) xuong 20Hz
		if (GlobalPosition.DistanceSquaredTo(_director.WorldPosition) > 75f * 75f)
		{
			_distantPhysicsSkip = (_distantPhysicsSkip + 1) % 3;
			if (_distantPhysicsSkip != 0)
				return;
			dt *= 3f;
		}
		else
		{
			_distantPhysicsSkip = 0;
		}

		TickTimersAndPassives(dt);

		bool wantsSprint = false;
		Vector3 moveDir = ProcessAi(dt, out wantsSprint);

		float spdStat = IsMonster ? 235f : Inventory.GetStat("MOVE_SPEED", BaseMoveStat);
		if (!IsMonster && Inventory.HasPassive("passive_sprint_boost") && _sprintBonusTimer > 0f)
			spdStat *= 1.12f;
		if (_stealthTimer > 0f)
			spdStat *= 1.25f;
		if (_slowTimer > 0f)
			spdStat *= (1f - _slowFactor);

		float worldSpd = spdStat * MoveSpeedTo3D;
		if (wantsSprint && !IsMonster && _slowTimer <= 0f)
			worldSpd *= SprintMultiplier;

		float vy = IsOnFloor() ? -0.5f : MathF.Max(-28f, Velocity.Y - 32f * dt);
		Velocity = new Vector3(moveDir.X * worldSpd, vy, moveDir.Z * worldSpd);
		MoveAndSlide();

		float limit = _director.MapHalfExtent - 6f;
		Vector3 gp = GlobalPosition;
		gp.X = Mathf.Clamp(gp.X, -limit, limit);
		gp.Z = Mathf.Clamp(gp.Z, -limit, limit);
		if (gp.Y < -2f) gp.Y = 0.05f;
		GlobalPosition = gp;

		if (_visualPivot != null && IsInstanceValid(_visualPivot) && _facingDir.LengthSquared() > 0.001f)
		{
			float yaw = Mathf.Atan2(_facingDir.X, _facingDir.Z);
			_visualPivot.Rotation = new Vector3(0f, Mathf.LerpAngle(_visualPivot.Rotation.Y, yaw, Mathf.Clamp(dt * 14f, 0f, 1f)), 0f);
		}

		if (IsMonster && _monsterModelHolder != null && IsInstanceValid(_monsterModelHolder))
		{
			bool moving = moveDir.LengthSquared() > 0.02f;
			_monsterAnimPhase += dt * (moving ? 9.0f : (_monsterIsFloating ? 2.6f : 2.1f));
			if (_monsterAttackLunge > 0f)
				_monsterAttackLunge = MathF.Max(0f, _monsterAttackLunge - dt * 4.5f);

			float bob = moving
				? MathF.Abs(MathF.Sin(_monsterAnimPhase)) * (IsBoss ? 0.14f : 0.10f)
				: MathF.Sin(_monsterAnimPhase) * (_monsterIsFloating ? 0.14f : 0.035f);
			float lungeZ = MathF.Sin(_monsterAttackLunge * MathF.PI) * (IsBoss ? 0.55f : 0.35f);
			_monsterModelHolder.Position = new Vector3(0f, _monsterBaseY + bob, lungeZ);
		}

		UpdateOverheadUi();
	}

	private void TickTimersAndPassives(float dt)
	{
		Inventory?.Tick(dt);
		_attackCdLeft = MathF.Max(0f, _attackCdLeft - dt);
		for (int i = 0; i < 3; i++)
			_skillCds[i] = MathF.Max(0f, _skillCds[i] - dt);

		_antiHealTimer = MathF.Max(0f, _antiHealTimer - dt);
		_slowTimer = MathF.Max(0f, _slowTimer - dt);
		if (_slowTimer <= 0f) _slowFactor = 0f;
		_stealthTimer = MathF.Max(0f, _stealthTimer - dt);
		_stasisCd = MathF.Max(0f, _stasisCd - dt);
		_reviveCd = MathF.Max(0f, _reviveCd - dt);
		_sprintBonusTimer = MathF.Max(0f, _sprintBonusTimer - dt);

		_bushPatchId = IsMonster ? 0 : _director.GetBushPatchId(GlobalPosition);
		_inBush = _bushPatchId > 0;

		if (!IsMonster && Inventory.HasPassive("passive_magic_barrier"))
		{
			_magicBarrierCd -= dt;
			if (_magicBarrierCd <= 0f)
			{
				_magicBarrierCd = 12f;
				Shield = MathF.Max(Shield, 260f);
			}
		}

		if (!IsMonster && Inventory.HasPassive("passive_sunfire_aura"))
		{
			_sunfireTick += dt;
			if (_sunfireTick >= 1.0f)
			{
				_sunfireTick -= 1.0f;
				IReadOnlyList<IHybridCombatTarget> all = _director.GetAllTargets();
				for (int i = 0; i < all.Count; i++)
				{
					IHybridCombatTarget t = all[i];
					if (t == null || t == this || !t.IsAlive || t.TeamId == TeamId) continue;
					if (GlobalPosition.DistanceTo(t.WorldPosition) <= 4.2f)
						t.ReceiveDamage(48f, true, this, 0f, false, 0f, false, _inBush);
				}
			}
		}

		UpdateVisibilityForLocalPlayer(dt);
	}

	private void UpdateVisibilityForLocalPlayer(float dt)
	{
		CombatantVisibilityMode mode = _director != null
			? _director.GetVisibilityForLocalPlayer(this)
			: CombatantVisibilityMode.VisibleSolid;

		_visibleToLocalPlayer = mode != CombatantVisibilityMode.Hidden;

		if (_visualPivot != null && IsInstanceValid(_visualPivot))
			_visualPivot.Visible = _visibleToLocalPlayer;

		if (_auraRing != null && IsInstanceValid(_auraRing))
		{
			bool showAura = _visibleToLocalPlayer &&
				(IsBoss || (!IsMonster && (Inventory.HasPassive("passive_sunfire_aura") || Inventory.HasPassive("passive_team_aegis"))));
			_auraRing.Visible = showAura;
			if (showAura) _auraRing.RotateY(dt * (IsBoss ? 1.1f : 1.8f));
		}

		if (_visibleToLocalPlayer)
		{
			bool semi = mode == CombatantVisibilityMode.SemiTransparent;
			int stealthState = semi ? 1 : 0;
			if (stealthState != _lastStealthAlphaState)
			{
				_lastStealthAlphaState = stealthState;
				ApplyMaterialStealthAlpha(_bodyMat, semi);
				ApplyMaterialStealthAlpha(_visorMat, semi);
				ApplyMaterialStealthAlpha(_weaponMat, semi);
			}
		}
	}

	private static void ApplyMaterialStealthAlpha(StandardMaterial3D mat, bool semiTransparent)
	{
		if (mat == null) return;
		mat.Transparency = semiTransparent
			? BaseMaterial3D.TransparencyEnum.Alpha
			: BaseMaterial3D.TransparencyEnum.Disabled;
		Color c = mat.AlbedoColor;
		c.A = semiTransparent ? 0.42f : 1.0f;
		mat.AlbedoColor = c;
	}

	private Vector3 ProcessAi(float dt, out bool wantsSprint)
	{
		wantsSprint = false;

		if (IsMonster)
		{
			float aggroRange = IsBoss ? 13.5f : 9.5f;
			float leashRange = IsBoss ? 22.0f : 16.0f;
			IHybridCombatTarget target = _director.FindNearestEnemy(this, aggroRange);
			if (target != null && HomePosition.DistanceTo(GlobalPosition) < leashRange)
			{
				Vector3 diff = target.WorldPosition - GlobalPosition;
				diff.Y = 0f;
				float stopDist = MathF.Max(2.1f, GetAttackRange() * 0.88f);
				if (diff.Length() > stopDist)
				{
					_facingDir = diff.Normalized();
					return _facingDir;
				}
				if (diff.LengthSquared() > 0.001f)
					_facingDir = diff.Normalized();
				PerformBasicAttack();
				return Vector3.Zero;
			}
			if (GlobalPosition.DistanceTo(HomePosition) > 1.2f)
			{
				Vector3 back = HomePosition - GlobalPosition;
				back.Y = 0f;
				CurrentHp = MathF.Min(MaxHp, CurrentHp + dt * (IsBoss ? 95f : 45f));
				_facingDir = back.Normalized();
				return _facingDir;
			}
			return Vector3.Zero;
		}

		_aiThinkTimer -= dt;
		if (_aiThinkTimer <= 0f)
		{
			_aiThinkTimer = 0.75f;
			AiSpendGoldAndLootNearby();
		}

		// Tu dung hoi mau khi nguy cap
		if ((CurrentHp / MathF.Max(1f, MaxHp)) < 0.45f && _healCharges > 0)
		{
			_healCharges--;
			HealTarget(240f);
		}

		// 1. Chay bo ve tam vong bo ke tiep (sprint 15 m/s)
		HybridSafeZone3D zone = _director.SafeZone;
		if (zone != null)
		{
			Vector2 posXz = new(GlobalPosition.X, GlobalPosition.Z);
			Vector2 safeCenter = zone.HasNextZone ? zone.NextCenterXz : zone.CenterXz;
			float safeR = zone.HasNextZone ? zone.NextRadius : zone.CurrentRadius;
			if (posXz.DistanceTo(zone.CenterXz) > zone.CurrentRadius * 0.88f ||
				(zone.IsShrinking && posXz.DistanceTo(safeCenter) > safeR * 0.90f))
			{
				Vector3 toSafe = new(safeCenter.X - GlobalPosition.X, 0f, safeCenter.Y - GlobalPosition.Z);
				if (toSafe.LengthSquared() > 1f)
				{
					_facingDir = toSafe.Normalized();
					wantsSprint = true;
					return _facingDir;
				}
			}
		}

		// 2. Giao tranh voi ke dich gan
		IHybridCombatTarget enemy = _director.FindNearestEnemy(this, 18.0f);
		if (enemy != null)
		{
			Vector3 diff = enemy.WorldPosition - GlobalPosition;
			diff.Y = 0f;
			float dist = diff.Length();
			if (dist > 0.05f) _facingDir = diff.Normalized();

			float idealRange = GetAttackRange() * 0.84f;
			if (dist <= idealRange + 2.8f)
			{
				int[] order = { 2, 0, 1 };
				foreach (int slot in order)
				{
					if (_skillCds[slot] <= 0f)
					{
						CastClassSkill(slot);
						break;
					}
				}
			}
			if (dist <= idealRange + 0.8f)
			{
				PerformBasicAttack();
				if (idealRange > 6.5f && dist < 4.5f)
					return -_facingDir; // Tha dieu lui lai cho Phap Su / Xa Thu
				return Vector3.Zero;
			}
			return _facingDir;
		}

		// 3. Dong doi Duo/Squad bam theo Player neu cach qua xa
		if (TeamId == _director.TeamId && _director.IsAlive)
		{
			Vector3 toLeader = _director.WorldPosition - GlobalPosition;
			toLeader.Y = 0f;
			float dLeader = toLeader.Length();
			if (dLeader > 22f)
			{
				_facingDir = toLeader.Normalized();
				wantsSprint = dLeader > 26f;
				return _facingDir;
			}
		}

		// 4. Tim Do Roi / Hom Thinh / Hom Xac gan nhat
		HybridLootContainer3D bestLoot = _director.FindNearestLoot(GlobalPosition, 65f);
		if (bestLoot != null)
		{
			Vector3 toLoot = bestLoot.GlobalPosition - GlobalPosition;
			toLoot.Y = 0f;
			float dLoot = toLoot.Length();
			if (dLoot > 1.5f)
			{
				_facingDir = toLoot.Normalized();
				wantsSprint = dLoot > 18f;
				return _facingDir;
			}
		}

		// 4B. Tim Ruong / Thung Go chua dap gan nhat de danh vo lay do
		HybridDestructibleProp bestProp = _director.FindNearestDestructibleProp(GlobalPosition, 48f);
		if (bestProp != null && bestProp.IsAlive)
		{
			Vector3 toProp = bestProp.WorldPosition - GlobalPosition;
			toProp.Y = 0f;
			float dProp = toProp.Length();
			if (dProp > 0.05f) _facingDir = toProp.Normalized();
			float smashRange = MathF.Min(GetAttackRange() * 0.85f, 7.5f);
			if (dProp <= smashRange + bestProp.HitRadius)
			{
				PerformBasicAttack();
				return Vector3.Zero;
			}
			wantsSprint = dProp > 16f;
			return _facingDir;
		}

		// 5. Tuan tra trong vong bo
		if (GlobalPosition.DistanceTo(_aiWanderTarget) < 5.0f)
		{
			Vector2 c = zone != null && zone.HasNextZone ? zone.NextCenterXz : (zone?.CenterXz ?? Vector2.Zero);
			float r = (zone != null && zone.HasNextZone ? zone.NextRadius : (zone?.CurrentRadius ?? 220f)) * 0.78f;
			float ang = (float)(_rng.NextDouble() * Math.PI * 2.0);
			float rad = MathF.Sqrt((float)_rng.NextDouble()) * MathF.Max(14f, r);
			float lim = _director.MapHalfExtent - 14f;
			_aiWanderTarget = new Vector3(
				Mathf.Clamp(c.X + MathF.Cos(ang) * rad, -lim, lim),
				0f,
				Mathf.Clamp(c.Y + MathF.Sin(ang) * rad, -lim, lim));
		}

		Vector3 dirW = _aiWanderTarget - GlobalPosition;
		dirW.Y = 0f;
		if (dirW.LengthSquared() > 0.25f)
		{
			_facingDir = dirW.Normalized();
			wantsSprint = dirW.Length() > 22f;
			return _facingDir;
		}
		return Vector3.Zero;
	}

	private void AiSpendGoldAndLootNearby()
	{
		HybridLootContainer3D nearby = _director.FindNearestLoot(GlobalPosition, 3.0f);
		if (nearby != null && IsInstanceValid(nearby))
		{
			var autoRes = nearby.AutoLootFor(Inventory, true);
			if (autoRes.ConsumablesGained.Count > 0) _healCharges = Math.Min(5, _healCharges + autoRes.ConsumablesGained.Count);
			if (IsInstanceValid(nearby))
			{
				for (int i = nearby.LootItems.Count - 1; i >= 0; i--)
				{
					if (i >= nearby.LootItems.Count) break;
					HybridItemInstance inst = nearby.LootItems[i];
					if (nearby.IsRecommendedUpgrade(inst, Inventory))
						nearby.SwapItem(inst.Uid, Inventory);
				}
				if (IsInstanceValid(nearby))
					nearby.SalvageAllInferior(Inventory);
			}
		}

		foreach (string cat in HybridItemDatabase.SlotOrder)
		{
			if (Inventory.Equipped[cat] == null && Inventory.Gold >= 400)
				Inventory.BuyBaseItem(cat);
			HybridItemInstance inst = Inventory.Equipped[cat];
			if (inst != null)
			{
				HybridItemDefinition d = inst.GetData();
				if (d != null && d.UpgradeCost > 0 && Inventory.Gold >= d.UpgradeCost && d.NextTierIds.Count > 0)
				{
					string chosen = Inventory.PickSuggestedBranch(d.NextTierIds);
					Inventory.UpgradeSlot(cat, chosen);
				}
			}
		}
	}

	private float GetAttackRange()
	{
		if (IsMonster)
		{
			if (MonsterDef?.IsRanged == true) return IsBoss ? 10.5f : 8.5f;
			return IsBoss ? 3.8f : 2.6f;
		}
		return HeroClass switch
		{
			HeroClassType.Warrior => 4.4f,
			HeroClassType.Assassin => 4.2f,
			HeroClassType.Mage => 9.8f,
			HeroClassType.Archer => 10.8f,
			_ => 8.0f
		};
	}

	private void PerformBasicAttack()
	{
		if (IsDead || _attackCdLeft > 0f) return;
		_attackCdLeft = IsMonster ? (IsBoss ? 1.35f : 1.15f) : (HeroClass == HeroClassType.Assassin ? 0.58f : 0.72f);
		_stealthTimer = 0f;
		if (IsMonster) _monsterAttackLunge = 1.0f;

		bool isMagic = IsMonster
			? (MonsterDef?.IsRanged == true && MonsterDef.RegionId is 1 or 3 or 5)
			: Inventory.IsMagicProfile();
		float atk = IsMonster ? (MonsterDef?.AttackDamage ?? 46f) : Inventory.GetStat("ATTACK", 55f);
		float mp = Inventory.GetStat("MAGIC_POWER", 0f);
		float dmg = !IsMonster && isMagic ? (atk * 0.55f + mp * 0.75f) : atk;
		if (!IsMonster && _rng.NextDouble() < Inventory.GetStat("CRIT_RATE", 0f))
			dmg *= 1.75f;

		float pen = Inventory.HasPassive("passive_armor_pen_35") ? 0.35f : 0f;
		bool antiHeal = Inventory.HasPassive("passive_anti_heal_40");
		Color accent = GetAccentColor();

		float range = GetAttackRange();
		if (range <= 4.6f)
		{
			float aoeRad = IsBoss ? 3.3f : 2.3f;
			float fwdOff = IsBoss ? 2.4f : 1.8f;
			_director.SpawnAoe(this, TeamId, GlobalPosition + _facingDir * fwdOff, aoeRad, 0.02f, dmg, isMagic, accent, 0f, pen, antiHeal, false);
		}
		else
		{
			float launchY = IsBoss ? 2.0f : 1.15f;
			_director.SpawnBolt(this, TeamId, GlobalPosition + new Vector3(0f, launchY, 0f) + _facingDir * 0.9f, _facingDir, 23f, range, dmg, isMagic, accent, IsBoss, pen, antiHeal, 0f, false);
		}
	}

	private void CastClassSkill(int slotIdx)
	{
		if (IsDead || IsMonster || _skillCds[slotIdx] > 0f) return;
		float cdr = Inventory.GetStat("CDR", 0f);
		float[] baseCds = { 5.0f, 8.0f, 14.0f };
		_skillCds[slotIdx] = MathF.Max(1.4f, baseCds[slotIdx] * (1f - cdr));
		_stealthTimer = 0f;
		_sprintBonusTimer = 2.5f;

		bool isMagic = Inventory.IsMagicProfile();
		float scale = Inventory.GetStat(isMagic ? "MAGIC_POWER" : "ATTACK", 55f);
		float dmg = (slotIdx == 2 ? 175f : 85f) + scale * (slotIdx == 2 ? 2.0f : 1.25f);
		if (Inventory.HasPassive("passive_spell_burst"))
			dmg += 90f + Inventory.GetStat("MAGIC_POWER", 0f) * 0.35f;

		float pen = Inventory.HasPassive("passive_armor_pen_35") ? 0.35f : 0f;
		bool antiHeal = Inventory.HasPassive("passive_anti_heal_40");
		Color accent = GetAccentColor();

		if (slotIdx == 0)
		{
			if (HeroClass is HeroClassType.Warrior or HeroClassType.Assassin)
			{
				MoveAndCollide(new Vector3(_facingDir.X, 0f, _facingDir.Z) * 4.2f);
				_director.SpawnAoe(this, TeamId, GlobalPosition, 3.1f, 0.03f, dmg, isMagic, accent, 0f, pen, antiHeal, true);
			}
			else
			{
				_director.SpawnBolt(this, TeamId, GlobalPosition + new Vector3(0f, 1.05f, 0f) + _facingDir * 0.9f, _facingDir, 25f, 14.5f, dmg, isMagic, accent.Lightened(0.2f), true, pen, antiHeal, 0f, true);
			}
		}
		else if (slotIdx == 1)
		{
			if (HeroClass == HeroClassType.Warrior)
			{
				HealTarget(120f);
				Shield = MathF.Min(MaxHp * 0.8f, Shield + 200f);
			}
			else if (HeroClass == HeroClassType.Assassin)
			{
				_stealthTimer = 2.2f;
				MoveAndCollide(new Vector3(_facingDir.X, 0f, _facingDir.Z) * 4.5f);
			}
			else if (HeroClass == HeroClassType.Archer)
			{
				MoveAndCollide(new Vector3(-_facingDir.X, 0f, -_facingDir.Z) * 3.5f);
				Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.25f, 3.0f);
			}
			else
			{
				_director.SpawnAoe(this, TeamId, GlobalPosition, 3.8f, 0.05f, dmg, true, new Color(1.0f, 0.45f, 0.16f), 0.30f, pen, antiHeal, true);
			}
		}
		else
		{
			Vector3 dropAt = HeroClass is HeroClassType.Mage or HeroClassType.Archer
				? GlobalPosition + _facingDir * 6.5f
				: GlobalPosition;
			_director.SpawnAoe(this, TeamId, dropAt, 4.4f, 0.32f, dmg, isMagic, new Color(1.0f, 0.38f, 0.20f), 0.28f, pen, antiHeal, true);
		}
	}

	public void ReceiveTrueDamage(float rawDamage, string reason = "")
	{
		if (IsDead || rawDamage <= 0f) return;
		ApplyFinalDamage(rawDamage, null, reason, new Color(0.45f, 0.86f, 1.0f));
	}

	public void ReceiveDamage(float rawDamage, bool isMagic, IHybridCombatTarget attacker, float pctPen = 0f, bool applyAntiHeal = false, float slowPct = 0f, bool isSkill = false, bool attackerFromBush = false)
	{
		if (IsDead || rawDamage <= 0f) return;

		if (attacker != null && attacker != this && attacker.TeamId != TeamId)
			_director?.NotifyCombatHit(attacker, this, attackerFromBush);

		float totalRaw = rawDamage;
		if (attacker?.Inventory != null)
		{
			if (attacker.Inventory.HasPassive("passive_execute_slash") && (CurrentHp / MathF.Max(1f, MaxHp)) < 0.35f)
				totalRaw *= 1.25f;
			if (attacker.Inventory.HasPassive("passive_dragon_slayer"))
				totalRaw += MaxHp * 0.06f;
		}

		float def = IsMonster ? 22f : Inventory.GetStat(isMagic ? "MAGIC_RES" : "ARMOR", 22f);
		float finalDmg = HybridInventory.CalcMitigatedDamage(totalRaw, def, 0f, pctPen);
		if (!IsMonster) Inventory.RecordIncomingDamage(finalDmg, isMagic);

		if (applyAntiHeal) _antiHealTimer = 3.0f;
		if (slowPct > 0f) ApplySlow(slowPct, 2.0f);

		if (attacker != null && attacker != this && attacker.IsAlive)
		{
			if (!IsMonster && Inventory.HasPassive("passive_thorn_reflect"))
				attacker.ReceiveTrueDamage(finalDmg * 0.22f, "Phản Gai");
			if (!IsMonster && Inventory.HasPassive("passive_frost_shield"))
				attacker.ApplySlow(0.25f, 2.0f);

			if (attacker.Inventory != null)
			{
				float vamp = attacker.Inventory.GetStat("LIFESTEAL", 0f);
				if (attacker.Inventory.HasPassive("passive_vamp_frenzy"))
					vamp += isSkill ? 0.15f : 0.08f;
				if (vamp > 0f)
					attacker.HealTarget(finalDmg * vamp);
			}

			if (attacker is HybridCombatant3D botAtk) botAtk.DamageDealt += (int)finalDmg;
			if (attacker == _director) _director.RecordPlayerDamageDealt((int)finalDmg, isSkill);
		}

		Color col = isMagic ? new Color(0.78f, 0.48f, 1.0f) : new Color(1.0f, 0.74f, 0.26f);
		ApplyFinalDamage(finalDmg, attacker, "", col);
	}

	private void ApplyFinalDamage(float dmg, IHybridCombatTarget killer, string tag, Color color)
	{
		float rem = dmg;
		if (Shield > 0f)
		{
			float abs = MathF.Min(Shield, rem);
			Shield -= abs;
			rem -= abs;
		}
		CurrentHp -= rem;

		bool showPopups = _visibleToLocalPlayer || killer == _director;
		if (rem >= 6f && showPopups)
		{
			string txt = string.IsNullOrEmpty(tag) ? $"-{(int)dmg}" : $"-{(int)dmg} ({tag})";
			_director?.SpawnFloatingText(GlobalPosition + new Vector3(0f, 2.4f, 0f), txt, color);
		}

		if (!IsMonster && CurrentHp > 0f && (CurrentHp / MathF.Max(1f, MaxHp)) < 0.25f && Inventory.HasPassive("passive_stasis_guard") && _stasisCd <= 0f)
		{
			_stasisCd = 25f;
			Shield = MathF.Min(MaxHp * 0.8f, Shield + 350f);
			if (showPopups)
				_director?.SpawnFloatingText(GlobalPosition + new Vector3(0f, 2.6f, 0f), "BĂNG SƯƠNG!", new Color(0.4f, 0.92f, 1.0f));
		}

		if (!IsMonster && CurrentHp <= 0f && Inventory.HasPassive("passive_revive_angel") && _reviveCd <= 0f)
		{
			_reviveCd = 45f;
			CurrentHp = MaxHp * 0.40f;
			if (showPopups)
				_director?.SpawnFloatingText(GlobalPosition + new Vector3(0f, 2.6f, 0f), "GIÁP HỒI SINH!", new Color(1.0f, 0.88f, 0.3f));
			return;
		}

		if (CurrentHp <= 0f)
		{
			CurrentHp = 0f;
			IsDead = true;
			string wpnLabel = "Kỹ Năng";
			if (killer != null)
			{
				if (killer.IsMonster) wpnLabel = "Quái Rừng";
				else if (killer.Inventory?.Equipped["WEAPON"] != null)
					wpnLabel = killer.Inventory.Equipped["WEAPON"].GetData()?.Name ?? "Vũ Khí";
			}
			else if (!string.IsNullOrEmpty(tag))
			{
				wpnLabel = tag;
			}
			Died?.Invoke(this, killer, wpnLabel);
		}
	}

	public void HealTarget(float amount)
	{
		if (IsDead || amount <= 0f) return;
		float mult = _antiHealTimer > 0f ? 0.60f : 1.0f;
		float real = amount * mult;
		CurrentHp = MathF.Min(MaxHp, CurrentHp + real);
		HealingDone += (int)real;
		if (_visibleToLocalPlayer)
			_director?.SpawnFloatingText(GlobalPosition + new Vector3(0f, 2.5f, 0f), $"+{(int)real} HP", new Color(0.28f, 0.96f, 0.48f));
	}

	public void ApplySlow(float factor, float duration)
	{
		_slowFactor = MathF.Max(_slowFactor, factor);
		_slowTimer = MathF.Max(_slowTimer, duration);
	}

	private void OnStatsRecalculated()
	{
		if (IsMonster) return;
		float oldMax = MathF.Max(1f, MaxHp);
		float ratio = Mathf.Clamp(CurrentHp / oldMax, 0f, 1f);
		MaxHp = Inventory.GetStat("MAX_HP", 600f);
		if (!IsDead) CurrentHp = Mathf.Clamp(MaxHp * ratio, 1f, MaxHp);
	}

	private void OnEquipmentChanged()
	{
		if (_weaponMat == null) return;
		int tier = Inventory.GetEquippedTier("WEAPON");
		Color col = HybridItemDatabase.GetTierColor(tier);
		_weaponMat.AlbedoColor = col;
		_weaponMat.Emission = col;
		_weaponMat.EmissionEnergyMultiplier = 0.4f + tier * 0.35f;
	}

	private Color GetAccentColor()
	{
		if (IsBoss) return new Color(1.0f, 0.30f, 0.16f);
		if (IsMonster) return new Color(0.86f, 0.42f, 0.18f);
		if (_director != null && TeamId == _director.TeamId) return new Color(0.24f, 0.72f, 1.0f);
		return HeroClass switch
		{
			HeroClassType.Warrior => new Color(0.95f, 0.62f, 0.16f),
			HeroClassType.Mage => new Color(0.75f, 0.45f, 1.0f),
			HeroClassType.Assassin => new Color(0.98f, 0.32f, 0.48f),
			HeroClassType.Archer => new Color(0.26f, 0.88f, 0.56f),
			_ => new Color(0.92f, 0.32f, 0.32f)
		};
	}

	private void Build3DVisuals()
	{
		_visualPivot = new Node3D();
		AddChild(_visualPivot);

		float visualTopY = IsMonster ? (MonsterDef?.TargetHeight ?? 2.0f) : 1.85f;
		HasCustom3DModel = false;

		if (IsMonster && MonsterDef != null && TryAttachMonsterGlb(MonsterDef, out float computedTopY))
		{
			HasCustom3DModel = true;
			visualTopY = computedTopY;
		}
		else
		{
			Color accent = GetAccentColor();
			_bodyMat = new StandardMaterial3D
			{
				AlbedoColor = accent.Darkened(0.15f),
				EmissionEnabled = true,
				Emission = accent * 0.32f
			};

			var body = new MeshInstance3D();
			var cap = new CapsuleMesh { Radius = IsMonster ? 0.64f : 0.44f, Height = IsMonster ? 1.90f : 1.65f };
			body.Mesh = cap;
			body.Position = new Vector3(0f, cap.Height * 0.5f, 0f);
			body.MaterialOverride = _bodyMat;
			_visualPivot.AddChild(body);

			var visor = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
			visor.Mesh = new BoxMesh { Size = new Vector3(0.52f, 0.16f, 0.28f) };
			_visorMat = new StandardMaterial3D
			{
				ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
				AlbedoColor = IsMonster ? new Color(1f, 0.25f, 0.2f) : new Color(0.95f, 0.98f, 1f)
			};
			visor.MaterialOverride = _visorMat;
			visor.Position = new Vector3(0f, 1.30f, 0.38f);
			_visualPivot.AddChild(visor);

			var weapon = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
			weapon.Mesh = new BoxMesh { Size = new Vector3(0.15f, 0.15f, 1.02f) };
			_weaponMat = new StandardMaterial3D
			{
				AlbedoColor = HybridItemDatabase.GetTierColor(0),
				EmissionEnabled = true,
				Emission = HybridItemDatabase.GetTierColor(0)
			};
			weapon.MaterialOverride = _weaponMat;
			weapon.Position = new Vector3(0.54f, 0.94f, 0.42f);
			_visualPivot.AddChild(weapon);
		}

		float auraRadius = IsBoss ? MathF.Max(2.6f, (MonsterDef?.ColliderRadius ?? 1.15f) * 2.15f) : 2.4f;
		_auraRing = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off, Visible = IsBoss };
		_auraRing.Mesh = new CylinderMesh { TopRadius = auraRadius, BottomRadius = auraRadius, Height = 0.04f };
		_auraRing.MaterialOverride = new StandardMaterial3D
		{
			Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BlendMode = BaseMaterial3D.BlendModeEnum.Add,
			AlbedoColor = IsBoss ? new Color(1.0f, 0.24f, 0.12f, 0.34f) : new Color(1f, 0.45f, 0.12f, 0.26f)
		};
		_auraRing.Position = new Vector3(0f, 0.05f, 0f);
		AddChild(_auraRing);

		float hpBarY = MathF.Max(2.15f, visualTopY + 0.30f);
		float labelY = hpBarY + (IsBoss ? 0.42f : 0.30f);

		_overheadLabel = new Label3D
		{
			Billboard = BaseMaterial3D.BillboardModeEnum.Enabled,
			FontSize = IsBoss ? 30 : 24,
			OutlineSize = IsBoss ? 9 : 7,
			Modulate = IsBoss ? new Color(1.0f, 0.86f, 0.34f) : Colors.White,
			Position = new Vector3(0f, labelY, 0f)
		};
		AddChild(_overheadLabel);

		float barW = IsBoss ? 2.25f : 1.4f;
		float barH = IsBoss ? 0.20f : 0.15f;
		_hpBar3d = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		_hpBar3d.Mesh = new QuadMesh { Size = new Vector2(barW, barH) };
		bool isAlly = _director != null && !IsMonster && TeamId == _director.TeamId;
		_hpBar3d.MaterialOverride = new StandardMaterial3D
		{
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
			BillboardKeepScale = true,
			AlbedoColor = IsBoss
				? new Color(1.0f, 0.24f, 0.16f)
				: (IsMonster ? new Color(0.96f, 0.65f, 0.18f) : (isAlly ? new Color(0.24f, 0.78f, 1.0f) : new Color(0.96f, 0.28f, 0.32f)))
		};
		_hpBar3d.Position = new Vector3(0f, hpBarY, 0f);
		AddChild(_hpBar3d);

		_shieldBar3d = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off, Visible = false };
		_shieldBar3d.Mesh = new QuadMesh { Size = new Vector2(barW, 0.08f) };
		_shieldBar3d.MaterialOverride = new StandardMaterial3D
		{
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
			BillboardKeepScale = true,
			AlbedoColor = new Color(0.82f, 0.92f, 1.0f)
		};
		_shieldBar3d.Position = new Vector3(0f, hpBarY + 0.11f, 0f);
		AddChild(_shieldBar3d);
	}

	private bool TryAttachMonsterGlb(MonsterSpawnDefinition def, out float computedTopY)
	{
		computedTopY = def.TargetHeight;
		PackedScene packed = MonsterCatalog.LoadModelScene(def.ModelPath);
		if (packed == null) return false;

		Node rawInst = packed.Instantiate();
		if (rawInst is not Node3D modelRoot)
		{
			rawInst?.QueueFree();
			return false;
		}

		_monsterModelHolder = new Node3D { Name = "MonsterModelHolder" };
		_visualPivot.AddChild(_monsterModelHolder);
		_monsterModelHolder.AddChild(modelRoot);

		Aabb combined = new();
		bool hasAabb = false;
		ConfigureMonsterSubtree(modelRoot, Transform3D.Identity, ref combined, ref hasAabb);

		if (hasAabb && combined.Size.Y > 0.05f)
		{
			float scaleFactor = def.TargetHeight / combined.Size.Y;
			modelRoot.Scale = new Vector3(scaleFactor, scaleFactor, scaleFactor);
			// Cac file GLB xuat tu Blender co mat truoc la -Z; xoay 180 do quanh Y de quay mat +Z trung huong AI/lunge
			modelRoot.Rotation = new Vector3(0f, Mathf.Pi, 0f);

			// Giu lai do lo lung tu nhien cho cac model Oan Linh / Boss bay (pos.Y > 0.15)
			_monsterIsFloating = combined.Position.Y > 0.15f;
			float hoverLift = _monsterIsFloating ? (def.IsBoss ? 0.28f : 0.20f) : 0.0f;
			float centerX = (combined.Position.X + combined.Size.X * 0.5f) * scaleFactor;
			float centerZ = (combined.Position.Z + combined.Size.Z * 0.5f) * scaleFactor;
			float footOffsetY = -combined.Position.Y * scaleFactor + hoverLift;

			// Vi da xoay 180 do quanh Y, toa do local (cx, cz) tro thanh (-cx, -cz) nen dich (+centerX, +centerZ) de can tam
			modelRoot.Position = new Vector3(centerX, footOffsetY, centerZ);
			_monsterBaseY = 0f;
			computedTopY = def.TargetHeight + hoverLift;
		}
		else
		{
			modelRoot.Rotation = new Vector3(0f, Mathf.Pi, 0f);
			_monsterBaseY = 0f;
			_monsterIsFloating = false;
		}

		return true;
	}

	private static void ConfigureMonsterSubtree(Node node, Transform3D parentXform, ref Aabb combined, ref bool hasAabb)
	{
		Transform3D current = parentXform;
		if (node is Node3D n3)
			current = parentXform * n3.Transform;

		if (node is MeshInstance3D mi && mi.Mesh != null)
		{
			mi.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
			mi.VisibilityRangeEnd = 78f;
			mi.VisibilityRangeEndMargin = 6f;

			// Can bang vat lieu PBR tu Blender cho GL Compatibility:
			// tranh emissiveStrength > 2 bi chay trang (clip > 1.0) va giam metallic qua cao de giap bat sang tot hon
			int surfCount = mi.Mesh.GetSurfaceCount();
			for (int s = 0; s < surfCount; s++)
			{
				if (mi.Mesh.SurfaceGetMaterial(s) is StandardMaterial3D stdMat)
				{
					if (stdMat.EmissionEnabled && stdMat.EmissionEnergyMultiplier > 1.05f)
						stdMat.EmissionEnergyMultiplier = 1.0f;
					if (stdMat.Metallic > 0.55f)
						stdMat.Metallic = 0.55f;
					if (stdMat.Roughness < 0.32f)
						stdMat.Roughness = 0.32f;
				}
			}

			Aabb meshAabb = current * mi.Mesh.GetAabb();
			if (!hasAabb)
			{
				combined = meshAabb;
				hasAabb = true;
			}
			else
			{
				combined = combined.Merge(meshAabb);
			}
		}

		foreach (Node ch in node.GetChildren())
			ConfigureMonsterSubtree(ch, current, ref combined, ref hasAabb);
	}

	private void UpdateOverheadUi()
	{
		bool inUiRange = _visibleToLocalPlayer &&
			(_director == null || GlobalPosition.DistanceSquaredTo(_director.WorldPosition) <= 50f * 50f);

		if (_hpBar3d != null && IsInstanceValid(_hpBar3d))
		{
			if (_hpBar3d.Visible != inUiRange)
				_hpBar3d.Visible = inUiRange;
			if (inUiRange)
			{
				float hpScale = Mathf.Clamp(CurrentHp / MathF.Max(1f, MaxHp), 0.01f, 1f);
				if (MathF.Abs(hpScale - _lastHpScale) > 0.005f)
				{
					_lastHpScale = hpScale;
					_hpBar3d.Scale = new Vector3(hpScale, 1f, 1f);
				}
			}
		}
		if (_shieldBar3d != null && IsInstanceValid(_shieldBar3d))
		{
			bool showShield = inUiRange && Shield > 1f;
			if (_shieldBar3d.Visible != showShield)
				_shieldBar3d.Visible = showShield;
			if (showShield)
			{
				float shScale = Mathf.Clamp(Shield / MathF.Max(1f, MaxHp), 0.05f, 1f);
				if (MathF.Abs(shScale - _lastShieldScale) > 0.005f)
				{
					_lastShieldScale = shScale;
					_shieldBar3d.Scale = new Vector3(shScale, 1f, 1f);
				}
			}
		}
		if (_overheadLabel != null && IsInstanceValid(_overheadLabel))
		{
			if (_overheadLabel.Visible != inUiRange)
				_overheadLabel.Visible = inUiRange;
			if (inUiRange)
			{
				string role = IsBoss ? "BOSS" : (IsMonster ? "QUÁI" : Inventory.GetRoleCode());
				string streak = KillStreak >= 2 ? $" [🔥{KillStreak}]" : "";
				string ah = _antiHealTimer > 0f ? " [💔]" : "";
				string nextText = $"[{role}] {DisplayName}{streak}{ah}";
				if (!string.Equals(nextText, _lastOverheadText, StringComparison.Ordinal))
				{
					_lastOverheadText = nextText;
					_overheadLabel.Text = nextText;
				}
			}
		}
	}
}
