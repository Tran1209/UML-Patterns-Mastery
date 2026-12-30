using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Godot3DArena.Core;
using Godot3DArena.Core.Hybrid;
using Godot3DArena.Services;

namespace Godot3DArena.Gameplay.Hybrid;

/// <summary>
/// Nhac truong Gameplay Hybrid MOBA x Battle Royale tren Map720:
/// - Dieu phoi Player (danh thuong, 3 ky nang theo Class da chon o Lobby, noi tai T4-T6, auto-loot)
/// - Quan ly AI Bot (dich + dong doi Duo/Squad), Quai Rung, Ruong Khu Vuc, Hom Thinh Do, Hom Xac, Vong Bo 3D
/// - Dong bo lien tuc toan bo so lieu that sang MatchTelemetryState & ArenaHud.
/// </summary>
public partial class HybridMatchDirector : Node3D, IHybridCombatTarget
{
	public event Action<HybridLootContainer3D> ActiveContainerChanged;
	public event Action<string, string, string> KillFeedPushed;
	public event Action<string> ToastRequested;
	public event Action<bool, int, int> MatchEnded;

	public int FighterId => 1;
	public int TeamId => 1;
	public string DisplayName => _playerName;
	public bool IsAlive => !_playerDead;
	public bool IsMonster => false;
	public bool IsStealthed => _playerStealthTimer > 0f || _playerInBush;
	public bool IsInBush => _playerInBush;
	public int BushPatchId => _playerBushPatchId;
	public bool HasActiveStealth => _playerStealthTimer > 0f;
	public float CurrentHp { get; private set; } = 600f;
	public float MaxHp { get; private set; } = 600f;
	public float Shield { get; private set; }
	public Vector3 WorldPosition => _playerNode != null && IsInstanceValid(_playerNode) ? _playerNode.GlobalPosition : new Vector3(4f, 0f, -65f);
	public HybridInventory Inventory { get; private set; }
	public HybridSafeZone3D SafeZone { get; private set; }
	public HybridLootContainer3D ActiveContainer { get; private set; }
	public float MapHalfExtent { get; private set; } = 360f;
	public bool IsInputBlocked { get; set; }

	public float[] SkillCooldowns { get; } = new float[3];
	public float[] SkillMaxCooldowns { get; } = { 4.5f, 7.5f, 14.0f };
	public string[] SkillShortNames { get; } = { "Q", "E", "R" };

	private Node3D _playerNode;
	private Node _playtestController;
	private MatchTelemetryState _telemetry;
	private string _playerName = "Trung Kiên";
	private HeroClassType _playerClass = HeroClassType.Mage;
	private bool _playerDead;
	private bool _matchEnded;
	private bool _matchRewardsGranted;
	private int _playerKills;
	private int _playerKillStreak;

	private float _attackCdLeft;
	private float _antiHealTimer;
	private float _slowTimer;
	private float _slowFactor;
	private float _playerStealthTimer;
	private bool _playerInBush;
	private int _playerBushPatchId;
	private float _stasisCd;
	private float _reviveCd;
	private float _magicBarrierCd;
	private float _sunfireTick;
	private float _sprintBonusTimer;
	private string _activeAetherCoreId = "set_day_chuyen";
	private float _aetherShieldCoreCd;
	private float _aetherChainCoreCd;
	private float _aetherFireCoreCd;
	private bool _lastPlayerAttackWasBasic;
	private bool _lastPlayerAttackWasCrit;
	private bool _inAetherCoreProc;
	private float _airdropTimer = 22f;
	private float _syncTimer;
	private int _nextBotUid = 10;

	private Node3D _containersRoot;
	private Node3D _combatantsRoot;
	private Node3D _projectilesRoot;
	private Node3D _vfxRoot;

	private readonly List<HybridCombatant3D> _combatants = new();
	private readonly List<HybridLootContainer3D> _containers = new();
	private readonly List<IHybridCombatTarget> _targetBuffer = new();
	private readonly List<HybridDestructibleProp> _destructibleProps = new();
	private readonly Dictionary<ulong, HybridDestructibleProp> _destructibleByBodyId = new();
	private readonly List<(MonsterSpawnDefinition Def, Vector3 Pos, float Timer)> _monsterRespawns = new();
	private readonly BushStealthSystem _bushStealth = new();
	private readonly Random _rng = new();

	private static readonly (string Name, HeroClassType ClassType, Vector2 SpawnXz)[] EnemyBotSpawns =
	{
		("Vân Tiễn",     HeroClassType.Archer,   new Vector2(-28f, -45f)),
		("Huyền Hỏa",    HeroClassType.Mage,     new Vector2(32f, -40f)),
		("Ảnh Sát",      HeroClassType.Assassin, new Vector2(-46f, 22f)),
		("Thiết Quyền",  HeroClassType.Warrior,  new Vector2(40f, 30f)),
		("Lôi Thần",     HeroClassType.Mage,     new Vector2(-92f, -185f)),
		("Huyết Kiếm",   HeroClassType.Assassin, new Vector2(115f, -140f)),
		("Bạch Long",    HeroClassType.Warrior,  new Vector2(-195f, 112f)),
		("Minh Nguyệt",  HeroClassType.Archer,   new Vector2(180f, 165f)),
		("Bão Vũ",       HeroClassType.Archer,   new Vector2(48f, -295f)),
		("Hoàng Kim",    HeroClassType.Warrior,  new Vector2(-175f, -120f)),
		("Tinh Vân",     HeroClassType.Mage,     new Vector2(165f, -35f))
	};

	public void Initialize(Node3D playerHero, Node playtestController, MatchTelemetryState telemetry, float worldHalfExtent = 360f)
	{
		_playerNode = playerHero;
		_playtestController = playtestController;
		_telemetry = telemetry;
		MapHalfExtent = MathF.Max(40f, worldHalfExtent);

		_containersRoot = new Node3D { Name = "HybridLootContainers" };
		_combatantsRoot = new Node3D { Name = "HybridCombatants" };
		_projectilesRoot = new Node3D { Name = "HybridProjectiles" };
		_vfxRoot = new Node3D { Name = "HybridVfx" };
		AddChild(_containersRoot);
		AddChild(_combatantsRoot);
		AddChild(_projectilesRoot);
		AddChild(_vfxRoot);

		SafeZone = new HybridSafeZone3D { Name = "HybridSafeZone3D" };
		AddChild(SafeZone);
		SafeZone.PhaseChanged += OnZonePhaseChanged;

		CacheMapMetadata();
		if (_playtestController != null && IsInstanceValid(_playtestController))
			_playtestController.Set("external_stealth_driven", true);
		StartNewMatch();
	}

	public void BindHero(Node3D playerHero)
	{
		_playerNode = playerHero;
	}

	public void StartNewMatch()
	{
		_matchEnded = false;
		_matchRewardsGranted = false;
		_playerDead = false;
		_playerKills = 0;
		_playerKillStreak = 0;
		_airdropTimer = 22f;
		_attackCdLeft = 0f;
		_antiHealTimer = 0f;
		_slowTimer = 0f;
		_slowFactor = 0f;
		_playerStealthTimer = 0f;
		_playerInBush = false;
		_playerBushPatchId = 0;
		_bushStealth.ResetMatchState();
		_stasisCd = 0f;
		_reviveCd = 0f;
		_magicBarrierCd = 0f;
		_sunfireTick = 0f;
		_sprintBonusTimer = 0f;
		Array.Clear(SkillCooldowns, 0, SkillCooldowns.Length);

		_monsterRespawns.Clear();
		ClearNodeChildren(_containersRoot);
		ClearNodeChildren(_combatantsRoot);
		ClearNodeChildren(_projectilesRoot);
		ClearNodeChildren(_vfxRoot);
		_combatants.Clear();
		_containers.Clear();
		SetActiveContainer(null);

		_playerClass = HeroSelectState.Instance.SelectedClass;
		_playerName = !string.IsNullOrWhiteSpace(HeroSelectState.Instance.CharacterName)
			? HeroSelectState.Instance.CharacterName
			: PlayerProfileState.Instance.DisplayName;

		HeroClassDefinition classDef = HeroSelectState.Instance.CurrentHero;
		if (classDef?.Skills != null && classDef.Skills.Count >= 4)
		{
			// Hien thi 3 ky nang chu dong: Q, W, R
			SkillShortNames[0] = classDef.Skills[0].Name;
			SkillShortNames[1] = classDef.Skills[1].Name;
			SkillShortNames[2] = classDef.Skills[3].Name;
		}

		if (Inventory == null)
		{
			Inventory = new HybridInventory(1, 1, _playerClass, true);
			Inventory.StatsRecalculated += OnPlayerStatsRecalculated;
			Inventory.SlotUpgraded += OnPlayerSlotUpgraded;
			Inventory.EquipmentChanged += SyncEquippedGearToTelemetry;
		}
		Inventory.Reset(_playerClass, 550);

		// Doc trang Mach Aether dang kich hoat & noi 3 Loi chien dau (Set Day Chuyen / Hoa Bao No / Khien Aether)
		AetherPageData activeAetherPage = AetherCircuitState.Instance.GetWorkingCopy(AetherCircuitState.Instance.ActivePageIndex);
		_activeAetherCoreId = activeAetherPage?.CoreId ?? "set_day_chuyen";
		_aetherShieldCoreCd = 0f;
		_aetherChainCoreCd = 0f;
		_aetherFireCoreCd = 0f;
		_lastPlayerAttackWasBasic = false;
		_lastPlayerAttackWasCrit = false;
		_inAetherCoreProc = false;

		AetherTotalStats aetherStats = AetherCircuitState.Instance.CalculateStats(activeAetherPage);
		AetherCoreDefinition coreDef = AetherCircuitState.Instance.GetCoreById(_activeAetherCoreId);
		GD.Print($"[HybridMatchDirector] Aether active: {activeAetherPage?.PageName} ({coreDef?.Title}) | +HP={aetherStats.MaxHp}, +ATK={aetherStats.PhysicalDamage}, +AP={aetherStats.MagicDamage}, +Crit={aetherStats.CritChancePct:0.#}%, +CDR={aetherStats.CooldownReductionPct:0.#}%, +MS={aetherStats.MoveSpeedPct:0.#}%");

		MaxHp = Inventory.GetStat("MAX_HP", 600f);
		CurrentHp = MaxHp;
		Shield = 0f;

		SafeZone.Configure(MapHalfExtent, GetAllTargets);

		// Khoi phuc toan bo Ruong Sat, Ruong Hoang Kim, Thung Go, Thung Ruou tren map ve trang thai nguyen ven
		for (int i = 0; i < _destructibleProps.Count; i++)
			_destructibleProps[i].ResetProp();

		SpawnMonsters();
		SpawnBots();

		if (_telemetry != null)
		{
			_telemetry.SetGameplayDriven(true);
			_telemetry.ExternalGroundLootHandler = TryLootActiveContainerItem;
			_telemetry.ExternalDropHandler = DropPlayerConsumableToGround;
		}
		SyncEquippedGearToTelemetry();
		SyncActiveContainerToTelemetry();
		SyncTelemetryToHud();
	}

	public override void _UnhandledInput(InputEvent @event)
	{
		if (IsInputBlocked || _playerDead || _matchEnded) return;

		if (@event is InputEventKey key && key.Pressed && !key.Echo)
		{
			Key k = key.Keycode != Key.None ? key.Keycode : key.PhysicalKeycode;
			if (k == Key.Q)
			{
				CastPlayerSkill(0);
				GetViewport().SetInputAsHandled();
			}
			else if (k == Key.E)
			{
				CastPlayerSkill(1);
				GetViewport().SetInputAsHandled();
			}
			else if (k == Key.R)
			{
				CastPlayerSkill(2);
				GetViewport().SetInputAsHandled();
			}
		}
		else if (@event is InputEventMouseButton mb && mb.ButtonIndex == MouseButton.Left && mb.Pressed)
		{
			if (!IsMouseOverBlockingUi())
			{
				PerformPlayerBasicAttack();
			}
		}
	}

	public override void _PhysicsProcess(double delta)
	{
		float dt = (float)delta;
		if (_playerNode == null || !IsInstanceValid(_playerNode)) return;

		Inventory?.Tick(dt);
		_attackCdLeft = MathF.Max(0f, _attackCdLeft - dt);
		for (int i = 0; i < 3; i++)
			SkillCooldowns[i] = MathF.Max(0f, SkillCooldowns[i] - dt);

		_antiHealTimer = MathF.Max(0f, _antiHealTimer - dt);
		_slowTimer = MathF.Max(0f, _slowTimer - dt);
		if (_slowTimer <= 0f) _slowFactor = 0f;
		_playerStealthTimer = MathF.Max(0f, _playerStealthTimer - dt);
		_stasisCd = MathF.Max(0f, _stasisCd - dt);
		_reviveCd = MathF.Max(0f, _reviveCd - dt);
		_sprintBonusTimer = MathF.Max(0f, _sprintBonusTimer - dt);
		_aetherChainCoreCd = MathF.Max(0f, _aetherChainCoreCd - dt);
		_aetherFireCoreCd = MathF.Max(0f, _aetherFireCoreCd - dt);

		_bushStealth.Tick(dt);
		_playerBushPatchId = _bushStealth.GetBushPatchId(WorldPosition);
		_playerInBush = _playerBushPatchId > 0;
		SyncPlayerStealthVisuals();

		if (!_playerDead && !_matchEnded)
		{
			// Giu chuot trai de danh thuong lien tuc
			if (!IsInputBlocked && Input.IsMouseButtonPressed(MouseButton.Left) && !IsMouseOverBlockingUi())
				PerformPlayerBasicAttack();

			TickPlayerPassives(dt);
			UpdatePlayerSpeedModifier();
			UpdateNearbyLootContainer();
		}

		// Tha Hom Thinh Do dinh ky trong vong bo
		if (!_matchEnded)
		{
			_airdropTimer -= dt;
			if (_airdropTimer <= 0f)
			{
				_airdropTimer = 34f;
				SpawnAirdrop();
			}
		}

		// Hoi sinh Quai Rung & Boss Khu Vuc
		for (int i = _monsterRespawns.Count - 1; i >= 0; i--)
		{
			var item = _monsterRespawns[i];
			item.Timer -= dt;
			if (item.Timer <= 0f)
			{
				_monsterRespawns.RemoveAt(i);
				SpawnSingleMonster(item.Def, item.Pos);
			}
			else
			{
				_monsterRespawns[i] = item;
			}
		}

		_syncTimer += dt;
		if (_syncTimer >= 0.10f)
		{
			_syncTimer = 0f;
			SyncTelemetryToHud();
		}
	}

	private void TickPlayerPassives(float dt)
	{
		// Loi Mach Aether: Khien Aether — moi 12 giay tao lop giap hap thu 15% mau toi da
		if (string.Equals(_activeAetherCoreId, "khien_aether", StringComparison.OrdinalIgnoreCase))
		{
			_aetherShieldCoreCd -= dt;
			if (_aetherShieldCoreCd <= 0f)
			{
				_aetherShieldCoreCd = 12f;
				float aetherShield = MaxHp * 0.15f;
				if (Shield < aetherShield)
				{
					Shield = aetherShield;
					SpawnUpgradeRingVfx(WorldPosition, new Color(0.42f, 0.90f, 1.0f));
					SpawnFloatingText(WorldPosition + new Vector3(0f, 2.6f, 0f), $"🛡 KHIÊN AETHER (+{(int)aetherShield})", new Color(0.45f, 0.92f, 1.0f));
				}
			}
		}

		if (Inventory.HasPassive("passive_magic_barrier"))
		{
			_magicBarrierCd -= dt;
			if (_magicBarrierCd <= 0f)
			{
				_magicBarrierCd = 12f;
				Shield = MathF.Max(Shield, 260f);
			}
		}

		if (Inventory.HasPassive("passive_sunfire_aura"))
		{
			_sunfireTick += dt;
			if (_sunfireTick >= 1.0f)
			{
				_sunfireTick -= 1.0f;
				IReadOnlyList<IHybridCombatTarget> all = GetAllTargets();
				for (int i = 0; i < all.Count; i++)
				{
					IHybridCombatTarget t = all[i];
					if (t == null || t == this || !t.IsAlive || t.TeamId == TeamId) continue;
					if (WorldPosition.DistanceTo(t.WorldPosition) <= 4.4f)
						t.ReceiveDamage(48f, true, this, 0f, false, 0f, false, _playerInBush);
				}
			}
		}
	}

	private void UpdatePlayerSpeedModifier()
	{
		if (_playtestController == null || !IsInstanceValid(_playtestController)) return;
		float spdStat = Inventory.GetStat("MOVE_SPEED", 330f);
		if (Inventory.HasPassive("passive_sprint_boost") && _sprintBonusTimer > 0f)
			spdStat *= 1.12f;
		if (_playerStealthTimer > 0f)
			spdStat *= 1.25f;
		if (_slowTimer > 0f)
			spdStat *= (1f - _slowFactor);

		float walkMps = spdStat * HybridCombatant3D.MoveSpeedTo3D;
		_playtestController.Set("dynamic_walk_speed", walkMps);
		_playtestController.Set("dynamic_sprint_speed", walkMps * HybridCombatant3D.SprintMultiplier);
	}

	public void PerformPlayerBasicAttack()
	{
		if (_playerDead || _matchEnded || _attackCdLeft > 0f) return;

		_attackCdLeft = _playerClass switch
		{
			HeroClassType.Assassin => 0.56f,
			HeroClassType.Archer => 0.60f,
			HeroClassType.Warrior => 0.66f,
			_ => 0.74f
		};
		_playerStealthTimer = 0f;

		Vector3 aimDir = GetPlayerAimDirection3D();
		FacePlayerToward(aimDir);
		TriggerPlayerAttackAnimation();

		bool isMagic = Inventory.IsMagicProfile();
		float atk = Inventory.GetStat("ATTACK", 55f);
		float mp = Inventory.GetStat("MAGIC_POWER", 0f);
		float dmg = isMagic ? (atk * 0.55f + mp * 0.75f) : atk;
		bool isCrit = _rng.NextDouble() < Inventory.GetStat("CRIT_RATE", 0f);
		if (isCrit) dmg *= 1.75f;
		_lastPlayerAttackWasBasic = true;
		_lastPlayerAttackWasCrit = isCrit;

		float pen = Inventory.HasPassive("passive_armor_pen_35") ? 0.35f : 0f;
		bool antiHeal = Inventory.HasPassive("passive_anti_heal_40");
		Color accent = GetPlayerAccentColor();

		float range = _playerClass switch
		{
			HeroClassType.Warrior => 4.5f,
			HeroClassType.Assassin => 4.3f,
			HeroClassType.Archer => 11.2f,
			_ => 10.2f
		};

		if (range <= 4.6f)
		{
			SpawnAoe(this, TeamId, WorldPosition + aimDir * 1.9f, 2.5f, 0.02f, dmg, isMagic, accent, 0f, pen, antiHeal, false);
		}
		else
		{
			SpawnBolt(this, TeamId, WorldPosition + new Vector3(0f, 1.05f, 0f) + aimDir * 0.85f, aimDir, 26f, range, dmg, isMagic, accent, false, pen, antiHeal, 0f, false);
		}
	}

	public bool CastPlayerSkill(int slotIdx)
	{
		if (_playerDead || _matchEnded || slotIdx < 0 || slotIdx >= 3) return false;
		if (SkillCooldowns[slotIdx] > 0.05f) return false;

		float[] mpCosts = { 18f, 22f, 35f };
		if (_telemetry != null && _telemetry.CurrentMp < mpCosts[slotIdx])
		{
			ToastRequested?.Invoke("Không đủ năng lượng (MP)!");
			return false;
		}
		_telemetry?.ConsumeMp(mpCosts[slotIdx]);

		float[] baseCds = { 4.5f, 7.5f, 14.0f };
		float cdr = Inventory.GetStat("CDR", 0f);
		float finalCd = MathF.Max(1.2f, baseCds[slotIdx] * (1f - cdr));
		SkillMaxCooldowns[slotIdx] = finalCd;
		SkillCooldowns[slotIdx] = finalCd;

		_playerStealthTimer = 0f;
		_sprintBonusTimer = 2.5f;
		_lastPlayerAttackWasBasic = false;
		_lastPlayerAttackWasCrit = false;

		Vector3 aimDir = GetPlayerAimDirection3D();
		FacePlayerToward(aimDir);
		TriggerPlayerAttackAnimation();

		bool isMagic = Inventory.IsMagicProfile();
		float scale = Inventory.GetStat(isMagic ? "MAGIC_POWER" : "ATTACK", 58f);
		float baseDmg = slotIdx == 0 ? 90f : (slotIdx == 1 ? 85f : 195f);
		float ratio = slotIdx == 0 ? 1.35f : (slotIdx == 1 ? 1.15f : 2.15f);
		float dmg = baseDmg + scale * ratio;
		if (Inventory.HasPassive("passive_spell_burst"))
			dmg += 90f + Inventory.GetStat("MAGIC_POWER", 0f) * 0.35f;

		float pen = Inventory.HasPassive("passive_armor_pen_35") ? 0.35f : 0f;
		bool antiHeal = Inventory.HasPassive("passive_anti_heal_40");
		Color accent = GetPlayerAccentColor();

		switch (_playerClass)
		{
			case HeroClassType.Warrior:
				if (slotIdx == 0)
				{
					MovePlayerBy(aimDir * 4.8f);
					SpawnAoe(this, TeamId, WorldPosition, 3.3f, 0.02f, dmg, false, accent, 0f, pen, antiHeal, true);
				}
				else if (slotIdx == 1)
				{
					HealTarget(150f + scale * 0.6f);
					AddPlayerShield(240f + scale * 0.8f);
					SpawnFloatingText(WorldPosition + new Vector3(0f, 2.6f, 0f), "KHIÊN AETHER!", accent);
				}
				else
				{
					SpawnAoe(this, TeamId, WorldPosition, 4.8f, 0.12f, dmg, false, new Color(1f, 0.68f, 0.16f), 0.40f, pen, antiHeal, true);
				}
				break;

			case HeroClassType.Assassin:
				if (slotIdx == 0)
				{
					SpawnBolt(this, TeamId, WorldPosition + new Vector3(0f, 1.05f, 0f) + aimDir * 0.9f, aimDir, 28f, 14f, dmg, false, accent, true, pen, antiHeal, 0f, true);
				}
				else if (slotIdx == 1)
				{
					_playerStealthTimer = 3.0f;
					MovePlayerBy(aimDir * 5.2f);
					Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.30f, 3.0f);
					SpawnFloatingText(WorldPosition + new Vector3(0f, 2.6f, 0f), "BƯỚC ẢO ẢNH!", accent);
				}
				else
				{
					MovePlayerBy(aimDir * 3.5f);
					SpawnAoe(this, TeamId, WorldPosition, 4.2f, 0.04f, dmg, false, new Color(0.86f, 0.32f, 1.0f), 0.25f, pen, antiHeal, true);
				}
				break;

			case HeroClassType.Archer:
				if (slotIdx == 0)
				{
					SpawnBolt(this, TeamId, WorldPosition + new Vector3(0f, 1.05f, 0f) + aimDir * 0.9f, aimDir, 28f, 16f, dmg, false, accent, true, pen, antiHeal, 0f, true);
				}
				else if (slotIdx == 1)
				{
					MovePlayerBy(-aimDir * 4.2f);
					Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.28f, 3.0f);
					SpawnAoe(this, TeamId, WorldPosition + aimDir * 3.0f, 3.2f, 0.04f, dmg * 0.7f, false, accent, 0.35f, pen, antiHeal, true);
				}
				else
				{
					SpawnAoe(this, TeamId, WorldPosition + aimDir * 7.5f, 4.6f, 0.30f, dmg, false, new Color(0.28f, 0.95f, 0.62f), 0.25f, pen, antiHeal, true);
				}
				break;

			default: // Mage
				if (slotIdx == 0)
				{
					MovePlayerBy(aimDir * 2.8f);
					SpawnBolt(this, TeamId, WorldPosition + new Vector3(0f, 1.05f, 0f) + aimDir * 0.9f, aimDir, 26f, 15f, dmg, true, accent, true, pen, antiHeal, 0f, true);
				}
				else if (slotIdx == 1)
				{
					SpawnAoe(this, TeamId, WorldPosition, 4.2f, 0.05f, dmg, true, new Color(1.0f, 0.48f, 0.16f), 0.30f, pen, antiHeal, true);
				}
				else
				{
					SpawnAoe(this, TeamId, WorldPosition + aimDir * 7.2f, 4.8f, 0.35f, dmg, true, new Color(0.84f, 0.32f, 1.0f), 0.35f, pen, antiHeal, true);
				}
				break;
		}
		return true;
	}

	public void ApplyHotbarConsumableEffect(string itemId)
	{
		if (_playerDead || string.IsNullOrWhiteSpace(itemId)) return;
		switch (itemId.ToLowerInvariant())
		{
			case "con_heal_scroll":
			case "big_hp_potion":
				HealTarget(280f);
				Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.15f, 1.5f);
				SpawnUpgradeRingVfx(WorldPosition, new Color(0.28f, 0.96f, 0.48f));
				break;
			case "con_mana_potion":
			case "mana_potion":
				_telemetry?.RestoreMp(60f);
				for (int i = 0; i < 3; i++) SkillCooldowns[i] = MathF.Max(0f, SkillCooldowns[i] - 2.0f);
				SpawnFloatingText(WorldPosition + new Vector3(0f, 2.6f, 0f), "+60 MP | -2s CD", new Color(0.32f, 0.74f, 1.0f));
				SpawnUpgradeRingVfx(WorldPosition, new Color(0.28f, 0.68f, 1.0f));
				break;
			case "con_speed_scroll":
			case "speed_charm":
				Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.40f, 4.5f);
				SpawnFloatingText(WorldPosition + new Vector3(0f, 2.5f, 0f), "+40% TỐC CHẠY", new Color(0.30f, 0.96f, 1.0f));
				SpawnUpgradeRingVfx(WorldPosition, new Color(0.30f, 0.96f, 1.0f));
				break;
			case "con_shield_ward":
				AddPlayerShield(340f);
				SpawnUpgradeRingVfx(WorldPosition, new Color(0.74f, 0.92f, 1.0f));
				break;
			case "con_stealth_pot":
				_playerStealthTimer = 3.5f;
				SpawnFloatingText(WorldPosition + new Vector3(0f, 2.5f, 0f), "NGỤY TRANG!", new Color(0.75f, 0.65f, 1.0f));
				SpawnUpgradeRingVfx(WorldPosition, new Color(0.72f, 0.56f, 1.0f));
				break;
			case "con_tactical_scroll":
			case "tactical_scroll":
				HealTarget(150f);
				_telemetry?.RestoreMp(35f);
				AddPlayerShield(180f);
				Inventory.AddTimedBuff("MOVE_SPEED", "PERCENT_ADD", 0.25f, 3.0f);
				for (int i = 0; i < 3; i++) SkillCooldowns[i] = MathF.Max(0f, SkillCooldowns[i] - 3.0f);
				SpawnFloatingText(WorldPosition + new Vector3(0f, 2.85f, 0f), "CUỘN CHIẾN THUẬT!", new Color(1.0f, 0.86f, 0.35f));
				SpawnUpgradeRingVfx(WorldPosition, new Color(1.0f, 0.84f, 0.30f));
				break;
		}
	}

	public void AddPlayerShield(float amount)
	{
		if (_playerDead || amount <= 0f) return;
		Shield = MathF.Min(MaxHp * 0.8f, Shield + amount);
		SpawnFloatingText(WorldPosition + new Vector3(0f, 2.5f, 0f), $"+{(int)amount} GIÁP ẢO", new Color(0.78f, 0.94f, 1f));
	}

	public void ReceiveTrueDamage(float rawDamage, string reason = "")
	{
		if (_playerDead || rawDamage <= 0f) return;
		ApplyPlayerFinalDamage(rawDamage, null, reason, new Color(0.42f, 0.86f, 1.0f));
	}

	public void ReceiveDamage(float rawDamage, bool isMagic, IHybridCombatTarget attacker, float pctPen = 0f, bool applyAntiHeal = false, float slowPct = 0f, bool isSkill = false, bool attackerFromBush = false)
	{
		if (_playerDead || rawDamage <= 0f) return;

		if (attacker != null && attacker != this && attacker.TeamId != TeamId)
			_bushStealth.NotifyCombatHit(attacker, this, attackerFromBush);

		float totalRaw = rawDamage;
		if (attacker?.Inventory != null)
		{
			if (attacker.Inventory.HasPassive("passive_execute_slash") && (CurrentHp / MathF.Max(1f, MaxHp)) < 0.35f)
				totalRaw *= 1.25f;
			if (attacker.Inventory.HasPassive("passive_dragon_slayer"))
				totalRaw += MaxHp * 0.06f;
		}

		float def = Inventory.GetStat(isMagic ? "MAGIC_RES" : "ARMOR", 22f);
		float finalDmg = HybridInventory.CalcMitigatedDamage(totalRaw, def, 0f, pctPen);
		Inventory.RecordIncomingDamage(finalDmg, isMagic);

		if (applyAntiHeal) _antiHealTimer = 3.0f;
		if (slowPct > 0f) ApplySlow(slowPct, 2.0f);

		if (attacker != null && attacker != this && attacker.IsAlive)
		{
			if (Inventory.HasPassive("passive_thorn_reflect"))
				attacker.ReceiveTrueDamage(finalDmg * 0.22f, "Phản Gai");
			if (Inventory.HasPassive("passive_frost_shield"))
				attacker.ApplySlow(0.25f, 2.0f);

			if (attacker.Inventory != null)
			{
				float vamp = attacker.Inventory.GetStat("LIFESTEAL", 0f);
				if (attacker.Inventory.HasPassive("passive_vamp_frenzy"))
					vamp += isSkill ? 0.15f : 0.08f;
				if (vamp > 0f)
					attacker.HealTarget(finalDmg * vamp);
			}
		}

		Color col = isMagic ? new Color(0.78f, 0.45f, 1.0f) : new Color(1.0f, 0.72f, 0.25f);
		ApplyPlayerFinalDamage(finalDmg, attacker, "", col);
	}

	private void ApplyPlayerFinalDamage(float dmg, IHybridCombatTarget killer, string tag, Color color)
	{
		float rem = dmg;
		if (Shield > 0f)
		{
			float abs = MathF.Min(Shield, rem);
			Shield -= abs;
			rem -= abs;
		}
		CurrentHp -= rem;
		_telemetry?.RecordDamageTaken((int)dmg);

		if (rem >= 5f)
		{
			string txt = string.IsNullOrEmpty(tag) ? $"-{(int)dmg}" : $"-{(int)dmg} ({tag})";
			SpawnFloatingText(WorldPosition + new Vector3(0f, 2.4f, 0f), txt, color);
		}

		if (CurrentHp > 0f && (CurrentHp / MathF.Max(1f, MaxHp)) < 0.25f && Inventory.HasPassive("passive_stasis_guard") && _stasisCd <= 0f)
		{
			_stasisCd = 25f;
			AddPlayerShield(350f);
			SpawnFloatingText(WorldPosition + new Vector3(0f, 2.7f, 0f), "BĂNG SƯƠNG!", new Color(0.4f, 0.9f, 1f));
		}

		if (CurrentHp <= 0f && Inventory.HasPassive("passive_revive_angel") && _reviveCd <= 0f)
		{
			_reviveCd = 45f;
			CurrentHp = MaxHp * 0.40f;
			SpawnFloatingText(WorldPosition + new Vector3(0f, 2.7f, 0f), "GIÁP HỒI SINH!", new Color(1f, 0.88f, 0.3f));
			return;
		}

		if (CurrentHp <= 0f)
		{
			CurrentHp = 0f;
			_playerDead = true;
			_matchEnded = true;
			int rank = CountAliveSurvivors() + 1;
			string killerName = killer?.DisplayName ?? (string.IsNullOrEmpty(tag) ? "Vòng Bo" : tag);
			KillFeedPushed?.Invoke(killerName, _playerName, string.IsNullOrEmpty(tag) ? "Kỹ Năng" : tag);
			_telemetry?.AddExternalLog("ELIMINATED", $"Bạn đã bị hạ bởi {killerName} (Hạng #{rank})", MatchLogCategory.Eliminations, "#F87171", "☠");
			GrantEndOfMatchRewards(false, rank);
			SyncTelemetryToHud();
			MatchEnded?.Invoke(false, rank, _playerKills);
		}
	}

	public void HealTarget(float amount)
	{
		if (_playerDead || amount <= 0f) return;
		float mult = _antiHealTimer > 0f ? 0.60f : 1.0f;
		float real = amount * mult;
		CurrentHp = MathF.Min(MaxHp, CurrentHp + real);
		_telemetry?.RecordHealing((int)real);
		SpawnFloatingText(WorldPosition + new Vector3(0f, 2.5f, 0f), $"+{(int)real} HP", new Color(0.28f, 0.96f, 0.48f));
	}

	public void ApplySlow(float factor, float duration)
	{
		_slowFactor = MathF.Max(_slowFactor, factor);
		_slowTimer = MathF.Max(_slowTimer, duration);
	}

	public void RecordPlayerDamageDealt(int amount, bool isSkill)
	{
		_telemetry?.RecordDamageDealt(amount, isSkill);
	}

	public IReadOnlyList<IHybridCombatTarget> GetAllTargets()
	{
		_targetBuffer.Clear();
		if (IsAlive) _targetBuffer.Add(this);
		for (int i = _combatants.Count - 1; i >= 0; i--)
		{
			HybridCombatant3D c = _combatants[i];
			if (c == null || !IsInstanceValid(c))
			{
				_combatants.RemoveAt(i);
				continue;
			}
			if (c.IsAlive) _targetBuffer.Add(c);
		}
		return _targetBuffer;
	}

	public IHybridCombatTarget FindNearestEnemy(IHybridCombatTarget requester, float maxDist)
	{
		IHybridCombatTarget best = null;
		float bestD2 = maxDist * maxDist;
		IReadOnlyList<IHybridCombatTarget> all = GetAllTargets();
		Vector3 origin = requester.WorldPosition;

		for (int i = 0; i < all.Count; i++)
		{
			IHybridCombatTarget t = all[i];
			if (t == null || t == requester || !t.IsAlive) continue;
			if (requester.TeamId != -1 && t.TeamId == requester.TeamId) continue;
			if (!_bushStealth.CanObserverSeeTarget(requester, t, all)) continue;
			float d2 = origin.DistanceSquaredTo(t.WorldPosition);
			if (d2 < bestD2)
			{
				bestD2 = d2;
				best = t;
			}
		}
		return best;
	}

	public HybridLootContainer3D FindNearestLoot(Vector3 fromPos, float maxDist)
	{
		HybridLootContainer3D best = null;
		float bestScore = -99999f;
		for (int i = _containers.Count - 1; i >= 0; i--)
		{
			HybridLootContainer3D c = _containers[i];
			if (c == null || !IsInstanceValid(c) || c.IsQueuedForDeletion())
			{
				_containers.RemoveAt(i);
				continue;
			}
			float d = fromPos.DistanceTo(c.GlobalPosition);
			if (d > maxDist) continue;
			float score = (int)c.SourceType * 16f - d;
			if (score > bestScore)
			{
				bestScore = score;
				best = c;
			}
		}
		return best;
	}

	public int GetBushPatchId(Vector3 pos) => _bushStealth.GetBushPatchId(pos);

	public bool IsPointInStealthBush(Vector3 pos) => _bushStealth.IsInBush(pos);

	public void NotifyCombatHit(IHybridCombatTarget attacker, IHybridCombatTarget victim, bool firedFromBush = false)
	{
		_bushStealth.NotifyCombatHit(attacker, victim, firedFromBush);

		if (attacker == this && victim != null && victim != this && victim.TeamId != TeamId && !_inAetherCoreProc && !_playerDead && !_matchEnded)
		{
			TriggerAetherCoreOnHit(victim);
		}
	}

	private void TriggerAetherCoreOnHit(IHybridCombatTarget primaryVictim)
	{
		_inAetherCoreProc = true;
		try
		{
			// 1. Loi Set Day Chuyen: danh thuong lan tia set sang toi da 2 muc tieu gan ke (<= 7.5m)
			if (_lastPlayerAttackWasBasic &&
				_aetherChainCoreCd <= 0f &&
				string.Equals(_activeAetherCoreId, "set_day_chuyen", StringComparison.OrdinalIgnoreCase))
			{
				_aetherChainCoreCd = 0.45f;
				Vector3 origin = primaryVictim.WorldPosition;
				float chainDmg = MathF.Max(18f, (Inventory.GetStat("ATTACK", 50f) * 0.35f + Inventory.GetStat("MAGIC_POWER", 0f) * 0.40f));
				IReadOnlyList<IHybridCombatTarget> all = GetAllTargets();
				var candidates = new List<(IHybridCombatTarget Target, float DistSq)>();
				for (int i = 0; i < all.Count; i++)
				{
					IHybridCombatTarget t = all[i];
					if (t == null || t == this || t == primaryVictim || !t.IsAlive || t.TeamId == TeamId) continue;
					float d2 = origin.DistanceSquaredTo(t.WorldPosition);
					if (d2 <= 7.5f * 7.5f)
						candidates.Add((t, d2));
				}
				candidates.Sort((a, b) => a.DistSq.CompareTo(b.DistSq));
				int hits = Math.Min(2, candidates.Count);
				for (int i = 0; i < hits; i++)
				{
					IHybridCombatTarget bounced = candidates[i].Target;
					bounced.ReceiveDamage(chainDmg, true, this, 0f, false, 0f, true, _playerInBush);
					SpawnUpgradeRingVfx(bounced.WorldPosition, new Color(0.45f, 0.85f, 1.0f));
				}
				if (hits > 0)
				{
					SpawnFloatingText(origin + new Vector3(0f, 2.5f, 0f), $"⚡ SÉT LAN x{hits}", new Color(0.55f, 0.90f, 1.0f));
				}
			}

			// 2. Loi Hoa Bao No: don chi mang tao vu no lua gay sat thuong vung (ban kinh 3.4m)
			if (_lastPlayerAttackWasCrit &&
				_aetherFireCoreCd <= 0f &&
				string.Equals(_activeAetherCoreId, "hoa_bao_no", StringComparison.OrdinalIgnoreCase))
			{
				_aetherFireCoreCd = 0.50f;
				Vector3 center = primaryVictim.WorldPosition;
				float blastDmg = 25f + (Inventory.GetStat("ATTACK", 50f) + Inventory.GetStat("MAGIC_POWER", 0f)) * 0.35f;
				IReadOnlyList<IHybridCombatTarget> all = GetAllTargets();
				for (int i = 0; i < all.Count; i++)
				{
					IHybridCombatTarget t = all[i];
					if (t == null || t == this || !t.IsAlive || t.TeamId == TeamId) continue;
					if (center.DistanceSquaredTo(t.WorldPosition) <= 3.4f * 3.4f)
					{
						t.ReceiveDamage(blastDmg, true, this, 0f, false, 0f, true, _playerInBush);
					}
				}
				SpawnUpgradeRingVfx(center, new Color(1.0f, 0.42f, 0.14f));
				SpawnFloatingText(center + new Vector3(0f, 2.6f, 0f), "🔥 HỎA BẠO NỔ!", new Color(1.0f, 0.56f, 0.18f));
			}
		}
		finally
		{
			_inAetherCoreProc = false;
		}
	}

	public CombatantVisibilityMode GetVisibilityForLocalPlayer(IHybridCombatTarget target)
	{
		return _bushStealth.GetVisibilityForLocalPlayer(target, TeamId, GetAllTargets());
	}

	public bool IsTargetVisibleToPlayerTeam(IHybridCombatTarget target)
	{
		return _bushStealth.CanTeamSeeTarget(TeamId, target, GetAllTargets());
	}

	public bool IsNodeVisibleToPlayer(Node targetNode)
	{
		return targetNode is IHybridCombatTarget target && IsTargetVisibleToPlayerTeam(target);
	}

	public bool CanNodeSeePlayer(Node observerNode)
	{
		if (observerNode is not IHybridCombatTarget observer) return false;
		return _bushStealth.CanObserverSeeTarget(observer, this, GetAllTargets());
	}

	public bool CanNodeTargetPlayerInRange(Node observerNode, float maxDist = 18f)
	{
		if (observerNode is not IHybridCombatTarget observer) return false;
		return FindNearestEnemy(observer, maxDist) == this;
	}

	public void DebugTriggerAoeHit(Node attackerNode, Node victimNode, float dmg = 20f)
	{
		if (attackerNode is not IHybridCombatTarget attacker || victimNode is not IHybridCombatTarget victim) return;
		SpawnAoe(attacker, attacker.TeamId, victim.WorldPosition, 2.5f, 0.0f, dmg, false, new Color(1f, 0.8f, 0.25f), 0f, 0f, false, false);
	}

	public StealthVisualStatus GetPlayerStealthStatus()
	{
		return _bushStealth.EvaluateOwnStealthStatus(this, GetAllTargets());
	}

	private void SyncPlayerStealthVisuals()
	{
		if (_playtestController == null || !IsInstanceValid(_playtestController)) return;
		if (!_playtestController.HasMethod("apply_stealth_visual_state")) return;

		StealthVisualStatus status = _bushStealth.EvaluateOwnStealthStatus(this, GetAllTargets());
		string reason = status.IsRevealedByEnemyInSameBush
			? "same_bush"
			: (status.IsRevealedByCombatHit ? "hit" : "");
		_playtestController.Call("apply_stealth_visual_state", status.IsInBush || HasActiveStealth, status.IsConcealed, status.IsRevealed, reason);
	}

	public IReadOnlyList<HybridDestructibleProp> GetDestructibleProps() => _destructibleProps;

	public HybridDestructibleProp LookupDestructibleByColliderId(ulong bodyInstanceId)
	{
		return _destructibleByBodyId.TryGetValue(bodyInstanceId, out HybridDestructibleProp prop) ? prop : null;
	}

	public HybridDestructibleProp FindNearestDestructibleProp(Vector3 fromPos, float maxDist)
	{
		HybridDestructibleProp best = null;
		float bestScore = -99999f;
		for (int i = 0; i < _destructibleProps.Count; i++)
		{
			HybridDestructibleProp p = _destructibleProps[i];
			if (p == null || !p.IsAlive || p.Kind == DestructiblePropKind.WoodenBarricade) continue;
			float d = fromPos.DistanceTo(p.WorldPosition);
			if (d > maxDist) continue;
			float priorityBonus = p.Kind switch
			{
				DestructiblePropKind.GoldenChest => 22f,
				DestructiblePropKind.IronChest => 12f,
				_ => 0f
			};
			float score = priorityBonus - d;
			if (score > bestScore)
			{
				bestScore = score;
				best = p;
			}
		}
		return best;
	}

	public Node3D CreatePropHpBar(Vector3 worldPos, DestructiblePropKind kind, out MeshInstance3D fillMesh)
	{
		var root = new Node3D();
		float barW = kind == DestructiblePropKind.GoldenChest ? 1.45f : 1.05f;

		var bg = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		bg.Mesh = new QuadMesh { Size = new Vector2(barW + 0.08f, 0.16f) };
		bg.MaterialOverride = new StandardMaterial3D
		{
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
			BillboardKeepScale = true,
			AlbedoColor = new Color(0.08f, 0.08f, 0.10f, 0.90f)
		};
		root.AddChild(bg);

		fillMesh = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off, Position = new Vector3(0f, 0f, 0.01f) };
		fillMesh.Mesh = new QuadMesh { Size = new Vector2(barW, 0.11f) };
		fillMesh.MaterialOverride = new StandardMaterial3D
		{
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
			BillboardKeepScale = true,
			AlbedoColor = kind == DestructiblePropKind.GoldenChest
				? new Color(1.0f, 0.84f, 0.18f)
				: (kind == DestructiblePropKind.IronChest ? new Color(0.98f, 0.66f, 0.22f) : new Color(0.88f, 0.56f, 0.28f))
		};
		root.AddChild(fillMesh);

		_vfxRoot?.AddChild(root);
		root.GlobalPosition = worldPos;
		return root;
	}

	public void SpawnBolt(
		IHybridCombatTarget attacker, int teamId, Vector3 origin, Vector3 dir,
		float speed, float rangeDist, float dmg, bool isMagic, Color color,
		bool piercing, float pctPen, bool applyAntiHeal, float slowPct, bool isSkillHit)
	{
		var proj = new HybridProjectile3D();
		_projectilesRoot.AddChild(proj);
		proj.GlobalPosition = origin;
		proj.SetupBolt(GetAllTargets, attacker, teamId, dir, speed, rangeDist, dmg, isMagic, color, piercing, pctPen, applyAntiHeal, slowPct, isSkillHit, GetDestructibleProps, LookupDestructibleByColliderId);
	}

	public void SpawnAoe(
		IHybridCombatTarget attacker, int teamId, Vector3 center, float radius,
		float delay, float dmg, bool isMagic, Color color, float slowPct,
		float pctPen, bool applyAntiHeal, bool isSkillHit)
	{
		var proj = new HybridProjectile3D();
		_projectilesRoot.AddChild(proj);
		proj.GlobalPosition = new Vector3(center.X, MathF.Max(0.05f, center.Y + 0.05f), center.Z);
		proj.SetupAoe(GetAllTargets, attacker, teamId, radius, delay, dmg, isMagic, color, slowPct, pctPen, applyAntiHeal, isSkillHit, GetDestructibleProps);
	}

	public void SpawnFloatingText(Vector3 pos, string txt, Color col)
	{
		if (_vfxRoot == null || !IsInstanceValid(_vfxRoot)) return;
		if (pos.DistanceSquaredTo(WorldPosition) > 48f * 48f) return;
		var lbl = new Label3D
		{
			Text = txt,
			Modulate = col,
			Billboard = BaseMaterial3D.BillboardModeEnum.Enabled,
			FontSize = 28,
			OutlineSize = 8
		};
		_vfxRoot.AddChild(lbl);
		lbl.GlobalPosition = pos;
		Tween tw = lbl.CreateTween();
		tw.TweenProperty(lbl, "global_position", pos + new Vector3(0f, 1.35f, 0f), 0.75);
		tw.Parallel().TweenProperty(lbl, "modulate:a", 0.0f, 0.75);
		tw.TweenCallback(Callable.From(lbl.QueueFree));
	}

	// --- Debug helpers ---
	public void DebugAddGold(int amount = 1000)
	{
		Inventory?.AddGold(amount);
		ToastRequested?.Invoke($"+{amount} Vàng (Test)");
	}

	public void DebugDropAirdropNearPlayer()
	{
		SpawnAirdrop(WorldPosition + new Vector3(0f, 0f, -4.5f));
	}

	public void DebugSpawnTestDeathBox()
	{
		var items = new List<HybridItemInstance>();
		string[] samples = { "wpn_crit_t3", "wpn_staff_burst_t4", "arm_thorn_t4", "acc_vamp_t2", "con_heal_scroll" };
		foreach (string sid in samples)
		{
			var inst = new HybridItemInstance(sid, sid == "con_heal_scroll" ? 2 : 1);
			inst.MarkAsDeathLoot(777, 999);
			items.Add(inst);
		}
		var dbox = new HybridLootContainer3D();
		dbox.SetupAsDeathBox(900, items, 200, 100, "Địch Test (Streak 3)");
		RegisterContainer(dbox, WorldPosition + new Vector3(2.2f, 0f, -1.6f));
		ToastRequested?.Invoke("Đã thả Hòm Xác Test ngay cạnh bạn!");
	}

	private void CacheMapMetadata()
	{
		_destructibleProps.Clear();
		_destructibleByBodyId.Clear();

		SceneTree tree = GetTree();
		if (tree == null) return;

		_bushStealth.BuildFromScene(tree, MapHalfExtent);
		DiscoverDestructibleMapProps(tree);
	}

	private void DiscoverDestructibleMapProps(SceneTree tree)
	{
		var seenNodeIds = new HashSet<ulong>();
		int nextPropId = 50000;

		void TryRegisterNode(Node n)
		{
			if (n is not Node3D n3 || !IsInstanceValid(n3)) return;
			ulong nid = n3.GetInstanceId();
			if (seenNodeIds.Contains(nid)) return;

			// Bo qua neu node cha da duoc dang ky lam prop pha huy
			Node parent = n3.GetParent();
			while (parent != null)
			{
				if (seenNodeIds.Contains(parent.GetInstanceId())) return;
				parent = parent.GetParent();
			}

			if (!TryClassifyDestructibleProp(n3, out DestructiblePropKind kind, out string lootTier))
				return;

			seenNodeIds.Add(nid);
			var prop = new HybridDestructibleProp(nextPropId++, n3, kind, lootTier, this, OnDestructiblePropBroken);
			_destructibleProps.Add(prop);
			foreach (ulong bodyId in prop.GetCollisionBodyIds())
				_destructibleByBodyId[bodyId] = prop;
		}

		// 1. Quet theo nhom chuan cua MapBuilder720
		foreach (Node n in tree.GetNodesInGroup("interactable_chest"))
			TryRegisterNode(n);
		foreach (Node n in tree.GetNodesInGroup("destructible_loot"))
			TryRegisterNode(n);

		// 2. Quet du phong cay scene (ho tro cac map thu cong dat trong Interactables720 / Ruong_Va_ThungDo)
		Node root = tree.CurrentScene;
		if (root != null)
			ScanTreeForFallbackProps(root, TryRegisterNode);

		GD.Print($"[HybridMatchDirector] Discovered {_destructibleProps.Count} destructible chests/crates/barrels on map.");
	}

	private void ScanTreeForFallbackProps(Node node, Action<Node> tryRegister)
	{
		if (node == null || node == this) return;
		if (node is Node3D n3)
		{
			if (n3.HasMeta("interactable_kind") || IsNamedLikeDestructibleProp(n3))
			{
				tryRegister(n3);
				return;
			}
		}
		foreach (Node ch in node.GetChildren())
			ScanTreeForFallbackProps(ch, tryRegister);
	}

	private static bool IsNamedLikeDestructibleProp(Node3D n)
	{
		string nm = n.Name.ToString().ToLowerInvariant();
		string scenePath = n.SceneFilePath?.ToLowerInvariant() ?? "";
		return scenePath.Contains("10_iron_chest")
			|| scenePath.Contains("12_gold_chest")
			|| scenePath.Contains("08_wooden_crate")
			|| scenePath.Contains("09_wooden_barrel")
			|| scenePath.Contains("17_wooden_barricade")
			|| nm.StartsWith("ironchest")
			|| nm.StartsWith("goldenchest")
			|| nm.StartsWith("crate_")
			|| nm.StartsWith("barrel_")
			|| nm.StartsWith("woodenbarricade");
	}

	private static bool TryClassifyDestructibleProp(Node3D n, out DestructiblePropKind kind, out string lootTier)
	{
		lootTier = n.HasMeta("loot_tier") ? n.GetMeta("loot_tier").AsString() : "normal";

		if (n.HasMeta("interactable_kind"))
		{
			string ik = n.GetMeta("interactable_kind").AsString().ToLowerInvariant();
			switch (ik)
			{
				case "golden_chest":
					kind = DestructiblePropKind.GoldenChest;
					lootTier = "golden";
					return true;
				case "normal_chest":
				case "iron_chest":
					kind = DestructiblePropKind.IronChest;
					return true;
				case "wooden_crate":
					kind = DestructiblePropKind.WoodenCrate;
					return true;
				case "wooden_barrel":
					kind = DestructiblePropKind.WoodenBarrel;
					return true;
				case "wooden_barricade":
					kind = DestructiblePropKind.WoodenBarricade;
					return true;
			}
		}

		string nm = n.Name.ToString().ToLowerInvariant();
		string sp = n.SceneFilePath?.ToLowerInvariant() ?? "";
		if (nm.Contains("gold") && nm.Contains("chest") || sp.Contains("12_gold_chest"))
		{
			kind = DestructiblePropKind.GoldenChest;
			lootTier = "golden";
			return true;
		}
		if (nm.Contains("chest") || sp.Contains("10_iron_chest"))
		{
			kind = DestructiblePropKind.IronChest;
			return true;
		}
		if (nm.Contains("crate") || sp.Contains("08_wooden_crate"))
		{
			kind = DestructiblePropKind.WoodenCrate;
			return true;
		}
		if (nm.Contains("barrel") || sp.Contains("09_wooden_barrel"))
		{
			kind = DestructiblePropKind.WoodenBarrel;
			return true;
		}
		if (nm.Contains("barricade") || sp.Contains("17_wooden_barricade"))
		{
			kind = DestructiblePropKind.WoodenBarricade;
			return true;
		}

		kind = DestructiblePropKind.WoodenCrate;
		return false;
	}

	private void OnDestructiblePropBroken(HybridDestructibleProp prop, IHybridCombatTarget breaker)
	{
		Vector3 pos = prop.WorldPosition;
		SpawnPropBreakVfx(pos, prop.Kind);

		string[] cores = { "wpn_core_t1", "arm_core_t1", "bot_core_t1", "acc_core_t1" };
		string[] recoveryCons = { "con_heal_scroll", "con_mana_potion" };
		string[] tacticalCons = { "con_speed_scroll", "con_shield_ward", "con_tactical_scroll", "con_stealth_pot" };
		string[] allCons = { "con_heal_scroll", "con_mana_potion", "con_speed_scroll", "con_shield_ward", "con_tactical_scroll", "con_stealth_pot" };
		string[] t2Pool = { "wpn_crit_t2", "wpn_lethality_t2", "wpn_staff_t2", "arm_phys_t2", "arm_mres_t2", "arm_hpcdr_t2", "bot_atk_t2", "bot_magic_t2", "bot_cdr_t2", "acc_vamp_t2", "acc_burst_t2" };
		string[] t3Pool = { "wpn_crit_t3", "wpn_lethality_t3", "wpn_staff_t3", "arm_phys_t3", "arm_mres_t3", "bot_atk_t3", "bot_magic_t3", "acc_vamp_t3", "acc_burst_t3" };
		string[] t4Pool = { "wpn_crit_pierce_t4", "wpn_leth_execute_t4", "wpn_staff_burst_t4", "arm_thorn_t4", "arm_sunfire_t4", "arm_mbarrier_t4", "acc_revive_t4", "acc_stasis_t4" };

		var items = new List<HybridItemInstance>();
		int gold = 0;
		string dropTitle = "Đồ Rơi Từ Thùng";
		Color glowCol = new(0.42f, 0.90f, 1.0f);

		switch (prop.Kind)
		{
			case DestructiblePropKind.GoldenChest:
				gold = _rng.Next(260, 385);
				items.Add(new HybridItemInstance(t3Pool[_rng.Next(t3Pool.Length)], 1));
				items.Add(new HybridItemInstance(_rng.NextDouble() < 0.45 ? t4Pool[_rng.Next(t4Pool.Length)] : t2Pool[_rng.Next(t2Pool.Length)], 1));
				// Bo vat pham phu tro day du: Binh Hoi Mau + Binh Mana + Giap Ao/Chien Thuat + Tang Toc/Nguy Trang
				items.Add(new HybridItemInstance("con_heal_scroll", 2));
				items.Add(new HybridItemInstance("con_mana_potion", 2));
				items.Add(new HybridItemInstance(_rng.NextDouble() < 0.5 ? "con_shield_ward" : "con_tactical_scroll", 1));
				items.Add(new HybridItemInstance(_rng.NextDouble() < 0.6 ? "con_speed_scroll" : "con_stealth_pot", 1));
				dropTitle = "Kho Báu Hoàng Kim";
				glowCol = new Color(1.0f, 0.85f, 0.22f);
				SpawnFloatingText(pos + new Vector3(0f, 2.2f, 0f), "✨ VỠ RƯƠNG HOÀNG KIM!", glowCol);
				if (breaker == this)
				{
					ToastRequested?.Invoke("Đã đập vỡ Rương Hoàng Kim! Rơi trang bị bậc cao + Bình Máu/Mana & Cuộn Chiến Thuật!");
					_telemetry?.AddExternalLog("LOOT", "Đập vỡ Rương Hoàng Kim — rơi trang bị hiếm & vật phẩm phụ trợ!", MatchLogCategory.System, "#FBBF24", "★");
				}
				break;

			case DestructiblePropKind.IronChest:
				bool highTier = prop.LootTier == "high";
				gold = highTier ? _rng.Next(170, 265) : _rng.Next(115, 205);
				items.Add(new HybridItemInstance(cores[_rng.Next(cores.Length)], 1));
				if (highTier)
				{
					items.Add(new HybridItemInstance(_rng.NextDouble() < 0.30 ? t3Pool[_rng.Next(t3Pool.Length)] : t2Pool[_rng.Next(t2Pool.Length)], 1));
					items.Add(new HybridItemInstance("con_heal_scroll", _rng.Next(1, 3)));
					items.Add(new HybridItemInstance("con_mana_potion", 1));
					items.Add(new HybridItemInstance(tacticalCons[_rng.Next(tacticalCons.Length)], 1));
					dropTitle = "Đồ Rương Cao Cấp";
					glowCol = new Color(1.0f, 0.78f, 0.28f);
				}
				else
				{
					if (_rng.NextDouble() < 0.55)
						items.Add(new HybridItemInstance(t2Pool[_rng.Next(t2Pool.Length)], 1));
					// Moi Ruong Sat luon roi ca 1 binh hoi phuc (Mau/Mana) va 1 cuon chien thuat (Tang Toc/Giap Ao/Chien Thuat/Nguy Trang)
					items.Add(new HybridItemInstance(recoveryCons[_rng.Next(recoveryCons.Length)], _rng.Next(1, 3)));
					items.Add(new HybridItemInstance(tacticalCons[_rng.Next(tacticalCons.Length)], 1));
					dropTitle = "Đồ Từ Rương Sắt";
					glowCol = new Color(0.96f, 0.76f, 0.34f);
				}
				SpawnFloatingText(pos + new Vector3(0f, 2.0f, 0f), "💥 VỠ RƯƠNG!", glowCol);
				break;

			case DestructiblePropKind.WoodenBarricade:
				gold = _rng.Next(35, 75);
				if (_rng.NextDouble() < 0.65)
				{
					string[] barPool = { "con_heal_scroll", "con_mana_potion", "con_speed_scroll", "con_shield_ward" };
					items.Add(new HybridItemInstance(barPool[_rng.Next(barPool.Length)], 1));
				}
				dropTitle = "Vật Tư Rào Gỗ";
				glowCol = new Color(0.88f, 0.68f, 0.38f);
				SpawnFloatingText(pos + new Vector3(0f, 1.9f, 0f), "💥 PHÁ RÀO GỖ!", glowCol);
				break;

			default: // WoodenCrate / WoodenBarrel
				gold = _rng.Next(50, 110);
				if (_rng.NextDouble() < 0.92)
				{
					string firstCon = allCons[_rng.Next(allCons.Length)];
					items.Add(new HybridItemInstance(firstCon, 1));
					if (_rng.NextDouble() < 0.38)
					{
						string secondCon = firstCon is "con_heal_scroll" or "con_mana_potion"
							? tacticalCons[_rng.Next(tacticalCons.Length)]
							: recoveryCons[_rng.Next(recoveryCons.Length)];
						items.Add(new HybridItemInstance(secondCon, 1));
					}
				}
				double eqRoll = _rng.NextDouble();
				if (eqRoll < 0.16)
					items.Add(new HybridItemInstance(t2Pool[_rng.Next(t2Pool.Length)], 1));
				else if (eqRoll < 0.72)
					items.Add(new HybridItemInstance(cores[_rng.Next(cores.Length)], 1));
				dropTitle = prop.Kind == DestructiblePropKind.WoodenBarrel ? "Đồ Từ Thùng Rượu" : "Đồ Từ Thùng Gỗ";
				glowCol = new Color(0.45f, 0.90f, 1.0f);
				SpawnFloatingText(pos + new Vector3(0f, 1.85f, 0f), "💥 VỠ THÙNG!", new Color(0.95f, 0.78f, 0.42f));
				break;
		}

		var drop = new HybridLootContainer3D();
		drop.SetupAsGround(items, gold, dropTitle, glowCol, popOut: true);
		RegisterContainer(drop, pos);
	}

	private void SpawnPropBreakVfx(Vector3 pos, DestructiblePropKind kind)
	{
		if (_vfxRoot == null || !IsInstanceValid(_vfxRoot)) return;

		Color shardCol = kind switch
		{
			DestructiblePropKind.GoldenChest => new Color(1.0f, 0.84f, 0.22f),
			DestructiblePropKind.IronChest => new Color(0.68f, 0.52f, 0.30f),
			_ => new Color(0.66f, 0.44f, 0.22f)
		};

		// Vong no nhe tren mat san
		SpawnUpgradeRingVfx(new Vector3(pos.X, MathF.Max(0.05f, pos.Y), pos.Z), shardCol);

		// 6 manh vo go/kim loai vang ra va mo dan
		int shardCount = kind == DestructiblePropKind.GoldenChest ? 8 : 6;
		for (int i = 0; i < shardCount; i++)
		{
			var shard = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
			float sz = 0.16f + (float)_rng.NextDouble() * 0.14f;
			shard.Mesh = new BoxMesh { Size = new Vector3(sz, sz * 0.65f, sz * 1.4f) };
			var smat = new StandardMaterial3D
			{
				Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
				AlbedoColor = shardCol
			};
			shard.MaterialOverride = smat;
			_vfxRoot.AddChild(shard);

			Vector3 startPos = pos + new Vector3(0f, 0.45f, 0f);
			shard.GlobalPosition = startPos;
			float ang = (float)(i * (Math.PI * 2.0 / shardCount) + _rng.NextDouble() * 0.45);
			float dist = 1.1f + (float)_rng.NextDouble() * 1.3f;
			Vector3 endPos = pos + new Vector3(MathF.Cos(ang) * dist, 0.12f, MathF.Sin(ang) * dist);
			Vector3 peakPos = (startPos + endPos) * 0.5f + new Vector3(0f, 0.9f + (float)_rng.NextDouble() * 0.5f, 0f);

			Tween tw = shard.CreateTween();
			tw.TweenProperty(shard, "global_position", peakPos, 0.16).SetEase(Tween.EaseType.Out);
			tw.TweenProperty(shard, "global_position", endPos, 0.24).SetEase(Tween.EaseType.In);
			tw.Parallel().TweenProperty(shard, "rotation", new Vector3(3.2f, 4.5f, 2.8f), 0.40);
			tw.Parallel().TweenProperty(smat, "albedo_color:a", 0.0f, 0.40);
			tw.TweenCallback(Callable.From(shard.QueueFree));
		}
	}

	private void SpawnMonsters()
	{
		for (int i = 0; i < MonsterCatalog.AllSpawns.Length; i++)
			SpawnSingleMonster(MonsterCatalog.AllSpawns[i]);
	}

	private void SpawnSingleMonster(MonsterSpawnDefinition def, Vector3? exactPos = null)
	{
		if (def == null) return;
		Vector3 spawnPos = exactPos ?? ResolveSafeMonsterSpawn(def.SpawnXz);
		var mob = new HybridCombatant3D();
		mob.InitializeMonster(this, 900 + _rng.Next(10000), def, ClampWorldPos(spawnPos));
		mob.Died += OnCombatantDied;
		_combatantsRoot.AddChild(mob);
		_combatants.Add(mob);
	}

	private Vector3 ResolveSafeMonsterSpawn(Vector2 targetXz)
	{
		if (_playtestController != null && IsInstanceValid(_playtestController) &&
			_playtestController.HasMethod("_find_safe_teleport_pos"))
		{
			Variant safeVar = _playtestController.Call("_find_safe_teleport_pos", targetXz.X, targetXz.Y);
			if (safeVar.VariantType == Variant.Type.Vector3)
				return ClampWorldPos(safeVar.AsVector3());
		}
		return ClampWorldPos(new Vector3(targetXz.X, 0.05f, targetXz.Y));
	}

	private void SpawnBots()
	{
		int pid = 2;

		// Neu choi Duo / Squad -> spawn dong doi AI that di chung Team 1
		int teamSize = GameSettings.Instance.SelectedMatchMode.GetTeamSize();
		(string Name, HeroClassType ClassType, Vector2 Offset)[] allies =
		{
			("MinhHuy", HeroClassType.Warrior,  new Vector2(-6f, -4f)),
			("LinhChi", HeroClassType.Mage,     new Vector2(6f, -4f)),
			("PhongVu", HeroClassType.Archer,   new Vector2(0f, -8f))
		};
		for (int i = 0; i < teamSize - 1 && i < allies.Length; i++)
		{
			var a = allies[i];
			Vector3 pos = ClampWorldPos(new Vector3(4f + a.Offset.X, 0f, -65f + a.Offset.Y));
			var ally = new HybridCombatant3D();
			ally.Initialize(this, pid++, TeamId, a.Name, a.ClassType, false, pos);
			ally.Died += OnCombatantDied;
			_combatantsRoot.AddChild(ally);
			_combatants.Add(ally);
		}

		// Spawn 11 AI Bot dich rai khap Map720 (moi bot 1 team rieng)
		int enemyTeamId = 10;
		foreach (var cfg in EnemyBotSpawns)
		{
			var bot = new HybridCombatant3D();
			bot.Initialize(this, pid++, enemyTeamId++, cfg.Name, cfg.ClassType, false, ClampWorldPos(new Vector3(cfg.SpawnXz.X, 0f, cfg.SpawnXz.Y)));
			bot.Died += OnCombatantDied;
			_combatantsRoot.AddChild(bot);
			_combatants.Add(bot);
		}
		_nextBotUid = pid;
	}

	public void SpawnAirdrop(Vector3? customPos = null)
	{
		Vector3 dropPos;
		if (customPos.HasValue)
		{
			dropPos = ClampWorldPos(customPos.Value);
		}
		else
		{
			Vector2 c = SafeZone.HasNextZone ? SafeZone.NextCenterXz : SafeZone.CenterXz;
			float r = (SafeZone.HasNextZone ? SafeZone.NextRadius : SafeZone.CurrentRadius) * 0.60f;
			float ang = (float)(_rng.NextDouble() * Math.PI * 2.0);
			float dist = MathF.Sqrt((float)_rng.NextDouble()) * MathF.Max(10f, r);
			dropPos = ClampWorldPos(new Vector3(c.X + MathF.Cos(ang) * dist, 0f, c.Y + MathF.Sin(ang) * dist));
		}

		string[] redPool = { "wpn_red_dragonblade", "arm_red_titan" };
		string[] t4Pool = { "wpn_crit_pierce_t4", "wpn_staff_burst_t4", "arm_thorn_t4", "acc_revive_t4" };
		var items = new List<HybridItemInstance>
		{
			new(redPool[_rng.Next(redPool.Length)], 1),
			new(t4Pool[_rng.Next(t4Pool.Length)], 1),
			new("con_heal_scroll", 2),
			new("con_mana_potion", 2),
			new("con_shield_ward", 1),
			new("con_tactical_scroll", 1)
		};

		var crate = new HybridLootContainer3D();
		crate.SetupAsAirdrop(items, 380, true);
		RegisterContainer(crate, dropPos);
		KillFeedPushed?.Invoke("✈ HÒM THÍNH ĐỎ", $"({dropPos.X:F0}, {dropPos.Z:F0})", "Trang Bị Đỏ");
		_telemetry?.AddExternalLog("AIRDROP", $"Hòm Thính Đỏ rơi tại ({dropPos.X:F0}, {dropPos.Z:F0})", MatchLogCategory.System, "#F87171", "✈");
	}

	private void RegisterContainer(HybridLootContainer3D container, Vector3 pos)
	{
		container.ContainerDepleted += OnContainerDepleted;
		_containersRoot.AddChild(container);
		container.GlobalPosition = ClampWorldPos(new Vector3(pos.X, MathF.Max(0f, pos.Y), pos.Z));
		_containers.Add(container);
	}

	private void OnContainerDepleted(HybridLootContainer3D container)
	{
		_containers.Remove(container);
		if (ActiveContainer == container)
			SetActiveContainer(null);
	}

	private void UpdateNearbyLootContainer()
	{
		Vector3 pPos = WorldPosition;
		HybridLootContainer3D best = null;

		for (int i = _containers.Count - 1; i >= 0; i--)
		{
			HybridLootContainer3D c = _containers[i];
			if (c == null || !IsInstanceValid(c) || c.IsQueuedForDeletion())
			{
				_containers.RemoveAt(i);
				continue;
			}
			float dist = new Vector2(pPos.X - c.GlobalPosition.X, pPos.Z - c.GlobalPosition.Z).Length();
			if (dist > c.InteractRadius) continue;

			// Auto-loot Vang & Vat pham phu tro khi buoc vao vung 2.8m (chi goi khi thuc su con Vang / Tieu hao)
			if (c.HasAutoLootableContent(true))
			{
				var res = c.AutoLootFor(Inventory, true);
				if (res.GoldGained > 0)
				{
					SpawnFloatingText(pPos + new Vector3(0f, 2.5f, 0f), $"+{res.GoldGained} VÀNG", new Color(1f, 0.86f, 0.25f));
					_telemetry?.RecordLootPicked(1);
				}
				for (int ci = 0; ci < res.ConsumablesGained.Count; ci++)
				{
					HybridItemInstance con = res.ConsumablesGained[ci];
					string conName = con.GetData()?.Name ?? "Vật Phẩm";
					_telemetry?.AddHybridConsumableToBackpack(con.ItemId, conName, con.StackCount);
					Color conCol = con.ItemId.ToLowerInvariant() switch
					{
						"con_mana_potion" => new Color(0.36f, 0.78f, 1.0f),
						"con_speed_scroll" => new Color(0.32f, 0.96f, 0.96f),
						"con_shield_ward" => new Color(0.76f, 0.92f, 1.0f),
						"con_tactical_scroll" => new Color(1.0f, 0.86f, 0.36f),
						"con_stealth_pot" => new Color(0.78f, 0.56f, 1.0f),
						_ => new Color(0.42f, 0.96f, 0.58f)
					};
					SpawnFloatingText(pPos + new Vector3(0f, 2.85f + ci * 0.42f, 0f), $"+{con.StackCount} {conName}", conCol);
				}
			}

			if (!IsInstanceValid(c) || c.IsQueuedForDeletion() || c.LootItems.Count == 0)
				continue;

			// Uu tien: DeathBox (3) > Airdrop (2) > Chest (1) > Ground (0)
			if (best == null || c.SourceType > best.SourceType)
				best = c;
			else if (c.SourceType == best.SourceType && pPos.DistanceSquaredTo(c.GlobalPosition) < pPos.DistanceSquaredTo(best.GlobalPosition))
				best = c;
		}

		if (best != ActiveContainer)
			SetActiveContainer(best);
	}

	private void SetActiveContainer(HybridLootContainer3D container)
	{
		if (ActiveContainer != null && IsInstanceValid(ActiveContainer))
			ActiveContainer.LootChanged -= OnActiveContainerLootChanged;

		ActiveContainer = container;

		if (ActiveContainer != null && IsInstanceValid(ActiveContainer))
			ActiveContainer.LootChanged += OnActiveContainerLootChanged;

		SyncActiveContainerToTelemetry();
		ActiveContainerChanged?.Invoke(ActiveContainer);
	}

	private void OnActiveContainerLootChanged(HybridLootContainer3D _)
	{
		SyncActiveContainerToTelemetry();
	}

	private void SyncActiveContainerToTelemetry()
	{
		if (_telemetry == null) return;
		if (ActiveContainer == null || !IsInstanceValid(ActiveContainer) || ActiveContainer.LootItems.Count == 0)
		{
			_telemetry.SyncNearbyGroundLoot(string.Empty, Array.Empty<MatchItemStack>());
			return;
		}

		var synced = new List<MatchItemStack>(ActiveContainer.LootItems.Count);
		foreach (HybridItemInstance inst in ActiveContainer.LootItems)
		{
			MatchItemStack stack = ConvertHybridInstanceToMatchStack(inst);
			if (stack != null) synced.Add(stack);
		}
		_telemetry.SyncNearbyGroundLoot(ActiveContainer.ContainerTitle, synced);
	}

	private void SyncEquippedGearToTelemetry()
	{
		if (_telemetry == null || Inventory == null) return;

		var gearMap = new Dictionary<string, MatchItemStack>(StringComparer.OrdinalIgnoreCase);
		foreach (var kv in Inventory.Equipped)
		{
			if (kv.Value == null) continue;
			string slotKey = MapHybridCategoryToGearSlot(kv.Key);
			if (string.IsNullOrEmpty(slotKey)) continue;
			MatchItemStack stack = ConvertHybridInstanceToMatchStack(kv.Value);
			if (stack != null) gearMap[slotKey] = stack;
		}
		_telemetry.SyncEquippedGearFromHybrid(gearMap);
	}

	public void PickConsumablesFromActiveContainer()
	{
		if (ActiveContainer == null || !IsInstanceValid(ActiveContainer)) return;
		var res = ActiveContainer.AutoLootFor(Inventory, true);
		for (int ci = 0; ci < res.ConsumablesGained.Count; ci++)
		{
			HybridItemInstance con = res.ConsumablesGained[ci];
			string conName = con.GetData()?.Name ?? "Vật Phẩm";
			_telemetry?.AddHybridConsumableToBackpack(con.ItemId, conName, con.StackCount);
			SpawnFloatingText(WorldPosition + new Vector3(0f, 2.85f + ci * 0.42f, 0f), $"+{con.StackCount} {conName}", new Color(0.45f, 0.96f, 0.68f));
		}
		SyncActiveContainerToTelemetry();
	}

	private (bool Success, string Feedback) TryLootActiveContainerItem(string uidOrId)
	{
		if (ActiveContainer == null || !IsInstanceValid(ActiveContainer) || ActiveContainer.LootItems.Count == 0)
			return (false, "Không có vật phẩm / rương nào gần đây để nhặt.");

		HybridItemInstance target = ActiveContainer.LootItems.FirstOrDefault(x =>
			string.Equals(x.Uid, uidOrId, StringComparison.OrdinalIgnoreCase) ||
			string.Equals(x.ItemId, uidOrId, StringComparison.OrdinalIgnoreCase)) ?? ActiveContainer.LootItems[0];

		HybridItemDefinition def = target.GetData();
		string itemName = def?.Name ?? target.ItemId;

		if (def?.Category == "CONSUMABLE")
		{
			var res = ActiveContainer.AutoLootFor(Inventory, true);
			foreach (HybridItemInstance con in res.ConsumablesGained)
				_telemetry?.AddHybridConsumableToBackpack(con.ItemId, con.GetData()?.Name ?? "Vật Phẩm", con.StackCount);
			SyncActiveContainerToTelemetry();
			return (true, $"Đã nhặt {itemName}!");
		}

		bool swapped = ActiveContainer.SwapItem(target.Uid, Inventory);
		if (!swapped)
			return (false, "Không thể đổi trang bị từ rương này.");

		_telemetry?.RecordLootPicked(1);
		SyncEquippedGearToTelemetry();
		SyncActiveContainerToTelemetry();
		return (true, $"Đã trang bị {itemName} từ {ActiveContainer.ContainerTitle}!");
	}

	private void DropPlayerConsumableToGround(MatchItemStack stack)
	{
		if (stack == null || stack.Quantity <= 0) return;

		string hybridId = stack.ItemId.ToLowerInvariant() switch
		{
			"big_hp_potion" => "con_heal_scroll",
			"mana_potion" => "con_mana_potion",
			"speed_charm" => "con_speed_scroll",
			"tactical_scroll" => "con_tactical_scroll",
			_ => HybridItemDatabase.Instance.GetItem(stack.ItemId) != null ? stack.ItemId : "con_heal_scroll"
		};

		// Tha vat pham 3D that cach chan nhan vat 3.3m (> InteractRadius 2.8m) de khong bi auto-loot hut nguoc lai ngay lap tuc
		Vector3 fwd = GetPlayerAimDirection3D();
		if (fwd.LengthSquared() < 0.01f) fwd = Vector3.Forward;
		Vector3 dropPos = WorldPosition + fwd.Normalized() * 3.3f;

		var drop = new HybridLootContainer3D();
		drop.SetupAsGround(
			new List<HybridItemInstance> { new(hybridId, stack.Quantity) },
			0,
			$"Vật phẩm thả: {stack.Name}",
			new Color(0.45f, 0.90f, 1.0f),
			popOut: true);
		RegisterContainer(drop, dropPos);
	}

	private static string MapHybridCategoryToGearSlot(string category) => category?.ToUpperInvariant() switch
	{
		"WEAPON" => "weapon",
		"ARMOR" => "chest",
		"BOOTS" => "boots",
		"ACCESSORY" => "necklace",
		_ => null
	};

	private static MatchItemStack ConvertHybridInstanceToMatchStack(HybridItemInstance inst)
	{
		HybridItemDefinition def = inst?.GetData();
		if (def == null) return null;

		bool isCons = string.Equals(def.Category, "CONSUMABLE", StringComparison.OrdinalIgnoreCase);
		string slotKey = MapHybridCategoryToGearSlot(def.Category);
		ItemRarity rarity = def.Tier switch
		{
			<= 1 => ItemRarity.Common,
			2 => ItemRarity.Uncommon,
			3 => ItemRarity.Rare,
			4 => ItemRarity.Epic,
			_ => ItemRarity.Legendary
		};

		string iconPath = def.Category.ToUpperInvariant() switch
		{
			"WEAPON" => "res://assets/ui/icons/items/gold_hammer.png",
			"ARMOR" => "res://assets/ui/icons/items/rune_cloak.png",
			"BOOTS" => "res://assets/ui/icons/items/speed_charm.png",
			"ACCESSORY" => "res://assets/ui/icons/items/tactical_scroll.png",
			_ => def.Id.ToLowerInvariant() switch
			{
				"con_heal_scroll" => "res://assets/ui/icons/items/big_hp_potion.png",
				"con_mana_potion" => "res://assets/ui/icons/items/mana_potion.png",
				"con_speed_scroll" => "res://assets/ui/icons/items/speed_charm.png",
				"con_shield_ward" or "con_tactical_scroll" => "res://assets/ui/icons/items/tactical_scroll.png",
				"con_stealth_pot" => "res://assets/ui/icons/items/rune_cloak.png",
				_ => "res://assets/ui/icons/items/big_hp_potion.png"
			}
		};

		string statLine = HybridItemDatabase.SummarizeStats(def.Stats);
		string passiveLine = HybridItemDatabase.GetPassiveDescription(def.PassiveId);
		string desc = string.IsNullOrEmpty(passiveLine)
			? (string.IsNullOrEmpty(statLine) ? "Trang bị đấu trường." : statLine)
			: $"{statLine}\nNội tại: {passiveLine}";

		string typeLabel = isCons
			? "Consumable"
			: $"{HybridItemDatabase.GetTierName(def.Tier)} • {(HybridItemDatabase.SlotLabels.TryGetValue(def.Category, out string sl) ? sl : def.Category)}";

		return new MatchItemStack(
			def.Id,
			def.Name,
			typeLabel,
			rarity,
			desc,
			isCons ? def.ActiveCooldown : 0f,
			inst.StackCount,
			iconPath,
			isCons,
			isCons ? HiddenItemTag.Consumable : HiddenItemTag.Equipment,
			slotKey,
			inst.Uid);
	}

	private void OnCombatantDied(HybridCombatant3D victim, IHybridCombatTarget killer, string weaponLabel)
	{
		Vector3 dropPos = new(victim.GlobalPosition.X, 0f, victim.GlobalPosition.Z);

		if (victim.IsMonster)
		{
			bool isBoss = victim.IsBoss;
			int rewardGold = isBoss ? 450 : 180;
			int rewardExp = isBoss ? 120 : 45;
			if (killer != null && !killer.IsMonster && killer.Inventory != null)
				killer.Inventory.AddGold(rewardGold);
			if (killer == this)
			{
				_telemetry?.AddHeroExp(rewardExp);
				SpawnFloatingText(WorldPosition + new Vector3(0f, 2.7f, 0f), $"+{rewardGold}G | +{rewardExp} EXP", new Color(1f, 0.86f, 0.28f));
			}

			var bag = new HybridLootContainer3D();
			if (isBoss)
			{
				string[] t3Pool = { "wpn_crit_t3", "wpn_lethality_t3", "wpn_staff_t3", "arm_phys_t3", "arm_mres_t3", "bot_atk_t3", "bot_magic_t3", "acc_vamp_t3", "acc_burst_t3" };
				string[] t4Pool = { "wpn_crit_pierce_t4", "wpn_leth_execute_t4", "wpn_staff_burst_t4", "arm_thorn_t4", "arm_sunfire_t4", "arm_mbarrier_t4", "acc_revive_t4", "acc_stasis_t4" };
				bag.SetupAsGround(new List<HybridItemInstance>
				{
					new(t4Pool[_rng.Next(t4Pool.Length)], 1),
					new(t3Pool[_rng.Next(t3Pool.Length)], 1),
					new("con_heal_scroll", 2),
					new("con_mana_potion", 2),
					new("con_tactical_scroll", 1)
				}, 260, $"Kho Báu Boss: {victim.DisplayName}", new Color(1.0f, 0.82f, 0.20f), popOut: true);
				string bossKiller = killer?.DisplayName ?? "Đấu Sĩ";
				KillFeedPushed?.Invoke($"👑 {bossKiller}", $"BOSS {victim.DisplayName}", weaponLabel);
				if (killer == this)
					ToastRequested?.Invoke($"👑 Đã hạ gục BOSS {victim.DisplayName}! Rơi trang bị bậc T3-T4 & 260 Vàng!");
			}
			else
			{
				string[] cores = { "wpn_core_t1", "arm_core_t1", "bot_core_t1", "acc_core_t1" };
				bag.SetupAsGround(new List<HybridItemInstance>
				{
					new(cores[_rng.Next(cores.Length)], 1),
					new("con_heal_scroll", 1),
					new("con_mana_potion", 1)
				}, 120, $"Đồ Rơi: {victim.DisplayName}", new Color(0.45f, 0.94f, 0.62f), popOut: true);
			}

			RegisterContainer(bag, dropPos);
			if (victim.MonsterDef != null)
				_monsterRespawns.Add((victim.MonsterDef, victim.HomePosition, isBoss ? 50f : 24f));
			_combatants.Remove(victim);
			victim.QueueFree();
			return;
		}

		int shutdownBonus = victim.KillStreak >= 7 ? 450 : (victim.KillStreak >= 5 ? 250 : (victim.KillStreak >= 3 ? 100 : 0));
		string killerName = killer?.DisplayName ?? "Vòng Bo";
		if (killer == this)
		{
			_playerKills++;
			_playerKillStreak++;
			_telemetry?.RecordPlayerKill(victim.DisplayName, weaponLabel);
		}
		else if (killer is HybridCombatant3D botKiller)
		{
			botKiller.Kills++;
			botKiller.KillStreak++;
		}

		KillFeedPushed?.Invoke(killerName, victim.DisplayName, weaponLabel);

		var pack = victim.Inventory.ExtractAllLootOnDeath();
		var dbox = new HybridLootContainer3D();
		dbox.SetupAsDeathBox(pack.VictimGold, pack.DroppedItems, 200, shutdownBonus, victim.DisplayName);
		RegisterContainer(dbox, dropPos);

		_combatants.Remove(victim);
		victim.QueueFree();

		CallDeferred(nameof(CheckVictoryRoyale));
	}

	private void CheckVictoryRoyale()
	{
		if (_matchEnded || _playerDead) return;
		int enemySurvivors = 0;
		foreach (HybridCombatant3D c in _combatants)
		{
			if (c != null && IsInstanceValid(c) && !c.IsMonster && c.IsAlive && c.TeamId != TeamId)
				enemySurvivors++;
		}
		if (enemySurvivors == 0)
		{
			_matchEnded = true;
			_telemetry?.AddExternalLog("VICTORY", $"TOP #1 CHIẾN THẮNG SINH TỒN ({_playerKills} hạ gục)!", MatchLogCategory.Eliminations, "#FBBF24", "🏆");
			GrantEndOfMatchRewards(true, 1);
			SyncTelemetryToHud();
			MatchEnded?.Invoke(true, 1, _playerKills);
		}
	}

	private void GrantEndOfMatchRewards(bool victory, int rank)
	{
		if (_matchRewardsGranted)
		{
			_telemetry?.SetMatchOutcome(victory, rank);
			return;
		}
		_matchRewardsGranted = true;

		int baseGold = victory ? 600 : (rank <= 3 ? 380 : (rank <= 6 ? 240 : 140));
		int baseTokens = victory ? 25 : (rank <= 3 ? 14 : (rank <= 6 ? 8 : 4));
		float baseExp = victory ? 55f : (rank <= 3 ? 35f : (rank <= 6 ? 22f : 14f));

		int dmgBonusGold = Math.Min(300, (_telemetry?.DamageDealt ?? 0) / 15);
		int totalGold = baseGold + _playerKills * 90 + dmgBonusGold;
		int totalTokens = baseTokens + _playerKills * 3;
		float totalExp = baseExp + _playerKills * 8f;

		MatchRewardSummary reward = PlayerProfileState.Instance.GrantMatchRewards(totalGold, totalTokens, totalExp);
		TaloService.Instance?.PushProfilePropsToCloud();
		TaloService.Instance?.TrackEvent("match_reward_granted", new Dictionary<string, string>
		{
			["victory"] = victory ? "true" : "false",
			["rank"] = rank.ToString(),
			["kills"] = _playerKills.ToString(),
			["gold"] = reward.Gold.ToString(),
			["tokens"] = reward.Tokens.ToString(),
			["exp_pct"] = ((int)MathF.Round(reward.ExpPercent)).ToString(),
			["levels_gained"] = reward.LevelsGained.ToString()
		});

		_telemetry?.SetMatchOutcome(victory, rank, reward.Gold, reward.Tokens, reward.ExpPercent, reward.LevelsGained);
		string lvMsg = reward.LevelsGained > 0 ? $" (LÊN CẤP Lv.{PlayerProfileState.Instance.Level}!)" : string.Empty;
		_telemetry?.AddExternalLog(
			"REWARD",
			$"Phần thưởng về Sảnh: +{reward.Gold:N0} Vàng, +{reward.Tokens} Token, +{reward.ExpPercent:F0}% EXP{lvMsg}",
			MatchLogCategory.System,
			"#FCD34D",
			"🎁");
		GD.Print($"[HybridMatchDirector] Granted end-of-match rewards: +{reward.Gold} Gold, +{reward.Tokens} Token, +{reward.ExpPercent:F0}% EXP (Lv.{PlayerProfileState.Instance.Level})");
	}

	private int CountAliveSurvivors()
	{
		int count = IsAlive ? 1 : 0;
		foreach (HybridCombatant3D c in _combatants)
		{
			if (c != null && IsInstanceValid(c) && !c.IsMonster && c.IsAlive)
				count++;
		}
		return count;
	}

	private void OnZonePhaseChanged(int circle, bool shrinking)
	{
		string msg = shrinking ? $"Vòng bo #{circle} đang thu hẹp!" : $"Vòng bo #{circle} đã ổn định.";
		_telemetry?.AddExternalLog("SAFE ZONE", msg, MatchLogCategory.System, "#C084FC", "!");
		ToastRequested?.Invoke(msg);
	}

	private void OnPlayerStatsRecalculated()
	{
		float oldMax = MathF.Max(1f, MaxHp);
		float ratio = Mathf.Clamp(CurrentHp / oldMax, 0f, 1f);
		MaxHp = Inventory.GetStat("MAX_HP", 600f);
		if (!_playerDead) CurrentHp = Mathf.Clamp(MaxHp * ratio, 1f, MaxHp);
	}

	private void OnPlayerSlotUpgraded(string category, string itemId, bool isSwitch)
	{
		HybridItemDefinition def = HybridItemDatabase.Instance.GetItem(itemId);
		if (def == null) return;
		Color tCol = HybridItemDatabase.GetTierColor(def.Tier).Lightened(0.2f);
		string prefix = isSwitch ? "⇄ " : "▲ ";
		SpawnFloatingText(WorldPosition + new Vector3(0f, 2.7f, 0f), prefix + def.Name, tCol);
		SpawnUpgradeRingVfx(WorldPosition, tCol);
		_telemetry?.AddExternalLog("UPGRADE", $"{prefix}{def.Name} ({HybridItemDatabase.GetTierName(def.Tier)})", MatchLogCategory.System, "#34D399", "▲");
	}

	private void SpawnUpgradeRingVfx(Vector3 pos, Color col)
	{
		if (_vfxRoot == null || !IsInstanceValid(_vfxRoot)) return;
		var ring = new MeshInstance3D { CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
		ring.Mesh = new CylinderMesh { TopRadius = 1.0f, BottomRadius = 1.0f, Height = 0.06f };
		var rmat = new StandardMaterial3D
		{
			Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
			ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
			BlendMode = BaseMaterial3D.BlendModeEnum.Add,
			AlbedoColor = new Color(col.R, col.G, col.B, 0.72f)
		};
		ring.MaterialOverride = rmat;
		_vfxRoot.AddChild(ring);
		ring.GlobalPosition = new Vector3(pos.X, MathF.Max(0.12f, pos.Y + 0.08f), pos.Z);
		ring.Scale = new Vector3(0.55f, 1f, 0.55f);
		Tween tw = ring.CreateTween();
		tw.TweenProperty(ring, "scale", new Vector3(2.6f, 1f, 2.6f), 0.38);
		tw.Parallel().TweenProperty(rmat, "albedo_color:a", 0.0f, 0.38);
		tw.TweenCallback(Callable.From(ring.QueueFree));
	}

	private void SyncTelemetryToHud()
	{
		if (_telemetry == null) return;

		var radarDots = new List<RadarBlipSnapshot>();
		Vector3 playerPos = WorldPosition;
		foreach (HybridDestructibleProp p in _destructibleProps)
		{
			if (p == null || !p.IsAlive) continue;
			if (p.Kind == DestructiblePropKind.GoldenChest)
				radarDots.Add(new RadarBlipSnapshot(p.WorldPosition, RadarBlipKind.Chest));
			else if (p.Kind == DestructiblePropKind.IronChest && playerPos.DistanceSquaredTo(p.WorldPosition) <= 80f * 80f)
				radarDots.Add(new RadarBlipSnapshot(p.WorldPosition, RadarBlipKind.Chest));
		}
		foreach (HybridLootContainer3D c in _containers)
		{
			if (c == null || !IsInstanceValid(c)) continue;
			RadarBlipKind kind = c.SourceType switch
			{
				HybridLootSourceType.Airdrop => RadarBlipKind.Airdrop,
				HybridLootSourceType.DeathBox => RadarBlipKind.DeathBox,
				HybridLootSourceType.Chest => RadarBlipKind.Chest,
				_ => RadarBlipKind.Chest
			};
			radarDots.Add(new RadarBlipSnapshot(c.GlobalPosition, kind));
		}
		IReadOnlyList<IHybridCombatTarget> allTargets = GetAllTargets();
		foreach (HybridCombatant3D c in _combatants)
		{
			if (c == null || !IsInstanceValid(c) || !c.IsAlive) continue;
			if (c.IsMonster)
				radarDots.Add(new RadarBlipSnapshot(c.GlobalPosition, RadarBlipKind.Monster));
			else if (c.TeamId != TeamId && _bushStealth.CanTeamSeeTarget(TeamId, c, allTargets))
				radarDots.Add(new RadarBlipSnapshot(c.GlobalPosition, RadarBlipKind.Enemy));
		}

		// Cap nhat vi tri & mau dong doi that (Duo/Squad)
		int allyIdx = 1;
		foreach (HybridCombatant3D c in _combatants)
		{
			if (c == null || !IsInstanceValid(c) || c.IsMonster || c.TeamId != TeamId) continue;
			if (allyIdx < _telemetry.SquadMembers.Count)
			{
				SquadMemberSnapshot s = _telemetry.SquadMembers[allyIdx++];
				s.Name = c.DisplayName;
				s.CurrentHp = (int)c.CurrentHp;
				s.MaxHp = (int)c.MaxHp;
				s.Kills = c.Kills;
				s.Damage = c.DamageDealt;
				s.Healing = c.HealingDone;
				s.Status = c.IsAlive ? "ALIVE" : "ELIMINATED";
				s.WorldPos = c.GlobalPosition;
			}
		}

		int effectiveAtk = Inventory.IsMagicProfile()
			? (int)Inventory.GetStat("MAGIC_POWER", 45f)
			: (int)Inventory.GetStat("ATTACK", 55f);

		_telemetry.SyncLiveGameplayState(
			currentHp: (int)MathF.Ceiling(CurrentHp),
			maxHp: (int)MathF.Ceiling(MaxHp),
			shield: (int)Shield,
			gold: Inventory.Gold,
			effectiveAtk: effectiveAtk,
			equippedSlotCount: Inventory.GetEquippedCount(),
			critPct: Mathf.RoundToInt(Inventory.GetStat("CRIT_RATE", 0f) * 100f),
			armorStat: (int)Inventory.GetStat("ARMOR", 20f),
			moveSpeedMps: Inventory.GetStat("MOVE_SPEED", 330f) * HybridCombatant3D.MoveSpeedTo3D,
			playersAlive: CountAliveSurvivors(),
			totalPlayers: EnemyBotSpawns.Length + GameSettings.Instance.SelectedMatchMode.GetTeamSize(),
			personalKills: _playerKills,
			currentCircle: SafeZone.CurrentCircle,
			zoneCenter: SafeZone.CenterXz,
			zoneRadius: SafeZone.CurrentRadius,
			nextZoneCenter: SafeZone.HasNextZone ? SafeZone.NextCenterXz : SafeZone.CenterXz,
			nextZoneRadius: SafeZone.HasNextZone ? SafeZone.NextRadius : SafeZone.CurrentRadius,
			isZoneShrinking: SafeZone.IsShrinking,
			shrinkRemainingSec: SafeZone.GetTimeRemaining(),
			skillNames: SkillShortNames,
			skillCooldowns: SkillCooldowns,
			radarBlips: radarDots);
	}

	private Vector3 GetPlayerAimDirection3D()
	{
		Camera3D cam = GetViewport()?.GetCamera3D();
		if (cam != null)
		{
			Vector2 mpos = GetViewport().GetMousePosition();
			Vector3 origin = cam.ProjectRayOrigin(mpos);
			Vector3 normal = cam.ProjectRayNormal(mpos);
			if (MathF.Abs(normal.Y) > 0.001f)
			{
				float t = (WorldPosition.Y + 0.8f - origin.Y) / normal.Y;
				if (t > 0f)
				{
					Vector3 hit = origin + normal * t;
					Vector3 d = new(hit.X - WorldPosition.X, 0f, hit.Z - WorldPosition.Z);
					if (d.LengthSquared() > 0.02f)
						return d.Normalized();
				}
			}
		}
		IHybridCombatTarget nearest = FindNearestEnemy(this, 14f);
		if (nearest != null)
		{
			Vector3 d = nearest.WorldPosition - WorldPosition;
			d.Y = 0f;
			if (d.LengthSquared() > 0.01f) return d.Normalized();
		}
		return Vector3.Forward;
	}

	private void FacePlayerToward(Vector3 dir)
	{
		if (_playerNode == null || !IsInstanceValid(_playerNode)) return;
		Node3D visual = _playerNode.GetNodeOrNull<Node3D>("HeroVisuals");
		if (visual != null && dir.LengthSquared() > 0.001f)
			visual.Rotation = new Vector3(0f, Mathf.Atan2(dir.X, dir.Z), 0f);
	}

	private void TriggerPlayerAttackAnimation()
	{
		if (_playerNode == null || !IsInstanceValid(_playerNode)) return;
		Node3D visual = _playerNode.GetNodeOrNull<Node3D>("HeroVisuals");
		if (visual != null && visual.HasMethod("play_attack"))
			visual.Call("play_attack");
	}

	private void MovePlayerBy(Vector3 delta)
	{
		if (_playerNode == null || !IsInstanceValid(_playerNode)) return;
		Vector3 flat = new(delta.X, 0f, delta.Z);
		float dist = flat.Length();
		if (dist < 0.05f) return;

		if (_playtestController != null && IsInstanceValid(_playtestController) &&
			_playtestController.HasMethod("resolve_phase_dash_destination"))
		{
			Variant resolvedVar = _playtestController.Call("resolve_phase_dash_destination", _playerNode.GlobalPosition, flat / dist, dist);
			if (resolvedVar.VariantType == Variant.Type.Vector3)
			{
				_playerNode.GlobalPosition = ClampWorldPos(resolvedVar.AsVector3());
				return;
			}
		}

		if (_playerNode is CharacterBody3D cb)
		{
			cb.MoveAndCollide(flat);
			cb.GlobalPosition = ClampWorldPos(cb.GlobalPosition);
			return;
		}
		_playerNode.GlobalPosition = ClampWorldPos(_playerNode.GlobalPosition + flat);
	}

	private bool IsMouseOverBlockingUi()
	{
		Control hovered = GetViewport()?.GuiGetHoveredControl();
		return hovered != null && hovered.MouseFilter == Control.MouseFilterEnum.Stop;
	}

	private Color GetPlayerAccentColor() => _playerClass switch
	{
		HeroClassType.Warrior => new Color(0.95f, 0.65f, 0.20f),
		HeroClassType.Mage => new Color(0.32f, 0.78f, 1.0f),
		HeroClassType.Assassin => new Color(0.82f, 0.36f, 1.0f),
		HeroClassType.Archer => new Color(0.28f, 0.94f, 0.58f),
		_ => new Color(0.35f, 0.85f, 1.0f)
	};

	private Vector3 ClampWorldPos(Vector3 pos)
	{
		float lim = MapHalfExtent - 6f;
		return new Vector3(Mathf.Clamp(pos.X, -lim, lim), pos.Y, Mathf.Clamp(pos.Z, -lim, lim));
	}

	private static void ClearNodeChildren(Node parent)
	{
		if (parent == null) return;
		foreach (Node ch in parent.GetChildren())
			ch.QueueFree();
	}
}
