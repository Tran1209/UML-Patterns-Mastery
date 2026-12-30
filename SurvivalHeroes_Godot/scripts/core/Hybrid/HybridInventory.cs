using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Godot3DArena.Core.Hybrid;

public sealed class HybridTimedBuff
{
	public string Stat { get; init; } = string.Empty;
	public string CalcType { get; init; } = "FLAT";
	public float Value { get; init; }
	public float Remaining { get; set; }
}

/// <summary>
/// Quan ly 4 o trang bi Zero-Stop (WEAPON / ARMOR / BOOTS / ACCESSORY), Vang,
/// quy doi Phoi Thich Ung (1.0 Physical / 1.75 Magic), noi tai T4-T6 va bo dem sat thuong 30s de goi y khac che.
/// </summary>
public sealed class HybridInventory
{
	private const float ArmorConstantK = 100f;

	private static readonly Dictionary<string, Vector2> StatLimits = new(StringComparer.OrdinalIgnoreCase)
	{
		["MAX_HP"] = new Vector2(120f, 99999f),
		["ATTACK"] = new Vector2(10f, 5000f),
		["MAGIC_POWER"] = new Vector2(0f, 5000f),
		["ARMOR"] = new Vector2(-50f, 1000f),
		["MAGIC_RES"] = new Vector2(-50f, 1000f),
		["MOVE_SPEED"] = new Vector2(180f, 650f),
		["CRIT_RATE"] = new Vector2(0f, 1.0f),
		["CDR"] = new Vector2(0f, 0.45f),
		["LIFESTEAL"] = new Vector2(0f, 0.60f)
	};

	public event Action<int> GoldChanged;
	public event Action EquipmentChanged;
	public event Action StatsRecalculated;
	public event Action<string, string, bool> SlotUpgraded;

	public int PlayerId { get; set; } = 1;
	public int TeamId { get; set; } = 1;
	public HeroClassType HeroClass { get; private set; } = HeroClassType.Mage;
	public bool UseAetherCircuitBonuses { get; set; }

	public int Gold { get; private set; }
	public int TotalGoldEarned { get; private set; }

	public Dictionary<string, HybridItemInstance> Equipped { get; } = new(StringComparer.OrdinalIgnoreCase)
	{
		["WEAPON"] = null,
		["ARMOR"] = null,
		["BOOTS"] = null,
		["ACCESSORY"] = null
	};

	public Dictionary<string, float> CurrentStats { get; } = new(StringComparer.OrdinalIgnoreCase);
	public HashSet<string> ActivePassives { get; } = new(StringComparer.OrdinalIgnoreCase);
	public List<HybridTimedBuff> TimedBuffs { get; } = new();

	public float RecentPhysDamage { get; private set; }
	public float RecentMagicDamage { get; private set; }

	public HybridInventory(int playerId, int teamId, HeroClassType heroClass, bool useAetherBonuses = false)
	{
		PlayerId = playerId;
		TeamId = teamId;
		HeroClass = heroClass;
		UseAetherCircuitBonuses = useAetherBonuses;
		RecalculateStats();
	}

	public string GetRoleCode() => HybridItemDatabase.ClassToRoleCode(HeroClass);
	public bool IsMagicProfile() => HybridItemDatabase.IsMagicClass(HeroClass);

	public void Reset(HeroClassType heroClass, int startingGold = 550)
	{
		HeroClass = heroClass;
		Gold = 0;
		TotalGoldEarned = 0;
		RecentPhysDamage = 0f;
		RecentMagicDamage = 0f;
		TimedBuffs.Clear();
		foreach (string cat in HybridItemDatabase.SlotOrder)
			Equipped[cat] = null;
		AddGold(startingGold);
		RecalculateStats();
		EquipmentChanged?.Invoke();
	}

	public void Tick(float delta)
	{
		bool dirty = false;
		for (int i = TimedBuffs.Count - 1; i >= 0; i--)
		{
			TimedBuffs[i].Remaining -= delta;
			if (TimedBuffs[i].Remaining <= 0f)
			{
				TimedBuffs.RemoveAt(i);
				dirty = true;
			}
		}
		if (dirty) RecalculateStats();

		// Truot dan bo dem sat thuong 30s gan nhat de goi y khac che Giap / Khang Phep
		float decay = Mathf.Exp(-delta / 30f);
		RecentPhysDamage *= decay;
		RecentMagicDamage *= decay;
	}

	public void RecordIncomingDamage(float amount, bool isMagic)
	{
		if (amount <= 0f) return;
		if (isMagic) RecentMagicDamage += amount;
		else RecentPhysDamage += amount;
	}

	public void AddGold(int amount)
	{
		if (amount == 0) return;
		if (amount > 0) TotalGoldEarned += amount;
		Gold = Math.Max(0, Gold + amount);
		GoldChanged?.Invoke(Gold);
	}

	public void AddTimedBuff(string statName, string calcType, float value, float duration)
	{
		TimedBuffs.Add(new HybridTimedBuff
		{
			Stat = statName,
			CalcType = calcType,
			Value = value,
			Remaining = duration
		});
		RecalculateStats();
	}

	public int GetEquippedTier(string category)
	{
		if (!Equipped.TryGetValue(category, out HybridItemInstance inst) || inst == null) return 0;
		return inst.GetData()?.Tier ?? 0;
	}

	public int GetEquippedCount() => Equipped.Values.Count(v => v != null);

	public bool HasPassive(string passiveId) => !string.IsNullOrEmpty(passiveId) && ActivePassives.Contains(passiveId);

	public bool IsRoleCompatible(HybridItemDefinition def)
	{
		if (def == null) return false;
		if (def.Category is "ARMOR" or "BOOTS") return true;
		if (def.RecommendedRoles == null || def.RecommendedRoles.Count == 0) return true;
		string role = GetRoleCode();
		return def.RecommendedRoles.Any(r => string.Equals(r, role, StringComparison.OrdinalIgnoreCase));
	}

	public string PickSuggestedBranch(IReadOnlyList<string> candidateIds)
	{
		if (candidateIds == null || candidateIds.Count == 0) return string.Empty;

		bool preferMres = RecentMagicDamage > RecentPhysDamage + 20f;
		bool preferArmor = RecentPhysDamage > RecentMagicDamage + 20f;

		if (preferMres || preferArmor)
		{
			foreach (string cid in candidateIds)
			{
				HybridItemDefinition d = HybridItemDatabase.Instance.GetItem(cid);
				if (d == null) continue;
				bool hasMres = string.Equals(d.PassiveId, "passive_magic_barrier", StringComparison.OrdinalIgnoreCase);
				bool hasArm = d.PassiveId is "passive_thorn_reflect" or "passive_frost_shield" or "passive_stasis_guard";
				foreach (HybridStatMod m in d.Stats)
				{
					if (m.Stat == "MAGIC_RES" && m.Value >= 25f) hasMres = true;
					if (m.Stat == "ARMOR" && m.Value >= 25f) hasArm = true;
				}
				if (preferMres && hasMres && !hasArm) return cid;
				if (preferArmor && hasArm && !hasMres) return cid;
			}
		}

		string myRole = GetRoleCode();
		foreach (string cid in candidateIds)
		{
			HybridItemDefinition d = HybridItemDatabase.Instance.GetItem(cid);
			if (d?.RecommendedRoles != null && d.RecommendedRoles.Count > 0 &&
				string.Equals(d.RecommendedRoles[0], myRole, StringComparison.OrdinalIgnoreCase))
			{
				return cid;
			}
		}
		foreach (string cid in candidateIds)
		{
			if (IsRoleCompatible(HybridItemDatabase.Instance.GetItem(cid)))
				return cid;
		}
		return candidateIds[0];
	}

	public HybridItemInstance EquipAndReturnOld(HybridItemInstance newItem)
	{
		HybridItemDefinition def = newItem?.GetData();
		if (def == null || !Equipped.ContainsKey(def.Category)) return newItem;

		newItem.ClearLootOrigin();
		HybridItemInstance oldItem = Equipped[def.Category];
		Equipped[def.Category] = newItem;

		RecalculateStats();
		EquipmentChanged?.Invoke();
		return oldItem;
	}

	public bool BuyBaseItem(string category)
	{
		if (!Equipped.ContainsKey(category) || Equipped[category] != null) return false;
		if (!HybridItemDatabase.BaseItemByCategory.TryGetValue(category, out string baseId)) return false;

		HybridItemDefinition def = HybridItemDatabase.Instance.GetItem(baseId);
		if (def == null) return false;
		int price = def.BuyPrice > 0 ? def.BuyPrice : 400;
		if (Gold < price) return false;

		AddGold(-price);
		Equipped[category] = new HybridItemInstance(baseId, 1);
		RecalculateStats();
		EquipmentChanged?.Invoke();
		SlotUpgraded?.Invoke(category, baseId, false);
		return true;
	}

	public bool UpgradeSlot(string category, string targetItemId)
	{
		if (!Equipped.TryGetValue(category, out HybridItemInstance inst) || inst == null) return false;
		HybridItemDefinition cur = inst.GetData();
		if (cur == null || cur.UpgradeCost <= 0 || Gold < cur.UpgradeCost) return false;
		if (cur.NextTierIds == null || !cur.NextTierIds.Any(id => string.Equals(id, targetItemId, StringComparison.OrdinalIgnoreCase)))
			return false;

		AddGold(-cur.UpgradeCost);
		inst.ItemId = targetItemId;
		inst.ClearLootOrigin();
		RecalculateStats();
		EquipmentChanged?.Invoke();
		SlotUpgraded?.Invoke(category, targetItemId, false);
		return true;
	}

	public bool SwitchBranch(string category, string siblingId)
	{
		if (!Equipped.TryGetValue(category, out HybridItemInstance inst) || inst == null) return false;
		HybridItemDefinition cur = inst.GetData();
		if (cur == null || cur.SwitchCost <= 0 || Gold < cur.SwitchCost) return false;
		List<string> siblings = HybridItemDatabase.Instance.GetBranchSiblings(inst.ItemId);
		if (!siblings.Any(s => string.Equals(s, siblingId, StringComparison.OrdinalIgnoreCase)))
			return false;

		AddGold(-cur.SwitchCost);
		inst.ItemId = siblingId;
		RecalculateStats();
		EquipmentChanged?.Invoke();
		SlotUpgraded?.Invoke(category, siblingId, true);
		return true;
	}

	public (int VictimGold, List<HybridItemInstance> DroppedItems) ExtractAllLootOnDeath()
	{
		var dropped = new List<HybridItemInstance>();
		foreach (string cat in HybridItemDatabase.SlotOrder)
		{
			if (Equipped[cat] != null)
			{
				HybridItemInstance inst = Equipped[cat];
				inst.MarkAsDeathLoot(PlayerId, TeamId);
				dropped.Add(inst);
				Equipped[cat] = null;
			}
		}

		int victimGold = Gold;
		Gold = 0;
		TimedBuffs.Clear();
		RecalculateStats();
		EquipmentChanged?.Invoke();
		GoldChanged?.Invoke(0);
		return (victimGold, dropped);
	}

	public void RecalculateStats()
	{
		var flatAdd = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase);
		var pctAdd = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase);
		var pctMult = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase);

		foreach (string k in StatLimits.Keys)
		{
			flatAdd[k] = 0f;
			pctAdd[k] = 0f;
			pctMult[k] = 1f;
		}

		// Chi so goc cho 4 Class cua SurvivalHeroes_Godot
		Dictionary<string, float> baseStats = GetBaseStatsForClass(HeroClass);

		if (UseAetherCircuitBonuses)
		{
			AetherPageData activePage = AetherCircuitState.Instance.GetWorkingCopy(AetherCircuitState.Instance.ActivePageIndex);
			AetherTotalStats aether = AetherCircuitState.Instance.CalculateStats(activePage);
			// Ap dung 1:1 dung nhu chi so hien thi tren bang Mach Aether (khong nhan an)
			flatAdd["MAX_HP"] += aether.MaxHp;
			flatAdd["ATTACK"] += aether.PhysicalDamage;
			flatAdd["MAGIC_POWER"] += aether.MagicDamage;
			flatAdd["CRIT_RATE"] += aether.CritChancePct / 100f;
			flatAdd["CDR"] += aether.CooldownReductionPct / 100f;
			pctAdd["MOVE_SPEED"] += aether.MoveSpeedPct / 100f;
		}

		bool isMagic = IsMagicProfile();
		ActivePassives.Clear();

		foreach (HybridItemInstance inst in Equipped.Values)
		{
			if (inst == null) continue;
			HybridItemDefinition d = inst.GetData();
			if (d == null) continue;

			if (!string.IsNullOrEmpty(d.PassiveId))
				ActivePassives.Add(d.PassiveId);

			foreach (HybridStatMod mod in d.Stats)
			{
				ApplyMod(mod.Stat, mod.Type, mod.Value, isMagic, flatAdd, pctAdd, pctMult);
			}
		}

		foreach (HybridTimedBuff buff in TimedBuffs)
		{
			ApplyMod(buff.Stat, buff.CalcType, buff.Value, isMagic, flatAdd, pctAdd, pctMult);
		}

		if (ActivePassives.Contains("passive_team_aegis"))
		{
			flatAdd["ARMOR"] += 15f;
			flatAdd["MAGIC_RES"] += 15f;
		}

		CurrentStats.Clear();
		foreach (var kv in StatLimits)
		{
			float b = baseStats.TryGetValue(kv.Key, out float bv) ? bv : 0f;
			float raw = (b + flatAdd[kv.Key]) * (1f + pctAdd[kv.Key]) * pctMult[kv.Key];
			CurrentStats[kv.Key] = Mathf.Clamp(raw, kv.Value.X, kv.Value.Y);
		}

		StatsRecalculated?.Invoke();
	}

	public float GetStat(string statName, float fallback = 0f)
	{
		return CurrentStats.TryGetValue(statName, out float v) ? v : fallback;
	}

	public static float CalcMitigatedDamage(float rawDamage, float defense, float flatPen = 0f, float pctPen = 0f)
	{
		float effDef = defense * (1f - Mathf.Clamp(pctPen, 0f, 0.9f)) - flatPen;
		float mult = effDef >= 0f
			? ArmorConstantK / (ArmorConstantK + effDef)
			: 2f - (ArmorConstantK / (ArmorConstantK - effDef));
		return MathF.Max(1f, rawDamage * mult);
	}

	private static void ApplyMod(
		string statName, string calcType, float value, bool isMagic,
		Dictionary<string, float> flatAdd,
		Dictionary<string, float> pctAdd,
		Dictionary<string, float> pctMult)
	{
		string targetStat = statName;
		float targetVal = value;
		if (string.Equals(statName, "ADAPTIVE_POWER", StringComparison.OrdinalIgnoreCase))
		{
			if (isMagic)
			{
				targetStat = "MAGIC_POWER";
				targetVal = value * 1.75f;
			}
			else
			{
				targetStat = "ATTACK";
				targetVal = value * 1.0f;
			}
		}

		if (!flatAdd.ContainsKey(targetStat)) return;
		switch (calcType.ToUpperInvariant())
		{
			case "PERCENT_ADD":
				pctAdd[targetStat] += targetVal;
				break;
			case "PERCENT_MULT":
				pctMult[targetStat] *= (1f + targetVal);
				break;
			default:
				flatAdd[targetStat] += targetVal;
				break;
		}
	}

	private static Dictionary<string, float> GetBaseStatsForClass(HeroClassType classType) => classType switch
	{
		HeroClassType.Warrior => new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
		{
			["MAX_HP"] = 740f, ["ATTACK"] = 58f, ["MAGIC_POWER"] = 0f,
			["ARMOR"] = 34f, ["MAGIC_RES"] = 28f, ["MOVE_SPEED"] = 335f,
			["CRIT_RATE"] = 0.04f, ["CDR"] = 0f, ["LIFESTEAL"] = 0.04f
		},
		HeroClassType.Mage => new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
		{
			["MAX_HP"] = 580f, ["ATTACK"] = 46f, ["MAGIC_POWER"] = 28f,
			["ARMOR"] = 20f, ["MAGIC_RES"] = 26f, ["MOVE_SPEED"] = 330f,
			["CRIT_RATE"] = 0.02f, ["CDR"] = 0.05f, ["LIFESTEAL"] = 0f
		},
		HeroClassType.Assassin => new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
		{
			["MAX_HP"] = 620f, ["ATTACK"] = 62f, ["MAGIC_POWER"] = 0f,
			["ARMOR"] = 26f, ["MAGIC_RES"] = 24f, ["MOVE_SPEED"] = 345f,
			["CRIT_RATE"] = 0.08f, ["CDR"] = 0.05f, ["LIFESTEAL"] = 0f
		},
		HeroClassType.Archer => new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
		{
			["MAX_HP"] = 590f, ["ATTACK"] = 58f, ["MAGIC_POWER"] = 0f,
			["ARMOR"] = 22f, ["MAGIC_RES"] = 20f, ["MOVE_SPEED"] = 330f,
			["CRIT_RATE"] = 0.08f, ["CDR"] = 0f, ["LIFESTEAL"] = 0f
		},
		_ => new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
		{
			["MAX_HP"] = 600f, ["ATTACK"] = 55f, ["MAGIC_POWER"] = 0f,
			["ARMOR"] = 24f, ["MAGIC_RES"] = 24f, ["MOVE_SPEED"] = 330f,
			["CRIT_RATE"] = 0.05f, ["CDR"] = 0f, ["LIFESTEAL"] = 0f
		}
	};
}
