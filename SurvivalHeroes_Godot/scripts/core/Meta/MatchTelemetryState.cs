using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Godot3DArena.Core;

public enum MatchLogCategory
{
	All,
	Eliminations,
	Squad,
	System
}

public enum RadarBlipKind
{
	Chest,
	DeathBox,
	Airdrop,
	Monster,
	Enemy
}

public readonly record struct RadarBlipSnapshot(Vector3 WorldPos, RadarBlipKind Kind);

/// <summary>
/// Tag an gan ngam vao tung vat pham de loc chinh xac khi nhan vao cac nut tab
/// (Sort All / Consumables / Materials) trong Tui do ma khong hien tag rac len o icon.
/// </summary>
[Flags]
public enum HiddenItemTag
{
	None = 0,
	Consumable = 1 << 0,
	Material = 1 << 1,
	Equipment = 1 << 2
}

public sealed record MatchLogEntry(
	string TimeTag,
	string Tag,
	string Message,
	MatchLogCategory Category,
	string ColorHex,
	string IconGlyph);

public sealed class SquadMemberSnapshot
{
	public string Name { get; set; }
	public int Level { get; set; }
	public int CurrentHp { get; set; }
	public int MaxHp { get; set; }
	public int Kills { get; set; }
	public int Assists { get; set; }
	public int Damage { get; set; }
	public int Healing { get; set; }
	public string Status { get; set; } = "ALIVE";
	public bool IsLocalPlayer { get; set; }
	public Vector3 WorldPos { get; set; }
}

public sealed class MatchItemStack
{
	public string ItemId { get; }
	public string Name { get; }
	public string TypeLabel { get; }
	public ItemRarity Rarity { get; }
	public string Description { get; }
	public float CooldownSeconds { get; }
	public int Quantity { get; set; }
	public string IconPath { get; }
	public bool IsConsumable { get; }
	public string GearSlotKey { get; }
	public HiddenItemTag HiddenTags { get; }
	public string ExternalUid { get; }

	public MatchItemStack(
		string itemId,
		string name,
		string typeLabel,
		ItemRarity rarity,
		string description,
		float cooldownSeconds,
		int quantity,
		string iconPath,
		bool isConsumable,
		HiddenItemTag hiddenTags,
		string gearSlotKey = null,
		string externalUid = null)
	{
		ItemId = itemId;
		Name = name;
		TypeLabel = typeLabel;
		Rarity = rarity;
		Description = description;
		CooldownSeconds = cooldownSeconds;
		Quantity = quantity;
		IconPath = iconPath;
		IsConsumable = isConsumable;
		HiddenTags = hiddenTags;
		GearSlotKey = gearSlotKey;
		ExternalUid = externalUid;
	}

	public bool MatchesFilterTag(HiddenItemTag filterTag)
	{
		return filterTag == HiddenItemTag.None || (HiddenTags & filterTag) != 0;
	}
}

/// <summary>
/// Model trang thai tran dau doc lap (Pure C# + Observer): cung cap du lieu thong nhat cho
/// Main In-Game HUD, Tactical Map [M], Match Statistics [I/X] va Inventory/Loot [Tab]
/// ma khong phu thuoc vao combat cu (tuong thich truc tiep voi Map720 / PlaytestHero).
/// </summary>
public sealed class MatchTelemetryState
{
	public const int HotbarSlotCount = 6;
	public const int UnlockedBackpackSlots = 22;
	public const int TotalBackpackSlots = 30;
	public const int TotalGearSlotCount = 4;

	public event Action TelemetryChanged;
	public event Action InventoryUpdated;
	public event Action LogUpdated;
	public event Action<string> ConsumableActivated;

	/// <summary>
	/// Delegate dong bo 2 chieu voi HybridMatchDirector khi dang choi that tren Map720
	/// (khong con do ao tu hu vo, nhat/tha/trang bi dong bo 100% voi Ruong 3D & HybridInventory).
	/// </summary>
	public Func<string, (bool Success, string Feedback)> ExternalGroundLootHandler { get; set; }
	public Action<MatchItemStack> ExternalDropHandler { get; set; }
	public string NearbyContainerTitle { get; private set; } = string.Empty;

	public bool IsGameplayDriven { get; private set; }
	public float WorldHalfExtent { get; private set; } = 360f;
	public float MatchElapsedSeconds { get; private set; }
	public int CurrentCircle { get; private set; } = 1;
	public float CircleShrinkRemaining { get; private set; } = 90f;
	public bool IsZoneShrinking { get; private set; }
	public float SafeZoneRadius { get; private set; } = 285f;
	public float NextSafeZoneRadius { get; private set; } = 195f;
	public Vector2 SafeZoneCenter { get; private set; } = new(4f, -40f);
	public Vector2 NextSafeZoneCenter { get; private set; } = new(4f, -40f);

	public int PlayersAlive { get; private set; } = 48;
	public int TotalPlayers { get; private set; } = 100;
	public int PersonalKills { get; private set; }
	public int HeroLevel { get; private set; } = 1;
	public int CurrentExp { get; private set; } = 30;
	public int NextLevelExp { get; private set; } = 120;

	public int CurrentHp { get; private set; } = 120;
	public int MaxHp { get; private set; } = 120;
	public int ShieldAmount { get; private set; }
	public bool IsHeroAlive => CurrentHp > 0;
	public bool IsMatchEnded { get; private set; }
	public bool IsVictory { get; private set; }
	public int FinalRank { get; private set; } = 1;
	public int RewardGold { get; private set; }
	public int RewardTokens { get; private set; }
	public float RewardExpPercent { get; private set; }
	public int RewardLevelsGained { get; private set; }
	public int BaseAttackDamage { get; private set; } = 25;
	public int BaseDefense { get; private set; } = 10;
	public float HeroMoveSpeed { get; private set; } = 7.6f;
	public int LiveHybridEquippedCount { get; private set; }
	public string[] SkillNames { get; } = { "S1", "S2", "S3" };
	public float[] SkillCooldowns { get; } = new float[3];
	public List<RadarBlipSnapshot> RadarBlips { get; } = new();

	public float CurrentMp { get; private set; } = 100f;
	public float MaxMp { get; } = 100f;

	public int DamageDealt { get; private set; }
	public int DamageTaken { get; private set; }
	public int HealingDone { get; private set; }
	public int SkillHits { get; private set; }
	public int MatchGoldEarned { get; private set; } = 350;
	public int ShardsGathered { get; private set; } = 18;
	public int ItemsLooted { get; private set; }
	public int ChestsOpened { get; private set; } = 1;
	public int ConsumablesUsed { get; private set; }
	public float TotalDistanceMeters { get; private set; }
	public int CritRatePct { get; private set; } = 20;
	public int ArmorMitigPct { get; private set; } = 18;

	public Vector3? ActivePingWorldPos { get; private set; }
	public float ActivePingTimer { get; private set; }

	public List<SquadMemberSnapshot> SquadMembers { get; } = new();
	public List<MatchLogEntry> MatchLogs { get; } = new();
	public List<MatchItemStack> Backpack { get; } = new();
	public List<MatchItemStack> GroundLoot { get; } = new();
	public MatchItemStack[] HotbarSlots { get; } = new MatchItemStack[HotbarSlotCount];
	public float[] HotbarCooldowns { get; } = new float[HotbarSlotCount];
	public Dictionary<string, MatchItemStack> EquippedGear { get; } = new(StringComparer.OrdinalIgnoreCase);

	private Vector3 _lastPlayerPos;
	private bool _hasLastPos;
	private Node3D _trackedHero;

	public int EffectiveAttackDamage => IsGameplayDriven ? BaseAttackDamage : BaseAttackDamage + (EquippedGear.ContainsKey("weapon") ? 15 : 0);
	public int EffectiveDefense => IsGameplayDriven ? BaseDefense : BaseDefense + (EquippedGear.ContainsKey("chest") ? 8 : 0);
	public int TotalDisplayedEquippedCount => IsGameplayDriven ? LiveHybridEquippedCount : EquippedGear.Count;
	public int TotalDisplayedGearSlots => IsGameplayDriven ? 4 : TotalGearSlotCount;

	public void SetGameplayDriven(bool enabled)
	{
		IsGameplayDriven = enabled;
	}

	/// <summary>
	/// Dong bo danh sach vat pham trong GROUND / NEARBY tu dung Ruong / Hom Xac / Hom Thinh 3D dang dung canh.
	/// Khi khong dung canh ruong nao -> danh sach rong (0 Items), tuyet doi khong sinh do tu hu vo!
	/// </summary>
	public void SyncNearbyGroundLoot(string containerTitle, IReadOnlyList<MatchItemStack> realItems)
	{
		NearbyContainerTitle = containerTitle ?? string.Empty;
		GroundLoot.Clear();
		if (realItems != null && realItems.Count > 0)
			GroundLoot.AddRange(realItems);
		InventoryUpdated?.Invoke();
	}

	/// <summary>
	/// Dong bo 4 o trang bi that (WEAPON/ARMOR/BOOTS/ACCESSORY) tu HybridInventory sang Inventory [Tab] & MatchStats [I].
	/// </summary>
	public void SyncEquippedGearFromHybrid(IReadOnlyDictionary<string, MatchItemStack> realGear)
	{
		EquippedGear.Clear();
		if (realGear != null)
		{
			foreach (var kv in realGear)
			{
				if (kv.Value != null)
					EquippedGear[kv.Key] = kv.Value;
			}
		}
		InventoryUpdated?.Invoke();
	}

	public void ConsumeMp(float amount)
	{
		CurrentMp = Math.Max(0f, CurrentMp - amount);
	}

	public void RestoreMp(float amount)
	{
		if (amount <= 0f || !IsHeroAlive) return;
		CurrentMp = Math.Min(MaxMp, CurrentMp + amount);
		TelemetryChanged?.Invoke();
	}

	public void RecordDamageDealt(int dmg, bool isSkill)
	{
		if (dmg <= 0) return;
		DamageDealt += dmg;
		if (isSkill) SkillHits++;
	}

	public void RecordDamageTaken(int dmg)
	{
		if (dmg > 0) DamageTaken += dmg;
	}

	public void RecordHealing(int amt)
	{
		if (amt > 0) HealingDone += amt;
	}

	public void RecordLootPicked(int count)
	{
		ItemsLooted += Math.Max(1, count);
		ChestsOpened++;
	}

	public void AddHeroExp(int exp)
	{
		if (exp <= 0) return;
		CurrentExp += exp;
		while (CurrentExp >= NextLevelExp)
		{
			CurrentExp -= NextLevelExp;
			HeroLevel++;
			NextLevelExp = (int)(NextLevelExp * 1.25f);
		}
	}

	public void RecordPlayerKill(string victimName, string weaponLabel)
	{
		PersonalKills++;
		AddHeroExp(85);
		AddLog("ELIMINATION", $"Bạn hạ gục {victimName} [{weaponLabel}]", MatchLogCategory.Eliminations, "#FBBF24", "⚔");
	}

	public void SetMatchOutcome(
		bool victory,
		int rank,
		int rewardGold = 0,
		int rewardTokens = 0,
		float rewardExpPercent = 0f,
		int rewardLevelsGained = 0)
	{
		IsMatchEnded = true;
		IsVictory = victory;
		FinalRank = rank;
		RewardGold = Math.Max(0, rewardGold);
		RewardTokens = Math.Max(0, rewardTokens);
		RewardExpPercent = MathF.Max(0f, rewardExpPercent);
		RewardLevelsGained = Math.Max(0, rewardLevelsGained);
		TelemetryChanged?.Invoke();
	}

	public void AddExternalLog(string tag, string message, MatchLogCategory category, string colorHex, string glyph)
	{
		AddLog(tag, message, category, colorHex, glyph);
	}

	public void AddHybridConsumableToBackpack(string itemId, string displayName, int qty)
	{
		if (qty <= 0 || string.IsNullOrWhiteSpace(itemId)) return;

		// Gop stack vao vat pham tuong duong neu da co san trong tui/Dai Tiep Te (tranh trung o Hotbar)
		string aliasId = itemId.ToLowerInvariant() switch
		{
			"con_heal_scroll" => "big_hp_potion",
			"con_mana_potion" => "mana_potion",
			"con_speed_scroll" => "speed_charm",
			"con_tactical_scroll" => "tactical_scroll",
			_ => null
		};

		MatchItemStack existing = Backpack.FirstOrDefault(b =>
			string.Equals(b.ItemId, itemId, StringComparison.OrdinalIgnoreCase) ||
			(aliasId != null && string.Equals(b.ItemId, aliasId, StringComparison.OrdinalIgnoreCase)));

		if (existing != null)
		{
			existing.Quantity += qty;
			EnsureOnHotbar(existing);
		}
		else if (Backpack.Count < UnlockedBackpackSlots)
		{
			string key = itemId.ToLowerInvariant();
			string iconPath = key switch
			{
				"con_heal_scroll" or "big_hp_potion" => "res://assets/ui/icons/items/big_hp_potion.png",
				"con_mana_potion" or "mana_potion" => "res://assets/ui/icons/items/mana_potion.png",
				"con_speed_scroll" or "speed_charm" => "res://assets/ui/icons/items/speed_charm.png",
				"con_shield_ward" or "con_tactical_scroll" or "tactical_scroll" => "res://assets/ui/icons/items/tactical_scroll.png",
				"con_stealth_pot" => "res://assets/ui/icons/items/rune_cloak.png",
				_ => "res://assets/ui/icons/items/big_hp_potion.png"
			};
			string desc = key switch
			{
				"con_heal_scroll" or "big_hp_potion" => "Hồi ngay 280 HP và tăng 15% tốc chạy trong 1.5s.",
				"con_mana_potion" or "mana_potion" => "Hồi ngay 60 MP tức thì và giảm 2s hồi chiêu kỹ năng Q/E/R.",
				"con_speed_scroll" or "speed_charm" => "Cuộn chiến thuật tăng 40% tốc độ di chuyển trong 4.5 giây.",
				"con_shield_ward" => "Tạo lớp Giáp Ảo (khiên chắn) hấp thụ 340 sát thương.",
				"con_tactical_scroll" or "tactical_scroll" => "Hồi 150 HP + 35 MP, tạo 180 Giáp Ảo, +25% Tốc chạy & -3s hồi chiêu.",
				"con_stealth_pot" => "Ngụy trang tàng hình và tăng 25% tốc chạy trong 3.5s.",
				_ => "Vật phẩm phụ trợ nhặt từ rương trong trận."
			};
			ItemRarity rarity = key switch
			{
				"con_tactical_scroll" or "tactical_scroll" or "con_stealth_pot" => ItemRarity.Epic,
				"con_speed_scroll" or "speed_charm" or "con_shield_ward" => ItemRarity.Rare,
				_ => ItemRarity.Uncommon
			};
			float cdSec = key switch
			{
				"con_tactical_scroll" or "tactical_scroll" or "con_stealth_pot" => 16f,
				"con_shield_ward" => 14f,
				"con_speed_scroll" or "speed_charm" => 12f,
				_ => 10f
			};

			var added = new MatchItemStack(itemId, displayName, "Consumable", rarity, desc, cdSec, qty, iconPath, true, HiddenItemTag.Consumable);
			Backpack.Add(added);
			EnsureOnHotbar(added);
		}
		ItemsLooted += qty;
		InventoryUpdated?.Invoke();
	}

	private void EnsureOnHotbar(MatchItemStack stack)
	{
		if (stack == null) return;
		for (int i = 0; i < HotbarSlotCount; i++)
		{
			if (HotbarSlots[i] == stack) return;
		}
		for (int i = 0; i < HotbarSlotCount; i++)
		{
			if (HotbarSlots[i] == null)
			{
				HotbarSlots[i] = stack;
				return;
			}
		}
	}

	public void SyncLiveGameplayState(
		int currentHp, int maxHp, int shield, int gold, int effectiveAtk, int equippedSlotCount,
		int critPct, int armorStat, float moveSpeedMps, int playersAlive, int totalPlayers, int personalKills,
		int currentCircle, Vector2 zoneCenter, float zoneRadius, Vector2 nextZoneCenter, float nextZoneRadius,
		bool isZoneShrinking, float shrinkRemainingSec, string[] skillNames, float[] skillCooldowns,
		List<RadarBlipSnapshot> radarBlips)
	{
		CurrentHp = Math.Max(0, currentHp);
		MaxHp = Math.Max(1, maxHp);
		ShieldAmount = Math.Max(0, shield);
		MatchGoldEarned = Math.Max(0, gold);
		BaseAttackDamage = effectiveAtk;
		LiveHybridEquippedCount = equippedSlotCount;
		CritRatePct = critPct;
		BaseDefense = armorStat;
		ArmorMitigPct = (int)(100f * armorStat / MathF.Max(1f, 100f + armorStat));
		HeroMoveSpeed = moveSpeedMps;
		PlayersAlive = Math.Max(0, playersAlive);
		TotalPlayers = Math.Max(1, totalPlayers);
		PersonalKills = personalKills;
		CurrentCircle = currentCircle;
		SafeZoneCenter = zoneCenter;
		SafeZoneRadius = zoneRadius;
		NextSafeZoneCenter = nextZoneCenter;
		NextSafeZoneRadius = nextZoneRadius;
		IsZoneShrinking = isZoneShrinking;
		CircleShrinkRemaining = shrinkRemainingSec;

		if (skillNames != null)
		{
			for (int i = 0; i < 3 && i < skillNames.Length; i++) SkillNames[i] = skillNames[i];
		}
		if (skillCooldowns != null)
		{
			for (int i = 0; i < 3 && i < skillCooldowns.Length; i++) SkillCooldowns[i] = skillCooldowns[i];
		}
		RadarBlips.Clear();
		if (radarBlips != null) RadarBlips.AddRange(radarBlips);
	}

	public void Initialize(Node3D trackedHero, float worldHalfExtent = 360f)
	{
		_trackedHero = trackedHero;
		WorldHalfExtent = Math.Max(28f, worldHalfExtent);
		ResetMatch();
	}

	public void BindHero(Node3D trackedHero)
	{
		_trackedHero = trackedHero;
		_hasLastPos = false;
	}

	public void ResetMatch()
	{
		MatchElapsedSeconds = 0f;
		CurrentCircle = 1;
		CircleShrinkRemaining = 90f;
		SafeZoneRadius = WorldHalfExtent * 0.78f;
		NextSafeZoneRadius = WorldHalfExtent * 0.54f;
		SafeZoneCenter = new Vector2(4f, -40f);
		NextSafeZoneCenter = new Vector2(4f, -40f);
		IsZoneShrinking = false;
		IsMatchEnded = false;
		IsVictory = false;
		FinalRank = 1;
		RewardGold = 0;
		RewardTokens = 0;
		RewardExpPercent = 0f;
		RewardLevelsGained = 0;
		ShieldAmount = 0;
		LiveHybridEquippedCount = 0;
		RadarBlips.Clear();
		Array.Clear(SkillCooldowns, 0, SkillCooldowns.Length);
		PlayersAlive = 48;
		PersonalKills = 0;
		HeroLevel = 1;
		CurrentExp = 30;
		NextLevelExp = 120;
		CurrentMp = MaxMp;
		DamageDealt = 0;
		DamageTaken = 0;
		HealingDone = 0;
		SkillHits = 0;
		MatchGoldEarned = 350;
		ShardsGathered = 18;
		ItemsLooted = 0;
		ChestsOpened = 1;
		ConsumablesUsed = 0;
		TotalDistanceMeters = 0f;
		_hasLastPos = false;
		ActivePingWorldPos = null;
		ActivePingTimer = 0f;

		AetherPageData activePage = AetherCircuitState.Instance.GetWorkingCopy(AetherCircuitState.Instance.ActivePageIndex);
		AetherTotalStats aether = AetherCircuitState.Instance.CalculateStats(activePage);
		MaxHp = 120 + aether.MaxHp;
		CurrentHp = MaxHp;
		BaseAttackDamage = 25 + Math.Max(aether.PhysicalDamage, aether.MagicDamage);
		BaseDefense = 10;
		CritRatePct = 12 + (int)MathF.Round(aether.CritChancePct);
		ArmorMitigPct = 15 + BaseDefense;
		HeroMoveSpeed = 7.6f * (1f + aether.MoveSpeedPct / 100f);

		string heroName = !string.IsNullOrWhiteSpace(HeroSelectState.Instance.CharacterName)
			? HeroSelectState.Instance.CharacterName
			: PlayerProfileState.Instance.DisplayName;

		Vector3 heroPos = _trackedHero != null && GodotObject.IsInstanceValid(_trackedHero)
			? _trackedHero.GlobalPosition
			: new Vector3(4f, 0f, -65f);

		SquadMembers.Clear();
		SquadMembers.Add(new SquadMemberSnapshot
		{
			Name = heroName,
			Level = HeroLevel,
			CurrentHp = CurrentHp,
			MaxHp = MaxHp,
			IsLocalPlayer = true,
			Status = "ALIVE",
			WorldPos = heroPos
		});

		int teamSize = GameSettings.Instance.SelectedMatchMode.GetTeamSize();
		if (teamSize >= 2)
		{
			SquadMembers.Add(new SquadMemberSnapshot { Name = "MinhHuy", Level = 2, CurrentHp = 110, MaxHp = 120, Kills = 1, Assists = 2, Damage = 420, Healing = 60, Status = "ALIVE", WorldPos = new Vector3(-50f, 0f, 35f) });
		}
		if (teamSize >= 4)
		{
			SquadMembers.Add(new SquadMemberSnapshot { Name = "LinhChi", Level = 2, CurrentHp = 95, MaxHp = 110, Kills = 0, Assists = 3, Damage = 310, Healing = 180, Status = "ALIVE", WorldPos = new Vector3(-96f, 0f, -200f) });
			SquadMembers.Add(new SquadMemberSnapshot { Name = "PhongVu", Level = 1, CurrentHp = 120, MaxHp = 140, Kills = 2, Assists = 1, Damage = 650, Healing = 0, Status = "ALIVE", WorldPos = new Vector3(45f, 0f, -150f) });
		}

		EquippedGear.Clear();
		SeedBackpackAndGroundLoot();

		MatchLogs.Clear();
		AddLog("MATCH START", $"Đã đáp xuống Map 720 ({heroName})", MatchLogCategory.System, "#FBBF24", "★");
		AddLog("SAFE ZONE", "Circle #1 collapsing in 01:30", MatchLogCategory.System, "#C084FC", "!");

		TelemetryChanged?.Invoke();
		InventoryUpdated?.Invoke();
		LogUpdated?.Invoke();
	}

	private void SeedBackpackAndGroundLoot()
	{
		Backpack.Clear();
		GroundLoot.Clear();
		NearbyContainerTitle = string.Empty;
		Array.Clear(HotbarSlots, 0, HotbarSlots.Length);
		Array.Clear(HotbarCooldowns, 0, HotbarCooldowns.Length);

		// Dau Truong Cong Bang: chi mang dung 3 o vat pham tieu hao tu Dai Tiep Te (Supply Belt) o Lobby vao tran,
		// KHONG mang Ruong / Tui Vang / Vu khi ao va TUYET DOI KHONG sinh GroundLoot ao tu hu vo!
		for (int i = 0; i < InventoryState.BeltSlotCount && i < HotbarSlotCount; i++)
		{
			string beltId = InventoryState.Instance.GetBeltSlotItemId(i);
			if (string.IsNullOrWhiteSpace(beltId)) continue;

			InventoryItemDefinition def = InventoryState.Instance.ItemCatalog
				.FirstOrDefault(it => string.Equals(it.Id, beltId, StringComparison.OrdinalIgnoreCase));
			if (def == null) continue;
			int owned = InventoryState.Instance.GetItemCount(beltId);
			if (owned <= 0) continue;

			int cap = Math.Min(owned, Math.Max(1, def.MaxPerMatch > 0 ? def.MaxPerMatch : 3));
			MatchItemStack existing = Backpack.FirstOrDefault(b => string.Equals(b.ItemId, beltId, StringComparison.OrdinalIgnoreCase));
			if (existing == null)
			{
				existing = new MatchItemStack(
					def.Id,
					def.Name,
					"Consumable",
					def.Rarity,
					def.Description,
					def.PreferredBeltSlot == 0 ? 10f : 14f,
					cap,
					def.IconPath,
					true,
					HiddenItemTag.Consumable);
				Backpack.Add(existing);
			}
			HotbarSlots[i] = existing;
		}
	}

	public void Tick(float dt)
	{
		MatchElapsedSeconds += dt;
		CurrentMp = Math.Min(MaxMp, CurrentMp + dt * 6.5f);

		for (int i = 0; i < HotbarCooldowns.Length; i++)
		{
			if (HotbarCooldowns[i] > 0f) HotbarCooldowns[i] = Math.Max(0f, HotbarCooldowns[i] - dt);
		}

		if (ActivePingTimer > 0f)
		{
			ActivePingTimer = Math.Max(0f, ActivePingTimer - dt);
			if (ActivePingTimer <= 0f) ActivePingWorldPos = null;
		}

		if (!IsGameplayDriven)
		{
			CircleShrinkRemaining -= dt;
			if (CircleShrinkRemaining <= 0f)
			{
				CurrentCircle = Math.Min(6, CurrentCircle + 1);
				SafeZoneRadius = NextSafeZoneRadius;
				NextSafeZoneRadius = Math.Max(WorldHalfExtent * 0.14f, SafeZoneRadius * 0.68f);
				CircleShrinkRemaining = 75f;
				PlayersAlive = Math.Max(4, PlayersAlive - 7);
				AddLog("SAFE ZONE", $"Circle #{CurrentCircle} collapsing soon", MatchLogCategory.System, "#C084FC", "!");
			}
		}

		if (_trackedHero != null && GodotObject.IsInstanceValid(_trackedHero))
		{
			Vector3 pos = _trackedHero.GlobalPosition;
			if (_hasLastPos)
			{
				float dist = pos.DistanceTo(_lastPlayerPos);
				if (dist < 40f) TotalDistanceMeters += dist; // Bo qua buoc nhay teleport
			}
			_lastPlayerPos = pos;
			_hasLastPos = true;

			if (SquadMembers.Count > 0)
			{
				SquadMemberSnapshot local = SquadMembers[0];
				local.Level = HeroLevel;
				local.CurrentHp = CurrentHp;
				local.MaxHp = MaxHp;
				local.Kills = PersonalKills;
				local.Damage = DamageDealt;
				local.Healing = HealingDone;
				local.Status = IsHeroAlive ? "ALIVE" : "ELIMINATED";
				local.WorldPos = pos;
			}
		}
	}

	public void HealHero(int amount)
	{
		if (amount <= 0 || !IsHeroAlive) return;
		CurrentHp = Math.Min(MaxHp, CurrentHp + amount);
		HealingDone += amount;
		TelemetryChanged?.Invoke();
	}

	public bool TryLootGroundItem(MatchItemStack targetStack, out string feedback)
	{
		feedback = string.Empty;
		if (targetStack == null)
		{
			feedback = "Không có vật phẩm hoặc rương nào gần đây để nhặt.";
			return false;
		}

		int idx = GroundLoot.IndexOf(targetStack);
		if (idx < 0 && !string.IsNullOrWhiteSpace(targetStack.ExternalUid))
		{
			idx = GroundLoot.FindIndex(x => string.Equals(x.ExternalUid, targetStack.ExternalUid, StringComparison.OrdinalIgnoreCase));
		}
		if (idx < 0)
		{
			idx = GroundLoot.FindIndex(x => string.Equals(x.ItemId, targetStack.ItemId, StringComparison.OrdinalIgnoreCase));
		}
		if (idx < 0)
		{
			feedback = "Vật phẩm này không còn ở gần bạn nữa.";
			return false;
		}

		return TryLootGroundItem(idx, out feedback);
	}

	public bool TryLootGroundItem(int index, out string feedback)
	{
		feedback = string.Empty;
		if (index < 0 || index >= GroundLoot.Count)
		{
			feedback = "Không có vật phẩm hoặc rương nào gần đây để nhặt.";
			return false;
		}

		MatchItemStack picked = GroundLoot[index];

		// Khi dang choi Gameplay Hybrid that -> chuyen thao tac nhat/doi do truc tiep sang Ruong 3D (HybridLootContainer3D)!
		if (IsGameplayDriven && ExternalGroundLootHandler != null)
		{
			(bool ok, string msg) = ExternalGroundLootHandler(picked.ExternalUid ?? picked.ItemId);
			feedback = msg;
			return ok;
		}

		GroundLoot.RemoveAt(index);

		MatchItemStack existing = Backpack.FirstOrDefault(b => string.Equals(b.ItemId, picked.ItemId, StringComparison.OrdinalIgnoreCase));
		if (existing != null)
		{
			existing.Quantity += picked.Quantity;
		}
		else if (Backpack.Count < UnlockedBackpackSlots)
		{
			Backpack.Add(picked);
		}
		else
		{
			GroundLoot.Insert(index, picked);
			feedback = "Ba lô đã đầy (22/22 ô mở khóa)!";
			return false;
		}

		ItemsLooted += picked.Quantity;
		string heroName = SquadMembers.Count > 0 ? SquadMembers[0].Name : "Player";
		AddLog("LOOT", $"{heroName} acquired {picked.Name} ({picked.Rarity})", MatchLogCategory.Squad, "#38BDF8", "⚔");
		feedback = $"Đã nhặt {picked.Name} x{picked.Quantity}";
		InventoryUpdated?.Invoke();
		return true;
	}

	public bool TryUseHotbarSlot(int slotIndex, out string feedback)
	{
		feedback = string.Empty;
		if (slotIndex < 0 || slotIndex >= HotbarSlotCount) return false;

		MatchItemStack stack = HotbarSlots[slotIndex];
		if (stack == null || stack.Quantity <= 0)
		{
			feedback = $"Ô [{slotIndex + 1}] đang trống.";
			return false;
		}

		if (HotbarCooldowns[slotIndex] > 0.05f)
		{
			feedback = $"{stack.Name} đang hồi ({HotbarCooldowns[slotIndex]:F1}s).";
			return false;
		}

		return TryUseBackpackItem(stack, slotIndex, out feedback);
	}

	public bool TryUseBackpackItem(MatchItemStack stack, int hotbarIdx, out string feedback)
	{
		feedback = string.Empty;
		if (stack == null || stack.Quantity <= 0) return false;

		if (!string.IsNullOrEmpty(stack.GearSlotKey))
		{
			string slotKey = stack.GearSlotKey;
			if (EquippedGear.TryGetValue(slotKey, out MatchItemStack prevEq) && prevEq != null)
			{
				ReturnSingleItemToBackpack(prevEq);
			}

			EquippedGear[slotKey] = new MatchItemStack(
				stack.ItemId, stack.Name, stack.TypeLabel, stack.Rarity, stack.Description,
				stack.CooldownSeconds, 1, stack.IconPath, false, stack.HiddenTags, slotKey);

			stack.Quantity--;
			if (stack.Quantity <= 0)
			{
				Backpack.Remove(stack);
				for (int i = 0; i < HotbarSlotCount; i++)
				{
					if (HotbarSlots[i] == stack) HotbarSlots[i] = null;
				}
			}

			feedback = $"Đã trang bị {stack.Name}!";
			InventoryUpdated?.Invoke();
			return true;
		}

		if (!stack.IsConsumable)
		{
			MatchGoldEarned += 75;
			ShardsGathered += 3;
			ChestsOpened++;
			feedback = $"Mở {stack.Name}: +75 Gold, +3 Shards!";
		}
		else if (stack.ItemId == "big_hp_potion" || stack.ItemId == "con_heal_scroll")
		{
			int healAmt = IsGameplayDriven ? 280 : 60;
			if (!IsGameplayDriven) HealHero(healAmt);
			feedback = $"Dùng {stack.Name}: +{healAmt} HP!";
		}
		else if (stack.ItemId == "mana_potion" || stack.ItemId == "con_mana_potion")
		{
			if (!IsGameplayDriven) CurrentMp = Math.Min(MaxMp, CurrentMp + 60f);
			feedback = IsGameplayDriven
				? $"Dùng {stack.Name}: +60 MP & -2s hồi chiêu!"
				: $"Dùng {stack.Name}: +60 MP!";
		}
		else if (stack.ItemId == "tactical_scroll" || stack.ItemId == "con_tactical_scroll")
		{
			int healAmt = IsGameplayDriven ? 150 : 35;
			if (!IsGameplayDriven)
			{
				HealHero(healAmt);
				CurrentMp = Math.Min(MaxMp, CurrentMp + 35f);
			}
			feedback = IsGameplayDriven
				? $"Kích hoạt {stack.Name}: +150 HP, +35 MP, +180 Giáp Ảo, +25% Tốc chạy!"
				: $"Dùng {stack.Name}: +{healAmt} HP & +35 MP!";
		}
		else if (stack.ItemId == "con_shield_ward")
		{
			feedback = $"Kích hoạt {stack.Name}: +340 Giáp Ảo!";
		}
		else if (stack.ItemId == "con_speed_scroll" || stack.ItemId == "speed_charm")
		{
			feedback = $"Kích hoạt {stack.Name}: +40% Tốc chạy (4.5s)!";
		}
		else if (stack.ItemId == "con_stealth_pot")
		{
			feedback = $"Kích hoạt {stack.Name}: Ngụy trang & +25% Tốc chạy!";
		}
		else
		{
			feedback = $"Kích hoạt {stack.Name}!";
		}
		if (stack.IsConsumable) ConsumableActivated?.Invoke(stack.ItemId);

		stack.Quantity--;
		if (stack.IsConsumable) ConsumablesUsed++;
		if (hotbarIdx >= 0 && hotbarIdx < HotbarSlotCount)
		{
			HotbarCooldowns[hotbarIdx] = Math.Max(4f, stack.CooldownSeconds);
		}

		if (stack.Quantity <= 0)
		{
			Backpack.Remove(stack);
			for (int i = 0; i < HotbarSlotCount; i++)
			{
				if (HotbarSlots[i] == stack) HotbarSlots[i] = null;
			}
		}

		InventoryUpdated?.Invoke();
		TelemetryChanged?.Invoke();
		return true;
	}

	public bool TryUnequipGearSlot(string slotKey, out string feedback)
	{
		feedback = string.Empty;
		if (string.IsNullOrEmpty(slotKey) || !EquippedGear.TryGetValue(slotKey, out MatchItemStack eq) || eq == null)
			return false;

		if (IsGameplayDriven)
		{
			feedback = $"{eq.Name} đang gắn ở ô [F1–F4] — chuột phải [F1–F4] để đổi nhánh hoặc lại gần Rương để Đổi!";
			return false;
		}

		if (!ReturnSingleItemToBackpack(eq))
		{
			feedback = "Ba lô đã đầy, không thể tháo trang bị!";
			return false;
		}

		EquippedGear.Remove(slotKey);
		feedback = $"Đã tháo {eq.Name} về Ba lô.";
		InventoryUpdated?.Invoke();
		return true;
	}

	private bool ReturnSingleItemToBackpack(MatchItemStack item)
	{
		MatchItemStack existing = Backpack.FirstOrDefault(b => string.Equals(b.ItemId, item.ItemId, StringComparison.OrdinalIgnoreCase));
		if (existing != null)
		{
			existing.Quantity += 1;
			return true;
		}
		if (Backpack.Count >= UnlockedBackpackSlots) return false;

		Backpack.Add(new MatchItemStack(
			item.ItemId, item.Name, item.TypeLabel, item.Rarity, item.Description,
			item.CooldownSeconds, 1, item.IconPath, false, item.HiddenTags, item.GearSlotKey));
		return true;
	}

	public void EquipItemToHotbar(MatchItemStack stack, int slotIndex)
	{
		if (stack == null || slotIndex < 0 || slotIndex >= HotbarSlotCount) return;
		for (int i = 0; i < HotbarSlotCount; i++)
		{
			if (HotbarSlots[i] == stack) HotbarSlots[i] = null;
		}
		HotbarSlots[slotIndex] = stack;
		InventoryUpdated?.Invoke();
	}

	public void DropBackpackItem(MatchItemStack stack)
	{
		if (stack == null) return;
		Backpack.Remove(stack);
		for (int i = 0; i < HotbarSlotCount; i++)
		{
			if (HotbarSlots[i] == stack) HotbarSlots[i] = null;
		}

		if (IsGameplayDriven && ExternalDropHandler != null)
		{
			// Tha thanh vat pham 3D that duoi chan nhan vat tren Map720 (khong nhet vao GroundLoot ao!)
			ExternalDropHandler(stack);
		}
		else
		{
			GroundLoot.Insert(0, stack);
		}
		InventoryUpdated?.Invoke();
	}

	public void SortBackpackByRarity()
	{
		Backpack.Sort((a, b) =>
		{
			int cmp = b.Rarity.CompareTo(a.Rarity);
			return cmp != 0 ? cmp : string.Compare(a.Name, b.Name, StringComparison.Ordinal);
		});
		InventoryUpdated?.Invoke();
	}

	public void PlaceMapPing(Vector3 worldPos)
	{
		ActivePingWorldPos = worldPos;
		ActivePingTimer = 8f;
		AddLog("PING", $"Marked tactical point ({worldPos.X:F0}, {worldPos.Z:F0})", MatchLogCategory.Squad, "#34D399", "◈");
	}

	public string FormatMatchTime()
	{
		int totalSec = Math.Max(0, (int)MatchElapsedSeconds);
		return $"{totalSec / 60:00}:{totalSec % 60:00}";
	}

	public string FormatShrinkTime()
	{
		int totalSec = Math.Max(0, (int)CircleShrinkRemaining);
		return $"{totalSec / 60:00}:{totalSec % 60:00}";
	}

	private void AddLog(string tag, string message, MatchLogCategory category, string colorHex, string glyph)
	{
		MatchLogs.Insert(0, new MatchLogEntry($"[{FormatMatchTime()}]", tag, message, category, colorHex, glyph));
		if (MatchLogs.Count > 40) MatchLogs.RemoveAt(MatchLogs.Count - 1);
		LogUpdated?.Invoke();
	}
}
